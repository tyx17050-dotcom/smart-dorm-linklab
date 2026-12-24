# LinkLab push-to-GitHub script (init / commit / push)
# Usage (PowerShell):
#   powershell -ExecutionPolicy Bypass -File scripts\push-to-github.ps1
#   powershell -ExecutionPolicy Bypass -File scripts\push-to-github.ps1 -Message "feat: xxx"
# Requires: git in PATH, GitHub repo created in advance, credentials configured
#           (git credential manager / PAT) for the target account.
param(
  [string]$Remote = "https://github.com/tyx17050-dotcom/smart-dorm-linklab.git",
  [string]$Branch = "main",
  [string]$Message = "",
  [string]$UserName = "tyx17050-dotcom",
  [string]$UserEmail = "tyx17050@gmail.com"
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$git = Get-Command git -ErrorAction SilentlyContinue
if (-not $git) { throw "git not found in PATH" }

function Invoke-Git([string[]]$gitArgs, [switch]$AllowFail) {
  & git @gitArgs
  if ($LASTEXITCODE -ne 0 -and -not $AllowFail) { throw "git $($gitArgs -join ' ') failed" }
}

if (-not (Test-Path (Join-Path $root ".git"))) {
  Write-Host "[info] git init -b $Branch"
  Invoke-Git @("init", "-b", $Branch)
}
Invoke-Git @("config", "user.name", $UserName)
Invoke-Git @("config", "user.email", $UserEmail)

if (-not $Message) {
  $Message = "feat: LinkLab smart dorm linkage app (HarmonyOS ArkTS)"
}

Invoke-Git @("add", "-A")
$status = & git status --porcelain
if (-not $status) {
  Write-Host "[info] nothing to commit"
} else {
  Invoke-Git @("commit", "-m", $Message)
}

$hasRemote = & git remote
if ($hasRemote -notcontains "origin") {
  Invoke-Git @("remote", "add", "origin", $Remote)
} else {
  Invoke-Git @("remote", "set-url", "origin", $Remote)
}

Write-Host "[info] pushing to $Remote ($Branch) ..."
Invoke-Git @("push", "-u", "origin", $Branch)
Write-Host "[done] pushed. Commit: $(& git rev-parse --short HEAD)"
