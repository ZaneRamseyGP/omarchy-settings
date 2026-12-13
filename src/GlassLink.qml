import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

AbstractButton {
    id: link
    required property var app
    property bool nested: false
    objectName: "editGlass"
    implicitHeight: Math.max(60,labels.implicitHeight+24)
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: qsTr("Glass style")
    onClicked: app.openGlass()
    onVisualFocusChanged: if (visualFocus) app.reveal(link)
    Keys.onReturnPressed: click()
    background: GlassPane {
        app: link.app
        highlighted: link.hovered
        pressed: link.down
        focused: link.visualFocus
        depth: link.nested ? 0.12 : 0.64
        radius: link.nested ? 14 : link.app.curve
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 13
        RoundIcon { app: link.app; name: "liquid"; side: 36; ink: link.app.accent }
        Column {
            id: labels
            Layout.fillWidth: true
            spacing: 3
            Text {
                text: link.Accessible.name
                color: link.app.strong
                font.family: link.app.uiFont
                font.pixelSize: link.app.fs
                font.weight: Font.DemiBold
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: qsTr("Blur, transparency and reflections")
                font.family: link.app.uiFont
                font.pixelSize: link.app.fs-1
                color: link.app.soft
            }
        }
        Glyph { name: "next"; side: 16; rotation: link.app.rtl ? 180 : 0; ink: link.app.accent }
    }
}
