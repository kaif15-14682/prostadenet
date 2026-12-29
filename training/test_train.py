import unittest

import torch

from train import build, recolour, turn


class TrainTest(unittest.TestCase):
    def test_network_has_three_convolutions_and_six_poolings(self):
        kinds = [type(layer).__name__ for layer in build().layers]
        self.assertEqual((kinds.count("Conv2D"), kinds.count("MaxPooling2D")), (3, 6))

    def test_network_gives_six_probabilities(self):
        scores = build()(torch.rand(2, 224, 224, 3) * 255)
        self.assertEqual(tuple(scores.shape), (2, 6))
        self.assertTrue(torch.allclose(scores.sum(1).cpu(), torch.ones(2)))

    def test_version_0_is_the_original_and_the_others_differ(self):
        x = torch.rand(1, 224, 224, 3).repeat(5, 1, 1, 1) * 200 + 20
        out = recolour(x, torch.arange(5))
        self.assertTrue(torch.equal(out[0], x[0]))
        for i in range(1, 5):
            self.assertGreater((out[i] - x[i]).abs().mean().item(), 0.1)
        self.assertTrue(0 <= out.min() and out.max() <= 255)

    def test_turn_gives_all_eight_orientations_and_nothing_else(self):
        corner = torch.arange(4.0).reshape(1, 2, 2, 1)
        seen = {tuple(t.flatten().int().tolist()) for t in turn(corner.repeat(400, 1, 1, 1))}
        self.assertEqual(seen, {(0, 1, 2, 3), (1, 0, 3, 2), (2, 3, 0, 1), (3, 2, 1, 0),
                                (0, 2, 1, 3), (2, 0, 3, 1), (1, 3, 0, 2), (3, 1, 2, 0)})


if __name__ == "__main__":
    unittest.main()
