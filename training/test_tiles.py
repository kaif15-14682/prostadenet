"""Run with: python -m unittest discover training"""
import unittest

import numpy as np

from tiles import LIMIT, SIZE, cut_tiles


def slide(rows, columns, greys):
    """A white image with grey squares painted on whole tiles. test/tiles_test.dart
    checks the same rules on the phone side."""
    image = np.full((rows * SIZE, columns * SIZE, 3), 255, np.uint8)
    for (column, row), grey in greys.items():
        image[row * SIZE:(row + 1) * SIZE, column * SIZE:(column + 1) * SIZE] = grey
    return image


class TilesTest(unittest.TestCase):
    def test_keeps_tissue_darkest_first_and_leaves_out_empty_glass(self):
        tiles = cut_tiles(slide(2, 3, {(0, 0): 120, (2, 0): 60, (1, 1): 90, (2, 1): 252}))
        self.assertEqual([int(t[0, 0, 0]) for t in tiles], [60, 90, 120])
        self.assertEqual(tiles.shape, (3, SIZE, SIZE, 3))

    def test_keeps_at_most_the_limit(self):
        tiles = cut_tiles(slide(1, LIMIT + 4, {(i, 0): 200 - i for i in range(LIMIT + 4)}))
        self.assertEqual((len(tiles), int(tiles[-1, 0, 0, 0])), (LIMIT, 200 - 4))

    def test_fills_a_tile_that_hangs_over_the_edge_with_white(self):
        image = np.full((20, SIZE + 10, 3), 80, np.uint8)
        image[:, SIZE:] = 0
        tiles = cut_tiles(image)
        self.assertEqual(len(tiles), 1)
        self.assertEqual((int(tiles[0, 0, 0, 0]), int(tiles[0, 20, 0, 0])), (80, 255))

    def test_gives_one_tile_for_an_image_that_is_all_white(self):
        self.assertEqual(len(cut_tiles(np.full((600, 600, 3), 255, np.uint8))), 1)

    def test_moving_the_cuts_is_the_same_as_adding_a_white_border(self):
        image = np.random.default_rng(0).integers(0, 255, (700, 500, 3), np.uint8)
        framed = np.pad(image, ((77, 0), (130, 0), (0, 0)), constant_values=255)
        np.testing.assert_array_equal(cut_tiles(image, down=77, right=130), cut_tiles(framed))

    def test_the_quick_way_finds_the_same_tiles(self):
        image = slide(2, 3, {(0, 0): 120, (2, 0): 60, (1, 1): 90})
        np.testing.assert_array_equal(cut_tiles(image, step=4), cut_tiles(image))


if __name__ == "__main__":
    unittest.main()
