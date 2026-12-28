import QtQuick
import "Planner.js" as Planner

Item {
    id: store
    required property var host
    property var pages: [""]
    property int current: 0
    readonly property string note: pages[current] || ""
    property var events: []
    property date selected: new Date()
    readonly property string day: Planner.dateKey(selected)
    property string eventDraft: ""
    property string eventTime: ""
    property bool dirty: false
    property int eventSequence: 0
    onCurrentChanged: flush()
    onDayChanged: { eventDraft = ""; eventTime = ""; }
    function load() {
        persist.stop();
        dirty = false;
        const notes = host.plugin.setting("notes", []);
        pages = Array.isArray(notes) && notes.length && notes.every(note => typeof note === "string")
            ? notes.slice() : [""];
        current = Math.max(0, Math.min(current, pages.length - 1));
        events = Planner.sanitizeEvents(host.plugin.setting("agenda", []));
    }
    function flush() {
        if (!dirty || !host.plugin) return;
        persist.stop();
        host.plugin.setSetting("notes", pages);
        dirty = false;
    }
    function write(text) {
        if (note === text) return;
        const next = pages.slice();
        next[current] = text;
        pages = next;
        dirty = true;
        persist.restart();
    }
    function create() {
        pages = pages.concat([""]);
        current = pages.length - 1;
        dirty = true;
        flush();
    }
    function remove() {
        const next = pages.filter((_, i) => i !== current);
        flush();
        pages = next.length ? next : [""];
        current = Math.max(0, current - 1);
        dirty = true;
        flush();
    }
    function saveEvents(next) {
        events = next;
        host.plugin.setSetting("agenda", next);
    }
    function addEvent(time, title) {
        if (!title.trim() || (time && !/^([01]\d|2[0-3]):[0-5]\d$/.test(time))) return false;
        const ids = new Set(events.map(row => row.id));
        let id;
        do { id = String(Date.now()) + "-" + (++eventSequence); } while (ids.has(id));
        saveEvents(events.concat([{id: id, day: day, title: title.trim(), time: time}]));
        eventTime = eventDraft = "";
        return true;
    }
    function removeEvent(key) { saveEvents(events.filter(row => row.id !== key)); }
    Timer { id: persist; interval: 650; onTriggered: store.flush() }
    Connections {
        target: store.host
        function onLoaded() { store.load(); }
        function onUnloading() { store.flush(); }
        function onExpandedChanged() { if (!store.host.expanded) store.flush(); }
        function onPageChanged() { store.flush(); }
    }
}
