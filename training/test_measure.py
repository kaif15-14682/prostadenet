import unittest

import numpy as np

from measure import measure


class MeasureTest(unittest.TestCase):
    def test_scores_a_known_set(self):
        truth = np.array([0, 0, 0, 1, 2, 5])
        guess = np.array([0, 0, 1, 1, 5, 5])
        result = measure(np.eye(6)[guess], truth, np.array([0, 0, 0, 1, 1, 1]))
        self.assertEqual(result["test_images"], 6)
        self.assertAlmostEqual(result["accuracy"], 4 / 6, 4)
        self.assertAlmostEqual(result["within_one_grade"], 5 / 6, 4)
        self.assertAlmostEqual(result["always_guess_commonest"], 3 / 6, 4)
        self.assertLessEqual(result["accuracy_low"], 4 / 6)
        self.assertGreaterEqual(result["accuracy_high"], 4 / 6)
        self.assertEqual(result["confusion"][2], [0, 0, 0, 0, 0, 1])


if __name__ == "__main__":
    unittest.main()
