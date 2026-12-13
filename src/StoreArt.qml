import QtQuick
import QtQuick.Controls

Item {
    id: art
    required property var app
    required property var entry
    property int side: 48
    property bool preview: true
    function pluginIcon(id) {
        const groups = {
            sound: ["audio","media","microphone","mv7plus"],
            network: ["network","speedtest","tailscale","wifiqr","remote-session"],
            devices: ["bluetooth","camera"], input: ["keyboard-layout","clipboard","emojis"],
            notifications: ["clock","notifications","reminders","elsewhen","weather","indicators"],
            windows: ["active-window","workspaces","spacer"], power: ["idle","power","battery"],
            security: ["lock","polkit","fingerprint"], system: ["agents","local-models","system-update"],
            storage: ["dropbox","disk-speedtest"], displays: ["monitor","nightlight","osd"],
            appearance: ["image-picker","background","dev-gallery"]
        }
        for (const icon in groups)
            if (groups[icon].includes(id?.split(".").pop())) return icon
        return "desktop"
    }
    PixelIcon {
        id: fallback
        name: art.entry.icon || (art.entry.source==="community" && !art.entry.description ? "appearance" : art.pluginIcon(art.entry.id))
        colors: art.app.colors
        ink: art.app.strong
        paper: art.app.surface
        accent: art.app.accent
        scaleFactor: Math.max(1,Math.floor(art.side/16))
        anchors.centerIn: parent
        visible: !nativeIcon.visible && cover.status !== Image.Ready
    }
    Button {
        id: nativeIcon
        anchors.centerIn: parent
        visible: !!art.entry.icon
        focusPolicy: Qt.NoFocus
        enabled: false
        flat: true
        background: Item {}
        icon.name: visible ? art.entry.id || "" : ""
        icon.source: fallback.source
        icon.color: "transparent"
        icon.width: art.side
        icon.height: art.side
        display: AbstractButton.IconOnly
    }
    Image {
        id: cover
        anchors.fill: parent
        clip: true
        source: art.preview && art.visible ? art.entry.image || "" : ""
        sourceSize.width: 720
        asynchronous: true
        fillMode: art.entry.source==="community" && !art.entry.description ? Image.PreserveAspectCrop : Image.PreserveAspectFit
    }

}
