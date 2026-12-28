import QtQuick
import "Activity.js" as Activity

Item {
    id: clock
    required property var host
    property string mode: "timer"
    property int minutes: 5
    property bool resting: false
    property bool running: false
    property bool finished: false
    property double started: 0
    property double elapsed: 0
    property double now: 0
    readonly property bool active: running || elapsed > 0 || finished
    readonly property int duration: mode === "stopwatch" ? 0 : mode === "focus" ? (resting ? 300 : 1500) : minutes * 60
    readonly property int seconds: Math.floor((elapsed + (running ? Math.max(0, now - started) : 0)) / 1000)
    readonly property string label: Activity.time(duration ? Math.max(0, duration - seconds) : seconds)
    property var devices: []
    function reset() {
        running = false;
        finished = false;
        elapsed = 0;
    }
    function select(key) {
        reset();
        resting = false;
        mode = key;
    }
    function toggle() {
        if (running) {
            elapsed += Math.max(0, Date.now() - started);
            running = false;
            return;
        }
        if (finished) {
            if (mode === "focus") resting = !resting;
            reset();
        }
        now = started = Date.now();
        running = true;
    }
    function tick(time) {
        now = time;
        if (running && duration && seconds >= duration) {
            running = false;
            elapsed = duration * 1000;
            finished = true;
            if (!host.sessionLocked && host.plugin.permissions.has("notifications"))
                host.plugin.notify("Dynamic Island", host.tr(resting ? "breakDone" : "timerDone"));
        }
    }
    Timer { running: clock.running; interval: 500; repeat: true; onTriggered: clock.tick(Date.now()) }
}
