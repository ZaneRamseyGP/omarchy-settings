import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Column {
    id: picker
    required property var app
    objectName: "interfaceStyle"
    spacing: 10
    function focusControl() { return options.itemAt(app.styleIndex) }

    Text {
        width: parent.width
        text: qsTr("Interface style")
        font.family: picker.app.displayFont
        font.pixelSize: picker.app.fs+4
        font.bold: true
        color: picker.app.strong
    }
    GridLayout {
        width: parent.width
        columns: width < picker.app.fs*37 ? 2 : 4
        columnSpacing: 10
        rowSpacing: 8
        Repeater {
            id: options
            model: picker.app.styles
            delegate: AbstractButton {
                id: option
                required property int index
                required property var modelData
                readonly property bool selected: picker.app.styleIndex===index
                readonly property color ink: index===3 ? picker.app.brass : picker.app.colors.accent
                objectName: "style-"+modelData[0]
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: Math.max(64,picker.app.fs*4)
                hoverEnabled: true
                focusPolicy: Qt.StrongFocus
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData[1]
                Accessible.checked: selected
                Keys.onReturnPressed: click()
                onClicked: picker.app.setStyle(index)
                onVisualFocusChanged: if (visualFocus) picker.app.reveal(this)
                background: Rectangle {
                    radius: [12,5,2,17][option.index]
                    color: Qt.tint(picker.app.card,Qt.alpha(option.ink,option.selected ? 0.10 : option.hovered ? 0.06 : 0))
                    border.width: option.visualFocus || option.selected ? 2 : 1
                    border.color: option.visualFocus ? picker.app.strong : option.selected ? option.ink : picker.app.edge
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    // Show the same arrangement of toggles and sliders as the wide Overview.
                    Rectangle {
                        visible: option.width>picker.app.fs*10.5
                        implicitWidth: 48
                        implicitHeight: 34
                        radius: [6,2,0,8][option.index]
                        color: picker.app.bg
                        border.color: option.index===3 ? option.ink : picker.app.edge
                        Grid {
                            id: switches
                            x: 7; y: 6
                            columns: [2,1,4,2][option.index]
                            rowSpacing: option.index===1 ? 2 : 3
                            columnSpacing: columns===4 ? 4 : 14
                            Repeater {
                                model: 4
                                Rectangle {
                                    required property int index
                                    width: switches.columns===2 ? 10 : 5
                                    height: option.index===1 ? 4 : 5
                                    radius: option.index===2 ? 0 : 3
                                    color: index===2 ? picker.app.soft : option.ink
                                }
                            }
                        }
                        Grid {
                            x: option.index===1 ? 19 : 7
                            y: [22,10,16,23][option.index]
                            columns: option.index===3 ? 2 : 1
                            rowSpacing: [2,8,5,0][option.index]
                            columnSpacing: 4
                            Repeater {
                                model: 2
                                Rectangle {
                                    required property int index
                                    width: [34,22,34,15][option.index]
                                    height: 2
                                    radius: 1
                                    color: Qt.alpha(picker.app.strong,.2)
                                    Rectangle {
                                        width: Math.round(parent.width*(index ? .45 : .72))
                                        height: parent.height
                                        color: picker.app.strong
                                        radius: 1
                                    }
                                }
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: option.modelData[1]
                        font.family: picker.app.faces[option.index]
                        font.pixelSize: picker.app.fs+(option.index===1 ? 3 : 0)
                        font.weight: Font.DemiBold
                        minimumPixelSize: 11
                        fontSizeMode: Text.HorizontalFit
                        color: picker.app.strong
                    }
                    Glyph { visible: option.selected; name: "check"; side: 16; ink: option.ink }
                }
            }
        }
    }
    RowLayout {
        width: parent.width
        CheckBox {
            id: panels
            objectName: "glassPanels"
            text: qsTr("Glass panels")
            checked: picker.app.panelsEnabled
            onClicked: picker.app.setPanels(checked)
            onVisualFocusChanged: if (visualFocus) picker.app.reveal(this)
        }
        Item { Layout.fillWidth: true }
        AbstractButton {
            id: customize
            objectName: "editGlass"
            text: qsTr("Customize glass")
            hoverEnabled: true
            focusPolicy: Qt.StrongFocus
            implicitHeight: picker.app.fs+26
            implicitWidth: title.implicitWidth+26
            onClicked: picker.app.openGlass()
            onVisualFocusChanged: if (visualFocus) picker.app.reveal(this)
            Keys.onReturnPressed: click()
            background: Rectangle {
                radius: picker.app.innerCurve
                color: Qt.alpha(picker.app.accent,customize.hovered ? .13 : .055)
                border.color: customize.visualFocus ? picker.app.accent : "transparent"
            }
            contentItem: Text {
                id: title
                text: customize.text
                font.family: picker.app.uiFont
                font.pixelSize: picker.app.fs
                color: picker.app.accent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
}
