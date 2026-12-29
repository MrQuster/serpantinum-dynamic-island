import QtQuick
import QtTest
import "../Players.js" as Players
import "../Chat.js" as Chat
import "../Files.js" as Files
import "../Options.js" as Options
import "../Planner.js" as Planner
import ".." as Plugin

TestCase {
    id: fixture
    name: "DynamicIsland"
    property var settings: ({})
    signal loaded()
    signal unloading()
    signal pageChanged()
    property bool expanded: false
    readonly property var plugin: fixture
    function setting(key, fallback) { return settings[key] === undefined ? fallback : settings[key]; }
    function setSetting(key, value) {
        const next = Object.assign({}, settings);
        next[key] = value;
        settings = next;
    }
    Plugin.Notebook { id: book; host: fixture }

    function test_opacityDefaultsIndependentOfPalette() {
        for (const colors of [true, false]) {
            settings = {followTheme: colors, studioLayout: {opacity: 100}};
            verify(Options.read(plugin, "autoOpacity"));
            setSetting("autoOpacity", false);
            verify(!Options.read(plugin, "autoOpacity"));
            compare(Options.read(plugin, "followTheme"), colors);
        }
        settings = {};
    }

    function test_customization() {
        settings = {motion: "invalid", revealMs: -80, lingerMs: 10000,
                    islandWidth: "250", idleHandle: "false", accent: "unknown"};
        compare(Options.read(fixture, "motion"), "smooth");
        compare(Options.read(fixture, "revealMs"), 0);
        compare(Options.read(fixture, "lingerMs"), 1500);
        compare(Options.read(fixture, "islandWidth"), 324);
        compare(Options.read(fixture, "idleHandle"), true);
        compare(Options.read(fixture, "accent"), "blue");
        for (const page of Options.pages)
            for (const field of page.fields)
                compare(Options.read(null, field.key), field.initial);
    }

    function test_shellDefaultsAndOptIn() {
        settings = {background: "black", language: "../invalid"};
        compare(Options.read(fixture, "background"), "base");
        compare(Options.read(fixture, "language"), "systemLanguage");
        compare(Options.read(fixture, "aiWatch"), false);
        compare(Options.read(fixture, "volumeHud"), false);
        settings = {language: "es"};
        compare(Options.read(fixture, "language"), "es");
        settings = {language: "ua", aiWatch: true, volumeHud: true};
        compare(Options.read(fixture, "language"), "ua");
        compare(Options.read(fixture, "aiWatch"), true);
        compare(Options.read(fixture, "volumeHud"), true);
    }

    function test_playerPriority() {
        const a = {dbusName: "a", isPlaying: true};
        const b = {dbusName: "b", isPlaying: true};
        compare(Players.choose([a, b], "", "b", a), b);
        compare(Players.choose([a, b], "a", "b", a), a);
        b.isPlaying = false;
        compare(Players.choose([a, b], "", "b", b), a);
        compare(Players.choose([a], "b", "b", b), a);
        compare(Players.choose([], "", "b", b), null);
        compare(Players.time(3671), "1:01:11");
        compare(Players.time(-1), "0:00");
    }

    function test_pipewireFilters() {
        const props = {"media.class":"Stream/Output/Audio", "media.role":"Music",
            "media.artist":"Demo", "media.name":"Test", "application.name":"Player"};
        const nodes = [{properties: props}];
        compare(Players.musicStream(nodes).title, "Test");
        for (const role of ["Phone", "Communication", "Notification", "Game"]) {
            props["media.role"] = role;
            compare(Players.musicStream(nodes), null);
        }
        props["media.role"] = "Music";
        props["pulse.corked"] = true;
        compare(Players.musicStream(nodes), null);
    }

    function test_fileNamesAndDuplicates() {
        const one = "file:///tmp/one%20file.txt";
        compare(Files.uniqueUrls([one, "file://localhost/tmp/one file.txt", one]), [one]);
        compare(Files.displayName(Files.localUrl("file:///tmp/%D0%94%23%3F.txt")), "Д#?.txt");
        for (const value of ["file://host/a", "file:///", "file:///a/%00", "file:///a/%2f",
                "file:///a/..", "file:///a/%2E%2E/b", "file:///a?q", "https://example.org", "bad%"])
            compare(Files.localUrl(value), "");
    }

    function test_chatContext() {
        const sent = {role:"user",text:"a"};
        const response = {role:"assistant",text:"reply"};
        const cancelled = {role:"user",text:"cancel"};
        const stopped = {role:"status",text:"stopped"};
        compare(Chat.history([sent,response,cancelled,stopped]), [sent,response]);
        compare(Chat.history([cancelled,response,stopped]), []);
        verify(Chat.modelValid("provider/name:tag"));
        verify(!Chat.modelValid("--arbitrary"));
        compare(Chat.activity({claude:{state:"opened"},codex:{state:"busy"},gemini:{state:"recent"}}, "opencode"),
                ["opencode","codex","gemini"]);
    }

    function test_dates() {
        const leap = Planner.days(2024, 1);
        compare(leap.length, 42);
        compare(leap.filter(day => day.inside).length, 29);
        compare(leap[0].date.getDay(), 1);
        compare(Planner.days(2026, 11)[41].key, "2027-01-10");
        compare(Planner.preview("**A**\n- <img>"), "<b>A</b><br>• &lt;img&gt;");
    }

    function test_notesAndEvents() {
        settings = {};
        loaded();
        book.write("Saved");
        book.create();
        book.write("Second");
        unloading();
        compare(settings.notes, ["Saved", "Second"]);
        verify(!book.addEvent("24:00", "test"));
        verify(!book.addEvent("10:00", "  "));
        verify(book.addEvent("10:00", "test"));
        compare(settings.agenda.length, 1);
        book.removeEvent(settings.agenda[0].id);
        compare(settings.agenda.length, 0);
    }
}
