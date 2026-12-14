import QtQuick
import QtQuick.Controls

Item {
    id: circle
    required property var app
    property alias name: glyph.name
    property alias status: glyph.status
    property int side: 40
    property bool active: false
    property color ink: active ? (app.liquid ? app.contrast : app.accentInk) : app.strong
    property AbstractButton trigger: null
    readonly property bool drop: !!trigger && app.liquid && app.shaders
    readonly property bool held: !!trigger?.down
    readonly property bool over: !!trigger?.hovered || !!trigger?.visualFocus
    implicitWidth: side
    implicitHeight: side

    Rectangle {
        anchors.fill: parent
        radius: circle.app.urban ? 3 : circle.app.editorial ? 6 : width/2
        color: circle.active ? circle.app.accent : Qt.alpha(circle.app.strong,circle.over ? .125 : circle.trigger ? .07 : 0)
        border.color: circle.app.classic || circle.app.liquid ? circle.app.edge : "transparent"
        visible: !circle.app.liquid
    }
    Rectangle {
        anchors.fill: parent
        visible: !circle.drop && circle.app.liquid
        radius: width/2
        border.color: Qt.alpha(circle.app.strong,circle.active ? 0.5 : 0.18)
        gradient: Gradient {
            GradientStop { position: 0; color: circle.active ? circle.app.fill : Qt.alpha(circle.app.strong,circle.over ? 0.26 : 0.15) }
            GradientStop { position: 1; color: circle.active ? Qt.tint(circle.app.fill,Qt.alpha(circle.app.contrast,0.09)) : Qt.alpha(circle.app.strong,0.045) }
        }
    }
    // The original Control Center drop only deforms the artwork. Keep the
    // hit target and accessible button stable throughout the gesture.
    Item {
        id: face
        anchors.fill: parent
        layer.enabled: circle.drop
        layer.smooth: true
        scale: circle.app.moving && circle.held ? 0.945 : 1
        Behavior on scale {
            enabled: circle.app.moving
            NumberAnimation { duration: circle.held ? 75 : 260; easing.type: circle.held ? Easing.OutCubic : Easing.OutBack }
        }
        layer.effect: ShaderEffect {
            property var source
            property color foreground: circle.app.strong
            property color activeFill: circle.app.fill
            property color activeInk: circle.app.contrast
            property vector2d touch: {
                const button = circle.trigger
                if (!button) return Qt.vector2d(0,0)
                const dx = button.pressX-button.width/2
                const dy = button.pressY-button.height/2
                const span = Math.max(1,button.width/2,Math.sqrt(dx*dx+dy*dy))
                return Qt.vector2d(dx/span,dy/span)
            }
            property real amount: circle.active ? 1 : 0
            property real pressure: circle.held && circle.app.moving ? 1 : 0
            property real hover: circle.over ? 1 : 0
            property real rebound: Math.max(0,(face.scale-1)*38)
            Behavior on amount { enabled: circle.app.moving; NumberAnimation { duration: 116; easing.type: Easing.OutQuad } }
            Behavior on pressure { enabled: circle.app.moving; NumberAnimation { duration: circle.held ? 62 : 275; easing.type: Easing.OutCubic } }
            Behavior on hover { enabled: circle.app.moving; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            fragmentShader: "qrc:/drop.frag.qsb"
        }
        Glyph {
            id: glyph
            anchors.centerIn: parent
            ink: circle.ink
            side: Math.round(circle.side*0.55)
        }
    }
    Rectangle {
        visible: !!circle.trigger?.visualFocus
        anchors.fill: parent
        anchors.margins: -2
        radius: circle.app.urban ? 3 : circle.app.editorial ? 6 : width/2
        color: "transparent"
        border.color: circle.app.accent
        border.width: 2
    }
}
