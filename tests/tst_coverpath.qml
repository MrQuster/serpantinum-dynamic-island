import QtQuick
import QtTest
import "../CoverPath.js" as CoverPath

TestCase {
    name: "CoverPath"
    function test_nativeFilename() {
        const url = CoverPath.local("/Музыка/# 100%?/обложка.png");
        compare(url, "file:///%D0%9C%D1%83%D0%B7%D1%8B%D0%BA%D0%B0/%23%20100%25%3F/%D0%BE%D0%B1%D0%BB%D0%BE%D0%B6%D0%BA%D0%B0.png");
        compare(CoverPath.local(url), url);
    }
    function test_noRemoteOrRelative() {
        for (const url of ["", "relative", "http://example.invalid/a", "file://remote/cover.png", "//remote/cover.png"])
            compare(CoverPath.local(url), "");
    }
    function test_matchingTrackWithLateOrDifferentArtwork() {
        const player = {dbusName:"p", trackTitle:"T", trackArtist:"A"};
        const cache = {artTrack:"p\nT\nA", artRawUrl:"https://invalid/1", artUrl:"/cache/1.jpg"};
        compare(CoverPath.cached(cache, player, "https://invalid/2"), "");
        compare(CoverPath.cached(cache, player, "https://invalid/1"), "file:///cache/1.jpg");
        player.dbusName = "other";
        compare(CoverPath.cached(cache, player, "https://invalid/1"), "");
    }
}
