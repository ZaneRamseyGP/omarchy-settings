#include "toolsession.h"
#include "backend.h"

#include <QKeyEvent>
#include <QPainter>
#include <QStandardPaths>
#include <fcntl.h>
#include <pty.h>
#include <unistd.h>

ToolSession::ToolSession(QQuickItem *parent) : QQuickPaintedItem(parent) {
    m_font.setFamily("monospace");
    connect(&m_process,&QProcess::finished,this,[this](int status,QProcess::ExitStatus exit) {
        finish(exit==QProcess::NormalExit ? status : -1,{});
    });
    connect(&m_process,&QProcess::errorOccurred,this,[this](QProcess::ProcessError e) {
        if (e==QProcess::FailedToStart) finish(-1,m_process.errorString());
    });
}

ToolSession::~ToolSession() {
    m_process.disconnect(this);
    blockSignals(true);
    finish(-1,{});
    if (m_term) vterm_free(m_term);
}

void ToolSession::bind(QObject *owner) {
    if (auto *backend=qobject_cast<Backend*>(owner)) {
        connect(backend,&Backend::tool,this,&ToolSession::start,Qt::UniqueConnection);
        connect(backend->store(),&Store::tool,this,&ToolSession::start,Qt::UniqueConnection);
    }
}

void ToolSession::clear() {
    if (running() || !m_term) return;
    vterm_free(m_term);
    m_term=nullptr;
    update();
}

void ToolSession::start(QStringList args) {
    if (running() || args.isEmpty()) return;
    clear();
    const auto name=args.takeFirst();
    const auto program=QStandardPaths::findExecutable(name);
    emit started((QStringList{name}+args).join(' '));
    if (program.isEmpty()) {
        emit ended(-1,QCoreApplication::translate("Settings","Missing program: %1").arg(name));
        return;
    }
    int slave;
    if (openpty(&m_master,&slave,nullptr,nullptr,nullptr)<0) {
        emit ended(-1,QString::fromLocal8Bit(strerror(errno)));
        return;
    }
    fcntl(m_master,F_SETFD,FD_CLOEXEC);
    fcntl(slave,F_SETFD,FD_CLOEXEC);
    fcntl(m_master,F_SETFL,O_NONBLOCK);
    m_term=vterm_new(24,80);
    vterm_set_utf8(m_term,1);
    auto screen=vterm_obtain_screen(m_term);
    vterm_screen_enable_altscreen(screen,1);
    vterm_screen_reset(screen,1);
    vterm_output_set_callback(m_term,[](const char *data,size_t size,void *user) {
        auto *self=static_cast<ToolSession*>(user);
        self->m_queue.append(data,size);
        self->flush();
    },this);
    resizeScreen();
    m_read=new QSocketNotifier(m_master,QSocketNotifier::Read,this);
    connect(m_read,&QSocketNotifier::activated,this,&ToolSession::drain);
    m_write=new QSocketNotifier(m_master,QSocketNotifier::Write,this);
    m_write->setEnabled(false);
    connect(m_write,&QSocketNotifier::activated,this,&ToolSession::flush);
    auto env=QProcessEnvironment::systemEnvironment();
    env.insert("TERM","xterm-256color");
    m_process.setProcessEnvironment(env);
    m_process.setProcessChannelMode(QProcess::ForwardedChannels);
    m_process.setInputChannelMode(QProcess::ForwardedInputChannel);
    m_process.setChildProcessModifier([this,slave] {
        if (setsid()<0 || ioctl(slave,TIOCSCTTY,0)<0)
            m_process.failChildProcessModifier("tty",errno);
        for (int i=0;i<3;i++)
            if (dup2(slave,i)<0) m_process.failChildProcessModifier("dup2",errno);
        close(slave);
    });
    m_process.start(program,args);
    close(slave);
    emit runningChanged();
}

void ToolSession::finish(int code,QString error) {
    if (m_master<0) return;
    drain();
    delete m_read;
    delete m_write;
    m_read=m_write=nullptr;
    close(m_master);
    m_master=-1;
    m_queue.clear();
    emit runningChanged();
    emit ended(code,error);
}

void ToolSession::drain() {
    if (m_master<0) return;
    char buffer[8192];
    for (;;) {
        const auto n=read(m_master,buffer,sizeof(buffer));
        if (n<0 && errno==EINTR) continue;
        if (n<=0) {
            if (!n || (errno!=EAGAIN && errno!=EWOULDBLOCK)) m_read->setEnabled(false);
            break;
        }
        vterm_input_write(m_term,buffer,n);
    }
    vterm_screen_flush_damage(vterm_obtain_screen(m_term));
    update();
}

void ToolSession::flush() {
    if (m_master<0 || !m_write) return;
    while (!m_queue.isEmpty()) {
        auto n=write(m_master,m_queue.constData(),m_queue.size());
        if (n<0 && errno==EINTR) continue;
        if (n<0 && (errno==EAGAIN || errno==EWOULDBLOCK)) break;
        if (n<=0) { m_queue.clear(); break; }
        m_queue.remove(0,n);
    }
    m_write->setEnabled(!m_queue.isEmpty());
}

