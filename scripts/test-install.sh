#!/usr/bin/env bash
# Regression gate for scripts/install.sh: runs in throwaway HOME dirs and asserts exact effects.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
I="$ROOT/scripts/install.sh"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
ok(){ echo "ok: $1"; }; fail(){ echo "FAIL: $1" >&2; exit 1; }
run(){ rc=0; HOME="$H" bash "$I" "$@" >"$T/out" 2>"$T/err" || rc=$?; }
MAN=.codecraft-skills-manifest.tsv

H="$T/h1"; mkdir -p "$H"; D="$H/.claude/skills"
run install --target claude
[ "$rc" = 0 ] || fail "fresh install exit $rc"
[ "$(find "$D" -name SKILL.md | wc -l)" = 11 ] || fail "fresh install did not place 11 skills"
[ "$(find "$D" -mindepth 2 -type f | wc -l)" = 11 ] || fail "a skill directory gained something besides SKILL.md"
[ "$(wc -l < "$D/$MAN")" = 11 ] || fail "manifest does not list 11 skills"
run doctor --target claude; [ "$rc" = 0 ] || fail "doctor unhealthy after fresh install"
A=$(cd "$H" && find . -type f -exec cksum {} + | sort)
run install --target claude
if [ "$rc" != 0 ] || [ "$A" != "$(cd "$H" && find . -type f -exec cksum {} + | sort)" ]; then fail "second run not idempotent"; fi
ok "fresh install, healthy doctor, idempotent second run"

rm "$D/refactor-data/SKILL.md"
run doctor --target claude
if [ "$rc" != 1 ] || ! grep -q 'MISSING.*refactor-data' "$T/out"; then fail "deleted file not reported as MISSING by doctor"; fi
run install --target claude
[ "$rc" = 0 ] || fail "restore exit $rc"
[ -f "$D/refactor-data/SKILL.md" ] || fail "missing file not restored by install"
ok "install restores a file deleted after install"

echo "local edit" >> "$D/refactor-calls/SKILL.md"
run install --target claude
[ "$rc" = 2 ] || fail "locally modified file: exit $rc, want 2"
grep -q '^DRIFTED .*refactor-calls' "$T/out" || fail "locally modified file not reported as DRIFTED"
grep -q "local edit" "$D/refactor-calls/SKILL.md" || fail "local edit overwritten without --force"
run install --target claude --force
[ "$rc" = 0 ] || fail "--force exit $rc"
if grep -q "local edit" "$D/refactor-calls/SKILL.md"; then fail "--force did not overwrite the drifted file"; fi
ok "drifted files are kept and reported (exit 2); --force overwrites"

H="$T/h2"; mkdir -p "$H/.agents/skills/refactor-data"; D="$H/.agents/skills"
echo mine > "$D/refactor-data/SKILL.md"
run install --skills refactor-data,refactor-calls
[ "$rc" = 2 ] || fail "unowned conflict: exit $rc, want 2"
[ "$(cat "$D/refactor-data/SKILL.md")" = mine ] || fail "unowned file overwritten"
if [ -e "$D/$MAN" ] || [ -e "$D/refactor-calls" ]; then fail "a refused install changed something"; fi
run install --target opencode --skills refactor-data --force
if [ "$rc" != 2 ] || [ "$(cat "$D/refactor-data/SKILL.md")" != mine ]; then fail "--force overwrote an unowned file"; fi
ok "unowned files are never overwritten (exit 2, nothing changed); the default agent is opencode"

H="$T/h3"; mkdir -p "$H"
run install --target claude --dry-run
[ "$rc" = 0 ] || fail "dry-run exit $rc"
if [ -e "$H/.claude" ] || [ -e "$H/.config" ]; then fail "dry-run wrote to disk"; fi
ok "dry-run writes nothing"

