pragma ComponentBehavior: Bound
import QtQuick
import qs.sdk
import qs as Shell

BarFace {
    id: face
    readonly property var m: plugin ? plugin.main : null
    readonly property string output: barWindow && barWindow.screen ? barWindow.screen.name : ""
    readonly property bool live: !isPreview && !!output && moduleActive && !!m
    readonly property bool isFaceVisible: isPreview || (live && m.barFor(output)===face && !m.sessionLocked)
    readonly property string popupSide: {
        const side=barWindow ? barWindow.barPosition : "top";
        return ({left:"topLeft",right:"topRight",bottom:"bottomCenter"})[side] || "topCenter";
    }
    readonly property var d: m ? m.visualDesign(m.designFor(output)) : null
    readonly property bool music: !!m && m.visiblePlayer
    readonly property string caption: !m ? "Dynamic Island" : m.notice || (m.clock.active ? m.clock.label :
        music ? m.title || m.artist || m.tr("music") : m.aiVisible ? m.ai.name(m.ai.primary || m.ai.feedbackKey,true) :
        m.option("idleClock") ? Shell.DateTime.timeShort : "Dynamic Island")
    readonly property string glyph: !m ? "󰎆" : m.notice ? "󰂚" : m.clock.active ? "󰔟" :
        music ? (m.playing ? "󰎆" : "󰏤") : m.aiVisible ? "󰚩" : "󰥔"
    readonly property real targetLength: isFaceVisible ? (isVertical ? barHeight : implicitWidth) : 0
    property var owner: null
    function attach() {
        if (owner && owner!==m) owner.registerFace(face,false);
        owner=m;
        if (owner) owner.registerFace(face,live);
    }
    onLiveChanged: attach()
    onMChanged: attach()
    Component.onCompleted: attach()
    Component.onDestruction: if (owner) owner.registerFace(face,false)
    padding: s(4)
    tooltip: isVertical || title.truncated ? caption : ""
    onClicked: {
        if (!live) return;
        if (m.expanded && m.panelOutput===output) m.foldOutside();
        else { m.panelOutput=output; m.show(false); }
    }
    onRightClicked: if (live) { m.panelOutput=output; m.showSettings(false); }
    onMiddleClicked: if (live && m.canToggle) m.togglePlayback()
    Rectangle {
        id: capsule
        width: face.isVertical ? height : row.implicitWidth + face.s(14)
        height: Math.max(1,face.barHeight-face.s(6))
        radius: Math.min(height/2,face.plugin ? face.plugin.theme.borderRadius : 10)
        // The bar already paints the shell opacity once.
        color: !face.d || face.m.autoOpacity ? "transparent" :
            Qt.alpha(face.d.bg || face.plugin.theme[face.m.inheritTheme ? "base" : face.m.option("background")],face.d.opacity/100)
        Behavior on color { ColorAnimation { duration: face.m ? Math.min(145,face.m.motionMs) : 0 } }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: face.s(5)
            PluginIcon {
                anchors.verticalCenter: parent.verticalCenter
                text: face.glyph
                color: face.m ? face.m.accent : "white"
                font.pixelSize: face.s(14)
            }
            PluginText {
                id: title
                anchors.verticalCenter: parent.verticalCenter
                visible: !face.isVertical
                width: Math.min(implicitWidth,face.s(154))
                text: face.caption
                textFormat: Text.PlainText
                color: face.d ? face.d.fg || face.plugin.theme.text : "white"
                font.pixelSize: face.s(12)
                elide: Text.ElideRight
            }
            PluginText {
                anchors.verticalCenter: parent.verticalCenter
                visible: !face.isVertical && !!face.m && face.m.hasFiles
                text: visible ? "· " + face.m.files.length : ""
                color: face.m ? face.m.accent : "white"
                font.pixelSize: face.s(11)
            }
        }
        DropArea {
            anchors.fill: parent
            enabled: face.live && face.isFaceVisible && face.m.shelfEnabled && !face.m.dragging
            onEntered: drag => drag.accepted=!!(drag.supportedActions & Qt.CopyAction) && (drag.hasText || drag.hasUrls)
            onDropped: drop => {
                if (!(drop.supportedActions & Qt.CopyAction)) return;
                face.m.panelOutput=face.output;
                if (face.m.addFiles(drop.urls || [])) face.m.show(false);
                else if (!drop.hasText || !face.m.bridge.accept(drop.text)) return;
                drop.accept(Qt.CopyAction);
            }
        }
    }
}
