#include "settings.h"
#include "theme.h"
#include "input.h"
#include "motion.h"
#include <QDir>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QTimeZone>
#include <QUrl>

namespace {
constexpr auto tr = [](const char *s) { return QCoreApplication::translate("Settings", s); };
QString get(Args cmd) { return run(cmd).output; }
QStringList lines(Args cmd) { return get(cmd).split('\n', Qt::SkipEmptyParts); }
QString state(bool enabled) { return enabled ? "on" : "off"; }
bool flag(QString name) { return QFileInfo::exists(currentDir() + "/../toggles/" + name); }
Args oma(QString route) { return Args{"omarchy"} + route.split(' '); }
Args panel(QString name) { return oma("shell shell summon omarchy." + name); }
Args menu(QString name) { return oma("menu summon " + name); }
Args terminal(QString cmd) { return oma("launch tui " + cmd); }

QString pretty(QString name) {
    QStringList words = name.replace('_','-').split('-', Qt::SkipEmptyParts);
    for (auto &w : words)
        w[0] = w[0].toUpper();
    return words.join(' ');
}

const QStringList imageFilters{"*.webp", "*.jpg", "*.png", "*.jpeg", "*.bmp", "*.gif"};

QString wallpaper(QString dir) {
    QDir bg(dir + "/backgrounds");
    const auto files = bg.entryList(imageFilters, QDir::Files, QDir::Name);
    if (!files.isEmpty())
        return bg.absoluteFilePath(files.first());
    return QFileInfo::exists(dir + "/preview.png") ? dir + "/preview.png" : QString();
}

QString currentWallpaper() {
    QString background = QFileInfo(currentDir() + "/background").canonicalFilePath();
    if (!QDir::match(imageFilters, QFileInfo(background).fileName()))
        background = wallpaper(currentDir() + "/theme");
    return background;
}

// Omarchy remembers a background per theme. The staged theme directory
// changes contents on a switch, so resolve remembered paths in the source.
QString themeImage(const QString &name, const QString &dir) {
    QString remembered = readFile(currentDir()+"/../theme-backgrounds/"+name);
    if (QFileInfo(remembered).absolutePath() == currentDir()+"/theme/backgrounds")
        remembered = dir+"/backgrounds/"+QFileInfo(remembered).fileName();
    if (QFileInfo(remembered).isFile() && QDir::match(imageFilters,QFileInfo(remembered).fileName()))
        return remembered;
    return wallpaper(dir);
}

void backgrounds(Page &p, const QString &name, const QString &fallback) {
    const auto active = QFileInfo(currentDir()+"/background").canonicalFilePath();
    QStringList directories{currentDir()+"/theme/backgrounds"};
    if (!QDir(directories.first()).exists() && !fallback.isEmpty())
        directories = QStringList{fallback+"/backgrounds"};
    if (!name.isEmpty())
        directories.prepend(QDir::homePath()+"/.config/omarchy/backgrounds/"+name);
    QVariantList entries;
    QStringList urls;
    for (const auto &directory : directories) {
        const auto files = QDir(directory).entryInfoList(imageFilters,QDir::Files|QDir::Readable,QDir::Name);
        for (const auto &file : files) {
            const auto path = file.canonicalFilePath();
            const auto url = QUrl::fromLocalFile(path).toString();
            if (path.isEmpty() || urls.contains(url)) continue;
            urls << url;
            if (active == path) p.appearance["activeBackground"] = url;
            entries.append(QVariantMap{{"id",url},{"image",url},{"name",file.completeBaseName()}});
        }
    }
    p.appearance["backgrounds"] = entries;
    p.actions["background"] = {urls, [name](QString url) {
        const auto path = QUrl(url).toLocalFile();
        if (readFile(currentDir()+"/theme.name") != name || !QFileInfo(path).isFile())
            return Result{{},tr("Wallpaper changed. Refresh and try again.")};
        return run(oma("theme bg set") + Args{path},15000);
    },{}};
}

QString activeTheme(const QString &root, const QStringList &installed) {
    auto current = readFile(currentDir() + "/theme.name");
    if (current.isEmpty()) {
        auto colors = readFile(currentDir()+"/theme/colors.toml");
        for (const auto &name : installed) {
            if (!colors.isEmpty() && colors == readFile(root+"/themes/"+name+"/colors.toml")) {
                current = name;
                break;
            }
        }
    }
    return current;
}

void appearance(Page &p) {
    auto installed = lines(oma("theme list --folders"));
    const QString root = qEnvironmentVariable("OMARCHY_PATH", "/usr/share/omarchy");
    const auto current = activeTheme(root,installed);
    QStringList displayOrder;
    for (const auto &name : QStringList{current, "tokyo-night", "catppuccin", "gruvbox", "nord", "everforest"} + installed) {
        static const QRegularExpression valid("^[a-zA-Z0-9_][a-zA-Z0-9_.+-]*$");
        if (valid.match(name).hasMatch() && installed.contains(name) && !displayOrder.contains(name))
            displayOrder << name;
    }
    QVariantList cards;
    QString activeDir;
    bool extras = false;
    for (const auto &name : displayOrder) {
        auto dir = QDir::homePath() + "/.config/omarchy/themes/" + name;
        const bool extra = QFileInfo(dir).isDir();
        extras |= extra;
        if (!extra) dir = root + "/themes/" + name;
        if (name == current) activeDir = dir;
        const auto scheme = Theme::readThemeColors(dir + "/colors.toml");
        const auto &colors = scheme.colors;
        QVariantMap preview;
        for (auto key : {"background", "dark_background", "bright_foreground", "accent", "selection",
                         "red", "orange", "yellow", "green", "cyan", "blue", "magenta"})
            if (colors.contains(key))
                preview.insert(key, colors.value(key).name());
        QStringList palette;
        for (auto key : {"red", "orange", "yellow", "green", "blue", "magenta"})
            if (colors.contains(key))
                palette << colors[key].name();
        const auto foreground = colors.value("foreground", Theme::textOn(colors.value("background")));
        if (colors.contains("background"))
            preview.insert("foreground", foreground.name());
        const auto accent = colors.value("accent", foreground);
        cards.append(QVariantMap{{"name", pretty(name)}, {"id", name}, {"palette", palette},
                                 {"colors", preview}, {"light", scheme.light},
                                 {"onAccent", Theme::textOn(accent).name()}, {"extra",extra},
                                 {"image", QUrl::fromLocalFile(themeImage(name,dir)).toString()}});
    }
    auto background = currentWallpaper();
    if (background.isEmpty() && !cards.isEmpty() && displayOrder.first()==current)
        background = QUrl(cards.first().toMap()["image"].toString()).toLocalFile();
    p.appearance = {{"name", pretty(current)}, {"id", current}, {"cards", cards},
                    {"image", QUrl::fromLocalFile(background).toString()}};
    if (!cards.isEmpty() && displayOrder.first() == current && !background.isEmpty()) {
        auto active = cards.first().toMap();
        active["image"] = QUrl::fromLocalFile(background).toString();
        cards.first() = active;
        p.appearance["cards"] = cards;
    }
    p.appearance["extras"] = extras;
    backgrounds(p,activeDir.isEmpty() ? QString() : current,activeDir);

    // Delegate installation, selection and maintenance to the same interactive
    // tools as Omarchy's menu. The UI never constructs or evaluates a command.
    auto tool = [&](QString key, Args command) {
        p.actions[key] = {{""}, [command](QString) { return run(command,8000,true); },{},true};
    };
    tool("themePicker",panel("image-picker") + Args{"{\"source\":\"themes\"}"});
    tool("addBackground",{"omarchy-theme-bg-install"});
    tool("installTheme",{"omarchy-launch-floating-terminal-with-presentation","omarchy-theme-install"});
    if (extras) {
        tool("updateThemes",{"omarchy-launch-floating-terminal-with-presentation","omarchy-theme-update"});
        tool("removeTheme",{"omarchy-theme-remove"});
    }
    p.actions["theme"] = {displayOrder, [](QString v) { return run(oma("theme set") + Args{v}, 120000); }, {}};
    p.actions["wallpaper"] = {{""}, [](QString) {
        return run(panel("image-picker") + Args{"{\"source\":\"backgrounds\"}"});
    }, {}, true};
    p.group(tr("Interface"));
    p.choice("font", tr("Monospace font"), {}, get(oma("font current")), lines(oma("font list")), oma("font set"));
    QStringList sizes, labels;
    for (int i = 9; i <= 20; ++i) {
        sizes << QString::number(i);
        labels << QString::number(i) + " px";
    }
    p.choice("size", tr("Text size"), tr("Shell, terminals and GTK apps"), QString::number(baseSize()),
             sizes, oma("display text size"), labels);
    p.choice("icons", tr("App icons"), {}, get(oma("icons current")), lines(oma("icons list")), oma("icons set"));
}

void clockFormat(Page &p, const QString &bar) {
    const bool vertical = bar == "left" || bar == "right";
    const QString key = vertical ? "verticalFormat" : "format";
    const QStringList formats = vertical ? QStringList{"HH\n—\nmm","h\n—\nmm\nAP","HH\nmm"}
                                         : QStringList{"dddd HH:mm","dddd h:mm AP","HH:mm","h:mm AP","yyyy-MM-dd HH:mm"};
    p.choice("clock", tr("Clock format"), {}, get(oma("bar get omarchy.clock " + key)), formats,
             oma("bar set omarchy.clock " + key), vertical ? QStringList{"14 — 30","2 — 30 PM","14 30"} :
             QStringList{tr("Sunday 14:30"),tr("Sunday 2:30 PM"),"14:30","2:30 PM","2026-05-03 14:30"});
}

void desktop(Page &p) {
    const QStringList sides{"top","bottom","left","right"};
    const QStringList names{tr("Top"),tr("Bottom"),tr("Left"),tr("Right")};
    const auto bar = get(oma("bar position"));
    p.group(tr("Menu bar"));
    p.toggle("visible", tr("Show menu bar"), {}, state(!flag("bar-off")), oma("toggle bar"), {}, true);
    p.choice("position", tr("Position"), {}, bar, sides, oma("bar position"), names);
    p.choice("background", tr("Background"), {}, get(oma("bar background")), {"opaque","glassy","none"},
             oma("bar background"), {tr("Opaque"),tr("Glassy"),tr("Clear")});
    clockFormat(p,bar);
    p.group(tr("Dock"));
    QStringList positions = sides, labels = names;
    if (!flag("bar-off") && sides.contains(bar) && get(oma("dock position")) != bar) {
        labels.removeAt(sides.indexOf(bar));
        positions.removeAll(bar);
    }
    p.choice("dockPosition", tr("Position"), {}, get(oma("dock position")), positions, oma("dock position"), labels);
    p.choice("visibility", tr("Visibility"), {}, get(oma("dock visibility")), {"always","first-app","hidden","off"},
             oma("dock visibility"), {tr("Always"),tr("Empty workspaces"),tr("On hover"),tr("Off")});
    p.choice("dockBackground", tr("Background"), {}, get(oma("dock background")), {"auto","glassy","none"},
             oma("dock background"), {tr("Automatic"),tr("Glassy"),tr("Clear")});
    p.group(tr("Extensions"));
    p.open("plugins", tr("Shell plugins"), tr("Add, enable or disable widgets"), menu("setup.plugin"));
}

void windows(Page &p) {
    p.appearance["image"] = QUrl::fromLocalFile(currentWallpaper()).toString();
    p.group(tr("Window manager"));
    p.choice("layout", tr("Workspace layout"), tr("Applies to empty workspaces"),
             get(oma("hyprland workspace layout default")), {"dwindle","floating","scrolling"},
             oma("hyprland workspace layout default"), {tr("Tiling"),tr("Floating"),tr("Scrolling")});
    p.choice("corners", tr("Window corners"), {}, get(oma("hyprland corners")), {"theme","sharp","rounded"},
             oma("hyprland corners"), {tr("Follow theme"),tr("Sharp"),tr("Rounded")});
    p.choice("opacity", tr("Window opacity"), {}, get(oma("hyprland window transparency")),
             {"opaque","transparent","glassy"}, oma("hyprland window transparency"),
             {tr("Opaque"),tr("Transparent"),tr("Glassy")});
    p.toggle("gaps", tr("Window gaps"), {}, state(!flag("hypr/window-no-gaps.lua")),
             oma("hyprland toggle window-no-gaps"), {}, true);
    p.group(tr("Motion"));
    Motion::read().addTo(p);
    p.toggle("animations", tr("Animations"), tr("Includes blur and shadows"),
             state(!run({"omarchy-hyprland-animations-off"}).ok()), oma("toggle animations"));
    p.group(tr("Advanced"));
    p.open("look", tr("Hyprland appearance"), "looknfeel.lua", oma("launch editor") + Args{QDir::homePath()+"/.config/hypr/looknfeel.lua"}, {}, true);
}

void radioControl(Page &p) {
    auto radio = get({"nmcli","radio","wifi"});
    p.toggle("wifi","Wi-Fi",{},radio.isEmpty() ? QString() : state(radio=="enabled"),{"nmcli","radio","wifi"},
             tr("Changing Wi-Fi can disconnect an active network."));
}

void dndControl(Page &p) {
    p.toggle("dnd",tr("Do not disturb"),tr("Silence incoming notifications"),get(oma("shell notifications isDnd")),
             oma("shell notifications setDnd"));
}

void awakeControl(Page &p) {
    p.toggle("awake",tr("Stay awake"),tr("Pause automatic locking and the screensaver"),
             state(QFileInfo::exists(currentDir()+"/../indicators/stay-awake")),oma("toggle idle"),
             tr("Stay awake prevents automatic locking while enabled."));
}

void brightnessControl(Page &p) {
    const auto brightness = get({"brightnessctl","-m","-c","backlight","info"}).section(',',3,3).remove('%');
    p.slider("brightness",tr("Brightness"),{},brightness.isEmpty() ? -1 : brightness.toInt(),
             {"brightnessctl","-c","backlight","set"}, 5);
}

void displays(Page &p) {
    const auto monitors = QJsonDocument::fromJson(get({"hyprctl","-j","monitors"}).toUtf8()).array();
    for (auto entry : monitors) {
        const auto m = entry.toObject();
        auto name = m["name"].toString();
        static const QRegularExpression connector("^[a-zA-Z0-9][a-zA-Z0-9._-]*$");
        if (!connector.match(name).hasMatch())
            continue;
        p.group(name + "   " + m["model"].toString());
        const auto warn = tr("This changes the display immediately and persists after restart.");
        auto monitor = [name](QString route) { return oma("hyprland monitor " + route + " --monitor") + Args{name}; };
        QStringList modes;
        static const QRegularExpression validMode("^[0-9]+x[0-9]+@[0-9]+(\\.[0-9]+)?$");
        for (auto mode : m["availableModes"].toArray()) {
            auto text = mode.toString().remove("Hz");
            if (validMode.match(text).hasMatch())
                modes << text;
        }
        auto mode = QString("%1x%2@%3").arg(m["width"].toInt()).arg(m["height"].toInt())
                        .arg(m["refreshRate"].toDouble(),0,'f',2);
        p.choice(name+".mode", tr("Resolution and refresh rate"), {}, mode, modes, monitor("resolution"), {}, warn);
        const auto actualScale = QString::number(m["scale"].toDouble());
        QStringList factors{"1","1.25","1.5","1.6","1.75","2","2.5","3"};
        if (!factors.contains(actualScale) && m["scale"].toDouble() >= 1 && m["scale"].toDouble() <= 4)
            factors.prepend(actualScale);
        QStringList percentages;
        for (auto scale : factors)
            percentages << QString::number(qRound(scale.toDouble()*100))+"%";
        p.choice(name+".scale", tr("Scale"), {}, actualScale, factors, monitor("scaling"), percentages, warn);
        if (m["transform"].toInt() < 4)
            p.choice(name+".rotation", tr("Rotation"), {}, QString::number(m["transform"].toInt()*90),
                     {"0","90","180","270"}, monitor("rotate"), {"0°","90°","180°","270°"}, warn);
    }
    p.group(tr("Screen"));
    if (monitors.isEmpty())
        p.info(tr("Displays"), tr("No active Hyprland output"));
    brightnessControl(p);
    auto night = QJsonDocument::fromJson(get(oma("toggle nightlight --status")).toUtf8()).object();
    if (!monitors.isEmpty() && night["enabled"].isBool()) {
        p.row("night", tr("Night light"), tr("Warm the screen after dark"), "toggle", state(night["enabled"].toBool()));
        p.actions["night"] = {{"on","off"}, [](QString value) {
            auto current = QJsonDocument::fromJson(get(oma("toggle nightlight --status")).toUtf8()).object();
            if (!current["enabled"].isBool())
                return Result{{},tr("Night light unavailable")};
            return state(current["enabled"].toBool()) == value ? Result{} : run(oma("toggle nightlight"), 8000);
        }, {}};
    }
    p.open("monitor",tr("Display controls"),tr("Open the Omarchy monitor panel"),panel("monitor"));
}

void audioDevice(Page &p, bool output, bool quick = false) {
    QString type = output ? "sink" : "source";
    auto selected = quick && output ? QString() : get({"pactl","get-default-"+type});
    auto active = output ? get(oma("audio output sink")) : selected;
    auto devices = QJsonDocument::fromJson(get({"pactl","-f","json","list",type+"s"}).toUtf8()).array();
    QStringList names, labels;
    QJsonObject current;
    for (auto value : devices) {
        auto device = value.toObject();
        auto name = device["name"].toString();
        if (name.isEmpty() || name.endsWith(".monitor") || name.startsWith('-'))
            continue;
        names << name;
        labels << device["description"].toString(name);
        if (name == active)
            current = device;
    }
    if (!quick)
        p.choice(type,tr("Device"),{},selected,names,{"pactl","set-default-"+type},labels);
    if (current.isEmpty())
        return;
    if (!quick || output) {
        auto channels = current["volume"].toObject();
        int volume = -1;
        for (auto channel : channels)
            volume = qMax(volume, qRound(100.0 * channel.toObject()["value"].toInt() / 65536));
        p.slider(type+".volume",output ? tr("Volume") : tr("Microphone level"),{},volume,
                 {"pactl","set-"+type+"-volume",active});
    }
    p.toggle(type+".mute",output ? tr("Mute speakers") : tr("Mute microphone"),{},
             state(current["mute"].toBool()),{"pactl","set-"+type+"-mute",active});
}

void sound(Page &p) {
    for (bool output : {true, false}) {
        p.group(output ? tr("Output") : tr("Input"));
        audioDevice(p,output);
    }
    p.group(tr("Mixer"));
    QStringList sinks,labels;
    for (const auto &item : QJsonDocument::fromJson(get({"pactl","-f","json","list","sinks"}).toUtf8()).array()) {
        const auto sink=item.toObject();
        if (sink["index"].toInt(-1)<0) continue;
        sinks << QString::number(sink["index"].toInt());
        labels << sink["description"].toString(sink["name"].toString());
    }
    const auto apps = QJsonDocument::fromJson(get({"pactl","-f","json","list","sink-inputs"}).toUtf8()).array();
    for (const auto &entry : apps) {
        const auto stream=entry.toObject();
        const int index=stream["index"].toInt(-1);
        if (index<0) continue;
        const auto id=QString::number(index);
        const auto title=stream["properties"].toObject()["application.name"].toString("Audio "+id);
        int volume=-1;
        for (const auto &channel : stream["volume"].toObject())
            volume=qMax(volume,qRound(100.*channel.toObject()["value"].toInt()/65536.));
        p.slider("stream."+id+".volume",title,{},volume,{"pactl","set-sink-input-volume",id});
        if (!sinks.isEmpty())
            p.choice("stream."+id+".sink",tr("Output"),title,QString::number(stream["sink"].toInt()),sinks,
                     {"pactl","move-sink-input",id},labels);
        p.toggle("stream."+id+".mute",tr("Mute"),title,state(stream["mute"].toBool()),{"pactl","set-sink-input-mute",id});
    }
    p.open("mixer",tr("Hardware mixer"),"ALSA",{"alsamixer"},{},true);
}

void network(Page &p) {
    p.group(tr("Connections"));
    radioControl(p);
    for (const auto &line : lines({"nmcli","-t","-e","no","-f","DEVICE,TYPE,CONNECTION","device"})) {
        auto kind = line.section(':',1,1);
        if (kind=="wifi" || kind=="ethernet" || kind=="wireguard" || kind=="tun")
            p.info(line.section(':',0,0),line.section(':',2).isEmpty() ? tr("Disconnected") : line.section(':',2),
                   {}, kind=="wifi" ? "network" : kind=="ethernet" ? "ethernet" : "security");
    }
    p.open("connections",tr("Available networks"),tr("Join Wi-Fi or switch connections"),panel("network"));
    QStringList profiles, names;
    for (const auto &line : lines({"nmcli","-t","-e","no","-f","UUID,NAME","connection","show"})) {
        const auto id = line.section(':',0,0);
        if (id.size()!=36 || !line.contains(':')) continue;
        profiles << id;
        names << line.section(':',1);
    }
    if (!profiles.isEmpty()) {
        const auto active = lines({"nmcli","-t","-f","UUID","connection","show","--active"});
        p.choice("savedNetwork",tr("Saved connections"),{},active.value(0,"-"),profiles,
                 {"nmcli","connection","up","uuid"},names,tr("Switching connections may interrupt network access."));
    }
    p.open("profiles",tr("Network profiles"),"NetworkManager",terminal("nmtui"),{},true);
    p.group(tr("Advanced"));
    p.choice("dns",tr("DNS provider"),{},get(oma("dns")),{"DHCP","Cloudflare","Google","AliDNS"},
             oma("dns"),{},tr("Changing DNS can interrupt active connections."));
    p.open("speed",tr("Network speed test"),{},panel("speedtest"));
}

void bluetoothControl(Page &p) {
    auto adapter = run({"bluetoothctl","show"},1000).output;
    const auto power = adapter.contains("Powered: yes") ? "on" : adapter.contains("Powered: no") ? "off" : "";
    p.toggle("bluetooth",tr("Bluetooth power"),{},power,
             oma("bluetooth power"),tr("Bluetooth keyboards, mice and headphones may disconnect."));
}

void devices(Page &p) {
    p.group(tr("Bluetooth"));
    bluetoothControl(p);
    const auto connected = lines({"bluetoothctl","devices","Connected"});
    QSet<QString> active;
    for (const auto &line : connected) active.insert(line.section(' ',1,1));
    for (const auto &line : lines({"bluetoothctl","devices","Paired"})) {
        const auto address = line.section(' ',1,1);
        if (address.size()!=17 || !line.startsWith("Device ")) continue;
        const auto id = "paired."+address;
        const bool on=active.remove(address);
        p.row(id,line.section(' ',2),on ? tr("Connected") : tr("Disconnected"),"toggle",state(on),{}, {}, {}, "devices");
        p.actions[id] = {{"on","off"},[address](QString v) {
            return run({"bluetoothctl",v=="on" ? "connect" : "disconnect",address},15000);
        },{}};
    }
    for (const auto &line : connected)
        if (active.contains(line.section(' ',1,1))) p.info(line.section(' ',2),tr("Connected"),{},"devices");
    p.open("pair",tr("Pair and manage devices"),{},panel("bluetooth"));
    p.group(tr("Printers"));
    QStringList queues;
    for (const auto &line : lines({"lpstat","-a"})) {
        p.info(line.section(' ',0,0),line.section(' ',1,2),{},"printers");
        if (!line.isEmpty() && !line.startsWith('-')) queues << line.section(' ',0,0);
    }
    if (!queues.isEmpty())
        p.choice("defaultPrinter",tr("Default printer"),{},get({"lpstat","-d"}).section(": ",-1),queues,{"lpoptions","-d"});
    p.open("printers",tr("Printers and queues"),"CUPS",{"system-config-printer"},{},true);
}

void input(Page &p) {
    p.group(tr("Keyboard"));
    p.open("keyboard",tr("Keyboard layouts"),{},oma("setup keyboard"),{},true);
    p.open("inputMethods",tr("Input methods"),tr("Chinese, Japanese and Korean"),terminal("omarchy setup input"),{},true);
    p.open("keys",tr("Keyboard shortcuts"),tr("Search active keybindings"),oma("menu keybindings"),{},true);
    auto editor = [&](QString id, QString title) {
        p.open(id,title,id+".lua",oma("launch editor")+Args{QDir::homePath()+"/.config/hypr/"+id+".lua"},{},true);
    };
    inputControls(p,true);
    editor("bindings",tr("Edit shortcuts"));
    p.group(tr("Mouse and touch"));
    for (QString kind : {"touchpad","touchscreen"}) {
        const auto device = get({"omarchy-hw-"+kind});
        p.toggle(kind, kind == "touchpad" ? tr("Touchpad") : tr("Touchscreen"),device,
                 device.isEmpty() ? QString() : state(!flag("hypr/"+kind+"-disabled-name")),
                 oma("device "+kind),tr("Make sure you have another pointing device."));
    }
    inputControls(p,false);
    editor("input",tr("Advanced input settings"));
}

void idleControls(Page &p) {
    auto idle = QJsonDocument::fromJson(readFile(shellPath()).toUtf8()).object()["idle"].toObject();
    p.toggle("saver",tr("Screensaver"),{},state(!flag("screensaver-off")),oma("toggle screensaver-off"),{},true);
    for (QString key : {"screensaver","lock"}) {
        QStringList times{"60","120","150","180","300","600","900","1800","3600"};
        QStringList labels;
        for (auto t : times)
            labels << tr("%1 min").arg(QLocale().toString(t.toDouble()/60,'g',3));
        auto title = key == "lock" ? tr("Lock after") : tr("Screensaver after");
        const int value = idle[key].toInt(-1);
        if (value < 0) {
            p.info(title,{}, "shell.json");
            continue;
        }
        if (!times.contains(QString::number(value)) && value >= 30 && value <= 3600) {
            times << QString::number(value);
            labels << tr("%1 min").arg(QLocale().toString(value/60.0,'g',3));
        }
        auto confirm = key == "lock" ? tr("This changes when your computer locks automatically.") : QString();
        p.row(key,title,tr("From the start of inactivity"),"choice",QString::number(value),times,labels,confirm);
        p.actions[key] = {times,[key](QString v){ return updateIdle(shellPath(),key,v.toInt()); },confirm};
    }
}

void power(Page &p) {
    p.group(tr("Energy"));
    QDir supplies("/sys/class/power_supply");
    for (auto name : supplies.entryList({"BAT*"},QDir::Dirs))
        p.info(name,readFile(supplies.filePath(name+"/capacity"))+"%",readFile(supplies.filePath(name+"/status")),"power");
    p.choice("profile",tr("Power profile"),{},get({"powerprofilesctl","get"}),lines(oma("powerprofiles list")),
             oma("powerprofiles set autodetect"));
    p.open("energy",tr("Battery and power controls"),{},panel("power"));
    p.group(tr("Idle and lock"));
    awakeControl(p);
    idleControls(p);
}

void overview(Page &p) {
    const auto root = QStorageInfo::root();
    const auto path = qEnvironmentVariable("OMARCHY_PATH","/usr/share/omarchy");
    const auto name = activeTheme(path,QDir(path+"/themes").entryList(QDir::Dirs | QDir::NoDotAndDotDot));
    auto image = currentWallpaper();
    if (image.isEmpty() && !name.isEmpty() && !name.startsWith('.') && !name.contains('/'))
        image = themeImage(name,path+"/themes/"+name);
    p.appearance = {{"image",QUrl::fromLocalFile(image).toString()},
                    {"name",name.isEmpty() ? tr("Appearance") : pretty(name)},
                    {"layout",get(oma("hyprland workspace layout default"))}};
    if (root.isValid() && root.bytesTotal()>0) {
        p.appearance["free"] = QLocale().formattedDataSize(root.bytesAvailable());
        p.appearance["usage"] = 1.0-double(root.bytesAvailable())/root.bytesTotal();
    }
    p.group(tr("Quick controls"));
    radioControl(p);
    bluetoothControl(p);
    dndControl(p);
    audioDevice(p,true,true);
    audioDevice(p,false,true);
    awakeControl(p);
    brightnessControl(p);
}

void store(Page &p) {
    p.group(tr("Store"));
    p.info(tr("Apps, plugins and themes"),tr("Open the Store in Settings"));
}

void apps(Page &p) {
    p.group(tr("Default apps"));
    const QMap<QString,QString> commands{{"chrome","google-chrome-stable"},{"zen","zen-browser"},{"edge","microsoft-edge-stable"}};
    auto app = [&](QString key,QString title,QStringList options) {
        options.removeIf([&](QString v) { return QStandardPaths::findExecutable(commands.value(v,v)).isEmpty(); });
        auto route = oma("default "+key);
        p.choice(key,title,{},get(route),options,route);
    };
    app("browser",tr("Web browser"),{"chrome","chromium","firefox","brave","brave-origin","edge","zen","ladybird"});
    app("terminal",tr("Terminal"),{"alacritty","foot","ghostty","kitty"});
    app("editor",tr("Text editor"),{"plain","nvim","code","zeditor","subl","helix","vim","emacs","cursor"});
    p.group(tr("Software"));
    p.open("install",tr("Install apps"),{},menu("install"));
    p.open("remove",tr("Remove apps"),{},menu("remove"));
    p.open("defaults",tr("More defaults"),tr("Install alternatives or select dictation"),menu("setup.default"));
    p.open("startup",tr("Startup apps"),"autostart.lua",oma("launch editor")+Args{QDir::homePath()+"/.config/hypr/autostart.lua"},{},true);
}

void notifications(Page &p) {
    p.group(tr("Notifications"));
    dndControl(p);
    p.open("history",tr("Notification history"),{},oma("shell notifications showHistory"));
    p.group(tr("Reminders"));
    auto reminders = QJsonDocument::fromJson(get(oma("reminder show --json")).toUtf8()).object();
    for (const auto &entry : reminders["reminders"].toArray()) {
        const auto reminder = entry.toObject();
        p.info(reminder["label"].toString(),reminder["atTime"].toString(),reminder["remaining"].toString(),"reminders");
    }
    if (reminders["active"].toBool())
        p.open("clearReminders",tr("Clear reminders"),{},oma("reminder clear"),tr("Cancel all pending reminders?"));
    p.open("reminders",tr("New reminder"),{},oma("reminder -i"));
}

void security(Page &p) {
    p.group(tr("Account"));
    p.info(tr("User"),qEnvironmentVariable("USER"),{},"account");
    p.open("password",tr("Change password"),tr("Follow the prompts in Settings"),terminal("passwd"),{},true);
    p.open("lock",tr("Lock now"),{},oma("system lock"),tr("Lock this session now?"),true);
    p.group(tr("Authentication"));
    p.open("security",tr("Sign-in and security"),tr("Fingerprint, security keys, SSH and Secure Boot"),menu("setup.security"));
    auto camera = QJsonDocument::fromJson(get(oma("camera status --json")).toUtf8()).object();
    if (camera["installed"].toBool()) {
        p.group(tr("Camera controls"));
        auto control = [&](QString key,QString label,int from,int to) {
            auto value=camera["values"].toObject()[key];
            if (!value.isDouble()) return;
            QStringList choices;
            for (int n=from;n<=to;n+=5) choices << QString::number(n/100.,'f',2);
            p.choice("camera."+key,label,{},QString::number(value.toDouble(),'f',2),choices,oma("camera "+key));
        };
        control("brightness",tr("Brightness"),-100,100);
        control("contrast",tr("Contrast"),0,200);
        control("gamma",tr("Gamma"),50,300);
        control("warmth",tr("Warmth"),-100,100);
        control("tint",tr("Tint"),-100,100);
        control("saturation",tr("Saturation"),0,200);
    } else
        p.info(tr("Camera tuning"),tr("Unavailable"));
}

void region(Page &p) {
    p.group(tr("Language and region"));
    QStringList languages, names;
    for (const auto &line : lines(oma("language list"))) {
        const auto code = line.section('\t',1,1);
        if (code.isEmpty() || code.startsWith('-')) continue;
        languages << code;
        names << line.section('\t',0,0)+"  ·  "+code;
    }
    p.choice("language",tr("Desktop language"),{},get(oma("language")),languages,oma("language"),names,
             tr("Change the desktop language and session locale?"));
    QStringList formats{"default"}, samples{tr("Follow desktop language")};
    for (const auto &line : lines(oma("region formats list"))) {
        if (!line.contains('\t') || line.startsWith('-')) continue;
        formats << line.section('\t',0,0);
        samples << line.section('\t',1).replace('\t',"  ·  ");
    }
    p.choice("formats",tr("Regional formats"),tr("Dates, numbers and units"),get(oma("region formats")),
             formats,oma("region formats"),samples);
    p.group(tr("Date and time"));
    p.choice("zone",tr("Time zone"),{},QString::fromUtf8(QTimeZone::systemTimeZoneId()),
             lines({"timedatectl","list-timezones"}),{"timedatectl","set-timezone"});
    p.info(tr("Network time"),get({"timedatectl","show","-p","NTP","--value"}));
    clockFormat(p,get(oma("bar position")));
}

void storage(Page &p) {
    p.group(tr("Disk usage"));
    QSet<QByteArray> seen;
    for (const auto &disk : QStorageInfo::mountedVolumes()) {
        if (!disk.isReady() || disk.bytesTotal()<=0 || !disk.device().startsWith("/dev/") || seen.contains(disk.device()))
            continue;
        seen << disk.device();
        auto used = disk.bytesTotal()-disk.bytesAvailable();
        p.row({},disk.rootPath(),tr("%1 of %2 used").arg(QLocale().formattedDataSize(used),QLocale().formattedDataSize(disk.bytesTotal())),
              "meter",QString::number(qRound(100.0*used/disk.bytesTotal())));
    }
    if (seen.isEmpty())
        p.info(tr("Disks"),{});
    p.group(tr("Storage tools"));
    p.open("disks",tr("Manage disks"),"GNOME Disks",{"gnome-disks"},{},true);
    p.open("files",tr("Home folder"),{},oma("launch files"),{},true);
    p.open("snapshot",tr("Create a system snapshot"),"Snapper",terminal("omarchy snapshot create"),
           tr("Create a snapshot on this computer?"),true);
}

void systemPage(Page &p) {
    p.group(tr("About this computer"));
    p.open("hostname",tr("Device name"),QSysInfo::machineHostName(),terminal("omarchy setup hostname"),{},true);
    p.info("Omarchy",get(oma("version")),{},"brand");
    p.info(tr("Kernel"),QSysInfo::kernelVersion(),{},"code");
    p.info(tr("Processor"),readFile("/proc/cpuinfo").section("model name",1,1).section('\n',0,0).section(':',1).trimmed(),{},"cpu");
    auto kb = readFile("/proc/meminfo").section('\n',0,0).simplified().section(' ',1,1).toLongLong();
    p.info(tr("Memory"),QLocale().formattedDataSize(kb*1024),{},"memory");
    p.open("resources",tr("System monitor"),"btop",terminal("btop"),{},true);
    p.group(tr("Updates and support"));
    p.open("update",tr("System updates"),tr("Packages, firmware and maintenance"),menu("update"));
    p.open("manual",tr("Omarchy manual"),{},oma("launch manual"),{},true);
}
void accessibility(Page &p) {
    p.group(tr("Reading and motion"));
    QStringList sizes, labels;
    for (int i = 9; i <= 20; ++i) {
        sizes << QString::number(i);
        labels << QString::number(i)+" px";
    }
    p.choice("size",tr("Text size"),tr("Shell, terminals and GTK apps"),QString::number(baseSize()),sizes,oma("display text size"),labels);
    p.toggle("motion",tr("Reduce motion"),tr("Disable animations, blur and shadows"),
             state(run({"omarchy-hyprland-animations-off"}).ok()),oma("toggle animations"),{},true);
    p.group(tr("Typing and speech"));
    inputControls(p,true);
    p.open("dictation",tr("Dictation"),get(oma("default dictation")),menu("setup.default.dictation"));
    p.open("keys",tr("Keyboard shortcuts"),tr("Search active keybindings"),oma("menu keybindings"),{},true);
}

void more(Page &p) {
    p.group(tr("Omarchy menus"));
    p.open("setup",tr("Setup"),tr("Configuration files, language and security"),menu("setup"));
    p.open("appearance",tr("Appearance"),tr("Branding, backgrounds and layouts"),menu("appearance"));
    p.open("trigger",tr("Tools"),tr("Capture, sharing and diagnostics"),menu("trigger"));
    p.open("install",tr("Install apps"),{},menu("install"));
    p.open("remove",tr("Remove apps"),{},menu("remove"));
    p.open("update",tr("Updates"),{},menu("update"));
    p.open("system",tr("System"),tr("Session and power options"),menu("system"));
    p.open("learn",tr("Learn"),{},menu("learn"));
}

using Builder = void (*)(Page &);
const QList<QPair<QString,Builder>> builders{
    {"overview",overview},{"appearance",appearance},{"desktop",desktop},{"windows",windows},{"notifications",notifications},
    {"network",network},{"devices",devices},{"displays",displays},{"sound",sound},{"input",input},{"power",power},
    {"store",store},{"apps",apps},{"security",security},{"region",region},{"storage",storage},{"accessibility",accessibility},{"system",systemPage},{"more",more}
};
}

QString wallpaperUrl() {
    return QUrl::fromLocalFile(currentWallpaper()).toString();
}

QStringList pageIds() {
    QStringList names;
    for (auto entry : builders)
        names << entry.first;
    return names;
}

Page loadPage(QString name) {
    Page p;
    for (const auto &entry : builders)
        if (entry.first == name)
            entry.second(p);
    return p;
}
