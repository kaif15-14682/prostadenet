"""Trains the thesis network on PANDA.

    python training/train.py path/to/panda path/to/output
"""
import os
import sys
from pathlib import Path

os.environ["KERAS_BACKEND"] = "torch"
import keras
import numpy as np
import torch
import torch.nn.functional as F
from sklearn.metrics import cohen_kappa_score

from data import duplicate_groups, load, split

EPOCHS, BATCH, VERSIONS = 45, 16, 5


def build():
    layers = keras.layers
    model = keras.Sequential([keras.Input((224, 224, 3)), layers.Rescaling(1 / 255)])
    for filters in (32, 64, 128):
        model.add(layers.Conv2D(filters, 3, activation="relu"))
        model.add(layers.MaxPooling2D())
        model.add(layers.MaxPooling2D())
    model.add(layers.Flatten())
    model.add(layers.Dense(256, activation="relu"))
    model.add(layers.Dropout(0.5))
    model.add(layers.Dense(6, activation="softmax"))
    return model


def recolour(x, version):
    """Version 0 is the original. 1 to 4 change tone, brightness, contrast or focus."""
    def between(low, high, channels=1):
        return torch.empty(len(x), 1, 1, channels, device=x.device).uniform_(low, high)

    mean = x.mean((1, 2, 3), keepdim=True)
    soft = F.avg_pool2d(x.permute(0, 3, 1, 2), 3, 1, 1, count_include_pad=False).permute(0, 2, 3, 1)
    versions = torch.stack([
        x,
        x * between(0.85, 1.15, 3),
        x * between(0.7, 1.3),
        mean + (x - mean) * between(0.7, 1.3),
        soft + (x - soft) * between(0, 2),
    ])
    return versions[version, torch.arange(len(x), device=x.device)].clamp(0, 255)


def turn(x):
    """Flips and quarter-turns each image at random, because a biopsy has no right way up."""
    def half():
        return torch.rand(len(x), 1, 1, 1, device=x.device) < 0.5

    x = torch.where(half(), x.flip(1), x)
    x = torch.where(half(), x.flip(2), x)
    return torch.where(half(), x.transpose(1, 2), x)


@torch.no_grad()
def predict(model, images):
    return torch.cat([model(part.float(), training=False) for part in images.split(256)])


def fit(images, grades, train, val):
    """Returns the model from the epoch with the lowest validation loss."""
    images, grades = torch.tensor(images, device="cuda"), torch.tensor(grades, device="cuda")
    train = torch.tensor(train, device="cuda")
    model = build()
    optimiser = torch.optim.Adam(model.parameters(), lr=0.001)
    lowest, best = float("inf"), None
    for epoch in range(1, EPOCHS + 1):
        right = 0
        for picks in torch.randperm(len(train) * VERSIONS, device="cuda").split(BATCH):
            rows = train[picks % len(train)]
            batch = turn(recolour(images[rows].float(), picks // len(train)))
            scores = model(batch, training=True)
            loss = F.nll_loss(torch.log(scores + 1e-7), grades[rows])
            optimiser.zero_grad()
            loss.backward()
            optimiser.step()
            right += (scores.argmax(1) == grades[rows]).sum()
        scores = predict(model, images[val])
        val_loss = F.nll_loss(torch.log(scores + 1e-7), grades[val]).item()
        guess, truth = scores.argmax(1).cpu(), grades[val].cpu()
        print(f"epoch {epoch:2}  train {right.item() / len(train) / VERSIONS:.3f}  "
              f"val {(guess == truth).float().mean():.3f}  val loss {val_loss:.3f}  "
              f"kappa {cohen_kappa_score(truth, guess, weights='quadratic'):.3f}", flush=True)
        if val_loss < lowest:
            lowest, best = val_loss, model.get_weights()
    model.set_weights(best)
    return model


def main(panda, output):
    keras.utils.set_random_seed(42)
    ids, images, grades, hospital = load(panda)
    train, val, test = split(grades, hospital, duplicate_groups(images))
    model = fit(images, grades, train, val)
    Path(output).mkdir(parents=True, exist_ok=True)
    model.save(Path(output) / "prostadenet.keras")
    np.savetxt(Path(output) / "test_ids.txt", ids[test], fmt="%s")


if __name__ == "__main__":
    main(*sys.argv[1:])
