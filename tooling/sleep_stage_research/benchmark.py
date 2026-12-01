"""Offline research only: benchmark the iPhone's v1 acoustic features against PSG."""
import argparse
import csv
import json
import wave
from pathlib import Path

import numpy as np
from sklearn.impute import SimpleImputer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, balanced_accuracy_score, confusion_matrix, f1_score
from sklearn.model_selection import GroupShuffleSplit
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler

LABELS = ("wake", "core", "deep", "rem")
STAGES = {"W": "wake", "WAKE": "wake", "N1": "core", "N2": "core", "N3": "deep", "R": "rem", "REM": "rem"}
FEATURES = ("rms", "envelope_sd", "clipped_fraction", "zero_crossings_hz", "activity_fraction", "periodicity")
RATE = 16000
SAMPLES = RATE * 30


def extract(samples):
    """Match AcousticEpochCollector v1; use complete 30 s PCM16 epochs only."""
    if len(samples) != SAMPLES or samples.dtype != np.int16:
        raise ValueError("Expected exactly 30 seconds of signed PCM16 at 16 kHz")
    x = samples.astype(np.float64) / 32768.0
    envelope = np.sqrt(np.mean(x.reshape(-1, RATE // 10) ** 2, axis=1))
    centered = envelope - envelope.mean()
    periodicity = np.nan
    if np.mean(centered ** 2) > 1e-10:
        best = 0.0
        for lag in range(20, 76):
            a, b = centered[lag:], centered[:-lag]
            norm = np.sqrt(np.dot(a, a) * np.dot(b, b))
            if norm > 0:
                best = max(best, float(np.dot(a, b) / norm))
        periodicity = min(1.0, best)
    return [float(np.sqrt(np.mean(x ** 2))), float(envelope.std()),
            float(np.mean(np.abs(x) >= .995)),
            float(np.count_nonzero((x[1:] < 0) != (x[:-1] < 0)) / 30),
            float(np.mean(envelope >= .025)), float(periodicity)]


def read_manifest(path):
    """CSV: subject,night,wav,annotations. Each annotations CSV: start_seconds,stage."""
    rows = []
    seen_nights = set()
    with path.open(newline="", encoding="utf-8-sig") as manifest:
        for entry in csv.DictReader(manifest):
            subject, night = entry["subject"].strip(), entry["night"].strip()
            if not subject or not night or (subject, night) in seen_nights:
                raise ValueError("Missing or duplicate subject/night")
            seen_nights.add((subject, night))
            with wave.open(str(path.parent / entry["wav"]), "rb") as wav, (path.parent / entry["annotations"]).open(newline="", encoding="utf-8-sig") as ann:
                if (wav.getframerate(), wav.getnchannels(), wav.getsampwidth(), wav.getcomptype()) != (RATE, 1, 2, "NONE"):
                    raise ValueError("Audio must be uncompressed mono PCM16 16 kHz; align before processing")
                seen = set()
                for label in csv.DictReader(ann):
                    offset = float(label["start_seconds"])
                    frame = round(offset * RATE)
                    if not np.isfinite(offset) or frame < 0 or abs(frame / RATE - offset) > 1e-6:
                        raise ValueError("Invalid aligned start time")
                    if frame in seen:
                        raise ValueError("Duplicate epoch")
                    seen.add(frame)
                    stage = STAGES.get(label["stage"].strip().upper())
                    if stage is None or frame + SAMPLES > wav.getnframes():
                        continue
                    wav.setpos(frame)
                    values = extract(np.frombuffer(wav.readframes(SAMPLES), dtype="<i2"))
                    # No audio or personally identifying fields are written by this tool.
                    rows.append((subject, night, frame, stage, values))
                ordered = sorted(seen)
                if any(b - a < SAMPLES for a, b in zip(ordered, ordered[1:])):
                    raise ValueError("Overlapping annotations")
    return rows


def benchmark(rows, seed=258):
    groups = np.array([r[0] for r in rows])
    if len(set(groups)) < 10:
        raise ValueError("Research split requires at least 10 different subjects")
    y = np.array([r[3] for r in rows])
    x = np.array([r[4] for r in rows], dtype=float)
    train, test = next(GroupShuffleSplit(n_splits=1, test_size=.3, random_state=seed).split(x, y, groups))
    assert not set(groups[train]) & set(groups[test])
    if set(y[train]) != set(LABELS) or set(y[test]) != set(LABELS):
        raise ValueError("All four stages must be represented in both fixed subject splits")
    estimator = make_pipeline(SimpleImputer(strategy="constant", fill_value=0, add_indicator=True),
                              StandardScaler(), LogisticRegression(max_iter=1000, class_weight="balanced", random_state=seed))
    estimator.fit(x[train], y[train])
    pred = estimator.predict(x[test])
    matrix = confusion_matrix(y[test], pred, labels=LABELS)
    return {"status": "research_only_not_validated_for_home_iphone", "features": FEATURES,
            "labels": LABELS, "seed": seed, "train_subjects": len(set(groups[train])),
            "test_subjects": len(set(groups[test])), "train_epochs": len(train), "test_epochs": len(test),
            "accuracy": float(accuracy_score(y[test], pred)),
            "balanced_accuracy": float(balanced_accuracy_score(y[test], pred)),
            "macro_f1": float(f1_score(y[test], pred, labels=LABELS, average="macro", zero_division=0)),
            "confusion_matrix_actual_rows": matrix.tolist(),
            "recall_by_stage": {label: float(matrix[i, i] / matrix[i].sum()) for i, label in enumerate(LABELS)}}


def self_test():
    silence = extract(np.zeros(SAMPLES, dtype=np.int16))
    assert silence[:5] == [0] * 5 and np.isnan(silence[5])
    loud = extract(np.full(SAMPLES, 32767, dtype=np.int16))
    assert loud[2] == 1 and loud[4] == 1 and loud[3] == 0
    rows = [(str(subject), "fixture", i * SAMPLES, stage, [float(i)] * len(FEATURES))
            for subject in range(12) for i, stage in enumerate(LABELS)]
    result = benchmark(rows)
    assert result["train_subjects"] + result["test_subjects"] == 12
    assert sum(map(sum, result["confusion_matrix_actual_rows"])) == result["test_epochs"]
    print("Synthetic implementation checks passed; no physiological performance measured.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
    elif args.manifest:
        print(json.dumps(benchmark(read_manifest(args.manifest)), indent=2, allow_nan=False))
    else:
        parser.error("use --manifest or --self-test")
