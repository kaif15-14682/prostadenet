# ProstadeNet

An Android app that grades prostate histopathological images from 0 to 5. The neural network runs
on the phone, so it works offline and no image leaves the device.

It continues my BSc thesis at Daffodil International University (2025):
[ProstadeNet: A High Accuracy Fine-Tuned CNN Model for Prostate Cancer Grade Detection from Enhanced Histopathological Images](https://kaif15-14682.github.io/Personal-Portfolio/#net).

**This is a research demo. It is not for diagnosis.** On 1,062 slides it had never seen, the
network gave the same grade as the pathologist 69% of the time. The app says so on its main screen.

<p>
  <img src="docs/demo.gif" width="240" alt="Tapping through test slides. The grade and the six probabilities change with each slide.">
  <img src="docs/own-image.png" width="240" alt="A picture from the gallery, with a note that the network grades any image, whatever it shows.">
  <img src="docs/about.png" width="240" alt="The About page with the test results.">
</p>

## What it does

- Comes with 12 test slides, two of each grade, and shows the pathologist's grade next to its own.
- Grades an image from your gallery or a new photo.
- Shows the probability of all six grades, so you can see when the network is unsure.
- Shows what the network sees: up to 36 close-up tiles of tissue.

## From thesis to app

| | Thesis network | This app |
| --- | --- | --- |
| Goal | A grade from 0 to 5 | The same |
| What it sees | The whole slide at 224 by 224 pixels, after a median filter, morphological opening and CLAHE | Up to 36 sharp tiles of 256 by 256 pixels |
| Network | My own design, with 3 convolution and 6 max-pooling layers | EfficientNetV2-B0, fine-tuned |
| Code | [`v0.1.0`](https://github.com/kaif15-14682/prostadenet/tree/v0.1.0/training) | [`training`](training) |

I rebuilt the thesis network from the text of the thesis and put it in the first version of this
app, which is kept under the tag `v0.1.0`. The thesis reports a much higher score from its own
test. In the test below, on slides kept out of training, the rebuilt network got 36%.

Pathologists grade by the shape of single glands, and those are too small to see at 224 by 224
pixels. So this version reads the tissue in sharp tiles. It also starts from a network that has
already learned to see on everyday photos.

Running on the phone comes from the thesis too. It names "edge AI implementation" as future work.

## How well it works

| On the same 1,062 slides, kept out of training | Thesis network | This app |
| --- | --- | --- |
| Same grade as the pathologist | 36% | **69%** (95% margin: 67% to 72%) |
| Within one grade | 64% | 92% |
| Quadratic kappa, where 1 is perfect and 0 is chance | 0.42 | 0.85 |
| Kappa on Karolinska's slides alone | 0.16 | 0.84 |
| Kappa on Radboud's slides alone | 0.36 | 0.82 |

Always guessing the commonest grade gets 27% right.

It still makes serious mistakes. It called 64 of the 772 slides with cancer healthy, and
18 of the 290 healthy slides cancer. It gets fewer than half of grades 2, 3 and 4 right, and
mostly picks a neighbouring grade instead.

Its confidence is a useful guide. On the 1,035 validation slides, answers it gave 90% or more
were right 96% of the time, and answers below 60% were right 42% of the time.

For comparison, the best algorithms of the
[PANDA challenge](https://doi.org/10.1038/s41591-021-01620-2) averaged a kappa of 0.93 on slides
from the same two hospitals, and 0.86 to 0.87 on two outside sets. Specialist pathologists graded
those slides for the test. The grades used here are rougher: the challenge's authors
[report](https://www.wouterbulten.nl/thesis/panda-challenge/) "substantial levels of label noise"
in them, so no network could get them all right.

### What it cannot do

- **Other zoom levels.** It only knows scans where one pixel is about 2 µm wide. At twice that
  zoom it got 17% of 259 validation slides right, and it was still 91% sure on average. So do not
  trust the grade of a microscope photo or a screenshot.
- **Other hospitals.** It learned from two hospitals and was tested on the same two. It may do
  worse on slides from anywhere else.
- **New patients.** The slides come from 2,113 patients, about five each, and the public files do
  not say which belong together. Most patients in the test probably have other slides in training,
  so it may do worse on patients it has never met.

All the scores, and which grades it mixes up, are in
[`metrics.json`](assets/model/metrics.json).

### Keeping the test honest

- PANDA has near-copies, most likely neighbouring cuts of the same tissue. Slides that look like
  a validation or test slide were left out, 346 in all.
  [`check_split.py`](training/check_split.py) checks this.
- The network was picked on separate validation slides. It met the test slides once, at the end.
- The scores come from the exact model file that is in the app.

## How it works

1. The phone opens the file. Images above 24 megapixels, or longer than 8,192 pixels, are shrunk
   first to save memory.
2. [`tiles.dart`](lib/tiles.dart) cuts the image into tiles of 256 by 256 pixels and keeps the 36
   with the most tissue. Training does the same in [`tiles.py`](training/tiles.py).
3. An EfficientNetV2-B0 network gives each tile six scores. The slide gets the average of its
   tiles, turned into six probabilities. The network has 5.9 million weights in a 12 MB LiteRT
   file. On an emulator, one slide takes 3 to 6 seconds.

Steps 2 and 3 run in a background isolate, so the screen does not freeze. Tapping another slide
replaces the one being graded.

The screen is always in one of four states: waiting, grading, done or failed. They are a sealed
class in a Cubit, so the code does not compile until the screen handles each one. A full Bloc would
add event classes and nothing else, because every action here is a single call.

## Run it

Install the APK from the [latest release](https://github.com/kaif15-14682/prostadenet/releases/latest)
on an Android phone. To build it yourself, you need Flutter 3.50.4 and a phone or emulator.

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

Download the [PANDA slides at a quarter of their full size](https://www.kaggle.com/datasets/lopuhin/panda-2020-level-1-2).
Put the files that end in `_1.jpeg` and `train.csv` in one folder. Training took about an hour
on an RTX 5070 Ti and needs a graphics card with 16 GB of memory.

```
pip install -r training/requirements.txt
python training/check_split.py path/to/slides
python training/train.py path/to/slides path/to/output
python training/export.py path/to/slides path/to/output
```

On Windows, add `--extra-index-url https://download.pytorch.org/whl/cu132` to the first command.
Without it, PyTorch installs without graphics card support.

The last script scores the network and replaces the model, the test slides and the test data in
this project.

## Credits and licences

- **Network design and starting weights:** EfficientNetV2-B0 by Google, from Keras Applications,
  under the [Apache License 2.0](assets/licences/efficientnetv2.txt).
- **Slides:** the PANDA challenge, by Radboud University Medical Center and Karolinska Institutet,
  under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). This covers the
  slides in `assets/samples`, which are smaller copies made by
  [lopuhin](https://www.kaggle.com/datasets/lopuhin/panda-2020-level-1-2). You may not use them
  commercially. The network was trained on these slides, so treat it the same way.
- **Paper:** Bulten, W. and others. Artificial intelligence for diagnosis and Gleason grading of
  prostate cancer: the PANDA challenge. *Nature Medicine* 28, 154–163 (2022).
- **Font:** IBM Plex Sans, under the [SIL Open Font License 1.1](assets/licences/ibm_plex_sans.txt).
