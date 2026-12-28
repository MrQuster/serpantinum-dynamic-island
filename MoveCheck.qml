pragma ComponentBehavior: Bound
import QtQuick
import Qt.labs.folderlistmodel

// A native result is per transaction, not per file. A missing source alone
// does not prove a move: editors, mounts or cancellations can change paths.
// If any item is uncertain, preserve the whole shelf transaction and its pins.
Item {
    id: check
    visible: false
    property var groups: []
    property bool acceptingBaseline: false
    signal moved(var urls)

    function start(urls) {
        finish.stop();
        acceptingBaseline = true;
        const byFolder = {};
        for (const url of urls) {
            const dir = url.slice(0, url.lastIndexOf("/") + 1);
            if (!byFolder[dir]) byFolder[dir] = [];
            byFolder[dir].push(url);
        }
        groups = Object.keys(byFolder).map(dir => ({dir: dir, urls: byFolder[dir]}));
    }
    function stop(action) {
        acceptingBaseline = false;
        if (action !== Qt.MoveAction || !groups.length) {
            finish.stop();
            groups = [];
            return;
        }
        finish.round = 0;
        finish.restart();
    }

    Instantiator {
        id: observers
        model: check.groups
        delegate: SourceDirectory {}
    }
    component SourceDirectory: FolderListModel {
        id: directory
        required property var modelData
        property var before: null
        folder: modelData.dir
        showHidden: true
        showDotAndDotDot: true
        sortField: FolderListModel.Unsorted
        onStatusChanged: {
            if (check.acceptingBaseline && status === FolderListModel.Ready && before === null)
                before = modelData.urls.filter(path => indexOf(path) >= 0);
        }
        function missing() {
            if (status !== FolderListModel.Ready || !before || !count) return [];
            return before.filter(path => indexOf(path) < 0);
        }
    }
    Timer {
        id: finish
        property int round: 0
        interval: round === 0 ? 650 : 2400
        onTriggered: {
            let gone = [];
            for (let i = 0; i < observers.count; ++i) {
                const dir = observers.objectAt(i) as SourceDirectory;
                if (dir) gone = gone.concat(dir.missing());
            }
            const expected = check.groups.reduce((n, group) => n + group.urls.length, 0);
            if (expected && gone.length === expected) {
                check.groups = [];
                check.moved(gone);
            } else if (++round < 2) restart();
            else check.groups = [];
        }
    }
}
