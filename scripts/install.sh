#!/usr/bin/env bash
# codecraft-skills installer: a thin wrapper around the shared skills-installer (tools/installer, a git
# submodule), configured by installer.conf at the repository root. Runs on bash 3.2 or newer.
#
# Usage:
#   scripts/install.sh [install|uninstall|doctor] [--agents a[,b]] [--skills a,b,c]
#                      [--project|--global] [--copy|--symlink] [--force] [--dry-run]
#
# Agents: opencode (default; ~/.agents/skills), claude (~/.claude/skills), codex, pi, cursor, aider.
# --target <agent> is the 1.x spelling of --agents and is still accepted.
# Exit codes: 0 ok; 1 usage error or doctor found problems; 2 a target that is not ours was refused
# (nothing changed) or a locally modified copy was skipped (rerun with --force).
# Full option list and ownership rules: tools/installer/README.md
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
I="$ROOT/tools/installer/install.sh"
if [ ! -f "$I" ]; then
  # Cloned without --recurse-submodules: fetch the installer once.
  if ! git -C "$ROOT" submodule update --init tools/installer >&2 || [ ! -f "$I" ]; then
    echo "installer missing: run 'git submodule update --init' in $ROOT (needs network access)" >&2
    exit 1
  fi
fi
agents=0
for a in "$@"; do
  shift
  case $a in
    --target) a=--agents; agents=1;;
    --agents) agents=1;;
  esac
  set -- "$@" "$a"
done
if [ "$agents" = 0 ]; then set -- "$@" --agents opencode; fi
exec bash "$I" --repo "$ROOT" "$@"
