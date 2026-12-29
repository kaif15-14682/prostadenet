import csv
import tempfile
import unittest
from collections import Counter
from pathlib import Path

import cv2
import numpy as np

from data import SPLIT, batches, load
from tiles import LIMIT, SIZE


class DataTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)

    def draw(self, name, width, grey):
        file = self.folder / f"{name}_1.jpeg"
        cv2.imencode(".jpg", np.full((SIZE, width, 3), grey, np.uint8))[1].tofile(file)
        return file

    def test_every_slide_is_in_the_split_once(self):
        with open(SPLIT, encoding="utf8") as f:
            rows = list(csv.DictReader(f))
        self.assertEqual(len({r["image_id"] for r in rows}), len(rows))
        self.assertEqual(Counter(r["part"] for r in rows),
                         {"train": 8173, "validation": 1035, "test": 1062, "left out": 346})

    def test_loads_only_the_part_asked_for(self):
        with open(SPLIT, encoding="utf8") as f:
            ids = {r["part"]: r["image_id"] for r in csv.DictReader(f)}
        lines = [f"{ids['test']},radboud,4,4+4", f"{ids['train']},karolinska,0,0+0"]
        (self.folder / "train.csv").write_text(
            "\n".join(["image_id,data_provider,isup_grade,gleason_score", *lines]), encoding="utf8")
        file = self.draw(ids["test"], SIZE, 100)
        slides = load(self.folder, "test")
        self.assertEqual(slides.files, [file])
        self.assertEqual((slides.grades.tolist(), slides.hospital.tolist()), ([4], [1]))

    def test_batches_keep_the_order_and_say_which_tiles_are_real(self):
        files = [self.draw(f"slide{i}", (i % 3 + 1) * SIZE, 100 + i) for i in range(20)]
        greys, counts = [], []
        for tiles, count in batches(files, 8):
            self.assertEqual(tiles.shape[1:], (LIMIT, SIZE, SIZE, 3))
            self.assertTrue((tiles[0, count[0]:] == 255).all())
            greys += tiles[:, 0, 0, 0, 0].tolist()
            counts += count.tolist()
        self.assertEqual(greys, [100 + i for i in range(20)])
        self.assertEqual(counts, [i % 3 + 1 for i in range(20)])


if __name__ == "__main__":
    unittest.main()