void ToolSession::geometryChange(const QRectF &next,const QRectF &old) {
    QQuickPaintedItem::geometryChange(next,old);
    resizeScreen();
}

void ToolSession::resizeScreen() {
    if (!m_term || width()<1 || height()<1) return;
    m_font.setPixelSize(qBound(9,int(width()/49),15));
    QFontMetrics fm(m_font);
    m_width=fm.horizontalAdvance('M');
    m_height=fm.height();
    winsize size{};
    size.ws_col=qBound(10,int(width()/m_width),500);
    size.ws_row=qBound(4,int(height()/m_height),250);
    vterm_set_size(m_term,size.ws_row,size.ws_col);
    if (m_master>=0) ioctl(m_master,TIOCSWINSZ,&size);
    update();
}

void ToolSession::interrupt() {
    if (running()) vterm_keyboard_unichar(m_term,'c',VTERM_MOD_CTRL);
}

void ToolSession::keyPressEvent(QKeyEvent *e) {
    e->accept();
    if (!running()) return;
    static const QHash<int,VTermKey> keys{
        {Qt::Key_Return,VTERM_KEY_ENTER},{Qt::Key_Enter,VTERM_KEY_ENTER},
        {Qt::Key_Escape,VTERM_KEY_ESCAPE},{Qt::Key_Backspace,VTERM_KEY_BACKSPACE},
        {Qt::Key_Tab,VTERM_KEY_TAB},{Qt::Key_Backtab,VTERM_KEY_TAB},
        {Qt::Key_Left,VTERM_KEY_LEFT},{Qt::Key_Right,VTERM_KEY_RIGHT},
        {Qt::Key_Up,VTERM_KEY_UP},{Qt::Key_Down,VTERM_KEY_DOWN},
        {Qt::Key_Home,VTERM_KEY_HOME},{Qt::Key_End,VTERM_KEY_END},
        {Qt::Key_Delete,VTERM_KEY_DEL},{Qt::Key_Insert,VTERM_KEY_INS},
        {Qt::Key_PageUp,VTERM_KEY_PAGEUP},{Qt::Key_PageDown,VTERM_KEY_PAGEDOWN}
    };
    const auto flags=e->modifiers();
    auto mod=VTermModifier((flags&Qt::ControlModifier ? VTERM_MOD_CTRL : 0) |
                           (flags&Qt::AltModifier ? VTERM_MOD_ALT : 0) |
                           (flags&Qt::ShiftModifier ? VTERM_MOD_SHIFT : 0));
    if (keys.contains(e->key())) vterm_keyboard_key(m_term,keys[e->key()],mod);
    else if (e->key()>=Qt::Key_F1 && e->key()<=Qt::Key_F35)
        vterm_keyboard_key(m_term,VTermKey(VTERM_KEY_FUNCTION(e->key()-Qt::Key_F1+1)),mod);
    else if (flags&Qt::ControlModifier && e->key()>=Qt::Key_A && e->key()<=Qt::Key_Z)
        vterm_keyboard_unichar(m_term,'a'+e->key()-Qt::Key_A,mod);
    else for (auto c:e->text().toUcs4()) vterm_keyboard_unichar(m_term,c,mod);
}

void ToolSession::paint(QPainter *p) {
    if (!m_term) return;
    const QColor base("#111217"),ink("#f3f3f5");
    auto screen=vterm_obtain_screen(m_term);
    auto color=[&](VTermColor col) {
        if (VTERM_COLOR_IS_DEFAULT_FG(&col)) return ink;
        if (VTERM_COLOR_IS_DEFAULT_BG(&col)) return base;
        vterm_screen_convert_color_to_rgb(screen,&col);
        return QColor(col.rgb.red,col.rgb.green,col.rgb.blue);
    };
    int rows,cols;
    vterm_get_size(m_term,&rows,&cols);
    VTermPos cursor;
    vterm_state_get_cursorpos(vterm_obtain_state(m_term),&cursor);
    p->setFont(m_font);
    const auto ascent=QFontMetrics(m_font).ascent();
    for (int y=0;y<rows;y++) for (int x=0;x<cols;x++) {
        VTermScreenCell cell{};
        if (!vterm_screen_get_cell(screen,{y,x},&cell) || cell.chars[0]==UINT32_MAX) continue;
        auto fg=color(cell.fg),bg=color(cell.bg);
        if (cell.attrs.reverse) std::swap(fg,bg);
        const QRect rect(x*m_width,y*m_height,m_width*cell.width,m_height);
        if (bg!=base) p->fillRect(rect,bg);
        if (cell.chars[0]) {
            QString text;
            for (char32_t c : cell.chars) {
                if (!c) break;
                text+=QString::fromUcs4(&c,1);
            }
            p->setPen(fg);
            p->drawText(rect.left(),rect.top()+ascent,text);
        }
        if (x==cursor.col && y==cursor.row)
            p->fillRect(rect.left(),rect.bottom()-1,m_width,2,ink);
    }
}
