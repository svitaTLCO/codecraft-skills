#!/usr/bin/env bash
# Regression gate for scripts/install.sh: runs in throwaway HOME dirs and asserts exact effects.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
I="$ROOT/scripts/install.sh"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
ok(){ echo "ok: $1"; }; fail(){ echo "FAIL: $1" >&2; exit 1; }
run(){ rc=0; HOME="$H" bash "$I" "$@" >"$T/out" 2>"$T/err" || rc=$?; }

H="$T/h1"; mkdir -p "$H"
run install --target claude
[ "$rc" = 0 ] || fail "fresh install exit $rc"
[ "$(find "$H/.claude/skills" -name SKILL.md | wc -l)" = 11 ] || fail "fresh install did not place 11 skills"
[ "$(wc -l < "$H/.config/codecraft/claude.manifest.tsv")" = 11 ] || fail "manifest does not list 11 skills"
run doctor --target claude; [ "$rc" = 0 ] || fail "doctor unhealthy after fresh install"
run install --target claude
if [ "$rc" != 0 ] || [ "$(grep -c '^UNCHANGED' "$T/out")" != 11 ]; then fail "second run not idempotent"; fi
ok "fresh install, healthy doctor, idempotent second run"

rm "$H/.claude/skills/refactor-data/SKILL.md"
run install --target claude
[ "$rc" = 0 ] || fail "restore exit $rc"
[ -f "$H/.claude/skills/refactor-data/SKILL.md" ] || fail "missing file not restored by install"
grep -q '^UNCHANGED  refactor-data' "$T/out" && fail "missing file reported as UNCHANGED"
ok "install restores a file deleted after install"

echo "local edit" >> "$H/.claude/skills/refactor-calls/SKILL.md"
run install --target claude
[ "$rc" = 2 ] || fail "locally modified file: exit $rc, want 2"
grep -q '^DRIFTED  *refactor-calls' "$T/out" || fail "locally modified file not reported as DRIFTED"
grep -q "local edit" "$H/.claude/skills/refactor-calls/SKILL.md" || fail "local edit overwritten without --force"
run install --target claude --force
[ "$rc" = 0 ] || fail "--force exit $rc"
if grep -q "local edit" "$H/.claude/skills/refactor-calls/SKILL.md"; then fail "--force did not overwrite the drifted file"; fi
ok "drifted files are kept and reported (exit 2); --force overwrites"

H="$T/h2"; mkdir -p "$H/.agents/skills/refactor-data"
echo mine > "$H/.agents/skills/refactor-data/SKILL.md"
run install --target opencode --skills refactor-data
[ "$rc" = 2 ] || fail "unowned conflict: exit $rc, want 2"
[ "$(cat "$H/.agents/skills/refactor-data/SKILL.md")" = mine ] || fail "unowned file overwritten"
if [ -e "$H/.config/codecraft/opencode.manifest.tsv" ]; then fail "empty manifest left behind after a refused install"; fi
run install --target opencode --skills refactor-data --force
if [ "$rc" != 2 ] || [ "$(cat "$H/.agents/skills/refactor-data/SKILL.md")" != mine ]; then fail "--force overwrote an unowned file"; fi
ok "unowned files are never overwritten (exit 2, no empty manifest)"

H="$T/h3"; mkdir -p "$H"
run install --target claude --dry-run
[ "$rc" = 0 ] || fail "dry-run exit $rc"
if [ -e "$H/.claude" ] || [ -e "$H/.config" ]; then fail "dry-run wrote to disk"; fi
ok "dry-run writes nothing"

H="$T/h4"; mkdir -p "$H"
run install --target claude
echo "local edit" >> "$H/.claude/skills/refactor-calls/SKILL.md"
run uninstall --target claude
[ "$rc" = 0 ] || fail "uninstall exit $rc"
[ "$(find "$H/.claude/skills" -name SKILL.md | wc -l)" = 1 ] || fail "uninstall did not remove exactly the unmodified files"
[ -f "$H/.claude/skills/refactor-calls/SKILL.md" ] || fail "uninstall removed a locally modified file"
[ "$(wc -l < "$H/.config/codecraft/claude.manifest.tsv")" = 1 ] || fail "kept file is no longer tracked after uninstall"
run install --target claude --skills refactor-calls
[ "$rc" = 2 ] || fail "reinstall over a kept file: exit $rc, want 2 (DRIFTED)"
run install --target claude --skills refactor-calls --force
[ "$rc" = 0 ] || fail "reinstall --force over a kept file refused (exit $rc)"
if grep -q "local edit" "$H/.claude/skills/refactor-calls/SKILL.md"; then fail "--force did not restore the kept file"; fi
run uninstall --target claude
if [ -e "$H/.config/codecraft" ] || [ -e "$H/.claude/skills/refactor-calls" ]; then fail "clean uninstall left files or its config dir behind"; fi
ok "uninstall keeps local modifications tracked; --force reinstalls, then uninstall is clean"

run install --target bogus; [ "$rc" != 0 ] || fail "unknown target accepted"
run install --skills nosuch; [ "$rc" != 0 ] || fail "unknown skill accepted"
ok "invalid target or skill rejected"
echo "test-install: all checks passed"
