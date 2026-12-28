import QtQuick
import QtTest
import "../NativeNotes.js" as Notes

TestCase {
    name: "NativeNotes"
    readonly property double now: 1750000000000

    function rows() {
        return [
            {id: "a", title: "Поездка", content: "Билеты", pinned: false},
            {id: "b", title: "Поездка на озеро", content: "Палатка", pinned: true,
             createdAt: now - 1000, extra: {color: "mint", tags: [1, 2]}},
            {id: "c", title: "Список", content: "Поездка", pinned: false},
            {id: "d", title: "ПОЕЗДКА в горы", content: "", pinned: true}
        ];
    }

    function ids(items) {
        return items.map(item => item.id).join(",");
    }

    function draft() {
        return {title: "Планы", content: "Озеро\nГоры", pinned: false};
    }

    function test_parse_round_trip() {
        const data = rows();
        compare(Notes.parse(JSON.stringify(data)), data);
        compare(Notes.parse("[]"), []);
    }

    function test_parse_invalid_data() {
        const a = rows()[0];
        return [
            {tag: "broken JSON", raw: "[{"},
            {tag: "object", raw: "{}"},
            {tag: "null note", raw: "[null]"},
            {tag: "duplicate id", raw: JSON.stringify([a, a])},
            {tag: "missing id", raw: JSON.stringify([draft()])},
            {tag: "empty id", raw: JSON.stringify([Object.assign({}, a, {id: ""})])},
            {tag: "numeric title", raw: JSON.stringify([Object.assign({}, a, {title: 1})])},
            {tag: "null content", raw: JSON.stringify([Object.assign({}, a, {content: null})])},
            {tag: "missing title", raw: JSON.stringify([{id: "x", content: ""}])},
            {tag: "missing content", raw: JSON.stringify([{id: "x", title: ""}])}
        ];
    }

    function test_parse_invalid(data) {
        compare(Notes.parse(data.raw), null);
    }

    function test_filter_pins_first_stable_title_only() {
        const data = rows();
        const all = Notes.filtered(data, "");
        verify(all !== data);
        compare(ids(all), "b,d,a,c");
        compare(ids(Notes.filtered(data, "пОеЗдКа")), "b,d,a");
        compare(ids(Notes.filtered(data, "палатка")), "");
        compare(data, rows());
    }

    function test_change_preserves_external_fields_and_other_edits() {
        const original = rows()[1];
        const current = rows();
        current[1].extra.color = "coral";
        current[2].content = "Новый пункт";
        const before = JSON.stringify(current);
        const edit = draft();
        const next = Notes.change(current, original, edit, now);
        verify(next !== null && next !== current);
        compare(ids(next), "a,b,c,d");
        for (const index of [0, 2, 3])
            compare(next[index], current[index]);
        compare(next[1].createdAt, original.createdAt);
        compare(next[1].extra, current[1].extra);
        compare(next[1].title, edit.title);
        compare(next[1].content, edit.content);
        compare(next[1].pinned, edit.pinned);
        compare(JSON.stringify(current), before);
        compare(original, rows()[1]);
        compare(edit, draft());
    }

    function test_change_conflict_data() {
        return ["missing", "title", "content", "pinned"].map(field => ({tag: field, field: field}));
    }

    function test_change_conflict(data) {
        const original = rows()[1];
        const current = rows();
        if (data.field === "missing")
            current.splice(1, 1);
        else
            current[1][data.field] = data.field === "pinned" ? false : "Другая правка";
        const before = JSON.stringify(current);
        compare(Notes.change(current, original, draft(), now), null);
        compare(Notes.change(current, original, null, now), null);
        compare(JSON.stringify(current), before);
    }

    function test_insert_unique_even_at_same_time() {
        const current = rows();
        const first = Notes.change(current, null, draft(), now);
        const next = Notes.change(first, null, draft(), now);
        compare(next.length, 6);
        verify(next[0].id !== undefined && next[0].id !== null && String(next[0].id) !== "");
        verify(next[0].id !== first[0].id);
        compare(next[0].title, draft().title);
        compare(next[0].content, draft().content);
        compare(next[0].pinned, false);
        compare(next.slice(1), first);
        compare(first.slice(1), current);
        compare(current, rows());
        compare(Notes.parse(JSON.stringify(next)), next);
    }

    function test_delete_by_id_after_reorder() {
        const current = rows().reverse();
        const next = Notes.change(current, rows()[1], null, now);
        compare(ids(next), "d,c,a");
        compare(current, rows().reverse());
    }

    function test_skip_plugin_tabs() {
        const group = {children: []};
        const plugin = {stateLoaded: true, notesList: [], saveNotes: function() {},
                        parent: {isPluginTab: true, parent: group}};
        const panel = {tabModules: [{id: "notes", tabId: "custom"}], activeIndex: 0,
                       activeModuleItem: function() { return plugin; }};
        compare(Notes.panels([panel]).length, 0);
        const nativeTab = {stateLoaded: true, notesList: [], saveNotes: function() {}};
        group.children = [{isPluginTab: false, source: "file:///shell/actions/Notes.qml", item: nativeTab}];
        const views = Notes.panels([panel]);
        compare(views.length, 1);
        verify(views[0] === nativeTab);
    }
}
