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
    property int stage: 0 // clients, models, services, credential editor
    property var service: ({})
    property bool deleting: false
    readonly property bool editing: stage === 3
    readonly property bool listing: stage === 1
    readonly property bool remote: !!ai.connection(chosen)
    readonly property bool existing: Chat.isApi(service.id || "")
    readonly property bool supported: ai.selectable.includes(chosen)
    readonly property string savedModel: Chat.modelId(chosen, (api.setting("aiModels", {}) || {})[chosen] || "")
    readonly property var choices: {
        const result = remote ? [] : [{id:"", label:m.tr("autoModel")}];
        if (chosen !== ai.catalogProvider) return result;
        if (savedModel && chosen !== "antigravity" && !ai.catalog.some(row => row.id === savedModel))
            result.push({id:savedModel, label:savedModel + " · " + m.tr("modelSaved")});
        return result.concat(ai.catalog);
    }
    readonly property var rows: {
        let items;
        if (listing) items = choices;
        else if (stage === 2) items = ai.services.map(s=>({id:s.id, label:s.base ? s.name : m.tr("customApi")+" · "+s.protocol, service:s}));
        else items = ai.connections.map(c=>c.id).concat(ai.clients).map(k=>({
            id:k, label:ai.name(k), info:ai.connection(k) ? ai.connection(k).base : m.tr(ai.clientState(k)), config:ai.connection(k)
        }));
        const q = search.text.trim().toLowerCase();
        return q ? items.filter(r=>(r.label+" "+r.id).toLowerCase().includes(q)) : items;
    }
    readonly property string hint: {
        if (!ai.allowed) return "blockedHint";
        if (ai.managementError) return ai.managementError;
        if (editing) return "keyInfo";
        if (stage===2) return "apiAccess";
        if (!listing) return ai.monitorError ? "ai_python" : "modelHelp";
        if (ai.catalogState==="loading") return "modelsLoading";
        if (ai.catalogState==="network") return "networkHint";
        if (ai.catalogState==="python") return "ai_python";
        if (!supported) return "noChat";
        if (ai.catalogState==="unavailable")
            return remote ? "apiStatus" : chosen==="ollama" ? "ai_ollamaOffline" : chosen==="antigravity" ? "agyRefresh" : "modelsEmpty";
        if (ai.catalogState==="aliases") return chosen==="antigravity" ? "handoffHint" : "modelsAliases";
        if (ai.catalogState==="installed") return "ollamaHint";
        if (ai.catalogState==="live" || ai.catalogState==="agy") return "modelsLive";
        return chosen==="opencode" ? "modelsRecent" : "modelsCached";
    }
    signal accepted()
    function u(n) { return Math.round(api.s(n)); }
    function change(next) {
        search.text = "";
        password.clear();
        deleting = false;
        ai.managementError = "";
        stage = next;
        if (!listing) ai.clearModels();
        models.positionViewAtBeginning();
    }
    function browse(key) {
        if (ai.busy) return;
        chosen = key;
        change(1);
        ai.loadModels(key);
        models.forceActiveFocus();
    }
    function apply(value, manual) {
        if (ai.busy || !supported || (manual ? !remote || !value || !Chat.modelValid(value) :
                !choices.some(row => row.id === value))) return;
        const saved = Object.assign({}, api.setting("aiModels", {}));
        if ((saved[chosen] || "") !== value) {
            saved[chosen] = value;
            api.setSetting("aiModels", saved);
        }
        ai.choose(chosen);
        accepted();
    }
    function edit(cfg) {
        service = cfg;
        address.text = cfg.base || "";
        change(3);
    }
    function commit() {
        const cfg = existing ? service : {service:service.id, base:address.text.trim()};
        if (ai.manage(existing ? "rotate" : "save",cfg,password.text)) password.clear();
    }
    function activate(row) {
        if (!row) return;
        if (listing) apply(row.id);
        else if (stage===2) edit(row.service);
        else if (ai.selectable.includes(row.id) || ai.providers[row.id]?.catalog) browse(row.id);
    }
    Connections {
        target: picker.ai
        function onManaged(op,key) { if (op!=="models") picker.change(0); }
    }
    Component.onCompleted: ai.managementError = ""
    Component.onDestruction: if (ai && ai.managementOp==="models") ai.clearModels()
    opacity: shift.alpha
    transform: PageSlide { id: shift; position: picker.stage; ms: picker.m.motionMs; distance: picker.u(22) }
    spacing: u(6)
    RowLayout {
        Layout.fillWidth: true
        IconAction {
            visible: picker.stage !== 0
            enabled: !picker.editing || !picker.ai.managing
            plugin: picker.api
            icon: "󰅁"
            label: picker.m.tr("backSettings")
            onClicked: picker.change(picker.editing && !picker.existing ? 2 : 0)
        }
        BrandIcon {
            visible: picker.editing || picker.listing
            brand: picker.editing ? picker.service.service || picker.service.id || "" : picker.ai.brand(picker.chosen)
            size: picker.u(18)
            ink: picker.api.theme.text
        }
        PluginText {
            visible: picker.editing
            Layout.fillWidth: true
            text: picker.service.base ? picker.service.name : picker.m.tr("customApi")+" · "+(picker.service.protocol||"")
            color: picker.m.foreground
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
        }
        PluginInput {
            id: search
            objectName: "clientSearch"
            visible: !picker.editing
            Layout.fillWidth: true
            Layout.minimumWidth: 1
            placeholderText: picker.listing ? picker.ai.name(picker.chosen) + " · " + picker.m.tr(picker.remote ? "apiModel" : "model")
                : picker.m.tr(picker.stage === 2 ? "connections" : "searchAI")
            maximumLength: 128
            onAccepted: if (picker.rows.length===1) picker.activate(picker.rows[0])
            onTextChanged: if (models) { ease.stop(); models.positionViewAtBeginning(); }
        }
        IconAction {
            plugin: picker.api
            visible: picker.listing && picker.remote
            label: picker.m.tr("manualModel")
            icon: "󰄬"
            enabled: !!search.text.trim() && Chat.modelValid(search.text.trim())
            onClicked: picker.apply(search.text.trim(),true)
        }
        IconAction {
            plugin: picker.api
            visible: picker.stage===0 || picker.listing
            label: picker.m.tr(picker.listing && picker.remote ? "apiCheck" : "refresh")
            enabled: picker.ai.allowed && !picker.ai.managing && picker.ai.catalogState!=="loading" && (picker.listing || !picker.ai.watching)
            icon: "󰑐"
            onClicked: picker.listing ? picker.ai.loadModels(picker.chosen,true) : picker.ai.checkInstalled()
        }
        IconAction {
            plugin: picker.api
            visible: picker.stage===0
            enabled: picker.ai.services.length>0 && picker.ai.allowed
            label: picker.m.tr("newConnection")
            icon: "󰐕"
            onClicked: picker.change(2)
        }
    }
    ListView {
        id: models
        objectName: "modelList"
        visible: !picker.editing
        Layout.fillWidth: true
        Layout.preferredHeight: picker.u(184)
        clip: true
        model: picker.rows
        spacing: picker.u(4)
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: true
        highlightMoveDuration: 0
        Keys.onReturnPressed: event => { event.accepted=true; if (!event.isAutoRepeat) picker.activate(picker.rows[currentIndex]); }
        Keys.onEnterPressed: event => { event.accepted=true; if (!event.isAutoRepeat) picker.activate(picker.rows[currentIndex]); }
        Keys.onEscapePressed: event => { event.accepted=true; picker.change(0); }
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        NumberAnimation { id: ease; target: models; property: "contentY"; easing.type: Easing.OutCubic }
        function scroll(pixels, angle) {
            const start = ease.running && !pixels ? ease.to : contentY;
            ease.stop();
            const dest = Math.max(originY,Math.min(originY+contentHeight-height,start-(pixels || angle*picker.u(70)/120)));
            if (pixels || !picker.m.motionMs) { contentY=dest; return; }
            ease.from=contentY;
            ease.to=dest;
            ease.duration=Math.min(165,picker.m.motionMs);
            ease.start();
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => { event.accepted=true; models.scroll(event.pixelDelta.y,event.angleDelta.y); }
        }
        onMovementStarted: ease.stop()
        onModelChanged: {
            ease.stop();
            currentIndex = picker.listing ? Math.max(0,picker.rows.findIndex(r=>r.id===picker.savedModel)) : 0;
        }
        PluginText {
            anchors.centerIn: parent
            visible: !models.count
            text: picker.m.tr(picker.ai.catalogState==="loading" ? "modelsLoading" : search.text ? "noMatches"
                : picker.listing ? (picker.remote ? "manualModel" : "modelsEmpty") : picker.ai.scanned ? "noClients" : "checking")
            color: picker.m.secondary
        }
        delegate: RowLayout {
            id: row
            required property var modelData
            required property int index
            readonly property bool selected: picker.stage!==2 && (picker.listing ? picker.savedModel : picker.chosen)===modelData.id
            width: Math.max(1, models.width - (models.contentHeight>models.height ? picker.u(10) : 0))
            height: picker.u(picker.stage===0 ? 40 : 32)
            AbstractButton {
                id: button
                Layout.fillWidth: true
                Layout.fillHeight: true
                horizontalPadding: picker.u(10)
                hoverEnabled: true
                enabled: picker.stage===2 || (picker.listing ? picker.supported :
                    picker.ai.selectable.includes(row.modelData.id) || !!picker.ai.providers[row.modelData.id]?.catalog)
                Accessible.name: row.modelData.label
                Accessible.checked: row.selected
                onClicked: picker.activate(row.modelData)
                background: Rectangle {
                    radius: picker.api.theme.borderRadius
                    color: row.selected && button.enabled ? picker.m.accent :
                        button.hovered || (models.activeFocus && row.ListView.isCurrentItem) ? picker.api.theme.surface1 : picker.api.theme.surface0
                    Behavior on color { ColorAnimation { duration: Math.min(110,picker.m.motionMs) } }
                }
                contentItem: RowLayout {
                    spacing: picker.u(9)
                    BrandIcon {
                        visible: !picker.listing
                        brand: picker.listing ? "" : row.modelData.service ? row.modelData.id : picker.ai.brand(row.modelData.id)
                        ink: row.selected && button.enabled ? picker.api.theme.crust : picker.api.theme.text
                        size: picker.u(18)
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                    PluginText {
                        Layout.fillWidth: true
                        text: row.modelData.label
                        textFormat: Text.PlainText
                        color: row.selected && button.enabled ? picker.api.theme.crust : picker.api.theme.text
                        font.pixelSize: picker.u(12)
                        elide: Text.ElideMiddle
                    }
                    PluginText {
                        visible: !!text
                        Layout.fillWidth: true
                        text: row.modelData.info || ""
                        textFormat: Text.PlainText
                        color: row.selected && button.enabled ? picker.api.theme.crust : picker.api.theme.subtext0
                        font.pixelSize: picker.u(11)
                        elide: Text.ElideRight
                    }
                    }
                }
            }
            IconAction {
                visible: !!row.modelData.config
                plugin: picker.api
                icon: "󰒓"
                label: picker.m.tr("connections")
                onClicked: picker.edit(row.modelData.config)
            }
        }
    }
    ColumnLayout {
        visible: picker.editing
        Layout.fillWidth: true
        PluginInput {
            id: address
            enabled: !picker.service.base
            Layout.fillWidth: true
            placeholderText: picker.m.tr("apiBase")
            maximumLength: 400
        }
        TextField {
            id: password
            objectName: "connectionSecret"
            Layout.fillWidth: true
            implicitHeight: picker.u(34)
            maximumLength: 4096
            placeholderText: picker.m.tr(picker.existing ? "changeKey" :
                !picker.service.base || picker.service.base.startsWith("http:") ? "keyLocal" : "apiKey")
            echoMode: TextInput.Password
            passwordMaskDelay: 0
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhHiddenText | Qt.ImhNoPredictiveText
            color: picker.m.foreground
            placeholderTextColor: picker.m.secondary
            font.family: picker.api.theme.fontFamily
            font.pixelSize: picker.u(12)
            background: Rectangle { color: picker.api.theme.surface0; radius: picker.api.theme.borderRadius }
        }
        RowLayout {
            Layout.fillWidth: true
            PluginButton {
                visible: picker.existing
                enabled: !picker.ai.managing
                text: picker.m.tr(picker.deleting ? "deleteConnection" : "delete")
                accentColor: picker.api.theme.surface0
                textColor: picker.api.theme.red
                onClicked: {
                    if (picker.deleting) picker.ai.manage("delete",picker.service,"");
                    else picker.deleting = true;
                }
            }
            PluginButton {
                Layout.fillWidth: true
                enabled: !picker.ai.managing && !!address.text.trim() && (!!password.length ||
                    !picker.existing && (!picker.service.base || picker.service.base.startsWith("http:")))
                text: picker.m.tr("save")
                accentColor: enabled ? picker.m.accent : picker.api.theme.surface0
                textColor: enabled ? picker.api.theme.crust : picker.m.secondary
                onClicked: picker.commit()
            }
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
