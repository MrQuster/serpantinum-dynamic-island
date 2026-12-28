import QtQuick
import QtTest
import "../NoticePolicy.js" as Policy

TestCase {
    name: "NotificationPrivacy"
    function test_reloadedOrExpiredNeverReplayed() {
        compare(Policy.present({appName: "Demo", summary: "Synthetic", notif: {lastGeneration: true}}, true), null);
        compare(Policy.present({appName: "Demo", summary: "Synthetic", notif: {tracked: false}}, true), null);
        compare(Policy.present({appName: "Empty", notif: null}, true), null);
    }
    function test_noSummaryAccessWithoutPreview() {
        let read = false;
        const item = {tracked: true};
        const row = {appName: "Demo", notif: item, get summary() { read = true; return "Synthetic"; }};
        const masked = Policy.present(row, false);
        compare(masked.label, "Demo"); compare(masked.item, null); verify(!read);
        const preview = Policy.present(row, true);
        compare(preview.label, "Demo · Synthetic"); compare(preview.item, item); verify(read);
    }

    function test_noPreviewWithoutConfirmedTracking() {
        let read = false;
        const row = {appName: "Demo", notif: {}, get summary() { read = true; return "Hidden"; }};
        compare(Policy.present(row, true), null);
        verify(!read);
    }
}
