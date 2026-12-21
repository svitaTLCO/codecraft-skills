#!/usr/bin/env bash
# Local release gate: runs every machine check of this repo on the developer's machine.
# There is no hosted CI; run this before every push. Exits non-zero on the first failure.
# Semantic routing regression needs an LLM pass and stays a manual step (see AGENTS.md).
set -euo pipefail
cd "$(dirname "$0")/.."
step(){ printf '\n== %s\n' "$1"; }

step "structure, cross-references, overlap floor, baseline consistency"
python3 scripts/check_skills.py | tail -1

step "content security"
python3 scripts/security_scan.py | tail -1

step "leading-word audit"
python3 scripts/leading_word_audit.py | tail -1

step "lexical routing floor (diagnostic)"
(cd eval && python3 lexsim.py | sed -n '1,2p')

printf '\nci-local: all checks passed\n'
