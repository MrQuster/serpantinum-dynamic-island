import QtQuick
import QtTest
import "../Planner.js" as Planner
import "../Notice.js" as Notice
import "../IndicatorPolicy.js" as Indicator
import ".." as Plugin

TestCase {
    id: fixture
    name: "PersonalPanels"
    property var settings: ({})
    property bool expanded: false
    readonly property var plugin: fixture
    signal loaded()
    signal unloading()
    signal pageChanged()
    function setting(key, fallback) { return settings[key] === undefined ? fallback : settings[key]; }
    function setSetting(key, value) {
        const next = Object.assign({}, settings); next[key] = value; settings = next;
    }
    Plugin.Notebook { id: book; host: fixture }

    function init() {
        settings = { notes: ["First","Second"], agenda: [] };
        loaded();
        book.current = 0;
        book.selected = new Date(2024,1,29,12);
    }
    function test_refreshSmallerSettings() {
        book.current = 1;
        settings = {notes:["Restored"], agenda: []};
        loaded();
        compare(book.current,0);
        compare(book.note,"Restored");
        book.write("Edited"); unloading();
        compare(settings.notes,["Edited"]);
    }
    function test_emptyReload() {
        settings = {}; loaded();
        compare(book.pages,[""]);
        compare(book.current,0);
    }
    function test_sameMillisecondEventIds() {
        // QML JavaScript Date.now() can be replaced in the module's scope
        // only indirectly; many synchronous adds provoke identical millis.
        for (let i=0;i<30;i++) verify(book.addEvent("10:00", "Event "+i));
        const keys=book.events.map(e=>e.id);
        compare(new Set(keys).size,30);
        book.removeEvent(keys[0]);
        compare(book.events.length,29);
    }
    function test_leapYearBoundaries() {
        compare(Planner.days(2000,1).filter(x=>x.inside).length,29);
        compare(Planner.days(2100,1).filter(x=>x.inside).length,28);
        const dec=Planner.days(2026,11);
        compare(dec[41].key,"2027-01-10");
        const jan=Planner.days(2027,0);
        verify(jan[0].key.startsWith("2026-12"));
        compare(Planner.preview("<img src='https://example.invalid'>"),"&lt;img src='https://example.invalid'&gt;");
    }
    function test_legacyDuplicateIds() {
        settings = {notes:["Existing"], agenda:[
            {id:"same",day:"2024-02-29",title:"A",time:""},
            {id:"same",day:"2024-02-29",title:"B",time:""},
            {id:"same-legacy-1",day:"2024-02-29",title:"C",time:""}]};
        loaded();
        compare(book.events.length,3);
        compare(new Set(book.events.map(e=>e.id)).size,3);
        book.removeEvent(book.events[1].id);
        compare(book.events.map(e=>e.title),["A","C"]);
    }
    function test_privateNotificationCapabilities() {
        let called=0;
        const action={identifier:"default",invoke:()=>called++};
        const notification={tracked:true,hasInlineReply:true,sendInlineReply:()=>called++,actions:[action]};
        verify(!Notice.live(false,notification));
        verify(!Notice.replyAllowed(false,notification,{inlineReplySupported:true}));
        verify(!Notice.replyAllowed(true,notification,{}));
        verify(!Notice.replyAllowed(true,notification,{inlineReplySupported:false}));
        verify(Notice.replyAllowed(true,notification,{inlineReplySupported:true}));
        compare(Notice.defaultAction(false,notification),null);
        compare(Notice.defaultAction(true,notification),action);
        notification.lastGeneration=true;
        verify(!Notice.live(true,notification));
        verify(!Notice.replyAllowed(true,notification,{inlineReplySupported:true}));
        notification.lastGeneration=false;
        notification.tracked=false;
        compare(Notice.defaultAction(true,notification),null);
        compare(called,0);
    }
    function test_capsAndVolumeIndicatorPolicy() {
        for (const unknown of [null, undefined, false, "0", 2, -1])
            compare(Indicator.capsState(unknown),-1);
        verify(!Indicator.announceCaps(-1,0,false));
        verify(!Indicator.announceCaps(0,0,false));
        verify(!Indicator.announceCaps(0,1,true));
        verify(Indicator.announceCaps(0,1,false));
        verify(Indicator.announceCaps(1,0,false));
        compare(Indicator.kind(true,"caps","notice","file",false),"volume");
        compare(Indicator.kind(false,"caps","notice","file",false),"lock");
        compare(Indicator.kind(false,"","notice","file",false),"notice");
        compare(Indicator.kind(false,"","","file",false),"download");
        compare(Indicator.kind(true,"caps","notice","file",true),"");
    }
    function test_pageChangePersistence() {
        book.write("Edited first"); book.current=1; pageChanged();
        compare(settings.notes,["Edited first","Second"]);
        book.write("Edited second"); unloading();
        compare(settings.notes,["Edited first","Edited second"]);
    }
}
