#include "input.h"
#include "inline.h"
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonArray>
#include <QScopeGuard>
#include <QSettings>
#include <QStandardPaths>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QTemporaryDir>
#include <QtTest>

#include "backend.h"
#include "theme.h"
#include "motion.h"
#include "translator.h"

namespace {

bool write(const QString &path, const QByteArray &contents) {
    QFile file(path);
    return file.open(QIODevice::WriteOnly) && file.write(contents) == contents.size();
}

int lines(const QString &path) {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? file.readAll().count('\n') : 0;
}

// The window's item with this objectName. What a Repeater, ListView or Loader
// makes isn't a QObject child of the window, so findChild never finds it; walk
// the items instead. Popups aren't items: find those with findChild.
QQuickItem *item(QQuickItem *from, const QString &name) {
    for (auto *child : from->childItems()) {
        if (child->objectName() == name)
            return child;
        if (auto *found = item(child, name))
            return found;
    }
    return nullptr;
}

// A hyprctl that answers with response.json beside it and counts its calls.
QString fakeHyprctl(const QString &directory) {
    const QString command = directory + "/hyprctl";
    write(command, "#!/bin/bash\necho >> '" + directory.toUtf8() + "/calls'\ncat '" + directory.toUtf8()
                       + "/response.json'\n");
    QFile::setPermissions(command, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    return command;
}

QJsonObject readCatalog(const QString &path) {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(file.readAll()).object() : QJsonObject();
}

// The placeholders in a text, sorted: %1 to %99, and the count (%n, %Ln).
QStringList placeholders(const QString &text) {
    static const QRegularExpression placeholder("%L?(?:[1-9][0-9]?|n)");
    QStringList found;
    for (auto it = placeholder.globalMatch(text); it.hasNext();)
        found << it.next().captured();
    found.sort();
    return found;
}

// Every text the sources hand to qsTr() or tr(), and whether a call passes it
// a count. It walks the code a token at a time, so a string never hides a
// comment or the other way round, C++'s adjacent literals join, and QML's
// single quotes count. A text that isn't a literal can't be in a catalog.
QMap<QString, bool> translatables(const QString &folder, QStringList *problems) {
    QMap<QString, bool> found;
    for (const QFileInfo &info : QDir(folder).entryInfoList({"*.qml", "*.js", "*.cpp", "*.h"}, QDir::Files)) {
        QFile file(info.filePath());
        if (!file.open(QIODevice::ReadOnly))
            continue;
        const QString code = QString::fromUtf8(file.readAll());
        qsizetype i = 0;
        auto literal = [&](QString *text) {
            const QChar quote = code[i++];
            for (; i < code.size() && code[i] != quote; ++i) {
                if (code[i] == '\\' && i + 1 < code.size()) {
                    const QChar escaped = code[++i];
                    const int digits = escaped == 'u' ? 4 : escaped == 'x' ? 2 : 0;
                    bool hex = false;
                    const ushort unit = code.mid(i + 1, digits).toUShort(&hex, 16);
                    if (digits && hex) {
                        *text += QChar(unit);
                        i += digits;
                    } else {
                        *text += escaped == 'n' ? QChar('\n') : escaped == 't' ? QChar('\t') : escaped;
                    }
                } else {
                    *text += code[i];
                }
            }
            ++i;
        };
        auto skipSpace = [&] {
            while (i < code.size() && code[i].isSpace())
                ++i;
        };
        while (i < code.size()) {
            const QChar c = code[i];
            if (code.mid(i, 2) == "//") {
                i = code.indexOf('\n', i);
                if (i < 0)
                    break;
            } else if (code.mid(i, 2) == "/*") {
                i = code.indexOf("*/", i + 2);
                if (i < 0)
                    break;
                i += 2;
            } else if (c == '"' || c == '\'') {
                QString skipped;
                literal(&skipped);
            } else if (c.isLetter() || c == '_') {
                const qsizetype start = i;
                while (i < code.size() && (code[i].isLetterOrNumber() || code[i] == '_'))
                    ++i;
                const QString word = code.mid(start, i - start);
                skipSpace();
                if ((word != "qsTr" && word != "tr") || i >= code.size() || code[i] != '(')
                    continue;
                ++i;
                skipSpace();
                if (i >= code.size() || (code[i] != '"' && code[i] != '\'')) {
                    *problems << info.fileName() + ": not a literal: " + code.mid(start, 40);
                    continue;
                }
                QString text;
                do {
                    literal(&text);
                    skipSpace();
                } while (i < code.size() && code[i] == '"');
                // The arguments after the text, to the call's closing parenthesis.
                int depth = 0, commas = 0;
                while (i < code.size()) {
                    const QChar d = code[i];
                    if (d == '"' || d == '\'') {
                        QString skipped;
                        literal(&skipped);
                        continue;
                    }
                    if (d == '(' || d == '[' || d == '{')
                        ++depth;
                    else if ((d == ')' || d == ']' || d == '}') && depth-- == 0)
                        break;
                    else if (d == ',' && depth == 0)
                        ++commas;
                    ++i;
                }
                found[text] = found.value(text) || commas >= 2;
            } else {
                ++i;
            }
        }
    }
    return found;
}

} // namespace

class OmarchySettingsTests : public QObject {
    Q_OBJECT

private slots:
    void initTestCase() { QQuickStyle::setStyle("Material"); }

    void commandValidation() {
        Page page;
        page.group("Test");
        page.choice("id","Font",{},"A",{"A","B C"},{"printf","%s"});
        QCOMPARE(page.apply("id","B C",false).output,"B C");
        QVERIFY(!page.apply("id","B C; whoami",true).ok());
        QVERIFY(!page.apply("bogus","A",true).ok());
        page.toggle("test","",{},"off",{"printf","%s"},"Confirm",true);
        QVERIFY(!page.apply("test","on",false).ok());
        QCOMPARE(page.apply("test","on",true).output,"off");
        page.slider("volume","",{},42,{"printf","%s"});
        QVERIFY(!page.apply("volume","101",false).ok());
        QCOMPARE(page.apply("volume","0",false).output,"0%");
        page.open("outside","",{},{"true"});
        QVERIFY(!page.apply("outside","",true).ok());
        QVERIFY(!run({"false"}).ok());
        QVERIFY(!run({"omaset-test-invalid-program"}).ok());
        QVERIFY(!run({"sleep","0.25"},10).ok());
    }

