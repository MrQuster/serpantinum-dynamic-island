pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import "Chat.js" as Chat

ColumnLayout {
    id: picker
    required property var m
    readonly property var ai: m.ai
    readonly property var api: m.plugin
    property string chosen: ai.provider
    objectName: "providerPicker"
    property bool listing: false
    opacity: providerShift.alpha
    transform: PageSlide {
        id: providerShift
        position: picker.listing ? 1 : 0
        ms: picker.m.motionMs
        distance: picker.u(24)
    }
    readonly property string savedModel: currentModel()
    readonly property var choices: {
        const rows = [{id: "", label: picker.m.tr("autoModel")}];
        if (chosen !== ai.catalogProvider) return rows;
        if (savedModel && chosen !== "antigravity" && !ai.catalog.some(row => row.id === savedModel))
            rows.push({id: savedModel, label: savedModel + " · " + picker.m.tr("modelSaved")});
        return rows.concat(ai.catalog);
    }
    readonly property string hint: {
        if (!listing) return "modelHelp";
        switch (ai.catalogState) {
        case "blocked": return "blockedHint";
        case "missing": return "missingHint";
        case "network": return "networkHint";
        case "agy": return "modelsAgy";
        case "loading": return "modelsLoading";
        case "unavailable": return chosen === "ollama" ? "ai_ollamaOffline" :
            chosen === "antigravity" ? "agyRefresh" : "modelsEmpty";
        case "python": return "ai_python";
        case "aliases": return chosen === "antigravity" ?
            (ai.clientState("antigravity") === "needsAgy" ? "ai_needsAgy" : "handoffHint") : "modelsAliases";
        case "installed": return "ollamaHint";
        default: return chosen === "opencode" ? "modelsRecent" : "modelsCached";
        }
    }
    signal accepted()
    function u(n) { return Math.round(api.s(n)); }
    function currentModel() {
        const models = api.setting("aiModels", {});
        const id = models && models[chosen];
        return typeof id === "string" ? Chat.modelId(chosen, id) : "";
    }
    function browse(key) {
        if (ai.busy) return;
        chosen = key;
        listing = true;
        ai.loadModels(key);
        models.currentIndex = Math.max(0, choices.findIndex(row => row.id === savedModel));
        models.forceActiveFocus();
    }
    function apply(value) {
        if (ai.busy || !choices.some(row => row.id === value)) return;
        const saved = Object.assign({}, api.setting("aiModels", {}));
        if ((saved[chosen] || "") !== value) {
            saved[chosen] = value;
            api.setSetting("aiModels", saved);
        }
        ai.choose(chosen);
        accepted();
    }
    spacing: u(8)
    GridLayout {
        visible: !picker.listing
        columns: 2
        columnSpacing: picker.u(6)
        rowSpacing: picker.u(6)
        Layout.fillWidth: true
        Repeater {
            model: Chat.ids
            delegate: AbstractButton {
                id: clientButton
                required property string modelData
                readonly property bool current: picker.chosen === modelData
                readonly property string activity: picker.ai.clientState(modelData)
                readonly property bool busy: activity === "busy" || activity === "recent"
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: picker.u(50)
                hoverEnabled: true
                padding: picker.u(9)
                Accessible.name: Chat.names[modelData] + " · " + picker.m.tr(activity)
                Accessible.checked: current
                onClicked: picker.browse(modelData)
                background: Rectangle {
                    color: clientButton.current ? picker.m.accent :
                        clientButton.hovered ? picker.api.theme.surface1 : picker.api.theme.surface0
                    radius: picker.u(13)
                }
                contentItem: RowLayout {
                    spacing: picker.u(7)
                    Rectangle {
                        implicitWidth: picker.u(7)
                        implicitHeight: implicitWidth
                        radius: width / 2
                        color: clientButton.current ? picker.api.theme.crust :
                            clientButton.busy ? picker.api.theme.green :
                            clientButton.activity === "missing" ? picker.api.theme.red : picker.api.theme.subtext0
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        PluginText {
                            Layout.fillWidth: true
                            text: Chat.names[clientButton.modelData]
                            color: clientButton.current ? picker.api.theme.crust : picker.api.theme.text
                            font.weight: Font.DemiBold
                            font.pixelSize: picker.u(13)
                            elide: Text.ElideRight
                        }
                        PluginText {
                            Layout.fillWidth: true
                            text: picker.m.tr(clientButton.activity)
                            color: clientButton.current ? picker.api.theme.crust : picker.api.theme.subtext0
                            font.pixelSize: picker.u(11)
                            elide: Text.ElideRight
                        }
                    }
                    PluginIcon {
                        visible: clientButton.current
                        text: "󰄬"
                        color: picker.api.theme.crust
                        font.pixelSize: picker.u(15)
                    }
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
        }
    }
    PluginButton {
        visible: !picker.listing
        objectName: "browseModels"
        Layout.fillWidth: true
        maxTextWidth: Math.max(picker.u(64), width - picker.u(55))
        icon: "󰅂"
        text: picker.m.tr("model") + "  ·  " + (picker.savedModel || picker.m.tr("autoModel"))
        textColor: picker.m.tint
        accentColor: picker.api.theme.surface0
        onClicked: picker.browse(picker.chosen)
    }
    RowLayout {
        visible: picker.listing
        Layout.fillWidth: true
        spacing: picker.u(8)
        IconAction {
            plugin: picker.api
            icon: "󰅁"
            label: picker.m.tr("backSettings")
            onClicked: picker.listing = false
        }
        PluginText {
            Layout.fillWidth: true
            text: Chat.names[picker.chosen] + "  ·  " + picker.m.tr("model")
            textFormat: Text.PlainText
            color: picker.m.foreground
            font.pixelSize: picker.u(13)
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        IconAction {
            plugin: picker.api
            label: picker.m.tr("refresh")
            enabled: picker.ai.allowed && picker.ai.catalogState !== "loading"
            icon: "󰑐"
            onClicked: picker.ai.loadModels(picker.chosen)
        }
    }
    ListView {
        id: models
        objectName: "modelList"
        visible: picker.listing
        Layout.fillWidth: true
        Layout.preferredHeight: picker.u(162)
        clip: true
        model: picker.choices
        spacing: picker.u(3)
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: true
        highlightMoveDuration: 0
        onModelChanged: currentIndex = Math.max(0, picker.choices.findIndex(row => row.id === picker.savedModel))
        function chooseRow(event) {
            event.accepted = true;
            if (!event.isAutoRepeat && currentIndex >= 0 && currentIndex < count)
                picker.apply(picker.choices[currentIndex].id);
        }
        Keys.onReturnPressed: event => chooseRow(event)
        Keys.onEnterPressed: event => chooseRow(event)
        Keys.onEscapePressed: event => { event.accepted = true; picker.listing = false; }
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: AbstractButton {
            id: modelRow
            required property var modelData
            required property int index
            readonly property bool selected: picker.savedModel === modelData.id
            width: Math.max(1, models.width - (models.contentHeight > models.height ? picker.u(10) : 0))
            height: picker.u(30)
            padding: 0
            leftPadding: picker.u(11)
            rightPadding: leftPadding
            hoverEnabled: true
            Accessible.name: modelData.label
            Accessible.checked: selected
            onClicked: picker.apply(modelData.id)
            background: Rectangle {
                radius: picker.u(10)
                color: modelRow.selected ? picker.m.accent :
                    modelRow.hovered || (models.activeFocus && modelRow.ListView.isCurrentItem)
                        ? picker.api.theme.surface1 : picker.api.theme.surface0
            }
            contentItem: RowLayout {
                spacing: picker.u(6)
                PluginText {
                    Layout.fillWidth: true
                    text: modelRow.modelData.label
                    textFormat: Text.PlainText
                    color: modelRow.selected ? picker.api.theme.crust : picker.api.theme.text
                    font.pixelSize: picker.u(12)
                    elide: Text.ElideMiddle
                }
                PluginIcon {
                    visible: modelRow.selected
                    text: "󰄬"
                    font.pixelSize: picker.u(14)
                    color: picker.api.theme.crust
                }
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
    }
    PluginText {
        Layout.fillWidth: true
        Layout.preferredHeight: picker.u(32)
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
        text: picker.m.tr(picker.hint)
        font.pixelSize: picker.u(11)
        color: picker.m.secondary
    }
}
