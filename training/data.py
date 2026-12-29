"""Reads the PANDA slides and cuts them into tiles, a few slides ahead of the network."""
import csv
from collections import deque
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import NamedTuple

import cv2
import numpy as np

from tiles import LIMIT, SIZE, cut_tiles

SPLIT = Path(__file__).parent / "split.csv"
cv2.setNumThreads(1)  # The slides are read side by side, so each one gets a single thread.


class Slides(NamedTuple):
    files: list
    grades: np.ndarray
    hospital: np.ndarray  # 0 for Karolinska, 1 for Radboud


def load(folder, part):
    """The "train", "validation" or "test" slides, sorted by id."""
    with open(SPLIT, encoding="utf8") as f:
        wanted = {r["image_id"] for r in csv.DictReader(f) if r["part"] == part}
    with open(Path(folder) / "train.csv", encoding="utf8") as f:
        rows = sorted((r for r in csv.DictReader(f) if r["image_id"] in wanted), key=lambda r: r["image_id"])
    return Slides(
        [Path(folder) / f"{r['image_id']}_1.jpeg" for r in rows],
        np.array([int(r["isup_grade"]) for r in rows]),
        np.array([int(r["data_provider"] == "radboud") for r in rows]),
    )


def read(file):
    # imdecode, because cv2.imread fails on some Windows paths.
    return cv2.cvtColor(cv2.imdecode(np.fromfile(file, np.uint8), cv2.IMREAD_COLOR), cv2.COLOR_BGR2RGB)


def batches(files, size, rng=None):
    """Yields the tiles of `size` slides at a time, and how many tiles each slide has.

    Slides with fewer than LIMIT tiles are filled up with white ones. With `rng` the cuts
    fall in a new place every time.
    """
    def tiles_of(file, move):
        tiles = cut_tiles(read(file), *move, step=4)
        full = np.full((LIMIT, SIZE, SIZE, 3), 255, np.uint8)
        full[:len(tiles)] = tiles
        return full, len(tiles)

    def join(jobs):
        tiles, counts = zip(*[job.result() for job in jobs])
        return np.stack(tiles), np.array(counts)

    with ThreadPoolExecutor(5) as pool:
        ahead = deque()
        for start in range(0, len(files), size):
            ahead.append([pool.submit(tiles_of, file, (0, 0) if rng is None else rng.integers(0, SIZE, 2))
                          for file in files[start:start + size]])
            if len(ahead) > 6:
                yield join(ahead.popleft())
        while ahead:
            yield join(ahead.popleft())
