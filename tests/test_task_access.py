"""No real client, account, home directory or system permission is used."""
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import assistant


class TaskAccess(unittest.TestCase):
    def request(self, provider="codex", mode="auto"):
        return dict(provider=provider, access=mode, prompt="synthetic latest task",
                    history=[dict(role="user", text="old message")])

    def test_client_working_directory(self):
        with TemporaryDirectory() as temp:
            path = Path(temp)
            folder = path / "My work"
            folder.mkdir(mode=0o700)
            shortcut = path / "link"
            shortcut.symlink_to(folder)
            req = dict(self.request(), workspace=str(folder))
            with assistant.working_directory(req) as work:
                self.assertEqual(Path(work), folder.resolve())
            with assistant.working_directory(dict(req, access="chat")) as work:
                self.assertNotEqual(Path(work), folder.resolve())
            for value in ["relative", str(shortcut), str(path / "missing"), 1]:
                with self.assertRaises(assistant.RequestError):
                    with assistant.working_directory(dict(req, workspace=value)):
                        self.fail("invalid working directory")
            folder.chmod(0o777)
            with self.assertRaises(assistant.RequestError):
                with assistant.working_directory(req):
                    self.fail("writable by others")

    def test_full_requires_explicit_boolean_and_known_provider(self):
        for value in [False, 1, "yes", None]:
            with self.assertRaises(assistant.RequestError):
                assistant.validate(dict(self.request(mode="full"), confirmedFull=value))
        for value in ["ask", "", "FULL", {}, None, "../other"]:
            with self.assertRaises(assistant.RequestError):
                assistant.validate(dict(self.request(mode=value), confirmedFull=True))
        with self.assertRaises(assistant.RequestError):
            assistant.validate(self.request("ollama"))
        with patch.object(assistant, "locate", return_value="/example/agentapi"):
            with self.assertRaises(assistant.RequestError):
                assistant.options(dict(self.request("antigravity"), allowArgv=True), ".")

    def test_client_flags_and_separate_task_input(self):
        for key, auto, full in [
            ("antigravity", "--sandbox", "--dangerously-skip-permissions"),
            ("codex", "workspace-write", "danger-full-access"),
            ("claude", "acceptEdits", "bypassPermissions"),
            ("gemini", "auto_edit", "yolo"),
            ("opencode", "deny", "allow"),
        ]:
            exe = "agy" if key == "antigravity" else key
            for mode in ("auto", "full"):
                with self.subTest(provider=key, mode=mode), patch.object(assistant, "locate", return_value="/example/"+exe):
                    req = dict(self.request(key, mode), confirmedFull=mode == "full")
                    _, args, env, message = assistant.options(req, ".")
                    if key == "opencode":
                        rules = json.loads(env["OPENCODE_CONFIG_CONTENT"])["permission"]
                        self.assertEqual(rules["*"], full if mode == "full" else auto)
                        if mode == "auto":
                            self.assertEqual(rules["external_directory"], "deny")
                    else:
                        self.assertIn(full if mode == "full" else auto, args)
                        if mode == "auto":
                            self.assertNotIn(full, args)
                    self.assertNotIn(req["prompt"], " ".join(args))
                    self.assertIn(req["prompt"], message)
                    self.assertNotIn("old message", message)
                    self.assertNotIn("Do not use tools", message)

    def test_workspace_boundaries(self):
        with TemporaryDirectory() as tmp, patch.dict(os.environ, HOME=tmp):
            with assistant.working_directory(self.request()) as path:
                self.assertEqual(Path(path), Path(tmp, "Dynamic Island", "codex", "auto"))
                self.assertEqual(Path(path).stat().st_mode & 0o777, 0o700)
            self.assertTrue(Path(path).is_dir())
            other = Path(tmp, "Dynamic Island", "claude")
            other.symlink_to(tmp, target_is_directory=True)
            with self.assertRaisesRegex(assistant.RequestError, "workspace"):
                with assistant.working_directory(self.request("claude")):
                    self.fail("followed a link")
            with assistant.working_directory(self.request(mode="chat")) as path:
                self.assertTrue(Path(path).is_dir())
            self.assertFalse(Path(path).exists())
