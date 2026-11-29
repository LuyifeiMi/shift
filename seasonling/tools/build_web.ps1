param(
    [Parameter(Mandatory = $true)]
    [string]$GodotExe
)
# 生成 itch.io 网页版（无线程变体，不需要特殊响应头），并打包为 zip。

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$workspaceRoot = Split-Path -Parent $projectRoot
$outputRoot = Join-Path $workspaceRoot 'dist-web'
New-Item -ItemType Directory -Path $outputRoot -Force | Out-Null
$process = Start-Process -FilePath $GodotExe -ArgumentList @('--headless', '--path', ('"' + $projectRoot + '"'), '--import') -WindowStyle Hidden -Wait -PassThru
if ($process.ExitCode -ne 0) { throw 'Godot 导入失败。' }
$process = Start-Process -FilePath $GodotExe -ArgumentList @('--headless', '--path', ('"' + $projectRoot + '"'), '--export-release', '"Web"', ('"' + (Join-Path $outputRoot 'index.html') + '"')) -WindowStyle Hidden -Wait -PassThru
if ($process.ExitCode -ne 0) { throw 'Godot 导出失败。请确认已安装与编辑器版本一致的导出模板。' }
$zip = Join-Path $workspaceRoot 'Seasonling-web.zip'
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip }
Compress-Archive -Path (Join-Path $outputRoot '*') -DestinationPath $zip
Write-Host ('已生成：' + $zip + '（上传到 itch.io，勾选 This file will be played in the browser）')
