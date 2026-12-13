import QtQuick
import QtQuick.Controls

Slider {
    id: level
    required property var app
    required property var row
    property int thickness: 26
    property bool muted: false
    readonly property bool liquid: app.shaders && app.liquid && enabled && channel.status !== ShaderEffect.Error
    implicitHeight: thickness+10
    padding: 0
    from: Number(row?.choices?.[0] || 0)
    to: 100
    stepSize: 1
    // Keep the released position until the device reports its new level.
    property int pending: -1
    readonly property real reported: pending >= 0 ? pending : Number(row?.value) || 0
    value: reported
    Connections {
        target: backend
        enabled: level.pending >= 0
        function onLoadingChanged() { if (!backend.loading) level.pending = -1 }
    }
    Accessible.name: row?.title || ""
    wheelEnabled: false
    onPressedChanged: if (!pressed && visible && enabled && row?.kind === "slider") {
        const next = Math.round(value)
        if (next !== Number(row.value) && !backend.busy && !backend.loading) {
            pending = next
            app.change(row,String(next))
        }
        value = Qt.binding(() => level.reported)
    }
    background: Rectangle {
        x: level.leftPadding
        y: level.topPadding+(level.availableHeight-height)/2
        width: level.availableWidth
        height: level.thickness
        radius: height/2
        color: level.liquid ? "transparent" : Qt.alpha(level.app.light ? "#000000" : "#08080a",level.app.light ? 0.12 : 0.4)
        border.color: level.liquid ? "transparent" : Qt.alpha(level.app.strong,0.18)
        ShaderEffect {
            id: channel
            anchors.fill: parent
            visible: level.liquid
            transform: Scale { origin.x: channel.width/2; xScale: level.mirrored ? -1 : 1 }
            property vector2d extent: Qt.vector2d(width,height)
            property real fraction: level.position
            property real pressure: level.pressed && level.app.moving ? 1 : 0
            property real lightMode: level.app.light ? 1 : 0
            property real quiet: level.muted ? 1 : 0
            // Only the refracted edge trails the finger. No animation or
            // smoothing is applied to the value sent to the device.
            property real tail: level.position
            property real velocity: Math.tanh((fraction-tail)*width/18)
            Behavior on pressure { enabled: level.app.moving; NumberAnimation { duration: level.pressed ? 92 : 255; easing.type: Easing.OutCubic } }
            Behavior on tail { enabled: level.pressed && level.app.moving; NumberAnimation { duration: 105; easing.type: Easing.OutQuad } }
            fragmentShader: "qrc:/refraction.frag.qsb"
        }
        Rectangle {
            visible: level.enabled && !level.liquid
            LayoutMirroring.enabled: false
            x: level.mirrored ? parent.width-width : 0
            width: height+(parent.width-height)*level.position
            height: parent.height
            radius: height/2
            opacity: level.muted ? 0.6 : 1
            gradient: Gradient {
                GradientStop { position: 0; color: level.app.fill }
                GradientStop { position: 1; color: Qt.tint(level.app.fill, Qt.alpha(level.app.contrast,0.13)) }
            }
        }
        Rectangle {
            visible: level.visualFocus
            anchors.fill: parent
            anchors.margins: -2
            radius: height/2
            color: "transparent"
            border.color: level.app.accent
            border.width: 2
        }
    }
    handle: Item {
        visible: level.enabled && !level.liquid
        width: level.thickness
        height: level.thickness
        x: level.leftPadding+level.visualPosition*(level.availableWidth-width)
        y: level.topPadding+(level.availableHeight-height)/2
        Rectangle {
            anchors.centerIn: parent
            width: 2
            height: parent.height*0.45
            radius: 1
            color: Qt.alpha(level.app.contrast,level.pressed ? 0.9 : 0.48)
        }
    }
}
