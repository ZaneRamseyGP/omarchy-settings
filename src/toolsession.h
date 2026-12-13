#pragma once
#include <QProcess>
#include <QQuickPaintedItem>
#include <QSocketNotifier>
#include <vterm.h>

// A single transient terminal for interactive, backend-selected system tools.
// No command input, shell evaluation, clipboard integration or output logs.
class ToolSession : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(bool running READ running NOTIFY runningChanged)
public:
    explicit ToolSession(QQuickItem *parent=nullptr);
    ~ToolSession() override;
    bool running() const { return m_process.state()!=QProcess::NotRunning; }
    void bind(QObject *owner);
    Q_INVOKABLE void clear();
    Q_INVOKABLE void interrupt();
    void start(QStringList args);
    void paint(QPainter *painter) override;
signals:
    void runningChanged();
    void started(QString program);
    void ended(int code, QString error);
protected:
    void geometryChange(const QRectF &next,const QRectF &old) override;
    void keyPressEvent(QKeyEvent *event) override;
private:
    void resizeScreen();
    void drain();
    void flush();
    void finish(int code, QString error);
    QProcess m_process;
    QSocketNotifier *m_read = nullptr, *m_write = nullptr;
    VTerm *m_term = nullptr;
    int m_master = -1;
    int m_width = 8, m_height = 16;
    QFont m_font;
    QByteArray m_queue;
};
