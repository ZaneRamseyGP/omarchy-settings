import QtQuick

// A tiny tiled workspace rendered in the theme's own colors. Keep this
// illustration independent of the user's actual windows and file names.
Item {
    id: tile
    required property var scheme
    required property bool showWindows
    readonly property color paper: scheme.colors?.background || theme.background
    readonly property color ink: scheme.colors?.foreground || theme.foreground
    readonly property color accent: scheme.colors?.accent || ink
    readonly property var tones: scheme.palette?.length ? scheme.palette : [accent]
    readonly property real unit: width / 160

    Rectangle { anchors.fill: parent; radius: 8; color: tile.paper }
    Image {
        id: wallpaper
        visible: !mask.active
        anchors.fill: parent
        source: tile.scheme.image
        sourceSize.width: 360
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        clip: true
    }
    PictureMask { id: mask; picture: wallpaper; radius: 8 }
    Rectangle {
        anchors.fill: parent
        radius: 8
        color: Qt.alpha(tile.paper,0.09)
    }

    Row {
        id: paletteBar
        visible: !tile.showWindows && !!tile.scheme.palette?.length
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 5
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 2
        width: parent.width-14
        Repeater {
            model: tile.tones
            delegate: Rectangle {
                required property color modelData
                width: (paletteBar.width-(tile.tones.length-1)*paletteBar.spacing)/tile.tones.length
                height: 4
                radius: 2
                color: modelData
            }
        }
    }

    // All previews use the same physical window layout, even in RTL locales.
    Item {
        visible: tile.showWindows
        LayoutMirroring.enabled: false
        LayoutMirroring.childrenInherit: true
        anchors.centerIn: parent
        width: parent.width*0.79
        height: parent.height*0.68

        Rectangle {
            id: editor
            width: Math.round(parent.width*0.57)
            height: parent.height
            color: Qt.alpha(tile.paper,0.96)
            border.color: tile.accent
            Column {
                anchors.left: parent.left
                anchors.leftMargin: Math.round(7*tile.unit)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.max(2,Math.floor(editor.height/10)-2)
                Repeater {
                    model: [[0,0.44,4],[0,0.70,5],[6,0.30,3],[6,0.51,2],[12,0.50,0],[6,0.22,3],[0,0.32,4]]
                    delegate: Rectangle {
                        required property var modelData
                        x: modelData[0]*tile.unit
                        width: editor.width*modelData[1]
                        height: 2
                        color: tile.tones[modelData[2] % tile.tones.length]
                    }
                }
            }
        }
        Rectangle {
            id: terminal
            anchors.left: editor.right
            anchors.leftMargin: 4
            anchors.right: parent.right
            height: Math.round(parent.height*0.6)
            color: tile.paper
            Glyph { name: "brand"; ink: tile.accent; side: Math.round(terminal.height*0.63); anchors.centerIn: parent }
        }
        Rectangle {
            anchors.left: terminal.left
            anchors.right: parent.right
            anchors.top: terminal.bottom
            anchors.topMargin: 4
            anchors.bottom: parent.bottom
            color: tile.paper
            Row {
                anchors.centerIn: parent
                Repeater {
                    model: tile.tones
                    delegate: Rectangle {
                        required property color modelData
                        width: Math.floor(terminal.width*0.72/tile.tones.length)
                        height: Math.min(width,8)
                        color: modelData
                    }
                }
            }
        }
    }
}
