# 根据当前显示器自动换算候选字号
# 第一步：读取分辨率、缩放、逻辑高度
# 第二步：按 Mac 端基准换算成小狼毫的 font_point
# 第三步：写回 weasel.custom.yaml 并重新部署
#
# 基准：macOS 鼠须管 font_point 20，MacBook Air 13.6" 默认缩放（逻辑 1470x956）
# 换算：mac 点 = 逻辑像素；windows 点 = 1/3 逻辑像素的 4/3
#       pt = 20 * 逻辑高度 / 956 * 0.75
#       100% 缩放时再乘 0.85（系统 UI 未放大，候选字按比例会偏大）
param(
    [int]$FontPoint = 0,
    [switch]$NoRestart
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$RefPoint = 20
$RefHeight = 956
$MacWinRatio = 0.75

$RimeDir = if ($env:RIME_DIR) { $env:RIME_DIR } else { Join-Path $env:APPDATA 'Rime' }
$CfgPath = Join-Path $RimeDir 'weasel.custom.yaml'
if (-not (Test-Path $CfgPath)) { throw "找不到 $CfgPath，先跑一次 install.ps1" }

Add-Type -AssemblyName System.Windows.Forms

$bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$adapter = Get-CimInstance Win32_VideoController |
    Where-Object { $_.CurrentVerticalResolution } |
    Select-Object -First 1
$physicalH = $adapter.CurrentVerticalResolution
$dpi = (Get-ItemProperty 'HKCU:\Control Panel\Desktop\WindowMetrics' -ErrorAction SilentlyContinue).AppliedDPI
if (-not $dpi) { $dpi = 96 }

# DPI 感知的进程拿到的是物理像素，要换算成逻辑高度；未感知的本身就是逻辑像素
if ($physicalH -and [math]::Abs($bounds.Height - $physicalH) -lt ($physicalH * 0.05)) {
    $logicalH = [int]($bounds.Height * 96 / $dpi)
    $physicalW = $adapter.CurrentHorizontalResolution
    $physicalHShown = $physicalH
} else {
    $logicalH = [int]$bounds.Height
    $physicalW = [int]($bounds.Width * $dpi / 96)
    $physicalHShown = [int]($bounds.Height * $dpi / 96)
}

if ($FontPoint -gt 0) {
    $pt = $FontPoint
} else {
    $pt = [int][math]::Round($RefPoint * $logicalH / $RefHeight * $MacWinRatio)
    # 100% 缩放时系统 UI 本身没放大，按屏高比例算出的字会偏大，再收一档
    if ($dpi -lt 110) { $pt = [int][math]::Round($pt * 0.85) }
}
$labelPt = [int][math]::Round($pt * 13 / 20)

Write-Host ("显示器: {0}x{1} 物理像素, 缩放 {2}%, 逻辑高度 {3}" -f $physicalW, $physicalHShown, ($dpi * 100 / 96), $logicalH)
Write-Host ("换算字号: font_point={0}, label/comment={1}" -f $pt, $labelPt)

$cfg = [IO.File]::ReadAllText($CfgPath)
$cfg = $cfg -replace '("style/font_point":\s*)\d+', "`${1}$pt"
$cfg = $cfg -replace '("style/label_font_point":\s*)\d+', "`${1}$labelPt"
$cfg = $cfg -replace '("style/comment_font_point":\s*)\d+', "`${1}$labelPt"
[IO.File]::WriteAllText($CfgPath, $cfg, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "已写入 $CfgPath"

$weaselDir = Get-ChildItem (Join-Path $env:ProgramFiles 'Rime') -Filter 'weasel-*' -Directory -ErrorAction SilentlyContinue |
    Sort-Object Name -Descending |
    Select-Object -First 1
if (-not $weaselDir) { throw '未找到小狼毫安装目录' }

& (Join-Path $weaselDir.FullName 'WeaselDeployer.exe') /deploy

if (-not $NoRestart) {
    $server = Join-Path $weaselDir.FullName 'WeaselServer.exe'
    & $server /q | Out-Null
    Start-Sleep -Seconds 1
    Start-Process -FilePath $server -WorkingDirectory $weaselDir.FullName
}

Write-Host '完成，切换窗口后生效'
