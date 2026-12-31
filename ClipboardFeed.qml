pragma ComponentBehavior: Bound
import QtQuick
import "Clip.js" as Clip

Item {
    id: feed
    required property var api
    required property bool active
    required property int revision
    required property string cacheDir
    required property string query
    required property string imageLabel
    readonly property bool permitted: !!(active && api && !api.shell?.locked &&
        api.permissions.has("clipboard") && api.clipboard && typeof api.clipboard.list==="function")
    readonly property bool actions: permitted && api.permissions.has("exec") && typeof api.exec==="function"
    readonly property var rows: permitted ? Clip.filter(items,query,imageLabel) : []
    readonly property bool ready: actions && !failed && !pending && !refresh.running && !changing
    readonly property int pageSize: 48
    property var items: []
    property int offset: 0
    property int generation: 0
    property int actionSerial: 0
    property bool mounted: false
    property bool pending: false
    property bool more: false
    property bool changing: false
    property bool failed: false
    property bool actionError: false
    property string confirmation: ""
    signal copied()
    visible: false

    Component.onCompleted: { mounted=true; reset(); }
    Component.onDestruction: { mounted=false; ++generation; }
    onPermittedChanged: if (mounted) reset()
    onActionsChanged: {
        confirmation="";
        if (mounted && !actions && changing) reset();
    }
    onQueryChanged: { confirmation=""; scan(); }
    onRevisionChanged: if (mounted && permitted) invalidate()
    Timer { id: refresh; interval: 95; onTriggered: feed.reset() }
    Timer { id: searchDelay; interval: 160; onTriggered: feed.next() }
    Timer { id: cancelConfirmation; interval: 4500; onTriggered: feed.confirmation="" }
    Timer { id: deadline; interval: 6000; onTriggered: feed.failure() }

    function invalidate() {
        ++generation;
        confirmation="";
        searchDelay.stop();
        deadline.stop();
        pending=false;
        // A stale row cannot receive clicks while the native list changes.
        items=[];
        more=false;
        if (!changing) refresh.restart();
    }
    function reset() {
        ++actionSerial;
        refresh.stop();
        searchDelay.stop();
        deadline.stop();
        ++generation;
        confirmation="";
        items=[];
        offset=0;
        more=false;
        pending=failed=changing=actionError=false;
        if (permitted) next();
    }
    function failure() {
        ++generation;
        items=[];
        pending=changing=more=false;
        failed=true;
        confirmation="";
    }
    function scan() {
        searchDelay.stop();
        if (permitted && more && query.trim() && !pending && !changing) searchDelay.restart();
    }
    function next() {
        if (!permitted || !mounted || pending || changing || failed || refresh.running) return;
        pending=true;
        deadline.restart();
        const token=++generation;
        try {
            api.clipboard.list(offset,pageSize, result=>{
                if (!feed || !feed.mounted || !feed.permitted || token!==feed.generation || !feed.pending) return;
                feed.deadlineDone(result);
            });
        } catch (_) { failure(); }
    }
    function deadlineDone(result) {
        deadline.stop();
        if (!Array.isArray(result)) { failure(); return; }
        const seen=new Set(items.map(t=>String(t.id)));
        const page=[];
        for (const item of result) {
            if (!Clip.safe(item) || seen.has(String(item.id))) continue;
            seen.add(String(item.id));
            page.push(item);
        }
        offset+=result.length;
        more=result.length>=pageSize;
        items=items.concat(page);
        pending=false;
        scan();
    }
    function act(op,id) {
        if (!ready || (op==="wipe" ? (!items.length || !!query.trim()) :
                !rows.some(row=>String(row.id)===id))) return;
        const args=Clip.command(op,id,cacheDir);
        if (!args.length) return;
        if (op==="delete" || op==="wipe") {
            const key=op+id;
            if (confirmation!==key) { confirmation=key; cancelConfirmation.restart(); return; }
        }
        confirmation="";
        actionError=false;
        const serial=++actionSerial;
        changing=true;
        searchDelay.stop();
        // A successful mutation may emit a revision before its completion callback.
        function done(code) {
            if (!feed || !feed.mounted || !feed.actions || serial!==feed.actionSerial || !feed.changing) return;
            feed.changing=false;
            if (code===0 && op==="copy") { feed.copied(); return; }
            feed.reset();
            feed.actionError=code!==0;
        }
        try {
            if (!api.exec(args,done,{timeout:5000})) done(-1);
        } catch (_) { done(-1); }
    }
}
