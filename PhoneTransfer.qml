import QtQuick

// All actions route through this owner. A delayed callback must not repopulate
// personal selections after the permissions or the presentation have changed.
QtObject {
    id: owner
    required property var api
    required property var files
    readonly property bool allowed: !!api && !!api.permissions && api.permissions.has("exec") && api.permissions.has("network")
    property var devices: []
    property string target: ""
    property string source: ""
    property string info: ""
    property bool busy: false
    property int requestId: 0
    property bool ready: false
    readonly property bool canSend: allowed && !busy && files.includes(source)
        && devices.some(device => device.id === target)
    onFilesChanged: if (!files.includes(source)) source = ""
    onAllowedChanged: {
        reset();
        if (ready && allowed) refresh();
    }
    Component.onCompleted: { ready = true; if (allowed) refresh(); }
    Component.onDestruction: { ready = false; ++requestId; }
    function reset() {
        ++requestId;
        busy = false;
        devices = [];
        target = "";
        source = "";
        info = "";
    }
    function refresh() {
        if (!allowed || busy) return;
        target = "";
        devices = [];
        invoke(["list"]);
    }
    function send() {
        if (canSend) invoke(["send", target, source]);
    }
    function invoke(args) {
        const id = ++requestId;
        busy = true;
        info = args[0] === "list" ? "checking" : "sending";
        function finish(code, out) {
            if (!owner || id !== owner.requestId || !owner.allowed || !owner.ready || !owner.busy) return;
            owner.busy = false;
            let result;
            try { result = JSON.parse(out); } catch (_) {}
            if (!result || code !== 0 || result.error) {
                owner.info = (code === 127 || code === -1) ? "phonePython" :
                    result && result.error === "connectMissing" ? "connectMissing" : "failedPhone";
            } else if (args[0] === "list") {
                owner.devices = Array.isArray(result.devices) ? result.devices.filter(device =>
                    device && typeof device.id === "string" && !!device.id && typeof device.name === "string") : [];
                // Even a sole phone must be selected explicitly by the user.
                owner.info = owner.devices.length ? "paired" : "pairHint";
            } else {
                owner.info = result.sent === true ? "sentPhone" : "failedPhone";
                if (result.sent === true) owner.source = "";
            }
        }
        if (api.exec(["python3", "-B", api.path + "/devices.py"].concat(args), finish) === false)
            finish(1, "");
    }
}
