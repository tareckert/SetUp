"""Prüft chat.py ohne Download: Aufbau der Kommandozeile. Ausführen: ki test <projekt>"""
import importlib.util
import sys
import unittest

PAKETE = all(importlib.util.find_spec(p) for p in ("torch", "transformers"))


@unittest.skipUnless(PAKETE, "torch/transformers nicht installiert (ki pakete <projekt>)")
class ChatTest(unittest.TestCase):
    def test_import_und_standardmodell(self):
        import chat
        self.assertIn("Instruct", chat.STANDARD)

    def test_abbruch_kriterium(self):
        import chat
        a = chat.Abbruch()
        self.assertFalse(a(None, None))
        a.an = True
        self.assertTrue(a(None, None))


if __name__ == "__main__":
    unittest.main(argv=sys.argv)
