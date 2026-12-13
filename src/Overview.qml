import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Column {
    id: panel
    required property var app
    readonly property int fs: app.fs
    readonly property var info: app.look
    readonly property var rows: backend.page.groups[0]?.rows || []
    readonly property int inset: width < 570 ? 16 : 28
    readonly property bool narrow: width < fs*28
    function control(key) { return rows.find(item => item.id === key) }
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
            color: link.hovered || link.visualFocus ? Qt.alpha(panel.app.strong,0.07) : "transparent"
            border.color: link.visualFocus ? panel.app.accent : "transparent"
            radius: 14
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
                border.color: toggle.visualFocus || toggle.hovered ? panel.app.accent : panel.app.edge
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
                    Type { width: parent.width; font.pixelSize: panel.fs+1; font.weight: Font.DemiBold; text: tile.title; wrapMode: Text.Wrap }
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
        width: parent.width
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
                    Type { Layout.fillWidth: true; text: control.title; font.pixelSize: panel.fs+1; font.weight: Font.DemiBold }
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
            enabled: !!control.row
            onVisualFocusChanged: if (visualFocus) panel.app.reveal(slider)
        }
    }

    Rectangle {
        width: parent.width
        height: controls.height+panel.inset*2
        radius: 30
        border.color: Qt.alpha(panel.app.strong,0.25)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(panel.app.contrast,0.46) }
            GradientStop { position: 1; color: Qt.alpha(panel.app.contrast,0.24) }
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            color: "transparent"
            radius: parent.radius-2
            border.color: Qt.alpha(panel.app.strong,0.055)
        }
        Column {
            id: controls
            x: panel.inset
            y: panel.inset
            width: parent.width-panel.inset*2
            spacing: panel.inset-2
            GridLayout {
                width: parent.width
                columns: panel.narrow ? 1 : 3
                uniformCellHeights: true
                rowSpacing: panel.narrow ? 4 : 16
                columnSpacing: panel.inset-6
                Tile {
                    Layout.fillWidth: true; Layout.preferredWidth: 1
                    key: "wifi"; title: "Wi-Fi"; symbol: row && !active ? "offline" : "network"; page: "network"
                }
                Rectangle { color: panel.app.edge; visible: !panel.narrow; Layout.preferredWidth: 1; Layout.preferredHeight: 38 }
                Tile {
                    Layout.fillWidth: true; Layout.preferredWidth: 1
                    key: "bluetooth"; title: qsTr("Bluetooth"); symbol: "devices"; page: "devices"
                }
                Tile {
                    Layout.fillWidth: true; Layout.preferredWidth: 1
                    key: "dnd"; title: qsTr("Focus"); symbol: "focus"; page: "notifications"
                }
                Rectangle { color: panel.app.edge; visible: !panel.narrow; Layout.preferredWidth: 1; Layout.preferredHeight: 38 }
                Tile {
                    Layout.fillWidth: true; Layout.preferredWidth: 1
                    key: "source.mute"; title: qsTr("Microphone"); symbol: row && !active ? "micOff" : "mic"; page: "sound"; invert: true
                }
            }
            Rule {}
            Level { key: "brightness"; title: qsTr("Display"); symbol: "brightness"; page: "displays" }
            Level { key: "sink.volume"; title: qsTr("Sound"); symbol: "sound"; page: "sound" }
            Rule {}
            Grid {
                id: shortcuts
                width: parent.width
                columns: panel.narrow ? 2 : 4
                Repeater {
                    model: [["input","keys",qsTr("Shortcuts")],["apps","terminal",qsTr("Terminal")],
                            ["power","power",qsTr("Power"),"awake"],["windows","animations",qsTr("Motion")]]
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
        columns: width < panel.fs*42 ? 1 : 3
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
                Layout.preferredHeight: 54+panel.fs*2
                Accessible.name: modelData[1]+", "+modelData[2]
                onClicked: panel.app.go(modelData[0],modelData[3])
                background: Rectangle {
                    radius: panel.app.curve
                    color: summary.hovered ? panel.app.hover : panel.app.panel
                    border.color: summary.visualFocus ? panel.app.accent : panel.app.edge
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 15
                    spacing: 10
                    RoundIcon { app: panel.app; side: 38; name: summary.modelData[0]; ink: panel.app.accent }
                    Column {
                        Layout.fillWidth: true
                        spacing: 4
                        Type { width: parent.width; text: summary.modelData[1]; font.weight: Font.DemiBold }
                        Type { width: parent.width; text: summary.modelData[2]; color: panel.app.soft; font.pixelSize: panel.fs-2 }
                    }
                    Next {}
                }
            }
        }
    }
}
