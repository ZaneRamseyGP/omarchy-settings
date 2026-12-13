import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Column {
    id: library
    required property var app
    required property real availableHeight
    signal manage()
    readonly property bool typing: filter.activeFocus
    readonly property int fs: app.fs
    readonly property bool wide: width >= fs*42
    readonly property int columns: Math.max(2, Math.min(5, Math.floor((width+12)/(fs*10+12))))
    readonly property string selected: app.previewId || app.activeId
    property string mode: "all"
    readonly property string term: filter.text.trim().toLowerCase()
    readonly property var matches: {
        if (!app.expanded) return app.collection
        return app.collection.filter(entry => {
            if (!app.wallpapers && mode !== "all") {
                if (mode === "extra" ? !entry.extra : entry.light !== (mode === "light")) return false
            }
            return entry.name.toLowerCase().includes(term)
        })
    }
    readonly property int position: matches.findIndex(entry => entry.id === selected)
    // Reuse the thumbnail delegates while stepping through the entire library.
    readonly property int start: app.expanded || position < 0 ? 0 : Math.floor(position/columns)*columns
    readonly property bool shortWindow: availableHeight < 500
    spacing: 15

    function clearSearch() {
        filter.clear()
        grid.forceActiveFocus()
    }
    function resetFilter() {
        mode = "all"
        filter.clear()
        grid.positionViewAtBeginning()
    }
    function browse(step) {
        if (!matches.length) return
        const next = position < 0 ? (step > 0 ? 0 : matches.length-1)
                                  : (position+step+matches.length)%matches.length
        app.selectPreview(matches[next].id)
        if (app.expanded) grid.positionViewAtIndex(next,GridView.Contain)
    }
    Connections {
        target: library.app
        function onWallpapersChanged() { library.resetFilter() }
        function onExpandedChanged() {
            library.resetFilter()
            if (library.app.expanded && library.position >= 0)
                Qt.callLater(() => grid.positionViewAtIndex(library.position, GridView.Contain))
        }
    }

    component Type: Text {
        font.family: library.app.uiFont
        font.pixelSize: library.fs-1
        color: library.app.fg
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    component ButtonBase: AbstractButton {
        id: button
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) click() }
        background: Rectangle {
            radius: Math.min(11,library.app.curve)
            color: button.hovered ? library.app.hover : "transparent"
            border.color: button.visualFocus ? library.app.accent : "transparent"
        }
    }
    component Tab: ButtonBase {
        id: tab
        required property bool wallpapers
        readonly property bool chosen: library.app.wallpapers === wallpapers
        implicitWidth: tabText.implicitWidth+20
        implicitHeight: library.fs+25
        Accessible.role: Accessible.PageTab
        Accessible.selected: chosen
        onClicked: if (!chosen) library.app.switchCollection(wallpapers)
        Type {
            id: tabText
            anchors.centerIn: parent
            text: tab.text
            font.bold: tab.chosen
            color: tab.chosen ? library.app.accent : library.app.soft
        }
        Rectangle {
            visible: tab.chosen
            anchors.bottom: parent.bottom
            width: parent.width
            height: 2
            color: library.app.accent
        }
    }
    ThemeBanner {
        id: banner
        width: parent.width
        height: library.shortWindow && library.app.expanded ? 175 : implicitHeight
        color: library.app.surface
        ink: library.app.strong
        accent: library.app.accent
        accentInk: library.app.accentInk
        textSize: library.fs
        uiFont: library.app.uiFont
        wallpapers: library.app.wallpapers
        previewing: !!library.app.candidate
        title: library.app.preview?.name || library.app.look.name || qsTr("Custom")
        wallpaper: library.app.candidate ? library.app.candidate.image : library.app.look.image || ""
        swatches: library.app.preview ? library.app.preview.palette : [theme.colors.red,theme.colors.orange,
                   theme.colors.yellow,theme.colors.green,theme.colors.blue,theme.colors.magenta]
        count: library.matches.length
        position: library.position+1
        enabled: !backend.loading
        onStep: direction => library.browse(direction)
        onChangeWallpaper: {
            if (wallpapers) backend.apply("addBackground","",false)
            else library.app.switchCollection(true)
        }
        onApplyPreview: {
            if (library.app.candidate)
                backend.apply(wallpapers ? "background" : "theme",library.app.candidate.id,false)
        }
        onCancelPreview: library.app.previewId = ""
    }
    Item {
        width: parent.width
        height: tabs.implicitHeight
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: library.app.edge }
        RowLayout {
            id: tabs
            width: parent.width
            spacing: 5
            Tab { objectName: "themesTab"; wallpapers: false; text: qsTr("Themes") }
            Tab { objectName: "wallpapersTab"; wallpapers: true; text: qsTr("Wallpapers") }
            Item { Layout.fillWidth: true }
            ButtonBase {
                id: all
                objectName: "allThemes"
                visible: library.app.collection.length > library.columns || library.app.expanded
                implicitWidth: allText.implicitWidth+32
                implicitHeight: library.fs+20
                text: library.app.expanded ? qsTr("Show less") : qsTr("View all (%1)").arg(library.app.collection.length)
                onClicked: library.app.expanded = !library.app.expanded
                Type {
                    id: allText
                    anchors.left: parent.left
                    anchors.leftMargin: 7
                    anchors.verticalCenter: parent.verticalCenter
                    color: library.app.accent
                    text: all.text
                }
                Glyph {
                    name: "down"
                    side: 15
                    ink: library.app.accent
                    rotation: library.app.expanded ? 180 : 0
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            ButtonBase {
                id: explore
                objectName: "getThemes"
                visible: !library.app.wallpapers
                text: qsTr("Get themes")
                implicitHeight: library.fs+20
                implicitWidth: shopLabel.visible ? shopLabel.implicitWidth+40 : implicitHeight
                onClicked: library.app.openStore("themes")
                ToolTip.visible: hovered && !shopLabel.visible
                ToolTip.text: text
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    Glyph { name: "store"; side: 16; ink: library.app.accent; anchors.verticalCenter: parent.verticalCenter }
                    Type { id: shopLabel; visible: library.width > library.fs*48; color: library.app.accent; text: explore.text }
                }
            }
            ButtonBase {
                id: manageButton
                objectName: "manageAppearance"
                text: qsTr("Manage")
                implicitHeight: library.fs+20
                implicitWidth: manageLabel.visible ? manageLabel.implicitWidth+40 : implicitHeight
                onClicked: library.manage()
                ToolTip.visible: hovered && !library.wide
                ToolTip.text: qsTr("Manage appearance")
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    Glyph { name: "more"; side: 16; ink: library.app.fg; anchors.verticalCenter: parent.verticalCenter }
                    Type { id: manageLabel; visible: library.wide; text: manageButton.text }
                }
            }
        }
    }
    RowLayout {
        id: filters
        visible: library.app.expanded
        width: parent.width
        spacing: 6
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: library.fs+20
            color: library.app.surface
            border.color: filter.activeFocus ? library.app.accent : library.app.edge
            radius: Math.min(library.app.curve,4)
            Glyph { name: "search"; side: 16; ink: library.app.soft; anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter }
            TextInput {
                id: filter
                objectName: "librarySearch"
                anchors.fill: parent
                anchors.leftMargin: 34
                anchors.rightMargin: 30
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                color: library.app.strong
                font.family: library.app.uiFont
                font.pixelSize: library.fs-1
                selectByMouse: true
                selectionColor: library.app.accent
                selectedTextColor: library.app.accentInk
                Accessible.name: library.app.wallpapers ? qsTr("Find a wallpaper") : qsTr("Find a theme")
                Type { anchors.fill: parent; visible: !filter.text; text: filter.Accessible.name; color: library.app.soft }
                onAccepted: if (library.matches.length) {
                    library.app.selectPreview(library.matches[0].id)
                    grid.forceActiveFocus()
                }
                onTextChanged: grid.positionViewAtBeginning()
            }
            ButtonBase {
                visible: !!filter.text
                anchors.right: parent.right
                width: 30
                height: parent.height
                Accessible.name: qsTr("Clear search")
                onClicked: { filter.clear(); filter.forceActiveFocus() }
                Glyph { anchors.centerIn: parent; name: "close"; side: 15; ink: library.app.fg }
            }
        }
        Repeater {
            model: library.app.wallpapers ? [] : [["all",qsTr("All")],["dark",qsTr("Dark")],
                ["light",qsTr("Light")],["extra",qsTr("Custom")]].slice(0,library.app.look.extras ? 4 : 3)
            delegate: ButtonBase {
                id: chip
                required property var modelData
                readonly property bool chosen: library.mode === modelData[0]
                objectName: "filter-"+modelData[0]
                text: modelData[1]
                implicitWidth: chipText.implicitWidth+(library.wide ? 28 : 12)
                implicitHeight: library.fs+20
                Accessible.role: Accessible.RadioButton
                Accessible.checked: chosen
                onClicked: { library.mode = modelData[0]; grid.positionViewAtBeginning() }
                background: Rectangle {
                    radius: Math.min(library.app.curve,4)
                    color: chip.chosen ? library.app.accent : chip.hovered ? library.app.hover : library.app.panel
                    border.color: chip.visualFocus ? library.app.strong : "transparent"
                }
                Type { id: chipText; anchors.centerIn: parent; text: chip.text; color: chip.chosen ? library.app.accentInk : library.app.fg }
            }
        }
    }
    GridView {
        id: grid
        WheelScroll { flickable: grid }
        objectName: "themeGrid"
        readonly property int gap: 12
        readonly property real thumb: Math.round((cellWidth-gap)*0.57)
        width: parent.width+gap
        cellWidth: Math.floor(width/library.columns)
        cellHeight: thumb+library.fs+32
        height: library.app.expanded ? Math.max(cellHeight,library.availableHeight-y-16) : cellHeight-9
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: library.app.expanded
        model: library.app.expanded ? library.matches : library.matches.slice(library.start,library.start+library.columns)
        ScrollBar.vertical: ScrollBar { policy: library.app.expanded ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff }
        Type {
            visible: grid.count === 0
            anchors.centerIn: parent
            text: library.app.wallpapers ? qsTr("No wallpapers found") : qsTr("No themes found")
            color: library.app.soft
        }
        delegate: ButtonBase {
            id: card
            required property var modelData
            required property int index
            readonly property bool chosen: modelData.id === library.selected
            readonly property bool active: modelData.id === library.app.activeId
            objectName: (library.app.wallpapers ? "background-" : "theme-")+modelData.id
            width: grid.cellWidth-grid.gap
            height: grid.cellHeight-grid.gap
            Accessible.name: modelData.name
            Accessible.role: Accessible.RadioButton
            Accessible.checked: chosen
            ToolTip.visible: hovered && label.truncated
            ToolTip.text: modelData.name
            onVisualFocusChanged: if (visualFocus) grid.positionViewAtIndex(index,GridView.Contain)
            onClicked: {
                library.app.selectPreview(modelData.id)
                if (library.app.previewId && !library.app.expanded) banner.focusApply()
            }
            background: Item {}
            Rectangle {
                width: parent.width
                height: grid.thumb
                color: "transparent"
                radius: 7
                border.width: card.chosen || card.visualFocus ? 2 : 1
                border.color: card.visualFocus ? library.app.strong : card.chosen ? library.app.accent
                             : card.hovered ? library.app.fg : "transparent"
                DesktopTile {
                    anchors.fill: parent
                    anchors.margins: 4
                    scheme: card.modelData
                    showWindows: !library.app.wallpapers && (card.hovered || card.visualFocus || !scheme.image)
                }
            }
            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                y: grid.thumb+5
                spacing: 4
                Type {
                    id: label
                    Layout.fillWidth: true
                    text: card.modelData.name
                    color: card.chosen ? library.app.accent : library.app.strong
                    font.bold: card.chosen
                }
                Glyph { visible: card.active; name: "check"; side: 15; ink: library.app.accent }
            }
        }
    }
}
