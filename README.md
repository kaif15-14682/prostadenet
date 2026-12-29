# ProstadeNet

An Android app that grades prostate histopathological images from 0 to 5. The neural network runs
on the phone, so it works offline and no image leaves the device.

This version uses the network from my BSc thesis at Daffodil International University (2025),
rebuilt from the text of the thesis:
[ProstadeNet: A High Accuracy Fine-Tuned CNN Model for Prostate Cancer Grade Detection from Enhanced Histopathological Images](https://kaif15-14682.github.io/Personal-Portfolio/#net).

**This is a research demo. It is not for diagnosis.** On 1,062 slides it had never seen, the
network gave the same grade as the pathologist 36% of the time. The app says so on its main screen.

<p>
  <img src="docs/demo.gif" width="240" alt="Tapping through test slides. The grade and the six probabilities change with each slide.">
  <img src="docs/own-image.png" width="240" alt="A picture from the gallery, with a note that the network grades any image, whatever it shows.">
  <img src="docs/about.png" width="240" alt="The About page with the test results.">
</p>

## What it does

- Comes with 12 test slides, two of each grade, and shows the pathologist's grade next to its own.
- Grades an image from your gallery or a new photo.
- Shows the probability of all six grades, so you can see when the network is unsure.
- Shows the image the way the network sees it: cleaned up and shrunk to 224 by 224 pixels.

## How well it works

| On 1,062 slides kept out of training | Result |
| --- | --- |
| Same grade as the pathologist | 36% (95% margin: 34% to 39%) |
| Within one grade | 64% |
| Always guessing the commonest grade | 27% |
| Quadratic kappa, where 1 is perfect and 0 is chance | 0.42 |

It is better than guessing, but not reliable yet. The best teams in the
[PANDA challenge](https://doi.org/10.1038/s41591-021-01620-2) reached a kappa of about 0.86 on
slides from other hospitals.

- **The image is too small.** Pathologists grade by the shape of single glands. A whole biopsy at
  224 by 224 pixels does not show them.
- **It never answered grade 2** on the test slides. It mostly chose 0, 1 or 5.
- **Part of the score may come from the hospital, not the tissue.** The slides come from two
  hospitals. Their scans look different, and 68% of Karolinska's slides are grade 0 or 1 against
  36% of Radboud's. Within each hospital the kappa is lower: 0.16 for Karolinska and 0.36 for
  Radboud.

All the scores, and which grades it mixes up, are in
[`metrics.json`](assets/model/metrics.json).

### Keeping the test honest

- 1,459 of the 10,616 images have a near-copy in the set. Near-copies always stay on the same side
  of the split.
- The split comes first. Recoloured, flipped and turned versions are made from training images only.
- The final version of the network was picked on separate validation slides. The test slides played
  no part in training it or picking it.
- The scores come from the exact model file that is in the app.

## How it works

1. The phone opens the file. Large photos are shrunk to 2,048 pixels first, to save memory.
2. A clean-up step resizes the image, removes specks and evens out the contrast. Training does this
   in Python with OpenCV, and [`preprocess.dart`](lib/preprocess.dart) does the same in Dart.
3. A small network gives six probabilities: three convolution layers and 226,118 weights in a
   0.9 MB LiteRT file.

Steps 2 and 3 run in a background isolate, so the screen does not freeze.

The screen is always in one of four states: waiting, grading, done or failed. They are a sealed
class in a Cubit, so the code does not compile until the screen handles each one. A full Bloc would
add event classes and nothing else, because every action here is a single call.

## Run it

You need Flutter 3.50.4 and an Android phone or emulator.

```
flutter pub get
flutter run
```

## Test it

```
flutter test                               # on the computer
flutter test integration_test              # on a phone or emulator
python -m unittest discover training       # the training code
```

The first two run the real model on all 12 test slides and check that every probability is within
0.01 of what Python gets.

## Train it again

Put the [512 by 512 PANDA images](https://www.kaggle.com/datasets/xhlulu/panda-resized-train-data-512x512)
and the challenge's `train.csv` in one folder. Training took about 20 minutes on an RTX 5070 Ti.

```
pip install -r training/requirements.txt
python training/train.py path/to/panda path/to/output
python training/export.py path/to/panda path/to/output
```

On Windows, add `--extra-index-url https://download.pytorch.org/whl/cu132` to the first command.
Without it, PyTorch installs without graphics card support.

The last script scores the network and replaces the model, the test slides and the test data in
this project.

## Credits and licences

- **Network design:** my BSc thesis at Daffodil International University (2025), trained again for
  this app.
- **Slides:** the PANDA challenge, by Radboud University Medical Center and Karolinska Institutet,
  under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). This covers the
  slides in `assets/samples` and `test/fixtures`, which are shrunk copies made by
  [xhlulu](https://www.kaggle.com/datasets/xhlulu/panda-resized-train-data-512x512). You may not
  use them commercially. The network was trained on these slides, so treat it the same way.
- **Paper:** Bulten, W. and others. Artificial intelligence for diagnosis and Gleason grading of
  prostate cancer: the PANDA challenge. *Nature Medicine* 28, 154–163 (2022).
- **Font:** IBM Plex Sans, under the [SIL Open Font License 1.1](assets/licences/ibm_plex_sans.txt).
