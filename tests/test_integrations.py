"""Use only private fixtures and mocked device transfers."""

import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import devices
import downloads


class FileIntegrations(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.file = self.root / "Пример #1.txt"
        self.file.write_bytes(b"test")

    @patch("devices.run")
    def test_unpaired_phone_never_receives_files(self, run):
        run.return_value = "other"
        with self.assertRaises(ValueError):
            devices.dispatch(["send", "device", self.file.as_uri()])
        run.assert_called_once_with("kdeconnect-cli", "--list-available", "--id-only")

    @patch("devices.run")
    def test_rejects_untrusted_paths(self, run):
        link = self.root / "link"
        link.symlink_to(self.file)
        for path in (link.as_uri(), self.root.as_uri(), "file://example.org/a", "https://example.org/a",
                     self.file.as_uri() + "?ignored", "file:///a%2fb"):
            with self.assertRaises(ValueError):
                devices.dispatch(["send", "device", path])
        run.assert_not_called()

    @patch("devices.run")
    def test_paired_transfer_leaves_the_original(self, run):
        run.return_value = "device"
        result = devices.dispatch(["send", "device", self.file.as_uri()])
        self.assertTrue(result["sent"])
        run.assert_called_with("kdeconnect-cli", "--device", "device", "--share", str(self.file))
        self.assertEqual(self.file.read_bytes(), b"test")

    def test_transfer_growth_and_rename(self):
        path = self.root / "example.zip.part"
        path.write_bytes(b"0")
        before = downloads.snapshot(self.root)
        self.assertEqual(len(before), 1)
        self.assertIsNone(downloads.status(self.root, before, before, 1))
        path.write_bytes(b"11111")
        after = downloads.snapshot(self.root)
        change = downloads.status(self.root, before, after, 2)
        self.assertEqual(change["speed"], 2)
        self.assertFalse(change["done"])
        path.rename(self.root / "example.zip")
        self.assertTrue(downloads.status(self.root, after, {}, 1)["done"])

    def test_cancelled_download_does_not_report_completion(self):
        path = self.root / "example.crdownload"
        path.touch()
        before = downloads.snapshot(self.root)
        path.unlink()
        self.assertIsNone(downloads.status(self.root, before, {}, 1))
