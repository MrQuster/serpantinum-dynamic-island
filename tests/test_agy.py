"""Model selection and response framing, no real service or user profile."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import activity
import assistant
import models


class StandaloneAntigravity(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        context = patch.dict(os.environ, {"HOME": tmp.name, "PATH": tmp.name, "LANG": "C.UTF-8"}, clear=True)
        context.start()
        self.addCleanup(context.stop)

    def stub(self, body):
        exe = self.root / "agy"
        exe.write_text("#!" + sys.executable + "\n" + body)
        exe.chmod(0o700)

    def test_catalog_uses_current_client(self):
        self.stub("""import sys
assert sys.argv[1:] == ['models']
print('Fetching available models...')
print('gemini-helium-high\\tGemini Helium (High)')
print('gemini-pro-orchestrator-neon\\tOrchestrator (Neon)')
print('bad model\\tignore')
""")
        state = activity.providers(False)["antigravity"]
        self.assertTrue(state["available"] and state["direct"])
        result = models.catalog("antigravity")
        self.assertEqual("agy", result["source"])
        self.assertEqual([row["id"] for row in result["models"]],
                         ["gemini-helium-high", "gemini-pro-orchestrator-neon"])

    def test_stream_message_and_result(self):
        self.stub("""import json,sys
assert '--model=gemini-helium-high' in sys.argv
assert '--input-format=stream-json' in sys.argv and '--output-format=stream-json' in sys.argv
assert '--sandbox' in sys.argv and '--mode=plan' in sys.argv
assert '--no-server' in sys.argv and '--print=' in sys.argv
assert not any('SYNTHETIC' in arg for arg in sys.argv)
rows=sys.stdin.readlines()
assert len(rows)==1
message=json.loads(rows[0])
assert message['event']=='user' and message['message']['role']=='user'
assert 'SYNTHETIC' in message['message']['content']
print(json.dumps({'event':'init','init':{}}))
print(json.dumps({'event':'step_update','text':'PRIVATE'}))
print(json.dumps({'event':'result','result':{'status':'SUCCESS','response':'Final answer'}}))
""")
        result = subprocess.run([sys.executable, "-B", assistant.__file__, "chat"],
            text=True, input=json.dumps({"provider":"antigravity", "prompt":"SYNTHETIC",
                                        "model":"gemini-helium-high","requestId":12}),
            capture_output=True, timeout=5)
        self.assertEqual(result.returncode, 0, result.stdout)
        records = [json.loads(line) for line in result.stdout.splitlines()]
        self.assertEqual(records, [{"event":"replace","text":"Final answer","requestId":12},
                                   {"event":"done","requestId":12}])

    def test_no_unconfirmed_legacy_transfer(self):
        with patch("assistant.locate", return_value="/example/agentapi"):
            with self.assertRaisesRegex(assistant.RequestError, "needsAgy"):
                assistant.options({"provider":"antigravity","prompt":"synthetic"}, self.root)
            with self.assertRaisesRegex(assistant.RequestError, "needsAgy"):
                assistant.options({"provider":"antigravity","prompt":"synthetic","allowArgv":True}, self.root)

    def test_error_and_nonterminal_events(self):
        response = assistant.Response("agy")
        response.line('{"event":"step_update","text":"private"}')
        self.assertEqual(response.text,"")
        self.assertFalse(response.completed)
        response.line('{"event":"result","result":{"status":"ERROR","error":"authentication required"}}')
        self.assertEqual(response.error,"auth")
        self.assertFalse(response.completed)
