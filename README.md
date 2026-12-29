# ProstadeNet

ProstadeNet is an Android app that assigns an ISUP grade from 0 to 5 to prostate histopathological
images. The neural network runs entirely on the phone, so the app works offline and no image leaves
the device.

The app builds on my BSc research at Daffodil International University (2025):
[ProstadeNet: A High Accuracy Fine-Tuned CNN Model for Prostate Cancer Grade Detection from Enhanced Histopathological Images](https://kaif15-14682.github.io/Personal-Portfolio/#net).

**This is a research prototype. It is not for diagnostic use.** On 1,062 test slides excluded from
training, the network matched the pathologist's grade 69% of the time. The app states this on its
main screen.

<p>
  <img src="docs/demo.gif" width="240" alt="Selecting test slides. The grade and the six probabilities change with each slide.">
  <img src="docs/own-image.png" width="240" alt="An image from the gallery, with a note that the network assigns a grade to any image.">
  <img src="docs/about.png" width="240" alt="The About page with the test results.">
</p>

## Features

- Includes 12 test slides, two of each grade, and shows the pathologist's grade next to its own.
- Grades an image from the gallery or a new photo.
- Shows the probability of all six grades, so uncertain results are easy to recognise.
- Shows the network input: up to 36 close-up tiles of tissue.

## From research to app

| | Research model | This app |
| --- | --- | --- |
| Task | ISUP grade from 0 to 5 | The same |
| Input | The whole slide at 224 by 224 pixels, with median filtering, morphological opening and CLAHE | Up to 36 tiles of 256 by 256 pixels, at higher resolution |
| Network | Custom CNN with 3 convolutional and 6 max-pooling layers | EfficientNetV2-B0, fine-tuned |
| Code | [`v0.1.0`](https://github.com/kaif15-14682/prostadenet/tree/v0.1.0/training) | [`training`](training) |

The first version of this app, tagged `v0.1.0`, runs the research model, which I re-implemented
from its written description. The original research reports a substantially higher score on its own
test set. In the evaluation below, on slides excluded from training, the re-implemented model
reached an accuracy of 36%.

Pathologists grade by the shape of individual glands, which are too small to distinguish at 224 by
224 pixels. This version therefore analyses the tissue in higher-resolution tiles. It also uses
transfer learning: training starts from weights pretrained on ImageNet.

On-device inference also follows from the research, which names "edge AI implementation" as future
work.

## Results

| On the same 1,062 slides, excluded from training | Research model | This app |
| --- | --- | --- |
| Accuracy (same grade as the pathologist) | 36% | **69%** (95% confidence interval: 67% to 72%) |
| Within one grade | 64% | 92% |
| Quadratic weighted kappa (1 is perfect, 0 is chance) | 0.42 | 0.85 |
| Kappa on Karolinska slides only | 0.16 | 0.84 |
| Kappa on Radboud slides only | 0.36 | 0.82 |

As a baseline, always predicting the most common grade is correct for 27% of the slides.

The network still makes serious errors. It graded 64 of the 772 slides with cancer as cancer-free,
and 18 of the 290 cancer-free slides as cancerous. Fewer than half of the slides of grades 2, 3 and
4 were graded correctly, and most of those errors were one grade off.

Its confidence is a useful indicator. On the 1,035 validation slides, predictions with 90%
confidence or more were correct 96% of the time, and predictions below 60% were correct 42% of the
time.

For comparison, the best algorithms of the
[PANDA challenge](https://doi.org/10.1038/s41591-021-01620-2) averaged a kappa of 0.93 on slides
from the same two hospitals, and 0.86 to 0.87 on two external sets. Specialist pathologists graded
those slides for the evaluation. The labels used here are less reliable: the challenge's authors
[report](https://www.wouterbulten.nl/thesis/panda-challenge/) "substantial levels of label noise"
in them, so perfect agreement is not achievable.

### Limitations

- **Magnification.** The network was trained only on scans at about 2 µm per pixel. At twice that
  magnification it graded 17% of 259 validation slides correctly, while its average confidence was
  still 91%. Do not rely on the grade of a microscope photo or a screenshot.
- **Other hospitals.** Training and test slides come from the same two hospitals. Performance may
  be lower on slides from elsewhere.
- **New patients.** The slides come from 2,113 patients, about five each, and the public files do
  not state which slides belong to the same patient. Most patients in the test set probably have
  other slides in the training set, so performance may be lower on new patients.

All scores and the confusion matrix are in [`metrics.json`](assets/model/metrics.json).

### Evaluation protocol

- PANDA contains near-duplicates, most likely adjacent sections of the same tissue. Slides that
  resemble a validation or test slide were excluded, 346 in total.
  [`check_split.py`](training/check_split.py) verifies this.
- The network was selected on separate validation slides. The test slides were used once, at the
  end.
- The scores were measured with the exact model file included in the app.

## How it works

1. The app opens the file. Images above 24 megapixels, or longer than 8,192 pixels, are downscaled
   first to limit memory use.
2. [`tiles.dart`](lib/tiles.dart) divides the image into tiles of 256 by 256 pixels and keeps the 36
   with the most tissue. Training uses the same method in [`tiles.py`](training/tiles.py).
3. An EfficientNetV2-B0 network assigns six scores to each tile. The scores are averaged over the
   slide and converted into six probabilities. The network has 5.9 million weights in a 12 MB LiteRT
   file. On an emulator, one slide takes 3 to 6 seconds.

Steps 2 and 3 run in a background isolate, so the interface stays responsive. Selecting another
slide replaces the one being graded.

The interface is always in one of four states: waiting, grading, done or failed. They are a sealed
class in a Cubit, so the code does not compile until the interface handles each one. A full Bloc
would only add event classes, because every action here is a single call.

## Installation

Install the APK from the [latest release](https://github.com/kaif15-14682/prostadenet/releases/latest)
on an Android phone. Building from source requires Flutter 3.50.4 and a phone or emulator.

```
flutter pub get
flutter run
```

## Testing

```
flutter test                               # on the computer
flutter test integration_test              # on a phone or emulator
python -m unittest discover training       # the training code
```

The first two commands run the real model on all 12 test slides and verify that every probability
is within 0.01 of the Python result.

## Training

Download the [PANDA slides at a quarter of their full size](https://www.kaggle.com/datasets/lopuhin/panda-2020-level-1-2).
Place the files that end in `_1.jpeg` and `train.csv` in one folder. Training took about an hour on
an RTX 5070 Ti and requires a GPU with 16 GB of memory.

```
pip install -r training/requirements.txt
python training/check_split.py path/to/slides
python training/train.py path/to/slides path/to/output
python training/export.py path/to/slides path/to/output
```

On Windows, add `--extra-index-url https://download.pytorch.org/whl/cu132` to the first command.
Without it, PyTorch installs without GPU support.

The last script evaluates the network and replaces the model, the test slides and the test data in
this project.

## Credits and licences

- **Network design and starting weights:** EfficientNetV2-B0 by Google, from Keras Applications,
  under the [Apache License 2.0](assets/licences/efficientnetv2.txt).
- **Slides:** the PANDA challenge, by Radboud University Medical Center and Karolinska Institutet,
  under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). This covers the
  slides in `assets/samples`, which are smaller copies made by
  [lopuhin](https://www.kaggle.com/datasets/lopuhin/panda-2020-level-1-2). You may not use them
  commercially. The network was trained on these slides, so treat it the same way.
- **Paper:** Bulten, W. et al. Artificial intelligence for diagnosis and Gleason grading of
  prostate cancer: the PANDA challenge. *Nature Medicine* 28, 154–163 (2022).
- **Font:** IBM Plex Sans, under the [SIL Open Font License 1.1](assets/licences/ibm_plex_sans.txt).
