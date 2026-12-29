"""Check all bundled UI languages without starting a shell session."""
import json
from pathlib import Path
import re
import unittest


CATALOGS = Path(__file__).resolve().parents[1] / "i18n"


class Languages(unittest.TestCase):
    def test_translations_match_english(self):
        english = json.loads((CATALOGS / "en.json").read_text(encoding="utf-8"))
        for lang in ("en", "ru", "ua", "de", "es"):
            catalog = json.loads((CATALOGS / f"{lang}.json").read_text(encoding="utf-8"))
            with self.subTest(language=lang):
                self.assertEqual(catalog.keys(), english.keys())
                for key, value in catalog.items():
                    self.assertIsInstance(value, str, key)
                    self.assertTrue(value.strip(), key)
                    self.assertEqual(sorted(re.findall(r"%\d+", value)),
                                     sorted(re.findall(r"%\d+", english[key])), key)
