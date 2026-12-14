import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Column {
    id: panel
    required property var app
    readonly property int fs: app.fs
    readonly property var info: app.look
    readonly property var rows: backend.page.groups[0]?.rows || []
    readonly property int inset: width < 570 || app.urban ? 16 : app.classic ? 30 : 24
    readonly property bool split: app.editorial && width >= fs*43
    readonly property bool dense: app.urban && width >= fs*54
    readonly property bool narrow: width < fs*28
    function control(key) { return app.liveRow(rows.find(item => item.id === key)) }
    function toggle(row) { app.change(row,row.value === "on" ? "off" : "on") }
    spacing: 20

    component Type: Text {
        font.family: panel.app.uiFont
        font.pixelSize: panel.fs
        textFormat: Text.PlainText
        color: panel.app.strong
        elide: Text.ElideRight
    }
    component Link: AbstractButton {
        id: link
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) click() }
        onVisualFocusChanged: if (visualFocus) panel.app.reveal(link)
        background: Rectangle {
            color: Qt.alpha(panel.app.strong,link.down ? 0.105 : link.hovered || link.visualFocus ? 0.056 : 0)
            Behavior on color { enabled: panel.app.moving; ColorAnimation { duration: 100 } }
            border.width: 2
            border.color: link.visualFocus ? panel.app.accent : "transparent"
            radius: panel.app.innerCurve
        }
    }
    component Next: Glyph {
        name: "next"
        side: 16
        rotation: panel.app.rtl ? 180 : 0
        ink: panel.app.soft
    }
    component Rule: Rectangle {
        width: parent.width
        height: 1
        color: panel.app.edge
    }
    component Tile: RowLayout {
        id: tile
        required property string key
        required property string symbol
        required property string title
        required property string page
        property bool invert: false
        readonly property var row: panel.control(key)
        readonly property bool active: !!row && (row.value==="on") !== invert
        readonly property string stateText: !row ? qsTr("Unavailable") : active ? qsTr("On") : qsTr("Off")
        spacing: 5
        Link {
            id: toggle
            objectName: "quick-"+tile.key
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44
            Accessible.name: tile.title
            Accessible.role: Accessible.CheckBox
            Accessible.checked: tile.active
            enabled: !!tile.row
            ToolTip.visible: hovered
            ToolTip.text: tile.row?.title || tile.title
            onClicked: panel.toggle(tile.row)
            background: RoundIcon {
                app: panel.app
                side: 44
                name: tile.symbol
                active: tile.active
                trigger: toggle
                opacity: enabled ? 1 : 0.65
            }
        }
        Link {
            id: route
            objectName: "open-"+tile.key
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(56,description.height+10)
            Accessible.name: tile.title+", "+tile.stateText
            onClicked: panel.app.go(tile.page,tile.key)
            RowLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 2
                Column {
                    id: description
                    Layout.fillWidth: true
                    spacing: 2
                    Type { width: parent.width; font.family: panel.app.displayFont; font.pixelSize: panel.fs+(panel.app.editorial ? 5 : panel.app.urban ? 0 : 1); font.weight: Font.DemiBold; text: tile.title; wrapMode: Text.Wrap }
                    Type { width: parent.width; color: panel.app.soft; font.pixelSize: panel.fs-1; text: tile.stateText }
                }
                Next {}
            }
        }
    }
    component Level: Column {
        id: control
        required property string key
        required property string title
        required property string symbol
        required property string page
        readonly property var row: panel.control(key)
        readonly property var mute: key==="sink.volume" ? panel.control("sink.mute") : null
        readonly property bool muted: mute?.value === "on"
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        RowLayout {
            width: parent.width
            spacing: 0
            Link {
                visible: !!control.mute
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                Accessible.name: control.mute?.title || ""
                Accessible.role: Accessible.CheckBox
                Accessible.checked: control.muted
                onClicked: panel.toggle(control.mute)
                Glyph { anchors.centerIn: parent; side: 21; ink: panel.app.strong; name: control.muted ? "mute" : control.symbol }
            }
            Link {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(38,panel.fs+16)
                Accessible.name: control.title
                onClicked: panel.app.go(control.page,control.key)
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 8
                    Glyph { visible: !control.mute; side: 21; ink: panel.app.strong; name: control.symbol }
                    Type { Layout.fillWidth: true; text: control.title; font.family: panel.app.displayFont; font.pixelSize: panel.fs+(panel.app.editorial ? 5 : 1); font.weight: Font.DemiBold }
                    Type {
                        color: panel.app.soft
                        text: !control.row ? qsTr("Unavailable") : (control.muted ? qsTr("Muted")+"  ·  " : "")+Math.round(slider.value)+"%"
                    }
                    Next {}
                }
            }
        }
        LevelSlider {
            id: slider
            objectName: "quick-"+control.key
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width-12
            app: panel.app
            row: control.row
            muted: control.muted
            enabled: !!control.row
            onVisualFocusChanged: if (visualFocus) panel.app.reveal(slider)
        }
    }

    GlassPane {
        objectName: "overviewGlass"
        app: panel.app
        width: parent.width
        height: controls.height+panel.inset*2
        radius: panel.app.panelRadius
        depth: 1
        Rectangle {
            visible: panel.app.classic
            anchors.fill: parent
            anchors.margins: 6
            color: "transparent"
            border.color: panel.app.edge
            radius: Math.max(0,parent.radius-5)
        }
        Column {
            id: controls
            x: panel.inset
            y: panel.inset
            width: parent.width-panel.inset*2
            spacing: panel.inset-2
            GridLayout {
                width: parent.width
                columns: panel.split ? 3 : 1
                rowSpacing: panel.inset-2
                columnSpacing: panel.inset
                GridLayout {
                    id: tiles
                    Layout.fillWidth: true
                    Layout.preferredWidth: panel.split ? 2 : 1
                    columns: panel.split || panel.narrow ? 1 : panel.dense ? 4 : 3
                    uniformCellHeights: true
                    rowSpacing: panel.split || panel.narrow ? 4 : 14
                    columnSpacing: panel.inset-6
                    Tile {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        key: "wifi"; title: "Wi-Fi"; symbol: row && !active ? "offline" : "network"; page: "network"
                    }
                    Rectangle { color: panel.app.edge; visible: tiles.columns===3; Layout.preferredWidth: 1; Layout.preferredHeight: 38 }
                    Tile {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        key: "bluetooth"; title: qsTr("Bluetooth"); symbol: "devices"; page: "devices"
                    }
                    Tile {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        key: "dnd"; title: qsTr("Focus"); symbol: "focus"; page: "notifications"
                    }
                    Rectangle { color: panel.app.edge; visible: tiles.columns===3; Layout.preferredWidth: 1; Layout.preferredHeight: 38 }
                    Tile {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        key: "source.mute"; title: qsTr("Microphone"); symbol: row && !active ? "micOff" : "mic"; page: "sound"; invert: true
                    }
                }
                Rectangle {
                    Layout.fillWidth: !panel.split
                    Layout.fillHeight: panel.split
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 1
                    color: panel.app.edge
                }
                GridLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: panel.split ? 3 : 1
                    columns: panel.dense || (panel.app.classic && !panel.narrow && panel.width>=panel.fs*41) ? 2 : 1
                    columnSpacing: panel.inset
                    rowSpacing: panel.inset-2
                    Level { key: "brightness"; title: qsTr("Display"); symbol: "brightness"; page: "displays" }
                    Level { key: "sink.volume"; title: qsTr("Sound"); symbol: "sound"; page: "sound" }
                }
            }
            Rule {}
            Grid {
                id: shortcuts
                width: parent.width
                columns: panel.narrow ? 2 : 4
                Repeater {
                    model: [["input","keys",qsTr("Shortcuts")],["apps","terminal",qsTr("Terminal")],
                            ["power","power",qsTr("Power"),"awake"],["windows","animations",qsTr("Motion"),"motionProfile"]]
                    delegate: Link {
                        id: shortcut
                        required property var modelData
                        width: shortcuts.width/shortcuts.columns
                        height: Math.max(62,panel.fs+46)
                        Accessible.name: modelData[2]
                        onClicked: panel.app.go(modelData[0],modelData[3] || modelData[1])
                        Column {
                            anchors.centerIn: parent
                            width: parent.width-6
                            spacing: 6
                            Glyph { anchors.horizontalCenter: parent.horizontalCenter; side: 23; name: shortcut.modelData[1]; ink: panel.app.strong }
                            Type { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: shortcut.modelData[2]; font.pixelSize: panel.fs-1 }
                        }
                    }
                }
            }
        }
    }

    GridLayout {
        width: parent.width
        columns: width < panel.fs*42 || panel.app.urban || panel.app.editorial ? 1 : 3
        columnSpacing: 12
        rowSpacing: 10
        Repeater {
            model: [["appearance",qsTr("Appearance"),panel.info.name || qsTr("Current theme"),""],
                    ["windows",qsTr("Windows"),({"dwindle":qsTr("Tiling"),"floating":qsTr("Floating"),"scrolling":qsTr("Scrolling")})[panel.info.layout] || qsTr("Workspace layout"),"layout"],
                    ["storage",qsTr("Storage"),panel.info.free ? qsTr("%1 free").arg(panel.info.free) : qsTr("Disk usage"),""]]
            delegate: Link {
                id: summary
                required property var modelData
                objectName: "overview-"+modelData[0]
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: (panel.app.urban ? 29 : panel.app.editorial ? 36 : 54)+panel.fs*2
                Accessible.name: modelData[1]+", "+modelData[2]
                onClicked: panel.app.go(modelData[0],modelData[3])
                background: GlassPane {
                    app: panel.app
                    highlighted: summary.hovered
                    pressed: summary.down
                    focused: summary.visualFocus
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 15
                    spacing: 10
                    RoundIcon { visible: !panel.app.editorial; app: panel.app; side: 38; name: summary.modelData[0]; ink: panel.app.accent }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: panel.app.editorial || panel.app.urban ? 2 : 1
                        rowSpacing: 4
                        Type {
                            Layout.fillWidth: true
                            text: summary.modelData[1]
                            font.family: panel.app.displayFont
                            font.pixelSize: panel.fs+(panel.app.editorial ? 5 : 0)
                            font.weight: Font.DemiBold
                        }
                        Type {
                            Layout.maximumWidth: Math.max(1,(summary.width-76)*(parent.columns===2 ? 0.43 : 1))
                            Layout.fillWidth: parent.columns===1
                            text: summary.modelData[2]
                            color: panel.app.soft
                            font.pixelSize: panel.fs-(parent.columns===1 ? 2 : 0)
                        }
                    }
                    Next {}
                }
            }
        }
    }
}
