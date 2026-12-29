"""Loads the PANDA images and splits them so no image can be on both sides."""
import csv
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import cv2
import numpy as np
import torch
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from sklearn.model_selection import StratifiedGroupKFold

from preprocess import preprocess


def load(folder):
    """Returns ids, cleaned images, grades and hospital (0 or 1), sorted by id."""
    folder = Path(folder)
    with open(folder / "train.csv", encoding="utf8") as f:
        rows = sorted(csv.DictReader(f), key=lambda r: r["image_id"])
    paths = {p.stem: p for p in folder.rglob("*.png")}

    def read(row):
        # imdecode, because cv2.imread fails on some Windows paths.
        raw = np.fromfile(paths[row["image_id"]], np.uint8)
        return preprocess(cv2.cvtColor(cv2.imdecode(raw, 1), cv2.COLOR_BGR2RGB))

    with ThreadPoolExecutor() as pool:
        images = np.stack(list(pool.map(read, rows)))
    return (
        np.array([r["image_id"] for r in rows]),
        images,
        np.array([int(r["isup_grade"]) for r in rows]),
        np.array([int(r["data_provider"] == "radboud") for r in rows]),
    )


def duplicate_groups(images, alike=0.9):
    """Gives pictures of the same tissue one shared number, even if one is shifted.

    Compares 32x32 grey thumbnails at every offset and joins pairs that correlate
    at 0.9 or more. On PANDA such pairs share a grade 93% of the time. Two random
    images do about 20% of the time.
    """
    grey = [cv2.cvtColor(i, cv2.COLOR_RGB2GRAY) for i in images]
    small = np.stack([cv2.resize(g, (32, 32), interpolation=cv2.INTER_AREA) for g in grey])
    device = "cuda" if torch.cuda.is_available() else "cpu"
    small = torch.tensor(small, dtype=torch.float32, device=device)
    small -= small.mean((1, 2), keepdim=True)
    small /= small.norm(dim=(1, 2), keepdim=True) + 1e-6
    waves = torch.fft.rfft2(small)
    pairs = []
    for start in range(0, len(small), 48):
        product = waves[start:start + 48, None] * waves.conj()
        best = torch.fft.irfft2(product, s=(32, 32)).amax((-1, -2))
        pairs.append(torch.nonzero(best >= alike).cpu().numpy() + (start, 0))
    a, b = np.concatenate(pairs).T
    links = coo_matrix((np.ones(len(a)), (a, b)), shape=(len(small), len(small)))
    return connected_components(links, directed=False)[1]


def split(grades, hospital, groups):
    """80% train, 10% validation, 10% test, balanced by grade and hospital."""
    folds = StratifiedGroupKFold(10, shuffle=True, random_state=42)
    parts = [test for _, test in folds.split(grades, grades * 2 + hospital, groups)]
    return np.sort(np.concatenate(parts[2:])), parts[1], parts[0]
