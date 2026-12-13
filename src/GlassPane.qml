import QtQuick

Item {
    id: pane
    required property var app
    property real radius: app.curve
    property real depth: 0.35
    property bool highlighted: false
    property bool focused: false
    readonly property color pool: Qt.tint(app.bg, Qt.alpha(app.contrast,0.58))
    readonly property color shade: Qt.tint(pool, Qt.alpha(app.strong,highlighted ? 0.09 : 0.025))
    readonly property bool liquid: app.liquid
    readonly property bool accelerated: liquid && app.shaders && effect.status !== ShaderEffect.Error

    HoverHandler {
        id: beam
        enabled: pane.accelerated && pane.app.moving
    }
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 3
        anchors.bottomMargin: -3
        radius: pane.radius
        color: Qt.alpha("#000000",pane.app.light ? 0.06 : 0.15)
        visible: pane.liquid && pane.depth > 0.5
    }
    // Sample the same wallpaper texture for every pane. No screen capture,
    // live blur pass or animation loop while the pointer is stationary.
    ShaderEffect {
        id: effect
        anchors.fill: parent
        visible: pane.accelerated
        property var paper: pane.app.paper
        property vector2d extent: Qt.vector2d(width,height)
        property vector2d lamp: beam.hovered ? Qt.vector2d(beam.point.position.x,beam.point.position.y) : Qt.vector2d(width*0.23,0)
        property color tint: Qt.alpha(pane.shade,0.76-pane.depth*0.20)
        property real radius: Math.min(width/2,height/2,pane.radius)
        property real intensity: Math.min(1,pane.depth+(pane.highlighted ? 0.24 : 0))
        Behavior on intensity { enabled: pane.app.moving; NumberAnimation { duration: 120 } }
        property real ready: paper.status === Image.Ready ? 1 : 0
        fragmentShader: "qrc:/glass.frag.qsb"
    }
    // The software renderer cannot run ShaderEffect. Keep a light-catching
    // edge and the same contrast without a texture layer.
    Rectangle {
        anchors.fill: parent
        visible: !pane.accelerated
        radius: pane.radius
        color: Qt.alpha(pane.shade,pane.liquid ? 0.64 : 0.88)
        border.color: pane.app.edge
        Rectangle {
            visible: pane.liquid
            anchors.fill: parent
            radius: parent.radius
            border.color: Qt.alpha(pane.app.strong,pane.app.light ? 0.18 : 0.23)
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha("white",0.17) }
                GradientStop { position: 0.045; color: Qt.alpha("white",0.038) }
                GradientStop { position: 0.65; color: "transparent" }
                GradientStop { position: 1; color: Qt.alpha("white",0.055) }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: Math.max(0,parent.radius-3)
                color: "transparent"
                border.color: Qt.alpha("white",0.08)
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: pane.radius
        visible: pane.focused
        color: "transparent"
        border.width: 2
        border.color: pane.app.accent
    }
}
