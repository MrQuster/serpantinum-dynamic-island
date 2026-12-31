import QtQuick
import QtTest
import ".." as Island
import "../Clip.js" as Clip
import "../Studio.js" as Design

TestCase {
    name: "NativeClipboard"
    id: test
    QtObject {
        id: sdk
        property bool locked: false
        property bool readAccess: true
        property bool runAccess: true
        property var shell: sdk
        property var permissions: sdk
        property var clipboard: sdk
        property var requests: []
        property var commands: []
        function has(k) { return k==="clipboard" ? readAccess : k==="exec" && runAccess; }
        function list(offset,limit,callback) { requests.push({offset,limit,callback}); }
        function exec(args,callback,opts) { commands.push({args,callback,opts}); return true; }
    }
    Island.ClipboardFeed {
        id: feed
        api: sdk
        active: false
        revision: 0
        cacheDir: "/test"
        query: ""
        imageLabel: "Image"
    }
    SignalSpy { id: copied; target: feed; signalName: "copied" }
    function entry(id,text) { return {id:String(id),type:"text",content:text || "fixture",pinned:false}; }
    function load() {
        feed.active=true;
        sdk.requests[0].callback([entry(1),entry(2)]);
        verify(feed.ready);
    }
    function init() {
        feed.active=false;
        sdk.readAccess=sdk.runAccess=true;
        sdk.locked=false;
        sdk.clipboard=sdk;
        sdk.requests=[];
        sdk.commands=[];
        feed.query="";
        copied.clear();
    }
    function cleanup() { feed.active=false; }
    function test_disabledOrMissing() {
        ++feed.revision;
        sdk.clipboard=null;
        feed.active=true;
        verify(!feed.permitted);
        sdk.readAccess=false;
        sdk.clipboard=sdk;
        feed.act("copy","1");
        compare(sdk.requests.length,0);
        compare(sdk.commands.length,0);
    }
    function test_emptyAndUnavailable() {
        feed.active=true;
        sdk.requests[0].callback(null);
        verify(feed.failed);
        feed.reset();
        sdk.requests[1].callback([]);
        verify(!feed.failed);
        compare(feed.rows.length,0);
        feed.act("wipe",""); feed.act("wipe","");
        compare(sdk.commands.length,0);
    }
    function test_sensitiveAndUnknown() {
        feed.active=true;
        const blocked=["private","isSensitive","sensitive","secret","password","hidden"].map((k,i)=>{
            const v=entry(i+3); v[k]=true; return v;
        });
        sdk.requests[0].callback(blocked.concat([null,entry(1),entry(1),{id:"2",type:"file",content:"file"}]));
        compare(feed.items.length,1);
        feed.act("pin","3");
        compare(sdk.commands.length,0);
    }
    function test_lockAndRevocation() {
        load();
        sdk.locked=true;
        compare(feed.items.length,0);
        sdk.locked=false;
        sdk.readAccess=false;
        sdk.requests[1].callback([entry(9)]);
        compare(feed.rows.length,0);
        compare(feed.items.length,0);
    }
    function test_readOnly() {
        load();
        sdk.runAccess=false;
        compare(feed.rows.length,2);
        for (const action of ["pin","copy","delete","wipe"]) feed.act(action,"1");
        compare(sdk.commands.length,0);
    }
    function test_syncDropsOldReplies() {
        feed.active=true;
        ++feed.revision;
        ++feed.revision;
        sdk.requests[0].callback([entry(2)]);
        compare(feed.items.length,0);
        tryVerify(()=>sdk.requests.length===2);
        sdk.requests[1].callback([entry(4)]);
        compare(feed.rows[0].id,"4");
        feed.act("delete","4");
        ++feed.revision;
        compare(feed.confirmation,"");
        compare(feed.rows.length,0);
    }
    function test_pagingAndSearch() {
        feed.active=true;
        sdk.requests[0].callback(Array.from({length:48},(_,i)=>entry(i+1)));
        verify(feed.more);
        feed.query="Example";
        tryVerify(()=>sdk.requests.length===2);
        compare(sdk.requests[1].offset,48);
        sdk.requests[1].callback([entry(49,"https://example.org"),entry(50,"example")]);
        compare(feed.rows.length,2);
        compare(feed.rows[0].id,"50");
        feed.query="";
        compare(feed.rows.length,50);
    }
    function test_cacheOnly() {
        const img={type:"image",id:"8",content:"/test/8-0123456789ab.png"};
        compare(Clip.thumbnail(img,"/test"),"file:///test/8-0123456789ab.png");
        for (const bad of ["/home/demo/p.png","https://example.org/a","/test/8-../p","/test/9-0123456789ab.png"]) {
            img.content=bad;
            compare(Clip.thumbnail(img,"/test"),"");
        }
    }
    function test_idOnly() {
        compare(Clip.command("copy","9223372036854775807",""),["serpantinum-core","clipboard","copy","9223372036854775807"]);
        for (const bad of ["-1","0"," 1","1;ls","9223372036854775808",1.2,1e18,null,{}])
            compare(Clip.command("pin",bad,"/test"),[]);
        compare(Clip.command("read","1",""),[]);
    }
    function test_restore() {
        load();
        feed.act("copy","2");
        compare(sdk.commands[0].args,["serpantinum-core","clipboard","copy","2"]);
        ++feed.revision;
        sdk.commands[0].callback(0);
        compare(copied.count,1);
    }
    function test_staleAction() {
        load();
        feed.act("copy","1");
        sdk.runAccess=false;
        sdk.runAccess=true;
        sdk.requests[1].callback([entry(2)]);
        feed.act("pin","2");
        sdk.commands[0].callback(0);
        compare(copied.count,0);
        verify(feed.changing);
        sdk.commands[1].callback(-1);
        verify(feed.actionError);
    }
    function test_confirmation() {
        load();
        feed.act("delete","1"); feed.act("delete","2");
        compare(sdk.commands.length,0);
        feed.act("delete","2");
        compare(sdk.commands[0].args,["serpantinum-core","clipboard","delete","2","--cache-dir","/test"]);
        sdk.commands[0].callback(0);
        sdk.requests[1].callback([entry(1)]);
        feed.query="fixture";
        feed.act("wipe",""); feed.act("wipe","");
        compare(sdk.commands.length,1);
        feed.query="";
        feed.act("wipe","");
        compare(sdk.commands.length,1);
        feed.act("wipe","");
        compare(sdk.commands[1].args,["serpantinum-core","clipboard","wipe","--cache-dir","/test"]);
    }
    function test_modes() {
        const state={clipboard:true,clipboardAccess:false};
        const shown=(mode,active)=>Design.availableTabs(Design.clean({tabs:[{key:"clipboard",mode}]}),state,active)
            .some(t=>t.key==="clipboard");
        verify(!shown("auto",""));
        verify(shown("always",""));
        state.clipboardAccess=true;
        verify(shown("auto",""));
        verify(!shown("off","clipboard"));
        state.clipboard=false;
        verify(!shown("always","clipboard"));
    }
}
