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
    readonly property int idealHeight: 702 + Math.max(0,fs-14)*6
    property int tab: 1
    readonly property bool previewGlass: enablePanels.checked
    readonly property var tabs: [qsTr("Finishes"),qsTr("Glass"),qsTr("Color"),qsTr("Details")]
    // Surface, accent, rim light, typeface, then optics in slider order.
    readonly property var looks: [
        [qsTr("Ink"),"#392c2d","#ff8464","#fff3db",1,[62,39,39,14,28,38,46,28,28,13,14,24,25,24]],
        [qsTr("Garnet"),"#611d43","#efbe70","#fff2cb",3,[49,47,62,54,83,76,70,46,78,28,38,32,79,65]],
        [qsTr("Neon"),"#1c252b","#cefd61","#f1f8dc",2,[27,61,27,8,53,69,48,135,20,58,28,71,45,38]],
        [qsTr("Tide"),"#123f68","#67def7","#d0ffff",0,[27,77,61,87,79,94,76,52,80,63,84,84,35,46]],
        [qsTr("Alpine"),"#244351","#bce0ed","#fcfeff",0,[78,45,31,33,38,42,64,78,40,16,30,33,25,37]],
        [qsTr("Nocturne"),"#30215f","#c8acff","#f9cfff",2,[36,66,77,60,90,85,83,317,69,97,66,90,66,54]],
        [qsTr("Botanical"),"#123e37","#8cd0a2","#f6ffd1",1,[67,42,55,76,48,49,41,57,65,24,40,32,38,59]],
        [qsTr("Solstice"),"#713022","#ffaf65","#fff4ad",3,[34,64,84,71,72,76,84,106,76,68,44,65,52,51]],
        [qsTr("Orbit"),"#222943","#91adff","#f2f4ff",0,[16,82,42,100,92,100,85,32,100,84,97,92,57,24]],
        [qsTr("Blueprint"),"#21509a","#91dafe","#d8f2ff",2,[66,38,50,12,11,17,37,54,25,10,20,35,40,39]],
        [qsTr("Halftone"),"#743426","#fd9873","#ffe5db",2,[60,42,9,38,36,42,34,45,38,44,50,46,45,22]],
        [qsTr("Linen"),"#65574d","#e7cfa6","#fff7dc",1,[98,29,10,47,17,41,18,65,43,8,12,28,30,20]],
        [qsTr("Art Deco"),"#075c56","#eac579","#fff2be",0,[84,29,51,15,55,44,76,315,51,26,39,32,55,25]],
        [qsTr("Porcelain"),"#435474","#b5d5ff","#fffaff",1,[92,34,35,83,37,25,77,34,51,24,28,22,50,25]],
        [qsTr("Celestial"),"#49458b","#b9acff","#fff2ff",3,[56,43,55,68,75,82,66,67,76,20,66,51,70,38]],
        [qsTr("Bauhaus"),"#9d3522","#ffbd55","#fff6c2",0,[84,25,23,26,22,13,25,34,21,23,15,48,39,18]],
        [qsTr("Transit"),"#276656","#9efbc5","#defffb",2,[59,34,40,44,40,51,58,90,34,42,45,78,34,25]],
        [qsTr("Noir"),"#0d0e13","#cdccd5","#ffffff",0,[75,22,0,21,27,42,66,52,44,0,20,22,80,36]]
    ]
    readonly property var motifs: [1,2,3,0,0,0,0,0,0,4,5,6,7,8,9,10,11,12]
    function pack(color) { return parseInt(color.replace("#",""),16)+1 }
    function recipe(look) {
        const values = {motif:motifs[looks.indexOf(look)],dye:pack(look[1]),accent:pack(look[2]),gleam:pack(look[3]),typeface:look[4],tint:0}
        keys.forEach((k,i) => values[k]=look[5][i])
        return values
    }
    readonly property int selectedLook: looks.findIndex(look => {
        const values=recipe(look)
        return Object.keys(values).every(k => draft[k]===values[k])
    })
    function chooseLook(index) { draft=Object.assign({},draft,recipe(looks[index])) }
    function tabFor(index) { return index<8 ? 1 : index===13 ? 2 : 3 }
    function showTarget(target) {
        if (target.startsWith("look-")) tab=0
        else if (target.startsWith("color-") || target.startsWith("glass-tint-")) {
            tab=2
            colors.role=Math.max(0,colors.roles.indexOf(target.slice(6)))
        } else if (target==="glass-desktop") tab=3
        else if (target) tab=tabFor(keys.indexOf(target.slice(6)))
        else tab=1
        scroll.contentY=0
    }
    onTabChanged: scroll.contentY=0
    readonly property var keys: ["blur","transparency","saturation","roundness","reflection","refraction","shine","angle","edge","prism","zoom","response","shadow","mix"]
    readonly property var names: [qsTr("Background blur"),qsTr("Transparency"),qsTr("Saturation"),qsTr("Roundness"),
                                  qsTr("Reflections"),qsTr("Refraction"),qsTr("Highlights"),qsTr("Light angle"),
                                  qsTr("Edge thickness"),qsTr("Color dispersion"),qsTr("Magnification"),qsTr("Pointer response"),
                                  qsTr("Shadow depth"),qsTr("Tint strength")]
    readonly property var presets: [
        [qsTr("Clear"), [12,82,53,39,30,32,45,46]],
        [qsTr("Liquid"), keys.slice(0,8).map(k => backend.glassDefaults[k])],
        [qsTr("Frosted"), [91,19,28,33,13,18,24,70]],
        [qsTr("Prism"), [40,68,83,73,96,90,81,315]]
    ]
    readonly property int selected: draft.tint ? -1 : presets.findIndex(p => p[1].every((v,i) => draft[keys[i]] === v))
    readonly property bool changed: Object.keys(original).some(key => original[key] !== draft[key])
    function begin() {
        enablePanels.checked = app.panelsEnabled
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
        next.dye = 0
        presets[index][1].forEach((v,i) => next[keys[i]] = v)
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
            if (editor.visible && !editor.changed && enablePanels.checked===editor.app.panelsEnabled) editor.begin()
        }
        function onGlassSaved(message) {
            if (!message) {
                editor.app.setPanels(enablePanels.checked)
                editor.dismiss()
            }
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
            Type { font.family: editor.app.displayFont; text: qsTr("Glass style"); font.pixelSize: editor.fs+6; font.bold: true }
            Item { Layout.fillWidth: true }
            CheckBox {
                id: enablePanels
                objectName: "previewPanels"
                text: qsTr("Glass panels")
            }
        }
        Rectangle {
            id: previewArea
            Layout.fillWidth: true
            implicitHeight: editor.app.height<530 ? 73 : editor.small ? 102 : 147
            radius: 16
            color: editor.app.bg
            property real offset: 0.5
            GlassBackdrop { app: editor.app; anchors.fill: parent; radius: previewArea.radius; preview: true }
            GlassPane {
                id: lens
                app: editor.app
                scene: parent
                readonly property real restWidth: Math.min(parent.width-32,editor.small ? 218 : 270)
                readonly property real range: Math.max(1,previewArea.width-restWidth-24)
                property real tail: previewArea.offset
                Behavior on tail {
                    enabled: editor.app.moving && editor.visible
                    SpringAnimation { spring: 4.2; damping: 0.39; epsilon: 0.001 }
                }
                // Follow the hand directly. Only the shape and the refracted
                // image retain momentum after the pointer stops.
                velocity: editor.app.moving ? Math.tanh((previewArea.offset-tail)*range/70) : 0
                width: restWidth+20*Math.abs(velocity)
                height: parent.height * 0.68 - Math.abs(velocity)*6
                y: (parent.height-height)/2
                x: 12 + range*parent.offset - (width-restWidth)/2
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
                        previewArea.offset = Math.max(0,Math.min(1,start+activeTranslation.x/lens.range))
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [1,0,2,3]
                Choice {
                    required property int modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    objectName: "glass-tab-"+modelData
                    text: editor.tabs[modelData]
                    primary: editor.tab===modelData
                    Accessible.role: Accessible.PageTab
                    Accessible.checked: primary
                    onClicked: editor.tab=modelData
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
                    visible: editor.tab===0
                    width: parent.width
                    columns: width<editor.fs*25 ? 2 : 3
                    columnSpacing: 10
                    rowSpacing: 10
                    Repeater {
                        model: editor.tab===0 ? editor.looks : []
                        LookCard {
                            required property var modelData
                            app: editor.app
                            look: modelData
                            chosen: index===editor.selectedLook
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            onClicked: editor.chooseLook(index)
                            onVisualFocusChanged: if (visualFocus) editor.reveal(this)
                        }
                    }
                }
                GlassColor {
                    id: colors
                    studio: editor
                    width: parent.width
                    visible: editor.tab===2
                }
                GridLayout {
                    visible: editor.tab===3 && editor.app.styleIndex===0
                    width: parent.width
                    columns: width<editor.fs*26 ? 2 : 4
                    Repeater {
                        model: [qsTr("Sans"),qsTr("Serif"),qsTr("Mono"),qsTr("Classic")]
                        delegate: Choice {
                            required property int index
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            primary: editor.draft.typeface===index
                            text: modelData
                            onClicked: editor.adjust("typeface",index)
                            onVisualFocusChanged: if (visualFocus) editor.reveal(this)
                        }
                    }
                }
                GridLayout {
                    visible: editor.tab===1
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
                    visible: editor.tab!==0
                    columns: editor.tab===2 || width < editor.fs*23 ? 1 : 2
                    rowSpacing: 10
                    columnSpacing: 25
                    Repeater {
                        model: editor.keys
                        delegate: Column {
                            id: setting
                            visible: editor.tab===editor.tabFor(index)
                            required property int index
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            spacing: 3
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
                    visible: editor.tab===2 && !colors.role
                    width: parent.width
                    spacing: 10
                    Type { text: qsTr("Tint"); font.weight: Font.Medium }
                    Type { Layout.fillWidth: true; text: editor.draft.dye ? qsTr("Custom") : editor.tintNames[editor.draft.tint]; color: editor.app.soft; elide: Text.ElideRight }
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
                            Accessible.checked: !editor.draft.dye && editor.draft.tint===index
                            onClicked: { editor.adjust("dye",0); editor.adjust("tint",index) }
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
                Rectangle { visible: editor.tab===3; width: parent.width; height: 1; color: editor.app.edge }
                Type {
                    width: parent.width
                    wrapMode: Text.Wrap
                    color: editor.app.soft
                    font.pixelSize: editor.fs-1
                    visible: editor.tab===3 || !editor.app.shaders
                    text: !editor.app.shaders ? qsTr("Software rendering limits the available effects.") :
                          backend.glassLinked ? qsTr("Shared with Control Center.") : qsTr("Applies only to Settings.")
                }
                CheckBox {
                    id: desktop
                    visible: editor.tab===3 && backend.glassLinked && backend.motionProfile==="liquid"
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
                enabled: (editor.changed || enablePanels.checked!==editor.app.panelsEnabled) && !backend.busy
                primary: true
                onClicked: {
                    if (editor.changed) backend.saveGlass(editor.draft,editor.original)
                    else {
                        editor.app.setPanels(enablePanels.checked)
                        editor.dismiss()
                    }
                }
            }
        }
    }
}
