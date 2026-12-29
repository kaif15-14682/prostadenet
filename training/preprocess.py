"""Image clean-up from the thesis. lib/preprocess.dart is a port of this file."""
import cv2
import numpy as np

SIZE = 224


def preprocess(rgb):
    """RGB uint8 image of any size -> cleaned 224x224x3 uint8."""
    img = cv2.resize(rgb, (SIZE, SIZE), interpolation=cv2.INTER_AREA)
    img = cv2.medianBlur(img, 3)
    img = cv2.morphologyEx(img, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    # CLAHE on brightness only, so the stain keeps its colour.
    grey = cv2.cvtColor(img, cv2.COLOR_RGB2GRAY)
    lifted = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8)).apply(grey)
    change = lifted.astype(np.int16) - grey
    return np.clip(img + change[..., None], 0, 255).astype(np.uint8)
