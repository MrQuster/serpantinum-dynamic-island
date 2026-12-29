import QtQuick
import QtTest
import "../Tasks.js" as Tasks
import "../Studio.js" as Design
import "../Options.js" as Options

TestCase {
    name: "LiveActivities"
    function test_sourcesAreOptIn() {
        for (const key of ["buildWatch","downloads","aiWatch","taskInput"])
            verify(!Options.read(null,key));
    }
    function test_measuredOnly() {
        compare(Tasks.event("build",1,"running",undefined,undefined,10).percent,-1);
        compare(Tasks.event("build",1,"running",0,100,10).percent,0);
        compare(Tasks.event("download",2,"running",5,7,10).percent,71);
        for (const values of [[1,0],[2,1],[-1,1],[1,null],["1",3],[NaN,1],[0,Infinity]])
            compare(Tasks.event("build",1,"running",values[0],values[1],10),null);
    }
    function test_inputValidation() {
        for (const source of ["agent","codex","unknown","__proto__"])
            compare(Tasks.event(source,1,"start",0,1,0),null);
        for (const status of ["oops","constructor","__proto__"])
            compare(Tasks.event("build",1,status,0,1,0),null);
        compare(Tasks.event("build","private","start",0,1,0),null);
    }
    function test_mergeAndPriority() {
        const a=Tasks.event("build",4,"running",10,20,0);
        const b=Tasks.event("download",4,"running",4,5,0);
        const c=Tasks.event("build",4,"error",10,20,10);
        const active=Tasks.merge([a],b,0);
        compare(Tasks.order(active,"build")[0],a);
        compare(Tasks.order(active,"download")[0],b);
        const updated=Tasks.merge(active,c,10);
        compare(updated.length,2);
        compare(Tasks.order(updated,"download")[0],c);
        compare(Tasks.merge(updated,b,7000).length,1);
        compare(active[0].state,"busy");
        compare(Tasks.event("build",2,"paused",1,2,0).state,"paused");
    }
    function test_legacy() {
        const old={parts:[{key:"clock",mode:"always"}],tabs:[{key:"notes",name:"Local"}],
            opacity:57,frost:11,customSize:true,compactWidth:244,anchor:"bottomRight"};
        const d=Design.clean(old);
        compare(d.opacity,57); compare(d.frost,11);
        compare(d.tabs[0].name,"Local"); compare(d.parts[0].mode,"always");
        compare(d.compactPadding,9); compare(d.panelPadding,14);
        compare(d.compactWidth,244); compare(d.anchor,"bottomRight");
        const t=d.tabs.find(t=>t.key==="tasks");
        verify(!Design.visibleTab(t,false,false,false,"",false));
        verify(Design.visibleTab(t,false,false,false,"",true));
        compare(Design.clean({compactPadding:999,panelPadding:-20}).compactPadding,24);
        compare(Design.clean({panelPadding:-20}).panelPadding,6);
    }
}
