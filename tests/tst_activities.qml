import QtQuick
import QtTest
import "../Chat.js" as Chat
import "../Activity.js" as Activity
import "../Files.js" as Files
import ".." as Plugin

TestCase {
    id: fixture
    name: "Activities"
    property bool ready: false
    property bool sessionLocked: true
    Plugin.FocusClock { id: clock; host: fixture }

    function test_clock() {
        compare(Activity.time(3601), "1:00:01");
        clock.select("focus");
        compare(clock.label, "25:00");
        clock.toggle();
        clock.tick(clock.started + 1500100);
        verify(clock.finished && !clock.running);
        compare(clock.label, "00:00");
        clock.toggle();
        verify(clock.resting);
        compare(clock.label, "05:00");
        clock.select("stopwatch");
        clock.toggle();
        clock.tick(clock.started + 59700);
        compare(clock.label, "00:59");
        clock.reset();
        verify(!clock.active);
    }

    function test_headphones() {
        const devices = Activity.headphones([
            {icon:"headset", connected:true, name:"Test", batteryAvailable:true, battery:0},
            {icon:"headphones", connected:false}, {icon:"input-mouse", connected:true},
            {icon:"audio-headphones", connected:true, batteryAvailable:true, battery:0.765},
            {icon:"audio-headset", connected:true, batteryAvailable:false}
        ]);
        compare(devices.length, 3);
        compare(devices[0].charge, "0%");
        compare(devices[1].charge, "77%");
        compare(devices[2].charge, "");
    }

    function test_pinsNeverExpire() {
        const items = ["pinned", "old", "fresh"];
        const added = {pinned: 0, old: 0, fresh: 1};
        compare(Files.expired(items, ["pinned"], added, 60000, 1), ["old"]);
        compare(Files.expired(items, [], added, 60000, 0), []);
    }

    function test_history() {
        const pair = [{role:"user", text:"question"}, {role:"assistant", text:"ok"}];
        const rows = pair.concat(pair, [{role:"status", text:"stopped"}, pair[0]]);
        const data = Chat.snapshot({threads: {"codex/":rows, "unknown/":pair},
                                    drafts: {"codex/":"draft", "claude/":"x".repeat(8001)}});
        compare(data.threads["codex/"], pair);
        compare(Object.keys(data.threads), ["codex/"]);
        compare(data.drafts, {"codex/":"draft"});
        compare(Chat.snapshot({}).threads, {});
    }
}
