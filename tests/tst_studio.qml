import QtQuick
import QtTest
import "../Studio.js" as Design

TestCase {
    name: "Studio"
    function test_profilesRoundTrip() {
        for(const key of ["serpantinum","apple","minimal","gaming"]) {
            const p=Design.preset(key);
            compare(Design.unpack(Design.pack(p)),p);
        }
    }
    function test_layoutImportIsDataOnly() {
        const attack={clientGrants:{codex:{mode:"full"}},clientFolders:{gemini:"/tmp"},
            localLaunchers:[{target:"test"}],provider:"opencode",click:"command",bg:"red",
            tabs:[{key:"shortcut",target:"test"},{key:"chat",target:"evil",mode:"off"},{key:"chat"}],
            parts:[{key:"unknown"}],panelWidth:1,speed:999999};
        const d=Design.unpack(JSON.stringify({format:"dynamic-island-style",version:1,layout:attack}));
        compare(d.tabs.length,Design.tabs.length);
        compare(d.tabs[0].mode,"off");
        compare(d.parts.length,Design.parts.length);
        compare(d.panelWidth,396);
        compare(d.speed,650);
        compare(d.click,"default");
        compare(d.bg,"");
        verify(!/clientGrants|command|clientFolders|localLaunchers|target|opencode/.test(Design.pack(d)));
        for(const junk of ["null","{}","bad"," ".repeat(65537),JSON.stringify({version:2,layout:d})])
            compare(Design.unpack(junk),null);
    }
    function test_oldProfileKeepsRemainingWidgetsInOrder() {
        const legacy=["cpu","ram","power","weather","music","date","timer","visualizer","agent","charge","files","clock"];
        const parts=legacy.map(key=>({key:key,mode:"always",group:"rightPod"}));
        const d=Design.unpack(JSON.stringify({format:"dynamic-island-style",version:1,layout:{parts:parts}}));
        compare(d.parts.map(p=>p.key),legacy.slice(4));
        verify(d.parts.every(p=>p.mode==="always" && p.group==="rightPod"));
        compare(Design.preset("gaming").parts.length,8);
    }
    function test_movesAndFallback() {
        const d=Design.clean({home:"timer"});
        const moved=Design.move(d.tabs,0,4);
        compare(d.tabs[0].key,"player");
        compare(moved[4].key,"player");
        compare(Design.first(d,true,false),"timer");
        d.tabs[2].mode="off";
        compare(Design.first(d,true,false),"player");
        d.tabs.forEach(t=>t.mode="off");
        compare(Design.first(d,false,true),"settings");
    }
    function test_launcherArguments() {
        compare(Design.argv({kind:"web",target:"file:///tmp/x"}),[]);
        compare(Design.argv({kind:"web",target:"https://example.org"}),["xdg-open","https://example.org"]);
        compare(Design.argv({kind:"app",target:"foo && bar"}),[]);
        compare(Design.argv({kind:"command",target:'["editor","a b"]'}),["editor","a b"]);
        compare(Design.argv({kind:"command",target:'["editor",1]'}),[]);
    }
}
