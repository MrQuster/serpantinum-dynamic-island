"""Check all bundled UI languages without starting a shell session."""
import json
from pathlib import Path
import re
import unittest


CATALOGS = Path(__file__).resolve().parents[1] / "i18n"


class Languages(unittest.TestCase):
    def test_translations_match_english(self):
        english = json.loads((CATALOGS / "en.json").read_text(encoding="utf-8"))
        languages = set("en fr ua ru de es it hy vi ko pt az ar ja zh zh_tw pl tr id nl fa hi bg hr sr bn".split())
        self.assertEqual(languages, {p.stem for p in CATALOGS.glob("*.json")})
        source = (CATALOGS.parent / "Options.js").read_text(encoding="utf-8")
        names = json.loads(re.search(r"const languages = (.*)", source)[1])
        self.assertEqual(set(names),languages)
        for lang in languages:
            catalog = json.loads((CATALOGS / f"{lang}.json").read_text(encoding="utf-8"))
            with self.subTest(language=lang):
                self.assertEqual(catalog.keys(), english.keys())
                self.assertIn("API", catalog["ai_apiAuth"])
                self.assertNotEqual(catalog["ai_auth"], catalog["ai_apiAuth"])
                for key, value in catalog.items():
                    self.assertIsInstance(value, str, key)
                    self.assertTrue(value.strip(), key)
                    self.assertNotRegex(value,r"[⁇�]",key)
                    self.assertEqual(sorted(re.findall(r"%\d+", value)),
                                     sorted(re.findall(r"%\d+", english[key])), key)
