import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Flickable {
    id: discover
    WheelScroll { flickable: discover }
    objectName: "discoverPage"
    required property var storeView
    readonly property var app: storeView.app
    readonly property int fs: app.fs
    readonly property int columns: Math.max(2,Math.min(5,Math.floor(body.width/(fs*14))))
    readonly property bool wide: body.width >= fs*54
    readonly property var entries: storeView.home ? storeView.results.items : []
    contentHeight: body.height + 52
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    ScrollBar.vertical: ScrollBar {}

    component Type: Text {
        color: discover.app.strong
        font.family: discover.app.uiFont
        font.pixelSize: discover.fs
        textFormat: Text.PlainText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    component Link: AbstractButton {
        id: link
        focusPolicy: Qt.StrongFocus
        hoverEnabled: true
        Keys.onReturnPressed: click()
        onVisualFocusChanged: if (visualFocus) {
            const y0 = mapToItem(discover.contentItem,0,0).y
            if (y0<discover.contentY) discover.contentY = y0
            if (y0+height>discover.contentY+discover.height) discover.contentY = y0+height-discover.height
        }
        background: GlassPane {
            app: discover.app
            depth: 0.18
            focused: link.visualFocus
            highlighted: link.hovered
            pressed: link.down
        }
    }
    component Shelf: Column {
        id: shelf
        required property string title
        required property string scope
        property string category: ""
        // Discover can become visible before the previous directory clears.
        // Only package entries belong on these shelves.
        readonly property var list: discover.entries.filter(item => {
            const arch = item.source==="extra" || item.source==="multilib"
            const omarchy = item.source==="omarchy"
            return (scope==="all" ? arch || omarchy : scope==="arch" ? arch : omarchy)
                && (!category || item.category===category)
        })
        property int start: 0
        onListChanged: if (start>=list.length) start = 0
        width: parent.width
        visible: list.length>0
        spacing: 10
        RowLayout {
            width: parent.width
            Type {
                text: shelf.title
                Layout.fillWidth: true
                font.family: discover.app.displayFont
                font.pixelSize: discover.fs+5
                font.bold: true
            }
            Repeater {
                model: [-1,1]
                delegate: Link {
                    id: step
                    required property int modelData
                    visible: shelf.list.length>discover.columns
                    implicitWidth: 32
                    implicitHeight: 32
                    Accessible.name: modelData===1 ? qsTr("Next") : qsTr("Previous")
                    enabled: modelData===1 ? shelf.start+discover.columns < shelf.list.length : shelf.start>0
                    opacity: enabled ? 1 : 0.4
                    onClicked: shelf.start = Math.max(0,shelf.start+modelData*discover.columns)
                    Glyph {
                        name: "next"; side: 16; anchors.centerIn: parent; ink: discover.app.fg
                        rotation: (step.modelData===1) !== discover.app.rtl ? 0 : 180
                    }
                }
            }
            Link {
                implicitWidth: all.implicitWidth+20
                implicitHeight: 32
                Accessible.name: qsTr("See all")
                onClicked: discover.storeView.visit("apps",shelf.scope,shelf.category)
                Type { id: all; anchors.centerIn: parent; color: discover.app.accent; text: qsTr("See all"); font.pixelSize: discover.fs-1 }
            }
        }
        Row {
            spacing: 12
            Repeater {
                model: shelf.list.slice(shelf.start,shelf.start+discover.columns)
                delegate: Link {
                    id: pick
                    required property var modelData
                    objectName: "pick-"+modelData.id
                    width: Math.floor((shelf.width+12)/discover.columns)-12
                    height: discover.fs*3+111
                    Accessible.name: modelData.name
                    onClicked: discover.storeView.inspect(modelData)
                    StoreArt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 15
                        width: 64; height: 64; side: 64
                        entry: pick.modelData; app: discover.app
                    }
                    Glyph {
                        visible: !!pick.modelData.installed
                        anchors.right: parent.right; anchors.margins: 11; anchors.top: parent.top
                        ink: discover.app.accent; name: "check"; side: 16
                    }
                    Type {
                        y: 90; width: parent.width-12; anchors.horizontalCenter: parent.horizontalCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: pick.modelData.name; font.bold: true
                    }
                    Type {
                        y: 99+discover.fs; width: parent.width-12; anchors.horizontalCenter: parent.horizontalCenter
                        horizontalAlignment: Text.AlignHCenter; color: discover.app.soft; font.pixelSize: discover.fs-2
                        text: pick.modelData.category
                    }
                }
            }
        }
    }
    Column {
        id: body
        width: discover.storeView.inner
        anchors.horizontalCenter: parent.horizontalCenter
        y: 24
        spacing: 25
        GridLayout {
            width: parent.width
            columns: discover.wide ? 3 : 2
            rowSpacing: 12; columnSpacing: 14
            Link {
                id: feature
                objectName: "feature-themes"
                Layout.columnSpan: 2
                Layout.rowSpan: discover.wide ? 2 : 1
                Layout.fillWidth: true
                Layout.preferredWidth: 630
                Layout.preferredHeight: Math.max(204,Math.min(300,body.width*0.25),discover.fs*13)
                Accessible.name: qsTr("Explore themes")
                onClicked: discover.storeView.visit("themes","all")
                clip: true
                background: Rectangle {
                    color: discover.app.surface
                    radius: discover.app.curve
                    Skyline {
                        id: cover
                        visible: !mask.active
                        anchors.fill: parent
                        anchors.margins: 9
                        app: discover.app
                    }
                    PictureMask { id: mask; picture: cover; radius: discover.app.innerCurve }
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 9
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: discover.app.surface }
                            GradientStop { position: 0.26; color: Qt.alpha(discover.app.surface,0.89) }
                            GradientStop { position: 0.68; color: "transparent" }
                        }
                        rotation: discover.app.rtl ? 180 : 0
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: "transparent"
                        border.width: feature.hovered || feature.visualFocus ? 2 : 1
                        border.color: feature.hovered || feature.visualFocus ? discover.app.accent : discover.app.edge
                        radius: discover.app.curve
                    }
                }
                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: discover.wide ? 32 : 20
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width*0.55
                    spacing: 15
                    Type {
                        anchors.left: parent.left
                        text: qsTr("Community themes").toUpperCase()
                        font.letterSpacing: 1.5; font.bold: true; font.pixelSize: discover.fs-2
                        color: discover.app.accent
                    }
                    Type {
                        width: parent.width
                        text: qsTr("Make it yours")
                        font.family: discover.app.displayFont
                        font.pixelSize: discover.fs+(discover.wide ? 23 : 15)
                        font.bold: true
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 15
                    }
                    Rectangle {
                        anchors.left: parent.left
                        width: explore.implicitWidth+30
                        height: discover.fs+25
                        radius: Math.min(11,discover.app.curve)
                        color: discover.app.accent
                        Type { id: explore; anchors.centerIn: parent; text: qsTr("Explore themes"); font.bold: true; color: discover.app.accentInk }
                    }
                }
            }
            Repeater {
                model: [["plugins","desktop",qsTr("Shell plugins"),qsTr("Widgets and panels")],
                        ["apps","apps",qsTr("Installed"),qsTr("Manage your apps")]]
                delegate: Link {
                    id: lane
                    required property var modelData
                    Layout.preferredWidth: 320
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: discover.wide ? 90 : 96
                    objectName: "discover-"+modelData[0]
                    Accessible.name: modelData[2]
                    onClicked: discover.storeView.visit(modelData[0],modelData[0]==="apps" ? "installed" : "builtin")
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: discover.wide ? 20 : 12
                        spacing: discover.wide ? 17 : 8
                        RoundIcon {
                            app: discover.app
                            name: lane.modelData[1]
                            side: lane.width>295 ? 48 : 36
                        }
                        Column {
                            Layout.fillWidth: true
                            spacing: 6
                            Type { width: parent.width; text: lane.modelData[2]; font.bold: true; font.pixelSize: discover.fs+1; minimumPixelSize: 11; fontSizeMode: Text.HorizontalFit }
                            Type { width: parent.width; text: lane.modelData[3]; font.pixelSize: discover.fs-2; color: discover.app.soft }
                        }
                        Glyph { name: "next"; visible: lane.width>260; ink: discover.app.accent; rotation: discover.app.rtl ? 180 : 0 }
                    }
                }
            }
        }
        Type {
            visible: !!text
            text: discover.storeView.catalog.busy ? qsTr("Loading…") : discover.storeView.catalog.notice
            width: parent.width
            color: discover.app.soft
            wrapMode: Text.Wrap
        }
        Shelf { title: qsTr("From the Omarchy repo"); scope: "omarchy" }
        Flow {
            width: parent.width
            spacing: 8
            Repeater {
                model: discover.storeView.tab==="discover" ? discover.storeView.catalog.categories : []
                delegate: Link {
                    id: genre
                    required property string modelData
                    Accessible.name: modelData
                    implicitHeight: discover.fs+24
                    implicitWidth: word.implicitWidth+28
                    onClicked: discover.storeView.visit("apps","all",modelData)
                    Type { id: word; anchors.centerIn: parent; text: genre.modelData; font.pixelSize: discover.fs-1; color: discover.app.accent }
                }
            }
        }
        Shelf { title: qsTr("Popular on Linux"); scope: "arch" }
        Shelf { title: qsTr("Creative tools"); scope: "all"; category: qsTr("Design") }
        Shelf { title: qsTr("Development"); scope: "all"; category: qsTr("Development") }
    }
}
