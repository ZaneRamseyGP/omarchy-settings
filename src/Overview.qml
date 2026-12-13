import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Column {
    id: panel
    required property var app
    readonly property int fs: app.fs
    readonly property bool wide: width > fs*43
    readonly property var info: app.look
    readonly property var rows: backend.page.groups[0]?.rows || []
    readonly property var toggles: rows.filter(item => item.kind==="toggle")
    readonly property var brightness: rows.find(row => row.id==="brightness" && row.kind==="slider")
    readonly property var shortcuts: [
        ["network",qsTr("Join a network"),"connections"],["sound",qsTr("Audio devices"),"sink"],["displays",qsTr("Display settings"),"monitor"],
        ["input",qsTr("Keyboard shortcuts"),"keys"],["devices",qsTr("Pair a device"),"pair"],["system",qsTr("System updates"),"update"]
    ]
    spacing: 22

    component Type: Text {
        color: panel.app.strong
        font.family: panel.app.mono
        font.pixelSize: panel.fs
        textFormat: Text.PlainText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    component Link: AbstractButton {
        id: link
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) click() }
        onVisualFocusChanged: if (visualFocus) panel.app.reveal(link)
        property bool active: false
        background: Rectangle {
            radius: panel.app.curve
            color: link.hovered ? panel.app.hover : link.active ? Qt.tint(panel.app.bg,Qt.alpha(panel.app.accent,0.11)) : panel.app.panel
            border.color: link.hovered || link.visualFocus || link.active ? panel.app.accent : panel.app.edge
        }
    }

    GridLayout {
        width: parent.width
        columns: panel.wide ? 2 : 1
        columnSpacing: 14
        rowSpacing: 12
        Link {
            id: desktop
            objectName: "overview-appearance"
            Layout.fillWidth: true
            Layout.preferredWidth: 420
            Layout.preferredHeight: Math.max(panel.fs*13,212)
            Accessible.name: qsTr("Appearance")
            onClicked: panel.app.go("appearance")
            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                color: panel.app.surface
                clip: true
                Image {
                    id: image
                    anchors.fill: parent
                    source: panel.info.image || ""
                    asynchronous: true
                    sourceSize.width: 1080
                    fillMode: Image.PreserveAspectCrop
                }
                Skyline { anchors.fill: parent; visible: image.status!==Image.Ready; app: panel.app }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: panel.fs*2+33
                    color: Qt.alpha(panel.app.surface,0.94)
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 15
                        spacing: 12
                        PixelIcon {
                            name: "appearance"; scaleFactor: 2
                            colors: panel.app.colors; paper: panel.app.surface; accent: panel.app.accent; ink: panel.app.fg
                            Layout.preferredWidth: 32; Layout.preferredHeight: 32
                        }
                        Column {
                            Layout.fillWidth: true
                            spacing: 2
                            Type { width: parent.width; font.pixelSize: panel.fs-3; text: qsTr("Current theme").toUpperCase(); font.letterSpacing: 1; color: panel.app.soft }
                            Type { width: parent.width; text: panel.info.name || qsTr("Appearance"); font.bold: true; font.pixelSize: panel.fs+2 }
                        }
                        Glyph { name: "next"; ink: panel.app.accent; rotation: panel.app.rtl ? 180 : 0 }
                    }
                }
            }
        }
        GridLayout {
            Layout.preferredWidth: 302
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: panel.wide || panel.width < 490 ? 1 : 2
            columnSpacing: 12; rowSpacing: 12
            Link {
                objectName: "overview-windows"
                Accessible.name: qsTr("Workspace layout")
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 86
                onClicked: panel.app.go("windows")
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 15
                    LayoutDiagram {
                        mode: panel.info.layout || "dwindle"
                        wallpaper: panel.info.image || ""
                        paper: panel.app.surface; accent: panel.app.accent; ink: panel.app.fg
                        style: ({})
                        Layout.preferredWidth: Math.min(101,parent.width*0.38)
                        Layout.preferredHeight: width*0.6
                    }
                    Column {
                        Layout.fillWidth: true
                        spacing: 6
                        Type { width: parent.width; font.bold: true; text: qsTr("Windows") }
                        Type {
                            width: parent.width; color: panel.app.soft; font.pixelSize: panel.fs-1
                            text: ({"dwindle":qsTr("Tiling"),"floating":qsTr("Floating"),"scrolling":qsTr("Scrolling")})[panel.info.layout] || qsTr("Workspace layout")
                        }
                    }
                }
            }
            Link {
                objectName: "overview-storage"
                Accessible.name: qsTr("Storage")
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 86
                onClicked: panel.app.go("storage")
                Column {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 18
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 11
                    RowLayout {
                        width: parent.width
                        Glyph { name: "storage"; ink: panel.app.accent }
                        Type { Layout.fillWidth: true; font.bold: true; text: qsTr("Storage") }
                        Type { visible: !!panel.info.free; font.pixelSize: panel.fs-2; color: panel.app.soft; text: qsTr("%1 free").arg(panel.info.free || "") }
                    }
                    Row {
                        width: parent.width
                        spacing: 3
                        Repeater {
                            model: 22
                            delegate: Rectangle {
                                required property int index
                                width: Math.max(1,(parent.width+3)/22-3)
                                height: 14
                                color: index<Math.round(22*(panel.info.usage||0)) ? panel.app.accent : panel.app.edge
                            }
                        }
                    }
                }
            }
        }
    }
    Column {
        width: parent.width
        visible: panel.toggles.length>0 || !!panel.brightness
        spacing: 13
        Type { text: qsTr("Quick controls"); font.bold: true; font.pixelSize: panel.fs+4 }
        GridLayout {
            width: parent.width
            columns: Math.min(panel.wide && panel.toggles.length!==3 ? 3 : 2,Math.max(1,panel.toggles.length+(panel.brightness ? 1 : 0)))
            rowSpacing: 12; columnSpacing: 12
            Repeater {
                model: panel.toggles
                delegate: Link {
                    id: control
                    required property var modelData
                    objectName: "quick-"+modelData.id
                    Layout.fillWidth: true
                    Layout.preferredWidth: 200
                    Layout.preferredHeight: panel.fs*2+56
                    active: modelData.value==="on"
                    Accessible.name: modelData.title
                    Accessible.role: Accessible.CheckBox
                    Accessible.checked: active
                    onClicked: panel.app.change(modelData,active ? "off" : "on")
                    Column {
                        anchors.fill: parent
                        anchors.margins: 15
                        spacing: 10
                        RowLayout {
                            width: parent.width
                            Glyph { name: ({"wifi":"network","awake":"brightness","dnd":"dnd"})[control.modelData.id] || "more"; ink: control.active ? panel.app.accent : panel.app.soft; side: 20 }
                            Item { Layout.fillWidth: true }
                            Type { text: control.active ? qsTr("On") : qsTr("Off"); color: control.active ? panel.app.accent : panel.app.soft; font.pixelSize: panel.fs-2 }
                            Rectangle {
                                color: control.active ? panel.app.accent : panel.app.edge
                                implicitWidth: 34; implicitHeight: 18; radius: panel.app.curve
                                Rectangle { x: control.active !== panel.app.rtl ? 19 : 3; y: 3; width: 12; height: 12; radius: parent.radius; color: control.active ? panel.app.accentInk : panel.app.fg }
                            }
                        }
                        Type { width: parent.width; text: control.modelData.title; font.bold: true }
                    }
                }
            }
            Rectangle {
                visible: !!panel.brightness
                Layout.fillWidth: true
                Layout.preferredWidth: 210
                Layout.preferredHeight: panel.fs*2+56
                radius: panel.app.curve
                color: panel.app.panel
                border.color: level.visualFocus ? panel.app.accent : panel.app.edge
                Column {
                    anchors.fill: parent
                    anchors.margins: 15
                    RowLayout {
                        width: parent.width
                        Glyph { name: "brightness"; ink: panel.app.accent; side: 20 }
                        Type { text: qsTr("Brightness"); Layout.fillWidth: true; font.bold: true }
                        Type { text: Math.round(level.value)+"%"; color: panel.app.soft; font.pixelSize: panel.fs-2 }
                    }
                    Slider {
                        id: level
                        width: parent.width
                        from: Number(panel.brightness?.choices[0] || 0)
                        to: 100
                        stepSize: 1
                        wheelEnabled: false
                        value: Number(panel.brightness?.value || 0)
                        Accessible.name: qsTr("Brightness")
                        onVisualFocusChanged: if (visualFocus) panel.app.reveal(level)
                        onPressedChanged: if (!pressed && panel.brightness) {
                            panel.app.change(panel.brightness,String(Math.round(value)))
                            value = Qt.binding(() => Number(panel.brightness?.value || 0))
                        }
                    }
                }
            }
        }
    }
    Column {
        width: parent.width
        spacing: 13
        Type { text: qsTr("Common tasks"); font.bold: true; font.pixelSize: panel.fs+4 }
        GridLayout {
            width: parent.width
            columns: panel.wide ? 3 : 2
            rowSpacing: 12; columnSpacing: 12
            Repeater {
                model: panel.shortcuts
                delegate: Link {
                    id: task
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 200
                    Layout.preferredHeight: panel.fs*2+76
                    objectName: "task-"+modelData[0]
                    Accessible.name: modelData[1]
                    onClicked: panel.app.go(modelData[0],modelData[2])
                    Column {
                        anchors.fill: parent; anchors.margins: 15; spacing: 14
                        RowLayout {
                            width: parent.width
                            PixelIcon {
                                name: task.modelData[0]; scaleFactor: 2; colors: panel.app.colors
                                paper: panel.app.surface; accent: panel.app.accent; ink: panel.app.strong
                                Layout.preferredWidth: 32; Layout.preferredHeight: 32
                            }
                            Item { Layout.fillWidth: true }
                            Glyph { name: "next"; side: 15; ink: panel.app.soft; rotation: panel.app.rtl ? 180 : 0 }
                        }
                        Type { width: parent.width; font.bold: true; text: task.modelData[1]; minimumPixelSize: 11; fontSizeMode: Text.HorizontalFit }
                    }
                }
            }
        }
    }
}
