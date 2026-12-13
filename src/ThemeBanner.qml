import QtQuick
import QtQuick.Controls

// The pixel edge is a short, fixed pattern at the join. The wallpaper itself
// remains one image and keeps its aspect ratio while the window is resized.
Rectangle {
    id: banner
    required property string title
    required property string wallpaper
    required property bool previewing
    required property var swatches
    required property color ink
    required property color accent
    required property color accentInk
    required property int textSize
    required property string mono
    radius: Math.min(theme.radius,10)
    required property bool wallpapers
    required property int position
    required property int count
    signal step(int direction)
    signal changeWallpaper()
    signal applyPreview()
    signal cancelPreview()
    function focusApply() { applyButton.forceActiveFocus(Qt.TabFocusReason) }

    readonly property int inset: width < 620 ? 20 : 28
    readonly property int split: Math.round(Math.min(width * 0.63, Math.max(255, width * 0.365, textSize * 18)))
    readonly property int block: Math.max(8, Math.round(height / 21))
    implicitHeight: Math.max(205, textSize * 7 + 108, Math.min(278, Math.round(width * 0.32)))
    clip: true

    Image {
        id: photo
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: banner.width - banner.split + 2*banner.block
        source: banner.wallpaper
        sourceSize.width: 1360
        asynchronous: true
        cache: false
        fillMode: Image.PreserveAspectCrop
        clip: true
    }
    Image {
        visible: photo.status !== Image.Ready && !!backend.logo
        anchors.centerIn: photo
        width: photo.width * 0.52
        height: width / 4.26
        sourceSize.width: 600
        opacity: 0.3
        source: backend.logo ? "data:image/svg+xml,"+encodeURIComponent(backend.logo.replace("#000",banner.ink)) : ""
    }

    Item {
        id: seam
        anchors.left: photo.left
        height: parent.height
        width: banner.block*9
        readonly property var profile: [5,3,4,2,1,3,2,2,4,3,5,4,3,3,1,2,3,1,3,4,2,3,1]
        Repeater {
            model: seam.profile
            delegate: Rectangle {
                required property int index
                required property int modelData
                anchors.left: parent.left
                y: index * banner.block
                height: banner.block
                width: modelData * banner.block
                color: banner.color
                Rectangle {
                    anchors.left: parent.right
                    anchors.leftMargin: (index % 3 === 0 ? 2 : 0) * banner.block
                    width: banner.block
                    height: width
                    color: banner.color
                    opacity: index % 3 === 0 ? 0.84 : 0.48
                }
            }
        }
    }

    Column {
        anchors.left: parent.left
        anchors.leftMargin: banner.inset
        anchors.verticalCenter: parent.verticalCenter
        width: banner.split - banner.inset - 2*banner.block
        spacing: 9
        Row {
            anchors.left: parent.left
            spacing: 9
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: 7
                color: banner.accent
                radius: Math.min(theme.radius,4)
            }
            Text {
                text: (banner.previewing ? qsTr("Preview") : banner.wallpapers ? qsTr("Wallpaper") : qsTr("Current theme")).toUpperCase()
                font.family: banner.mono
                font.pixelSize: Math.max(10,banner.textSize-3)
                font.letterSpacing: 1.4
                color: banner.ink
            }
        }
        Text {
            objectName: "themeTitle"
            width: parent.width
            text: banner.title
            color: banner.ink
            font.family: banner.mono
            font.pixelSize: banner.textSize + (banner.width < 585 ? 12 : 20)
            font.weight: Font.Bold
            font.letterSpacing: -0.6
            minimumPixelSize: banner.textSize+1
            fontSizeMode: Text.HorizontalFit
            horizontalAlignment: Text.AlignLeft
            textFormat: Text.PlainText
            elide: Text.ElideRight
        }
        Row {
            anchors.left: parent.left
            spacing: 5
            topPadding: 3
            bottomPadding: 14
            Repeater {
                model: banner.swatches
                delegate: Rectangle {
                    required property string modelData
                    width: Math.min(25,Math.floor((parent.parent.width - 25) / 6))
                    height: 14
                    color: modelData
                    radius: Math.min(theme.radius,3)
                }
            }
        }
        Row {
            anchors.left: parent.left
            spacing: 6
            BannerButton {
                objectName: "wallpaperButton"
                visible: !banner.previewing
                text: banner.wallpapers ? qsTr("Add wallpapers") : banner.width < 585 ? qsTr("Wallpaper") : qsTr("Change wallpaper")
                symbol: banner.wallpapers ? "files" : "image"
                onClicked: banner.changeWallpaper()
            }
            BannerButton {
                id: applyButton
                objectName: "applyTheme"
                visible: banner.previewing
                primary: true
                text: banner.width < 585 ? qsTr("Apply") : banner.wallpapers ? qsTr("Set wallpaper") : qsTr("Apply theme")
                symbol: "check"
                onClicked: banner.applyPreview()
            }
            BannerButton {
                objectName: "cancelTheme"
                visible: banner.previewing
                symbol: "close"
                Accessible.name: qsTr("Cancel")
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Cancel")
                onClicked: banner.cancelPreview()
            }
        }
    }

    Rectangle {
        visible: banner.count > 1
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 14
        width: arrows.width+6
        height: arrows.height+6
        color: Qt.alpha(banner.color,0.94)
        radius: Math.min(theme.radius,5)
        Row {
            id: arrows
            anchors.centerIn: parent
            spacing: 6
            BannerButton {
                objectName: "previousPreview"
                symbol: "next"
                rotation: translator.rightToLeft ? 0 : 180
                Accessible.name: qsTr("Previous")
                onClicked: banner.step(-1)
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: banner.position > 0 && photo.width > 225
                text: banner.position + " / " + banner.count
                color: banner.ink
                font.family: banner.mono
                font.pixelSize: Math.max(11,banner.textSize-2)
                horizontalAlignment: Text.AlignHCenter
            }
            BannerButton {
                objectName: "nextPreview"
                rotation: translator.rightToLeft ? 180 : 0
                symbol: "next"
                Accessible.name: qsTr("Next")
                onClicked: banner.step(1)
            }
        }
    }

    component BannerButton: AbstractButton {
        id: button
        required property string symbol
        property bool primary: false
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        implicitHeight: banner.textSize + 22
        implicitWidth: text ? Math.min(caption.implicitWidth+43,banner.split-banner.inset-2*banner.block-(primary ? implicitHeight+6 : 0)) : implicitHeight
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) click() }
        background: Rectangle {
            radius: Math.min(5,theme.radius)
            color: button.primary ? banner.accent : Qt.alpha(banner.ink, button.hovered ? 0.16 : 0.065)
            border.color: button.visualFocus ? banner.ink : button.primary ? banner.accent : Qt.alpha(banner.ink,0.23)
            border.width: button.visualFocus ? 2 : 1
        }
        Row {
            anchors.centerIn: parent
            spacing: 8
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                side: 16
                name: button.symbol
                ink: caption.color
            }
            Text {
                id: caption
                anchors.verticalCenter: parent.verticalCenter
                visible: !!button.text
                width: Math.max(0,button.width-43)
                minimumPixelSize: 10
                fontSizeMode: Text.HorizontalFit
                elide: Text.ElideRight
                text: button.text
                color: button.primary ? banner.accentInk : banner.ink
                font.family: banner.mono
                font.pixelSize: banner.textSize-1
                font.weight: Font.DemiBold
            }
        }
    }
}
