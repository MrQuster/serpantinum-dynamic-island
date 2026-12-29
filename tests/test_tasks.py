"""Local activity fixtures. No real API, session or user directory."""
import json
from pathlib import Path
import sqlite3
import tempfile
import unittest
from unittest.mock import patch
from xml.etree import ElementTree

import activity
import adapters
import api_bridge
import tasks


class LiveTasks(unittest.TestCase):
    def test_builds(self):
        table = {1:(0, None, "1", "busy"), 2:(1, "Cargo", "22", "busy"),
                 3:(2, None, "3", "busy"), 4:(3, "Rust", "44", "busy"),
                 5:(1, "Make", "55", "paused")}
        with patch.object(tasks, "processes", return_value=table):
            builds = tasks.Builds()
            self.assertEqual([r["state"] for r in builds.poll(1)], ["starting","paused"])
            self.assertEqual(builds.poll(2)[0]["state"], "busy")
            table[2] = (1, "Cargo", "22", "taskError")
            self.assertEqual(builds.poll(3)[0]["state"], "taskError")
            table[2] = (1, "Cargo", "23", "busy")
            self.assertEqual(builds.poll(4)[0]["state"], "starting")
            table.clear()
            self.assertEqual(builds.poll(5), [])

    def test_real_process_metadata(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp, "1234")
            p.mkdir()
            fields = ["0"]*50
            fields[0], fields[19] = "T", "21"
            (p/"stat").write_text("1234 (ninja) "+" ".join(fields))
            self.assertEqual(list(tasks.roots(tasks.processes(Path(tmp)))),[("b1234-21","Ninja","paused")])
            (p/"stat").write_text("1234 (not-a-compiler) "+" ".join(fields))
            self.assertFalse(list(tasks.roots(tasks.processes(Path(tmp)))))

    def test_only_growing_downloads(self):
        with tempfile.TemporaryDirectory() as tmp, patch("downloads.download_dir",return_value=Path(tmp)):
            a,b = Path(tmp,"hidden.part"), Path(tmp,"secret.crdownload")
            a.touch()
            b.touch()
            monitor = tasks.Transfers(False)
            now = monitor.last
            self.assertFalse(monitor.poll(now+1))
            a.write_bytes(b"xyz")
            b.write_bytes(b"pq")
            rows = monitor.poll(now+2)
            self.assertEqual(len(rows),2)
            self.assertFalse(any("percent" in r for r in rows))
            self.assertNotIn("hidden",json.dumps(rows))
            self.assertNotIn("secret",json.dumps(rows))
            self.assertEqual(monitor.poll(now+5)[0]["state"],"waiting")
            a.rename(a.with_suffix(""))
            b.unlink()
            self.assertEqual([r["state"] for r in monitor.poll(now+7)],["complete"])
            self.assertFalse(monitor.poll(now+9))

    def test_codex_detected_from_status_only(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            db=sqlite3.connect(root/"thread_history_1.sqlite")
            db.execute("CREATE TABLE thread_turns(thread_id,status,started_at,completed_at,rollout_ordinal)")
            db.execute("INSERT INTO thread_turns VALUES(1,'inProgress',110,NULL,1)")
            db.commit()
            self.assertTrue(activity.codex_working(root,120))
            db.execute("INSERT INTO thread_turns VALUES(1,'completed',115,117,2)")
            db.commit()
            db.close()
            self.assertFalse(activity.codex_working(root,120))

    def test_all_brand_assets_local(self):
        root=Path(__file__).resolve().parents[1]
        aliases={"copilot":"githubcopilot","anthropic":"claude","samba":"sambanova"}
        services={k for k,v in api_bridge.SERVICES.items() if v[1]}
        source=(root/"BrandIcon.qml").read_text()
        for provider in set(adapters.CLIENTS)|services:
            asset=aliases.get(provider,provider)
            self.assertIn('"'+asset+'"',source)
            file=root/"brands"/(asset+(".png" if asset=="aider" else ".svg"))
            self.assertTrue(file.is_file())
            if file.suffix==".svg":
                svg=ElementTree.parse(file)
                self.assertIn("viewBox",svg.getroot().attrib)
                self.assertNotRegex(file.read_text(),r"(?i)<script|href=|<image")
