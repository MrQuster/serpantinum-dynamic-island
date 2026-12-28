"""Offline checks for the optional chat store, response events and ZIP action."""
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
from urllib.parse import unquote, urlsplit
from zipfile import ZipFile

import assistant
import storage


class LocalTools(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)

    def test_private_history(self):
        storage.prepare(self.root)
        path = self.root / "private/chat.json"
        self.assertEqual(path.parent.stat().st_mode & 0o777, 0o700)
        self.assertEqual(path.stat().st_mode & 0o777, 0o600)
        path.write_text('{"threads":{}}')
        storage.prepare(self.root)
        self.assertEqual(path.read_text(), '{"threads":{}}')
        storage.prepare(self.root, erase=True)
        self.assertFalse(path.exists())

    def test_history_refuses_symlink(self):
        target = self.root / "note"
        target.write_text("unchanged")
        (self.root / "private").mkdir()
        (self.root / "private/chat.json").symlink_to(target)
        with self.assertRaises(ValueError):
            storage.prepare(self.root)
        storage.prepare(self.root, erase=True)
        self.assertEqual(target.read_text(), "unchanged")

    def test_archive_unique_and_private(self):
        sources = [self.root / folder / "a #.txt" for folder in ("aa", "bb")]
        for path in sources:
            path.parent.mkdir()
            path.write_text(path.parent.name)
        uri = storage.archive(self.root, [p.as_uri() for p in sources])
        result = Path(unquote(urlsplit(uri).path))
        self.assertEqual(result.stat().st_mode & 0o777, 0o600)
        with ZipFile(result) as archive:
            self.assertEqual(archive.namelist(), ["a #.txt", "a # (2).txt"])
            self.assertEqual(archive.read("a # (2).txt"), b"bb")
        self.assertEqual(sources[0].read_text(), "aa")

    def test_rejects_non_files_without_partial_archive(self):
        link = self.root / "link"
        link.symlink_to(Path(__file__).resolve())
        for invalid in (self.root.as_uri(), link.as_uri(), "https://example.org/test"):
            with self.assertRaises(ValueError):
                storage.archive(self.root, [Path(__file__).resolve().as_uri(), invalid])
            self.assertFalse(list((self.root / "archives").iterdir()))

    @patch.object(assistant, "emit")
    def test_only_final_answer_snapshots(self, emit):
        response = assistant.Response("codex")
        for phase, value in [("commentary", "skip"), ("final_answer", "Hi"), ("final_answer", "Hi!")]:
            response.line(json.dumps({"type": "item.updated", "item": {
                "type": "agent_message", "phase": phase, "text": value}}))
        self.assertEqual(response.text, "Hi!")
        self.assertEqual(emit.call_count, 2)
        emit.assert_called_with("replace", text="Hi!")
