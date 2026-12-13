import QtQuick
import QtQuick.Controls

AbstractButton {
    id: card
    required property var app
    required property var look
    required property int index
    required property bool chosen
    readonly property color paper: look[1]
    readonly property color ink: look[2]
    readonly property color light: look[3]
    objectName: "look-"+index
    implicitHeight: 104
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: look[0]
    Accessible.role: Accessible.RadioButton
    Accessible.checked: chosen
    Keys.onReturnPressed: click()
    background: Rectangle {
        radius: 15
        color: card.paper
        border.color: card.visualFocus ? card.app.accent : card.chosen ? card.light : Qt.alpha(card.light,card.hovered ? .75 : .23)
        border.width: card.visualFocus || card.chosen ? 2 : 1
        scale: card.app.moving && card.down ? .975 : 1
        Behavior on scale { enabled: card.app.moving; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Canvas {
            anchors.fill: parent
            anchors.margins: 4
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const c=getContext("2d")
                c.reset()
                c.scale(width/180,height/100)
                c.strokeStyle=card.ink
                c.fillStyle=card.ink
                c.lineWidth=1.2
                c.globalAlpha=.81
                const pi=Math.PI
                function line(x,y,r,s) { c.beginPath(); c.moveTo(x,y); c.lineTo(r,s); c.stroke() }
                function ring(x,y,r) { c.beginPath(); c.arc(x,y,r,0,2*pi); c.stroke() }
                switch(index) {
                case 0: // Editorial
                    c.fillRect(106,7,2,38)
                    c.fillRect(112,7,6,38)
                    for(let i=0;i<7;i++) line(122,8+i*6,i===6?149:171,8+i*6)
                    break
                case 1: // Victorian tracery
                    c.translate(139,31)
                    for(let i=0;i<12;i++) {
                        c.rotate(pi/6)
                        c.beginPath(); c.moveTo(0,0)
                        c.bezierCurveTo(-11,-13,0,-28,0,-28)
                        c.bezierCurveTo(0,-28,11,-13,0,0); c.stroke()
                    }
                    ring(0,0,21); ring(0,0,25)
                    break
                case 2: // Urban
                    for(let i=0;i<6;i++) {
                        const x=78+i*15
                        c.beginPath(); c.moveTo(x,45); c.lineTo(x+18,8)
                        c.lineTo(x+27,8); c.lineTo(x+9,45); c.fill()
                    }
                    break
                case 3: // Tide
                    for(let i=0;i<9;i++) {
                        c.beginPath(); c.moveTo(60+i*4,43)
                        c.bezierCurveTo(118,47-i*3,128,6-i,173,12+i*4); c.stroke()
                    }
                    break
                case 4: // Alpine
                    for(let i=0;i<6;i++) {
                        c.beginPath(); c.moveTo(47+i*6,46); c.lineTo(114,5+i*6)
                        c.lineTo(134,29+i*4); c.lineTo(151,17+i*6); c.lineTo(175,43+i*2); c.stroke()
                    }
                    break
                case 5: // Nocturne
                    for(let i=0;i<27;i++) {
                        const h=3+Math.abs(Math.sin(i/4)*Math.cos(i*.48))*41
                        c.fillRect(68+i*4,29-h/2,2,h)
                    }
                    break
                case 6: // Botanical
                    c.translate(167,7); c.rotate(-.44)
                    for(let i=0;i<12;i++) {
                        c.beginPath(); c.moveTo(0,0)
                        c.quadraticCurveTo(-26,-32+i*6,-78,6); c.stroke()
                    }
                    break
                case 7: // Solstice
                    ring(131,30,11)
                    for(let i=0;i<36;i++) {
                        const a=i*pi/18
                        line(131+14*Math.cos(a),30+14*Math.sin(a),131+42*Math.cos(a),30+25*Math.sin(a))
                    }
                    break
                case 9:
                    for(let i=0;i<11;i++) line(75+i*9,6,75+i*9,51)
                    for(let i=0;i<6;i++) line(75,6+i*9,165,6+i*9)
                    break
                case 10:
                    for(let i=0;i<12;i++) for(let j=0;j<5;j++) {
                        c.beginPath(); c.arc(77+i*8,10+j*9,.55+i*.26,0,2*pi); c.fill()
                    }
                    break
                case 11:
                    for(let i=0;i<19;i++) line(65+i*5,46,87+i*5,6)
                    for(let i=0;i<8;i++) line(80,6+i*5,162,10+i*5)
                    break
                case 12:
                    for(let i=0;i<11;i++) {
                        line(70+i*6,49,130,5)
                        line(130,5,138+i*3.5,49)
                    }
                    break
                case 13:
                    for(let i=0;i<6;i++) ring(92+i*12,30,19)
                    break
                case 14:
                    for(let i=0;i<18;i++) ring(75+(i*49)%94,6+(i*23)%45,i%4===0?3:1)
                    break
                case 15:
                    c.fillRect(68,11,33,33)
                    c.beginPath(); c.arc(123,28,17,0,2*pi); c.fill()
                    c.beginPath(); c.moveTo(140,45); c.lineTo(156,10); c.lineTo(173,45); c.fill()
                    break
                case 16:
                    c.lineWidth=3
                    for(let i=0;i<4;i++) {
                        c.beginPath(); c.moveTo(65,14+i*8); c.lineTo(98,14+i*8)
                        c.lineTo(125,38-i*8); c.lineTo(173,38-i*8); c.stroke()
                    }
                    break
                case 17:
                    for(let i=0;i<9;i++) c.fillRect(73+11*i,6,1+i,44)
                    break
                case 8: // Orbit
                    c.translate(132,32); c.rotate(-.36)
                    ring(0,0,21)
                    c.scale(1,.27)
                    for(let r=30;r<47;r+=4) ring(0,0,r)
                    break
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: 13
            color: Qt.alpha(card.light,card.hovered ? .095 : 0)
            Behavior on color { enabled: card.app.moving; ColorAnimation { duration: 110 } }
        }
    }
    Row {
        x: 13; y: 15; spacing: 4
        Repeater {
            model: [card.ink,card.light]
            Rectangle { required property color modelData; width: 10; height: 10; radius: 5; color: modelData }
        }
    }
    Text {
        anchors.left: parent.left; anchors.right: parent.right
        anchors.margins: 13; anchors.bottom: parent.bottom; anchors.bottomMargin: 12
        text: card.look[0]
        font.family: card.app.faces[card.look[4]]
        font.pixelSize: 23
        minimumPixelSize: 13
        fontSizeMode: Text.HorizontalFit
        font.bold: true
        color: card.light
        elide: Text.ElideRight
    }
    Glyph { visible: card.chosen; name: "check"; ink: card.light; side: 18; x: 11; y: 32 }
}
