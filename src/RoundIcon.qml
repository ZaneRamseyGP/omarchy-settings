import QtQuick

Rectangle {
    id: circle
    required property var app
    property alias name: glyph.name
    property alias status: glyph.status
    property int side: 40
    property bool active: false
    property color ink: active ? app.contrast : app.strong
    implicitWidth: side
    implicitHeight: side
    radius: width/2
    border.color: Qt.alpha(app.strong,active ? 0.5 : 0.14)
    gradient: Gradient {
        GradientStop { position: 0; color: circle.active ? circle.app.fill : Qt.alpha(circle.app.strong,0.13) }
        GradientStop { position: 1; color: circle.active ? Qt.tint(circle.app.fill,Qt.alpha(circle.app.contrast,0.09)) : Qt.alpha(circle.app.strong,0.045) }
    }
    Glyph {
        id: glyph
        anchors.centerIn: parent
        ink: circle.ink
        side: Math.round(circle.side*0.55)
    }
}
