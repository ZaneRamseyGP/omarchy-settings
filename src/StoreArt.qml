import QtQuick
import "glyphs.js" as Glyphs

Item {
    id: art
    required property var app
    required property var entry
    property int side: 48
    property bool preview: true
    function pluginIcon(id) {
        const key = id?.split(".").pop()
        if (Object.prototype.hasOwnProperty.call(Glyphs.paths,key)) return key
        const groups = {
            sound: ["audio","media"], mic: ["microphone","mv7plus"],
            update: ["system-update"], cpu: ["agents","local-models"], night: ["nightlight"],
            network: ["network","speedtest","tailscale","wifiqr","remote-session"],
            devices: ["bluetooth","camera"], input: ["keyboard-layout","clipboard","emojis"],
            notifications: ["clock","notifications","reminders","elsewhen","weather","indicators"],
            windows: ["active-window","workspaces","spacer"], power: ["idle","power","battery"],
            security: ["lock","polkit","fingerprint"],
            storage: ["dropbox","disk-speedtest"], displays: ["monitor","osd"],
            appearance: ["image-picker","background","dev-gallery"]
        }
        for (const icon in groups)
            if (groups[icon].includes(key)) return icon
        return "desktop"
    }
    Rectangle {
        id: badge
        anchors.centerIn: parent
        visible: cover.status !== Image.Ready
        width: art.side
        height: art.side
        radius: width*0.29
        readonly property string symbol: art.entry.icon || (art.entry.source==="community" && !art.entry.description ? "appearance" : art.pluginIcon(art.entry.id))
        readonly property color tone: {
            const seed = art.entry.id || symbol
            let index = 0
            for (let i = 0; i < seed.length; ++i) index = (index*31 + seed.charCodeAt(i)) % 6
            return art.app.colors[["blue","green","yellow","red","magenta","cyan"][index]] || art.app.accent
        }
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.tint(art.app.surface,Qt.alpha(badge.tone,0.34)) }
            GradientStop { position: 1; color: Qt.tint(art.app.surface,Qt.alpha(badge.tone,0.12)) }
        }
        border.color: Qt.alpha(tone,0.38)
        Glyph {
            anchors.centerIn: parent
            name: badge.symbol
            side: Math.round(art.side*0.57)
            ink: Qt.tint(badge.tone,Qt.alpha(art.app.strong,0.4))
        }
    }
    Image {
        id: cover
        visible: !mask.active
        anchors.fill: parent
        clip: true
        source: art.visible ? art.entry.artwork || (art.preview ? art.entry.image || "" : "") : ""
        sourceSize.width: width > 200 ? 640 : 192
        asynchronous: true
        fillMode: art.entry.source==="community" && !art.entry.description ? Image.PreserveAspectCrop : Image.PreserveAspectFit
    }
    PictureMask {
        id: mask
        picture: cover
        radius: cover.fillMode===Image.PreserveAspectCrop ? art.app.innerCurve : 0
    }
}
