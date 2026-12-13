import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: store
    required property var app
    required property string initial
    readonly property var catalog: backend.store
    readonly property int fs: app.fs
    readonly property int gutter: Math.max(width < 720 ? 18 : 36,(width-1120)/2)
    readonly property int inner: width-2*gutter
    readonly property bool narrow: inner < fs*64
    readonly property bool home: tab==="discover" && !query.text.trim()
    readonly property bool detail: !!selection.key
    readonly property bool browsing: !detail && !home
    readonly property var tabs: [["discover",qsTr("Discover"),"compass"],["apps",qsTr("Apps"),"apps"],
                                 ["plugins",qsTr("Plugins"),"puzzle"],["themes",qsTr("Themes"),"appearance"]]
    property var previousFocus: null
    property var relatedHistory: []
    property var trail: []
    property real restoreY: 0
    property string zoomImage: ""
    readonly property bool typing: query.activeFocus
    readonly property bool modalOpen: categories.popup.visible || lightbox.visible
    property string tab: initial
    property string filter: initial==="plugins" ? "builtin" : "all"
    property string category: ""
    property int limit: 48
    property var selection: ({})
    readonly property bool gallery: themes || (remote && height > 430)
    readonly property bool themes: tab === "themes"
    readonly property bool plugins: tab === "plugins"
    readonly property bool remote: themes || (plugins && filter !== "builtin" && filter !== "installed")
    readonly property string section: plugins ? (remote ? "community" : filter==="installed" ? "local" : "builtin") : themes ? "themes" : "apps"
    readonly property var filters: themes ? [["all",qsTr("Community")],["installed",qsTr("On disk")]]
        : plugins ? [["builtin",qsTr("Built-in")],["reviewed",qsTr("Verified snapshot")],["other",qsTr("Unverified")],["installed",qsTr("Installed")]]
        : [["all",qsTr("All")],["omarchy","Omarchy"],["arch","Arch Linux"],["installed",qsTr("Installed")]]
    property var results: ({items:[],total:0})

    function update() {
        const oldY = grid.contentY
        results = catalog.search(query.text.trim(),filter,category,limit)
        if (!catalog.busy && restoreY > 0) {
            const y = restoreY
            restoreY = 0
            Qt.callLater(() => {
                const target = home ? discover : grid
                target.contentY = Math.min(y,Math.max(0,target.contentHeight-target.height))
            })
        } else grid.contentY = Math.max(0,Math.min(oldY,grid.contentHeight-grid.height))
    }
    function reset() {
        limit = 48
        update()
        grid.positionViewAtBeginning()
    }
    function clearSearch() {
        if (!query.text && !typing) return false
        query.clear()
        store.forceActiveFocus()
        return true
    }
    function enlarge(url) {
        zoomImage = url
        lightbox.open()
    }
    function pageBy(direction) {
        const scroller = home ? discover : grid
        scroller.contentY = Math.max(0,Math.min(scroller.contentHeight-scroller.height,
                                      scroller.contentY+direction*scroller.height*0.85))
    }
    function reload(refresh) { catalog.load(section,refresh) }
    function find() {
        if (detail) closeDetail()
        query.forceActiveFocus()
        query.selectAll()
    }
    function closeDetail() {
        relatedHistory = []
        selection = {}
        if (previousFocus && previousFocus.visible) previousFocus.forceActiveFocus()
        else store.forceActiveFocus()
    }
    function back() {
        if (relatedHistory.length) {
            selection = catalog.lookup(relatedHistory[relatedHistory.length-1])
            relatedHistory = relatedHistory.slice(0,-1)
            return
        }
        if (detail) { closeDetail(); return }
        if (clearSearch()) return
        if (trail.length) {
            const last = trail[trail.length-1]
            trail = trail.slice(0,-1)
            choose(last.tab,last.scope,last.category)
            restoreY = last.y
            if (!catalog.busy) update()
        } else if (tab!=="discover" && initial==="discover") choose("discover","all")
        else app.go(app.returnSection)
    }
    function visit(which,scope,group) {
        trail = trail.concat([{tab:tab,scope:filter,category:category,y:home ? discover.contentY : grid.contentY}])
        choose(which,scope,group)
    }
    function navigate(which) {
        trail = []
        choose(which,which==="plugins" ? "builtin" : "all")
    }
    function choose(which,scope,group) {
        if (detail) closeDetail()
        restoreY = 0
        const before = section
        if (tab !== which || which==="discover") query.clear()
        tab = which
        filter = scope
        category = group || ""
        if (which==="discover") discover.contentY = 0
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
        if (detail) relatedHistory = relatedHistory.concat([selection.key])
        else previousFocus = app.activeFocusItem
        selection = item
        page.forceActiveFocus()
    }
    Component.onCompleted: reload(false)
    Connections {
        target: store.catalog
        function onChanged() {
            if (!store.catalog.busy && store.category && !Array.from(store.catalog.categories).includes(store.category))
                store.category = ""
            store.update()
            if (!store.catalog.busy && store.detail) {
                const refreshed = store.catalog.lookup(store.selection.key)
                if (refreshed.key) store.selection = refreshed
                else store.closeDetail()
            }
        }
    }
    Shortcut { sequence: "Alt+Left"; enabled: store.visible && !store.app.modalOpen; onActivated: store.back() }
    Shortcut { sequence: "PgDown"; enabled: store.visible && !store.app.modalOpen && !store.detail; onActivated: store.pageBy(1) }
    Shortcut { sequence: "PgUp"; enabled: store.visible && !store.app.modalOpen && !store.detail; onActivated: store.pageBy(-1) }
    Shortcut { sequence: "Ctrl+0"; enabled: store.visible && !store.app.modalOpen; onActivated: store.navigate("discover") }
    Shortcut { sequence: "Ctrl+1"; enabled: store.visible && !store.app.modalOpen; onActivated: store.navigate("apps") }
    Shortcut { sequence: "Ctrl+2"; enabled: store.visible && !store.app.modalOpen; onActivated: store.navigate("plugins") }
    Shortcut { sequence: "Ctrl+3"; enabled: store.visible && !store.app.modalOpen; onActivated: store.navigate("themes") }
    Shortcut { sequence: "Ctrl+4"; enabled: store.visible && !store.app.modalOpen; onActivated: store.choose("plugins","reviewed") }
    Shortcut { sequence: "Ctrl+I"; enabled: !store.detail && store.visible && !store.app.modalOpen; onActivated: store.inspect(store.results.items[Math.max(0,grid.currentIndex)]) }
    Shortcut { sequence: "Ctrl+L"; enabled: store.visible && !store.app.modalOpen; onActivated: store.find() }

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
    Rectangle {
        id: header
        width: parent.width
        color: store.app.surface
        height: store.narrow ? store.fs*2+84 : store.fs+64
        Rectangle { width: parent.width; height: 1; color: store.app.edge; anchors.bottom: parent.bottom }
        RowLayout {
            x: store.gutter
            width: store.inner
            height: store.narrow ? store.fs+39 : parent.height
            spacing: store.narrow ? 7 : 15
            Action {
                objectName: "leaveStore"
                id: leaveStore
                property string backText: store.inner > 560 ? qsTr("Settings") : ""
                Accessible.name: qsTr("Back to Settings")
                implicitWidth: label.implicitWidth+39
                onClicked: store.app.go(store.app.returnSection)
                Row {
                    anchors.centerIn: parent
                    spacing: 5
                    Glyph { name: "next"; rotation: store.app.rtl ? 0 : 180; side: 16; ink: store.app.soft; anchors.verticalCenter: parent.verticalCenter }
                    Type { id: label; text: leaveStore.backText; color: store.app.soft }
                }
            }
            Rectangle { implicitHeight: 26; implicitWidth: 1; color: store.app.edge }
            PixelIcon {
                name: "store"; colors: store.app.colors; ink: store.app.strong; paper: store.app.surface; accent: store.app.accent
                scaleFactor: 2; Layout.preferredWidth: 32; Layout.preferredHeight: 32
            }
            Type { text: qsTr("Store"); font.bold: true; font.pixelSize: store.fs+6; color: store.app.strong }
            Item { id: tabSlot; visible: !store.narrow; Layout.preferredWidth: nav.implicitWidth; Layout.fillHeight: true }
            Item { Layout.fillWidth: true; visible: !store.narrow }
            Rectangle {
                Layout.fillWidth: true
                Layout.maximumWidth: 360
                implicitWidth: 160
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
                    onTextChanged: { if (store.detail) store.closeDetail(); store.reset() }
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
            Action {
                implicitWidth: 35
                Accessible.name: qsTr("Refresh")
                enabled: !store.catalog.busy
                onClicked: store.reload(true)
                Glyph { anchors.centerIn: parent; name: "reload"; ink: store.app.soft }
            }
        }
        Row {
            id: nav
            parent: store.narrow ? header : tabSlot
            height: store.narrow ? store.fs+45 : tabSlot.height
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            Repeater {
                model: store.tabs
                delegate: Action {
                    id: tabButton
                    required property var modelData
                    objectName: "store-"+modelData[0]
                    line: true
                    implicitHeight: nav.height
                    implicitWidth: store.narrow ? Math.floor(store.inner/4) : tabTitle.implicitWidth+50
                    primary: store.tab === modelData[0]
                    Accessible.name: modelData[1]
                    Accessible.role: Accessible.PageTab
                    Accessible.selected: primary
                    onClicked: store.navigate(modelData[0])
                    Row {
                        anchors.centerIn: parent
                        spacing: 7
                        Glyph { visible: store.inner > store.fs*38; name: tabButton.modelData[2]; side: 17; ink: tabTitle.color; anchors.verticalCenter: parent.verticalCenter }
                        Type {
                            id: tabTitle
                            font.pixelSize: store.fs
                            text: tabButton.modelData[1]
                            width: store.narrow ? Math.min(implicitWidth,tabButton.width-8-(store.inner > store.fs*38 ? 24 : 0)) : implicitWidth
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 10
                            font.bold: tabButton.primary
                            color: tabButton.primary ? store.app.accent : store.app.soft
                        }
                    }
                }
            }
        }
    }
    StoreDiscover {
        id: discover
        storeView: store
        visible: store.home && !store.detail
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        width: parent.width
    }
    Column {
        id: controls
        visible: store.browsing
        x: store.gutter
        width: store.inner
        anchors.top: header.bottom
        anchors.topMargin: 14
        spacing: store.height < 520 ? 5 : 12
        Flow {
            width: parent.width
            spacing: 4
            Action {
                visible: store.trail.length>0 || store.initial!=="discover"
                objectName: "collectionBack"
                text: qsTr("Back")
                onClicked: store.back()
            }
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

    GridView {
        id: grid
        objectName: "storeGrid"
        visible: store.browsing
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: controls.bottom
        anchors.topMargin: 14
        anchors.bottom: parent.bottom
        width: store.inner+gap
        readonly property int gap: 12
        readonly property int columns: Math.max(1,Math.min(store.themes ? 4 : 3,Math.floor(width/(store.fs*(store.themes ? 17 : 22)))))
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
            onVisualFocusChanged: if (visualFocus) {
                grid.currentIndex = index
                grid.positionViewAtIndex(index,GridView.Contain)
            }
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
            StoreArt {
                id: art
                app: store.app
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
        id: lightbox
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 10
        width: store.width-32
        height: store.height-32
        background: Rectangle { color: store.app.surface; border.color: store.app.edge; radius: store.app.curve }
        Overlay.modal: Rectangle { color: "#bb000000" }
        onClosed: store.zoomImage = ""
        contentItem: Item {
            Image {
                anchors.fill: parent
                anchors.topMargin: dismiss.height+6
                source: store.zoomImage
                sourceSize.width: 1800
                asynchronous: true
                fillMode: Image.PreserveAspectFit
            }
            Action {
                id: dismiss
                anchors.right: parent.right
                text: qsTr("Close")
                onClicked: lightbox.close()
            }
        }
    }
    Loader {
        id: page
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        width: parent.width
        active: store.detail
        sourceComponent: StoreDetail {
            storeView: store
            entry: store.selection
        }
    }
}
