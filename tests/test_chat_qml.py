"""Run the production Assistant with Qt; substitute only the Quickshell I/O backend."""
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

HERE=Path(__file__).resolve().parent
ROOT=HERE.parent


class SyntheticChatQml(unittest.TestCase):
    def test_real_controller_fake_process(self):
        if os.getenv("SERPANTINUM_REVIEW_NO_QT") == "1": self.skipTest("Qt 6 runner unavailable")
        runner=next((shutil.which(x) for x in [os.getenv("QMLTESTRUNNER",""),"qmltestrunner6",
            "qmltestrunner-qt6","/usr/lib/qt6/bin/qmltestrunner","qmltestrunner"] if x and shutil.which(x)),None)
        if not runner:
            self.skipTest("Qt 6 qmltestrunner unavailable")
        with tempfile.TemporaryDirectory(prefix="chat-fixture-") as tmp:
            root=Path(tmp); case=root/"case"; case.mkdir()
            source=Path(os.getenv("SERP_CHAT_TEST_SOURCE") or ROOT)
            for f in ("LivePanel.qml","LiveRow.qml","LiveProgress.qml","LiveTasks.qml","Tasks.js",
                      "AgentBadge.qml","TaskConversation.qml","BrandIcon.qml","Assistant.qml","ChatPanel.qml","AccessPicker.qml","PageSlide.qml","ProviderPicker.qml","IconAction.qml","Chat.js"):
                shutil.copyfile(source/f,case/f)
            shutil.copytree(source/"brands",case/"brands")
            shutil.copyfile(HERE/"chat_fixture"/"ChatHarness.qml.in",case/"tst_chat.qml")
            env=dict(os.environ,QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",QML_DISABLE_DISK_CACHE="1")
            res=subprocess.run([runner,"-import",str(HERE/"chat_fixture"),"-input",str(case)],
                env=env,text=True,capture_output=True,timeout=18)
            self.assertEqual(res.returncode,0,res.stdout+res.stderr)
