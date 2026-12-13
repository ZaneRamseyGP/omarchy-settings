import QtQuick

// A low-resolution landscape rendered in the active terminal palette.
Image {
    id: panorama
    required property var app
    property bool city: false
    readonly property color sky: app.surface
    readonly property color mist: app.colors.magenta || app.accent
    readonly property color sun: app.colors.yellow || app.fg
    readonly property color glow: app.colors.red || app.accent
    readonly property color water: app.colors.blue || app.accent
    sourceSize: Qt.size(240,92)
    smooth: false
    mirror: app.rtl
    function paint() {
        let seed = 94
        function random(n) { seed = (seed * 16807) % 2147483647; return Math.floor(seed*n/2147483647) }
        const paths = {}
        function box(x,y,w,h,color) {
            const key = String(color)
            paths[key] = (paths[key] || "")+"M"+x+" "+y+"h"+w+"v"+h+"h-"+w+"z"
        }
        const mix = (a,b,t) => Qt.tint(a,Qt.alpha(b,t))
        for (let i=0; i<28; i++) {
            const tint = i < 12 ? mix(sky,mist,0.08+i*0.045) : mix(mix(sky,mist,0.62),glow,(i-12)*0.06)
            box(0,i*2,240,2,tint)
        }
        for (let i=0; i<55; ++i) {
            const x = random(240), y = random(28)
            box(x,y,1,1,app.fg)
            if (i%9===0) { box(x-1,y,3,1,app.fg); box(x,y-1,1,3,app.fg) }
        }
        for (let y=-17;y<17;y++) {
            const w = Math.round(Math.sqrt(17*17-y*y))
            if (w && (y<3 || y%4!==0)) box(174-w,33+y,w*2,1,sun)
        }
        for (let i=0;i<23;++i) {
            const x = random(240), y = 22+random(23)
            box(x,y,random(22)+4,1,mix(glow,sun,0.32))
        }
        for (let j=0;j<3;j++) {
            const tint = mix(sky,water,0.5-j*0.18)
            for (let x=0;x<240;x++) {
                const y = Math.floor(43+j*5+Math.sin(x/12+j)*4+Math.sin(x/6+j*3)*2+random(2))
                box(x,y,1,60-y,tint)
            }
        }
        const dusk = mix(sky,water,0.25)
        box(0,60,240,32,dusk)
        for (let i=0;i<180;i++) {
            const y = random(32), x = random(240)
            box(x,60+y,random(10)+1,1,Math.abs(x-174)<13 ? (i%3 ? glow : sun) : mix(sky,water,0.43))
        }
        if (city) {
            for (let x=82;x<240;) {
                const w=4+random(8), h=6+random(21)+(x>198 ? 9 : 0)
                if (Math.abs(x-174)>16) {
                    box(x,60-h,w,h,sky)
                    box(x,60-h,w,1,water)
                    if (w>7) box(x+3,52-h,1,8,sky)
                    for (let k=2;k<h;k+=3)
                        for (let m=1;m<w-1;m+=2)
                            if (random(3)) box(x+m,60-h+k,1,1,random(3) ? water : sun)
                }
                x+=w+1
            }
        }
        for (let x=0;x<240;x++) {
            const shore = Math.round(90-Math.max(0,142-x)*0.35-Math.max(0,x-184)*0.38+Math.sin(x/9)*2)
            box(x,shore,1,95-shore,sky)
            if (random(7) || (x>149 && x<197)) continue
            const size = 10+random(15)
            box(x,shore-size,1,size+2,sky)
            for (let j=0;j<size-4;++j) {
                const w = Math.max(0,Math.floor(j*0.31)-random(2))
                box(x-w,shore-size+j,2*w+1,1,sky)
            }
        }
        let svg = '<svg xmlns="http://www.w3.org/2000/svg" width="240" height="92">'
        for (const color in paths) svg+='<path fill="'+color+'" d="'+paths[color]+'"/>'
        return "data:image/svg+xml,"+encodeURIComponent(svg+"</svg>")
    }
    source: paint()
}