    void idleIsAtomic() {
        QTemporaryDir dir;
        auto path = dir.filePath("shell.json");
        QByteArray original = R"({"idle":{"screensaver":150,"lock":360},"custom":[1,2]})";
        QVERIFY(write(path,original));
        QVERIFY(!updateIdle(path,"lock",0).ok());
        QVERIFY(updateIdle(path,"lock",600).ok());
        QCOMPARE(readFile(path+".omaset.bak").toUtf8(),original);
        QCOMPARE(readCatalog(path)["idle"].toObject()["lock"].toInt(),600);
        QCOMPARE(readCatalog(path)["idle"].toObject()["screensaver"].toInt(),150);
        QCOMPARE(readCatalog(path)["custom"].toArray().size(),2);
        QVERIFY(write(path,"broken"));
        QVERIFY(!updateIdle(path,"lock",60).ok());
        QCOMPARE(readFile(path),"broken");
        auto link = dir.filePath("link");
        QVERIFY(QFile::link(path,link));
        QVERIFY(!updateIdle(link,"lock",300).ok());
    }

    void inputIsVerifiedOrRolledBack() {
        QTemporaryDir dir;
        auto path = dir.filePath("input.lua");
        auto ctl = dir.filePath("hyprctl");
        QByteArray original = "-- My custom input\nhl.config({ input = { repeat_rate = 15 } })\n";
        QVERIFY(write(path,original));
        QVERIFY(write(ctl,"#!/bin/bash\nif [[ $1 == -j ]]; then echo '{\"int\":40}'; fi\n"));
        QFile::setPermissions(ctl,QFile::ReadOwner|QFile::ExeOwner);
        QVERIFY(!writeInput(path,"repeat_rate","40; exit",ctl).ok());
        QVERIFY(writeInput(path,"repeat_rate","40",ctl).ok());
        auto updated = readFile(path);
        QVERIFY(updated.startsWith(QString::fromUtf8(original)));
        QCOMPARE(updated.count("-- omaset repeat_rate"),1);
        QVERIFY(!writeInput(path,"repeat_rate","60",ctl).ok());
        QCOMPARE(readFile(path),updated);
        QCOMPARE(readFile(path+".omaset.bak"),updated);
    }

    void inlineEditorChecksSyntaxAndConcurrentChanges() {
        QTemporaryDir tmp;
        const auto file=tmp.filePath("input.lua");
        QVERIFY(Inline::configPath("input","../unsafe").isEmpty());
        QVERIFY(write(file,"a=1"));
        QCOMPARE(Inline::readConfig(file)["text"].toString(),"a=1");
        QVERIFY(!Inline::saveConfig(file,"a=1","a=").ok());
        QVERIFY(!Inline::saveConfig(file,"a=2","a=3").ok());
        QCOMPARE(readFile(file),"a=1");
        QVERIFY(Inline::saveConfig(file,"a=1","a=3").ok());
        QCOMPARE(readFile(file),"a=3");
    }

    void menuNeverExecutesSearchHits() {
        QTemporaryDir dir;
        auto old = qgetenv("OMARCHY_PATH");
        qputenv("OMARCHY_PATH",dir.path().toUtf8());
        QVERIFY(QDir(dir.path()).mkpath("default/omarchy"));
        QVERIFY(write(dir.filePath("default/omarchy/omarchy-menu.jsonc"),
                      "{\n  // Comment\n  \"system\": {\"label\":\"System\"},\n"
                      "  \"system.logout\": {\"label\":\"Log out\",\"action\":\"exit\"},\n}\n"));
        Backend backend;
        backend.translateMenus("en");
        if (old.isNull()) qunsetenv("OMARCHY_PATH"); else qputenv("OMARCHY_PATH",old);
        QCOMPARE(backend.menus().size(),2);
        for (auto item : backend.menus())
            QCOMPARE(item.toMap()["route"].toString(),"system");
    }

    void themeFallsBack() {
        QTemporaryDir dir;
        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QColor("#FFD60A"));
        QCOMPARE(theme.accentForeground(), QColor("black"));
        QVERIFY(!theme.light());
        QCOMPARE(theme.radius(), 0);
    }

