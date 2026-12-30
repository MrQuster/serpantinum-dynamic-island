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
        function add(key,state,session,thread) {
            const local = !!thread;
            const old = local && live.visited.find(r=>r.thread===thread);
            const suffix = session ? "-" + session : local ? "-local-"+thread : "";
            result.push({id:"ai-"+key+suffix, source:"agent", client:key,
                brand:old?.brand || ai.brand(key), title:old?.title || ai.name(key,true) + (session ? " · " + session.slice(-6) : ""),
                state, session, thread, original:old?.original || thread});
        }
        for (const key of ai.activity) {
            if (!ai.installed(key) && !ai.connection(key)) continue;
            if (key===ai.requestKey) add(key,"busy","",ai.requestThread);
            const sessions = ai.watching && ai.providers[key]?.sessions || [];
            if (sessions.length) {
                const state=ai.providers[key].activity || ai.providers[key].state;
                for (const session of sessions) add(key,state,session,"");
            } else if (key!==ai.requestKey) add(key,ai.workState(key),"","");
        }
        if (ai.feedback && ai.feedbackThread && !ai.requestKey)
            add(ai.feedbackKey,ai.feedback==="done" ? "complete" :
                ai.feedback==="handoff" ? "ai_handoff" : "taskError","",ai.feedbackThread);
        return result;
    }
    // Recently opened links belong to Tasks only. Never pin a completed task
    // to the compact island. Do not cache external transcript text.
    property var savedLinks: []
    readonly property var visited: linksAllowed ? savedLinks : []
    readonly property bool linksAllowed: active && host.ai.allowed && host.option("aiIndicator")
    readonly property var panelRows: rows.concat(visited.filter(v=>!rows.some(r=>r.id===v.id)))
    function remember(row) {
        if (!linksAllowed || (!row.session && !row.thread)) return;
        const copy = Object.assign({},row,{state:"recent"});
        const next = [copy].concat(visited.filter(r=>r.id!==row.id));
        // Protect a pending local response from eviction.
        const drop = next.length>8 ? next.splice(next[8].thread===host.ai.requestThread && host.ai.busy ? 7 : 8,1) : [];
        savedLinks = next;
        for (const link of drop) host.ai.dropArchive(link.thread);
    }
    function detachChat() {
        const ai=host.ai;
        if (ai.rows.length || ai.draft || ai.current) {
            remember({source:"agent",id:"ai-"+ai.provider+"-local-"+ai.thread,client:ai.provider,
                brand:ai.brand(ai.provider),title:ai.name(ai.provider,true),thread:ai.thread,original:ai.thread});
            ai.freshChat();
        }
    }
    function restoreChat(row) {
        if (!row.thread || row.original!==host.ai.thread) return false;
        if (row.thread!==row.original) {
            detachChat();
            host.ai.moveThread(row.thread,row.original);
        }
        return true;
    }
    // Keep local drafts across a screen lock; revoke all external links.
    onLinksAllowedChanged: if (!linksAllowed) savedLinks=savedLinks.filter(r=>!!r.thread)
    Connections {
        target: live.host.ai
        function onWatchingChanged() {
            if (!live.host.ai.watching) live.savedLinks=live.savedLinks.filter(r=>!r.session);
        }
        function onThreadMoved(before,after) {
            live.savedLinks=live.savedLinks.filter(r=>after || r.thread!==before).map(
                r=>r.thread===before ? Object.assign({},r,{thread:after,id:"ai-"+r.client+"-local-"+after}) : r);
        }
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
