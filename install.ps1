# 重建 Rime 配置（Windows / 小狼毫）：上游雾凇 + 个人层
# 用法：powershell -ExecutionPolicy RemoteSigned -File install.ps1
$ErrorActionPreference = 'Stop'

$RimeIce = if ($env:RIME_ICE) { $env:RIME_ICE } else { Join-Path $HOME 'rime-ice' }
$RimeDir = if ($env:RIME_DIR) { $env:RIME_DIR } else { Join-Path $env:APPDATA 'Rime' }
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path

if (-not (Test-Path $RimeIce)) {
    Write-Error "缺少上游仓库：$RimeIce`n先执行：git clone https://github.com/iDvel/rime-ice.git `"$RimeIce`""
}

New-Item -ItemType Directory -Force -Path $RimeDir | Out-Null

# 1) 上游：方案、词库、Lua、默认配置
Get-ChildItem $RimeIce -Force | Where-Object {
    $_.Name -notin @('.git', 'build', '.github') -and
    $_.Name -ne 'custom_phrase.txt' -and
    $_.Name -notlike '*.custom.yaml' -and
    $_.Name -notin @('user.yaml', 'installation.yaml')
} | ForEach-Object {
    Copy-Item $_.FullName -Destination $RimeDir -Recurse -Force
}

# 2) 个人层：通用补丁 + 平台外观
Get-ChildItem $Here -Filter '*.custom.yaml' | ForEach-Object {
    Copy-Item $_.FullName -Destination $RimeDir -Force
}
Copy-Item (Join-Path $Here 'custom_phrase.txt') -Destination $RimeDir -Force

# 3) 按本机显示器换算字号，然后重新部署
$adapt = Join-Path $Here 'adapt-font.ps1'
if (Test-Path $adapt) {
    & $adapt
    Write-Host "完成：$RimeDir"
    return
}

$deployer = Get-ChildItem (Join-Path $env:ProgramFiles 'Rime') -Filter 'weasel-*' -Directory -ErrorAction SilentlyContinue |
    Sort-Object Name -Descending |
    ForEach-Object { Join-Path $_.FullName 'WeaselDeployer.exe' } |
    Where-Object { Test-Path $_ } |
    Select-Object -First 1

if ($deployer) {
    & $deployer /deploy
} else {
    Write-Warning '未找到 WeaselDeployer.exe，跳过部署；装好小狼毫后手动执行一次 /deploy'
}

Write-Host "完成：$RimeDir"
