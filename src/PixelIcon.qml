import QtQuick
import "pixels.js" as Pixels

// The page header, search results and dialogs use the same 16-pixel artwork.
// A single SVG per icon keeps the scene graph small, including in search.
Image {
    required property string name
    required property var colors
    required property color ink
    required property color accent
    required property color paper
    property int scaleFactor: 1
    width: 16 * scaleFactor
    height: width
    sourceSize: Qt.size(16, 16)
    smooth: false
    fillMode: Image.PreserveAspectFit
    readonly property var paints: ({
        f: ink, a: accent, p: paper, s: Qt.tint(paper, Qt.alpha(ink, 0.48)),
        r: colors.red || accent, y: colors.yellow || accent, g: colors.green || accent,
        b: colors.blue || accent, c: colors.cyan || accent, m: colors.magenta || accent
    })
    source: {
        const rows = Pixels.art[name] || Pixels.art.more
        const paths = {}
        for (let y = 0; y < rows.length; ++y) {
            const row = rows[y]
            for (let x = 0; x < row.length;) {
                const key = row[x]
                let end = x + 1
                while (end < row.length && row[end] === key) ++end
                if (key !== ".")
                    paths[key] = (paths[key] || "") + "M"+x+" "+y+"h"+(end-x)+"v1H"+x+"z"
                x = end
            }
        }
        let svg = '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16">'
        for (const key in paths)
            svg += '<path fill="'+paints[key]+'" d="'+paths[key]+'"/>'
        return "data:image/svg+xml," + encodeURIComponent(svg + "</svg>")
    }
}
