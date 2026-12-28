pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import qs as Shell
import "IndicatorPolicy.js" as Policy

Item {
    id: hud
    required property var host
    readonly property var api: host.plugin
    readonly property bool watchCaps: !!api && host.ready && host.option("capsHud")
    readonly property bool watchDownloads: !!api && host.ready && host.option("downloads")
        && api.permissions.has("exec") && !host.hidden
    readonly property bool suppressed: !host.ready || host.hidden || host.preferencesOpen || !!host.sessionLocked
    readonly property int caps: watchCaps ? Policy.capsState(Shell.OsdController.lastCapsLock) : -1
    property int previousCaps: -1
    property string lockMessage: ""
    property string download: ""
    property bool finished: false
    readonly property string kind: Policy.kind(host.volumeVisible, lockMessage, host.notice, download, suppressed)
    readonly property string label: kind === "lock" ? lockMessage :
        kind === "notice" ? host.notice : kind === "download" ? download : ""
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
        hideDownload.stop();
        download = "";
    }
    onWatchDownloadsChanged: if (!watchDownloads) download = ""
    function size(bytes) {
        if (bytes < 1024) return bytes + " B";
        const scale = bytes < 1048576 ? 1 : bytes < 1073741824 ? 2 : 3;
        return (bytes / Math.pow(1024, scale)).toFixed(1) + ["", " KB", " MB", " GB"][scale];
    }
    function updateDownload(info) {
        if (!watchDownloads || suppressed || !info || typeof info.name !== "string") return;
        finished = !!info.done;
        const suffix = info.count > 1 ? " +" + (info.count - 1) : "";
        const label = host.option("downloadNames") ? info.name : host.tr("download");
        download = label + suffix + " · " + (finished ? host.tr("complete") :
            size(info.bytes) + " · " + size(info.speed) + "/" + host.tr("sec"));
        hideDownload.restart();
    }
    Timer { id: hideLock; interval: 1650; onTriggered: hud.lockMessage = "" }
    Timer { id: hideDownload; interval: 3350; onTriggered: hud.download = "" }
    Process {
        command: ["python3", "-B", hud.api ? hud.api.path + "/downloads.py" : ""]
        running: hud.watchDownloads
        stdout: SplitParser {
            onRead: line => {
                try { hud.updateDownload(JSON.parse(line)); } catch (_) {}
            }
        }
    }
}
