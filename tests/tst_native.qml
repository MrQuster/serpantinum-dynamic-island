import QtQuick
import QtTest
import "../Native.js" as Native
import "../Players.js" as Players
import "../Options.js" as Options
import "../Studio.js" as Design

TestCase {
    name: "NativeIntegration"
    function all(id) {return true;}
    function test_commands() {
        for (const id of ["chat","notes","calendar","control","timer","tasks","clipboard","phone","translate","player","settings","studio"])
            compare(Native.commands(" "+id.toUpperCase(),all,false),[{id,minutes:0}]);
        compare(Native.commands("cl",all,false)[0].id,"clipboard");
        compare(Native.commands("unknown",all,false),[]);
    }
    function test_disabled() {
        for (const q of ["timer 20","chat","clipboard","control","notes","tasks"])
            compare(Native.commands(q,()=>false,false),[]);
    }
    function test_timer() {
        compare(Native.commands(" TIMER  15 ",all,false),[{id:"timer",minutes:15}]);
        compare(Native.commands("timer 180",all,false)[0].minutes,180);
        for (const bad of ["timer 0","timer -1","timer 181","timer 3.2","timer 2\nnotes","timer 3;ls"])
            compare(Native.commands(bad,all,false),[]);
        compare(Native.commands("timer 1",all,true),[]);
        compare(Native.commands("timer",all,true)[0].minutes,0);
    }
    function test_autoSide() {
        for (const [side,expected] of [["left","topLeft"],["right","topRight"],["bottom","bottomCenter"],["top","topCenter"],[null,"topCenter"]])
            compare(Native.placement(side),expected);
    }
    function test_priorities() {
        compare(Native.priority(true,"A","B","tasks",true),"timer");
        compare(Native.priority(false,"A","B","tasks",true),"headphones");
        compare(Native.priority(false,"","B","tasks",true),"tasks");
        compare(Native.priority(false,"","B","notice",true),"notice");
        compare(Native.priority(false,"","B","tasks",false),"notice");
        compare(Native.priority(false,"","","notice",false),"");
    }
    function test_headsetChanges() {
        const a={name:"A",charge:"25%"},b={name:"B",charge:""};
        compare(Native.arriving(["A"],[a]),null);
        compare(Native.arriving(["A"],[a,b]),b);
        compare(Native.arriving(["A","B"],[b,a]),null);
        compare(Native.arriving(["A","B"],[b]),null);
        compare(Native.arriving(["A"],[a,a]),a);
    }
    function test_shellPlayerAndManualOverride() {
        const a={dbusName:"a",isPlaying:true},b={dbusName:"b",isPlaying:true};
        compare(Players.choose([a,b],"","a",b,true),b);
        compare(Players.choose([a,b],"a","b",b,true),a);
        b.isPlaying=false;
        compare(Players.choose([a,b],"","b",b,true),a);
    }
    function test_profile() {
        const base=Design.clean({tabs:[{key:"control",mode:"always"}]});
        const changed=Design.clean(base);
        changed.tabs[0].mode="off";
        verify(!Design.availableTabs(changed,{},"control").some(t=>t.key==="control"));
        compare(Design.availableTabs(base,{},"")[0].key,"control");
    }
    function test_screenRoles() {
        for (const role of ["Screen","Screencast","ScreenCapture"])
            verify(Native.sharesScreen({"media.class":"Video/Source","media.role":role}));
        for (const role of ["Camera",null,"Video","Music"])
            verify(!Native.sharesScreen({"media.class":"Video/Source","media.role":role}));
        verify(!Native.sharesScreen({"media.class":"Audio/Source","media.role":"Screen"}));
        verify(!Native.sharesScreen(null));
    }
    function test_settings() {
        const data={motion:"shellMotion",displaySeconds:1000};
        const api={setting:(k,v)=>data[k]??v};
        compare(Options.motionMs(api),250);
        compare(Options.read(api,"displaySeconds"),15);
        compare(Options.read(api,"hideRecording"),false);
        data.motion="off";
        compare(Options.motionMs(api),0);
    }
}
