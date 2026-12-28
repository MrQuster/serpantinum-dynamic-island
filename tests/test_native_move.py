"""Real Qt directory snapshots, mock drop result, real synthetic file moves; no desktop or services."""
import json
import os
import shutil
import subprocess
import tempfile
import threading
import unittest
from pathlib import Path

PLUGIN = Path(__file__).resolve().parents[1]


def runner():
    if os.getenv("SERPANTINUM_REVIEW_NO_QT") == "1": return None
    configured = os.environ.get("QMLTESTRUNNER")
    for name in ([configured] if configured else [
            "qmltestrunner6", "qmltestrunner-qt6", "/usr/lib/qt6/bin/qmltestrunner",
            "/usr/lib64/qt6/bin/qmltestrunner", "/usr/libexec/qt6/bin/qmltestrunner", "qmltestrunner"]):
        exe = shutil.which(name)
        if exe:
            return exe
    return None


class NativeMove(unittest.TestCase):
    @unittest.skipUnless(runner(), "requires Qt 6 qmltestrunner, see TESTS.md")
    def test_directory_evidence_and_receiver_outcome(self):
        # Each case has an independently watched source directory. The test, acting
        # as an external receiver, alone modifies its private temporary fixtures.
        cases = ["complete", "lost_before_drag", "partial", "conflict", "ignored", "copied", "repeat"]
        with tempfile.TemporaryDirectory(prefix="file-qa-") as temp:
            root = Path(temp)
            plugin = root / "plugin"
            plugin.mkdir()
            shutil.copyfile(PLUGIN/"MoveCheck.qml", plugin/"MoveCheck.qml")
            files = {}
            names = ["А #1%?.txt", "В 2.txt"]
            receiver = root / "приём"
            receiver.mkdir()
            for tag in cases:
                (root/tag).mkdir()
                files[tag] = [root/tag/name for name in names]
                for i, p in enumerate(files[tag]):
                    if tag != "lost_before_drag" or i == 0:
                        p.write_bytes(f"original {i}".encode())
            (receiver/"conflict").write_bytes(b"existing destination")
            payloads = [[p.as_uri() for p in files[tag]] for tag in cases]
            script = r"""
import QtQuick
import QtTest
import "plugin" as Plugin
TestCase {
    id: t
    name: "NativeSnapshot"
    property var payloads: PAYLOADS
    property var actions: [Qt.MoveAction,Qt.MoveAction,Qt.MoveAction,Qt.MoveAction,Qt.IgnoreAction,Qt.CopyAction,Qt.MoveAction]
    property var checkers: []
    property var observed: []
    Component { id: factory; Plugin.MoveCheck {} }
    function test_batch() {
        for (let i=0;i<payloads.length;i++) {
            const checker = factory.createObject(t);
            checkers.push(checker); observed.push([]);
            checker.moved.connect(urls => { t.observed[i] = t.observed[i].concat(urls) });
            checker.start(payloads[i]);
        }
        // FolderListModel observes asynchronously. A positive control confirms
        // that it actually observed the files, not just an empty queue.
        wait(500);
        console.log("FILE_QA_RECEIVER_READY");
        wait(500);
        for (let i=0;i<payloads.length;i++) checkers[i].stop(actions[i]);
        // A second drag started before the old verification timer must reset it.
        checkers[6].start([]); checkers[6].stop(Qt.CopyAction);
        wait(3500);
        console.log("removed counts [complete, initially missing, partial, conflict, ignored, copy, new drag]:", JSON.stringify(observed.map(rows => rows.length)));
        compare(observed[0].slice().sort(), payloads[0].slice().sort(), "complete: both known source paths moved");
        for (let i=1;i<payloads.length;i++) compare(observed[i], [], "retain transaction #"+i);
    }
}
"""
            (root/"tst_batch.qml").write_text(script.replace("PAYLOADS",json.dumps(payloads)),encoding="utf-8")
            env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                       QML_DISABLE_DISK_CACHE="1", QT_FORCE_STDERR_LOGGING="1")
            proc = subprocess.Popen([runner(),"-input",str(root/"tst_batch.qml")], cwd=root, env=env,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            messages = []
            errors = []
            def receive():
                try:
                    for line in proc.stdout:
                        messages.append(line)
                        if "FILE_QA_RECEIVER_READY" not in line:
                            continue
                        for tag in cases:
                            if tag == "conflict":
                                continue
                            rows = files[tag] if tag in ("complete","ignored","copied","repeat") else files[tag][:1]
                            for p in rows:
                                p.rename(receiver/(tag+"-"+p.name))
                except Exception as exc:
                    errors.append(type(exc).__name__)
            thread = threading.Thread(target=receive, daemon=True)
            thread.start()
            try:
                proc.wait(timeout=16)
            finally:
                if proc.poll() is None:
                    proc.kill(); proc.wait()
                thread.join(timeout=3); proc.stdout.close()
            self.assertFalse(errors, errors)
            self.assertEqual(proc.returncode, 0, "".join(messages).replace(str(root),"<fixture>"))
            self.assertEqual((receiver/"conflict").read_bytes(), b"existing destination")
            self.assertEqual(files["partial"][1].read_bytes(), b"original 1")
            self.assertTrue(all(p.is_file() for p in files["conflict"]))
            for i, p in enumerate(files["complete"]):
                self.assertEqual((receiver/("complete-"+p.name)).read_bytes(),f"original {i}".encode())
