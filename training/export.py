"""Turns the trained network into the files the app ships with.

    python training/export.py path/to/panda path/to/output

Writes assets/model, assets/samples and test/fixtures. The scores are measured on
the exported .tflite file, which is the exact file the phone runs.
"""
import json
import os
import shutil
import sys
from pathlib import Path

os.environ["KERAS_BACKEND"] = "tensorflow"
import cv2
import keras
import numpy as np
from ai_edge_litert.interpreter import Interpreter

from data import load
from measure import measure
from preprocess import preprocess

APP = Path(__file__).parent.parent


def run(model_file, images):
    """The six probabilities the .tflite file gives each cleaned image."""
    net = Interpreter(str(model_file))
    net.allocate_tensors()
    source, result = net.get_input_details()[0]["index"], net.get_output_details()[0]["index"]
    scores = []
    for image in images:
        net.set_tensor(source, image[None].astype(np.float32))
        net.invoke()
        scores.append(net.get_tensor(result)[0].copy())
    return np.array(scores)


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf8", newline="\n")


def main(panda, output):
    ids, images, grades, hospital = load(panda)
    test = np.isin(ids, np.loadtxt(Path(output) / "test_ids.txt", dtype=str))
    ids, images, grades, hospital = ids[test], images[test], grades[test], hospital[test]

    model = keras.saving.load_model(Path(output) / "prostadenet.keras")
    model_file = APP / "assets/model/prostadenet.tflite"
    model_file.parent.mkdir(parents=True, exist_ok=True)
    model.export(str(model_file), format="litert")
    scores = run(model_file, images)
    gap = abs(scores - model.predict(images.astype(np.float32), verbose=0)).max()
    assert gap < 1e-4, f"exported model differs from the trained one by {gap}"
    write_json(APP / "assets/model/metrics.json", measure(scores, grades, hospital))

    # First two test images of each grade, whether the model gets them right or not.
    picks = np.sort(np.concatenate([np.flatnonzero(grades == g)[:2] for g in range(6)]))
    picks = picks[np.argsort(grades[picks], kind="stable")]
    originals = {p.stem: p for p in Path(panda).rglob("*.png")}
    samples, fixtures = APP / "assets/samples", APP / "test/fixtures"
    samples.mkdir(parents=True, exist_ok=True)
    for i in picks:
        shutil.copyfile(originals[ids[i]], samples / f"{ids[i]}.png")
    write_json(samples / "samples.json", [{"id": ids[i], "grade": int(grades[i])} for i in picks])

    # What Python makes of the samples, so the Dart tests can check the phone agrees.
    fixtures.mkdir(parents=True, exist_ok=True)
    rows = "".join(f"  '{ids[i]}': {[round(float(s), 4) for s in scores[i]]},\n" for i in picks)
    (fixtures / "scores.dart").write_text(
        "/// What Python gets from the same model file. Written by training/export.py.\n"
        f"const pythonScores = {{\n{rows}}};\n", encoding="utf8", newline="\n")
    whole = cv2.imread(str(samples / f"{ids[picks[-1]]}.png"))
    for name, image in {"square": whole, "odd": whole[100:401, 30:487]}.items():
        cleaned = preprocess(cv2.cvtColor(image, cv2.COLOR_BGR2RGB))
        cv2.imwrite(str(fixtures / f"{name}.png"), image)
        cv2.imwrite(str(fixtures / f"{name}_cleaned.png"), cv2.cvtColor(cleaned, cv2.COLOR_RGB2BGR))


if __name__ == "__main__":
    main(*sys.argv[1:])
