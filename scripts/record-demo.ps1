# LinkLab 自动演示录屏脚本
# 用法：powershell -ExecutionPolicy Bypass -File scripts\record-demo.ps1
# 原理：模拟器镜像未提供 screenrecord，因此改为在设备端后台循环调用
#       snapshot_display 连续抓帧（约 4~6 fps，存到 /data/local/tmp/llframes），
#       主机端只用 uitest 驱动应用；结束后 tar 打包取回，用 ffmpeg 合成 MP4。
# 依赖：设备端 /bin/tar；主机端 ffmpeg（PATH 中）或 python imageio-ffmpeg（pip install imageio-ffmpeg）
# 输出：docs/demo/linklab-demo.mp4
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

$OutDir = Join-Path $root "docs\demo"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$OutFile = Join-Path $OutDir "linklab-demo.mp4"

$RemoteDir = "/data/local/tmp/llframes"
$RemoteTar = "/data/local/tmp/llframes.tar"
$RemoteStop = "/data/local/tmp/llstop"

# collect stdout+stderr without letting native stderr abort the script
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
  Start-Sleep -Milliseconds 500
}
function Swipe([int]$x1, [int]$y1, [int]$x2, [int]$y2) {
  Invoke-Hdc @("shell", "uitest", "uiInput", "swipe", "$x1", "$y1", "$x2", "$y2", "600") | Out-Null
  Start-Sleep -Milliseconds 600
}

if (-not (Test-Path $Hap)) { throw "HAP not found: $Hap. Run scripts\build-and-test.ps1 first." }

# --- 1. clean install & launch ---
Write-Host "[record] Reinstalling app for a clean state ..."
Invoke-Hdc @("uninstall", "com.tyx.linklab") | Out-Null
$installOut = Invoke-Hdc @("install", $Hap)
if ($installOut -match "Fail|error|failed") { throw "Install failed: $installOut" }

Invoke-Hdc @("shell", "aa start -a EntryAbility -b com.tyx.linklab") | Out-Null
Start-Sleep -Seconds 5

# --- 2. start device-side frame capture loop ---
Invoke-Hdc @("shell", "rm -rf $RemoteDir $RemoteTar $RemoteStop; mkdir -p $RemoteDir") | Out-Null
# 把抓帧循环写成独立脚本送到设备端执行，避免多层引号/转义问题
$loopScript = @"
#!/system/bin/sh
i=0
while [ ! -f $RemoteStop ]; do
  snapshot_display -f $RemoteDir/f`$i.jpeg >/dev/null 2>&1
  i=`$((i+1))
done
"@
$loopScript = $loopScript -replace "`r`n", "`n"
$localLoop = Join-Path $env:TEMP "linklab_capture_loop.sh"
[System.IO.File]::WriteAllText($localLoop, $loopScript, (New-Object System.Text.UTF8Encoding($false)))
Invoke-Hdc @("file", "send", $localLoop, "/data/local/tmp/llloop.sh") | Out-Null
Invoke-Hdc @("shell", "nohup sh /data/local/tmp/llloop.sh >/dev/null 2>&1 &") | Out-Null
$sw = [System.Diagnostics.Stopwatch]::StartNew()
Start-Sleep -Milliseconds 1200

# --- 3. scripted demo flow (mirrors the report chapters) ---
Write-Host "[record] Running scripted demo flow ..."
Tap 630 827                      # evaluate rules
Start-Sleep -Milliseconds 2600
Tap 788 2600                     # logs tab (conflict arbitration)
Start-Sleep -Milliseconds 2400
Tap 472 2600                     # rules tab
Start-Sleep -Milliseconds 2400
Tap 1043 398                     # new rule
Start-Sleep -Milliseconds 2400
Tap 882 2588                     # save rule
Start-Sleep -Milliseconds 1900
Swipe 630 2250 630 800
Swipe 630 2250 630 800
Start-Sleep -Milliseconds 1700
Tap 1102 2600                    # scenarios tab
Start-Sleep -Milliseconds 2400
Tap 630 1297                     # load & run "afternoon empty dorm"
Start-Sleep -Milliseconds 3000
Tap 788 2600                     # logs tab
Start-Sleep -Milliseconds 3000
Invoke-Hdc @("shell", "aa force-stop com.tyx.linklab") | Out-Null
Start-Sleep -Milliseconds 2500
Invoke-Hdc @("shell", "aa start -a EntryAbility -b com.tyx.linklab") | Out-Null
Start-Sleep -Seconds 5
Tap 788 2600                     # restored logs
Start-Sleep -Milliseconds 2800

