"""Input cases use private temporary files. KDE Connect is always mocked."""
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import devices
import downloads


class Exchange(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.d = Path(temp.name)

    def test_uri_must_not_change_meaning(self):
        for filename, suffix in [("bad%XX", "bad%XX"), ("line\nbreak", "line%0Abreak"), ("tab\tx", "tab%09x"),
                                 ("trail", "trail?"), ("trail", "trail#"), ("trail", "tr\tail")]:
            (self.d / filename).touch()
            with self.subTest(suffix=suffix), self.assertRaises(ValueError):
                devices.local_file(self.d.as_uri() + "/" + suffix)
        good = self.d / "А #%?.png"
        good.touch()
        self.assertEqual(devices.local_file(good.as_uri().replace("file:///", "file://localhost/")), good)
        self.assertEqual(devices.local_file(good.as_uri()), good)

    def test_selected_only_and_no_success_after_disconnect(self):
        a = self.d / "А #%?.txt"
        a.write_bytes(b"example")
        with patch("devices.run", return_value="one1\none1\ntwo2") as cmd:
            self.assertEqual(devices.paired(), ["one1", "two2"])
            self.assertEqual(devices.dispatch(["send", "two2", a.as_uri()]), {"sent": True})
            self.assertEqual(cmd.call_args.args, ("kdeconnect-cli","--device","two2","--share",str(a)))
        with patch("devices.run", return_value="two2") as cmd:
            with self.assertRaises(ValueError):
                devices.dispatch(["send", "one1", a.as_uri()])
            cmd.assert_called_once_with("kdeconnect-cli","--list-available","--id-only")
        self.assertEqual(a.read_bytes(), b"example")
        with patch("devices.run") as cmd, self.assertRaises(ValueError):
            devices.dispatch(["send", "two2", (self.d / "gone").as_uri()])
        cmd.assert_not_called()

    def test_cancel_with_existing_hardlink(self):
        temp, final = self.d/"sample.part", self.d/"sample"
        temp.write_bytes(b"sample")
        os.link(temp, final)
        before = downloads.snapshot(self.d)
        temp.unlink()
        self.assertIsNone(downloads.status(self.d, before, downloads.snapshot(self.d), 1))

    def test_cancel_with_unrelated_final_and_nested_temp(self):
        p = self.d / "example.crdownload"
        p.touch()
        old = downloads.snapshot(self.d)
        p.unlink()
        (self.d/"example").touch()
        self.assertIsNone(downloads.status(self.d, old, downloads.snapshot(self.d), 1))
        p = self.d / "x.part.download"
        p.touch()
        old = downloads.snapshot(self.d)
        p.rename(self.d/"x.part")
        self.assertIsNone(downloads.status(self.d, old, downloads.snapshot(self.d), 1))

    def test_completed_rename_uses_final_size(self):
        p = self.d / "А #%.part"
        p.write_bytes(b"a")
        old = downloads.snapshot(self.d)
        p.write_bytes(b"abc")
        p.rename(self.d / "А #%")
        res = downloads.status(self.d, old, downloads.snapshot(self.d), 1)
        self.assertEqual((res["done"],res["bytes"],res["name"]), (True,3,"А #%"))

    def test_xdg_disabled_and_unusual_path_without_tool(self):
        config = self.d / "конфиг х"
        config.mkdir()
        with patch.dict(os.environ, {"HOME":str(self.d), "XDG_CONFIG_HOME":str(config)}):
            with patch("downloads.shutil.which", return_value="xdg-user-dir"), patch(
                    "downloads.subprocess.check_output", return_value=str(self.d)+"\n"):
                self.assertIsNone(downloads.download_dir())
            with patch("downloads.shutil.which", return_value=None):
                (config/"user-dirs.dirs").write_text('XDG_DOWNLOAD_DIR="$HOME/Загрузки #1"\n',encoding="utf-8")
                self.assertEqual(downloads.download_dir(), self.d/"Загрузки #1")
                (config/"user-dirs.dirs").write_text('XDG_DOWNLOAD_DIR="$HOME/"\n',encoding="utf-8")
                self.assertIsNone(downloads.download_dir())