H="$T/h4"; mkdir -p "$H"; D="$H/.claude/skills"
run install --target claude
echo "local edit" >> "$D/refactor-calls/SKILL.md"
run uninstall --target claude
[ "$rc" = 0 ] || fail "uninstall exit $rc"
[ "$(find "$D" -name SKILL.md | wc -l)" = 1 ] || fail "uninstall did not remove exactly the unmodified files"
[ -f "$D/refactor-calls/SKILL.md" ] || fail "uninstall removed a locally modified file"
[ "$(wc -l < "$D/$MAN")" = 1 ] || fail "kept file is no longer tracked after uninstall"
run install --target claude --skills refactor-calls
[ "$rc" = 2 ] || fail "reinstall over a kept file: exit $rc, want 2 (DRIFTED)"
run install --target claude --skills refactor-calls --force
[ "$rc" = 0 ] || fail "reinstall --force over a kept file refused (exit $rc)"
if grep -q "local edit" "$D/refactor-calls/SKILL.md"; then fail "--force did not restore the kept file"; fi
run uninstall --target claude
if [ -e "$D/$MAN" ] || [ -e "$D/refactor-calls" ]; then fail "clean uninstall left files or its manifest behind"; fi
ok "uninstall keeps local modifications tracked; --force reinstalls, then uninstall is clean"

# Upgrade from the 1.x installer: copies recorded in ~/.config/codecraft/<target>.manifest.tsv.
H="$T/h5"; D="$H/.agents/skills"; L="$H/.config/codecraft"; mkdir -p "$D" "$L"
if command -v sha256sum >/dev/null 2>&1; then sha(){ sha256sum "$1" | cut -d' ' -f1; }; else sha(){ shasum -a 256 "$1" | cut -d' ' -f1; }; fi
for s in refactor-data refactor-calls patterns-detect; do
  mkdir "$D/$s"; cp "$ROOT/$s/SKILL.md" "$D/$s/"
  printf '%s\t%s\t%s\n' "$s" "$D/$s/SKILL.md" "$(sha "$D/$s/SKILL.md")" >> "$L/opencode.manifest.tsv"
done
echo "local edit" >> "$D/refactor-calls/SKILL.md"
run doctor --skills refactor-data,refactor-calls,patterns-detect
if [ "$rc" != 1 ] || [ "$(grep -c '^OK' "$T/out")" != 2 ] || ! grep -q '^DRIFTED .*refactor-calls' "$T/out"; then fail "1.x installs not recognized by doctor"; fi
run install
[ "$rc" = 2 ] || fail "upgrade from 1.x: exit $rc, want 2 (one modified copy)"
[ "$(find "$D" -name SKILL.md | wc -l)" = 11 ] || fail "upgrade from 1.x did not complete the catalog"
grep -q "local edit" "$D/refactor-calls/SKILL.md" || fail "upgrade from 1.x overwrote a modified copy"
run install --force
[ "$rc" = 0 ] || fail "upgrade from 1.x: --force exit $rc"
if [ -e "$L" ]; then fail "1.x manifest directory not retired after the upgrade"; fi
run doctor; [ "$rc" = 0 ] || fail "doctor unhealthy after the upgrade"
ok "installs made by the 1.x installer are taken over; its manifest is retired"

H="$T/h6"; mkdir -p "$H"
run install --target bogus; [ "$rc" != 0 ] || fail "unknown target accepted"
run install --skills nosuch; [ "$rc" != 0 ] || fail "unknown skill accepted"
run install --skills scripts; [ "$rc" != 0 ] || fail "a directory that is not a skill was accepted"
run --help; if [ "$rc" != 0 ] || ! grep -q "Usage" "$T/out"; then fail "--help does not print usage"; fi
ok "invalid target or skill rejected; --help prints usage"

W="$T/nosub"; mkdir -p "$W/scripts"; cp "$ROOT/scripts/install.sh" "$W/scripts/"; cp "$ROOT/installer.conf" "$W/"
rc=0; HOME="$H" bash "$W/scripts/install.sh" install >/dev/null 2>"$T/err" || rc=$?
if [ "$rc" != 1 ] || ! grep -q "git submodule update --init" "$T/err"; then fail "missing installer submodule not reported (exit $rc)"; fi
ok "a checkout without the installer submodule says how to fetch it"
echo "test-install: all checks passed"
