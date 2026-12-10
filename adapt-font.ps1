# 根据当前显示器自动换算候选字号
# 第一步：读取分辨率、缩放、显示器物理尺寸
# 第二步：算出 PPI，与 Mac 端做物理尺寸对齐
# 第三步：写回 weasel.custom.yaml 并重新部署
#
# 基准：MacBook Air 13.6"（2560x1664，约 224.5 ppi），鼠须管 font_point 20 @2x
#       Mac 端字形物理高度 = 20 * 2 / 224.5 英寸
# 换算：Windows 字形物理高度 = font_point * 72 英寸 / dpi / ppi
#       => font_point = 20 * 2 * 72 * ppi / (224.5 * dpi)
param(
    [int]$FontPoint = 0,
    [switch]$NoRestart
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$RefPoint = 20
$RefScale = 2
$RefPpi = 224.5

$RimeDir = if ($env:RIME_DIR) { $env:RIME_DIR } else { Join-Path $env:APPDATA 'Rime' }
$CfgPath = Join-Path $RimeDir 'weasel.custom.yaml'
if (-not (Test-Path $CfgPath)) { throw "找不到 $CfgPath，先跑一次 install.ps1" }

Add-Type -AssemblyName System.Windows.Forms

$bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$dpi = (Get-ItemProperty 'HKCU:\Control Panel\Desktop\WindowMetrics' -ErrorAction SilentlyContinue).AppliedDPI
if (-not $dpi) { $dpi = 96 }

$adapter = Get-CimInstance Win32_VideoController |
    Where-Object { $_.CurrentVerticalResolution } |
    Select-Object -First 1
$adapterH = $adapter.CurrentVerticalResolution

# 未做 DPI 感知时 Screen 返回逻辑像素；感知时是物理像素
if ($adapterH -and [math]::Abs($bounds.Height - $adapterH) -lt ($adapterH * 0.05)) {
    $physW = [int]$bounds.Width
    $physH = [int]$bounds.Height
} else {
    $physW = [int]($bounds.Width * $dpi / 96)
    $physH = [int]($bounds.Height * $dpi / 96)
}

# 显示器物理尺寸（厘米）：按长宽比匹配主屏，取最接近的一台
$monitor = Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBasicDisplayParams -ErrorAction SilentlyContinue |
    Where-Object { $_.MaxHorizontalImageSize -gt 0 -and $_.MaxVerticalImageSize -gt 0 } |
    Sort-Object { [math]::Abs(($_.MaxHorizontalImageSize / $_.MaxVerticalImageSize) - ($physW / $physH)) } |
    Select-Object -First 1

$ppi = 0
$diagIn = 0
if ($monitor) {
    $diagCm = [math]::Sqrt($monitor.MaxHorizontalImageSize * $monitor.MaxHorizontalImageSize +
                          $monitor.MaxVerticalImageSize * $monitor.MaxVerticalImageSize)
    $diagIn = $diagCm / 2.54
    $ppi = [math]::Sqrt($physW * $physW + $physH * $physH) / $diagIn
}

if ($FontPoint -gt 0) {
    $pt = $FontPoint
} elseif ($ppi -gt 0) {
    $pt = [int][math]::Round($RefPoint * $RefScale * 72 * $ppi / ($RefPpi * $dpi))
} else {
    # 拿不到物理尺寸时退回按屏高比例估算
    $pt = [int][math]::Round($RefPoint * ($physH * 96 / $dpi) / 956 * 0.75)
    Write-Warning '未读到显示器物理尺寸，字号按屏高比例估算'
}

$labelPt = [math]::Max(10, [int][math]::Round($pt * 0.7))

if ($monitor) {
    Write-Host ("显示器: {0}x{1} 物理像素, 缩放 {2}%, 对角 {3:N1} 英寸, {4:N0} ppi" -f $physW, $physH, ($dpi * 100 / 96), $diagIn, $ppi)
} else {
    Write-Host ("显示器: {0}x{1} 物理像素, 缩放 {2}%" -f $physW, $physH, ($dpi * 100 / 96))
}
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
