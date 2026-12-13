import QtQuick

Item {
    id: pane
    required property var app
    property real radius: app.curve
    // Reserve the deepest lens for the main control panel. Dense grids
    // and short rows use a smaller lip with the same light direction.
    property real depth: 0.35
    property bool highlighted: false
    property bool focused: false
    property bool pressed: false
    readonly property bool liquid: app.liquid
    readonly property bool accelerated: liquid && app.shaders && effect.status !== ShaderEffect.Error
    readonly property color pool: Qt.tint(app.bg,Qt.alpha(app.contrast,0.58))
    readonly property color shade: Qt.tint(pool,Qt.alpha(app.strong,0.018+0.054*hoverAmount+0.036*pressAmount))
    readonly property real coverage: liquid ? 0.76-depth*0.20 : 0.88
    property real hoverAmount: highlighted ? 1 : 0
    property real pressAmount: pressed ? 1 : 0
    Behavior on hoverAmount { enabled: pane.app.moving; NumberAnimation { duration: 125; easing.type: Easing.OutCubic } }
    Behavior on pressAmount { enabled: pane.app.moving; NumberAnimation { duration: pane.pressed ? 65 : 150; easing.type: Easing.OutCubic } }

    HoverHandler {
        id: beam
        enabled: pane.accelerated && pane.app.moving
        // Keep the last point while the highlight fades, rather than
        // snapping it to a fixed corner when crossing into another pane.
        property point contact: Qt.point(0,0)
        onHoveredChanged: if (hovered) contact = point.position
        onPointChanged: if (hovered) contact = point.position
    }
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 2
        anchors.bottomMargin: -2
        radius: pane.radius
        color: Qt.alpha("#000000",pane.app.light ? 0.035 : 0.11)
        visible: pane.liquid && pane.depth > 0.5
    }
    ShaderEffect {
        id: effect
        anchors.fill: parent
        visible: pane.accelerated
        property var paper: pane.app.paper
        property vector2d extent: Qt.vector2d(width,height)
        property vector2d lamp: Qt.vector2d(beam.contact.x,beam.contact.y)
        property color tint: Qt.alpha(pane.shade,pane.coverage)
        property real radius: Math.min(width/2,height/2,pane.radius)
        property real intensity: Math.min(1,pane.depth+pane.hoverAmount*0.18)
        property real ready: pane.app.paperStrength
        property real lightMode: pane.app.light ? 1 : 0
        property real vertical: GraphicsInfo.api === GraphicsInfo.Vulkan ? 1 : -1
        property real pressure: pane.pressAmount
        property real proximity: beam.hovered ? 1 : 0
        Behavior on proximity { enabled: pane.app.moving; NumberAnimation { duration: 135; easing.type: Easing.OutCubic } }
        fragmentShader: "qrc:/glass.frag.qsb"
    }
    // No extra texture layers on the software renderer.
    Rectangle {
        anchors.fill: parent
        visible: !pane.accelerated
        radius: pane.radius
        color: Qt.alpha(pane.shade,pane.coverage)
        border.color: pane.app.edge
        Rectangle {
            visible: pane.liquid
            anchors.fill: parent
            radius: parent.radius
            border.color: Qt.alpha("white",pane.app.light ? 0.46 : 0.12+pane.depth*0.10)
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha("white",pane.app.light ? 0.40 : 0.09) }
                GradientStop { position: 0.10; color: Qt.alpha("white",pane.app.light ? 0.24 : 0.028) }
                GradientStop { position: 1; color: Qt.alpha("white",0) }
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
