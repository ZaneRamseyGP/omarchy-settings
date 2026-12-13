import QtQuick

// Keep one decoded wallpaper. Adjusting blur changes the sampling scale
// inside the mip chain, without starting another decode for each step.
Item {
    id: wash
    required property var app
    property real radius: 0
    property bool preview: false
    readonly property bool accelerated: app.shaders && (preview || app.liquid) && shader.status !== ShaderEffect.Error
    readonly property real amount: (preview || app.liquid) ? app.glass.blur / 100 : 0.7
    readonly property real strength: preview ? 1 : app.liquid ?
        (app.light ? 0.27 : 0.45) + (app.glass.transparency-50)*0.002 : app.light ? 0.18 : 0.31
    ShaderEffect {
        id: shader
        anchors.fill: parent
        visible: wash.accelerated && wash.app.paperStrength > 0
        property var paper: wash.app.paper
        property vector2d crop: wash.app.paperCrop(width,height)
        property vector2d extent: Qt.vector2d(width,height)
        property real radius: wash.radius
        property real softness: wash.preview ? 0 : wash.amount
        property real chroma: wash.preview ? 1 : wash.app.glass.saturation/50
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
