$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$workspaceRoot = Split-Path -Parent $projectRoot
$packed = Join-Path $workspaceRoot 'dist-v0.2\Seasonling.exe'
if (-not (Test-Path -LiteralPath $packed)) { $packed = Join-Path $workspaceRoot 'dist\Seasonling.exe' }
$portableData = Join-Path $projectRoot '.local-data'
New-Item -ItemType Directory -Path (Join-Path $portableData 'roaming'), (Join-Path $portableData 'local') -Force | Out-Null
$env:APPDATA = Join-Path $portableData 'roaming'
$env:LOCALAPPDATA = Join-Path $portableData 'local'
if (Test-Path -LiteralPath $packed) {
    Start-Process -FilePath $packed -WorkingDirectory (Split-Path -Parent $packed) -WindowStyle Hidden
    exit
}
$enginePath = $env:GODOT_EXE
if (-not $enginePath) {
    $command = Get-Command godot, godot4 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { $enginePath = $command.Source }
}
if (-not $enginePath) {
    $engine = Get-ChildItem -LiteralPath (Join-Path $env:USERPROFILE 'Downloads') -Directory -Filter 'Godot*' -ErrorAction SilentlyContinue |
        ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File -Filter 'Godot*.exe' } |
        Where-Object { $_.Name -notlike '*console*' } | Sort-Object FullName -Descending | Select-Object -First 1
    if ($engine) { $enginePath = $engine.FullName }
}
if (-not $enginePath -or -not (Test-Path -LiteralPath $enginePath)) {
    Write-Host '未找到 Godot。请用 Godot 4.5+ 导入 seasonling/project.godot，或设置 GODOT_EXE。'
    Read-Host '按 Enter 关闭'
    exit 1
}
Start-Process -FilePath $enginePath -ArgumentList @('--path', ('"' + $projectRoot + '"')) -WorkingDirectory $projectRoot -WindowStyle Hidden
