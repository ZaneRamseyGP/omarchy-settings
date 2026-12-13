import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Column {
    id: chroma
    required property var studio
    readonly property var app: studio.app
    readonly property var names: [qsTr("Surface"),qsTr("Accent"),qsTr("Rim light")]
    readonly property var roles: ["dye","accent","gleam"]
    property int role: 0
    readonly property string key: roles[role]
    readonly property color current: studio.draft[key] ? app.unpack(studio.draft[key]) :
        role===1 ? app.accent : role===2 ? "white" : studio.draft.tint ? app.tints[studio.draft.tint] : app.bg
    property real hue: .6
    readonly property real sat: current.hsvSaturation
    readonly property real val: current.hsvValue
    spacing: 12
    onCurrentChanged: {
        if (current.hsvHue>=0) hue=current.hsvHue
        if (!hex.activeFocus) hex.text=current.toString().toUpperCase()
    }
    function assign(c) {
        if (!role && studio.draft.tint) studio.adjust("tint",0)
        studio.adjust(key,studio.pack(c.toString()))
    }
    function pick(h,s,v) {
        hue=Math.max(0,Math.min(.99999,h))
        assign(Qt.hsva(hue,Math.max(0,Math.min(1,s)),Math.max(0,Math.min(1,v)),1))
    }
    component Button: AbstractButton {
        id: btn
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 37
        focusPolicy: Qt.StrongFocus
        hoverEnabled: true
        Keys.onReturnPressed: click()
        onVisualFocusChanged: if (visualFocus) chroma.studio.reveal(btn)
        background: Rectangle {
            color: Qt.alpha(chroma.app.strong,btn.checked ? .16 : btn.hovered ? .11 : .045)
            radius: 10
            border.color: btn.visualFocus ? chroma.app.accent : chroma.app.edge
        }
        contentItem: Text {
            text: btn.text; color: chroma.app.strong
            font.pixelSize: chroma.app.fs
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }
    RowLayout {
        width: parent.width
        Repeater {
            model: chroma.names
            Button {
                required property int index
                required property string modelData
                text: modelData
                objectName: "color-"+chroma.roles[index]
                checked: index===chroma.role
                onClicked: chroma.role=index
            }
        }
    }
    RowLayout {
        width: parent.width
        spacing: 16
        Rectangle {
            id: field
            objectName: "glass-spectrum"
            Layout.minimumWidth: 128
            Layout.preferredWidth: 400
            Layout.fillWidth: true
            implicitHeight: 154
            radius: 10
            color: Qt.hsva(chroma.hue,1,1,1)
            activeFocusOnTab: true
            Accessible.name: qsTr("Saturation and brightness")
            onActiveFocusChanged: if (activeFocus) chroma.studio.reveal(field)
            Keys.onLeftPressed: chroma.pick(chroma.hue,chroma.sat-.01,chroma.val)
            Keys.onRightPressed: chroma.pick(chroma.hue,chroma.sat+.01,chroma.val)
            Keys.onUpPressed: chroma.pick(chroma.hue,chroma.sat,chroma.val+.01)
            Keys.onDownPressed: chroma.pick(chroma.hue,chroma.sat,chroma.val-.01)
            Rectangle {
                anchors.fill: parent; radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "white" }
                    GradientStop { position: 1; color: "#00ffffff" }
                }
            }
            Rectangle {
                anchors.fill: parent; radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0; color: "#00000000" }
                    GradientStop { position: 1; color: "black" }
                }
                border.color: field.activeFocus ? "white" : chroma.app.edge
            }
            Rectangle {
                x: chroma.sat*parent.width-8; y: (1-chroma.val)*parent.height-8
                width: 16; height: 16; radius: 8; color: chroma.current
                border.width: 2; border.color: "white"
                Rectangle { anchors.fill: parent; anchors.margins: -1; radius: 9; color: "transparent"; border.color: "#85000000" }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                function update(mouse) { chroma.pick(chroma.hue,mouse.x/width,1-mouse.y/height) }
                onPressed: mouse => { field.forceActiveFocus(); update(mouse) }
                onPositionChanged: mouse => { if (pressed) update(mouse) }
            }
        }
        Rectangle {
            id: rainbow
            implicitHeight: field.height; implicitWidth: 23; radius: 8
            activeFocusOnTab: true
            Accessible.name: qsTr("Hue")
            onActiveFocusChanged: if (activeFocus) chroma.studio.reveal(rainbow)
            Keys.onUpPressed: setHue(chroma.hue-1/360)
            Keys.onDownPressed: setHue(chroma.hue+1/360)
            function setHue(value) { chroma.pick(value,chroma.sat || .8,chroma.val || .8) }
            gradient: Gradient {
                GradientStop { position: 0; color: "#ff0000" }
                GradientStop { position: 1/6; color: "#ffff00" }
                GradientStop { position: 2/6; color: "#00ff00" }
                GradientStop { position: .5; color: "#00ffff" }
                GradientStop { position: 4/6; color: "#0000ff" }
                GradientStop { position: 5/6; color: "#ff00ff" }
                GradientStop { position: 1; color: "#ff0000" }
            }
            Rectangle {
                y: chroma.hue*parent.height-4; x: -3; width: parent.width+6; height: 8; radius: 4
                border.width: 2; border.color: rainbow.activeFocus ? "black" : "#99000000"; color: "white"
            }
            MouseArea {
                anchors.fill: parent
                onPressed: mouse => { rainbow.forceActiveFocus(); rainbow.setHue(mouse.y/height) }
                onPositionChanged: mouse => { if (pressed) rainbow.setHue(mouse.y/height) }
            }
        }
        ColumnLayout {
            Layout.preferredWidth: 135
            Layout.maximumWidth: 150
            spacing: 7
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 56; color: chroma.current; radius: 10
                border.color: chroma.app.edge
            }
            TextInput {
                id: hex
                objectName: "glass-hex"
                Layout.fillWidth: true
                color: chroma.app.strong
                horizontalAlignment: TextInput.AlignHCenter
                font.family: "monospace"
                font.pixelSize: chroma.app.fs
                padding: 8
                selectByMouse: true
                Accessible.name: qsTr("Hex color")
                validator: RegularExpressionValidator { regularExpression: /#?[0-9a-fA-F]{6}/ }
                Component.onCompleted: text=chroma.current.toString().toUpperCase()
                onActiveFocusChanged: {
                    if (activeFocus) { chroma.studio.reveal(hex); selectAll() }
                    else text=chroma.current.toString().toUpperCase()
                }
                onTextEdited: if (acceptableInput) chroma.assign(text)
                onAccepted: field.forceActiveFocus()
                Rectangle {
                    anchors.fill: parent; z: -1; radius: 9; color: chroma.app.bg
                    border.color: hex.activeFocus ? chroma.app.accent : chroma.app.edge
                }
            }
            Button {
                text: qsTr("Use theme")
                onClicked: {
                    chroma.studio.adjust(chroma.key,0)
                    if (!chroma.role) chroma.studio.adjust("tint",0)
                }
            }
        }
    }
}
