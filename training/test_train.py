import unittest

import train  # First, because it tells Keras to use PyTorch.

import keras
import torch

from tiles import SIZE


class TrainTest(unittest.TestCase):
    def test_network_gives_a_tile_six_scores(self):
        scores = train.build()(torch.rand(2, SIZE, SIZE, 3) * 255)
        self.assertEqual(tuple(scores.shape), (2, 6))

    def test_white_filling_does_not_count_in_a_slide(self):
        tiles = torch.arange(24.0).reshape(4, 6)
        slides = train.average(tiles, torch.tensor([1, 2]), 2)
        self.assertEqual(slides.tolist(), [tiles[0].tolist(), ((tiles[2] + tiles[3]) / 2).tolist()])

    def test_a_bigger_mistake_costs_more(self):
        sure_of_1 = torch.tensor([[0.0, 50.0, 0.0, 0.0, 0.0, 0.0]]).repeat(6, 1)
        cost = train.distance(sure_of_1.softmax(1), torch.arange(6))
        self.assertTrue(torch.allclose(cost, torch.tensor([1.0, 0, 1, 2, 3, 4]), atol=1e-4), cost)

    def test_a_slide_gets_one_colour_change_for_all_its_tiles(self):
        out = train.recolour(torch.full((50, 3, 4, 4, 3), 128.0))
        first = out[:, :1, :1, :1]
        self.assertTrue(torch.allclose(out, first.expand_as(out)))
        self.assertGreater(first.std().item(), 5)
        self.assertTrue(0 <= out.min() and out.max() <= 255)

    def test_turn_gives_all_eight_orientations_and_nothing_else(self):
        corner = torch.arange(4.0).reshape(1, 2, 2, 1)
        seen = {tuple(t.flatten().int().tolist()) for t in train.turn(corner.repeat(400, 1, 1, 1))}
        self.assertEqual(seen, {(0, 1, 2, 3), (1, 0, 3, 2), (2, 3, 0, 1), (3, 2, 1, 0),
                                (0, 2, 1, 3), (2, 0, 3, 1), (1, 3, 0, 2), (3, 1, 2, 0)})

    def test_the_fast_norm_gives_what_the_keras_layer_gives(self):
        layer = keras.layers.BatchNormalization()
        x = keras.ops.convert_to_tensor(torch.rand(8, 5, 5, 3) * 4 + 1)
        layer.build(x.shape)
        for training in (True, False):
            expected = train.KERAS_NORM(layer, x, training=training)
            self.assertTrue(torch.allclose(train.fast_norm(layer, x, training=training), expected, atol=1e-4))


if __name__ == "__main__":
    unittest.main()
