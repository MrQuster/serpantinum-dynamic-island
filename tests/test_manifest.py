"""The shell must not flag an unused integration as a missing requirement."""
import json
from pathlib import Path
import unittest

import adapters


class ManifestPrograms(unittest.TestCase):
    def test_helper_and_optional_integrations(self):
        manifest = Path(__file__).resolve().parents[1] / "serpantinum-plugin.json"
        entries = json.loads(manifest.read_text(encoding="utf-8"))["programs"]
        required, optional = set(), set()
        for entry in entries:
            if isinstance(entry, str):
                entry = {"name": entry}
            name = entry["name"]
            self.assertRegex(name, r"^[A-Za-z0-9_][A-Za-z0-9._+-]*$")
            self.assertNotIn(name, required | optional)
            flag = entry.get("optional", False)
            self.assertIsInstance(flag, bool)
            (optional if flag else required).add(name)
        self.assertEqual(required, {"python3"})
        for tool in ("xdg-open", "xdg-user-dir", "kdeconnect-cli", "busctl", "secret-tool"):
            self.assertIn(tool, optional)
        # Include command aliases but skip clients that are only detected.
        for provider, binaries in adapters.BINARIES.items():
            for binary in binaries:
                info = adapters.describe(provider, binary)
                if info["available"] or info["catalog"]:
                    self.assertIn(Path(binary).name, optional)
