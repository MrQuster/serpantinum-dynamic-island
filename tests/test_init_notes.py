import tempfile
import unittest
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from init_notes import initialize


class InitializeNotesTest(unittest.TestCase):
    def test_empty_private_store(self):
        with tempfile.TemporaryDirectory() as root:
            directory = Path(root) / "quickactions"
            initialize(directory)
            path = directory / "notes.json"
            self.assertEqual(path.read_bytes(), b"[]")
            self.assertEqual(path.stat().st_mode & 0o777, 0o600)

    def test_preserve_existing_and_invalid_files(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / "notes.json"
            path.write_bytes(b"[")
            initialize(root)
            self.assertEqual(path.read_bytes(), b"[")
            self.assertEqual(list(Path(root).iterdir()), [path])
