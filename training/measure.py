"""Scores a set of predictions."""
import numpy as np
from sklearn.metrics import cohen_kappa_score, confusion_matrix, f1_score

HOSPITALS = ("karolinska", "radboud")


def measure(scores, truth, hospital):
    guess = scores.argmax(1)
    right = guess == truth
    resampled = np.random.default_rng(0).choice(right, (10_000, len(right))).mean(1)
    low, high = np.percentile(resampled, (2.5, 97.5))

    def kappa(rows):
        return round(float(cohen_kappa_score(truth[rows], guess[rows], weights="quadratic")), 4)

    return {
        "test_images": len(truth),
        "accuracy": round(float(right.mean()), 4),
        "accuracy_low": round(float(low), 4),
        "accuracy_high": round(float(high), 4),
        "within_one_grade": round(float((abs(guess - truth) <= 1).mean()), 4),
        "kappa": kappa(slice(None)),
        "macro_f1": round(float(f1_score(truth, guess, average="macro", zero_division=0)), 4),
        "always_guess_commonest": round(float(np.bincount(truth).max() / len(truth)), 4),
        "by_hospital": {
            name: {"accuracy": round(float(right[hospital == i].mean()), 4), "kappa": kappa(hospital == i)}
            for i, name in enumerate(HOSPITALS)
        },
        "confusion": confusion_matrix(truth, guess, labels=range(6)).tolist(),
    }
