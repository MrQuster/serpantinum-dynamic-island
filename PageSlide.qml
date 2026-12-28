import QtQuick

// One incoming page, no retained screenshots of private editors. This transform
// never changes layout geometry or the dimensions of the Wayland input mask.
Translate {
    id: shift
    required property int position
    required property int ms
    required property real distance
    property bool vertical: false
    property int previous: -1
    property bool ready: false
    property real start: 0
    property real progress: 1
    readonly property real alpha: 0.14 + 0.86 * progress
    x: vertical ? 0 : start * (1 - progress)
    y: vertical ? start * (1 - progress) : 0

    function finish() {
        glide.stop();
        progress = 1;
    }
    function enter(direction) {
        glide.stop();
        if (!ready || ms <= 0 || position < 0) { progress = 1; return; }
        start = direction * distance;
        progress = 0;
        glide.start();
    }
    Component.onCompleted: { previous = position; ready = true; }
    onMsChanged: if (ready && !ms) finish()
    onPositionChanged: {
        if (!ready) return;
        const from = previous;
        previous = position;
        if (from < 0 || position < 0) finish();
        else enter(position > from ? 1 : -1);
    }
    readonly property NumberAnimation glide: NumberAnimation {
        target: shift
        property: "progress"
        from: 0
        to: 1
        duration: Math.round(shift.ms * 0.94)
        easing.type: Easing.OutCubic
    }
}
