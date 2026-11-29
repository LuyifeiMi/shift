param(
    [Parameter(Mandatory = $true)]
    [string]$GodotExe
)
# 用 Godot 4.7.2 导出模板生成正式的 Windows 发行版（单个 exe，资源内嵌）。
# 导出模板通过编辑器「编辑器 → 管理导出模板」安装。

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$workspaceRoot = Split-Path -Parent $projectRoot
$outputRoot = Join-Path $workspaceRoot 'dist-v1.0'
if (-not (Test-Path -LiteralPath $GodotExe)) {
    throw '找不到 Godot 主程序。'
}
New-Item -ItemType Directory -Path $outputRoot, (Join-Path $outputRoot 'licenses') -Force | Out-Null
$process = Start-Process -FilePath $GodotExe -ArgumentList @('--headless', '--path', ('"' + $projectRoot + '"'), '--import') -WindowStyle Hidden -Wait -PassThru
if ($process.ExitCode -ne 0) { throw 'Godot 导入失败。' }
$process = Start-Process -FilePath $GodotExe -ArgumentList @('--headless', '--path', ('"' + $projectRoot + '"'), '--export-release', '"Windows Desktop"', ('"' + (Join-Path $outputRoot 'Seasonling.exe') + '"')) -WindowStyle Hidden -Wait -PassThru
if ($process.ExitCode -ne 0) { throw 'Godot 导出失败。请确认已安装与编辑器版本一致的导出模板。' }
Get-ChildItem -LiteralPath (Join-Path $projectRoot 'third_party\godot') -File | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $outputRoot ('licenses\' + $_.Name))
}
Write-Host ('已生成：' + (Join-Path $outputRoot 'Seasonling.exe'))
