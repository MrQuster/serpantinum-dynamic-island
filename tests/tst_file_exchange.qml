import QtQuick
import QtTest
import ".." as Plugin
import "../Files.js" as Files

TestCase {
    id: test
    name: "FileExchange"
    property bool permitted: false
    property var calls: []
    property var callback
    property var files: ["file:///tmp/synthetic%20%23%25%3F"]
    property var candidates: [{id:"test1", name:"Mock phone"}]
    QtObject {
        id: permissions
        function has(key) { return test.permitted; }
    }
    QtObject {
        id: fake
        property var permissions: null
        property string path: "/synthetic-plugin"
        function exec(args, cb) { test.calls.push(args); test.callback = cb; return true; }
    }
    Plugin.PhoneTransfer { id: transfer; api: fake; files: test.files }
    QtObject {
        id: manager
        property bool moveFiles: false
        property int started: 0
        property int finished: 0
        property int action: -1
        function beginDrag(urls, op) { return ++started; }
        function finishDrag(seq, result) { finished = seq; action = result; }
    }
    Plugin.DragSource { id: source; urls: test.files; manager: manager }
    function initTestCase() { fake.permissions = permissions; }
    function init() {
        permitted = false; calls = []; files = ["file:///tmp/synthetic%20%23%25%3F"];
        transfer.reset();
    }
    function test_deviceRequiresExplicitChoiceAndLiveFile() {
        permitted = true;
        compare(calls.length, 1);
        callback(0, JSON.stringify({devices:candidates}));
        compare(transfer.target, "");
        transfer.source = files[0];
        transfer.send();
        compare(calls.length, 1);
        transfer.target = "test1";
        files = [];
        transfer.send();
        compare(calls.length, 1);
    }
    function test_oneShotDispatchAndPermissionRevocation() {
        permitted = true;
        callback(0, JSON.stringify({devices:candidates}));
        transfer.target = "test1"; transfer.source = files[0];
        transfer.send(); transfer.send();
        compare(calls.length, 2);
        compare(calls[1].slice(-3), ["send","test1",files[0]]);
        const old = callback;
        permitted = false;
        old(0, '{"sent":true}');
        compare(transfer.info,""); compare(transfer.devices, []); compare(transfer.target, "");
        permitted = true; const fresh = callback;
        old(0, '{"sent":true}');
        verify(transfer.busy);
        fresh(127, ""); compare(transfer.info, "phonePython");
    }
    function test_dragResultAndSupportedActions() {
        source.operation = Qt.CopyAction;
        compare(source.Drag.supportedActions, Qt.CopyAction);
        source.operation = Qt.MoveAction;
        compare(source.Drag.supportedActions, Qt.MoveAction | Qt.CopyAction);
        for (const outcome of [Qt.IgnoreAction,Qt.CopyAction,Qt.MoveAction]) {
            source.Drag.dragStarted();
            source.Drag.dragFinished(outcome);
            tryCompare(manager,"finished",manager.started);
            compare(manager.action,outcome);
        }
    }
    function test_uriList() {
        const url = "file:///tmp/%D0%90%20%23%25%3F";
        compare(Files.displayName(url), "А #%?");
        compare(Files.uniqueUrls([url, "file://localhost/tmp/А %23%25%3F", "file:///tmp/two", url]),
                [url,"file:///tmp/two"]);
        for (const tail of ["%","%xx","%00","%09","%0a","%2f","%7f","#","?",
                 "%2e%2e/x","x\ny","x\tz","%FF"])
            compare(Files.localUrl("file:///tmp/"+tail),"");
    }
}
