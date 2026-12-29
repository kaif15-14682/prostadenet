"""Turns the trained network into the files the app ships with.

    python training/export.py path/to/slides path/to/output

Writes assets/model, assets/samples and test/fixtures/scores.dart. The scores are measured
on the exported .tflite file, which is the exact file the phone runs.
"""
import json
import os
import shutil
import sys
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

os.environ["KERAS_BACKEND"] = "tensorflow"
import numpy as np
import tensorflow as tf
from ai_edge_litert.interpreter import Interpreter

from data import load, read
from measure import measure
from network import build
from tiles import cut_tiles

APP = Path(__file__).parent.parent


def chances(tile_scores):
    """A slide's six probabilities from the scores of its tiles."""
    scores = np.mean(tile_scores, axis=0)
    weights = np.exp(scores - scores.max())
    return weights / weights.sum()


def grade(model_file, files):
    """What the .tflite file makes of each slide, one tile at a time like on the phone."""
    own = threading.local()

    def one(file):
        if not hasattr(own, "net"):
            own.net = Interpreter(str(model_file), num_threads=1)
            own.net.allocate_tensors()
        source, result = own.net.get_input_details()[0]["index"], own.net.get_output_details()[0]["index"]
        scores = []
        for tile in cut_tiles(read(file)):
            own.net.set_tensor(source, tile[None].astype(np.float32))
            own.net.invoke()
            scores.append(own.net.get_tensor(result)[0].copy())
        return chances(scores)

    with ThreadPoolExecutor(os.cpu_count() // 2) as pool:
        return np.array(list(pool.map(one, files)))


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf8", newline="\n")


def main(slides, output):
    test = load(slides, "test")
    model = build()
    model.load_weights(Path(output) / "prostadenet.weights.h5")
    model_file = APP / "assets/model/prostadenet.tflite"
    # 16-bit weights halve the file and change no probability by more than 0.01.
    model.export(str(model_file), format="litert", optimizations=[tf.lite.Optimize.DEFAULT],
                 target_spec={"supported_types": [tf.float16]})
    scores = grade(model_file, test.files)
    write_json(APP / "assets/model/metrics.json", measure(scores, test.grades, test.hospital))

    # First two test slides of each grade, whether the model gets them right or not.
    picks = [i for g in range(6) for i in np.flatnonzero(test.grades == g)[:2]]
    ids = {i: test.files[i].name.removesuffix("_1.jpeg") for i in picks}
    samples = APP / "assets/samples"
    for i in picks:
        shutil.copyfile(test.files[i], samples / f"{ids[i]}.jpg")
        exact = chances(model.predict(cut_tiles(read(test.files[i])).astype(np.float32), verbose=0))
        gap = abs(exact - scores[i]).max()
        assert gap < 0.01, f"the exported model is off by {gap} on {ids[i]}"
    write_json(samples / "samples.json", [{"id": ids[i], "grade": int(test.grades[i])} for i in picks])

    # What Python makes of the samples, so the Dart tests can check the phone agrees.
    rows = "".join(f"  '{ids[i]}': {[round(float(s), 4) for s in scores[i]]},\n" for i in picks)
    (APP / "test/fixtures/scores.dart").write_text(
        "/// What Python gets from the same model file. Written by training/export.py.\n"
        f"const pythonScores = {{\n{rows}}};\n", encoding="utf8", newline="\n")


if __name__ == "__main__":
    main(*sys.argv[1:])
