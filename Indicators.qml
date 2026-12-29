pragma ComponentBehavior: Bound
import QtQuick
import qs as Shell
import "IndicatorPolicy.js" as Policy

Item {
    id: hud
    required property var host
    readonly property var api: host.plugin
    readonly property bool watchCaps: !!api && host.ready && host.option("capsHud")
    readonly property bool suppressed: !host.ready || host.hidden || host.preferencesOpen || !!host.sessionLocked
    readonly property int caps: watchCaps ? Policy.capsState(Shell.OsdController.lastCapsLock) : -1
    property int previousCaps: -1
    property string lockMessage: ""
    readonly property string kind: Policy.kind(host.volumeVisible, lockMessage, host.notice, "", suppressed)
    readonly property string label: kind === "lock" ? lockMessage :
        kind === "notice" ? host.notice : ""
    onCapsChanged: {
        if (Policy.announceCaps(previousCaps, caps, suppressed)) {
            lockMessage = host.tr(caps ? "capsOn" : "capsOff");
            hideLock.restart();
        }
        previousCaps = caps;
        if (caps < 0) lockMessage = "";
    }
    onSuppressedChanged: if (suppressed) {
        hideLock.stop();
        lockMessage = "";
    }
    function size(bytes) {
        if (bytes < 1024) return bytes + " B";
        const scale = bytes < 1048576 ? 1 : bytes < 1073741824 ? 2 : 3;
        return (bytes / Math.pow(1024, scale)).toFixed(1) + ["", " KB", " MB", " GB"][scale];
    }
    Timer { id: hideLock; interval: 1650; onTriggered: hud.lockMessage = "" }
}
