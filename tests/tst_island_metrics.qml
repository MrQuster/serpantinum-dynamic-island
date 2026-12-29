import QtQuick
import QtTest
import "../IslandMetrics.js" as Metrics
import "../Players.js" as Players
TestCase {
    name: "IslandGeometry"
    function test_scaledAndRotatedOutputs() {
        for (const scale of [1,1.25,1.5,2]) {
            for (const dims of [[1920,1080],[800,600],[400,320],[320,400]]) {
                const b=Metrics.bounds(dims[0],dims[1],scale,Math.round(150*scale));
                verify(b.gap>=0);
                verify(b.width<=dims[0] && b.height<=dims[1]);
                verify(Metrics.boundedWidth(448*scale,b.width)<=b.width);
            }
        }
    }
    function test_hoverAndPanelShareStableFrame() {
        const frame = {width:460, height:500, anchors:{top:true}, margins:{top:10}};
        for (const width of [112, 324, 448, 460, 112]) {
            const origin = Metrics.frameOrigin(frame, 1280, 800);
            compare(origin.x + Math.round((frame.width - width) / 2) + width / 2, 640);
            compare(origin.y, 10);
        }
    }
    function test_outsideMaskPlacement() {
        const frame = {width:460, height:500, anchors:{right:true}, margins:{right:10,bottom:18}};
        compare(Metrics.frameOrigin(frame, 1280, 800), {x:810,y:282});
        frame.anchors = {top:true,left:true};
        frame.margins = {left:325,top:114};
        compare(Metrics.frameOrigin(frame, 1280, 800), {x:325,y:114});
    }
    function test_freePositionAndDrag() {
        for (const scale of [0.8,1,1.25,1.5,2]) {
            const W=Math.round(1360/scale), H=Math.round(768/scale), frame=Math.min(W,720);
            for (const x of [0,Math.round(W/2)-56,W-112,9999]) {
                for (const y of [0,51,H-34,9999]) {
                    let left = -1;
                    for (const w of [112,324,448,460,230,112]) {
                        const h = w === 112 ? 34 : 312;
                        const r = Metrics.floating(x,y,112,34,W,H,frame,w,h);
                        if (left >= 0) compare(r.left,left);
                        left = r.left;
                        verify(r.left+r.x>=0 && r.left+r.x+w<=W);
                        verify(r.y>=0 && r.y+h<=H);
                        if (x === Math.round(W/2)-56) compare(r.left+r.x+w/2,x+56);
                        if (y === 51) compare(r.y,51);
                        if (y >= H-34) compare(r.y+h,H);
                    }
                }
            }
        }
        compare(Metrics.dropPosition(656,112,144,32,112,34,1280,800),{x:744,y:144});
    }
    function test_disconnectedOutput() {
        const a={name:"DP-1"},b={name:"HDMI-A-1"};
        compare(Metrics.panelOutput([a,b],"HDMI-A-1"),"HDMI-A-1");
        compare(Metrics.panelOutput([a],"HDMI-A-1"),"DP-1");
        compare(Metrics.panelOutput([],"DP-1"),"");
    }
    function test_seekWhileBuffering() {
        for (const metadata of [{}, {"mpris:trackid":{path:"/first"}}]) {
            const p = {dbusName:"org.mpris.MediaPlayer2.firefox", trackTitle:"Song",
                       trackArtist:"Artist", trackAlbum:"Album", metadata:metadata, length:0};
            const key = Players.trackKey(p);
            for (const seconds of [45, 56.75, 90, 180, 180.01]) {
                p.length = seconds;
                compare(Players.trackKey(p), key);
            }
            p.trackTitle = "Another song";
            verify(Players.trackKey(p) !== key);
            p.trackTitle = "Song";
            p.dbusName = "org.mpris.MediaPlayer2.other";
            verify(Players.trackKey(p) !== key);
        }
    }
    function test_seekTrackIdentityAndClamp() {
        const p={dbusName:"player",trackTitle:"Same title",trackArtist:"Artist",length:200,metadata:{"mpris:trackid":"/first"}};
        const first=Players.trackKey(p);p.metadata={"mpris:trackid":"/second"};
        verify(Players.trackKey(p)!==first);
        compare(Players.position(210,200),200);
        compare(Players.position(Infinity,200),0);
        compare(Players.duration(-1),0);
    }
    function test_fallbackStableUnderReorder() {
        const p=id=>({id,properties:{"media.class":"Stream/Output/Audio","media.role":"Music","media.title":"Track "+id}});
        compare(Players.musicStream([p(2),p(1)]).title,Players.musicStream([p(1),p(2)]).title);
    }
}
