import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "glyphs.js" as Glyphs

ApplicationWindow {
    id: win
    width: 1120
    height: 822
    minimumWidth: 500
    minimumHeight: 420
    visible: true
    title: qsTr("Omarchy Settings")
    color: bg
    Material.theme: hasPreviewColors ? (preview.light ? Material.Light : Material.Dark) : theme.light ? Material.Light : Material.Dark
    Material.accent: accent
    Material.background: bg
    Material.foreground: fg

    readonly property bool rtl: translator.rightToLeft
    readonly property int fs: backend.textSize + 2
    readonly property bool compact: width < 765 + (fs-14)*16
    readonly property int rail: Math.min(width*0.72, Math.max(264, fs*18.4))
    // A preview is entirely local to this window. Only Apply changes the desktop.
    property string previewId: ""
    property string addedTheme: ""
    readonly property var cards: look.cards || []
    property bool wallpapers: false
    readonly property var collection: wallpapers ? look.backgrounds || [] : cards
    readonly property string activeId: (wallpapers ? look.activeBackground : look.id) || ""
    readonly property var candidate: previewId && previewId !== activeId ? collection.find(c => c.id === previewId) : null
    readonly property var preview: wallpapers ? null : candidate
    readonly property bool hasPreviewColors: !!preview?.colors?.background
    readonly property var colors: hasPreviewColors ? preview.colors : theme.colors
    readonly property color bg: colors.background || theme.background
    readonly property bool light: hasPreviewColors ? preview.light : theme.light
    readonly property color fill: light ? "#39393d" : "#e6e6e8"
    readonly property color contrast: light ? "#fafafa" : "#1c1c1e"
    readonly property color fg: Qt.tint(colors.foreground || theme.foreground,Qt.alpha(fill,0.66))
    readonly property color accent: colors.accent || fg
    readonly property color accentInk: hasPreviewColors ? preview.onAccent : theme.accentForeground
    readonly property color strong: light ? "#242426" : "#f4f4f5"
    readonly property color surface: colors.dark_background || Qt.tint(bg,Qt.alpha(fg,0.07))
    readonly property color soft: light ? "#55555a" : "#c0c0c4"
    readonly property color panel: Qt.alpha(Qt.tint(bg, Qt.alpha(contrast,0.53)),0.68)
    readonly property color edge: Qt.alpha(strong,0.14)
    readonly property color hover: Qt.tint(bg, Qt.alpha(fg,0.10))
    readonly property color selected: Qt.tint(bg, Qt.alpha(accent,0.14))
    readonly property string uiFont: "sans-serif"
    readonly property var tints: ["transparent","#72a5ff","#aa83ff","#ed79ac","#ea9260","#dbbd53","#48be99"]
    readonly property var glass: glassSheet.visible ? editor.draft : backend.glass
    readonly property int curve: liquid ? Math.round(11+glass.roundness*0.14) : 18
    readonly property real panelRadius: liquid ? 12+glass.roundness*0.42 : 33
    readonly property url wallSource: candidate?.image || backend.wallpaper || fallbackLandscape.source
    readonly property bool liquid: backend.motionProfile === "liquid"
    readonly property bool moving: !theme.reduceMotion && (liquid || backend.motionProfile === "drift")
    readonly property bool shaders: root.GraphicsInfo.api === GraphicsInfo.OpenGL || root.GraphicsInfo.api === GraphicsInfo.Vulkan
    readonly property alias paper: wallpaperTexture
    function paperCrop(w,h) {
        const ratio=(w/Math.max(1,h))*(paper.implicitHeight/Math.max(1,paper.implicitWidth))
        return Qt.vector2d(Math.min(1,ratio),Math.min(1,1/Math.max(0.001,ratio)))
    }
    property real paperStrength: wallpaperTexture.status === Image.Ready ? 1 : 0
    Behavior on paperStrength { enabled: win.moving; NumberAnimation { duration: 170 } }
    readonly property string query: search.text.trim().toLowerCase()
    readonly property bool searching: query !== ""
    readonly property var look: backend.page.appearance
    readonly property bool appearance: backend.current === "appearance" && !!look.cards
    readonly property bool typing: search.activeFocus || libraryFiltering || !!market?.typing
    readonly property StoreView market: storeLoader.item as StoreView
    property string storeStart: "discover"
    property string returnSection: "overview"
    readonly property bool inStore: backend.current === "store"
    function openStore(section) {
        storeStart = section
        go("store")
    }
    function reload() {
        if (market) market.reload(true)
        else backend.refresh()
    }
    property Item sampleChoice: null
    property bool expanded: false
    readonly property ThemeLibrary studio: library.item as ThemeLibrary
    readonly property bool libraryFiltering: !!studio?.typing
    property bool drawer: false
    property bool smallSearch: false
    property bool hasFocusBefore: false
    font.family: uiFont
    font.pixelSize: fs

    readonly property var sections: [
        [ "overview",qsTr("Overview"),qsTr("Quick controls and shortcuts") ],
        [ "appearance",qsTr("Appearance"),qsTr("Themes, wallpaper, font, text size, app icons"),qsTr("Desktop") ],
        [ "desktop",qsTr("Bar & dock"),qsTr("Position, visibility, clock format, background, plugins") ],
        [ "windows",qsTr("Windows"),qsTr("Gaps, corners, opacity, workspace layout, animations, blur") ],
        [ "notifications",qsTr("Notifications"),qsTr("Do not disturb, history, reminders") ],
        [ "network",qsTr("Network"),qsTr("Wi-Fi, Ethernet, DNS, VPN, speed test"),qsTr("Hardware") ],
        [ "devices",qsTr("Bluetooth & printers"),qsTr("Pair devices, print queues") ],
        [ "displays",qsTr("Displays"),qsTr("Screen, brightness, resolution, scale, rotation, night light") ],
        [ "sound",qsTr("Sound"),qsTr("Audio, volume, mute, microphone, mixer") ],
        [ "input",qsTr("Keyboard & mouse"),qsTr("Touchpad, touchscreen, shortcuts, natural scrolling, sensitivity, tap to click, layout") ],
        [ "power",qsTr("Power & battery"),qsTr("Power profile, stay awake, idle, screensaver, lock") ],
        [ "apps",qsTr("Applications"),qsTr("Default browser, terminal, editor, install, remove, startup"),qsTr("System") ],
        [ "security",qsTr("Privacy & security"),qsTr("Account, user, password, camera, fingerprint, SSH") ],
        [ "region",qsTr("Time & language"),qsTr("Date, clock, region, time zone, formats") ],
        [ "storage",qsTr("Storage"),qsTr("Disk usage, home folder, snapshots, backup") ],
        [ "accessibility",qsTr("Accessibility"),qsTr("Reduce motion, text size, key repeat, dictation") ],
        [ "system",qsTr("About & updates"),qsTr("System monitor, hostname, CPU, memory, kernel, firmware") ],
        [ "more",qsTr("More settings"),qsTr("All Omarchy menus and advanced tools") ],
        [ "store",qsTr("Store"),qsTr("Install apps, plugins and themes") ]
    ]
    readonly property int selectedIndex: Math.max(0,sections.findIndex(s => s[0] === backend.current))
    function matches(value) {
        let normalized = value.toLowerCase().replace(/[- &]/g,"")
        return query.split(" ").every(part => normalized.includes(part.replace(/[- &]/g,"")))
    }
    readonly property var hits: {
        if (!searching) return []
        let items = []
        if (matches([qsTr("Glass style"),qsTr("Background blur"),qsTr("Transparency"),qsTr("Reflections"),
                     qsTr("Refraction"),qsTr("Highlights"),qsTr("Saturation"),qsTr("Roundness"),qsTr("Tint"),qsTr("Light angle")].join(" ")))
            items.push({glass:true,page:"appearance",title:qsTr("Glass style"),hint:qsTr("Appearance")})
        if (matches([qsTr("Motion profile"),qsTr("Liquid"),qsTr("Drift"),qsTr("Quiet"),qsTr("Original")].join(" ")))
            items.push({page:"windows",target:"motionProfile",title:qsTr("Motion profile"),hint:qsTr("Windows")})
        for (const s of sections)
            if (matches(s.join(" ")))
                items.push({page:s[0],title:s[1],hint:s[2]})
        for (const pair of [["apps",qsTr("Browse apps")],["plugins",qsTr("Browse plugins")],["themes",qsTr("Community themes")]]) {
            if (matches(pair[1]+" "+qsTr("Store")))
                items.push({page:"store",store:pair[0],title:pair[1],hint:qsTr("Store")})
        }
        let seen = {}
        for (const entry of backend.menus) {
            if (!matches(entry.title+" "+entry.keywords+" "+entry.path)) continue
            let key = entry.path+entry.title
            if (seen[key]) continue
            seen[key] = true
            items.push({route:entry.route,title:entry.title,hint:entry.path})
        }
        return items
    }
    property string targetControl: ""
    function go(id,target) {
        if (backend.busy) return
        targetControl = target || ""
        if (id==="store" && !inStore) returnSection = backend.current || "overview"
        if (id!=="store") storeStart = "discover"
        addedTheme = ""
        smallSearch = false
        search.clear()
        drawer = false
        sampleChoice = null
        expanded = false
        previewId = ""
        wallpapers = false
        content.forceActiveFocus()
        scroll.contentY = 0
        backend.select(id)
    }
    function reveal(item) {
        const pos = item.mapToItem(scroll.contentItem,0,0)
        if (pos.x >= 0 && pos.x < scroll.width && pos.y >= 0 && pos.y < scroll.contentHeight) {
            if (pos.y+item.height > scroll.contentY+scroll.height) scroll.contentY=pos.y+item.height-scroll.height
            if (pos.y < scroll.contentY) scroll.contentY=pos.y
        }
    }
    function focusTarget(control,id) {
        if (!targetControl || id!==targetControl) return
        Qt.callLater(() => {
            if (control && control.visible && targetControl===id) {
                control.forceActiveFocus(Qt.TabFocusReason)
                reveal(control)
                targetControl = ""
            }
        })
    }
    function choose(hit) {
        if (!hit) return
        if (hit.glass) {
            go("appearance")
            openGlass()
        } else if (hit.store) openStore(hit.store)
        else if (hit.page) go(hit.page,hit.target)
        else backend.openMenu(hit.route)
    }
    function findSettings() {
        if (market) { market.find(); return }
        if (compact) { drawer = false; smallSearch = true }
        search.forceActiveFocus()
        search.selectAll()
    }
    function openGlass() { glassSheet.open() }
    readonly property bool modalOpen: glassSheet.visible || picker.visible || help.visible || confirm.visible || tools.visible || !!market?.modalOpen
    readonly property bool canBrowse: appearance && !searching && !typing && collection.length > 1
        && !backend.busy && !drawer && !modalOpen
    function browse(step) {
        studio?.browse(step)
    }
    function switchCollection(showWallpapers) {
        previewId = ""
        wallpapers = showWallpapers
        scroll.contentY = 0
        content.forceActiveFocus()
    }
    function selectPreview(id) {
        previewId = id === activeId ? "" : id
        scroll.contentY = 0
    }
    onExpandedChanged: scroll.contentY = 0
    function change(row,value) {
        if (backend.busy || backend.loading || (row.kind !== "open" && value === row.value)) return
        if (row.confirmation) {
            confirm.rowData = row
            confirm.value = value
            confirm.open()
        } else backend.apply(row.id,value,false)
    }
    onQueryChanged: {
        scroll.contentY = 0
        results.currentIndex = 0
        if (searching && compact) { smallSearch = true; drawer = false; search.forceActiveFocus() }
    }
    onCompactChanged: { drawer = false; smallSearch = searching }
    onActiveChanged: {
        if (active && hasFocusBefore && !backend.loading) {
            backend.refresh()
            if (market && !market.modalOpen && !backend.store.busy) market.reload(false)
        }
        if (active) hasFocusBefore = true
    }
    Connections {
        target: backend.store
        function onThemeAdded(name) {
            if (win.market?.themes && !win.searching && !win.modalOpen && !win.drawer) {
                win.go("appearance")
                win.addedTheme = name
            } else {
                toast.show(qsTr("Theme added. Preview it in Appearance."),false)
            }
        }
    }
    Connections {
        target: backend
        function onPageChanged() {
            win.sampleChoice = null
            if (win.addedTheme && win.appearance) {
                win.selectPreview(win.addedTheme)
                win.addedTheme = ""
            } else if (!win.candidate) win.previewId = ""
        }
        function onMessage(text,error) {
            toast.show(text,error)
        }
    }

    Shortcut { sequence: "Ctrl+G"; enabled: !win.modalOpen; onActivated: win.openGlass() }
    Shortcut { sequence: "Ctrl+F"; enabled: !win.modalOpen; onActivated: win.findSettings() }
    Shortcut { sequence: "/"; enabled: !win.typing && !win.modalOpen; onActivated: win.findSettings() }
    Shortcut { sequence: "Ctrl+R"; enabled: !win.modalOpen; onActivated: win.reload() }
    Shortcut { sequence: "Ctrl+Q"; onActivated: win.close() }
    Shortcut { sequence: "Ctrl+W"; onActivated: win.close() }
    Shortcut { sequence: "Q"; enabled: !win.typing; onActivated: win.close() }
    Shortcut { sequence: "F1"; onActivated: help.open() }
    Shortcut { sequence: "Ctrl+?"; onActivated: help.open() }
    Shortcut { sequence: "?"; enabled: !win.typing; onActivated: help.open() }
    Shortcut { sequence: "Ctrl+Down"; enabled: !win.modalOpen && !win.inStore; onActivated: win.go(win.sections[(win.selectedIndex+1)%win.sections.length][0]) }
    Shortcut { sequence: "Ctrl+Up"; enabled: !win.modalOpen && !win.inStore; onActivated: win.go(win.sections[(win.selectedIndex+win.sections.length-1)%win.sections.length][0]) }
    Shortcut { sequence: "Ctrl+Right"; enabled: win.canBrowse; onActivated: win.browse(win.rtl ? -1 : 1) }
    Shortcut { sequence: "Ctrl+Left"; enabled: win.canBrowse; onActivated: win.browse(win.rtl ? 1 : -1) }
    Shortcut { sequence: "Ctrl+B"; enabled: win.appearance && !win.searching && !win.modalOpen; onActivated: win.switchCollection(!win.wallpapers) }
    Shortcut { sequence: "Ctrl+M"; enabled: win.appearance && !win.searching && !win.modalOpen; onActivated: tools.open() }
    Shortcut { sequence: "Ctrl+T"; enabled: win.appearance && !win.searching && !win.modalOpen; onActivated: win.expanded = !win.expanded }
    Shortcut {
        sequence: "Escape"
        enabled: !win.modalOpen
        onActivated: {
            if (win.drawer) win.drawer = false
            else if (win.market) win.market.back()
            else if (win.libraryFiltering) studio.clearSearch()
            else if (win.previewId && !win.typing) win.previewId = ""
            else if (win.expanded && !win.searching) win.expanded = false
            else if (win.wallpapers && !win.searching) win.switchCollection(false)
            else win.go(backend.current)
        }
    }

    component Badge: RoundIcon {
        app: win
        side: 34
    }
    component Caption: Label {
        font.family: win.uiFont
        color: win.strong
        font.pixelSize: win.fs
        textFormat: Text.PlainText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    component Heading: Caption {
        font.pixelSize: win.fs+3
        font.weight: Font.DemiBold
    }
    component SectionTitle: Item {
        property alias text: label.text
        implicitHeight: label.implicitHeight
        Caption {
            id: label
            anchors.left: parent.left
            width: Math.min(implicitWidth,parent.width)
            font.pixelSize: win.fs+4
            font.weight: Font.Bold
            color: win.strong
            ToolTip.visible: truncated && pointer.hovered
            ToolTip.text: text
            HoverHandler { id: pointer }
        }
        Rectangle {
            anchors.left: label.right
            anchors.leftMargin: 13
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 1
            color: win.edge
        }
    }
    component Hit: AbstractButton {
        id: hit
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) click() }
        background: Rectangle {
            color: Qt.alpha(win.strong,hit.down ? 0.105 : hit.hovered || hit.visualFocus ? 0.056 : 0)
            Behavior on color { enabled: win.moving; ColorAnimation { duration: 100 } }
            radius: win.curve
            border.width: 2
            border.color: hit.visualFocus ? win.accent : "transparent"
        }
        onActiveFocusChanged: if (activeFocus && visualFocus && scroll.contentItem && parent && !win.searching && !win.modalOpen && !objectName.startsWith("nav-")) {
            win.reveal(hit)
        }
    }
    component Tool: Hit {
        id: tool
        required property string symbol
        required property string description
        implicitWidth: 34
        implicitHeight: 34
        Accessible.name: description
        ToolTip.visible: hovered
        ToolTip.delay: 600
        ToolTip.text: description
        Glyph { anchors.centerIn: parent; name: tool.symbol; ink: tool.hovered ? win.accent : win.fg }
    }
    component Key: Rectangle {
        property alias label: keycap.text
        implicitWidth: keycap.implicitWidth+12
        implicitHeight: keycap.implicitHeight+6
        color: win.panel
        radius: 6
        border.color: win.edge
        Caption {
            id: keycap
            anchors.centerIn: parent
            color: win.soft
            font.family: win.uiFont
            font.pixelSize: Math.max(10,win.fs-3)
        }
    }

    Item {
        id: root
        anchors.fill: parent
        LayoutMirroring.enabled: win.rtl
        LayoutMirroring.childrenInherit: true

        Skyline { id: fallbackLandscape; app: win; visible: false }
        Image {
            id: wallpaperTexture
            visible: false
            asynchronous: true
            retainWhileLoading: true
            mipmap: true
            sourceSize.width: 1440
            source: win.shaders && (win.liquid || glassSheet.visible) ? win.wallSource : ""
        }
        GlassBackdrop { anchors.fill: parent; app: win }

        Rectangle {
            z: 2
            anchors.fill: parent
            visible: win.compact && win.drawer
            color: "#66000000"
            MouseArea { anchors.fill: parent; onClicked: win.drawer = false }
        }
        Rectangle {
            id: sidebar
            z: 3
            anchors.left: parent.left
            width: win.rail
            height: parent.height
            visible: !win.inStore && (!win.compact || win.drawer)
            color: win.compact ? win.surface : Qt.alpha(win.surface,0.73)
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: win.edge }
            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 24
                height: 75
                spacing: 12
                Image {
                    visible: !!backend.logo
                    Layout.preferredWidth: Math.max(65, Math.min(121, parent.width - parent.spacing - brandName.implicitWidth - 4))
                    Layout.preferredHeight: 30
                    sourceSize: Qt.size(303,72)
                    fillMode: Image.PreserveAspectFit
                    source: backend.logo ? "data:image/svg+xml,"+encodeURIComponent(backend.logo.replace("#000",win.accent)) : ""
                }
                Caption {
                    id: brandName
                    minimumPixelSize: win.fs-2
                    fontSizeMode: Text.HorizontalFit
                    text: backend.logo ? qsTr("Settings") : qsTr("Omarchy Settings")
                    font.pixelSize: win.fs
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
            }
            InsetField {
                id: findBox
                app: win
                parent: win.compact && win.smallSearch ? content : sidebar
                z: 5
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 15
                y: win.compact && win.smallSearch ? 20 : 72
                height: Math.max(39,win.fs+22)
                focused: search.activeFocus
                Glyph { id: searchIcon; anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; name: "search"; ink: win.soft; side: 16 }
                TextInput {
                    id: search
                    objectName: "search"
                    anchors.left: searchIcon.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.rightMargin: 35
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    color: win.strong
                    font.pixelSize: win.fs-1
                    font.family: win.uiFont
                    selectByMouse: true
                    selectionColor: win.accent
                    selectedTextColor: win.accentInk
                    Accessible.name: qsTr("Search settings")
                    onAccepted: win.choose(win.hits[results.currentIndex])
                    Keys.onDownPressed: results.incrementCurrentIndex()
                    Keys.onUpPressed: results.decrementCurrentIndex()
                    Caption {
                        anchors.fill: parent
                        text: qsTr("Search settings")
                        font.pixelSize: win.fs-1
                        color: win.soft
                        visible: !search.text && !search.activeFocus
                    }
                }
                Key { visible: !search.text && !win.smallSearch; anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter; label: "/" }
                Tool { visible: !!search.text || win.smallSearch; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; symbol: "close"; description: qsTr("Clear search"); onClicked: win.go(backend.current) }
            }
            Hit {
                id: storeLink
                objectName: "nav-store"
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottomMargin: 12
                width: parent.width-26
                height: Math.max(53,win.fs*3.7)
                Accessible.name: qsTr("Store")
                onClicked: win.openStore("discover")
                background: GlassPane {
                    app: win
                    highlighted: storeLink.hovered
                    pressed: storeLink.down
                    focused: storeLink.visualFocus
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 11
                    spacing: 10
                    Badge { name: "store" }
                    Caption { text: qsTr("Store"); font.bold: true; Layout.fillWidth: true }
                    Glyph { name: "next"; ink: win.accent; rotation: win.rtl ? 180 : 0 }
                }
            }
            Flickable {
                id: navScroll
                WheelScroll { flickable: navScroll }
                anchors.top: parent.top
                anchors.bottom: storeLink.top
                anchors.bottomMargin: 6
                anchors.topMargin: 78+findBox.height
                width: parent.width
                contentHeight: nav.height + 4
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                Column {
                    id: nav
                    width: parent.width-26
                    anchors.horizontalCenter: parent.horizontalCenter
                    Repeater {
                        model: win.sections.slice(0,-1)
                        delegate: Column {
                            id: section
                            required property var modelData
                            property bool selected: backend.current===modelData[0] && !win.searching
                            width: nav.width
                            RowLayout {
                                visible: !!section.modelData[3]
                                height: 29
                                width: parent.width
                                spacing: 11
                                Caption {
                                    Layout.leftMargin: 12
                                    Layout.topMargin: 6
                                    color: win.soft
                                    text: section.modelData[3] || ""
                                    font.family: win.uiFont
                                    font.pixelSize: Math.max(10,win.fs-3)
                                    font.weight: Font.DemiBold
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.rightMargin: 12
                                    Layout.topMargin: 6
                                    implicitHeight: 1
                                    color: win.edge
                                }
                            }
                            Hit {
                                id: navHit
                                objectName: "nav-"+section.modelData[0]
                                width: parent.width
                                height: Math.max(win.fs+16,Math.min(38,Math.floor((navScroll.height-91)/(win.sections.length-1))))
                                Accessible.name: section.modelData[1]
                                onClicked: win.go(section.modelData[0])
                                background: Rectangle {
                                    radius: win.curve
                                    color: section.selected ? Qt.alpha(win.strong,0.14) : navHit.hovered || navHit.visualFocus ? win.hover : "transparent"
                                    border.color: navHit.visualFocus ? win.strong : "transparent"
                                }
                                function reveal() {
                                    if (section.selected || visualFocus) {
                                        let y0 = section.y + y
                                        if (y0+height>navScroll.contentY+navScroll.height) navScroll.contentY = y0+height-navScroll.height
                                        if (y0<navScroll.contentY) navScroll.contentY = y0
                                    }
                                }
                                onVisualFocusChanged: reveal()
                                Connections { target: section; function onSelectedChanged() { navHit.reveal() } }
                                Component.onCompleted: Qt.callLater(reveal)
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 13
                                    anchors.rightMargin: 6
                                    spacing: 13
                                    Glyph { name: section.modelData[0]; ink: section.selected ? win.strong : win.fg; side: 18 }
                                    Caption {
                                        Layout.fillWidth: true
                                        text: section.modelData[1]
                                        font.pixelSize: win.fs
                                        font.weight: section.selected ? Font.Bold : Font.Normal
                                        color: section.selected ? win.strong : win.fg
                                        ToolTip.visible: truncated && navHit.hovered
                                        ToolTip.text: text
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: content
            anchors.fill: parent
            anchors.leftMargin: win.compact || win.inStore ? 0 : win.rail
            readonly property real pad: Math.max(win.compact ? 20 : 40,(width-950)/2)
            RowLayout {
                id: topLine
                visible: !win.inStore && (!win.compact || !win.smallSearch)
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: content.pad
                height: win.compact ? 78 : 100
                spacing: 8
                Tool { visible: win.compact; symbol: "menu"; description: qsTr("Settings"); onClicked: win.drawer=true }
                Badge {
                    objectName: "pageIcon"
                    name: win.searching ? "search" : backend.current
                    side: topLine.width < 550 ? 36 : 46
                    Layout.rightMargin: 9
                }
                Caption {
                    Layout.fillWidth: true
                    font.pixelSize: win.fs+(win.compact ? 9 : 13)
                    font.weight: Font.Bold
                    font.letterSpacing: -0.5
                    minimumPixelSize: win.fs
                    fontSizeMode: Text.HorizontalFit
                    text: win.searching ? qsTr("Search results") : win.sections[win.selectedIndex][1]
                }
                Hit {
                    id: shopShortcut
                    visible: !win.searching && ["apps","desktop"].includes(backend.current)
                    implicitHeight: win.fs+24
                    implicitWidth: shopTitle.visible ? shopTitle.implicitWidth+44 : implicitHeight
                    objectName: "browseStore"
                    Accessible.name: shopTitle.text
                    onClicked: win.openStore(backend.current==="apps" ? "apps" : "plugins")
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        Glyph { name: "store"; ink: win.accent; side: 17; anchors.verticalCenter: parent.verticalCenter }
                        Caption {
                            id: shopTitle
                            visible: topLine.width > win.fs*42
                            text: backend.current==="apps" ? qsTr("Browse apps") : qsTr("Browse plugins")
                            color: win.accent
                            font.pixelSize: win.fs-1
                        }
                    }
                }
                Caption { visible: backend.busy; text: qsTr("Working…"); color: win.accent }
                Tool { visible: win.compact; symbol: "search"; description: qsTr("Search settings"); onClicked: win.findSettings() }
                Tool { symbol: "reload"; description: qsTr("Refresh"); onClicked: win.reload() }
                Tool { symbol: "help"; description: qsTr("Keyboard shortcuts"); onClicked: help.open() }
            }
            Loader {
                id: storeLoader
                anchors.fill: parent
                active: win.inStore
                visible: active && !win.searching
                sourceComponent: StoreView { app: win; initial: win.storeStart }
            }
            Flickable {
                id: scroll
                WheelScroll { flickable: scroll }
                anchors.top: topLine.bottom
                anchors.bottom: parent.bottom
                width: parent.width
                contentHeight: body.height+36
                clip: true
                visible: !win.searching && !storeLoader.active
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                Column {
                    id: body
                    transform: Translate { id: slide }
                    Connections {
                        target: backend
                        function onCurrentChanged() {
                            transition.stop()
                            slide.x = 0
                            body.opacity = 1
                            pending = !win.inStore
                        }
                        property bool pending: false
                        function onPageChanged() {
                            if (!pending || !backend.page.groups.length) return
                            pending = false
                            if (!theme.reduceMotion && ["quiet","drift"].includes(backend.motionProfile))
                                transition.start()
                        }
                    }
                    ParallelAnimation {
                        id: transition
                        NumberAnimation {
                            target: slide; property: "x"
                            from: backend.motionProfile === "drift" ? (win.rtl ? -19 : 19) : 0
                            to: 0; duration: backend.motionProfile === "drift" ? 215 : 0
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: body; property: "opacity"; from: 0.48; to: 1
                            duration: backend.motionProfile === "drift" ? 180 : 85
                            easing.type: Easing.OutQuad
                        }
                    }
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width-2*content.pad
                    spacing: 24
                    enabled: !backend.busy
                    Caption { visible: backend.loading && !backend.page.groups.length; text: qsTr("Loading…"); color: win.soft }
                    Loader {
                        active: backend.current==="overview"
                        visible: active
                        width: parent.width
                        sourceComponent: Overview { app: win }
                    }
                    Loader {
                        id: library
                        active: win.appearance
                        visible: active
                        width: parent.width
                        sourceComponent: ThemeLibrary {
                            app: win
                            availableHeight: scroll.height
                            onManage: tools.open()
                        }
                    }
                    GlassLink {
                        app: win
                        width: parent.width
                        visible: win.appearance && !win.expanded
                    }
                    Repeater {
                        model: (win.appearance && win.expanded) || win.inStore || backend.current==="overview" ? [] : backend.page.groups
                        delegate: Column {
                            id: group
                            required property var modelData
                            readonly property var rows: modelData.rows
                            readonly property bool tiled: width>=win.fs*29 && rows.length>1 &&
                                (rows.every(row => row.kind==="open") ||
                                 (["appearance","apps"].includes(backend.current) && rows.every(row => ["choice","info"].includes(row.kind))))
                            width: body.width
                            spacing: 13
                            SectionTitle { width: parent.width; text: group.modelData.title }
                            GridLayout {
                                width: parent.width
                                visible: group.tiled
                                columns: group.rows.length%3===0 && width>=win.fs*44 ? 3 : 2
                                columnSpacing: 12
                                rowSpacing: 12
                                Repeater {
                                    model: group.tiled ? group.rows : []
                                    delegate: ActionTile { }
                                }
                            }
                            GlassPane {
                                app: win
                                depth: 0.66
                                visible: !group.tiled
                                width: parent.width
                                height: entries.height+2
                                Column {
                                    id: entries
                                    x: 1
                                    y: 1
                                    width: parent.width-2
                                    Repeater {
                                        model: group.tiled ? [] : group.rows
                                        delegate: Loader {
                                            id: field
                                            required property int index
                                            required property var modelData
                                            readonly property bool diagram: modelData.kind === "choice" &&
                                                ["layout","position","dockPosition"].includes(modelData.id)
                                            width: entries.width
                                            sourceComponent: modelData.id === "motionProfile" ? motionRow : diagram ? diagramRow : standardRow
                                            Component {
                                                id: motionRow
                                                MotionPicker { app: win; row: field.modelData }
                                            }
                                            Component {
                                                id: diagramRow
                                                DiagramRow { dataRow: field.modelData; index: field.index }
                                            }
                                            Component {
                                                id: standardRow
                                                Setting {
                                                    modelData: field.modelData
                                                    index: field.index
                                                    muted: field.modelData.id.endsWith(".volume") &&
                                                        group.rows.some(r => r.id === field.modelData.id.replace(/volume$/, "mute") && r.value === "on")
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            ListView {
                id: results
                WheelScroll { flickable: results }
                visible: win.searching
                anchors.top: topLine.bottom
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: content.pad
                anchors.topMargin: 0
                spacing: 6
                clip: true
                model: win.hits
                ScrollBar.vertical: ScrollBar {}
                Caption { visible: !results.count; text: qsTr("No matching settings"); color: win.soft }
                delegate: Hit {
                    id: result
                    required property var modelData
                    required property int index
                    width: results.width
                    height: 44+win.fs*2
                    onClicked: win.choose(modelData)
                    onVisualFocusChanged: if (visualFocus) results.currentIndex = index
                    background: GlassPane {
                        app: win
                        depth: 0.18
                        highlighted: result.hovered
                        pressed: result.down
                        focused: result.ListView.isCurrentItem || result.visualFocus
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 15
                        spacing: 15
                        Badge { name: result.modelData.page || "more" }
                        Column {
                            Layout.fillWidth: true
                            spacing: 3
                            Caption { width: parent.width; text: result.modelData.title; font.bold: true }
                            Caption { width: parent.width; text: result.modelData.hint; color: win.soft; font.pixelSize: win.fs-1 }
                        }
                        Glyph { name: result.modelData.page ? "next" : "open"; ink: win.soft }
                    }
                }
            }
        }
    }

    Sheet {
        id: tools
        objectName: "appearanceTools"
        readonly property var actions: [
            ["themePicker", "appearance", qsTr("Omarchy theme picker")],
            ["wallpaper", "image", qsTr("Wallpaper and video picker")],
            ["addBackground", "files", qsTr("Add wallpapers")],
            ["installTheme", "install", qsTr("Install a theme")],
            ["updateThemes", "reload", qsTr("Update extra themes")],
            ["removeTheme", "remove", qsTr("Remove a theme")]
        ]
        contentItem: Column {
            LayoutMirroring.enabled: win.rtl
            LayoutMirroring.childrenInherit: true
            spacing: 9
            RowLayout {
                width: parent.width
                Heading { Layout.fillWidth: true; text: qsTr("Manage appearance") }
                Tool { symbol: "close"; description: qsTr("Close"); onClicked: tools.close() }
            }
            ListView {
                id: actionsList
                WheelScroll { flickable: actionsList }
                width: parent.width
                height: Math.min(contentHeight,win.height-150)
                clip: true
                model: tools.actions.slice(0,win.look.extras ? 6 : 4)
                ScrollBar.vertical: ScrollBar {}
                delegate: Hit {
                    id: action
                    required property var modelData
                    width: actionsList.width
                    height: win.fs+30
                    objectName: "tool-"+modelData[0]
                    Accessible.name: modelData[2]
                    enabled: !backend.busy && !backend.loading
                    onClicked: {
                        tools.close()
                        win.previewId = ""
                        backend.apply(modelData[0],"",false)
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 12
                        Glyph { name: action.modelData[1]; ink: win.accent }
                        Caption { text: action.modelData[2]; Layout.fillWidth: true }
                        Glyph { name: "open"; ink: win.soft; side: 15 }
                    }
                }
            }
            Caption {
                width: parent.width
                font.pixelSize: win.fs-2
                color: win.soft
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: qsTr("Opens Omarchy tools. Installing a theme also applies it. Only install themes you trust.")
            }
        }
    }

    component DiagramRow: Item {
        id: diagramRow
        required property int index
        required property var dataRow
        readonly property bool workspace: dataRow.id === "layout"
        readonly property bool stack: workspace || width < 645 || win.fs > 17
        readonly property var windowStyle: {
            let style = {}
            if (workspace)
                for (const group of backend.page.groups)
                    for (const row of group.rows) style[row.id] = row.value
            if (win.sampleChoice) style[win.sampleChoice.key] = win.sampleChoice.modelData
            return style
        }
        implicitHeight: stack ? heading.height + options.height + 44 : options.height + 28
        objectName: "row-"+dataRow.id
        Rectangle {
            visible: diagramRow.index > 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width-36
            height: 1
            color: win.edge
        }
        RoundIcon {
            app: win
            visible: !diagramRow.workspace
            name: "position"
            side: 34
            anchors.left: parent.left
            anchors.leftMargin: 19
            y: heading.y + (heading.height - height)/2
        }
        Column {
            id: heading
            anchors.left: parent.left
            anchors.leftMargin: diagramRow.workspace ? 19 : 67
            width: parent.width - anchors.leftMargin - (diagramRow.stack ? 19 : options.width + 37)
            y: diagramRow.stack ? 16 : (parent.height-height)/2
            spacing: 3
            Caption {
                width: parent.width
                font.weight: Font.Medium
                text: diagramRow.dataRow.title
            }
            Caption {
                width: parent.width
                visible: text.length > 0
                text: diagramRow.dataRow.hint
                font.pixelSize: win.fs-2
                color: win.soft
            }
        }
        Row {
            id: options
            anchors.right: parent.right
            anchors.rightMargin: 18
            y: diagramRow.stack ? heading.height+28 : 14
            spacing: diagramRow.workspace ? 14 : 6
            Repeater {
                id: buttons
                model: diagramRow.dataRow.choices
                delegate: Hit {
                    id: option
                    required property int index
                    required property string modelData
                    readonly property bool chosen: diagramRow.dataRow.value === modelData
                    objectName: diagramRow.dataRow.id+"-"+modelData
                    width: diagramRow.stack ? (diagramRow.width-37-options.spacing*(buttons.count-1))/buttons.count : Math.max(105,win.fs*8)
                    height: diagramRow.workspace ? Math.min(120,width*0.55)+win.fs+27 : win.fs+29
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: diagramRow.dataRow.labels[index]
                    Accessible.checked: chosen
                    onClicked: win.change(diagramRow.dataRow,modelData)
                    background: Rectangle {
                        radius: Math.min(11,win.curve)
                        color: option.chosen ? win.selected : option.hovered ? win.hover : win.bg
                        border.color: option.chosen || option.visualFocus ? win.accent : win.edge
                        border.width: option.visualFocus ? 2 : 1
                    }
                    LayoutDiagram {
                        id: sketch
                        objectName: "diagram-"+option.modelData
                        mode: option.modelData
                        dock: diagramRow.dataRow.id === "dockPosition"
                        paper: win.surface
                        wallpaper: win.look.image || ""
                        style: diagramRow.windowStyle
                        accent: win.accent
                        ink: option.chosen ? win.accent : win.fg
                        width: diagramRow.workspace ? Math.min(215,option.width-20) : 29
                        height: diagramRow.workspace ? width*0.51 : 19
                        x: diagramRow.workspace ? (option.width-width)/2 : win.rtl ? option.width-width-10 : 10
                        y: diagramRow.workspace ? 10 : (option.height-height)/2
                    }
                    Caption {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: diagramRow.workspace ? 5 : 42
                        anchors.rightMargin: 5
                        y: diagramRow.workspace ? option.height-height-10 : (option.height-height)/2
                        text: option.Accessible.name
                        minimumPixelSize: Math.max(10,win.fs-4)
                        fontSizeMode: Text.HorizontalFit
                        horizontalAlignment: Text.AlignHCenter
                        color: option.chosen ? win.accent : win.strong
                        font.pixelSize: win.fs-1
                        font.weight: option.chosen ? Font.DemiBold : Font.Medium
                    }
                }
            }
        }
    }

    component ActionTile: Hit {
        id: tile
        required property var modelData
        readonly property bool choice: modelData.kind==="choice"
        readonly property bool info: modelData.kind==="info"
        readonly property int selectedOption: modelData.choices.indexOf(modelData.value)
        readonly property string detail: choice && selectedOption>=0 ? modelData.labels[selectedOption] || modelData.value :
            info ? modelData.value || qsTr("Unavailable") : modelData.hint
        objectName: "row-"+modelData.id
        Accessible.name: modelData.title
        Accessible.description: detail
        Layout.fillWidth: true
        Layout.preferredWidth: 200
        Layout.fillHeight: true
        implicitHeight: captions.implicitHeight+72
        focusPolicy: info ? Qt.NoFocus : Qt.StrongFocus
        hoverEnabled: !info
        Component.onCompleted: win.focusTarget(tile,modelData.id)
        onClicked: {
            if (choice) { picker.rowData = modelData; picker.open() }
            else if (!info) win.change(modelData,"")
        }
        background: GlassPane {
            app: win
            highlighted: tile.hovered
            pressed: tile.down
            focused: tile.visualFocus
        }
        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 17
            y: 15
            Glyph { name: Glyphs.symbolFor(tile.modelData); ink: win.accent; side: 23 }
            Item { Layout.fillWidth: true }
            Glyph { visible: !tile.info; name: tile.choice ? "down" : "open"; ink: win.soft; side: 16 }
        }
        Column {
            id: captions
            anchors.left: parent.left; anchors.right: parent.right
            anchors.margins: 17
            y: 53
            spacing: 5
            Caption { width: parent.width; font.bold: true; text: tile.modelData.title; wrapMode: Text.Wrap; elide: Text.ElideNone }
            Caption {
                width: parent.width
                text: tile.detail
                visible: !!text
                color: tile.choice ? win.accent : win.soft
                font.pixelSize: win.fs-2
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }

    component Setting: Hit {
        id: line
        required property int index
        required property var modelData
        required property bool muted
        readonly property var dataRow: modelData
        readonly property string kind: dataRow.kind
        readonly property int choiceIndex: dataRow.choices.indexOf(dataRow.value)
        readonly property bool inlineOptions: kind === "choice" && ["corners","opacity"].includes(dataRow.id)
            && width >= win.fs*47 && dataRow.labels.every(label => label.length <= 13)
        readonly property bool interactive: !inlineOptions && kind !== "info" && kind !== "meter" && kind !== "slider"
        objectName: "row-"+dataRow.id
        background: Item {
            Rectangle {
                anchors.fill: parent
                anchors.margins: 5
                radius: win.curve-5
                color: Qt.alpha(win.strong,line.down ? 0.105 : line.hovered || line.visualFocus ? 0.056 : 0)
                border.color: line.visualFocus ? win.accent : "transparent"
                border.width: 2
                Behavior on color { enabled: win.moving; ColorAnimation { duration: 100 } }
            }
        }
        Component.onCompleted: win.focusTarget(line,dataRow.id)
        implicitHeight: Math.max(win.fs+44,rowText.implicitHeight+24,shownValue.visible ? shownValue.implicitHeight+24 : 0)
        focusPolicy: interactive || activeFocus ? Qt.StrongFocus : Qt.NoFocus
        hoverEnabled: interactive
        Accessible.name: dataRow.title
        Accessible.description: [dataRow.hint, shownValue.visible ? shownValue.text : ""].filter(Boolean).join(" ")
        Accessible.role: kind === "toggle" ? Accessible.CheckBox : interactive ? Accessible.Button : Accessible.StaticText
        Accessible.checked: kind === "toggle" && dataRow.value === "on"
        onClicked: {
            if (kind === "choice") {
                picker.rowData = dataRow
                picker.open()
            } else if (kind === "toggle") win.change(dataRow,dataRow.value==="on" ? "off" : "on")
            else if (kind === "open") win.change(dataRow,"")
        }
        Rectangle { visible: line.index>0; anchors.horizontalCenter: parent.horizontalCenter; width: parent.width-36; height: 1; color: win.edge }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 19
            anchors.rightMargin: 18
            spacing: 14
            RoundIcon {
                app: win
                name: Glyphs.symbolFor(line.dataRow)
                ink: line.kind === "info" && !line.dataRow.value ? win.soft : win.strong
                side: 34
            }
            Column {
                id: rowText
                spacing: 3
                Layout.fillWidth: true
                Caption { width: parent.width; text: line.dataRow.title; wrapMode: Text.Wrap; elide: Text.ElideNone; font.weight: Font.Medium }
                Caption {
                    visible: text.length>0
                    width: parent.width
                    text: line.dataRow.hint
                    horizontalAlignment: Text.AlignLeft
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    color: win.soft
                    font.pixelSize: win.fs-2
                }
            }
            Row {
                visible: line.inlineOptions
                spacing: 3
                Repeater {
                    model: line.inlineOptions ? line.dataRow.choices : []
                    delegate: Hit {
                        id: sample
                        required property int index
                        required property string modelData
                        readonly property string key: line.dataRow.id
                        readonly property bool current: line.choiceIndex === index
                        readonly property bool previewing: hovered || visualFocus
                        objectName: line.dataRow.id + "-" + modelData
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: line.dataRow.labels[index]
                        Accessible.checked: current
                        implicitWidth: optionText.implicitWidth+24
                        implicitHeight: win.fs+19
                        onPreviewingChanged: {
                            if (previewing) win.sampleChoice = sample
                            else if (win.sampleChoice === sample) win.sampleChoice = null
                        }
                        onClicked: win.change(line.dataRow,modelData)
                        background: Rectangle {
                            radius: Math.min(11,win.curve)
                            color: sample.current ? win.accent : sample.previewing ? win.hover : Qt.alpha(win.strong,0.045)
                            border.color: sample.visualFocus ? win.strong : sample.previewing ? win.accent : sample.current ? "transparent" : win.edge
                            border.width: sample.visualFocus ? 2 : 1
                            Behavior on color { enabled: win.moving; ColorAnimation { duration: 100 } }
                        }
                        Caption {
                            id: optionText
                            anchors.centerIn: parent
                            text: sample.Accessible.name
                            color: sample.current ? win.accentInk : win.fg
                            font.pixelSize: win.fs-1
                            font.bold: sample.current
                        }
                    }
                }
            }
            Caption {
                id: shownValue
                leftPadding: line.kind === "choice" ? (win.rtl ? 32 : 12) : 0
                rightPadding: line.kind === "choice" ? (win.rtl ? 12 : 32) : 0
                topPadding: 7
                bottomPadding: 7
                background: InsetField {
                    app: win
                    visible: line.kind === "choice"
                    highlighted: line.hovered || line.visualFocus
                    Glyph { name: "down"; side: 14; ink: win.accent; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter }
                }
                visible: (line.kind === "choice" && !line.inlineOptions) || line.kind === "info"
                Layout.maximumWidth: line.width*0.47
                color: line.kind === "choice" ? win.strong : win.soft
                text: line.choiceIndex>=0 && line.dataRow.labels.length ? line.dataRow.labels[line.choiceIndex] : line.dataRow.value || qsTr("Unavailable")
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                horizontalAlignment: Text.AlignRight
                font.pixelSize: win.fs-1
            }
            Glyph {
                visible: line.kind === "open"
                side: 18
                name: "open"
                ink: line.hovered ? win.strong : win.accent
            }
            Rectangle {
                visible: line.kind==="toggle"
                id: track
                readonly property bool on: line.dataRow.value==="on"
                implicitWidth: 42
                implicitHeight: 24
                radius: height/2
                color: on ? win.fill : Qt.alpha(win.strong,0.14)
                border.color: Qt.alpha(win.strong,0.12)
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    visible: win.liquid
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.alpha("white",track.on ? 0.16 : 0.08) }
                        GradientStop { position: 1; color: Qt.alpha("black",track.on ? 0.10 : 0.04) }
                    }
                }
                Rectangle {
                    width: line.down && win.moving ? 21 : 18
                    height: 18
                    radius: 9
                    x: track.on !== win.rtl ? track.width-width-3 : 3
                    y: 3
                    color: track.on ? win.contrast : win.strong
                    border.color: Qt.alpha("black",0.085)
                    Behavior on width { enabled: win.moving; NumberAnimation { duration: 90 } }
                }
            }
            LevelSlider {
                id: adjustment
                app: win
                row: line.dataRow
                muted: line.muted
                thickness: 18
                visible: line.kind==="slider"
                Layout.preferredWidth: Math.min(235,line.width*0.33)
            }
            Rectangle {
                visible: line.kind==="meter"
                Layout.preferredWidth: line.width*0.31
                implicitHeight: 14
                color: win.edge
                Rectangle {
                    anchors.left: parent.left
                    readonly property int used: Number(line.dataRow.value) || 0
                    width: parent.width * used/100
                    height: parent.height
                    color: used >= 95 ? win.colors.red : used >= 85 ? win.colors.yellow : win.accent
                }
                Repeater {
                    model: line.kind === "meter" ? 24 : 0
                    delegate: Rectangle {
                        required property int index
                        width: 2
                        height: parent.height
                        x: (index+1)*parent.width/25-1
                        color: win.panel
                    }
                }
            }
            Caption {
                visible: line.kind === "slider" || line.kind === "meter"
                Layout.minimumWidth: win.fs*2.75
                horizontalAlignment: Text.AlignRight
                text: (line.kind === "slider" ? Math.round(adjustment.value) : line.dataRow.value)+"%"
                color: win.fg
                font.family: win.uiFont
                font.pixelSize: win.fs-1
            }
        }
    }

    component Sheet: Popup {
        anchors.centerIn: Overlay.overlay
        padding: 22
        width: Math.min(win.width-52,450)
        modal: true
        focus: true
        Material.roundedScale: theme.radius
        Overlay.modal: Rectangle { color: "#88000000" }
        background: Rectangle {
            // Keep underlying labels out of the lens, including at its rim.
            color: win.bg
            radius: 23
            GlassPane { anchors.fill: parent; app: win; radius: parent.radius; depth: 0.82 }
        }
    }
    Sheet {
        id: glassSheet
        objectName: "glassSheet"
        width: Math.min(640,win.width-28)
        height: Math.min(editor.idealHeight+2*padding,win.height-24)
        padding: win.height < 570 ? 14 : 22
        closePolicy: backend.busy ? Popup.NoAutoClose : Popup.CloseOnEscape
        onAboutToShow: editor.begin()
        contentItem: GlassEditor {
            id: editor
            app: win
            onDismiss: glassSheet.close()
        }
    }
    Rectangle {
        id: toast
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(win.width-64,490)
        height: statusText.implicitHeight+28
        visible: hideToast.running
        z: 20
        color: win.bg
        radius: win.curve
        function show(text,error) {
            statusText.text = text
            border.color = error ? theme.colors.red || win.accent : win.accent
            hideToast.restart()
        }
        Caption {
            id: statusText
            width: parent.width-36
            anchors.centerIn: parent
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            Accessible.role: Accessible.AlertMessage
        }
        TapHandler { onTapped: hideToast.stop() }
        Timer { id: hideToast; interval: 5200 }
    }
    Sheet {
        id: picker
        objectName: "picker"
        property var rowData: ({title:"",labels:[],choices:[],value:""})
        onOpened: {
            choices.currentIndex = Math.max(0,rowData.choices.indexOf(rowData.value))
            choices.positionViewAtIndex(choices.currentIndex,ListView.Contain)
            choices.forceActiveFocus()
        }
        contentItem: Column {
            spacing: 15
            LayoutMirroring.enabled: win.rtl
            LayoutMirroring.childrenInherit: true
            RowLayout {
                width: parent.width
                spacing: 12
                Glyph { name: Glyphs.symbolFor(picker.rowData); ink: win.accent; side: 20 }
                Heading { Layout.fillWidth: true; text: picker.rowData.title; wrapMode: Text.Wrap; elide: Text.ElideNone }
                Tool { symbol: "close"; description: qsTr("Close"); onClicked: picker.close() }
            }
            ListView {
                id: choices
                WheelScroll { flickable: choices }
                width: parent.width
                height: Math.min(win.height*0.58,count*(win.fs+28))
                model: picker.rowData.labels
                clip: true
                ScrollBar.vertical: ScrollBar {}
                function pick(i) { if (i >= 0) { picker.close(); win.change(picker.rowData,picker.rowData.choices[i]) } }
                Keys.onReturnPressed: pick(currentIndex)
                Keys.onSpacePressed: pick(currentIndex)
                delegate: Hit {
                    id: option
                    required property int index
                    required property string modelData
                    width: choices.width
                    height: win.fs+28
                    onClicked: {
                        picker.close()
                        win.change(picker.rowData,picker.rowData.choices[index])
                    }
                    background: Rectangle { radius: win.curve; color: option.hovered || option.ListView.isCurrentItem ? win.selected : "transparent" }
                    Caption {
                        anchors.fill: parent
                        leftPadding: win.rtl ? 40 : 10
                        rightPadding: win.rtl ? 10 : 40
                        text: option.modelData
                        horizontalAlignment: Text.AlignLeft
                        font.family: picker.rowData.id === "font" ? option.modelData : win.uiFont
                        font.pixelSize: picker.rowData.id === "size" ? Number(picker.rowData.choices[option.index]) : win.fs
                        ToolTip.visible: truncated && option.hovered
                        ToolTip.text: text
                    }
                    Glyph { visible: picker.rowData.choices[option.index] === picker.rowData.value; anchors.right: parent.right; anchors.rightMargin: 13; anchors.verticalCenter: parent.verticalCenter; name: "check"; ink: win.accent }
                }
            }
        }
    }
    Sheet {
        id: confirm
        objectName: "confirm"
        property var rowData: ({})
        property string value
        onOpened: cancel.forceActiveFocus()
        contentItem: ColumnLayout {
            LayoutMirroring.enabled: win.rtl
            LayoutMirroring.childrenInherit: true
            spacing: 16
            RowLayout {
                spacing: 12
                Badge { name: backend.current }
                Heading {
                    text: confirm.rowData.id === "motionProfile"
                          ? confirm.rowData.labels[confirm.rowData.choices.indexOf(confirm.value)] || confirm.rowData.title
                          : confirm.rowData.title || ""
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
            Caption { text: confirm.rowData.confirmation || ""; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                Hit {
                    id: cancel
                    implicitWidth: 108
                    implicitHeight: 40
                    Accessible.name: qsTr("Cancel")
                    onClicked: confirm.close()
                    Caption { anchors.centerIn: parent; text: qsTr("Cancel") }
                }
                Hit {
                    implicitWidth: 108
                    id: acceptButton
                    Accessible.name: qsTr("Apply")
                    implicitHeight: 40
                    onClicked: {
                        confirm.close()
                        backend.apply(confirm.rowData.id,confirm.value,true)
                    }
                    background: Rectangle { color: win.accent; radius: win.curve; border.color: acceptButton.visualFocus ? win.strong : "transparent" }
                    Caption { anchors.centerIn: parent; text: qsTr("Apply"); color: win.accentInk; font.bold: true }
                }
            }
        }
    }
    Sheet {
        id: help
        objectName: "help"
        contentItem: Column {
            LayoutMirroring.enabled: win.rtl
            LayoutMirroring.childrenInherit: true
            spacing: 10
            RowLayout {
                width: parent.width
                spacing: 12
                Badge { name: "input" }
                Heading { text: qsTr("Keyboard shortcuts"); Layout.fillWidth: true }
                Tool { symbol: "close"; description: qsTr("Close"); onClicked: help.close() }
            }
            Flickable {
                id: helpScroll
                WheelScroll { flickable: helpScroll }
                width: parent.width
                height: Math.min(contentHeight, win.height - 130)
                contentHeight: bindings.height
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                ScrollBar.vertical: ScrollBar {}
                Column {
                    id: bindings
                    width: parent.width - 10
                    spacing: win.height < 475 ? 7 : 10
                    Repeater {
                        model: [[qsTr("Glass style"),"Ctrl+G"],[qsTr("Search settings"),"/   Ctrl+F"],[qsTr("Switch section"),"Ctrl+↑ / ↓"],[qsTr("All themes"),"Ctrl+T"],[qsTr("Preview themes"),"Ctrl+← / →"],
                                [qsTr("Wallpapers"),"Ctrl+B"],[qsTr("Manage appearance"),"Ctrl+M"],
                                [qsTr("Scroll in Store"),"PgUp / PgDown"],[qsTr("Discover in Store"),"Ctrl+0"],[qsTr("Back in Store"),"Alt+←"],
                                [qsTr("Store tabs"),"Ctrl+1 / 2 / 3"],[qsTr("Community plugins"),"Ctrl+4"],
                                [qsTr("Search store"),"Ctrl+L"],[qsTr("Listing details"),"Ctrl+I"],
                                [qsTr("Refresh"),"Ctrl+R"],[qsTr("Move focus"),"Tab"],[qsTr("Select"),"Space / Enter"],
                                [qsTr("Back"),"Esc"],[qsTr("Keyboard shortcuts"),"?   F1   Ctrl+?"],[qsTr("Quit"),"Q   Ctrl+Q   Ctrl+W"]]
                        delegate: RowLayout {
                            required property var modelData
                            width: parent.width
                            Caption { Layout.fillWidth: true; text: parent.modelData[0] }
                            Key { label: parent.modelData[1] }
                        }
                    }
                }
            }
        }
    }
}
