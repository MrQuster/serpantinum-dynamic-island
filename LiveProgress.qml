pragma ComponentBehavior: Bound
import QtQuick

Rectangle {
    id: track
    required property var task
    required property int ms
    required property color tint
    property bool animate: true
    readonly property bool measured: !!task && task.percent>=0
    readonly property bool moving: !!task && (task.state==="busy" || task.state==="starting")
    visible: measured || moving
    radius: height/2
    Rectangle {
        width: track.width*Math.max(0,Math.min(1,fraction))
        height: parent.height
        radius: parent.radius
        color: track.tint
        property real fraction: track.measured ? track.task.percent/100 : 0.27
        Behavior on fraction {
            enabled: track.measured && track.visible && track.animate && track.ms>0
            NumberAnimation { duration: Math.min(track.ms,190); easing.type: Easing.OutCubic }
        }
        x: track.measured ? 0 : (parent.width-width)*phase
        property real phase: 0
        SequentialAnimation on phase {
            running: track.visible && track.animate && track.moving && !track.measured && track.ms>0
            loops: Animation.Infinite
            NumberAnimation { from:0; to:1; duration: Math.max(450,track.ms*4); easing.type: Easing.InOutSine }
            NumberAnimation { from:1; to:0; duration: Math.max(450,track.ms*4); easing.type: Easing.InOutSine }
        }
    }
}
