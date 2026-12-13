import QtQuick
import "glyphs.js" as Glyphs

Item {
    id: icon
    property string name
    property color ink: theme.foreground
    property int side: 18
    implicitWidth: side
    implicitHeight: side
    Image {
        anchors.fill: parent
        sourceSize: Qt.size(icon.side*2,icon.side*2)
        fillMode: Image.PreserveAspectFit
        source: {
            const path = Glyphs.paths[icon.name]
            if (!path) return ""
            const paint = icon.name === "brand" ? 'fill="'+icon.ink+'"' : 'fill="none" stroke="'+icon.ink+'"'
            return "data:image/svg+xml," + encodeURIComponent(
                '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">' +
                '<path '+paint+' stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" d="'+path+'"/></svg>')
        }
    }
}
