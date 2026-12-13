import QtQuick

// Keep one decoded wallpaper. Adjusting blur changes the sampling scale
// inside the mip chain, without starting another decode for each step.
Item {
    id: wash
    required property var app
    property real radius: 0
    property GlassPane sample: null
    readonly property bool preview: !!sample
    readonly property bool accelerated: app.shaders && (preview || app.liquid) && shader.status !== ShaderEffect.Error
    readonly property real amount: (preview || app.liquid) ? app.glass.blur / 100 : 0.7
    readonly property real strength: preview ? 1 : app.liquid ?
        (app.light ? 0.26 : 0.46) + (app.glass.transparency-50)*0.002 : app.light ? 0.18 : 0.31
    ShaderEffect {
        id: shader
        anchors.fill: parent
        visible: wash.accelerated && wash.app.paperStrength > 0
        property var paper: wash.app.paper
        property vector2d crop: wash.app.paperCrop(width,height)
        property vector2d extent: Qt.vector2d(width,height)
        property real radius: wash.radius
        property vector4d lens: wash.sample ? Qt.vector4d(wash.sample.x,wash.sample.y,wash.sample.width,wash.sample.height) : Qt.vector4d(0,0,0,0)
        property real rounding: wash.sample?.radius || 0
        property real softness: wash.amount
        property real chroma: wash.app.glass.saturation/50
        opacity: wash.strength*wash.app.paperStrength
        fragmentShader: "qrc:/backdrop.frag.qsb"
    }
    Image {
        anchors.fill: parent
        visible: !wash.accelerated
        asynchronous: true
        retainWhileLoading: true
        source: visible ? wash.app.wallSource : ""
        sourceSize.width: Math.round(1280/Math.pow(2,Math.round(9*wash.amount)))
        fillMode: Image.PreserveAspectCrop
        clip: true
        opacity: wash.strength
    }
}
