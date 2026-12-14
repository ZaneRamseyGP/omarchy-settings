import QtQuick

// A shallow recess separates inputs from the raised surfaces around them.
Rectangle {
    id: field
    required property var app
    property bool focused: false
    property bool highlighted: false
    radius: Math.min(height/2,12,app.curve)
    border.width: focused ? 2 : 1
    border.color: focused ? app.accent : Qt.alpha(app.strong,highlighted ? 0.34 : 0.16)
    color: app.liquid ? Qt.alpha(app.light ? "white" : "#090a10",app.light ? 0.52 : 0.36) : app.bg
    Rectangle {
        visible: field.app.liquid
        anchors.fill: parent
        anchors.margins: 1
        radius: field.radius-1
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha("black",field.app.light ? 0.045 : 0.16) }
            GradientStop { position: 0.24; color: "transparent" }
            GradientStop { position: 0.9; color: "transparent" }
            GradientStop { position: 1; color: Qt.alpha("white",field.app.light ? 0.52 : 0.06) }
        }
    }
}
