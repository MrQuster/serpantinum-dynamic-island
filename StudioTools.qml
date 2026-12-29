pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.sdk
import "Chat.js" as Chat
import "Studio.js" as Design

Loader {
    id: tools
    required property var studio
    readonly property var api: studio.plugin
    readonly property var ai: studio.m.ai
    readonly property var theme: studio.theme
    readonly property var links: studio.m.shortcuts
    readonly property var profiles: api.setting("studioProfiles", []) || []
    function u(n) {
        return studio.u(n);
    }
    function t(k) {
        return studio.t(k);
    }
    function saveLinks(a) {
        api.setSetting("localLaunchers", Design.links(a));
    }
    Connections {
        target: tools.studio
        function onLocalReset(scope) {
            // Clear unfinished confirmations, edits and unsubmitted launcher forms.
            if (tools.studio.section === scope) {
                tools.active = false;
                tools.active = true;
            }
        }
    }
    sourceComponent: studio.section === "clients" ? clients : studio.section === "shortcuts" ? shortcuts : profilesView
    Component {
        id: clients
        ColumnLayout {
            id: permissions
            Component.onCompleted: ++tools.ai.selectors
            Component.onDestruction: if (tools.ai) --tools.ai.selectors
            property string pending: ""
            spacing: tools.u(9)
            PluginText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: tools.t("accessHint")
            }
            PluginText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: tools.theme.subtext0
                text: tools.t("folderHint")
            }
            Repeater {
                model: tools.ai.clients.filter(k=>tools.ai.accessFor(k))
                delegate: Rectangle {
                    id: client
                    required property string modelData
                    readonly property string key: modelData
                    readonly property var modes: ["chat", "ask", "auto", "full"]
                    readonly property string mode: tools.ai.storedMode(key)
                    readonly property bool confirming: permissions.pending === key
                    Layout.fillWidth: true
                    implicitHeight: box.implicitHeight + tools.u(20)
                    radius: tools.u(14)
                    color: confirming ? tools.theme.surface0 : tools.theme.mantle
                    clip: true
                    Behavior on color { ColorAnimation { duration: Math.min(tools.studio.ms,150) } }
                    Behavior on implicitHeight {
                        enabled: tools.studio.ready && tools.studio.ms > 0
                        NumberAnimation { duration: Math.min(210, tools.studio.ms); easing.type: Easing.OutCubic }
                    }
                    enabled: !tools.ai.busy
                    ColumnLayout {
                        id: box
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: tools.u(10)
                        width: parent.width - tools.u(26)
                        spacing: tools.u(6)
                        RowLayout {
                            Layout.fillWidth: true
                            PluginIcon {
                                text: client.mode === "full" ? "󰒃" : "󰚩"
                                color: client.mode === "full" ? tools.theme.red : tools.studio.accent
                            }
                            PluginText {
                                Layout.fillWidth: true
                                text: tools.ai.name(client.key)
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                            PluginDropdown {
                                id: modeBox
                                implicitWidth: tools.u(206)
                                options: client.modes.map(k => tools.t("access_" + k))
                                Binding on currentIndex {
                                    value: client.modes.indexOf(client.mode)
                                }
                                onValueChanged: i => {
                                    const mode = client.modes[i];
                                    permissions.pending = "";
                                    if (mode === "full" && client.mode !== "full") {
                                        currentIndex = client.modes.indexOf(client.mode);
                                        if (tools.ai.allowed)
                                            permissions.pending = client.key;
                                        else
                                            tools.studio.tell(tools.t("needExec"));
                                    } else if (mode !== "full")
                                        tools.ai.setAccess(client.key, mode, "");
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            PluginInput {
                                id: path
                                Layout.fillWidth: true
                                maximumLength: 1024
                                placeholderText: tools.t("folderDefault")
                                property string entry: ""
                                Binding on text {
                                    value: tools.ai.folder(client.key)
                                    when: !path.hasFocus
                                    restoreMode: Binding.RestoreNone
                                }
                                function save(v) {
                                    const p = v.trim();
                                    if (!p || p.startsWith("/") || p.startsWith("~/"))
                                        tools.ai.saveFolder(client.key, p);
                                    else
                                        tools.studio.tell(tools.t("invalidFolder"));
                                }
                                onAccepted: v => save(v)
                                onCleared: {
                                    entry = "";
                                    save("");
                                }
                                onTextEdited: v => entry = v
                                onHasFocusChanged: {
                                    if (hasFocus)
                                        entry = text;
                                    else if (entry !== tools.ai.folder(client.key))
                                        save(entry);
                                }
                            }
                        }
                        PluginText {
                            Layout.fillWidth: true
                            visible: client.confirming
                            wrapMode: Text.Wrap
                            color: tools.theme.red
                            text: tools.ai.name(client.key) + " · " + tools.t("persistWarn")
                        }
                        RowLayout {
                            visible: client.confirming
                            PluginButton {
                                text: tools.t("accessCancel")
                                onClicked: permissions.pending = ""
                            }
                            PluginButton {
                                text: tools.t("persistYes")
                                accentColor: tools.theme.red
                                textColor: tools.theme.crust
                                onClicked: {
                                    if (permissions.pending === client.key)
                                        tools.ai.setAccess(client.key, "full", client.key);
                                    permissions.pending = "";
                                }
                            }
                        }
                    }
                }
            }
            PluginButton {
                text: tools.t("resetGrants")
                enabled: !tools.ai.busy
                onClicked: {
                    permissions.pending = "";
                    tools.ai.resetAccess();
                }
            }
        }
    }
    Component {
        id: shortcuts
        ColumnLayout {
            id: commands
            readonly property var kinds: ["web", "app", "command"]
            readonly property string kind: kinds[typeBox.currentIndex] || "web"
            spacing: tools.u(9)
            PluginText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: tools.t("launcherHint")
            }
            RowLayout {
                PluginDropdown {
                    id: typeBox
                    options: commands.kinds.map(k => tools.t(k))
                    onValueChanged: destination.text = ""
                }
                PluginInput {
                    id: title
                    Layout.fillWidth: true
                    maximumLength: 26
                    placeholderText: tools.t("name")
                }
                PluginInput {
                    id: iconField
                    implicitWidth: tools.u(86)
                    maximumLength: 6
                    placeholderText: Design.icons.shortcuts
                }
            }
            RowLayout {
                PluginInput {
                    id: destination
                    Layout.fillWidth: true
                    maximumLength: 2048
                    placeholderText: commands.kind === "command" ? '["kate","/tmp/example.txt"]' : commands.kind === "web" ? "https://serpantinum.dev" : "kate"
                }
                PluginButton {
                    text: tools.t("addShortcut")
                    enabled: tools.links.length < 12
                    onClicked: {
                        const link = Design.links([
                            {
                                target: destination.text,
                                kind: commands.kind,
                                icon: iconField.text,
                                name: title.text.trim()
                            }
                        ])[0];
                        if (!Design.argv(link).length) {
                            tools.studio.tell(tools.t("invalidEntry"));
                            return;
                        }
                        tools.saveLinks(tools.links.concat([link]));
                        destination.text = "";
                        title.text = "";
                        iconField.text = "";
                    }
                }
            }
            Repeater {
                model: tools.links
                delegate: RowLayout {
                    id: link
                    Layout.fillWidth: true
                    required property var modelData
                    required property int index
                    PluginIcon {
                        text: link.modelData.icon
                    }
                    PluginText {
                        text: link.modelData.name
                        textFormat: Text.PlainText
                    }
                    PluginText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: link.modelData.target
                        textFormat: Text.PlainText
                        color: tools.theme.subtext0
                    }
                    IconAction {
                        plugin: tools.api
                        icon: "󰅃"
                        enabled: link.index > 0
                        label: tools.t("moveUp")
                        onClicked: tools.saveLinks(Design.move(tools.links, link.index, link.index - 1))
                    }
                    IconAction {
                        plugin: tools.api
                        icon: "󰅀"
                        enabled: link.index < tools.links.length - 1
                        label: tools.t("moveDown")
                        onClicked: tools.saveLinks(Design.move(tools.links, link.index, link.index + 1))
                    }
                    IconAction {
                        plugin: tools.api
                        icon: "󰆴"
                        label: tools.t("delete")
                        onClicked: tools.saveLinks(tools.links.filter((v, i) => i !== link.index))
                    }
                }
            }
        }
    }
    Component {
        id: profilesView
        ColumnLayout {
            spacing: tools.u(10)
            Flow {
                Layout.fillWidth: true
                spacing: tools.u(7)
                Repeater {
                    model: ["serpantinum", "minimal", "apple", "gaming"]
                    delegate: PluginButton {
                        required property string modelData
                        text: tools.t(modelData === "minimal" ? "minimalProfile" : modelData)
                        onClicked: tools.studio.updateDraft(Design.preset(modelData))
                    }
                }
            }
            RowLayout {
                PluginInput {
                    id: profileName
                    Layout.fillWidth: true
                    placeholderText: tools.t("name")
                    maximumLength: 32
                }
                PluginButton {
                    text: tools.t("save")
                    enabled: !!profileName.text.trim() && tools.profiles.length < 24 && !tools.profiles.some(p => p.name === profileName.text.trim())
                    onClicked: {
                        tools.api.setSetting("studioProfiles", tools.profiles.concat([
                            {
                                name: profileName.text.trim(),
                                layout: Design.clean(tools.studio.draft)
                            }
                        ]));
                        profileName.text = "";
                    }
                }
            }
            Repeater {
                model: tools.profiles
                delegate: RowLayout {
                    id: saved
                    Layout.fillWidth: true
                    required property int index
                    required property var modelData
                    PluginButton {
                        text: saved.modelData.name
                        // Delegate modelData can turn nested arrays into QML sequences.
                        onClicked: tools.studio.updateDraft(tools.profiles[saved.index].layout)
                    }
                    IconAction {
                        plugin: tools.api
                        icon: "󰆴"
                        label: tools.t("delete")
                        onClicked: tools.api.setSetting("studioProfiles", tools.profiles.filter((v, i) => i !== saved.index))
                    }
                }
            }
            PluginText {
                Layout.fillWidth: true
                text: tools.t("dataHint")
                color: tools.theme.subtext0
                wrapMode: Text.Wrap
            }
            RowLayout {
                PluginButton {
                    text: tools.t("exportJson")
                    onClicked: jsonBox.text = Design.pack(tools.studio.draft)
                }
                PluginButton {
                    text: tools.t("importJson")
                    onClicked: {
                        const next = Design.unpack(jsonBox.text);
                        if (next)
                            tools.studio.updateDraft(next);
                        else
                            tools.studio.tell(tools.t("invalidEntry"));
                    }
                }
            }
            PluginInput {
                id: jsonBox
                Layout.fillWidth: true
                implicitHeight: tools.u(112)
                multiLine: true
                maximumLength: 65536
                placeholderText: "JSON"
            }
        }
    }
}
