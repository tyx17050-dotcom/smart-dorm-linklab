# LinkLab one-click build + local unit test
# Usage (PowerShell):  powershell -ExecutionPolicy Bypass -File scripts\build-and-test.ps1
# Steps: ohpm install -> hvigor assembleHap (debug) -> hypium local unit tests
# Output: entry\build\default\outputs\default\entry-default-unsigned.hap
#         docs\test-results\unit-test-result.txt
param(
  [string]$DevEcoHome = "",
  [string]$Product = "default",
  [string]$Module = "entry"
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# --- locate DevEco Studio (provides hvigor / node / ohpm / jbr / sdk) ---
if (-not $DevEcoHome) {
  $candidates = @(
    "D:\DevEco  Studio\DevEco\DevEco Studio",
    "C:\Program Files\Huawei\DevEco Studio",
    $env:DEVECO_HOME
  )
  $DevEcoHome = $candidates | Where-Object { $_ -and (Test-Path (Join-Path $_ "tools\hvigor\bin\hvigorw.bat")) } | Select-Object -First 1
}
if (-not $DevEcoHome -or -not (Test-Path (Join-Path $DevEcoHome "tools\hvigor\bin\hvigorw.bat"))) {
  throw "DevEco Studio not found. Pass -DevEcoHome <path to DevEco Studio folder>."
}
Write-Host "[info] DevEco = $DevEcoHome"

$hvigorw = Join-Path $DevEcoHome "tools\hvigor\bin\hvigorw.bat"
$ohpm = Join-Path $DevEcoHome "tools\ohpm\bin\ohpm.bat"
$nodeHome = Join-Path $DevEcoHome "tools\node"
$javaHome = Join-Path $DevEcoHome "jbr"
$sdkHome = Join-Path $DevEcoHome "sdk"

$env:DEVECO_SDK_HOME = $sdkHome
$env:NODE_HOME = $nodeHome
$env:JAVA_HOME = $javaHome
$env:PATH = @(
  $nodeHome,
  (Join-Path $javaHome "bin"),
  (Split-Path $ohpm),
  (Split-Path $hvigorw),
  $env:PATH
) -join ";"

function Invoke-Step([string]$title, [string]$file, [string[]]$arguments) {
  Write-Host ""
  Write-Host "[step] $title"
  & $file @arguments
  if ($LASTEXITCODE -ne 0) { throw "$title failed (exit code $LASTEXITCODE)" }
}

# --- 1. dependencies ---
if (Test-Path $ohpm) {
  Invoke-Step "ohpm install" $ohpm @("install", "--all")
}

# --- 2. assemble HAP ---
$buildArgs = @(
  "assembleHap",
  "--mode", "module",
  "-p", "product=$Product",
  "-p", "module=$Module@default",
  "-p", "buildMode=debug",
  "--no-daemon"
)
Invoke-Step "assembleHap" $hvigorw $buildArgs

$hap = Join-Path $root "entry\build\default\outputs\default\entry-default-unsigned.hap"
if (-not (Test-Path $hap)) { throw "HAP not generated: $hap" }
$hapFile = Get-Item $hap
Write-Host "[ok] HAP = $($hapFile.FullName) ($([math]::Round($hapFile.Length / 1KB, 1)) KB)"

# --- 3. local unit tests (Hypium) ---
$testArgs = @(
  "test",
  "--mode", "module",
  "-p", "product=$Product",
  "-p", "module=$Module@default",
  "-p", "isLocalTest=true",
  "-p", "isOhosTest=false",
  "--no-daemon"
)
Invoke-Step "local unit tests" $hvigorw $testArgs

$resultFile = Join-Path $root "entry\.test\default\intermediates\test\coverage_data\test_result.txt"
if (-not (Test-Path $resultFile)) { throw "Test result not found: $resultFile" }

$outDir = Join-Path $root "docs\test-results"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$summaryFile = Join-Path $outDir "unit-test-result.txt"
Copy-Item $resultFile $summaryFile -Force

$summaryLine = Select-String -Path $resultFile -Pattern "Tests run:" | Select-Object -Last 1
if ($summaryLine) {
  Write-Host "[ok] $($summaryLine.Line.Trim())"
  if ($summaryLine.Line -match "Failure:\s*([1-9]\d*)" -or $summaryLine.Line -match "Error:\s*([1-9]\d*)") {
    throw "Unit tests reported failures, see $summaryFile"
  }
} else {
  Write-Host "[warn] No 'Tests run:' summary line found, see $summaryFile"
}
Write-Host "[done] Build + test finished. Result copied to $summaryFile"
