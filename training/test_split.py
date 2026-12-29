import unittest

import numpy as np

from data import duplicate_groups, split


def strip(x, lean):
    """A thin tissue strip on a white slide."""
    img = np.full((224, 224, 3), 255, np.uint8)
    for y in range(30, 190):
        left = int(x + lean * y)
        img[y, left:left + 12] = (150 + y % 40, 90, 170)
    return img


class SplitTest(unittest.TestCase):
    def test_shifted_copy_shares_a_group(self):
        slide = strip(60, 0.3)
        moved = np.roll(slide, (14, 21), axis=(0, 1))
        groups = duplicate_groups(np.stack([slide, moved]))
        self.assertEqual(groups[0], groups[1])

    def test_different_strips_do_not_share_a_group(self):
        groups = duplicate_groups(np.stack([strip(60, 0.3), strip(180, -0.6), strip(100, 0)]))
        self.assertEqual(len(set(groups)), 3)

    def test_no_group_crosses_the_split(self):
        rng = np.random.default_rng(0)
        grades = rng.integers(0, 6, 2000)
        groups = rng.integers(0, 1200, 2000)
        train, val, test = split(grades, np.zeros(2000, int), groups)
        self.assertEqual(len(train) + len(val) + len(test), 2000)
        for a, b in ((train, val), (train, test), (val, test)):
            self.assertFalse(set(groups[a]) & set(groups[b]))


if __name__ == "__main__":
    unittest.main()
