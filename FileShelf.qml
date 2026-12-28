pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import "Files.js" as Files

ColumnLayout {
    id: shelf
    required property var plugin
    required property var m
    required property bool receiving
    property int rowLimit: m.option("maxRows")
    function u(n) { return Math.round(plugin.s(n)); }
    spacing: u(5)

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: shelf.u(43)
        visible: !shelf.m.files.length
        radius: shelf.u(14)
        color: shelf.receiving ? shelf.m.accent : shelf.plugin.theme.surface0
        Behavior on color { ColorAnimation { duration: Math.round(shelf.m.motionMs * 0.6) } }
        Row {
            anchors.centerIn: parent
            spacing: shelf.u(8)
            PluginIcon {
                text: "󰇚"
                anchors.verticalCenter: parent.verticalCenter
                color: shelf.receiving ? shelf.plugin.theme.crust : shelf.m.accent
            }
            PluginText {
                anchors.verticalCenter: parent.verticalCenter
                text: shelf.plugin.t(shelf.receiving ? "drop" : "addFiles")
                color: shelf.receiving ? shelf.plugin.theme.crust : shelf.plugin.theme.text
                font.pixelSize: shelf.u(12)
                font.weight: Font.DemiBold
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: shelf.m.files.length > 0
        implicitHeight: shelf.u(27)
        PluginText {
            Layout.fillWidth: true
            leftPadding: shelf.u(6)
            elide: Text.ElideRight
            text: shelf.receiving ? shelf.plugin.t("drop") : shelf.plugin.t("files") + "  ·  " + shelf.m.files.length + "    " +
                shelf.plugin.t(shelf.m.moveFiles ? "moveLabel" : "copyLabel")
            color: shelf.receiving ? shelf.m.tint : shelf.m.moveFiles ? shelf.plugin.theme.peach : shelf.m.secondary
            font.pixelSize: shelf.u(12)
            font.weight: Font.DemiBold
        }
        DragSource {
            id: dragAll
            visible: shelf.m.files.length > 1 && !shelf.receiving
            manager: shelf.m
            urls: shelf.m.files
            implicitWidth: batchLabel.implicitWidth + shelf.u(22)
            implicitHeight: shelf.u(27)
            Accessible.name: shelf.plugin.t("dragAll")
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: dragAll.hovered ? shelf.plugin.theme.surface1 : shelf.plugin.theme.surface0
            }
            Row {
                id: batchLabel
                anchors.centerIn: parent
                spacing: shelf.u(4)
                PluginIcon { text: "󰍜"; font.pixelSize: shelf.u(13); anchors.verticalCenter: parent.verticalCenter }
                PluginText {
                    text: shelf.plugin.t("dragAll")
                    font.pixelSize: shelf.u(11)
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    ListView {
        id: fileList
        Layout.fillWidth: true
        implicitHeight: Math.min(shelf.rowLimit, count) * shelf.u(44)
        visible: count > 0
        model: shelf.m.files
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // Mouse motion belongs to the native file drag. Scrolling is by wheel or scrollbar.
        Component.onCompleted: {
            if ("acceptedButtons" in fileList) fileList["acceptedButtons"] = Qt.NoButton;
            else interactive = false;
        }
        ScrollBar.vertical: ScrollBar { policy: fileList.count > shelf.rowLimit ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff }
        delegate: Item {
            id: fileRow
            required property string modelData
            readonly property bool pinned: shelf.m.pins.includes(modelData)
            width: fileList.width - (fileList.count > shelf.rowLimit ? shelf.u(9) : 0)
            height: shelf.u(44)
            Rectangle {
                anchors.fill: parent
                anchors.bottomMargin: shelf.u(4)
                radius: shelf.u(12)
                color: fileDrag.hovered ? shelf.plugin.theme.surface1 : shelf.plugin.theme.surface0
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: shelf.u(10)
                    anchors.rightMargin: shelf.u(5)
                    spacing: shelf.u(3)
                    DragSource {
                        id: fileDrag
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        urls: [fileRow.modelData]
                        manager: shelf.m
                        Accessible.name: shelf.plugin.t("dragOne") + " " + fileName.text
                        RowLayout {
                            anchors.fill: parent
                            spacing: shelf.u(7)
                            PluginIcon {
                                visible: shelf.m.option("showFileIcon")
                                text: Files.fileIcon(fileRow.modelData)
                                color: shelf.m.accent
                                font.pixelSize: shelf.u(19)
                            }
                            PluginText {
                                id: fileName
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                                text: Files.displayName(fileRow.modelData)
                                elide: Text.ElideMiddle
                                font.pixelSize: shelf.u(12)
                            }
                        }
                    }
                    IconAction {
                        id: pinButton
                        plugin: shelf.plugin
                        label: shelf.plugin.t(fileRow.pinned ? "unpin" : "pin")
                        size: shelf.u(28)
                        icon: fileRow.pinned ? "󰐃" : "󰐄"
                        textColor: fileRow.pinned ? shelf.m.accent : shelf.plugin.theme.subtext0
                        onClicked: shelf.m.pin(fileRow.modelData)
                    }
                    IconAction {
                        id: removeButton
                        plugin: shelf.plugin
                        label: shelf.plugin.t("remove")
                        size: shelf.u(28)
                        icon: "󰅖"
                        onClicked: shelf.m.removeFile(fileRow.modelData)
                    }
                }
            }
        }
    }
}
