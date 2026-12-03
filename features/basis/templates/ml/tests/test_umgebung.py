"""Prüft die Umgebung: PyTorch, GPU-Anbindung im Kerker, fp16. Ausführen: ki test <projekt>

Ohne installiertes PyTorch werden die Tests übersprungen (installieren: ki pakete <projekt>).
"""
import importlib.util
import os
import sys
import unittest

TORCH = importlib.util.find_spec("torch") is not None


class UmgebungTest(unittest.TestCase):
    def test_venv_aktiv(self):
        self.assertTrue(sys.prefix.endswith("code/.venv"), sys.prefix)

    def test_schreiben_im_projekt(self):
        ziel = os.path.join(os.path.dirname(__file__), "..", "runs")
        os.makedirs(ziel, exist_ok=True)
        self.assertTrue(os.access(ziel, os.W_OK))

    @unittest.skipUnless(TORCH, "PyTorch nicht installiert")
    def test_rechnen_cpu(self):
        import torch
        x = torch.ones(4, 4)
        self.assertEqual(float((x @ x).sum()), 64.0)

    @unittest.skipUnless(TORCH, "PyTorch nicht installiert")
    def test_gpu_fp16(self):
        import torch
        if not torch.cuda.is_available():
            self.skipTest("keine GPU sichtbar – auf dem Host: ki doctor")
        a = torch.randn(256, 256, device="cuda", dtype=torch.float16)
        b = (a @ a.T).float()
        torch.cuda.synchronize()
        self.assertTrue(torch.isfinite(b).all().item())
        self.assertGreater(torch.cuda.get_device_properties(0).total_memory, 1 << 30)


if __name__ == "__main__":
    unittest.main()
