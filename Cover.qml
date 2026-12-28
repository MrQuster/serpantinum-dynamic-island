pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs.sdk

Item {
    id: cover
    required property var plugin
    required property string url
    readonly property int revision: plugin.main.coverRevision
    // Drop the previous request first. Several metadata signals can arrive
    // together, so only the current URL is read on the next event-loop turn.
    function loadCurrent() { art.source = url; }
    function reload() {
        art.source = "";
        if (url) Qt.callLater(loadCurrent);
    }
    onUrlChanged: reload()
    onRevisionChanged: if (url && url.startsWith("file:///")) reload()
    readonly property int corner: Math.round(width * 0.26)
    readonly property int ms: plugin.main.motionMs
    Rectangle {
        anchors.fill: parent
        radius: cover.corner
        color: cover.plugin.main.accent
        PluginIcon {
            anchors.centerIn: parent
            text: "󰎆"
            color: cover.plugin.theme.crust
            font.pixelSize: Math.round(cover.width * 0.58)
        }
    }
    Rectangle {
        id: roundMask
        visible: false
        width: art.width
        height: art.height
        radius: cover.corner
        layer.enabled: art.layer.enabled
    }
    Image {
        id: art
        objectName: "coverArtwork"
        anchors.fill: parent
        cache: false
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        Component.onCompleted: if ("retainWhileLoading" in art) art["retainWhileLoading"] = false
        sourceSize: Qt.size(240, 240)
        smooth: true
        visible: status === Image.Ready
        layer.enabled: visible && GraphicsInfo.api !== GraphicsInfo.Software
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: roundMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
        onStatusChanged: {
            artworkEnter.stop();
            opacity = 1;
            scale = 1;
            if (status === Image.Ready && cover.ms) artworkEnter.restart();
        }
        Connections {
            target: cover
            function onMsChanged() {
                if (!cover.ms) {
                    artworkEnter.stop(); art.opacity = 1; art.scale = 1;
                }
            }
        }
        ParallelAnimation {
            id: artworkEnter
            NumberAnimation { target: art; property: "opacity"; from: 0.25; to: 1; duration: cover.ms; easing.type: Easing.OutQuad }
            NumberAnimation { target: art; property: "scale"; from: 0.87; to: 1; duration: cover.ms; easing.type: Easing.OutCubic }
        }
    }
}
