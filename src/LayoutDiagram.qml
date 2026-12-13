import QtQuick

// Schematics always show physical edges, including in right-to-left locales.
Rectangle {
    id: diagram
    required property string mode
    required property color ink
    required property color paper
    required property color accent
    required property var style
    required property string wallpaper
    property bool dock: false
    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true
    readonly property bool vertical: mode === "left" || mode === "right"
    readonly property bool edge: vertical || mode === "top" || mode === "bottom"
    readonly property int gap: style.gaps === "off" ? 0 : Math.round(width / 35)
    readonly property int rounding: style.corners === "rounded" ? 5 : style.corners === "sharp" ? 0 : Math.min(theme.radius, 5)
    readonly property real alpha: style.opacity === "transparent" ? 0.68 : style.opacity === "glassy" ? 0.86 : 1
    color: paper
    clip: true
    border.color: Qt.alpha(ink, 0.4)
    radius: Math.min(theme.radius, 4)

    Rectangle {
        visible: diagram.edge
        readonly property real fraction: diagram.dock ? 0.62 : 1
        width: diagram.vertical ? 5 : Math.round(parent.width * fraction)
        height: diagram.vertical ? Math.round(parent.height * fraction) : 5
        x: diagram.vertical ? (diagram.mode === "left" ? 0 : parent.width-width) : (parent.width-width)/2
        y: diagram.vertical ? (parent.height-height)/2 : (diagram.mode === "top" ? 0 : parent.height-height)
        color: diagram.ink
        Repeater {
            model: diagram.dock ? 3 : 0
            delegate: Rectangle {
                required property int index
                x: parent.width/2 - 1 + (diagram.vertical ? 0 : (index - 1) * 5)
                y: parent.height/2 - 1 + (diagram.vertical ? (index - 1) * 5 : 0)
                width: 2
                height: 2
                color: diagram.paper
            }
        }
    }
    Image {
        anchors.fill: parent
        visible: !diagram.edge
        source: visible ? diagram.wallpaper : ""
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        clip: true
        sourceSize.width: 480
        opacity: 0.78
    }
    Item {
        anchors.fill: parent
        anchors.margins: diagram.gap
        visible: !diagram.edge
        Repeater {
            model: {
                switch (diagram.mode) {
                case "dwindle": return [[0,0,0.54,1],[0.54,0,0.46,0.5],[0.54,0.5,0.46,0.5]]
                case "floating": return [[0.06,0.05,0.56,0.68],[0.40,0.30,0.56,0.68]]
                case "scrolling": return [[-0.24,0,0.43,1],[0.19,0,0.62,1],[0.81,0,0.43,1]]
                default: return []
                }
            }
            delegate: Rectangle {
                id: pane
                required property var modelData
                required property int index
                readonly property bool active: index === 1
                readonly property real horizontal: parent.width + diagram.gap
                readonly property real vertical: parent.height + diagram.gap
                x: Math.round(modelData[0] * horizontal)
                y: Math.round(modelData[1] * vertical)
                width: Math.round(modelData[2] * horizontal) - diagram.gap
                height: Math.round(modelData[3] * vertical) - diagram.gap
                radius: diagram.rounding
                color: Qt.alpha(diagram.paper, diagram.alpha)
                border.color: active ? diagram.accent : Qt.alpha(diagram.ink,0.68)
                border.width: active && diagram.width > 130 ? 2 : 1
                Glyph {
                    visible: pane.active
                    name: "brand"
                    ink: diagram.accent
                    side: Math.max(6,Math.round(Math.min(parent.width,parent.height)*0.42))
                    anchors.centerIn: parent
                }
                Column {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: Math.max(3,diagram.gap)
                    spacing: Math.max(2,Math.round(diagram.width/55))
                    visible: !pane.active
                    Repeater {
                        model: Math.max(0,Math.min(6,Math.floor((pane.height-12)/(2+parent.spacing))))
                        delegate: Rectangle {
                            required property int index
                            width: pane.width * [0.38,0.60,0.46,0.7,0.62,0.22][index]
                            height: 2
                            color: index % 3 === 0 ? diagram.accent : Qt.alpha(diagram.ink,0.62)
                        }
                    }
                }
            }
        }
    }
}
