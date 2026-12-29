import QtQuick
import QtTest
import "../Studio.js" as Design

TestCase {
    name: "Studio"
    function test_ai_opt_out_preserves_layout() {
        const d=Design.clean({home:"chat"});
        const before=JSON.stringify(d);
        compare(Design.first(d,false,false,false),"chat");
        verify(Design.first(d,false,false,true)!=="chat");
        compare(JSON.stringify(d),before);
        compare(Design.first(d,false,false,false),"chat");
    }
    function test_legacyPlacementUsesFixedAnchor() {
        const legacy = {anchor:"free", offsetX:799, offsetY:42, moveEnabled:true,
                        customSize:true, compactWidth:326, bg:"#223344"};
        const result = Design.clean(legacy);
        compare(result.anchor, "follow");
        compare(result.compactWidth,326);
        compare(result.bg,legacy.bg);
        for (const key of ["moveEnabled","offsetX","offsetY"]) {
            verify(!(key in result));
            verify(!Design.controls.display.includes(key));
        }
        compare(Design.unpack(Design.pack(legacy)),result);
        compare(Design.enums.anchor,["follow","topLeft","topCenter","topRight","bottomLeft","bottomCenter","bottomRight"]);
        for (const anchor of Design.enums.anchor) compare(Design.clean({anchor:anchor}).anchor,anchor);
    }
    function test_resetEachPageIndependently() {
        const saved = Design.clean({designed:true, home:"notes", labels:"always",
            click:"none", customSize:true, panelHeight:700,
            anchor:"bottomRight", bg:"#112233", customMotion:true, speed:45,
            tabs:[{key:"notes",name:"Home"}], parts:[{key:"timer",mode:"always"}]});
        const untouched = JSON.stringify(saved);
        const base = Design.clean({});
        const fields = [];
        for (const section of Object.keys(Design.controls)) {
            const owned = Design.controls[section].slice();
            if (section === "tabs") owned.push("tabs");
            if (section === "arrange") owned.push("parts");
            const result = Design.resetLayout(saved, section);
            for (const key of Object.keys(base))
                compare(result[key], owned.includes(key) ? base[key] : saved[key], section + "/" + key);
            fields.push(...owned);
        }
        compare(fields.sort(), Object.keys(base).sort());
        compare(Design.resetLayout(saved, "profiles"), base);
        compare(Design.resetLayout(saved, "unknown"), saved);
        compare(JSON.stringify(saved), untouched);
    }
    function test_localResetsKeepContentAndOtherScopes() {
        const data = {clientGrants:{codex:{mode:"ask"}}, clientFolders:{codex:"/example"},
            localLaunchers:[{target:"example"}], studioProfiles:[{name:"Custom"}],
            pinnedFiles:["file:///tmp/example"], saveHistory:true};
        const plugin = {setSetting:(k,v)=>{ data[k] = v; }};
        Design.resetLocal(plugin, "clients");
        compare(data.clientGrants, {});
        compare(data.clientFolders, {});
        compare(data.localLaunchers.length, 1);
        Design.resetLocal(plugin, "shortcuts");
        compare(data.localLaunchers.length, 0);
        compare(data.studioProfiles[0].name, "Custom");
        compare(data.pinnedFiles.length, 1);
        verify(data.saveHistory);
    }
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
