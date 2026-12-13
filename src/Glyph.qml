import QtQuick
import QtQuick.Layouts
import "glyphs.js" as Glyphs

Image {
    id: icon
    property string name
    property color ink: theme.foreground
    property int side: 18
    width: side
    height: side
    // Rasterize at the target size. Qt scales SVG sources for the screen DPR.
    Layout.preferredWidth: side
    Layout.preferredHeight: side
    sourceSize: Qt.size(side,side)
    smooth: true
    fillMode: Image.PreserveAspectFit
    source: {
        const path = Glyphs.paths[name]
        if (!path) return ""
        const paint = name === "brand" ? 'fill="'+ink+'"' : 'fill="none" stroke="'+ink+'"'
        const stroke = name === "network" ? 2.35 : side < 18 ? 2 : 1.8
        return "data:image/svg+xml," + encodeURIComponent(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">' +
            '<path '+paint+' stroke-width="'+stroke+'" stroke-linecap="round" stroke-linejoin="round" d="'+path+'"/></svg>')
    }
}
