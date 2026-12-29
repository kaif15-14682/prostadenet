import unittest

import torch

from check_split import ALIKE, match


def strip(x, lean):
    """A thin strip of tissue on empty glass."""
    image = torch.zeros(80, 80)
    for y in range(10, 65):
        left = int(x + lean * y)
        image[y, left:left + 5] = 60 + y % 40
    return image


class CheckSplitTest(unittest.TestCase):
    def test_finds_a_copy_that_lies_elsewhere_on_the_glass(self):
        slide = strip(15, 0.3)
        copy = torch.roll(slide, (6, 9), (0, 1)) * 0.8 + torch.rand(80, 80)
        self.assertGreater(match(slide[None], copy[None]).item(), 0.95)

    def test_does_not_mix_up_two_different_biopsies(self):
        slides = torch.stack([strip(60, -0.6), strip(30, 0)])
        self.assertLess(match(strip(15, 0.3)[None], slides).max().item(), ALIKE)


if __name__ == "__main__":
    unittest.main()
