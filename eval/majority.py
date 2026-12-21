#!/usr/bin/env python3
"""Canonical baseline score: majority vote across k independent prediction passes.

A positive probe counts when at least a strict majority of the passes match
its label; a negative probe counts as rejected when a strict majority answer
NONE. This is the rule behind `baseline_positive` / `baseline_negative` in
eval/BASELINE.md; scripts/check_skills.py recomputes it from the files named
on the `baseline_passes` line there.

Usage: python3 majority.py predictions/pred_d.tsv predictions/pred_e.tsv predictions/pred_f.tsv
       python3 majority.py --against predictions/pred_g.tsv predictions/pred_{d,e,f}.tsv
`--against FILE` also reports how many probes FILE answers like the majority.
Stdlib only. Reporting tool: exit code is 0 unless arguments are missing.
"""
import sys
from collections import Counter
from pathlib import Path

EVAL = Path(__file__).resolve().parent


def load_rows():
    rows = []
    for line in (EVAL / "queries.tsv").read_text(encoding="utf-8").splitlines():
        if line.strip():
            parts = line.split("\t")
            rows.append((parts[0], parts[1].strip()))
    return rows


def load_preds(path):
    preds = {}
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        parts = line.split("\t")
        if len(parts) >= 2 and parts[0].strip():
            preds[parts[0].strip()] = parts[1].strip()
    return preds


def score(paths):
    """Return ((pos_hits, pos_total), (neg_rejected, neg_total), misses, leaks)."""
    rows = load_rows()
    passes = [load_preds(p) for p in paths]
    need = len(passes) // 2 + 1
    hits = rejected = pos = neg = 0
    misses, leaks = [], []
    for qid, label in rows:
        votes = Counter(p.get(qid, "?missing") for p in passes)
        top, top_n = votes.most_common(1)[0]
        verdict = top if top_n >= need else "NO-MAJORITY"
        if label == "NONE":
            neg += 1
            if votes["NONE"] >= need:
                rejected += 1
            else:
                leaks.append((qid, verdict))
        else:
            pos += 1
            if votes[label] >= need:
                hits += 1
            else:
                misses.append((qid, label, verdict))
    return (hits, pos), (rejected, neg), misses, leaks


def agreement(paths, other):
    """Probes where `other` gives the same answer as the strict majority of `paths`."""
    passes = [load_preds(p) for p in paths]
    need = len(passes) // 2 + 1
    ref = load_preds(other)
    same, differ = 0, []
    rows = load_rows()
    for qid, _label in rows:
        top, top_n = Counter(p.get(qid, "?missing") for p in passes).most_common(1)[0]
        if top_n >= need and ref.get(qid) == top:
            same += 1
        else:
            differ.append(qid)
    return same, len(rows), differ


def main():
    args = sys.argv[1:]
    against = None
    if args[:1] == ["--against"] and len(args) >= 3:
        against, args = args[1], args[2:]
    if not args or args[0].startswith("--"):
        print(__doc__)
        raise SystemExit(2)
    (hits, pos), (rejected, neg), misses, leaks = score(args)
    k = len(args)
    miss_txt = "; ".join(f"{q}: want {l}, got {v}" for q, l, v in misses) or "none"
    leak_txt = "; ".join(f"{q} -> {v}" for q, v in leaks) or "none"
    print(f"majority of {k}: positives {hits}/{pos} | misses: {miss_txt}")
    print(f"majority of {k}: negatives rejected {rejected}/{neg} | leaks: {leak_txt}")
    if against:
        same, total, differ = agreement(args, against)
        print(f"agreement of {Path(against).name} with the majority: {same}/{total} | differs: {', '.join(differ) or 'none'}")


if __name__ == "__main__":
    main()
