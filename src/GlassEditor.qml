import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: editor
    required property var app
    signal dismiss()
    LayoutMirroring.enabled: app.rtl
    LayoutMirroring.childrenInherit: true
    readonly property int fs: app.fs
    property var original: backend.glass
    property var draft: backend.glass
    readonly property var tintNames: [qsTr("Neutral"),qsTr("Blue"),qsTr("Violet"),qsTr("Rose"),qsTr("Amber"),qsTr("Gold"),qsTr("Mint")]
    property string error: ""
    readonly property bool small: app.height < 760
    readonly property int idealHeight: heading.implicitHeight + previewArea.implicitHeight + controls.implicitHeight + footer.implicitHeight + layout.spacing*3
    readonly property var keys: ["blur","transparency","saturation","roundness","reflection","refraction","shine","angle"]
    readonly property var names: [qsTr("Background blur"),qsTr("Transparency"),qsTr("Saturation"),qsTr("Roundness"),
                                  qsTr("Reflections"),qsTr("Refraction"),qsTr("Highlights"),qsTr("Light angle")]
    readonly property var presets: [
        [qsTr("Clear"), [12,82,53,39,30,32,45,46]],
        [qsTr("Liquid"), keys.map(k => backend.glassDefaults[k])],
        [qsTr("Frosted"), [91,19,28,33,13,18,24,70]],
        [qsTr("Prism"), [40,68,83,73,96,90,81,315]]
    ]
    readonly property int selected: draft.tint ? -1 : presets.findIndex(p => keys.every((key,i) => draft[key] === p[1][i]))
    readonly property bool changed: Object.keys(original).some(key => original[key] !== draft[key])
    function begin() {
        original = Object.assign({},backend.glass)
        draft = original
        error = ""
        scroll.contentY = 0
        previewArea.offset = 0.5
    }
    function adjust(key,value) {
        let next = Object.assign({},draft)
        next[key] = value
        draft = next
    }
    function choose(index) {
        let next = Object.assign({},draft)
        next.tint = 0
        keys.forEach((key,i) => next[key] = presets[index][1][i])
        draft = next
    }
    function reveal(item) {
        const y = item.mapToItem(controls,0,0).y
        if (y<scroll.contentY) scroll.contentY=y
        if (y+item.height>scroll.contentY+scroll.height) scroll.contentY=y+item.height-scroll.height
    }
    Connections {
        target: backend
        function onGlassChanged() {
            if (editor.visible && !editor.changed) editor.begin()
        }
        function onGlassSaved(message) {
            if (!message) editor.dismiss()
            else editor.error = message
        }
    }
    component Type: Text {
        font.family: editor.app.uiFont
        font.pixelSize: editor.fs
        color: editor.app.strong
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
    }
    component Choice: AbstractButton {
        id: button
        property bool primary: false
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        implicitHeight: editor.fs+24
        implicitWidth: label.implicitWidth+30
        opacity: enabled ? 1 : 0.55
        Accessible.name: text
        Keys.onReturnPressed: click()
        background: Rectangle {
            radius: 11
            color: button.primary ? editor.app.accent : Qt.alpha(editor.app.strong,button.down ? 0.16 : button.hovered ? 0.105 : 0.045)
            border.color: button.visualFocus ? editor.app.strong : button.primary ? "transparent" : editor.app.edge
            border.width: button.visualFocus ? 2 : 1
            Behavior on color { enabled: editor.app.moving; ColorAnimation { duration: 110 } }
        }
        contentItem: Type {
            id: label
            text: button.text
            color: button.primary ? editor.app.accentInk : editor.app.strong
            font.weight: button.primary ? Font.DemiBold : Font.Medium
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }

    ColumnLayout {
        id: layout
        anchors.fill: parent
        spacing: editor.small ? 9 : 16
        enabled: !backend.busy
        RowLayout {
            id: heading
            Layout.fillWidth: true
            spacing: 10
            Glyph { name: "liquid"; ink: editor.app.accent; side: 24 }
            Type { text: qsTr("Glass style"); font.pixelSize: editor.fs+6; font.bold: true }
            Item { Layout.fillWidth: true }
            Type {
                text: editor.selected<0 ? qsTr("Custom") : editor.presets[editor.selected][0]
                color: editor.app.soft
                font.pixelSize: editor.fs-1
            }
        }
        Rectangle {
            id: previewArea
            Layout.fillWidth: true
            implicitHeight: editor.small ? 98 : 174
            radius: 16
            color: editor.app.bg
            property real offset: 0.5
            GlassBackdrop { app: editor.app; anchors.fill: parent; radius: previewArea.radius; sample: lens }
            GlassPane {
                id: lens
                app: editor.app
                scene: parent
                width: Math.min(parent.width-32,editor.small ? 218 : 270)
                height: parent.height * 0.68
                y: (parent.height-height)/2
                x: 12 + (parent.width-width-24)*parent.offset
                depth: 1
                radius: 12+editor.draft.roundness*0.42
                objectName: "glass-sample"
                pressed: drag.active
                activeFocusOnTab: true
                focused: activeFocus
                Accessible.name: qsTr("Move the glass preview")
                Keys.onLeftPressed: previewArea.offset = Math.max(0,previewArea.offset-0.1)
                Keys.onRightPressed: previewArea.offset = Math.min(1,previewArea.offset+0.1)
                Rectangle {
                    width: 32
                    height: 3
                    radius: 1.5
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: editor.small ? 6 : 11
                    color: Qt.alpha(editor.app.strong,drag.active ? 0.75 : 0.35)
                }
                Row {
                    anchors.centerIn: parent
                    spacing: 12
                    Repeater {
                        model: ["network","sound","focus"]
                        delegate: RoundIcon {
                            required property string modelData
                            required property int index
                            app: editor.app
                            side: editor.small ? 36 : 44
                            active: index===0
                            name: modelData
                        }
                    }
                }
                DragHandler {
                    id: drag
                    target: null
                    xAxis.enabled: true
                    yAxis.enabled: false
                    cursorShape: active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real start: 0
                    onActiveChanged: if (active) start = previewArea.offset
                    onActiveTranslationChanged: if (active)
                        previewArea.offset = Math.max(0,Math.min(1,start+activeTranslation.x/Math.max(1,previewArea.width-lens.width-24)))
                }
            }
        }
        Flickable {
            id: scroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 30
            contentHeight: controls.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            WheelScroll { flickable: scroll }
            Column {
                id: controls
                width: scroll.width-(scroll.contentHeight > scroll.height+1 ? 12 : 0)
                spacing: 15
                GridLayout {
                    width: parent.width
                    columns: width < editor.fs*24 ? 2 : 4
                    rowSpacing: 6
                    columnSpacing: 7
                    Repeater {
                        model: 4
                        delegate: Choice {
                            id: preset
                            required property int index
                            objectName: "glass-preset-"+index
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            text: editor.presets[index][0]
                            primary: editor.selected===index
                            Accessible.role: Accessible.RadioButton
                            Accessible.checked: primary
                            onVisualFocusChanged: if (visualFocus) editor.reveal(preset)
                            onClicked: editor.choose(index)
                        }
                    }
                }
                GridLayout {
                    width: parent.width
                    columns: width < editor.fs*23 ? 1 : 2
                    rowSpacing: 10
                    columnSpacing: 25
                    Repeater {
                        model: editor.keys
                        delegate: Column {
                            id: setting
                            required property int index
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            spacing: 3
                            enabled: editor.app.shaders || [0,1,3].includes(index)
                            opacity: enabled ? 1 : 0.45
                            RowLayout {
                                width: parent.width
                                Type {
                                    Layout.fillWidth: true
                                    text: editor.names[setting.index]
                                    font.weight: Font.Medium
                                    wrapMode: Text.Wrap
                                }
                                Type {
                                    readonly property bool angle: setting.modelData==="angle"
                                    text: Number(editor.draft[setting.modelData]).toLocaleString(Qt.locale(),'f',0)+(angle ? "°" : "%")
                                    color: editor.app.soft
                                    font.pixelSize: editor.fs-1
                                }
                            }
                            LevelSlider {
                                app: editor.app
                                width: parent.width
                                thickness: 17
                                to: setting.modelData==="angle" ? 360 : 100
                                objectName: "glass-"+setting.modelData
                                row: ({kind:"glass", value:editor.draft[setting.modelData], title:editor.names[setting.index]})
                                onMoved: editor.adjust(setting.modelData,Math.round(value))
                                onVisualFocusChanged: if (visualFocus) editor.reveal(setting)
                            }
                        }
                    }
                }
                RowLayout {
                    width: parent.width
                    spacing: 10
                    Type { text: qsTr("Tint"); font.weight: Font.Medium }
                    Type { Layout.fillWidth: true; text: editor.tintNames[editor.draft.tint]; color: editor.app.soft; elide: Text.ElideRight }
                    Repeater {
                        model: editor.app.tints
                        delegate: AbstractButton {
                            id: swatch
                            required property int index
                            required property string modelData
                            objectName: "glass-tint-"+index
                            implicitWidth: 28
                            implicitHeight: 28
                            focusPolicy: Qt.StrongFocus
                            hoverEnabled: true
                            Accessible.name: editor.tintNames[index]
                            Accessible.role: Accessible.RadioButton
                            Accessible.checked: editor.draft.tint===index
                            onClicked: editor.adjust("tint",index)
                            Keys.onReturnPressed: click()
                            onVisualFocusChanged: if (visualFocus) editor.reveal(swatch)
                            background: Rectangle {
                                radius: 14
                                color: "transparent"
                                border.color: swatch.visualFocus ? editor.app.accent : swatch.Accessible.checked ? editor.app.strong : swatch.hovered ? editor.app.soft : "transparent"
                                border.width: 2
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    radius: 10
                                    color: swatch.modelData
                                    border.color: editor.app.edge
                                    Rectangle {
                                        visible: !swatch.index
                                        width: 1; height: 18
                                        rotation: 45
                                        anchors.centerIn: parent
                                        color: editor.app.soft
                                    }
                                }
                            }
                        }
                    }
                }
                Rectangle { width: parent.width; height: 1; color: editor.app.edge }
                Type {
                    width: parent.width
                    wrapMode: Text.Wrap
                    color: editor.app.soft
                    font.pixelSize: editor.fs-1
                    text: !editor.app.liquid ? qsTr("Choose Liquid in Windows → Motion to use this style.") :
                          !editor.app.shaders ? qsTr("Software rendering limits the available effects.") :
                          backend.glassLinked ? qsTr("Shared with Control Center.") : qsTr("Applies only to Settings.")
                }
                CheckBox {
                    id: desktop
                    visible: backend.glassLinked && editor.app.liquid
                    objectName: "glass-desktop"
                    width: parent.width
                    text: qsTr("Match desktop blur and reload Hyprland on apply")
                    checked: !!editor.draft.desktop
                    onClicked: editor.adjust("desktop",checked ? 1 : 0)
                    onVisualFocusChanged: if (visualFocus) editor.reveal(desktop)
                    contentItem: Type {
                        leftPadding: desktop.mirrored ? 0 : desktop.indicator.width+desktop.spacing
                        rightPadding: desktop.mirrored ? desktop.indicator.width+desktop.spacing : 0
                        text: desktop.text
                        wrapMode: Text.Wrap
                        font.pixelSize: editor.fs-1
                    }
                }
            }
        }
        Type {
            visible: !!editor.error
            Layout.fillWidth: true
            text: editor.error
            wrapMode: Text.Wrap
            color: editor.app.colors.red || editor.app.strong
            Accessible.role: Accessible.AlertMessage
        }
        RowLayout {
            id: footer
            Layout.fillWidth: true
            spacing: 9
            Choice { objectName: "glass-reset"; text: qsTr("Reset"); onClicked: editor.draft=backend.glassDefaults }
            Item { Layout.fillWidth: true }
            Choice { text: qsTr("Cancel"); onClicked: editor.dismiss() }
            Choice {
                objectName: "glass-apply"
                text: qsTr("Apply")
                enabled: editor.changed && !backend.loading
                primary: true
                onClicked: backend.saveGlass(editor.draft,editor.original)
            }
        }
    }
}