# --- 4. stop loop & collect frames ---
Invoke-Hdc @("shell", "touch $RemoteStop") | Out-Null
Start-Sleep -Milliseconds 1500
$sw.Stop()
$elapsed = [math]::Max($sw.Elapsed.TotalSeconds, 1)

$FrameDir = Join-Path $env:TEMP ("linklab_frames_" + (Get-Date -Format "yyyyMMddHHmmss"))
New-Item -ItemType Directory -Force -Path $FrameDir | Out-Null
$tarLocal = Join-Path $FrameDir "frames.tar"
Invoke-Hdc @("shell", "tar -cf $RemoteTar -C $RemoteDir .") | Out-Null
Invoke-Hdc @("file", "recv", $RemoteTar, $tarLocal) | Out-Null
if (-not (Test-Path $tarLocal)) { throw "Failed to fetch frames archive from device" }

$tarExe = (Get-Command tar -ErrorAction SilentlyContinue).Source
if (-not $tarExe) { throw "tar.exe not found on host (needed to unpack frames)" }
& $tarExe -xf $tarLocal -C $FrameDir
if ($LASTEXITCODE -ne 0) { throw "Failed to unpack frames archive" }

$frames = (Get-ChildItem $FrameDir -Filter "f*.jpeg" | Measure-Object).Count
if ($frames -lt 10) { throw "Too few frames captured ($frames); check emulator screen state" }
$fps = [math]::Round($frames / $elapsed, 2)
if ($fps -lt 1) { $fps = 1 }
Write-Host "[record] frames=$frames elapsed=$([math]::Round($elapsed,1))s fps=$fps"

# --- 5. locate ffmpeg ---
$ffmpeg = ""
$cmd = Get-Command ffmpeg -ErrorAction SilentlyContinue
if ($cmd) { $ffmpeg = $cmd.Source }
if (-not $ffmpeg) {
  try {
    $py = & python -c "import imageio_ffmpeg,sys; sys.stdout.write(imageio_ffmpeg.get_ffmpeg_exe())" 2>$null
    if ($py -and (Test-Path $py)) { $ffmpeg = $py }
  } catch { }
}
if (-not $ffmpeg) {
  # search common imageio-ffmpeg install locations (pip install imageio-ffmpeg)
  $patterns = @(
    (Join-Path $env:USERPROFILE ".workbuddy\binaries\python\versions\*\Lib\site-packages\imageio_ffmpeg\binaries\ffmpeg*.exe"),
    (Join-Path $env:LOCALAPPDATA "Programs\Python\Python*\Lib\site-packages\imageio_ffmpeg\binaries\ffmpeg*.exe"),
    (Join-Path $env:APPDATA "Python\Python*\site-packages\imageio_ffmpeg\binaries\ffmpeg*.exe")
  )
  foreach ($pattern in $patterns) {
    $hit = Get-ChildItem -Path $pattern -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($hit) { $ffmpeg = $hit.FullName; break }
  }
}
if (-not $ffmpeg) {
  Write-Host "[record] ffmpeg not found. Frames kept at $FrameDir"
  Write-Host "[record] Install with: pip install imageio-ffmpeg (or put ffmpeg.exe in PATH), then re-run."
  throw "ffmpeg not found"
}

# --- 6. encode MP4 ---
$inputPattern = Join-Path $FrameDir "f%d.jpeg"
& $ffmpeg -y -hide_banner -loglevel error -framerate $fps -start_number 0 -i $inputPattern -vf "scale=630:-2" -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p -movflags +faststart $OutFile
if ($LASTEXITCODE -ne 0) { throw "ffmpeg encode failed" }

# --- 7. cleanup ---
if (Test-Path $FrameDir) { Remove-Item -Recurse -Force $FrameDir }
if (Test-Path $localLoop) { Remove-Item -Force $localLoop }
Invoke-Hdc @("shell", "rm -rf $RemoteDir $RemoteTar $RemoteStop /data/local/tmp/llloop.sh") | Out-Null
Write-Host "[done] Demo video saved to $OutFile"
