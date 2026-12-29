"""Run with: python -m unittest discover training"""
import unittest

import numpy as np

from preprocess import preprocess


class PreprocessTest(unittest.TestCase):
    def test_output_is_224_square_rgb_bytes(self):
        out = preprocess(np.zeros((512, 300, 3), np.uint8))
        self.assertEqual((out.shape, out.dtype), ((224, 224, 3), np.uint8))

    def test_removes_a_lone_bright_speck(self):
        img = np.full((224, 224, 3), 100, np.uint8)
        img[100, 100] = 255
        out = preprocess(img)
        self.assertEqual(len(np.unique(out.reshape(-1, 3), axis=0)), 1)

    def test_raises_local_contrast(self):
        ramp = np.tile(np.linspace(100, 140, 224, dtype=np.uint8), (224, 1))
        out = preprocess(np.dstack([ramp] * 3))
        self.assertGreater(np.ptp(out), np.ptp(ramp))


if __name__ == "__main__":
    unittest.main()
