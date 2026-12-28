import QtQuick
import Quickshell.Io
import "Files.js" as Files

Item {
    id: job
    required property var host
    property string message: ""
    property string payload: ""
    readonly property bool allowed: !!host.plugin && host.plugin.permissions.has("exec")
    readonly property bool busy: worker.running || !!payload
    function create(urls) {
        if (!allowed || busy || !urls.length) return;
        message = "";
        payload = JSON.stringify(urls);
        worker.running = true;
        startup.restart();
    }
    Timer {
        id: startup
        interval: 3000
        onTriggered: if (!worker.running && job.payload) { job.payload = ""; job.message = "zipError"; }
    }
    Process {
        id: worker
        command: ["python3", "-I", "-B", job.host.plugin.path + "/storage.py", "archive", job.host.plugin.dataDir]
        stdinEnabled: true
        stdout: StdioCollector { id: output }
        onStarted: {
            if (!job.allowed) { signal(15); return; }
            write(job.payload + "\n");
            job.payload = "";
        }
        onExited: code => {
            job.payload = "";
            const url = Files.localUrl(output.text.trim());
            job.message = code === 0 && url && job.host.addFiles([url]) ? "zipDone" : "zipError";
            dismiss.restart();
        }
    }
    Timer { id: dismiss; interval: 5200; onTriggered: job.message = "" }
}
