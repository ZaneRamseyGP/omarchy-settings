import QtQuick

// Sample the original texture directly. A scrolling gallery should not
// need an extra offscreen render target for every thumbnail.
ShaderEffect {
    id: mask
    required property Image picture
    required property real radius
    anchors.centerIn: picture
    width: picture.fillMode === Image.PreserveAspectFit ? picture.paintedWidth : picture.width
    height: picture.fillMode === Image.PreserveAspectFit ? picture.paintedHeight : picture.height
    readonly property bool active: radius > 0 && status !== ShaderEffect.Error &&
        (GraphicsInfo.api === GraphicsInfo.OpenGL || GraphicsInfo.api === GraphicsInfo.Vulkan)
    visible: active && picture.status === Image.Ready
    property var source: picture
    property vector2d extent: Qt.vector2d(width,height)
    property vector2d crop: {
        const scale = picture.fillMode === Image.PreserveAspectCrop ?
            (width/Math.max(1,height)) * (picture.implicitHeight/Math.max(1,picture.implicitWidth)) : 1
        return Qt.vector2d((picture.mirror ? -1 : 1)*Math.min(1,scale),Math.min(1,1/Math.max(0.001,scale)))
    }
    fragmentShader: "qrc:/picture.frag.qsb"
}
