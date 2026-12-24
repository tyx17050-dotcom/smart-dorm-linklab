# LinkLab 自动化截图脚本
# 用法：在 PowerShell 中运行本脚本
# 前置：已执行 scripts/build-and-test.ps1，模拟器已启动
# 输出：docs/screenshots/*.jpeg（按真实操作顺序截取）
param(
  [string]$Hdc = "",
  [string]$Device = "",
  [string]$Hap = ""
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
if (-not $Hap) { $Hap = Join-Path $root "entry\build\default\outputs\default\entry-default-unsigned.hap" }
if (-not $Hdc) {
  $candidates = @(
    "C:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe",
    "D:\DevEco  Studio\DevEco\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe",
    (Join-Path $env:LOCALAPPDATA "Huawei\Sdk\default\openharmony\toolchains\hdc.exe")
  )
  $Hdc = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $Hdc -or -not (Test-Path $Hdc)) { throw "hdc.exe not found. Pass -Hdc <path>." }
if (-not $Device) {
  $lines = & $Hdc list targets 2>$null | Where-Object { $_ -and $_.Trim() -ne "" -and $_ -notmatch "Empty" }
  if ($lines) { $Device = ($lines | Select-Object -First 1).Trim() }
}
if (-not $Device) { throw "No device/emulator detected. Start the HarmonyOS emulator first." }
Write-Host "[info] hdc   = $Hdc"
Write-Host "[info] device= $Device"

$OutDir = Join-Path $root "docs\screenshots"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# hdc writes progress to stderr in some versions; collect it safely without aborting the script
function Invoke-Hdc([string[]]$hdcArgs) {
  $old = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  try {
    $out = & $Hdc -t $Device @hdcArgs 2>&1 | Out-String
  } finally {
    $ErrorActionPreference = $old
  }
  return $out
}
function Tap([int]$x, [int]$y) {
  Invoke-Hdc @("shell", "uitest", "uiInput", "click", "$x", "$y") | Out-Null
  Start-Sleep -Milliseconds 450
}
function Swipe([int]$x1, [int]$y1, [int]$x2, [int]$y2) {
  Invoke-Hdc @("shell", "uitest", "uiInput", "swipe", "$x1", "$y1", "$x2", "$y2", "600") | Out-Null
  Start-Sleep -Milliseconds 550
}
function Shot([string]$name) {
  $remote = "/data/local/tmp/linklab_shot.jpeg"
  Invoke-Hdc @("shell", "snapshot_display -f $remote") | Out-Null
  $local = Join-Path $OutDir ($name + ".jpeg")
  Invoke-Hdc @("file", "recv", $remote, $local) | Out-Null
  Write-Host "[shot] $name"
  Start-Sleep -Milliseconds 250
}

if (-not (Test-Path $Hap)) { throw "HAP not found: $Hap. Run scripts\build-and-test.ps1 first." }

Write-Host "[1/6] Reinstalling app for a clean first-launch state ..."
Invoke-Hdc @("uninstall", "com.tyx.linklab") | Out-Null
$installOut = Invoke-Hdc @("install", $Hap)
if ($installOut -match "Fail|error|failed") { throw "Install failed: $installOut" }
Invoke-Hdc @("shell", "aa start -a EntryAbility -b com.tyx.linklab") | Out-Null
Start-Sleep -Seconds 5

Write-Host "[2/6] Capture dashboard and run engine ..."
Shot "01-dashboard"
Tap 630 827
Start-Sleep -Milliseconds 1600
Shot "02-dashboard-after-run"

Write-Host "[3/6] Capture execution log with conflict arbitration ..."
Tap 788 2600
Start-Sleep -Milliseconds 1200
Shot "03-logs-conflict"

Write-Host "[4/6] Capture rules, rule editor and new rule ..."
Tap 472 2600
Start-Sleep -Milliseconds 1000
Shot "04-rules"
Tap 1043 398
Start-Sleep -Milliseconds 1300
Shot "05-rule-editor"
Tap 882 2588
Start-Sleep -Milliseconds 1400
Shot "06-rules-after-create"
Swipe 630 2250 630 800
Swipe 630 2250 630 800
Shot "07-rules-custom-bottom"

Write-Host "[5/6] Capture scenarios and afternoon conflict run ..."
Tap 1102 2600
Start-Sleep -Milliseconds 1100
Shot "08-scenarios"
Tap 630 1297
Start-Sleep -Milliseconds 1800
Shot "09-dashboard-afternoon-conflict"
Tap 788 2600
Start-Sleep -Milliseconds 1100
Shot "10-logs-priority-conflict"

Write-Host "[6/6] Force-stop and relaunch to verify persistence ..."
Invoke-Hdc @("shell", "aa force-stop com.tyx.linklab") | Out-Null
Start-Sleep -Seconds 2
Invoke-Hdc @("shell", "aa start -a EntryAbility -b com.tyx.linklab") | Out-Null
Start-Sleep -Seconds 5
Shot "11-restored-dashboard"
Tap 788 2600
Start-Sleep -Milliseconds 1100
Shot "12-restored-logs"
Write-Host "[done] Screenshots saved to $OutDir"
