# SPDX-License-Identifier: GPL-3.0-only
param(
    [Parameter(Mandatory)][string]$Godot,
    [string]$Scratch = [System.IO.Path]::GetTempPath()
)
$ErrorActionPreference = 'Stop'
$source = Split-Path -Parent $PSScriptRoot
$game = Resolve-Path (Join-Path $source '../../..')
$test = Join-Path $Scratch ("moonlight-test-" + [guid]::NewGuid().ToString("N"))
$engine = (Resolve-Path -LiteralPath $Godot).Path
New-Item -ItemType Directory -Path $test | Out-Null
New-Item -ItemType Directory -Path "$test/factory", "$test/framework" | Out-Null
Copy-Item -LiteralPath "$game/factory/build_mode.gd" -Destination "$test/factory"
Copy-Item -LiteralPath "$PSScriptRoot/smoke.gd" -Destination $test
foreach ($file in 'entry.gd','api.gd','archive.gd','market.gd','shortcuts.gd') {
    Copy-Item -LiteralPath "$source/$file" -Destination "$test/framework"
}
Set-Content -LiteralPath "$test/project.godot" -Value '[application]','config/name="Moonlight test"' -Encoding ascii
Set-Content -LiteralPath "$test/fixture.flag" -Value 'test' -Encoding ascii
$entry = (Join-Path $test 'framework/entry.gd').Replace('\','/')
$log = Join-Path $test 'result.log'
Write-Output "隔离测试目录为 $test"
$arguments = '--headless --path "{0}" --log-file "{1}" --quit-after 300 --script smoke.gd -- "--modforge={2}"' -f $test, $log, $entry
$process = Start-Process -FilePath $engine -ArgumentList $arguments -WindowStyle Hidden -PassThru -Wait
$lines = Get-Content -LiteralPath $log -Encoding UTF8
$lines
if ($process.ExitCode -ne 0 -or 'TESTS FINISHED 0' -notin $lines -or $lines -match 'SCRIPT ERROR|ERROR:') {
    throw '框架测试未通过，请检查上面的运行日志。'
}
