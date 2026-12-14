import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: detail
    objectName: "listingPage"
    required property var storeView
    required property var entry
    readonly property var app: storeView.app
    readonly property int fs: app.fs
    readonly property bool isTheme: storeView.themes
    readonly property bool isPlugin: storeView.plugins
    readonly property var related: entry.category && !isTheme ?
        storeView.catalog.search("",storeView.filter==="installed" ? "all" : storeView.filter,entry.category,5).items.filter(item => item.key!==entry.key).slice(0,3) : []
    onVisualChanged: swatches = []
    onEntryChanged: if (view) view.contentY = 0
    readonly property bool wide: storeView.inner > fs*53
    readonly property bool installed: !!entry.installed
    readonly property string title: isTheme ? qsTr("Theme") : isPlugin ? qsTr("Plugin") : qsTr("App")
    readonly property string origin: storeView.sourceLabel(entry)
    readonly property string visual: entry.hero || entry.image || ""
    property var swatches: []
    readonly property var facts: {
        const list = [[qsTr("Source"),origin]]
        if (entry.author) list.push([qsTr("Creator"),"@"+entry.author])
        if (entry.kind || entry.category) list.push([qsTr("Category"),entry.kind || entry.category])
        if (entry.version) list.push([qsTr("Version"),entry.version])
        if (entry.localVersion && entry.localVersion!==entry.version) list.push([qsTr("Installed"),entry.localVersion])
        if (entry.size) list.push([qsTr("Download"),entry.size])
        if (entry.disk) list.push([qsTr("Disk space"),entry.disk])
        if (entry.license) list.push([qsTr("License"),entry.license])
        if (!isTheme) list.push([isPlugin ? qsTr("Plugin ID") : qsTr("Package"),entry.id])
        return list
    }
    function pageBy(direction) {
        view.contentY = Math.max(0,Math.min(view.contentHeight-view.height,
                                  view.contentY+direction*view.height*0.85))
    }
    Shortcut { sequence: "PgUp"; enabled: detail.visible && !detail.app.modalOpen; onActivated: detail.pageBy(-1) }
    Shortcut { sequence: "PgDown"; enabled: detail.visible && !detail.app.modalOpen; onActivated: detail.pageBy(1) }
    function act(operation) {
        if (isTheme && installed) { app.go("appearance"); return }
        storeView.catalog.activate(entry.key,installed,operation)
    }
    component Type: Text {
        color: detail.app.strong
        font.family: detail.app.uiFont
        font.pixelSize: detail.fs
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
    }
    component Action: AbstractButton {
        id: button
        property bool primary: false
        property bool back: false
        implicitWidth: textLabel.implicitWidth+(back ? 30 : 36)
        implicitHeight: detail.fs+27
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        opacity: enabled ? 1 : 0.55
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) click() }
        background: Rectangle {
            color: button.primary ? detail.app.accent : button.hovered ? detail.app.hover : button.back ? "transparent" : detail.app.panel
            border.color: button.visualFocus ? detail.app.strong : button.primary || button.back ? "transparent" : detail.app.edge
            radius: Math.min(11,detail.app.curve)
        }
        Row {
            anchors.centerIn: parent
            spacing: 7
            Glyph { visible: button.back; name: "next"; rotation: detail.app.rtl ? 0 : 180; ink: detail.app.accent; side: 16; anchors.verticalCenter: parent.verticalCenter }
            Type {
                id: textLabel
                font.bold: button.primary
                font.pixelSize: detail.fs-1
                text: button.text
                color: button.primary ? detail.app.accentInk : button.back ? detail.app.accent : detail.app.strong
            }
        }
        onVisualFocusChanged: if (visualFocus && !back) {
            const top = mapToItem(view.contentItem,0,0).y
            if (top<view.contentY) view.contentY=top
            else if (top+height>view.contentY+view.height) view.contentY=top+height-view.height
        }
    }
    Action {
        id: back
        objectName: "listingBack"
        anchors.left: parent.left
        anchors.leftMargin: detail.storeView.gutter
        y: 8
        back: true
        text: qsTr("Back")
        onClicked: detail.storeView.back()
    }
    Flickable {
        id: view
        WheelScroll { flickable: view }
        anchors.top: back.bottom
        anchors.topMargin: 8
        anchors.bottom: parent.bottom
        width: parent.width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentHeight: body.height+40
        ScrollBar.vertical: ScrollBar {}
        Column {
            id: body
            width: detail.storeView.inner
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 26
            GlassPane {
                app: detail.app
                depth: 0.72
                width: parent.width
                height: intro.implicitHeight+2*intro.anchors.margins
                RowLayout {
                    id: intro
                    anchors.fill: parent
                    anchors.margins: detail.wide ? 28 : 17
                    spacing: detail.wide ? 25 : 15
                    Rectangle {
                        Layout.preferredWidth: detail.wide ? 112 : 70
                        Layout.preferredHeight: Layout.preferredWidth
                        Layout.alignment: Qt.AlignTop
                        color: detail.app.surface
                        radius: detail.app.curve
                        StoreArt {
                            anchors.fill: parent
                            entry: detail.entry; app: detail.app; side: detail.wide ? 80 : 48
                            preview: false
                        }
                    }
                    Column {
                        Layout.fillWidth: true
                        spacing: 8
                        Type {
                            width: parent.width
                            color: detail.app.accent
                            font.pixelSize: detail.fs-2
                            font.bold: true
                            font.letterSpacing: 1.1
                            text: [detail.title.toUpperCase(),detail.origin,detail.entry.author ? "@"+detail.entry.author : ""].filter(Boolean).join("   /   ")
                        }
                        Type {
                            width: parent.width
                            text: detail.entry.name || ""
                            font.pixelSize: detail.fs+(detail.wide ? 17 : 10)
                            font.bold: true
                        }
                        Type {
                            width: parent.width
                            color: detail.app.fg
                            lineHeight: 1.18
                            text: detail.entry.description || (detail.isTheme ?
                                qsTr("A desktop theme by %1 for Omarchy’s shell, windows and terminal.").arg(detail.entry.author || "") : detail.entry.id || "")
                        }
                        Type {
                            width: parent.width
                            color: detail.app.soft
                            font.pixelSize: detail.fs-2
                            lineHeight: 1.2
                            text: detail.isTheme ? detail.installed ? qsTr("This folder is already in use. Your files will be kept.")
                                : qsTr("Community theme. Review the source before adding it. Your desktop stays unchanged until you apply it.")
                                : detail.isPlugin ? detail.installed ? qsTr("Manage plugins in the Omarchy menu.")
                                : (detail.entry.sha ? qsTr("The directory verified revision %1.").arg(detail.entry.sha.slice(0,10))+" " : "")
                                  +qsTr("Plugins run with your account’s permissions. Omarchy downloads the latest code, which can change. Review it before enabling.")
                                : detail.installed ? qsTr("Installed") : qsTr("Review the package transaction and confirm in the terminal.")
                        }
                        Flow {
                            width: parent.width
                            topPadding: 10
                            spacing: 8
                            Action {
                                visible: !!detail.entry.desktop
                                objectName: "launchApp"
                                primary: true
                                text: qsTr("Open")
                                enabled: !detail.storeView.catalog.busy
                                onClicked: detail.act("launch")
                            }
                            Action {
                                objectName: "storeAction"
                                primary: !detail.installed || detail.isTheme || detail.isPlugin
                                enabled: !detail.storeView.catalog.busy
                                text: detail.storeView.catalog.busy ? qsTr("Working…") :
                                    detail.isTheme ? detail.installed ? qsTr("Appearance") : qsTr("Add theme") :
                                    detail.installed ? detail.isPlugin ? qsTr("Manage") : qsTr("Remove") : qsTr("Install")
                                onClicked: detail.act("")
                            }
                            Action {
                                visible: !!detail.entry.repo
                                text: qsTr("View source")
                                onClicked: Qt.openUrlExternally(detail.entry.repo)
                            }
                            Action {
                                visible: !!detail.entry.sha
                                text: qsTr("Verified snapshot")
                                onClicked: Qt.openUrlExternally(detail.entry.repo+"/tree/"+detail.entry.sha)
                            }
                            Repeater {
                                model: detail.entry.managed ? [["update",qsTr("Update")],["remove",qsTr("Remove")]] : []
                                delegate: Action {
                                    required property var modelData
                                    text: modelData[1]
                                    enabled: !detail.storeView.catalog.busy
                                    onClicked: detail.act(modelData[0])
                                }
                            }
                        }
                    }
                }
            }
            GridLayout {
                columns: detail.wide ? 2 : 1
                width: parent.width
                columnSpacing: 32
                rowSpacing: 20
                Column {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 620
                    Layout.alignment: Qt.AlignTop
                    spacing: 13
                    Type { text: detail.visual ? qsTr("Preview") : detail.related.length ? qsTr("More like this") : qsTr("About"); font.pixelSize: detail.fs+5; font.bold: true }
                    Rectangle {
                        visible: !!detail.visual
                        color: detail.app.surface
                        width: parent.width
                        height: width*0.5625
                        radius: detail.app.curve
                        Type {
                            anchors.centerIn: parent
                            visible: photo.status!==Image.Ready
                            color: detail.app.soft
                            text: photo.status===Image.Error ? qsTr("Preview unavailable") : qsTr("Loading…")
                        }
                        Item {
                            id: preview
                            anchors.fill: parent
                            anchors.margins: 9
                            Image {
                                id: photo
                                anchors.fill: parent
                                visible: !mask.active
                                asynchronous: true
                                sourceSize.width: 1440
                                source: detail.visual
                                fillMode: Image.PreserveAspectFit
                                onStatusChanged: {
                                    if (status===Image.Error && source.toString()!==detail.entry.image && detail.entry.image) source=detail.entry.image
                                    if (status===Image.Ready && detail.isTheme)
                                        preview.grabToImage(result => { if (detail) detail.swatches=detail.storeView.catalog.swatches(result.image) },Qt.size(160,90))
                                }
                            }
                            PictureMask { id: mask; picture: photo; radius: detail.app.innerCurve }
                        }
                        AbstractButton {
                            id: expandPreview
                            anchors.fill: parent
                            enabled: photo.status===Image.Ready
                            Accessible.name: qsTr("Enlarge preview")
                            hoverEnabled: true
                            focusPolicy: Qt.StrongFocus
                            Keys.onReturnPressed: click()
                            onClicked: detail.storeView.enlarge(photo.source)
                            onVisualFocusChanged: if (visualFocus) view.contentY = Math.min(mapToItem(view.contentItem,0,0).y,Math.max(0,view.contentHeight-view.height))
                            background: Rectangle {
                                color: "transparent"
                                border.color: expandPreview.hovered || expandPreview.visualFocus ? detail.app.accent : "transparent"
                                radius: detail.app.curve
                            }
                            Rectangle {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 10
                                width: 32; height: 32
                                color: detail.app.surface
                                radius: Math.min(11,detail.app.curve)
                                Glyph { anchors.centerIn: parent; name: "expand"; ink: detail.app.accent; side: 16 }
                            }
                        }
                    }
                    Type {
                        visible: detail.swatches.length>0
                        text: qsTr("Colors in the preview")
                        font.pixelSize: detail.fs-2
                        color: detail.app.soft
                    }
                    Row {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: detail.swatches
                            delegate: Rectangle {
                                required property string modelData
                                width: (parent.width+6)/detail.swatches.length-6
                                height: 28
                                radius: 5
                                color: modelData
                                border.color: Qt.alpha(detail.app.strong,0.15)
                                ToolTip.visible: swatchHover.hovered
                                ToolTip.text: modelData
                                HoverHandler { id: swatchHover }
                            }
                        }
                    }
                    Column {
                        visible: !detail.visual && detail.related.length>0
                        width: parent.width
                        spacing: 10
                        Repeater {
                            model: detail.visual ? [] : detail.related
                            delegate: AbstractButton {
                                id: relatedItem
                                required property var modelData
                                objectName: "related-"+modelData.key
                                hoverEnabled: true
                                focusPolicy: Qt.StrongFocus
                                width: parent.width
                                height: Math.max(76,relatedText.implicitHeight+26)
                                Accessible.name: modelData.name
                                Keys.onReturnPressed: click()
                                onClicked: detail.storeView.inspect(modelData)
                                onVisualFocusChanged: if (visualFocus) {
                                    const bottom = mapToItem(view.contentItem,0,0).y + height
                                    if (bottom>view.contentY+view.height) view.contentY=bottom-view.height
                                }
                                background: GlassPane {
                                    app: detail.app
                                    depth: 0.18
                                    focused: relatedItem.visualFocus
                                    highlighted: relatedItem.hovered
                                    pressed: relatedItem.down
                                }
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 12
                                    spacing: 16
                                    StoreArt {
                                        app: detail.app; entry: relatedItem.modelData; side: 42
                                        Layout.preferredWidth: 44; Layout.preferredHeight: 44
                                    }
                                    Column {
                                        id: relatedText
                                        Layout.fillWidth: true
                                        spacing: 3
                                        Type { width: parent.width; font.bold: true; text: relatedItem.modelData.name }
                                        Type {
                                            width: parent.width
                                            text: relatedItem.modelData.description || ""
                                            color: detail.app.soft; font.pixelSize: detail.fs-2
                                            maximumLineCount: 2; elide: Text.ElideRight
                                        }
                                    }
                                    Glyph { name: "next"; side: 15; ink: detail.app.accent; rotation: detail.app.rtl ? 180 : 0 }
                                }
                            }
                        }
                    }
                    Type {
                        visible: !detail.visual && !detail.related.length
                        width: parent.width
                        text: detail.entry.repo || detail.entry.id || detail.origin
                        color: detail.app.fg
                    }
                }
                Column {
                    Layout.preferredWidth: 320
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 13
                    Type { text: qsTr("Details"); font.pixelSize: detail.fs+5; font.bold: true }
                    Repeater {
                        model: detail.facts
                        delegate: Column {
                            id: fact
                            required property var modelData
                            width: parent.width
                            spacing: 12
                            Rectangle { width: parent.width; height: 1; color: detail.app.edge }
                            RowLayout {
                                width: parent.width
                                spacing: 15
                                Type { text: fact.modelData[0]; color: detail.app.soft; font.pixelSize: detail.fs-1 }
                                Type {
                                    Layout.fillWidth: true
                                    text: fact.modelData[1]
                                    font.pixelSize: detail.fs-1
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }
                    }
                    Type {
                        visible: !!text
                        width: parent.width
                        font.pixelSize: detail.fs-2
                        color: detail.app.soft
                        text: detail.entry.repo || ""
                    }
                }
            }
        }
    }
}
