"""Private model caches and synthetic Ollama only. No account or live service."""
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import models


class ModelCatalog(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory(prefix="Каталог моделей ")
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        env = patch.dict(os.environ, {"HOME": str(self.root), "PATH": str(self.root),
                                     "CODEX_HOME": str(self.root), "XDG_STATE_HOME": str(self.root)},
                         clear=True)
        env.start()
        self.addCleanup(env.stop)

    def executable(self, name, body="raise SystemExit(1)"):
        path = self.root / name
        path.write_text("#!" + sys.executable + "\n" + body, encoding="utf-8")
        path.chmod(0o700)

    def test_invalid_and_missing(self):
        with patch("models.locate", side_effect=AssertionError):
            self.assertEqual(models.catalog("../anything"), {"models": [], "source": "unavailable"})
        with patch("models.locate", return_value=None):
            for key in models.BINARIES:
                self.assertEqual(models.catalog(key), {"models": [], "source": "missing"})

    def test_codex_cli_public_fields_only(self):
        self.executable("codex")
        entries = [
            {"slug":"visible","visibility":"list","display_name":"Public","instructions":"PRIVATE"},
            {"slug":"visible","visibility":"list","display_name":"duplicate"},
            {"slug":"hidden","visibility":"hide"}, {"slug":"no-visibility"},
            {"slug":"--bad","visibility":"list"}, {"slug":"x"*129,"visibility":"list"},
            None, {"slug":"fallback","visibility":"list","display_name":"bad\nlabel"},
        ]
        path = self.root / "models_cache.json"
        path.write_text(json.dumps({"identity":"PRIVATE","models":entries}))
        result = subprocess.run([sys.executable, "-B", models.__file__, "codex"],
                                text=True, capture_output=True, check=True, timeout=3)
        self.assertEqual(len(result.stdout.splitlines()), 1)
        self.assertEqual(result.stderr, "")
        self.assertEqual(json.loads(result.stdout), {"source":"catalog","models":[
            {"id":"visible","label":"Public"}, {"id":"fallback","label":"fallback"}]})

    def test_bounded_and_malformed_cache(self):
        self.executable("codex")
        cache = self.root / "models_cache.json"
        for value in (b"bad JSON", b"[]", b'{"models":"oops"}', b"\xff"):
            cache.write_bytes(value)
            self.assertEqual(models.catalog("codex")["source"], "unavailable")
        cache.write_text(json.dumps({"models":[{"slug":str(i),"visibility":"list"} for i in range(300)]}))
        self.assertEqual(len(models.catalog("codex")["models"]), models.MAX_ROWS)
        with patch("models.MAX_BYTES", 10):
            self.assertEqual(models.catalog("codex")["source"], "unavailable")
        cache.rename(self.root / "target")
        cache.symlink_to("target")
        self.assertEqual(models.catalog("codex")["source"], "unavailable")

    def test_recent_and_favorite_models_only(self):
        path = self.root / "opencode/model.json"
        path.parent.mkdir()
        item = {"providerID":"example", "modelID":"lab/mini", "private":"PRIVATE"}
        path.write_text(json.dumps({"favorite":[item], "recent":[item,None,{"providerID":"bad name","modelID":"x"},
                        {"providerID":"second","modelID":"alpha"}], "variant":{"PRIVATE":"unused"}}))
        with patch("models.locate",return_value="/synthetic/opencode"):
            result = models.catalog("opencode")
        self.assertEqual([row["id"] for row in result["models"]], ["example/lab/mini","second/alpha"])
        self.assertNotIn("PRIVATE", str(result))

    def test_aliases_do_not_launch_clients(self):
        for key, ids in (("gemini", ["pro","flash","flash-lite"]), ("claude", ["opus","sonnet","haiku"]),
                         ("antigravity", ["pro","flash","flash_lite"])):
            self.executable("agentapi" if key == "antigravity" else models.BINARIES[key][0])
            with patch("models.subprocess.Popen", side_effect=AssertionError):
                result = models.catalog(key)
            self.assertEqual(result["source"], "aliases")
            self.assertEqual([m["id"] for m in result["models"]], ids)

    def test_local_list_and_metadata_intersection_only(self):
        self.executable("ollama", """import os, sys
assert sys.argv[1:] == ['list']
assert os.environ['OLLAMA_HOST'] == '127.0.0.1:11434'
assert 'HTTP_PROXY' not in os.environ and 'PRIVATE' not in os.environ
print('NAME ID SIZE MODIFIED')
for name in ['tiny:1','alias:1','remote:1','big:cloud','gone','--bad']:
    print(name, 'abcd 3 GB Never')
print('other:thing abcd - Never')
""")
        os.environ.update(OLLAMA_HOST="remote.invalid", HTTP_PROXY="remote.invalid", PRIVATE="dummy")
        data = {"models":[{"name":"tiny:1"}, {"name":"alias:1","remote_model":"secret"},
                         {"name":"remote:1","remote_host":"remote.invalid"}, {"name":"big:cloud"},
                         {"name":"--bad"}, {"name":"other:thing"}, {"name":"not-listed"}]}
        with patch("models.http.client.HTTPConnection") as connection:
            response = io.BytesIO(json.dumps(data).encode())
            response.status = 200
            connection.return_value.getresponse.return_value = response
            self.assertEqual(models.catalog("ollama"), {"source":"installed",
                             "models":[{"id":"tiny:1","label":"tiny:1"}]})
            connection.assert_called_once_with("127.0.0.1", 11434, timeout=1.5)
            connection.return_value.request.assert_called_once_with("GET", "/api/tags")
            response.status = 307
            self.assertEqual(models.catalog("ollama")["source"], "unavailable")

    def test_failed_list_has_no_fallback(self):
        self.executable("ollama", "print('PRIVATE'); raise SystemExit(1)")
        with patch("models.http.client.HTTPConnection", side_effect=AssertionError):
            self.assertEqual(models.catalog("ollama"), {"source":"unavailable","models":[]})
