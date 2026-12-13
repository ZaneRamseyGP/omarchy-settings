import QtQuick

// A single vector landscape in the current theme's palette.
Image {
    id: panorama
    required property var app
    mirror: app.rtl
    sourceSize: Qt.size(1728,648)
    smooth: true
    source: {
        const sky = app.surface
        const violet = app.colors.magenta || app.accent
        const glow = app.colors.red || app.accent
        const sun = app.colors.yellow || app.strong
        const blue = app.colors.blue || app.accent
        const mix = (a,b,t) => Qt.tint(a,Qt.alpha(b,t))
        const ridge = (color,path) => '<path fill="'+color+'" d="'+path+'V324H0Z"/>'
        let svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 864 324">' +
            '<defs><linearGradient id="dusk" x2="0" y2="1">' +
            '<stop stop-color="'+mix(sky,blue,0.25)+'"/><stop offset=".46" stop-color="'+mix(sky,violet,0.64)+'"/>' +
            '<stop offset=".72" stop-color="'+mix(glow,sun,0.42)+'"/></linearGradient></defs>' +
            '<rect width="864" height="324" fill="url(#dusk)"/>' +
            '<circle cx="641" cy="154" r="74" fill="'+sun+'" opacity=".11"/>' +
            '<circle cx="641" cy="154" r="57" fill="'+mix(sun,"white",0.46)+'"/>'
        for (let i = 1; i <= 30; i++)
            svg += '<circle cx="'+(330+i*173%530)+'" cy="'+(10+(i*47+i*i*13)%109)+'" r="'+(i%3 ? 0.9 : 1.6)+'" fill="white" opacity=".66"/>'
        svg += ridge(mix(sky,violet,0.58),"M0 254L383 152 442 184 507 128 608 207 665 181 683 184 773 131 864 176")
        svg += ridge(mix(sky,blue,0.48),"M0 230L345 211 474 171 562 202 592 201 680 224 721 183 753 169 864 94")
        svg += ridge(mix(sky,violet,0.28),"M0 178L360 156 473 212 514 218 558 237 662 255 789 212 864 176")
        svg += ridge(mix(sky,blue,0.13),"M0 260Q400 144 648 292Q701 240 864 214")
        return "data:image/svg+xml,"+encodeURIComponent(svg+"</svg>")
    }
}
