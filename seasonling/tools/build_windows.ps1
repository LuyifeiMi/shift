param(
    [Parameter(Mandatory = $true)]
    [string]$GodotExe
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$workspaceRoot = Split-Path -Parent $projectRoot
$outputRoot = Join-Path $workspaceRoot 'dist-v0.2'
$buildData = Join-Path $projectRoot '.local-data\build'
if (-not (Test-Path -LiteralPath $GodotExe) -or (Get-Item -LiteralPath $GodotExe).Length -lt 10000000) {
    throw '请传入 Godot 的主程序 exe，不要传入 _console.exe 包装程序。'
}
New-Item -ItemType Directory -Path $outputRoot, (Join-Path $outputRoot 'licenses'),
    (Join-Path $buildData 'roaming'), (Join-Path $buildData 'local'), (Join-Path $buildData 'tmp') -Force | Out-Null
$env:APPDATA = Join-Path $buildData 'roaming'
$env:LOCALAPPDATA = Join-Path $buildData 'local'
$env:TEMP = Join-Path $buildData 'tmp'
$env:TMP = $env:TEMP
$process = Start-Process -FilePath $GodotExe -ArgumentList @('--headless', '--path', ('"' + $projectRoot + '"'), '--editor', '--import', '--quit') -WindowStyle Hidden -Wait -PassThru
if ($process.ExitCode -ne 0) { throw 'Godot 导入失败。' }
$process = Start-Process -FilePath $GodotExe -ArgumentList @('--headless', '--path', ('"' + $projectRoot + '"'), '--export-pack', '"Windows Desktop"', ('"' + (Join-Path $outputRoot 'Seasonling.pck') + '"')) -WindowStyle Hidden -Wait -PassThru
if ($process.ExitCode -ne 0) { throw 'Godot 打包失败。' }
Copy-Item -LiteralPath $GodotExe -Destination (Join-Path $outputRoot 'Seasonling.exe')
Get-ChildItem -LiteralPath (Join-Path $projectRoot 'third_party\godot') -File | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $outputRoot ('licenses\' + $_.Name))
}
Write-Host ('已生成：' + (Join-Path $outputRoot 'Seasonling.exe'))
