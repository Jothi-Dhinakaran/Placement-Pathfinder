#!/usr/bin/env python3
"""Validate data/questions.csv and write assets/questions.json."""
import csv, json, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BRANCHES = ["CSE", "ECE", "EEE", "MECH", "PROD"]
MIN_COMMON, MIN_BRANCH = 5, 3
COLS = ["id", "branch", "topic", "question", "option_a", "option_b", "option_c", "option_d", "answer"]


def main():
    with open(ROOT / "data/questions.csv", newline="", encoding="utf-8-sig") as f:
        reader = csv.DictReader(f)
        if reader.fieldnames != COLS:
            sys.exit(f"Header must be: {','.join(COLS)}")
        rows = list(reader)
    errors, seen, out = [], set(), []
    for n, r in enumerate(rows, start=2):
        r = {k: (v or "").strip() for k, v in r.items() if k}
        opts = [r[f"option_{x}"] for x in "abcd"]
        if not r["id"] or r["id"] in seen:
            errors.append(f"row {n}: id missing or repeated")
        seen.add(r["id"])
        if r["branch"] not in BRANCHES + ["COMMON"]:
            errors.append(f"row {n}: unknown branch '{r['branch']}'")
        if not r["question"] or "" in opts or len(set(opts)) != 4:
            errors.append(f"row {n}: need a question and 4 different options")
        if r["answer"].upper() not in ["A", "B", "C", "D"]:
            errors.append(f"row {n}: answer must be A, B, C or D")
            continue
        out.append({"id": r["id"], "branch": r["branch"], "question": r["question"],
                    "options": opts, "answer": "ABCD".index(r["answer"].upper())})
    for b, need in [("COMMON", MIN_COMMON)] + [(b, MIN_BRANCH) for b in BRANCHES]:
        if sum(q["branch"] == b for q in out) < need:
            errors.append(f"{b}: needs at least {need} questions")
    if errors:
        sys.exit("\n".join(errors))
    (ROOT / "assets/questions.json").write_text(json.dumps(out, indent=1), encoding="utf-8")
    print(f"Wrote {len(out)} questions")


if __name__ == "__main__":
    main()
