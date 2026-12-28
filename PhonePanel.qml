pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import "Files.js" as Files

ColumnLayout {
    id: phone
    required property var m
    required property int limit
    readonly property var api: m.plugin
    function u(n) { return Math.round(api.s(n)); }
    PhoneTransfer { id: transfer; api: phone.api; files: phone.m.files }
    spacing: u(9)
    RowLayout {
        Layout.fillWidth: true
        PluginText {
            Layout.fillWidth: true
            text: "KDE Connect"
            font.weight: Font.DemiBold
            color: phone.m.foreground
        }
        PluginButton {
            id: refreshDevices
            enabled: transfer.allowed && !transfer.busy
            icon: "󰑐"
            text: phone.m.tr("refresh")
            accentColor: phone.api.theme.surface0
            textColor: phone.api.theme.text
            onClicked: transfer.refresh()
        }
    }
    PluginText {
        visible: !transfer.allowed || !!transfer.info
        Layout.fillWidth: true
        text: !transfer.allowed ? phone.m.tr("phoneOff") : transfer.info ? phone.m.tr(transfer.info) : ""
        color: phone.m.secondary
        font.pixelSize: phone.u(12)
        wrapMode: Text.Wrap
    }
    ListView {
        id: targets
        visible: count > 0
        Layout.fillWidth: true
        clip: true
        spacing: phone.u(6)
        implicitHeight: phone.u(32) * Math.min(2, count) + (count > 1 ? spacing : 0)
        model: transfer.devices
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: PluginButton {
            id: device
            height: phone.u(32)
            required property var modelData
            readonly property bool selected: transfer.target === modelData.id
            enabled: !transfer.busy
            width: targets.width - (targets.count > 2 ? phone.u(9) : 0)
            maxTextWidth: width - phone.u(60)
            text: modelData.name
            icon: selected ? "󰄬" : "󰏲"
            accentColor: selected ? phone.m.accent : phone.api.theme.surface0
            textColor: selected ? phone.api.theme.crust : phone.api.theme.text
            onClicked: transfer.target = modelData.id
        }
    }
    PluginText {
        Layout.fillWidth: true
        text: phone.m.tr(phone.m.files.length ? "personalCopy" : "phoneHint")
        wrapMode: Text.Wrap
        color: phone.m.secondary
        font.pixelSize: phone.u(12)
    }
    ListView {
        id: candidates
        visible: count > 0
        Layout.fillWidth: true
        implicitHeight: Math.min(phone.u(36) * Math.min(4, count), Math.max(phone.u(36), phone.limit - phone.u(230)))
        model: phone.m.files
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: AbstractButton {
            id: phoneFile
            required property string modelData
            readonly property bool selected: transfer.source === modelData
            enabled: !transfer.busy
            hoverEnabled: true
            width: candidates.width - phone.u(9)
            height: phone.u(35)
            text: Files.displayName(modelData)
            onClicked: transfer.source = selected ? "" : modelData
            background: Rectangle {
                radius: phone.u(11)
                color: phoneFile.selected ? phone.m.accent : phoneFile.hovered ? phone.api.theme.surface1 : phone.api.theme.surface0
            }
            contentItem: PluginText {
                text: phoneFile.text
                textFormat: Text.PlainText
                leftPadding: phone.u(10)
                elide: Text.ElideMiddle
                verticalAlignment: Text.AlignVCenter
                color: phoneFile.selected ? phone.api.theme.crust : phone.api.theme.text
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
    }
    PluginButton {
        id: sendFile
        Layout.fillWidth: true
        enabled: transfer.canSend
        icon: "󰒊"
        text: phone.m.tr("sendFile")
        accentColor: enabled ? phone.m.accent : phone.api.theme.surface0
        textColor: enabled ? phone.api.theme.crust : phone.api.theme.subtext0
        onClicked: transfer.send()
    }
}
