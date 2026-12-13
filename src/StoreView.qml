import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: store
    required property var app
    required property string initial
    readonly property var catalog: backend.store
    readonly property int fs: app.fs
    readonly property bool narrow: width < fs*45
    readonly property bool typing: query.activeFocus
    readonly property bool modalOpen: details.visible || categories.popup.visible
    property string tab: initial
    property string filter: "all"
    property string category: ""
    property int limit: 48
    property var selection: ({})
    readonly property bool gallery: themes || (remote && height > 430)
    readonly property bool themes: tab === "themes"
    readonly property bool plugins: tab === "plugins"
    readonly property bool remote: themes || (plugins && filter !== "builtin" && filter !== "installed")
    readonly property string section: plugins ? (remote ? "community" : filter==="installed" ? "local" : "builtin") : tab
    readonly property var filters: themes ? [["all",qsTr("Community")],["installed",qsTr("On disk")]]
        : plugins ? [["builtin",qsTr("Built-in")],["reviewed",qsTr("Verified snapshot")],["other",qsTr("Unverified")],["installed",qsTr("Installed")]]
        : [["all",qsTr("All")],["omarchy","Omarchy"],["arch","Arch Linux"],["installed",qsTr("Installed")]]
    property var results: ({items:[],total:0})

    function update() {
        const oldY = grid.contentY
        results = catalog.search(query.text.trim(),filter,category,limit)
        grid.contentY = Math.max(0,Math.min(oldY,grid.contentHeight-grid.height))
    }
    function reset() {
        limit = 48
        update()
        grid.positionViewAtBeginning()
    }
    function clearSearch() {
        if (!query.text && !typing) return false
        query.clear()
        grid.forceActiveFocus()
        return true
    }
    function reload(refresh) { catalog.load(section,refresh) }
    function choose(which,scope) {
        const before = section
        if (tab !== which) query.clear()
        tab = which
        filter = scope
        category = ""
        if (before !== section) reload(false)
        reset()
    }
    function sourceLabel(item) {
        if (item.source === "local") return qsTr("Local plugin")
        if (item.source === "builtin") return qsTr("Built into Omarchy")
        if (item.source === "omarchy") return qsTr("Omarchy repo")
        if (item.source === "community") return themes ? qsTr("Community") :
            item.sha ? qsTr("Verified snapshot") : qsTr("Unverified")
        return "Arch Linux"
    }
    function inspect(item) {
        if (!item) return
        selection = item
        details.open()
    }
    Component.onCompleted: reload(false)
    Connections {
        target: store.catalog
        function onChanged() {
            if (!store.catalog.busy && store.category && !store.catalog.categories.includes(store.category))
                store.category = ""
            store.update()
        }
    }
    Shortcut { sequence: "Ctrl+1"; enabled: store.visible && !store.app.modalOpen; onActivated: store.choose("apps","all") }
    Shortcut { sequence: "Ctrl+2"; enabled: store.visible && !store.app.modalOpen; onActivated: store.choose("plugins","builtin") }
    Shortcut { sequence: "Ctrl+3"; enabled: store.visible && !store.app.modalOpen; onActivated: store.choose("themes","all") }
    Shortcut { sequence: "Ctrl+4"; enabled: store.visible && !store.app.modalOpen; onActivated: store.choose("plugins","reviewed") }
    Shortcut { sequence: "Ctrl+I"; enabled: store.visible && !store.app.modalOpen; onActivated: store.inspect(store.results.items[Math.max(0,grid.currentIndex)]) }
    Shortcut { sequence: "Ctrl+L"; enabled: store.visible && !store.app.modalOpen; onActivated: { query.forceActiveFocus(); query.selectAll() } }

    component Type: Text {
        font.family: store.app.mono
        font.pixelSize: store.fs-1
        color: store.app.fg
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    component Action: AbstractButton {
        id: action
        property bool primary: false
        property bool line: false
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        implicitWidth: actionLabel.implicitWidth+(store.narrow ? 16 : 26)
        implicitHeight: store.fs+21
        opacity: enabled ? 1 : 0.6
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) click() }
        background: Rectangle {
            color: action.primary && !action.line ? store.app.accent : action.hovered ? store.app.hover : "transparent"
            radius: Math.min(4,store.app.curve)
            border.color: action.visualFocus ? store.app.strong : "transparent"
            Rectangle {
                visible: action.line && action.primary
                anchors.bottom: parent.bottom
                width: parent.width
                height: 2
                color: store.app.accent
            }
        }
        Type {
            id: actionLabel
            anchors.centerIn: parent
            text: action.text
            font.pixelSize: action.line ? store.fs : store.fs-1
            font.bold: action.primary
            color: action.primary ? action.line ? store.app.accent : store.app.accentInk : store.app.fg
        }
    }
    Column {
        id: controls
        width: parent.width
        spacing: store.height < 420 ? 5 : 12
        GridLayout {
            width: parent.width
            columns: width < store.fs*32 ? 1 : 2
            rowSpacing: 5
            Item {
                Layout.fillWidth: true
                implicitWidth: tabs.implicitWidth
                implicitHeight: tabs.height
                Rectangle { width: parent.width; height: 1; anchors.bottom: parent.bottom; color: store.app.edge }
                Row {
                    id: tabs
                    Repeater {
                        model: [["apps",qsTr("Apps")],["plugins",qsTr("Plugins")],["themes",qsTr("Themes")]]
                        delegate: Action {
                            required property var modelData
                            objectName: "store-"+modelData[0]
                            line: true
                            implicitHeight: store.fs+26
                            primary: store.tab === modelData[0]
                            text: modelData[1]
                            Accessible.role: Accessible.PageTab
                            Accessible.selected: primary
                            onClicked: store.choose(modelData[0],modelData[0]==="plugins" ? "builtin" : "all")
                        }
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: parent.columns === 1
                implicitWidth: Math.min(store.width*0.42,310)
                implicitHeight: store.fs+23
                color: store.app.surface
                border.color: query.activeFocus ? store.app.accent : store.app.edge
                radius: Math.min(4,store.app.curve)
                Glyph { anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; name: "search"; ink: store.app.soft; side: 16 }
                TextInput {
                    id: query
                    objectName: "storeSearch"
                    anchors.fill: parent
                    anchors.leftMargin: 38
                    anchors.rightMargin: 32
                    color: store.app.strong
                    clip: true
                    font.family: store.app.mono
                    font.pixelSize: store.fs-1
                    selectByMouse: true
                    verticalAlignment: TextInput.AlignVCenter
                    Accessible.name: store.themes ? qsTr("Find a theme") : store.plugins ? qsTr("Find a plugin") : qsTr("Find an app")
                    Type { anchors.fill: parent; visible: !query.text; color: store.app.soft; text: query.Accessible.name }
                    onTextChanged: store.reset()
                    onAccepted: store.inspect(store.results.items[0])
                }
                Action {
                    visible: !!query.text
                    anchors.right: parent.right
                    width: 32
                    height: parent.height
                    Accessible.name: qsTr("Clear search")
                    onClicked: store.clearSearch()
                    Glyph { anchors.centerIn: parent; side: 14; name: "close"; ink: store.app.fg }
                }
            }
        }
        Flow {
            width: parent.width
            spacing: 4
            Repeater {
                model: store.filters
                delegate: Action {
                    required property var modelData
                    objectName: "scope-"+modelData[0]
                    text: modelData[1]
                    primary: store.filter === modelData[0]
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: primary
                    onClicked: store.choose(store.tab,modelData[0])
                }
            }
        }
        RowLayout {
            width: parent.width
            spacing: 8
            Type {
                Layout.fillWidth: true
                color: store.app.soft
                font.pixelSize: store.fs-2
                text: store.catalog.busy ? qsTr("Loading…") : store.themes ?
                      qsTr("%1 community themes").arg(store.results.total) :
                      store.remote ? qsTr("%1 community plugins").arg(store.results.total) : store.plugins ? qsTr("%1 plugins").arg(store.results.total) : qsTr("%1 apps").arg(store.results.total)
            }
            Action {
                visible: store.themes
                text: qsTr("Appearance")
                onClicked: store.app.go("appearance")
            }
            ComboBox {
                id: categories
                objectName: "storeCategory"
                visible: !store.themes && count > 1
                Layout.preferredWidth: Math.min(store.fs*17,store.width*0.58)
                Layout.preferredHeight: store.fs+21
                model: [qsTr("All categories")].concat(Array.from(store.catalog.categories))
                currentIndex: Math.max(0,model.indexOf(store.category))
                font.family: store.app.mono
                font.pixelSize: store.fs-1
                onActivated: index => { store.category = index ? model[index] : ""; store.reset() }
            }
        }
        Type {
            visible: !!text
            width: parent.width
            text: store.catalog.notice
            color: store.app.accent
            wrapMode: Text.Wrap
        }
    }

    function pluginIcon(id) {
        const groups = {
            sound: ["audio","media","microphone","mv7plus"],
            network: ["network","speedtest","tailscale","wifiqr","remote-session"],
            devices: ["bluetooth","camera"], input: ["keyboard-layout","clipboard","emojis"],
            notifications: ["clock","notifications","reminders","elsewhen","weather","indicators"],
            windows: ["active-window","workspaces","spacer"], power: ["idle","power","battery"],
            security: ["lock","polkit","fingerprint"], system: ["agents","local-models","system-update"],
            storage: ["dropbox","disk-speedtest"], displays: ["monitor","nightlight","osd"],
            appearance: ["image-picker","background","dev-gallery"]
        }
        for (const icon in groups)
            if (groups[icon].includes(id?.split(".").pop())) return icon
        return "desktop"
    }
    component Art: Item {
        id: art
        required property var entry
        PixelIcon {
            id: fallback
            name: art.entry.icon || (store.themes ? "appearance" : store.pluginIcon(art.entry.id))
            colors: store.app.colors
            ink: store.app.strong
            paper: store.app.surface
            accent: store.app.accent
            scaleFactor: 3
            anchors.centerIn: parent
            visible: !nativeIcon.visible && cover.status !== Image.Ready
        }
        Button {
            id: nativeIcon
            anchors.centerIn: parent
            visible: store.tab==="apps"
            focusPolicy: Qt.NoFocus
            enabled: false
            flat: true
            background: Item {}
            icon.name: visible ? art.entry.id || "" : ""
            icon.source: fallback.source
            icon.color: "transparent"
            icon.width: 46
            icon.height: 46
            display: AbstractButton.IconOnly
        }
        Image {
            id: cover
            anchors.fill: parent
            clip: true
            source: art.visible ? art.entry.image || "" : ""
            sourceSize.width: 720
            asynchronous: true
            fillMode: store.themes ? Image.PreserveAspectCrop : Image.PreserveAspectFit
        }
    }

    GridView {
        id: grid
        objectName: "storeGrid"
        anchors.top: controls.bottom
        anchors.topMargin: 14
        anchors.bottom: parent.bottom
        width: parent.width+gap
        readonly property int gap: 12
        readonly property int columns: Math.max(1,Math.min(store.themes ? 3 : 2,Math.floor(width/(store.fs*(store.themes ? 17 : 22)))))
        cellWidth: Math.floor(width/columns)
        readonly property int imageHeight: store.gallery ? Math.round((cellWidth-gap)*(store.themes ? 0.5625 : 0.40)) : 0
        cellHeight: imageHeight+(store.themes ? store.fs*2+52 : store.fs*5+77)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: store.results.items
        ScrollBar.vertical: ScrollBar {}
        Keys.onReturnPressed: store.inspect(store.results.items[currentIndex])
        footer: Item {
            width: grid.width-grid.gap
            height: more.visible ? more.height+24 : 0
            Action {
                id: more
                anchors.horizontalCenter: parent.horizontalCenter
                visible: grid.count < store.results.total
                text: qsTr("Show more")
                primary: true
                onClicked: {
                    const first = grid.count
                    store.limit += 48
                    store.update()
                    grid.positionViewAtIndex(first,GridView.Beginning)
                }
            }
        }
        Type {
            anchors.centerIn: parent
            visible: !grid.count && !store.catalog.busy && !store.catalog.notice
            text: qsTr("No matches")
            color: store.app.soft
        }
        delegate: AbstractButton {
            id: card
            required property var modelData
            required property int index
            objectName: "listing-"+index
            width: grid.cellWidth-grid.gap
            height: grid.cellHeight-grid.gap
            hoverEnabled: true
            focusPolicy: Qt.StrongFocus
            Accessible.name: modelData.name+" · "+store.sourceLabel(modelData)
            onClicked: store.inspect(modelData)
            Keys.onReturnPressed: store.inspect(modelData)
            onVisualFocusChanged: if (visualFocus) grid.positionViewAtIndex(index,GridView.Contain)
            background: Rectangle {
                radius: store.app.curve
                color: card.hovered ? store.app.hover : store.app.panel
                border.color: card.hovered || card.visualFocus || (grid.visualFocus && card.GridView.isCurrentItem) ? store.app.accent : store.app.edge
            }
            Rectangle {
                visible: store.gallery
                x: 2
                y: 2
                width: card.width-4
                height: grid.imageHeight
                color: store.app.surface
            }
            Art {
                id: art
                entry: card.modelData
                x: store.gallery ? 2 : store.app.rtl ? card.width-72 : 14
                y: store.gallery ? 2 : 12
                width: store.gallery ? card.width-4 : 56
                height: store.gallery ? grid.imageHeight : 52
            }
            Column {
                y: store.gallery ? art.height+12 : 16
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: store.gallery ? 16 : 82
                anchors.rightMargin: 14
                spacing: 5
                RowLayout {
                    width: parent.width
                    Type {
                        Layout.fillWidth: true
                        text: card.modelData.name
                        font.bold: true
                        font.pixelSize: store.fs+1
                        color: store.app.strong
                    }
                    Glyph { visible: store.themes && card.modelData.installed; name: "check"; side: 15; ink: store.app.accent }
                }
                Type {
                    width: parent.width
                    text: store.themes ? "@"+card.modelData.author : store.sourceLabel(card.modelData)
                          +(store.remote ? "  ·  @"+card.modelData.author : "")
                    color: store.themes ? store.app.soft : store.app.accent
                    font.pixelSize: store.fs-2
                }
            }
            Type {
                visible: !store.themes
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 17
                y: grid.imageHeight+store.fs*2+37
                text: card.modelData.description || ""
                wrapMode: Text.Wrap
                maximumLineCount: 2
                font.pixelSize: store.fs-2
            }
            RowLayout {
                visible: !store.themes
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 17
                anchors.rightMargin: 17
                anchors.bottomMargin: 12
                spacing: 6
                Type {
                    Layout.fillWidth: true
                    color: store.app.soft
                    text: card.modelData.category || ""
                    font.pixelSize: store.fs-2
                }
                Glyph { visible: !!card.modelData.installed; name: "check"; ink: store.app.accent; side: 14 }
                Type { visible: !!card.modelData.installed; text: qsTr("Installed"); font.pixelSize: store.fs-2; color: store.app.accent }
                Glyph { name: "next"; side: 14; ink: store.app.soft; rotation: store.app.rtl ? 180 : 0 }
            }
        }
    }
    Popup {
        id: details
        objectName: "storeDetails"
        anchors.centerIn: Overlay.overlay
        width: Math.min(store.app.width-44,580)
        height: Math.min(store.app.height-44,detailBody.implicitHeight+44)
        modal: true
        focus: true
        padding: 22
        onOpened: { detailScroll.contentY = 0; cancel.forceActiveFocus() }
        background: Rectangle { color: store.app.bg; radius: store.app.curve; border.color: store.app.accent; border.width: 2 }
        Overlay.modal: Rectangle { color: "#99000000" }
        contentItem: Flickable {
            id: detailScroll
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentHeight: detailBody.implicitHeight
            ScrollBar.vertical: ScrollBar {}
            Column {
                id: detailBody
                width: parent.width
                spacing: 15
                LayoutMirroring.enabled: store.app.rtl
                LayoutMirroring.childrenInherit: true
                Type { width: parent.width; color: store.app.accent; text: store.sourceLabel(store.selection) }
                Type { width: parent.width; font.bold: true; font.pixelSize: store.fs+7; text: store.selection.name || ""; wrapMode: Text.Wrap }
                Art {
                    width: parent.width
                    height: Math.min(250,width*0.5625)
                    visible: !!store.selection.image
                    entry: store.selection
                }
                Type {
                    visible: !!text
                    width: parent.width
                    text: store.selection.description || ""
                    wrapMode: Text.Wrap
                }
                Type {
                    width: parent.width
                    color: store.app.soft
                    wrapMode: Text.Wrap
                    text: store.selection.repo || [store.tab==="apps" ? store.selection.source+"/"+store.selection.id : store.selection.id,
                            store.selection.localVersion || store.selection.version,store.selection.size].filter(Boolean).join("  ·  ")
                }
                Type {
                    width: parent.width
                    visible: !!text
                    wrapMode: Text.Wrap
                    text: store.themes ? store.selection.installed ? qsTr("This folder is already in use. Your files will be kept.")
                                    : qsTr("Community theme. Review the source before adding it. Your desktop stays unchanged until you apply it.")
                          : store.plugins ? store.selection.installed ? qsTr("Manage plugins in the Omarchy menu.")
                                    : (store.selection.sha ? qsTr("The directory verified revision %1.").arg(store.selection.sha.slice(0,10))+" " : "")
                                      + qsTr("Plugins run with your account’s permissions. Omarchy downloads the latest code, which can change. Review it before enabling.")
                          : qsTr("Review the package transaction and confirm in the terminal.")
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    Action { id: cancel; text: qsTr("Close"); onClicked: details.close() }
                    Action {
                        visible: !!store.selection.repo
                        text: qsTr("View source")
                        onClicked: Qt.openUrlExternally(store.selection.repo)
                    }
                    Action {
                        visible: !!store.selection.sha
                        text: qsTr("Verified snapshot")
                        onClicked: Qt.openUrlExternally(store.selection.repo+"/tree/"+store.selection.sha)
                    }
                    Repeater {
                        model: store.selection.managed ? [["update",qsTr("Update")],["remove",qsTr("Remove")]] : []
                        delegate: Action {
                            required property var modelData
                            text: modelData[1]
                            enabled: !store.catalog.busy
                            onClicked: {
                                details.close()
                                store.catalog.activate(store.selection.key,true,modelData[0])
                            }
                        }
                    }
                    Action {
                        primary: true
                        enabled: !store.catalog.busy
                        objectName: "storeAction"
                        text: store.themes ? store.selection.installed ? qsTr("Appearance") : qsTr("Add theme")
                            : store.selection.installed ? store.plugins ? qsTr("Manage") : qsTr("Remove") : qsTr("Install")
                        onClicked: {
                            details.close()
                            if (store.themes && store.selection.installed) store.app.go("appearance")
                            else store.catalog.activate(store.selection.key,!!store.selection.installed,"")
                        }
                    }
                }
            }
        }
    }
}
