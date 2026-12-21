#!/usr/bin/env python3
"""Regenerate eval/semantic_input.txt: the complete closed-book grading input.

It holds the full inventory (names + descriptions) the model selects over,
followed by every probe from queries.tsv as "<query_id><TAB><text>" with the
label columns stripped. Run this whenever a description, item list or probe
changes so the grading pass measures current content, not a stale snapshot.
The printed sha256 identifies the input: record it in predictions/PROVENANCE.md
next to every prediction file generated from it.

Stdlib only: python3 build_input.py
"""
import hashlib
import re
from pathlib import Path

EVAL = Path(__file__).resolve().parent
ROOT = EVAL.parent
FRONTMATTER = re.compile(r"\A---\n(.*?)\n---\n", re.S)


def frontmatter(path: Path) -> dict:
    m = FRONTMATTER.match(path.read_text(encoding="utf-8"))
    if not m:
        return {}
    fm = {}
    for line in m.group(1).splitlines():
        key, sep, value = line.partition(":")
        if sep:
            fm[key.strip()] = value.strip()
    return fm


def main() -> None:
    blocks = []
    for skill_dir in sorted(ROOT.iterdir()):
        skill_md = skill_dir / "SKILL.md"
        if not skill_md.is_file():
            continue
        fm = frontmatter(skill_md)
        name = fm.get("name", skill_dir.name)
        desc = fm.get("description", "")
        blocks.append(f"{name}\n{desc}\n===SKILL===")
    probes = []
    for line in (EVAL / "queries.tsv").read_text(encoding="utf-8").splitlines():
        if line.strip():
            parts = line.split("\t")
            probes.append(f"{parts[0]}\t{parts[4]}")
    text = "\n".join(blocks) + "\n===QUERIES===\n" + "\n".join(probes) + "\n"
    out = EVAL / "semantic_input.txt"
    out.write_text(text, encoding="utf-8")
    digest = hashlib.sha256(text.encode("utf-8")).hexdigest()
    print(f"wrote {len(blocks)} skills + {len(probes)} unlabeled probes -> {out.relative_to(ROOT)}")
    print(f"input sha256: {digest}")


if __name__ == "__main__":
    main()
