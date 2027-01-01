import QtQuick
import QtTest
import "../Studio.js" as Design

TestCase {
    name: "Studio"
    function first(d,playing,files,aiOff) {
        return Design.landing(d,Design.availableTabs(d,{playing,files,aiOff},""),playing);
    }
    function test_oldMonitorSnapshotInheritsSharedChanges() {
        const old=Design.clean({anchor:"bottomLeft",opacity:74,frost:6});
        old.tabs=old.tabs.filter(t=>!["tasks","clipboard","control"].includes(t.key)); // legacy snapshot
        const base=Design.clean({tabs:[{key:"notes",name:"Inbox",icon:"N"},
            {key:"translate",mode:"off"},{key:"calendar",mode:"off"}],
            designed:true,parts:[{key:"date",mode:"always"},{key:"clock",mode:"off"}]});
        const local=Design.screenDesign(base,old);
        compare(local.tabs,base.tabs);
        compare(local.parts,base.parts);
        verify(local.designed);
        compare(local.anchor,"bottomLeft");
        compare(local.opacity,74);
        compare(local.frost,6);
        compare(old.tabs.length,8);
        compare(Design.screenDesign(base,null),base);
    }
    function test_displayChangesByKey() {
        const shared=Design.clean({tabs:[{key:"notes",mode:"off"}],designed:true});
        const local=Design.clean(shared);
        local.tabs[0].mode="auto";
        local.tabs[0].name="Inbox";
        local.parts[0].group="rightPod";
        const diff=JSON.parse(JSON.stringify(Design.screenPatch(shared,local)));
        compare(diff.tabs,[{key:"notes",name:"Inbox",mode:"auto"}]);
        compare(diff.parts,[{key:"clock",group:"rightPod"}]);
        shared.tabs[0].icon="X";
        shared.parts[0].mode="off";
        shared.tabs=Design.move(shared.tabs,0,4);
        shared.parts=Design.move(shared.parts,0,2);
        const actual=Design.screenDesign(shared,diff);
        compare(actual.tabs[4],{key:"notes",name:"Inbox",icon:"X",mode:"auto"});
        compare(actual.parts[2],{key:"clock",group:"rightPod",mode:"off"});
        compare(Design.screenPatch(shared,shared),null);
        compare(Design.screenDesign(shared,null).tabs[4].mode,"off");
    }
    function test_independentOrdersAndProfileRoundTrip() {
        const base=Design.clean({});
        const local=Design.clean({tabs:[{key:"calendar"},{key:"translate",mode:"off"}],
            parts:[{key:"timer",group:"center",mode:"always"}]});
        const delta=Design.screenPatch(base,Design.unpack(Design.pack(local)));
        compare(Design.screenDesign(base,delta),local);
        base.tabs.find(t=>t.key==="calendar").name="Agenda";
        const restored=Design.screenDesign(base,delta);
        compare(restored.tabs[0].name,"Agenda");
        compare(restored.parts[0].key,"timer");
        compare(Design.screenDesign(base,null).tabs[0].key,"player");
    }
    function test_modesAndActiveFallback() {
        const state={playing:true,files:true,live:true,notice:true,clipboard:true,clipboardAccess:true};
        for (const key of Design.tabs) {
            const d=Design.clean({home:key});
            const row=d.tabs.find(t=>t.key===key);
            row.mode="off";
            const rows=Design.availableTabs(d,state,key);
            verify(!rows.some(t=>t.key===key));
            verify(Design.landing(d,rows,true)!==key);
            row.mode="always";
            verify(Design.availableTabs(d,{clipboard:true},"").some(t=>t.key===key));
            row.mode="auto";
            verify(Design.availableTabs(d,state,"").some(t=>t.key===key));
        }
        const d=Design.clean({});
        compare(Design.availableTabs(d,{},"").map(t=>t.key),["chat","timer","translate","notes","calendar","control"]);
        d.tabs.forEach(t=>t.mode="always");
        const limited=Design.availableTabs(d,{aiOff:true,activities:false},"tasks");
        verify(!limited.some(t=>["tasks","chat"].includes(t.key)));
        verify(!Design.tabLabel(d,true,true,true));
        verify(Design.tabLabel(d,true,false,true));
    }
    function test_shellOpacityDoesNotOverwriteLayout() {
        const manual = Design.clean({opacity: 37, frost: 52, bg: "#234567", fg: "#ffffff"});
        const saved = JSON.stringify(manual);
        for (const alpha of [0, 0.1, 0.43, 0.8, 1]) {
            const live = Design.appearance(manual, false, true, alpha);
            compare(live.opacity, 100 * alpha);
            compare(live.frost, 0);
            compare(live.bg, manual.bg);
            compare(Design.appearance(manual, true, true, alpha).opacity, 100 * alpha);
            const colorsOnly = Design.appearance(manual, true, false, alpha);
            compare(colorsOnly.bg, "");
            compare(colorsOnly.opacity, 37);
            compare(colorsOnly.frost, 52);
            compare(Design.appearance(manual, false, false, alpha), manual);
        }
        compare(JSON.stringify(manual), saved);
    }
    function test_manualOpacityRange() {
        for (const percent of [0, 1, 15, 80, 100])
            compare(Design.unpack(Design.pack({opacity: percent})).opacity, percent);
        compare(Design.clean({opacity: -1}).opacity, 0);
        compare(Design.clean({opacity: 105}).opacity, 100);
        compare(Design.clean({}).opacity, 100);
    }
    function test_ai_opt_out_preserves_layout() {
        const d=Design.clean({home:"chat"});
        const before=JSON.stringify(d);
        compare(first(d,false,false,false),"chat");
        verify(first(d,false,false,true)!=="chat");
        compare(JSON.stringify(d),before);
        compare(first(d,false,false,false),"chat");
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
        compare(first(d,true,false),"timer");
        d.tabs[2].mode="off";
        compare(first(d,true,false),"player");
        d.tabs.forEach(t=>t.mode="off");
        compare(first(d,false,true),"settings");
    }
    function test_launcherArguments() {
        compare(Design.argv({kind:"web",target:"file:///tmp/x"}),[]);
        compare(Design.argv({kind:"web",target:"https://example.org"}),["xdg-open","https://example.org"]);
        compare(Design.argv({kind:"app",target:"foo && bar"}),[]);
        compare(Design.argv({kind:"command",target:'["editor","a b"]'}),["editor","a b"]);
        compare(Design.argv({kind:"command",target:'["editor",1]'}),[]);
    }
}
