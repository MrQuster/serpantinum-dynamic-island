import QtQuick
import QtTest
import "../Players.js" as Players

TestCase {
    name: "MediaEdges"
    function node(properties, audio) { return {properties:properties,audio:audio || {}} }
    function test_nonFiniteTime() {
        compare(Players.time(Infinity), "0:00");
        compare(Players.time(NaN), "0:00");
    }
    function test_ambiguousAudioNeverBecomesSong() {
        compare(Players.musicStream([node({"media.class":"Stream/Output/Audio","media.title":"Conference room"})]), null);
        compare(Players.musicStream([node({"media.class":"Stream/Output/Audio","media.title":"Game stream","media.role":"Game"})]), null);
        compare(Players.musicStream([node({"media.class":"Stream/Input/Audio","media.title":"Song","media.role":"Music"})]), null);
        compare(Players.musicStream([node({"media.class":"Stream/Output/Audio","media.title":"Song","media.role":"Music","pulse.corked":"1"})]), null);
        const x=node({"media.class":"Stream/Output/Audio","media.title":"Song","media.role":"Music"}, {muted:true});
        compare(Players.musicStream([x]), null);
    }
    function test_explicitMusicMetadata() {
        const x=node({"media.class":"Stream/Output/Audio","media.title":"  Song  ","media.artist":"Artist","application.name":"App"});
        compare(Players.musicStream([x]).title, "Song");
    }
}
