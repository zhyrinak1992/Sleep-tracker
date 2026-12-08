"""Research only. Subject-disjoint training, confidence calibration and final test.
Never export predictions as clinical stages or write to the application database.
Input rows are from benchmark.read_manifest; raw audio is never exported.
"""
import argparse
import json
from pathlib import Path
import numpy as np
from sklearn.impute import SimpleImputer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, balanced_accuracy_score, f1_score, confusion_matrix, log_loss
from sklearn.model_selection import GroupShuffleSplit
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from benchmark import LABELS, FEATURES, SAMPLES, read_manifest

SEED = 258
THRESHOLDS = (0.50, 0.60, 0.70, 0.80, 0.90)
# Research sensitivity analysis, not a selected clinical acceptance threshold.
QUALITY_LIMITS = {"min_rms": 0.0001, "max_clipped_fraction": 0.05}

def eligible(row):
    x = np.asarray(row[4], dtype=float)
    return (len(x) == len(FEATURES) and np.isfinite(x[:5]).all()
            and x[0] >= QUALITY_LIMITS["min_rms"]
            and 0 <= x[2] <= QUALITY_LIMITS["max_clipped_fraction"])

def contextual_features(rows):
    # Only genuinely contiguous epochs from the same night can contribute.
    # No stage labels, interpolation, or presumed 90-minute sleep cycles.
    index = {}
    for row in rows:
        key = tuple(row[:3])
        if key in index:
            raise ValueError("Duplicate acoustic epoch")
        index[key] = row
    out = []
    for row in rows:
        subject, night, frame, _, values = row
        values = np.asarray(values, dtype=float)
        neighbors = []
        for delta in (-2, -1, 1, 2):
            neighbor = index.get((subject, night, frame + delta * SAMPLES))
            # Do not bridge a missing or unusable intermediate epoch.
            intermediate = index.get((subject, night, frame + int(np.sign(delta)) * SAMPLES))
            neighbors.extend(neighbor[4] if neighbor and intermediate
                             and eligible(neighbor) and eligible(intermediate)
                             else [np.nan] * len(FEATURES))
        out.append(np.concatenate([values, neighbors]))
    return np.asarray(out)

def split_subjects(rows):
    groups = np.asarray([r[0] for r in rows])
    y = np.asarray([r[3] for r in rows])
    if len(set(groups)) < 15:
        raise ValueError("Need at least 15 distinct subjects for technical three-way split")
    dev, test = next(GroupShuffleSplit(n_splits=1, test_size=.25,
                    random_state=SEED).split(groups, y, groups))
    train_local, calibration_local = next(GroupShuffleSplit(n_splits=1,
        test_size=.33, random_state=SEED+1).split(groups[dev], y[dev], groups[dev]))
    train, calibration = dev[train_local], dev[calibration_local]
    sets = [set(groups[i]) for i in (train, calibration, test)]
    assert not any(sets[i] & sets[j] for i in range(3) for j in range(i+1, 3))
    for ix in (train, calibration, test):
        if set(y[ix]) != set(LABELS):
            raise ValueError("All four labels required in each fixed subject split")
    return train, calibration, test

def temperature_scale(prob, temperature):
    logits = np.log(np.clip(prob, 1e-12, 1)) / temperature
    logits -= logits.max(axis=1, keepdims=True)
    exp = np.exp(logits)
    return exp / exp.sum(axis=1, keepdims=True)

def evaluate(y, prob, classes, usable):
    pred = classes[prob.argmax(axis=1)]
    confidence = prob.max(axis=1)
    result = []
    for threshold in THRESHOLDS:
        accept = usable & (confidence >= threshold)
        matrix = confusion_matrix(y[accept], pred[accept], labels=LABELS)
        result.append({"threshold": threshold, "coverage": float(accept.mean()),
            "accepted_epochs": int(accept.sum()),
            "accepted_accuracy": float(accuracy_score(y[accept], pred[accept])) if accept.any() else None,
            "confusion_accepted": matrix.tolist(),
            "recall_including_abstentions": {
                label: float(matrix[i, i] / (y == label).sum()) if (y == label).any() else None
                for i, label in enumerate(LABELS)}})
    return result

def run(rows, synthetic=False):
    if not rows:
        raise ValueError("No labeled data")
    train, cal, test = split_subjects(rows)
    y = np.asarray([r[3] for r in rows])
    groups = np.asarray([r[0] for r in rows])
    usable = np.asarray([eligible(r) for r in rows], dtype=bool)
    train_good, cal_good = train[usable[train]], cal[usable[cal]]
    if any(set(y[i]) != set(LABELS) for i in (train_good, cal_good)):
        raise ValueError("Quality gate removed a required training/calibration stage")
    report = {"status": "synthetic_only" if synthetic else "research_only_not_validated_for_home_iphone",
              "subject_counts": dict(zip(("train","calibration","test"),
                 [len(set(groups[i])) for i in (train,cal,test)])),
              "test_epochs": len(test), "usable_test_fraction": float(usable[test].mean()),
              "quality_limits_research_only": QUALITY_LIMITS, "models": {}}
    for name, x in (("single_epoch", np.asarray([r[4] for r in rows])),
                    ("five_epoch_context", contextual_features(rows))):
        model = make_pipeline(SimpleImputer(strategy="constant", fill_value=0, add_indicator=True),
                              StandardScaler(), LogisticRegression(max_iter=1000,
                              class_weight="balanced", random_state=SEED))
        model.fit(x[train_good], y[train_good])
        cp = model.predict_proba(x[cal_good])
        candidates = np.geomspace(.25, 4, 33)
        temp = min(candidates, key=lambda t: log_loss(y[cal_good],
                   temperature_scale(cp,t), labels=model.classes_))
        p = temperature_scale(model.predict_proba(x[test]),temp)
        pred = model.classes_[p.argmax(axis=1)]
        report["models"][name] = {
            "temperature_calibration_only": float(temp),
            "all_epoch_accuracy": float(accuracy_score(y[test],pred)),
            "all_epoch_balanced_accuracy": float(balanced_accuracy_score(y[test],pred)),
            "all_epoch_macro_f1": float(f1_score(y[test],pred,labels=LABELS,average="macro")),
            "selective_test": evaluate(y[test],p,model.classes_,usable[test])}
    return report

def self_test():
    rows = [(str(s),"fixture",i*SAMPLES,label,
        [.01+i*.01,.01,0,10+i,0.2,.3]) for s in range(20)
        for i,label in enumerate(LABELS)]
    r = run(rows, synthetic=True)
    assert sum(r["subject_counts"].values()) == 20
    assert r["status"] == "synthetic_only"
    assert np.isnan(contextual_features([rows[0],rows[2]])[0,6:]).all()
    silent = ("0","fixture",0,"wake",[0,0,0,0,0,np.nan])
    assert not eligible(silent)
    print("Synthetic three-way split, gap handling and quality checks passed; no physiological accuracy measured.")

if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--manifest",type=Path)
    p.add_argument("--self-test",action="store_true")
    args = p.parse_args()
    if args.self_test:
        self_test()
    elif args.manifest:
        print(json.dumps(run(read_manifest(args.manifest)),indent=2,allow_nan=False))
    else:
        p.error("provide --manifest or --self-test")
