import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Column {
    id: picker
    required property var app
    required property var row
    objectName: "row-motionProfile"
    function focusControl() { return choices.itemAt(Math.max(0,row.choices.indexOf(row.value))) }
    padding: 18
    spacing: 12
    readonly property int fs: app.fs
    readonly property var descriptions: [
        qsTr("Glass and fluid controls"), qsTr("Sliding transitions"),
        qsTr("Short fades"), qsTr("Use original settings")
    ]

    component Type: Text {
        font.family: picker.app.uiFont
        font.pixelSize: picker.fs-1
        color: picker.app.soft
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
    }
    Type {
        width: parent.width-2*picker.padding
        text: picker.row.hint + (theme.reduceMotion ? " "+qsTr("Reduce motion is on. Animations are paused.") : "")
    }
    GridLayout {
        id: profiles
        width: parent.width-2*picker.padding
        columns: width >= picker.fs*42 ? 4 : width >= picker.fs*18 ? 2 : 1
        columnSpacing: 10
        rowSpacing: 10
        uniformCellHeights: true
        Repeater {
            id: choices
            model: picker.row.choices
            delegate: AbstractButton {
                id: option
                required property int index
                required property string modelData
                readonly property bool current: picker.row.value === modelData
                objectName: "motion-"+modelData
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                implicitHeight: content.implicitHeight+26
                hoverEnabled: true
                focusPolicy: Qt.StrongFocus
                Accessible.role: Accessible.RadioButton
                Accessible.name: picker.row.labels[index]
                Accessible.description: picker.descriptions[index]
                Accessible.checked: current
                onVisualFocusChanged: if (visualFocus) picker.app.reveal(picker.height < picker.app.height-130 ? picker : option)
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) click() }
                onClicked: picker.app.change(picker.row,modelData)
                background: Rectangle {
                    radius: 14
                    color: Qt.alpha(option.current ? picker.app.accent : picker.app.strong,
                                    option.down ? 0.21 : option.current ? 0.16 : option.hovered ? 0.11 : 0.045)
                    Behavior on color { enabled: picker.app.moving; ColorAnimation { duration: 100 } }
                    border.color: option.visualFocus ? picker.app.strong : option.current ? picker.app.accent : picker.app.edge
                    border.width: option.visualFocus ? 2 : 1
                }
                Column {
                    id: content
                    x: 13
                    y: 13
                    width: parent.width-26
                    spacing: 5
                    RowLayout {
                        width: parent.width
                        height: 26
                        Glyph {
                            name: ["liquid","drift","focus","history"][option.index]
                            side: 22
                            ink: option.current ? picker.app.accent : picker.app.strong
                        }
                        Item { Layout.fillWidth: true }
                        Glyph { name: "check"; side: 16; visible: option.current; ink: picker.app.accent }
                    }
                    Type {
                        width: parent.width
                        text: picker.row.labels[option.index]
                        font.pixelSize: picker.fs
                        font.weight: Font.DemiBold
                        color: picker.app.strong
                    }
                    Type { width: parent.width; text: picker.descriptions[option.index]; font.pixelSize: picker.fs-2 }
                }
            }
        }
    }
    GlassLink {
        app: picker.app
        width: parent.width-2*picker.padding
        nested: true
    }
}
