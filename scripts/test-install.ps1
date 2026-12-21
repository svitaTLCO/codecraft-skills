#Requires -Version 5.1
# Regression gate for scripts/install.ps1 in throwaway project dirs. The full contract is tested in
# tools/installer; this checks the wrapper: default agent, catalog size, drift, uninstall.
$ErrorActionPreference = 'Stop'
$script:installer = Join-Path $PSScriptRoot 'install.ps1'
$cand = Get-Command powershell.exe -ErrorAction SilentlyContinue
if (-not $cand) { $cand = Get-Command pwsh }
$script:exe = $cand.Source
$script:tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('codecraft-ps1-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $script:tempRoot | Out-Null
function Fail([string]$m) { Write-Host "FAIL: $m"; exit 1 }
function Invoke-Installer([string[]]$arglist, [string]$cwd) {
  $run = Start-Process -FilePath $script:exe -WorkingDirectory $cwd -Wait -PassThru -NoNewWindow `
    -RedirectStandardOutput (Join-Path $script:tempRoot 'stdout.log') `
    -RedirectStandardError (Join-Path $script:tempRoot 'stderr.log') `
    -ArgumentList (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $script:installer) + $arglist)
  return $run.ExitCode
}
try {
  $p = Join-Path $script:tempRoot 'c1'
  New-Item -ItemType Directory -Path $p | Out-Null
  $base = Join-Path $p '.opencode/skills'
  $rc = Invoke-Installer @('install', '-Project') $p
  if ($rc -ne 0) { Fail "install exit $rc" }
  if (@(Get-ChildItem -LiteralPath $base -Directory).Count -ne 11) { Fail 'default agent opencode did not receive 11 skills' }
  if (@(Get-ChildItem -LiteralPath $base -Recurse -File -Filter 'SKILL.md').Count -ne 11) { Fail 'SKILL.md files missing' }
  $rc = Invoke-Installer @('doctor', '-Project') $p
  if ($rc -ne 0) { Fail "doctor unhealthy after install (exit $rc)" }
  Write-Output 'ok: install places the 11 skills for the default agent; doctor healthy'

  Add-Content -LiteralPath (Join-Path $base 'refactor-calls/SKILL.md') -Value 'local edit'
  $rc = Invoke-Installer @('install', '-Agents', 'opencode', '-Project') $p
  if ($rc -ne 2) { Fail "modified copy: exit $rc, want 2" }
  $rc = Invoke-Installer @('install', '-Project', '-Force') $p
  if ($rc -ne 0) { Fail "-Force exit $rc" }
  $rc = Invoke-Installer @('uninstall', '-Project') $p
  if (@(Get-ChildItem -LiteralPath $base -Force).Count -ne 0) { Fail 'uninstall left files behind' }
  Write-Output 'ok: modified copies are kept (exit 2) until -Force; uninstall is clean'
  Write-Output 'test-install-ps1: all checks passed'
} finally {
  Remove-Item -LiteralPath $script:tempRoot -Recurse -Force -ErrorAction SilentlyContinue
}
