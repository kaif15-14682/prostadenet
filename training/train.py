"""Trains the network on tiles of the PANDA slides.

    python training/train.py path/to/slides path/to/output
"""
import os
import sys
import time
from pathlib import Path

os.environ["KERAS_BACKEND"] = "torch"
import keras
import numpy as np
import torch
import torch.nn.functional as F
from sklearn.metrics import cohen_kappa_score

from data import batches, load
from network import build
from tiles import LIMIT

EPOCHS, SLIDES, RATE, WARM_UP = 14, 8, 2e-4, 0.06
KERAS_NORM = keras.layers.BatchNormalization.call


def fast_norm(layer, x, training=None, mask=None):
    """What Keras' own layer does, in one PyTorch call: twice the speed, half the memory."""
    y = F.batch_norm(x.permute(0, 3, 1, 2), layer.moving_mean.value, layer.moving_variance.value,
                     layer.gamma.value, layer.beta.value, bool(training and layer.trainable),
                     1 - layer.momentum, layer.epsilon)
    return y.permute(0, 2, 3, 1)


def average(tile_scores, counts, slides):
    """A slide's scores: the average of its tiles, without the white filling."""
    tile_scores = tile_scores.reshape(slides, -1, 6)
    real = torch.arange(tile_scores.shape[1], device=counts.device) < counts[:, None]
    return (tile_scores * real[..., None]).sum(1) / counts[:, None]


def distance(chances, grades):
    """How far the chances are from the true grade. A sure answer that is 3 grades off costs 3."""
    below = (torch.arange(5, device=grades.device) >= grades[:, None]).float()
    return ((chances.cumsum(1)[:, :5] - below) ** 2).sum(1)


def recolour(slides):
    """Changes tone, brightness and contrast a little, the same way for a whole slide."""
    def between(low, high, channels=1):
        return torch.empty(len(slides), 1, 1, 1, channels, device=slides.device).uniform_(low, high)

    slides = slides * between(0.9, 1.1, 3) * between(0.85, 1.15)
    mean = slides.mean((1, 2, 3, 4), keepdim=True)
    return (mean + (slides - mean) * between(0.8, 1.2)).clamp(0, 255)


def turn(tiles):
    """Flips and quarter-turns each tile at random, because tissue has no right way up."""
    def half():
        return torch.rand(len(tiles), 1, 1, 1, device=tiles.device) < 0.5

    tiles = torch.where(half(), tiles.flip(1), tiles)
    tiles = torch.where(half(), tiles.flip(2), tiles)
    return torch.where(half(), tiles.transpose(1, 2), tiles)


def on_card(tiles, counts):
    return torch.from_numpy(tiles).cuda().float(), torch.from_numpy(counts).cuda()


@torch.no_grad()
def predict(model, files):
    scores = []
    for batch in batches(files, SLIDES):
        tiles, counts = on_card(*batch)
        scores.append(average(model(tiles.flatten(0, 1), training=False), counts, len(tiles)))
    return torch.cat(scores)


def fit(train, val):
    """Returns the network from the epoch with the lowest validation loss."""
    rng = np.random.default_rng(42)
    model, smooth = build("imagenet"), build()
    smooth.set_weights(model.get_weights())
    now, slow = [[w.value.data for w in m.weights] for m in (model, smooth)]
    learned = [p for p in model.parameters() if p.requires_grad]
    optimiser = torch.optim.AdamW([
        {"params": [p for p in learned if p.ndim > 1], "weight_decay": 0.02},
        {"params": [p for p in learned if p.ndim == 1], "weight_decay": 0},
    ], lr=RATE, fused=True)
    steps = EPOCHS * (len(train.files) // SLIDES)
    schedule = torch.optim.lr_scheduler.OneCycleLR(
        optimiser, RATE, total_steps=steps, pct_start=WARM_UP, cycle_momentum=False)
    truth = torch.from_numpy(val.grades).cuda()
    lowest, best, step = float("inf"), None, 0
    for epoch in range(1, EPOCHS + 1):
        start = time.time()
        order = rng.permutation(len(train.files))[:steps // EPOCHS * SLIDES]
        for i, batch in enumerate(batches([train.files[j] for j in order], SLIDES, rng)):
            tiles, counts = on_card(*batch)
            grades = torch.from_numpy(train.grades[order[i * SLIDES:(i + 1) * SLIDES]]).cuda()
            tiles = turn(recolour(tiles).flatten(0, 1))
            scores = average(model(tiles, training=True), counts, SLIDES)
            loss = F.cross_entropy(scores, grades) + distance(scores.softmax(1), grades).mean()
            optimiser.zero_grad()
            loss.backward()
            torch.nn.utils.clip_grad_norm_(learned, 5)
            optimiser.step()
            schedule.step()
            # The network that is kept is a running average, which jumps around less.
            step += 1
            torch._foreach_lerp_(slow, now, 1 - min(0.999, (1 + step) / (10 + step)))
        scores = predict(smooth, val.files)
        val_loss = F.cross_entropy(scores, truth).item()
        guess = scores.argmax(1).cpu().numpy()
        print(f"epoch {epoch:2}  val loss {val_loss:.3f}  right {(guess == val.grades).mean():.3f}  "
              f"kappa {cohen_kappa_score(val.grades, guess, weights='quadratic'):.3f}  "
              f"{time.time() - start:.0f} s", flush=True)
        if val_loss < lowest:
            lowest, best = val_loss, smooth.get_weights()
    smooth.set_weights(best)
    return smooth


def main(slides, output):
    keras.utils.set_random_seed(42)
    keras.mixed_precision.set_global_policy("mixed_bfloat16")
    keras.layers.BatchNormalization.call = fast_norm
    model = fit(load(slides, "train"), load(slides, "validation"))
    Path(output).mkdir(parents=True, exist_ok=True)
    model.save_weights(Path(output) / "prostadenet.weights.h5")


if __name__ == "__main__":
    main(*sys.argv[1:])
