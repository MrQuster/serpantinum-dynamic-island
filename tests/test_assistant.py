"""Offline bridge tests. No client account or model is used."""

import io
import json
import os
import signal
import sqlite3
import subprocess
import sys
import tempfile
import time
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

import activity
import assistant


class ActivityTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.now = 1_820_000_000

    def test_only_current_unfinished_turn_is_active(self):
        db = sqlite3.connect(self.root / "thread_history_1.sqlite")
        self.addCleanup(db.close)
        db.execute("CREATE TABLE thread_turns(thread_id,status,completed_at,started_at,rollout_ordinal)")
        db.execute("INSERT INTO thread_turns VALUES('old','inProgress',NULL,1,1)")
        db.commit()
        self.assertFalse(activity.codex_working(self.root, self.now))
        db.execute("INSERT INTO thread_turns VALUES('test','inProgress',NULL,?,3)", (self.now,))
        db.commit()
        self.assertTrue(activity.codex_working(self.root, self.now))
        db.execute("INSERT INTO thread_turns VALUES('test','completed',?,?,4)", (self.now, self.now))
        db.commit()
        self.assertFalse(activity.codex_working(self.root, self.now))

    def test_idle_opencode_is_distinct_from_working(self):
        self.assertFalse(activity.opencode_working(self.root, self.now))
        db = sqlite3.connect(self.root / "opencode.db")
        self.addCleanup(db.close)
        db.execute("CREATE TABLE session_v2(time_busy,time_idle,time_archived,time_suspended)")
        db.execute("INSERT INTO session_v2 VALUES(?,NULL,NULL,NULL)", (self.now * 1000,))
        db.commit()
        self.assertTrue(activity.opencode_working(self.root, self.now))
        db.execute("UPDATE session_v2 SET time_idle=time_busy+1")
        db.commit()
        self.assertFalse(activity.opencode_working(self.root, self.now))

    def test_disabled_monitor_does_not_inspect_activity(self):
        with patch.object(activity, "running", side_effect=AssertionError):
            self.assertTrue(all(item["state"] in ("ready", "missing")
                                for item in activity.providers(False).values()))

    def test_session_activity_is_only_a_hint(self):
        with (patch.object(activity, "HOME", self.root),
              patch.object(activity, "running", return_value={"antigravity", "claude"}),
              patch.object(activity, "locate", side_effect=lambda k: "/bin/agy" if k=="antigravity" else "/bin/claude")):
            path = self.root / ".gemini/antigravity/conversations/fake.db"
            path.parent.mkdir(parents=True)
            path.touch()
            self.assertEqual(activity.providers()["antigravity"]["state"], "recent")
            os.utime(path, (1, 1))
            self.assertEqual(activity.providers()["antigravity"]["state"], "opened")
            self.assertEqual(activity.providers()["claude"]["state"], "opened")


class BridgeTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.cwd = Path(self.tmp.name)
        self.request = {"provider": "codex", "prompt": "Привет! $(touch example) 🛸"}

    def test_rejects_invalid_input(self):
        for value in [{"provider": "custom"}, {"provider": []}, {"model": "-x"},
                      {"model": "bad\nname"}, {"prompt": "x" * 8001}, {"prompt": " "},
                      {"history": [{"role": "system", "text": "abc"}]}]:
            with self.subTest(value=list(value)):
                with self.assertRaises(assistant.RequestError):
                    assistant.validate({**self.request, **value})

    @patch.object(assistant, "locate", return_value="/example/client")
    def test_client_flags_and_prompt_isolation(self, _):
        for provider in ("codex", "claude", "opencode", "gemini"):
            request = {**self.request, "provider": provider, "model": "allowed-2:latest"}
            key, args, env, data = assistant.options(request, self.cwd)
            self.assertEqual(key, provider)
            self.assertIn(request["prompt"], data)
            self.assertNotIn(request["prompt"], " ".join(args))
            self.assertIn(request["model"], args)
            if key == "codex":
                self.assertIn("read-only", args)
                self.assertIn("--ephemeral", args)
            if key == "claude":
                self.assertEqual(args[args.index("--tools") + 1], "")
            if key == "opencode":
                self.assertIn("deny", env["OPENCODE_CONFIG_CONTENT"])
            if key == "gemini":
                self.assertIn("plan", args)

    @patch.dict(os.environ, {"ANTIGRAVITY_LS_ADDRESS":"synthetic"})
    @patch.object(assistant, "locate", return_value="/example/agentapi")
    def test_antigravity_hands_off_only_current_question(self, _):
        request = {**self.request, "provider": "antigravity", "allowArgv": True, "prompt": "--model=dummy",
                   "history": [{"role": "user", "text": "another turn"}]}
        _, args, _, data = assistant.options(request, self.cwd)
        self.assertEqual(args[1], "new-conversation")
        self.assertFalse(args[-1].startswith("-"))
        self.assertNotIn("another turn", " ".join(args))
        self.assertEqual(data, "")

    @patch.object(assistant, "locate", return_value="/example/ollama")
    def test_ollama_installed_only(self, _):
        listing = subprocess.CompletedProcess([], 0, b"NAME ID\nlocal:tiny 1\n")
        with patch("subprocess.run", return_value=listing):
            request = {**self.request, "provider": "ollama"}
            _, args, env, _ = assistant.options(request, self.cwd)
            self.assertIn("local:tiny", args)
            self.assertEqual(env["OLLAMA_HOST"], "127.0.0.1:11434")
            with self.assertRaises(assistant.RequestError):
                assistant.options({**request, "model": "other"}, self.cwd)

    def test_client_streams_and_no_internal_details(self):
        for name, events in {
            "codex": [{"type": "item.completed", "item": {"type": "reasoning", "text": "omit"}},
                      {"type": "item.completed", "item": {"type": "agent_message", "text": "Hello"}}],
            "claude": [{"type": "stream_event", "event": {"delta": {"type": "thinking_delta", "text": "omit"}}},
                       {"type": "stream_event", "event": {"delta": {"type": "text_delta", "text": "Hel"}}},
                       {"type": "stream_event", "event": {"delta": {"type": "text_delta", "text": "lo"}}},
                       {"type": "result", "subtype": "success", "is_error": False, "result": "Hello"}],
            "opencode": [{"type": "tool_use", "part": {"text": "omit"}},
                         {"type": "text", "part": {"text": "Hello"}}],
            "gemini": [{"type": "message", "role": "user", "content": "omit"},
                       {"type": "message", "role": "assistant", "delta": True, "content": "Hello"}],
        }.items():
            reply = assistant.Response(name)
            with redirect_stdout(io.StringIO()) as out:
                reply.line("not json")
                for item in events:
                    reply.line(json.dumps(item))
            self.assertEqual(reply.text, "Hello")
            self.assertNotIn("omit", out.getvalue())

    def test_errors_do_not_echo_client_details(self):
        self.assertEqual(assistant.classify("login failed: private detail"), "auth")
        self.assertEqual(assistant.classify("usage limit"), "quota")
        self.assertEqual(assistant.classify("anything else"), "failed")

    def test_real_pipe_and_cancel(self):
        executable = self.cwd / "codex"
        executable.write_text("#!" + sys.executable + " -B" + """
import sys,time,json
text=sys.stdin.read()
if 'cancel-now' in text:
    print(json.dumps({'type':'item.completed','item':{'type':'agent_message','text':'ready'}}),flush=True)
    time.sleep(16)
print(json.dumps({'type':'item.completed','item':{'type':'agent_message','text':'Привет'}}))
print(json.dumps({'type':'turn.completed'}))
""")
        executable.chmod(0o700)
        command = [sys.executable, "-B", str(Path(assistant.__file__).resolve()), "chat"]
        env = {"HOME": str(self.cwd), "PATH": str(self.cwd), "LANG": "C.UTF-8"}
        result = subprocess.run(command, input=json.dumps(self.request), text=True,
                                capture_output=True, env=env, timeout=5)
        self.assertEqual(result.returncode, 0)
        self.assertIn("Привет", result.stdout)
        self.assertNotIn("touch", result.stdout)
        with subprocess.Popen(command, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                              stderr=subprocess.PIPE, text=True) as proc:
            proc.stdin.write(json.dumps({**self.request, "prompt": "cancel-now"}) + "\n")
            proc.stdin.flush()
            self.assertIn("ready", proc.stdout.readline())
            start = time.monotonic()
            proc.send_signal(signal.SIGTERM)
            proc.communicate(timeout=4)
            self.assertLess(time.monotonic() - start, 4)
            self.assertEqual(proc.returncode, 0)


if __name__ == "__main__":
    unittest.main()
