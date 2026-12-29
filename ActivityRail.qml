pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.sdk

Row {
    id: rail
    required property var m
    required property var design
    required property string outputName
    required property bool showAgent
    required property bool showTimer
    required property bool showBattery
    function u(n) { return Math.round(m.plugin.s(n)); }
    spacing: u(5)
    component Chip: Rectangle {
        id: chip
        required property string icon
        required property string label
        property string value: ""
        property string page: "timer"
        width: rail.u(value ? (value.includes(":") ? 104 : 78) : 36)
        height: rail.u(34)
        radius: height / 2
        color: Qt.alpha(area.containsMouse ? rail.m.plugin.theme.surface0 : rail.m.background,
                        rail.design.opacity/100)
        Accessible.role: Accessible.Button
        Accessible.name: label + " " + value
        function open() {
            rail.m.panelOutput = rail.outputName;
            if (page === "chat") rail.m.showChat();
            else rail.m.showPage(page);
        }
        Accessible.onPressAction: open()
        Row {
            anchors.centerIn: parent
            spacing: rail.u(5)
            BrandIcon {
                visible: chip.page==="chat"
                brand: rail.m.ai.feedback ? rail.m.ai.feedbackBrand : rail.m.ai.brand(rail.m.ai.primary)
                size: rail.u(17)
                ink: rail.m.foreground
                anchors.verticalCenter: parent.verticalCenter
            }
            PluginIcon { visible: chip.page!=="chat"; text: chip.icon; color: rail.m.accent; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: rail.u(16) }
            PluginText {
                visible: !!chip.value
                text: chip.value
                anchors.verticalCenter: parent.verticalCenter
                color: rail.m.foreground
                font.pixelSize: rail.u(12)
                font.features: { "tnum": 1 }
            }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.open()
        }
    }
    Chip {
        visible: rail.showTimer
        icon: rail.m.clock.finished ? "󰄬" : rail.m.clock.running ? "󰔟" : "󰏤"
        label: rail.m.tr("timer")
        value: visible ? rail.m.clock.label : ""
    }
    Chip {
        visible: rail.showAgent
        icon: rail.m.ai.feedback ? "󰄬" : "󰚩"
        label: rail.m.tr("chat")
        page: "chat"
    }
    Chip {
        visible: rail.showBattery
        icon: "󰋋"
        label: rail.m.tr("headphones")
        value: visible && rail.m.clock.devices.length ? rail.m.clock.devices[0].charge : ""
    }
}
