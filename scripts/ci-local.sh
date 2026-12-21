#!/usr/bin/env bash
# Local release gate: runs every machine check of this repo on the developer's machine.
# There is no hosted CI; run this before every push. Exits non-zero on the first failure.
# Needs: bash, python3, and docker (or native shellcheck and pwsh).
# Run it from WSL to also exercise Windows PowerShell 5.1 on the host.
# Semantic routing regression needs an LLM pass and stays a manual step (see AGENTS.md).
set -euo pipefail
cd "$(dirname "$0")/.."
step(){ printf '\n== %s\n' "$1"; }

if [ ! -f tools/installer/install.sh ]; then
  echo "FAIL: installer submodule missing (git submodule update --init)" >&2; exit 1
fi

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

step "installer regression (bash 3.2, the macOS default)"
if command -v docker >/dev/null 2>&1; then
  docker run --rm -v "$PWD":/mnt:ro bash:3.2 bash /mnt/scripts/test-install.sh | tail -1
else
  echo "NOT VERIFIED: docker unavailable"
fi

step "installer regression (PowerShell, pwsh)"
if command -v pwsh >/dev/null 2>&1; then
  pwsh -NoProfile -File scripts/test-install.ps1 | tail -1
elif command -v docker >/dev/null 2>&1; then
  docker run --rm -v "$PWD":/mnt:ro -w /mnt mcr.microsoft.com/powershell:lts-alpine-3.20 pwsh -NoProfile -File scripts/test-install.ps1 | tail -1
else
  echo "FAIL: need pwsh or docker" >&2; exit 1
fi

step "installer regression (Windows PowerShell 5.1 via WSL interop)"
if command -v powershell.exe >/dev/null 2>&1 && command -v wslpath >/dev/null 2>&1; then
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(wslpath -w "$PWD/scripts/test-install.ps1")" | tr -d '\r' | tail -1
else
  echo "NOT VERIFIED: no Windows host reachable (run this gate from WSL to cover Windows PowerShell 5.1)"
fi

printf '\nci-local: all checks passed\n'
