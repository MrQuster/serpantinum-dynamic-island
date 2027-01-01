pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.sdk

ColumnLayout {
    id: panel
    objectName: "islandControl"
    required property var m
    required property var outputScreen
    readonly property var api: m.plugin
    readonly property var audio: api.audio
    readonly property var light: api.brightness
    readonly property var alerts: api.notifications
    readonly property bool interactive: m.expanded && m.page==="control" && !m.sessionLocked && !m.preferencesOpen
    property bool confirming: false
    readonly property bool adjusting: level.dragging || brightness.dragging || confirming
    spacing: u(10)
    function u(n) { return Math.round(api.s(n)); }
    function open(name,page) {
        if (interactive) m.nativePanel(name,page || "",outputScreen);
    }
    component Meter: RowLayout {
        id: meter
        required property string title
        required property string glyph
        required property real current
        required property var device
        property var held: null
        readonly property bool dragging: slider.isDragging
        signal changed(real amount)
        signal pressed()
        spacing: panel.u(10)
        IconAction {
            plugin: panel.api
            icon: meter.glyph
            label: meter.title
            onClicked: meter.pressed()
        }
        PluginSlider {
            id: slider
            objectName: meter.objectName+"Slider"
            plugin: panel.api
            Accessible.name: meter.title
            Layout.fillWidth: true
            from: 0
            to: 100
            stepSize: 1
            accentColor: panel.m.accent
            Binding on value {
                when: !slider.isDragging
                value: Math.min(100,Math.max(0,meter.current))
                restoreMode: Binding.RestoreNone
            }
            onDragStarted: meter.held=meter.device
            onMoved: val=>{
                if (panel.interactive && meter.device && (!isDragging || meter.held===meter.device))
                    meter.changed(Math.round(val));
            }
        }
        PluginText {
            Layout.preferredWidth: panel.u(47)
            horizontalAlignment: Text.AlignRight
            text: Math.round(slider.isDragging ? slider.effectiveValue : meter.current)+"%"
            color: panel.m.foreground
        }
    }
    Meter {
        id: level
        objectName: "outputVolume"
        visible: !!device
        device: panel.audio?.sink || null
        current: (panel.audio?.volume || 0)*100
        title: panel.m.tr("volume")
        glyph: panel.audio?.muted ? "󰝟" : "󰕾"
        onPressed: if (panel.interactive && device) panel.audio.toggleMute()
        onChanged: amount=>panel.audio.setVolume(amount/100)
    }
    Meter {
        id: brightness
        objectName: "displayBrightness"
        visible: !!device
        device: panel.light?.available ? panel.light : null
        current: panel.light?.value || 0
        title: panel.m.tr("brightness")
        glyph: "󰃠"
        onChanged: amount=>panel.light.set(Math.max(1,amount))
        onPressed: panel.open("system")
    }
    component Tile: PluginButton {
        property bool highlighted: false
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1
        implicitHeight: panel.u(38)
        horizontalPadding: panel.u(7)
        maxTextWidth: Math.max(1,Math.floor(panel.width/2)-panel.u(51))
        accentColor: highlighted ? panel.m.accent : panel.m.buttonColor
        textColor: highlighted ? panel.api.theme.crust : panel.m.foreground
        acceptedButtons: Qt.LeftButton
        Behavior on accentColor { ColorAnimation { duration: Math.min(150,panel.m.motionMs) } }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: panel.u(7)
        rowSpacing: columnSpacing
        Tile {
            text: panel.m.tr("networkPanel")
            icon: "󰤨"
            highlighted: !!panel.api.network?.connected
            onClicked: panel.open("network")
        }
        Tile {
            text: "Bluetooth"
            icon: "󰂯"
            highlighted: !!panel.api.network?.bluetoothEnabled
            onClicked: panel.open("network","bt")
        }
        Tile {
            text: panel.m.tr("volume")
            icon: "󰓃"
            onClicked: panel.open("volume")
        }
        Tile {
            text: panel.m.tr("powerSaver")
            icon: "󰌪"
            onClicked: panel.open("system")
        }
        Tile {
            text: panel.m.tr("player")
            icon: "󰎆"
            onClicked: panel.open("music")
        }
        Tile {
            text: panel.m.tr("calendar")
            icon: "󰃭"
            onClicked: panel.open("calendar")
        }
        Tile {
            objectName: "dndSwitch"
            visible: !!panel.alerts
            highlighted: !!panel.alerts?.dnd
            text: panel.m.tr("dnd")
            icon: "󰂛"
            onClicked: if (panel.interactive && panel.alerts) panel.alerts.setDnd(!highlighted)
        }
        Tile {
            visible: !!panel.alerts
            text: panel.m.tr("notifications")+" · "+(panel.alerts?.count || 0)
            icon: "󰂚"
            onClicked: panel.open("system")
        }
    }
    Timer { id: disarm; interval: 4000; onTriggered: panel.confirming=false }
    Connections {
        target: panel.alerts
        function onCountChanged() { panel.confirming=false; }
    }
    PluginButton {
        objectName: "clearNotifications"
        Layout.alignment: Qt.AlignRight
        visible: !!panel.alerts?.count
        text: panel.m.tr(panel.confirming ? "clearAlertsConfirm" : "clearAlerts")
        icon: "󰆴"
        maxTextWidth: Math.max(1,panel.width-panel.u(60))
        acceptedButtons: Qt.LeftButton
        accentColor: panel.confirming ? panel.api.theme.red : panel.m.buttonColor
        textColor: panel.confirming ? panel.api.theme.crust : panel.m.foreground
        onClicked: {
            if (!panel.interactive || !panel.alerts?.count) return;
            if (!panel.confirming) { panel.confirming=true; disarm.restart(); return; }
            panel.confirming=false;
            panel.alerts.clear();
        }
    }
}
