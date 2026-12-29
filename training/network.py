"""The network. It gives one tile six scores. A slide gets the average of its tiles."""
import keras

from tiles import SIZE


def build(weights=None):
    """`weights="imagenet"` starts from a network that has learned to see on everyday photos."""
    base = keras.applications.EfficientNetV2B0(
        include_top=False, weights=weights, input_shape=(SIZE, SIZE, 3), pooling="avg")
    scores = keras.layers.Dense(6, dtype="float32")(keras.layers.Dropout(0.4)(base.output))
    return keras.Model(base.input, scores)
