"""Looks for slides on two sides of the split that show the same tissue.

    python training/check_split.py path/to/slides

PANDA has near-copies, most likely neighbouring cuts of the same biopsy. A network that
trains on one of them gets the other one nearly for free, and the test score would be too
good. This compares thumbnails at true scale and at every offset. In PANDA, 99% of the pairs
that match at 0.90 or more share a grade. Below 0.80 they share one no more often than chance.
"""
import sys
from concurrent.futures import ThreadPoolExecutor

import cv2
import numpy as np
import torch

from data import load

ALIKE = 0.83
SMALL, LARGE = 80, 320  # thumbnail sides, for a quick first look and for the final answer


def thumbnails(file):
    """How dark the tissue is, at 1/128 and at 1/32 of the slide's size."""
    grey = cv2.imdecode(np.fromfile(file, np.uint8), cv2.IMREAD_REDUCED_GRAYSCALE_8)
    dark = 255 - grey.astype(np.float32)
    dark[dark < 15] = 0
    result = []
    for side, shrink in ((SMALL, 16), (LARGE, 4)):
        size = [-(-length // shrink) for length in dark.shape[::-1]]
        part = cv2.resize(dark, size, interpolation=cv2.INTER_AREA)[:side, :side]
        result.append(np.pad(part, [(0, side - length) for length in part.shape]))
    return result


def match(a, b):
    """How well pictures overlap at the best offset. 1 is a perfect copy."""
    waves = [torch.fft.rfft2(x / (x.norm(dim=(-2, -1), keepdim=True) + 1e-6)) for x in (a, b)]
    return torch.fft.irfft2(waves[0] * waves[1].conj(), s=a.shape[-2:]).amax((-2, -1))


def main(folder):
    slides = {part: load(folder, part).files for part in ("train", "validation", "test")}
    small, large = {}, {}
    with ThreadPoolExecutor(4) as pool:
        for part, files in slides.items():
            looks = [np.stack(look) for look in zip(*pool.map(thumbnails, files))]
            small[part], large[part] = [torch.from_numpy(look).cuda() for look in looks]
    for held, other in (("validation", "train"), ("test", "train"), ("test", "validation")):
        found = 0
        for i in range(len(small[held])):
            close = torch.nonzero(match(small[held][i:i + 1], small[other]) >= 0.8)[:, 0]
            for some in close.split(128):
                found += (match(large[held][i:i + 1], large[other][some]) >= ALIKE).sum().item()
        print(f"{found} pairs of a {held} slide and a {other} slide look alike")


if __name__ == "__main__":
    main(*sys.argv[1:])
