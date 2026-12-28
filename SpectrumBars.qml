pragma ComponentBehavior: Bound
import QtQuick
import qs as Shell

Row {
    id: bars
    required property var plugin
    required property bool active
    readonly property int count: plugin.main.option("barsCount")
    spacing: Math.max(1, Math.round(plugin.s(2)))
    property bool subscribed: false
    function update() {
        if (subscribed === active) return;
        if (active) Shell.Spectrum.registerConsumer();
        else Shell.Spectrum.unregisterConsumer();
        subscribed = active;
    }
    onActiveChanged: update()
    Component.onCompleted: update()
    Component.onDestruction: if (subscribed) Shell.Spectrum.unregisterConsumer()

    Repeater {
        model: bars.count
        Rectangle {
            required property int index
            readonly property real energy: {
                if (!bars.active) return 0;
                const levels = Shell.Spectrum.barLevels || [];
                if (!levels.length) return 0;
                const bin = Math.floor(Math.pow((index + 0.5) / bars.count, 1.4) * levels.length);
                const level = Number(levels[bin]);
                return Number.isFinite(level) ? Math.max(0, Math.min(1, level * 1.35)) : 0;
            }
            width: Math.max(2, Math.round(bars.plugin.s(3)))
            height: Math.max(width, Math.round(bars.height * energy))
            anchors.verticalCenter: parent.verticalCenter
            radius: width / 2
            color: bars.plugin.main.tint
        }
    }
}
