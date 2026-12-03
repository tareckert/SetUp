"""Beispieltest – ausführen: python -m unittest discover -s tests -t . -v  (oder: ki test <projekt>)"""
import contextlib
import io
import unittest

import main


class MainTest(unittest.TestCase):
    def test_gruss(self):
        puffer = io.StringIO()
        with contextlib.redirect_stdout(puffer):
            main.main()
        self.assertIn("Hallo", puffer.getvalue())


if __name__ == "__main__":
    unittest.main()
