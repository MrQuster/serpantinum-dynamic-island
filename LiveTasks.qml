pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "Tasks.js" as Tasks

Item {
    id: live
    required property var host
    readonly property bool active: host.ready && !host.hidden && !host.sessionLocked && host.option("liveActivities")
    readonly property bool executable: active && !!host.plugin && host.plugin.permissions.has("exec")
    readonly property bool input: active && host.option("taskInput")
    readonly property bool builds: executable && host.option("buildWatch")
    readonly property bool transfers: executable && host.option("downloads")
    readonly property string flags: (builds ? "build " : "") + (transfers ? "download " +
        (host.option("downloadNames") ? "names" : "") : "")
    property var samples: []
    property var reports: []
    readonly property var agents: {
        if (!active || host.aiOff || !host.option("aiIndicator")) return [];
        const ai=host.ai, result=[];
        for (const key of ai.activity) {
            if (!ai.installed(key) && !ai.connection(key)) continue;
            result.push({id:"ai-"+key, source:"agent", brand:ai.brand(key), title:ai.name(key,true),
                state:key===ai.requestKey ? "busy" : ai.providers[key]?.state || "recent"});
        }
        if (ai.feedback && !ai.activity.includes(ai.feedbackKey) && ai.feedbackName)
            result.push({id:"ai-"+ai.feedbackKey,source:"agent",brand:ai.feedbackBrand,title:ai.feedbackName,
                state:ai.feedback==="done" ? "complete" : ai.feedback==="handoff" ? "ai_handoff" : "taskError"});
        return result;
    }
    readonly property string priority: host.aiOff && host.option("taskPriority")==="agent" ? "build" : host.option("taskPriority")
    readonly property var rows: active ? Tasks.order(samples.concat(agents,reports),priority) : []
    readonly property var companions: agents.filter(a=>!first || a.id!==first.id).slice(0,2)
    readonly property var first: rows.length ? rows[0] : null
    function label(row) {
        return row.title || host.tr(row.source) + (row.number !== undefined ? " #" + row.number : "");
    }
    function detail(row) {
        if (row.percent >= 0) return host.tr(row.state) + " · " + row.percent + "%";
        if (row.size !== undefined) return host.hud.size(row.size) + " · " +
            (row.speed ? host.hud.size(row.speed)+"/"+host.tr("sec") : host.tr(row.state));
        return host.tr(row.state);
    }
    function receive(source,id,state,done,total) {
        if (!input) return "disabled";
        const now=Date.now(), row=Tasks.event(source,id,state,done,total,now);
        if (!row) return "invalid";
        const next=Tasks.merge(reports,row,now);
        if (!next) return "full";
        reports=next;
        return "ok";
    }
    onInputChanged: if (!input) reports=[]
    Timer {
        interval: 1000
        repeat: true
        running: live.reports.length>0
        onTriggered: {
            const now=Date.now();
            if (live.reports.some(r=>r.expires<=now)) live.reports=live.reports.filter(r=>r.expires>now);
        }
    }
    function restart() {
        worker.active=false;
        samples=[];
        if (flags) worker.active=true;
    }
    onFlagsChanged: { samples=[]; Qt.callLater(restart); }
    Component.onDestruction: worker.active=false
    Loader {
        id: worker
        active: false
        sourceComponent: Item {
            id: instance
            property string args: ""
            Component.onCompleted: { args=live.flags; process.running=!!args; }
            Process {
                id: process
                command: ["python3","-B",live.host.plugin.path+"/tasks.py"].concat(instance.args.trim().split(" "))
                stdout: SplitParser {
                    onRead: line => {
                        if (instance.args!==live.flags) return;
                        try {
                            const data=JSON.parse(line);
                            if (Array.isArray(data)) live.samples=data;
                        } catch (_) {}
                    }
                }
                onExited: if (instance.args===live.flags) live.samples=[]
            }
        }
    }
}
