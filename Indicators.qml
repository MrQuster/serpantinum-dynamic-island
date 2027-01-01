pragma ComponentBehavior: Bound
import QtQuick
import qs as Shell
import "Native.js" as Native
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
    readonly property string osd: Shell.OsdController.isVisible ? Shell.OsdController.kind : ""
    readonly property var light: host.ready && host.option("brightnessHud") && api?.brightness?.available ? api.brightness : null
    readonly property int lightValue: light?.value ?? -1
    property int previousLight: -1
    property bool lightVisible: false
    onLightValueChanged: {
        if (previousLight>=0 && lightValue>=0 && !suppressed && osd!=="brightness") {
            lightVisible=true;
            hideLight.restart();
        }
        previousLight=lightValue;
    }
    onOsdChanged: {
        if (osd==="brightness") lightVisible=false;
        if (osd==="capslock") lockMessage="";
        if (osd==="volume") host.volumeVisible=false;
    }
    readonly property var devices: host.clock.devices
    property var known: []
    property bool armed: false
    property string headset: ""
    Timer { interval: 900; running: hud.host.ready && !hud.armed; onTriggered: hud.armed=true }
    onDevicesChanged: {
        const arrived=Native.arriving(known,devices);
        known=devices.map(device=>device.name);
        if (!known.includes(headset)) headset="";
        if (!suppressed && armed && arrived) { headset=arrived.name; hideHeadset.restart(); }
    }
    readonly property string charge: devices.find(device=>device.name===headset)?.charge || ""
    readonly property var clock: host.clock
    readonly property bool urgent: clock.running && clock.duration>0 && clock.duration-clock.seconds<=10
    onUrgentChanged: if (urgent) hideFinished.stop()
    readonly property bool finished: clock.finished
    onFinishedChanged: if (finished && !suppressed) hideFinished.restart()
    Timer { id: hideFinished; interval: hud.host.option("displaySeconds")*1000 }
    Timer { id: hideHeadset; interval: hud.host.option("displaySeconds")*1000; onTriggered: hud.headset="" }
    Timer { id: hideLight; interval: 1600; onTriggered: hud.lightVisible=false }
    function primary(hasTask) {
        if (suppressed) return "";
        if (lightVisible && light && osd!=="brightness") return "brightness";
        const event=Policy.kind(host.volumeVisible && osd!=="volume",osd==="capslock" ? "" : lockMessage,"","",false);
        return event || Native.priority(urgent || (finished && hideFinished.running),headset,host.notice,host.option("activityFirst"),hasTask);
    }
    readonly property string kind: primary(false)
    readonly property string label: kind === "lock" ? lockMessage :
        kind === "brightness" ? lightValue+"%" :
        kind === "volume" ? (host.muted ? host.tr("muted") : host.volumePercent+"%") :
        kind === "timer" ? (finished ? host.tr(clock.resting ? "breakDone" : "timerDone") : clock.label) :
        kind === "headphones" ? headset+(charge ? " · "+charge : "") :
        kind === "notice" ? host.notice : ""
    onCapsChanged: {
        if (osd!=="capslock" && Policy.announceCaps(previousCaps, caps, suppressed)) {
            lockMessage = host.tr(caps ? "capsOn" : "capsOff");
            hideLock.restart();
        }
        previousCaps = caps;
        if (caps < 0) lockMessage = "";
    }
    onSuppressedChanged: if (suppressed) {
        hideLock.stop();
        hideFinished.stop();
        lightVisible=false;
        headset="";
        lockMessage = "";
    }
    function size(bytes) {
        if (bytes < 1024) return bytes + " B";
        const scale = bytes < 1048576 ? 1 : bytes < 1073741824 ? 2 : 3;
        return (bytes / Math.pow(1024, scale)).toFixed(1) + ["", " KB", " MB", " GB"][scale];
    }
    Timer { id: hideLock; interval: 1650; onTriggered: hud.lockMessage = "" }
}