    void themeReadsThePalette() {
        QTemporaryDir dir;
        QVERIFY(QDir(dir.path()).mkpath("theme"));
        QVERIFY(write(dir.path() + "/theme/colors.toml", "mode = \"light\"\n"
                                                         "theme_type = \"dark\"\n"
                                                         "accent = \"#112233\"\n"
                                                         "bg = #fafafa # paper\n"
                                                         "foreground = '#202020'\n"
                                                         "color1 = \"#aa0000\"\n"));

        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QColor("#112233"));
        QCOMPARE(theme.accentForeground(), QColor("white"));
        QCOMPARE(theme.background(), QColor("#fafafa"));
        QCOMPARE(theme.foreground(), QColor("#202020"));
        QCOMPARE(theme.colors().value("red").value<QColor>(), QColor("#aa0000"));
        QVERIFY(theme.light());
    }

    void themeAsksHyprlandAgainOnlyWhenItReloads() {
        // The fake Hyprland lives outside the theme directory, whose changes
        // the Theme also follows.
        QTemporaryDir dir, hypr;
        const QString command = fakeHyprctl(hypr.path());
        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":4}"));
        QLocalServer events;
        QVERIFY(events.listen(hypr.filePath("events.sock")));

        // Once on start, and once more when the event socket connects.
        Theme theme(dir.path(), nullptr, command, events.fullServerName());
        QTRY_VERIFY(events.hasPendingConnections());
        QLocalSocket *hyprland = events.nextPendingConnection();
        QTRY_COMPARE(lines(hypr.filePath("calls")), 2);
        QTRY_COMPARE(theme.radius(), 4);

        QVERIFY(write(hypr.filePath("response.json"),
                      R"({"option":"decoration:rounding","int":10}

{"option":"animations:enabled","bool":false})"));
        QTest::qWait(300);
        QCOMPARE(lines(hypr.filePath("calls")), 2);
        // Events arrive in pieces; only a whole configreloaded line counts.
        hyprland->write("activewindow>>kitty,~\nconfigrel");
        hyprland->flush();
        QTest::qWait(100);
        QCOMPARE(lines(hypr.filePath("calls")), 2);
        hyprland->write("oaded>>\n");
        QTRY_COMPARE(theme.radius(), 10);
        QVERIFY(theme.reduceMotion());
        QCOMPARE(lines(hypr.filePath("calls")), 3);
    }

    void themeReachesHyprlandOnceItListens() {
        QTemporaryDir dir, hypr;
        const QString command = fakeHyprctl(hypr.path());
        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":4}"));
        Theme theme(dir.path(), nullptr, command, hypr.filePath("events.sock"));
        QTRY_COMPARE(theme.radius(), 4);

        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":8}"));
        QLocalServer events;
        QVERIFY(events.listen(hypr.filePath("events.sock")));
        QTRY_VERIFY_WITH_TIMEOUT(events.hasPendingConnections(), 5000);
        QTRY_COMPARE(theme.radius(), 8);
    }

    void translatorFallsBackToEnglish() {
        QTemporaryDir dir;
        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("en"));
        QVERIFY(translator.translate("Main", "Save").isNull());
    }

    void translatorFollowsTheLanguageFile() {
        QTemporaryDir dir;
        QVERIFY(write(dir.path() + "/language", "pt-BR\n"));
        QVERIFY(write(dir.path() + "/pt.json", R"({"Save": "Guardar", "Open": "Abrir"})"));
        QVERIFY(write(dir.path() + "/pt-BR.json", R"({"Save": "Salvar"})"));

        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("pt-BR"));
        QCOMPARE(translator.translate("Main", "Save"), QString("Salvar"));
        QCOMPARE(translator.translate("Main", "Open"), QString("Abrir"));
        QVERIFY(translator.translate("Main", "Quit").isNull());
    }

    void translatorSeesAFirstPick() {
        // Before the first pick there is no ~/.config/omarchy to watch.
        QTemporaryDir dir;
        QVERIFY(write(dir.path() + "/da.json", R"({"Save": "Gem"})"));
        Translator translator(dir.path() + "/omarchy/language", dir.path());
        QVERIFY(QDir(dir.path()).mkpath("omarchy"));
        QVERIFY(write(dir.path() + "/omarchy/language", "da\n"));
        QTRY_COMPARE(translator.translate("Main", "Save"), QString("Gem"));
    }

    void translatorPicksPluralForms() {
        QTemporaryDir dir;
        QVERIFY(write(dir.path() + "/language", "ru\n"));
        QVERIFY(write(dir.path() + "/en.json", R"({"%n clips": {"one": "%n clip", "other": "%n clips"},
                                                   "%n files": {"one": "%n file", "other": "%n files"}})"));
        QVERIFY(write(dir.path() + "/ru.json", R"({"%n clips": {"one": "%n клип", "few": "%n клипа", "many": "%n клипов", "other": "%n клипа"}})"));

        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 21), QString("%n клип"));
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 22), QString("%n клипа"));
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 25), QString("%n клипов"));
        // An untranslated counted string falls back to English, with English rules.
        QCOMPARE(translator.translate("Main", "%n files", nullptr, 21), QString("%n files"));
    }

    void englishCatalogListsEveryString() {
        // en.json is what translators work from: every text the sources
        // translate is in it, as itself or, when counted, as its English
        // plural forms, and nothing else is.
        const QString sources = QFileInfo(QFINDTESTDATA("../src/Main.qml")).absolutePath();
        QStringList problems;
        const QMap<QString, bool> used = translatables(sources, &problems);
        const QJsonObject english = readCatalog(sources + "/i18n/en.json");
        for (auto it = used.begin(); it != used.end(); ++it) {
            const QJsonValue value = english.value(it.key());
            if (value.isUndefined())
                problems << "missing from en.json: " + it.key();
            else if (it.value() && (value.toObject().keys() != QStringList{"one", "other"}
                                    || value.toObject().value("other").toString() != it.key()))
                problems << "counted, so needs its one and other forms: " + it.key();
            else if (!it.value() && value.toString() != it.key())
                problems << "should be itself: " + it.key();
        }
        for (const QString &key : english.keys())
            if (!used.contains(key))
                problems << "in en.json but no source translates it: " + key;
        QVERIFY2(problems.isEmpty(), qPrintable(problems.join('\n')));
    }

    void catalogsMatchTheEnglishOne() {
        // A catalog may lack a string (it shows in English meanwhile), but what
        // it has translates something in en.json, with the same placeholders,
        // and a counted string has every form its language uses.
        const QString folder = QFileInfo(QFINDTESTDATA("../src/i18n/en.json")).absolutePath();
        const QJsonObject english = readCatalog(folder + "/en.json");
        QStringList problems;
        for (const QFileInfo &file : QDir(folder).entryInfoList({"*.json"}, QDir::Files)) {
            const QString code = file.completeBaseName();
            const QJsonObject catalog = readCatalog(file.filePath());
            if (catalog.isEmpty())
                problems << code + ": not a JSON object, or empty";
            // Some languages reach a form only at a million ("many" in French).
            QSet<QString> categories{"other", Translator::pluralCategory(code, 1000000)};
            for (long long n = 0; n <= 1000; ++n)
                categories << Translator::pluralCategory(code, n);
            for (auto it = catalog.begin(); it != catalog.end(); ++it) {
                const QString where = code + ": " + it.key() + ": ";
                const QJsonValue source = english.value(it.key());
                if (source.isUndefined()) {
                    problems << where + "not in en.json";
                } else if (source.isString()) {
                    if (!it.value().isString() || it.value().toString().isEmpty())
                        problems << where + "needs a translation";
                    else if (placeholders(it.value().toString()) != placeholders(it.key()))
                        problems << where + "has other placeholders than the English";
                } else {
                    const QJsonObject forms = it.value().toObject();
                    const QStringList wanted = placeholders(source.toObject().value("other").toString());
                    for (const QString &category : categories)
                        if (forms.value(category).toString().isEmpty())
                            problems << where + "needs its " + category + " form";
                    // A form other than "other" may say its number in words.
                    for (auto form = forms.begin(); form != forms.end(); ++form) {
                        const QStringList has = placeholders(form.value().toString());
                        QStringList needed = wanted;
                        if (form.key() != "other")
                            needed.removeIf([&](const QString &p) { return p.endsWith('n') && !has.contains(p); });
                        if (has != needed)
                            problems << where + form.key() + " has other placeholders than the English";
                    }
                }
            }
        }
        QVERIFY2(problems.isEmpty(), qPrintable(problems.join('\n')));
    }

    void catalogTrustBoundaries() {
        const QString card = "<a href=\"https://github.com/painter/omarchy-ocean-theme\" class=\"link\"><img src=\"/assets/themes/ocean.webp\"/><span>Ocean</span></a>";
        auto themes = Catalog::themes(card+card);
        QCOMPARE(themes.size(),1);
        QCOMPARE(themes.first()["id"].toString(),"ocean");
        QCOMPARE(themes.first()["image"].toString(),"https://omarchy.org/assets/themes/ocean.webp");
        for (const auto &invalid : {"../other","ocean;bad","omarchy-..-theme","--option","-x","omarchy-.local-theme"})
            QVERIFY(Catalog::themes(QString(card).replace("omarchy-ocean-theme",invalid)).isEmpty());
        QVERIFY(Catalog::themes(QString(card).replace("github.com","github.com.evil.test")).isEmpty());
        QVERIFY(Catalog::themes(QString(card).replace("/assets/themes/","https://example.com/")).isEmpty());

        const QString sha(40,'a');
        QJsonObject record{{"id","weather.blue"},{"name","Weather"},{"repo","https://github.com/dev/weather"},
            {"repositoryLayout","root-plugin"},{"manifestPath","manifest.json"},{"sourceType","community"},
            {"installAvailable",true},{"installCommand","ignored"},{"upstreamCheckStatus","passed"},
            {"verificationStatus","verified"},{"verificationSnapshotStatus","verified"},
            {"verificationCoverage","snapshot-verified"},{"verificationCommit",sha},
            {"listingValidatedCommit",sha},{"upstreamObservedCommit",sha},{"previewThumbnail","file:///etc/passwd"}};
        auto parse = [&] {
            return Catalog::plugins(QJsonDocument(QJsonObject{{"mode","production"},{"stateSchemaVersion",2},
                {"plugins",QJsonArray{record,record}}}).toJson());
        };
        const auto plugins = parse();
        QCOMPARE(plugins.size(),1);
        QCOMPARE(plugins.first()["sha"].toString(),sha);
        QVERIFY(plugins.first()["image"].toString().isEmpty());
        QVERIFY(!plugins.first().contains("installCommand"));
        record["upstreamObservedCommit"] = QString(40,'b');
        QVERIFY(parse().first()["sha"].toString().isEmpty());
        record["installAvailable"] = false;
        QVERIFY(parse().isEmpty());
        record["installAvailable"] = true;
        record["repo"] = "https://github.com/dev/weather?other";
        QVERIFY(parse().isEmpty());
        QVERIFY(Catalog::plugins("not json").isEmpty());
        QImage sample(80,45,QImage::Format_RGB32);
        sample.fill(Qt::black);
        QCOMPARE(Store().swatches(sample),QStringList{"#000000"});
    }

    void storeWorkflow() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        QMap<QByteArray,QByteArray> saved;
        for (const char *key : {"HOME","PATH","XDG_CACHE_HOME","OMARCHY_PATH"}) {
            saved[key] = qgetenv(key);
            qputenv(key,dir.path().toUtf8());
        }
        auto restore = qScopeGuard([&] {
            for (auto it=saved.cbegin(); it!=saved.cend(); ++it) {
                if (it.value().isNull()) qunsetenv(it.key()); else qputenv(it.key(),it.value());
            }
        });
        QCOMPARE(QDir::homePath(),dir.path());
        QVERIFY(QStandardPaths::writableLocation(QStandardPaths::CacheLocation).startsWith(dir.path()+"/"));
        auto mock = [&](QString name,QByteArray script) {
            auto file = dir.filePath(name);
            QVERIFY(write(file,"#!/bin/sh\n"+script));
            QVERIFY(QFile::setPermissions(file,QFile::ReadOwner|QFile::ExeOwner|QFile::WriteOwner));
        };
        mock("pacman","case \"$1\" in\n"
            "            -Sl) printf 'extra firefox 1\\nomarchy folio 2\\ncustom chromium 1\\n' ;;\n"
            "            -Q) echo 'folio 2' ;;\n"
            "            -Si) printf 'Name : firefox\\nDescription : Browse the web\\nName : folio\\nDescription : Files\\n' ;;\n"
            "        esac");
        mock("sudo","test -t 0 || exit 3; printf '%s\\n' \"$@\" > \"$HOME/args\"; read -r answer; test \"$answer\" = q");
        mock("omarchy-plugin-catalog","echo '[]'");
        mock("curl","case \"$*\" in\n"
            "        *plugins.omarchy.org*) echo '{\"mode\":\"production\",\"stateSchemaVersion\":2,\"plugins\":[{\"id\":\"fox.cloud\",\"repo\":\"https://github.com/fox/cloud\",\"sourceType\":\"community\",\"manifestPath\":\"manifest.json\",\"repositoryLayout\":\"root-plugin\",\"installAvailable\":true,\"installCommand\":\"ignored\",\"upstreamCheckStatus\":\"passed\",\"name\":\"Cloud\"}]}' ;;\n"
            "        *) echo '<a href=\"https://github.com/art/omarchy-ocean-theme\"><img src=\"/assets/themes/ocean.webp\"/><span>Ocean</span></a>' ;;\n"
            "        esac");
        mock("git","for path do :; done\n"
            "            /usr/bin/mkdir -p \"$path\"\n"
            "            echo 'example' > \"$path/colors.toml\"");
        Backend backend([](QString) {return Page{};});
        auto &store = *backend.store();
        QSignalSpy messages(&store,&Store::message);
        QSignalSpy commands(&store,&Store::tool);
        store.load("apps");
        QTRY_VERIFY(!store.busy());
        QCOMPARE(store.search("","all","",1)["total"].toInt(),2);
        QCOMPARE(store.search("","installed","",10)["total"].toInt(),1);
        QCOMPARE(store.search("WEB","arch","",10)["total"].toInt(),1);
        const QString args = dir.filePath("args");
        store.activate("custom/chromium",false,"");
        store.activate("folio",false,"");
        QVERIFY(commands.isEmpty());
        store.activate("firefox",false,"");
        QCOMPARE(commands.takeFirst().first().toStringList(),QStringList({"sudo","pacman","-S","--needed","extra/firefox"}));
        store.activate("folio",true,"");
        QCOMPARE(commands.takeFirst().first().toStringList(),QStringList({"sudo","pacman","-R","folio"}));
        store.load("community");
        QTRY_VERIFY(!store.busy());
        QCOMPARE(store.search("","reviewed","",10)["total"].toInt(),0);
        QCOMPARE(store.search("","other","",10)["total"].toInt(),1);
        store.activate("fox.cloud",false,"");
        QCOMPARE(commands.takeFirst().first().toStringList(),QStringList({"omarchy-plugin-add","https://github.com/fox/cloud"}));
        store.load("themes");
        QTRY_VERIFY(!store.busy());
        QCOMPARE(store.search("","all","",10)["total"].toInt(),1);
        mock("curl","exit 1");
        store.load("themes",true);
        QTRY_VERIFY(!store.busy());
        QVERIFY(!store.notice().isEmpty());
        const QString repo = "https://github.com/art/omarchy-ocean-theme";
        const auto colors = dir.filePath(".config/omarchy/themes/ocean/colors.toml");
        QSignalSpy added(&store,&Store::themeAdded);
        store.activate(repo,false,"");
        QTRY_VERIFY(!store.busy());
        QCOMPARE(added.count(),1);
        QCOMPARE(added.first().first().toString(),"ocean");
        QCOMPARE(readFile(colors),"example");
        QCOMPARE(store.search("","installed","",10)["total"].toInt(),1);
        QVERIFY(write(colors,"keep me"));
        store.activate(repo,false,"");
        QVERIFY(messages.last().at(1).toBool());
        QCOMPARE(readFile(colors),"keep me");

        // The real window must filter using the focused field and leave
        // installation to an explicit action on the listing page.
        Translator translator(dir.filePath("language"));
        Theme theme(dir.path());
        QQmlApplicationEngine engine;
        engine.rootContext()->setContextProperty("translator",&translator);
        engine.rootContext()->setContextProperty("theme",&theme);
        engine.rootContext()->setContextProperty("backend",&backend);
        backend.select("store");
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window && QTest::qWaitForWindowExposed(window));
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));
        auto *root = window->contentItem();
        QTRY_VERIFY(item(root,"pick-folio") && item(root,"pick-folio")->isVisible());
        QVERIFY(!item(root,"nav-store")->isVisible());
        auto click = [&](const QString &name) {
            auto *control = item(root,name);
            QVERIFY2(control && control->isVisible(),qPrintable(name));
            QVERIFY(QMetaObject::invokeMethod(control,"click"));
        };
        window->resize(620,480);
        auto *discover = item(root,"discoverPage");
        QVERIFY(discover);
        QTRY_VERIFY(discover->property("contentHeight").toReal()>discover->height());
        QTRY_COMPARE(discover->width(),620);
        const auto wheel = [=](int angle, int pixels = 0) {
            const auto pos = discover->mapToScene(QPointF(100,100));
            QWheelEvent event(pos,window->mapToGlobal(pos),QPoint(0,pixels),QPoint(0,angle),
                              Qt::NoButton,Qt::NoModifier,Qt::NoScrollPhase,false);
            QCoreApplication::sendEvent(window,&event);
        };
        wheel(-120);
        QCOMPARE(discover->property("contentY").toReal(),144.);
        wheel(0,8);
        QCOMPARE(discover->property("contentY").toReal(),120.);
        wheel(120);
        QCOMPARE(discover->property("contentY").toReal(),0.);
        QTest::keyClick(window,Qt::Key_PageDown);
        QTRY_VERIFY(discover->property("contentY").toReal()>0);
        const auto offset = discover->property("contentY");
        click("pick-folio");
        QTRY_VERIFY(item(root,"listingPage"));
        QCOMPARE(item(root,"storeAction")->property("text").toString(),"Remove");
        QTest::keyClick(window,Qt::Key_Escape);
        QTRY_VERIFY(!item(root,"listingPage"));
        QCOMPARE(discover->property("contentY"),offset);
        QTest::keyClick(window,Qt::Key_PageUp);
        click("discover-apps");
        QTRY_COMPARE(item(root,"storeGrid")->property("count").toInt(),1);
        click("collectionBack");
        QTRY_VERIFY(discover->isVisible());
        window->resize(1120,822);
        QTest::keyClick(window,Qt::Key_1,Qt::ControlModifier);
        QTRY_VERIFY(item(root,"storeGrid")->isVisible());
        QTRY_COMPARE(item(root,"storeGrid")->property("count").toInt(),2);
        QTest::keyClick(window,Qt::Key_L,Qt::ControlModifier);
        for (char c : QByteArray("firefox")) QTest::keyClick(window,c);
        QTRY_COMPARE(item(root,"storeGrid")->property("count").toInt(),1);
        QTest::keyClick(window,Qt::Key_Return);
        QTRY_VERIFY(item(root,"listingPage") && item(root,"listingPage")->isVisible());
        QVERIFY(!QFileInfo::exists(args));
        QTRY_VERIFY(item(root,"storeAction"));
        auto *button = item(root,"storeAction");
        QCOMPARE(button->property("text").toString(),"Install");
        QVERIFY(QMetaObject::invokeMethod(button,"click"));
        QTRY_COMPARE(readFile(args),"pacman\n-S\n--needed\nextra/firefox");
        auto *terminal=window->findChild<QObject*>("terminalSheet");
        QVERIFY(terminal);
        QTRY_VERIFY(terminal->property("opened").toBool() && terminal->property("running").toBool());
        QTest::keyClick(window,Qt::Key_Q);
        QTest::keyClick(window,Qt::Key_Return);
        QTRY_VERIFY(!terminal->property("running").toBool());
        QCOMPARE(terminal->property("outcome").toString(),"Finished");
        click("terminalDone");
        QTRY_VERIFY(!terminal->property("visible").toBool() && !store.busy());
        click("listingBack");
        QTRY_VERIFY(!item(root,"listingPage"));
        QCOMPARE(item(root,"storeSearch")->property("text").toString(),"firefox");
        QCOMPARE(item(root,"storeGrid")->property("count").toInt(),1);
        QTest::keyClick(window,Qt::Key_2,Qt::ControlModifier);
        QTRY_VERIFY(!store.busy());
        QCOMPARE(item(root,"storeGrid")->property("count").toInt(),0);
        QTest::keyClick(window,Qt::Key_0,Qt::ControlModifier);
        QTRY_VERIFY(item(root,"feature-themes")->isVisible());
        click("leaveStore");
        QTRY_COMPARE(backend.current(),"overview");
        QTRY_VERIFY(item(root,"nav-store")->isVisible());
        QTRY_VERIFY(!backend.loading());
        click("nav-store");
        QTRY_COMPARE(backend.current(),"store");
        QTRY_VERIFY(!store.busy());
        QTest::keyClick(window,Qt::Key_Escape);
        QTRY_COMPARE(backend.current(),"overview");
        QTRY_VERIFY(!backend.loading());
    }

    void themeAndLayoutPreviews() {
        QTemporaryDir dir;
        Translator translator(dir.filePath("language"));
        Theme theme(dir.path());
        std::atomic<int> backgrounds{0}, themeChanges{0}, layouts{0}, edges{0}, corners{0};
        Backend backend([&](QString name) {
            Page page;
            if (name == "appearance") {
                QVariantList cards;
                for (QString id : {"first","second","third","fourth","fifth","sixth"}) {
                    QVariantMap colors{{"background","#eeeeee"},{"foreground","#222222"},{"accent","#123456"}};
                    cards.append(QVariantMap{{"id",id},{"name",id},{"image",""},{"colors",colors},
                                             {"palette",QStringList{"#123456","#777777"}},{"light",true},{"onAccent","#ffffff"}});
                }
                page.appearance = {{"name","first"},{"id","first"},{"cards",cards}};
                page.appearance["backgrounds"] = QVariantList{QVariantMap{{"name","Moon"},{"id","moon"},{"image",""}}};
                page.actions["background"] = {{"moon"},[&](QString) { ++backgrounds; return Result{}; },{}};
                page.actions["theme"] = {{"second"},[&](QString) { ++themeChanges; return Result{}; },{}};
            } else if (name == "windows") {
                page.group("Window manager");
                page.choice("layout","Layout",{},"dwindle",{"dwindle","floating","scrolling"},{"true"});
                page.choice("corners","Corners",{},"sharp",{"sharp","rounded"},{"true"});
                page.actions["corners"].run = [&](QString id) {
                    if (id=="rounded") ++corners;
                    return Result{};
                };
                page.actions["layout"].run = [&](QString id) {
                    if (id=="floating") ++layouts;
                    return Result{};
                };
            } else {
                page.group("Dock");
                page.choice("dockPosition","Position",{},"left",{"bottom","left","right"},{"true"});
                page.actions["dockPosition"].run = [&](QString edge) {
                    if (edge=="right") ++edges;
                    return Result{};
                };
            }
            return page;
        });
        QStringList warnings;
        QQmlApplicationEngine engine;
        connect(&engine, &QQmlEngine::warnings, this, [&](const QList<QQmlError> &errors) {
            for (const auto &error : errors)
                warnings << error.toString();
        });
        engine.rootContext()->setContextProperty("translator",&translator);
        engine.rootContext()->setContextProperty("theme",&theme);
        engine.rootContext()->setContextProperty("backend",&backend);
        backend.select("appearance");
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));
        auto *root = window->contentItem();
        auto click = [&](const QString &name) {
            // Wait for Qt Quick to lay out newly visible buttons before hit testing.
            QSignalSpy rendered(window,&QQuickWindow::frameSwapped);
            window->update();
            QTRY_VERIFY(!rendered.empty());
            auto *target = item(root,name);
            QVERIFY2(target && target->isVisible() && target->isEnabled(),qPrintable(name));
            QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,
                              target->mapToScene(target->boundingRect().center()).toPoint());
        };
        QTRY_VERIFY(item(root,"theme-second"));
        QVERIFY(!item(root,"theme-sixth"));
        QTest::keyClick(window,Qt::Key_Left,Qt::ControlModifier);
        QTRY_VERIFY(item(root,"theme-sixth"));
        QCOMPARE(window->property("previewId").toString(),"sixth");
        QTest::keyClick(window,Qt::Key_Right,Qt::ControlModifier);
        QVERIFY(window->property("previewId").toString().isEmpty());
        QVERIFY(!item(root,"theme-sixth"));
        click("theme-second");
        QCOMPARE(window->property("previewId").toString(),"second");
        click("theme-first");
        QCOMPARE(window->color(),theme.background());
        click("allThemes");
        QTRY_VERIFY(item(root,"theme-sixth"));
        click("theme-second");
        QCOMPARE(window->property("previewId").toString(),"second");
        QCOMPARE(window->color(),QColor("#eeeeee"));
        QCOMPARE(themeChanges.load(),0);
        click("cancelTheme");
        QCOMPARE(window->color(),theme.background());
        QTest::keyClick(window,Qt::Key_Right,Qt::ControlModifier);
        QCOMPARE(window->property("previewId").toString(),"second");
        QTest::keyClick(window,Qt::Key_Escape);
        QCOMPARE(window->color(),theme.background());
        QCOMPARE(themeChanges.load(),0);
        click("theme-second");
        click("applyTheme");
        QTRY_COMPARE(themeChanges.load(),1);
        QTRY_VERIFY(!backend.busy() && !backend.loading());
        click("wallpapersTab");
        QTRY_VERIFY(item(root,"background-moon"));
        click("background-moon");
        QCOMPARE(backgrounds.load(),0);
        click("applyTheme");
        QTRY_COMPARE(backgrounds.load(),1);
        QTRY_VERIFY(!backend.busy() && !backend.loading());
        click("themesTab");
        click("librarySearch");
        for (char c : QByteArray("six")) QTest::keyClick(window,c);
        QTRY_COMPARE(item(root,"themeGrid")->property("count").toInt(),1);
        QTest::keyClick(window,Qt::Key_Return);
        QCOMPARE(window->property("previewId").toString(),"sixth");
        click("nav-windows");
        QTRY_VERIFY(item(root,"layout-floating"));
        QCOMPARE(window->color(),theme.background());
        click("layout-floating");
        QTRY_COMPARE(layouts.load(),1);
        QTRY_VERIFY(!backend.busy() && !backend.loading());
        auto *sample = item(root,"corners-rounded");
        auto *drawing = item(root,"diagram-dwindle");
        QVERIFY(sample && drawing);
        QCOMPARE(drawing->property("rounding").toInt(),0);
        QTest::mouseMove(window,sample->mapToScene(sample->boundingRect().center()).toPoint());
        QTRY_COMPARE(drawing->property("rounding").toInt(),5);
        QTest::mouseMove(window,QPoint(5,5));
        QTRY_COMPARE(drawing->property("rounding").toInt(),0);
        sample->forceActiveFocus(Qt::TabFocusReason);
        QTRY_COMPARE(drawing->property("rounding").toInt(),5);
        QCOMPARE(corners.load(),0);
        QTest::keyClick(window,Qt::Key_Return);
        QTRY_COMPARE(corners.load(),1);
        QTRY_VERIFY(!backend.busy() && !backend.loading());
        window->resize(510,580);
        QTRY_VERIFY(!item(root,"corners-rounded"));
        QTRY_COMPARE(drawing->property("rounding").toInt(),0);
        click("row-corners");
        auto *picker = window->findChild<QObject *>("picker");
        QTRY_VERIFY(picker->property("opened").toBool());
        QTest::keyClick(window,Qt::Key_Escape);
        QTRY_VERIFY(!picker->property("visible").toBool());
        QCOMPARE(corners.load(),1);
        window->resize(1120,822);
        click("nav-desktop");
        window->resize(510,580);
        QTRY_VERIFY(item(root,"dockPosition-right"));
        QVERIFY(!item(root,"dockPosition-top"));
        click("dockPosition-right");
        QTRY_COMPARE(edges.load(),1);
        QTRY_VERIFY(!backend.busy() && !backend.loading());
        QVERIFY2(warnings.isEmpty(),qPrintable(warnings.join('\n')));
    }

    void windowLoadsAndAnswersTheKeyboard() {
        // Isolate wallpaper reads too. A live theme switch replaces the entire
        // backgrounds folder while the renderer may still be decoding it.
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const auto home = qgetenv("HOME");
        qputenv("HOME",dir.path().toUtf8());
        auto state = qgetenv("XDG_STATE_HOME");
        qputenv("XDG_STATE_HOME",dir.path().toUtf8());
        auto restoreState = qScopeGuard([state,home] {
            if (home.isNull()) qunsetenv("HOME");
            else qputenv("HOME",home);
            if (state.isNull()) qunsetenv("XDG_STATE_HOME");
            else qputenv("XDG_STATE_HOME",state);
        });
        QVERIFY(currentDir().startsWith(dir.path()+"/"));
        QVERIFY(Glass::path().startsWith(dir.path()+"/"));
        const auto profile = Motion::read().path;
        QVERIFY(profile.startsWith(dir.path()+"/"));
        QVERIFY(QDir().mkpath(QFileInfo(profile).absolutePath()));
        QVERIFY(write(profile,"liquid\n"));
        Translator translator(dir.path() + "/language");
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());
        std::atomic<int> calls{0};
        std::atomic<int> volume{45};
        std::atomic<bool> muted{false};
        Backend backend([&](QString name) {
            Page page;
            page.group(name);
            if (name=="overview") {
                page.toggle("wifi","Wi-Fi",{},"on",{"true"},"Disconnect?");
                page.toggle("source.mute","Mute microphone",{},muted ? "on" : "off",{"true"});
                page.actions["source.mute"].run = [&](QString v) { muted = v=="on"; return Result{}; };
                page.slider("sink.volume","Volume",{},volume,{"true"});
                page.actions["sink.volume"].run = [&](QString v) { volume = v.toInt(); return Result{}; };
                return page;
            }
            page.choice("demo","Demo",{},"A",{"A","B"},{"true"},{},"Continue?");
            page.toggle("switch","Switch",{},"off",{"true"});
            page.actions["switch"].run = [&](QString) { ++calls; return Result{}; };
            page.actions["demo"].run = [&](QString) { ++calls; return Result{}; };
            if (name=="sound")
                page.slider("volume","Volume",{},45,{"true"});
            if (name=="input") {
                for (int i=0; i<14; ++i) page.info(QString::number(i),"");
                page.toggle("scroll","Natural scrolling",{},"off",{"true"});
            }
            page.info("Unavailable",{});
            if (name=="windows") {
                page.group("Motion");
                page.choice("motionProfile","Motion profile",{},"liquid",{"liquid","drift","quiet","original"},
                            {"true"},{"Liquid","Drift","Quiet","Original"},"Reload Hyprland?");
                page.actions["motionProfile"].run = [&](QString) { ++calls; return Result{}; };
            }
            return page;
        });
        backend.select("appearance");

        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine, &QQmlEngine::warnings, this, [&](const QList<QQmlError> &errors) {
            for (const auto &error : errors)
                warnings << error.toString();
        });
        engine.rootContext()->setContextProperty("translator", &translator);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));

        auto *root = window->contentItem();
        auto click = [&](QQuickItem *control) {
            QVERIFY(control);
            QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,control->mapToScene(control->boundingRect().center()).toPoint());
        };
        QTRY_VERIFY(item(root,"row-demo"));
        // The Settings layout is independent of desktop motion and shared glass.
        QCOMPARE(window->property("styleIndex").toInt(),0);
        QVERIFY(!window->property("liquid").toBool());
        const auto rail = window->property("rail").toInt();
        auto selectStyle = [&](const QString &name, int index) {
            QSignalSpy rendered(window,&QQuickWindow::frameSwapped);
            window->update();
            QTRY_VERIFY(!rendered.empty());
            click(item(root,"style-"+name));
            QTRY_COMPARE(window->property("styleIndex").toInt(),index);
        };
        selectStyle("urban",2);
        QVERIFY(window->property("rail").toInt()<rail);
        const auto path = dir.filePath("omaset/interface.ini");
        QTRY_COMPARE(QSettings(path,QSettings::IniFormat).value("layoutName").toString(),"urban");
        selectStyle("editorial",1);
        QVERIFY(window->property("rail").toInt()>rail);
        selectStyle("victorian",3);
        click(item(root,"glassPanels"));
        QTRY_VERIFY(window->property("liquid").toBool());
        QCOMPARE(window->property("styleIndex").toInt(),3);
        click(item(root,"glassPanels"));
        QTRY_VERIFY(!window->property("liquid").toBool());
        selectStyle("everyday",0);
        QCOMPARE(backend.motionProfile(),"liquid");
        QVERIFY(!QFileInfo::exists(Glass::path()));
        auto *glass = window->findChild<QObject *>("glassSheet");
        QVERIFY(glass);
        auto selectTab = [&](int tab) {
            QSignalSpy frame(window,&QQuickWindow::frameSwapped);
            click(item(root,"glass-tab-"+QString::number(tab)));
            QTRY_VERIFY(!frame.isEmpty());
        };
        auto openGlass = [&] {
            QTest::keyClick(window,Qt::Key_G,Qt::ControlModifier);
            QTRY_VERIFY(glass->property("opened").toBool());
        };
        openGlass();
        auto *lens = item(root,"glass-sample");
        QVERIFY(lens);
        auto start = lens->x();
        lens->forceActiveFocus();
        QTest::keyClick(window,Qt::Key_Right);
        QVERIFY(lens->x()>start);
        const auto grip = lens->mapToScene(lens->boundingRect().center()).toPoint();
        const auto end = grip-QPoint(120,0);
        QTest::mousePress(window,Qt::LeftButton,Qt::NoModifier,grip);
        QTest::mouseMove(window,grip-QPoint(30,0));
        QTest::mouseMove(window,end);
        QVERIFY(lens->property("pressed").toBool());
        QVERIFY(lens->x()<start);
        if (window->property("moving").toBool())
            QVERIFY(lens->width()>lens->property("restWidth").toDouble());
        QTest::mouseRelease(window,Qt::LeftButton,Qt::NoModifier,end);
        QTRY_VERIFY(qAbs(lens->property("velocity").toDouble())<0.01);
        QVERIFY(lens->x()<start);
        click(item(root,"previewPanels"));
        QTRY_VERIFY(window->property("liquid").toBool());
        selectTab(0);
        click(item(root,"look-1"));
        QCOMPARE(window->property("glass").toMap()["accent"].toInt(),0xefbe70+1);
        selectTab(1);
        click(item(root,"glass-preset-3"));
        QCOMPARE(window->property("glass").toMap()["reflection"].toInt(),96);
        QTest::keyClick(window,Qt::Key_Escape);
        QTRY_VERIFY(!glass->property("visible").toBool());
        QVERIFY(!window->property("liquid").toBool());
        QCOMPARE(backend.glass(),Glass::defaults());
        QVERIFY(!QFileInfo::exists(Glass::path()));
        openGlass();
        selectTab(1);
        click(item(root,"glass-preset-0"));
        QCOMPARE(window->property("glass").toMap()["blur"].toInt(),12);
        auto *blur = item(root,"glass-blur");
        QVERIFY(blur);
        blur->forceActiveFocus();
        QTest::keyClick(window,Qt::Key_Right);
        selectTab(2);
        auto *spectrum = item(root,"glass-spectrum");
        QVERIFY(spectrum && spectrum->width()>200);
        click(spectrum);
        QVERIFY(window->property("glass").toMap()["dye"].toInt()>0);
        click(item(root,"glass-tint-3"));
        click(item(root,"color-accent"));
        auto *hex = item(root,"glass-hex");
        QVERIFY(hex);
        hex->forceActiveFocus();
        QTest::keyClick(window,Qt::Key_A,Qt::ControlModifier);
        for (char c : QByteArray("02a9ff")) QTest::keyClick(window,c);
        click(item(root,"glass-apply"));
        QTRY_VERIFY(!glass->property("visible").toBool());
        QTRY_VERIFY(!backend.busy() && !backend.loading());
        QCOMPARE(Glass::read()["blur"].toInt(),13);
        QCOMPARE(Glass::read()["tint"].toInt(),3);
        QCOMPARE(Glass::read()["accent"].toInt(),0x02a9ff+1);
        QVERIFY(!Glass::save(Glass::defaults(),Glass::defaults()).ok());
        openGlass();
        click(item(root,"glass-reset"));
        QTRY_VERIFY(item(root,"glass-apply")->isEnabled());
        click(item(root,"glass-apply"));
        QTRY_VERIFY(!glass->property("visible").toBool());
        QTRY_VERIFY(!backend.busy() && !backend.loading());
        QCOMPARE(Glass::read(),Glass::defaults());
        click(item(root,"row-demo"));
        auto *picker = window->findChild<QObject *>("picker");
        QTRY_VERIFY(picker->property("opened").toBool());
        QTest::keyClick(window,Qt::Key_Down,Qt::ControlModifier);
        QCOMPARE(backend.current(),"appearance");
        QTest::keyClick(window, Qt::Key_Down);
        QTest::keyClick(window, Qt::Key_Return);
        auto *confirm = window->findChild<QObject *>("confirm");
        QTRY_VERIFY(confirm->property("opened").toBool());
        QTest::keyClick(window,Qt::Key_Escape);
        QTRY_VERIFY(!confirm->property("visible").toBool());
        QCOMPARE(calls.load(),0);
        click(item(root,"row-switch"));
        QTRY_COMPARE(calls.load(),1);
        QTRY_VERIFY(!backend.loading() && !backend.busy());
        QTest::keyClick(window, Qt::Key_F, Qt::ControlModifier);
        QTRY_VERIFY(!backend.indexing());
        for (auto id : pageIds())
            if (id!="overview" && id!="store") QVERIFY(backend.controls().contains(id));
        for (char c : QByteArray("volume")) QTest::keyClick(window,c);
        QCOMPARE(item(root,"search")->property("text").toString(),"volume");
        QTest::keyClick(window,Qt::Key_Return);
        QTRY_COMPARE(backend.current(),"sound");
        QTRY_VERIFY(window->activeFocusItem() && window->activeFocusItem()->property("row").toMap()["id"]=="volume");
        backend.select("overview");
        QTRY_VERIFY(!backend.loading());
        QTRY_VERIFY(item(root,"quick-wifi") && item(root,"quick-wifi")->isEnabled());
        QVERIFY(!item(root,"quick-bluetooth")->isEnabled());
        click(item(root,"quick-wifi"));
        QTRY_VERIFY(confirm->property("opened").toBool());
        QTest::keyClick(window,Qt::Key_Escape);
        QTRY_VERIFY(!confirm->property("visible").toBool());
        click(item(root,"quick-source.mute"));
        QTRY_VERIFY(muted.load());
        QTRY_VERIFY(!backend.busy() && !backend.loading());
        auto *level = item(root,"quick-sink.volume");
        QVERIFY(level && level->isEnabled());
        level->forceActiveFocus();
        QTest::keyClick(window,Qt::Key_Right);
        QTRY_COMPARE(volume.load(),46);
        QTRY_VERIFY(!backend.busy() && !backend.loading());
        // The lens follows the drag without issuing intermediate device
        // commands or jumping back to the old reading on release.
        level = item(root,"quick-sink.volume");
        QVERIFY(level);
        auto trackPoint = [level](double fraction) {
            return level->mapToScene({level->width()*fraction, level->height()/2}).toPoint();
        };
        QTest::mousePress(window,Qt::LeftButton,Qt::NoModifier,trackPoint(.46));
        QTest::mouseMove(window,trackPoint(.72));
        QVERIFY(level->property("pressed").toBool());
        QCOMPARE(volume.load(),46);
        QTest::mouseRelease(window,Qt::LeftButton,Qt::NoModifier,trackPoint(.72));
        const int released = qRound(level->property("value").toDouble());
        QVERIFY(released > 65 && released < 80);
        QTRY_COMPARE(volume.load(),released);
        QTRY_VERIFY(!backend.busy() && !backend.loading());
        QCOMPARE(item(root,"quick-sink.volume")->property("value").toInt(),released);
        click(item(root,"open-bluetooth"));
        QTRY_COMPARE(backend.current(),"devices");
        QTest::keyClick(window,Qt::Key_F,Qt::ControlModifier);
        for (char c : QByteArray("drift")) QTest::keyClick(window,c);
        QTest::keyClick(window,Qt::Key_Return);
        QTRY_COMPARE(backend.current(),"windows");
        QTRY_VERIFY(item(root,"motion-liquid") && item(root,"motion-liquid")->hasActiveFocus());
        click(item(root,"motion-drift"));
        QTRY_VERIFY(confirm->property("opened").toBool());
        QCOMPARE(confirm->property("value").toString(),"drift");
        QTest::keyClick(window,Qt::Key_Escape);
        QTRY_VERIFY(!confirm->property("visible").toBool());
        QCOMPARE(calls.load(),1);
        window->resize(580,520);
        QTRY_VERIFY(window->property("compact").toBool());
        QTest::keyClick(window,Qt::Key_F,Qt::ControlModifier);
        for (char c : QByteArray("battery")) QTest::keyClick(window,c);
        QCOMPARE(item(root,"search")->property("text").toString(),"battery");
        QTest::keyClick(window,Qt::Key_Return);
        QTRY_COMPARE(backend.current(),"power");
        QTRY_VERIFY(!backend.loading());
        // Search both across sections and on an already instantiated page.
        for (int pass=0; pass<2; ++pass) {
            QTest::keyClick(window,Qt::Key_F,Qt::ControlModifier);
            for (char c : QByteArray("natural")) QTest::keyClick(window,c);
            QTest::keyClick(window,Qt::Key_Return);
            QTRY_VERIFY(item(root,"row-scroll") && item(root,"row-scroll")->hasActiveFocus());
            auto *target = item(root,"row-scroll");
            QTRY_VERIFY(target->mapToScene({0,target->height()}).y()<=window->height()+1);
            QCOMPARE(calls.load(),1);
        }
        QTest::keyClick(window,Qt::Key_F,Qt::ControlModifier);
        for (char c : QByteArray("refraction")) QTest::keyClick(window,c);
        QTest::keyClick(window,Qt::Key_Return);
        QTRY_VERIFY(glass->property("opened").toBool());
        QTRY_VERIFY(item(root,"glass-refraction")->hasActiveFocus());
        QTest::keyClick(window,Qt::Key_Escape);
        QTRY_VERIFY(!glass->property("visible").toBool());
        for (auto name : pageIds()) {
            backend.select(name);
            QTRY_VERIFY(!backend.loading());
            if (name=="store") QTRY_VERIFY(item(root,"feature-themes"));
            else if (name=="overview") QTRY_VERIFY(item(root,"overview-appearance"));
            else QVERIFY(item(root,"row-demo"));
            auto *icon = item(root,"pageIcon");
            QVERIFY(icon);
            QCOMPARE(icon->property("name").toString(),name);
            QTRY_COMPARE(icon->property("status").toInt(),1); // Image.Ready
        }
        auto *help = window->findChild<QObject *>("help");
        QTest::keyClick(window, '?');
        QTRY_VERIFY(help->property("opened").toBool());
        // A Material popup animates out: `opened` drops at once, `visible` after.
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!help->property("visible").toBool());

        QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
        QCoreApplication::removeTranslator(&translator);
    }
};

QTEST_MAIN(OmarchySettingsTests)
#include "omaset_tests.moc"
