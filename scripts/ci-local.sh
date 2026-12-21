#!/usr/bin/env bash
# Local release gate: runs every machine check of this repo on the developer's machine.
# There is no hosted CI; run this before every push. Exits non-zero on the first failure.
# Needs: bash 4+, python3, and docker (or native shellcheck).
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

step "installer regression"
bash scripts/test-install.sh | tail -1

step "shellcheck"
SH_FILES="scripts/install.sh scripts/test-install.sh scripts/ci-local.sh"
if command -v shellcheck >/dev/null 2>&1; then
  # shellcheck disable=SC2086
  shellcheck $SH_FILES
elif command -v docker >/dev/null 2>&1; then
  # shellcheck disable=SC2086
  docker run --rm -v "$PWD":/mnt:ro -w /mnt koalaman/shellcheck:v0.10.0 $SH_FILES
else
  echo "FAIL: need shellcheck or docker" >&2; exit 1
fi
echo "shellcheck: clean"

step "bash 3.2 guard (macOS default shell)"
if command -v docker >/dev/null 2>&1; then
  out=$(docker run --rm -v "$PWD":/mnt:ro bash:3.2 bash /mnt/scripts/install.sh help 2>&1 || true)
  case "$out" in *"needs bash 4 or newer"*) echo "guard: clear error on bash 3.2";; *) echo "FAIL: no clear error on bash 3.2: $out" >&2; exit 1;; esac
else
  echo "NOT VERIFIED: docker unavailable"
fi

printf '\nci-local: all checks passed\n'
