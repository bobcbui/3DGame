#requires -Version 7.2
# Test the runner against a disposable miniature project, never the game.
param([string]$Godot = $env:GODOT)

$ErrorActionPreference = 'Stop'
$workspace = "$PSScriptRoot/../build/runner-selftest/$([guid]::NewGuid().ToString('N'))"
$fixture = [IO.Directory]::CreateDirectory("$workspace/QA project").FullName
$tests = [IO.Directory]::CreateDirectory("$fixture/tests").FullName
$tools = [IO.Directory]::CreateDirectory("$fixture/tools").FullName
Copy-Item -LiteralPath "$PSScriptRoot/run_godot_tests.ps1" -Destination $tools
Set-Content -LiteralPath "$workspace/.gdignore" -Value ''
Set-Content -LiteralPath "$fixture/project.godot" -Value "config_version=5"

function New-Fixture([string]$Name, [string]$Body) {
    @"
extends SceneTree
func _initialize() -> void:
$Body
"@ | Set-Content -LiteralPath "$tests/$Name.gd" -Encoding utf8
}

New-Fixture success_checks @'
    assert(OS.get_cmdline_user_args() == PackedStringArray(["folder one", "--second"]))
    assert(not FileAccess.file_exists("user://already-ran"))
    var f := FileAccess.open("user://already-ran",FileAccess.WRITE)
    f.store_line("isolated")
    f.close()
    print("SAMPLE_OK")
    quit()
'@
New-Fixture partial_checks @'
    print("STARTED_OK")
    if OS.get_cmdline_user_args().is_empty():
        print("FINISHED_OK")
    quit()
'@
New-Fixture dirty_checks @'
    print("DIRTY_OK")
    push_warning("ObjectDB instances were leaked at exit")
    push_error("engine problem")
    quit()
    assert(false, "script problem")
'@
New-Fixture exit_checks @'
    print("EXIT_OK")
    quit(7)
'@
New-Fixture stalled_checks @'
    print("STALL_OK")
    await create_timer(60).timeout
    quit()
'@
New-Fixture photo_checks @'
    assert(DisplayServer.get_name() != "headless")
    print("PHOTO_OK")
    quit()
'@

$runner = "$tools/run_godot_tests.ps1"
$plans = & $runner -List
if (($plans | Where-Object RequiresGraphics).Test -ne 'photo_checks') { throw 'Graphics classification failed' }
$before = $env:APPDATA
& $runner -Godot $Godot -Tests 'success_checks,tests/success_checks.gd,res://tests/partial_checks.gd,dirty_checks,exit_checks,stalled_checks' -ScriptArgs 'folder one','--second' -TimeoutSeconds 3 -OutputRoot "$workspace/results"
if ($LASTEXITCODE -ne 1 -or $env:APPDATA -ne $before) { throw 'Wrong status or changed parent APPDATA' }

$summary = Get-Content "$workspace/results/*/summary.json" -Raw | ConvertFrom-Json
$rows = $summary.Results
if ($summary.Total -ne 6 -or $summary.Failed -ne 4) { throw 'Expected two passes and four failures' }
if ($rows[0].Issues.Count -or $rows[1].Issues.Count) { throw 'Argument or save isolation failed' }
foreach ($row in $rows[0..1]) {
    if (-not (Get-ChildItem "$($row.Directory)/user" -Recurse -Force -Filter 'already-ran')) { throw 'Missing isolated save' }
}
if ($rows[2].Issues -notcontains 'missing-success-marker') { throw 'Accepted intermediate marker' }
if ($rows[3].ExitCode -ne 0) { throw 'Fixture must return zero despite errors' }
foreach ($issue in 'script-error','engine-error','resource-leak') {
    if ($rows[3].Issues -notcontains $issue) { throw "Missed $issue" }
}
if ($rows[4].ExitCode -ne 7 -or $rows[4].Issues -notcontains 'nonzero-exit') { throw 'Missed nonzero exit' }
if ($rows[5].Issues -notcontains 'timeout' -or (Get-Process -Id $rows[5].ProcessId -ErrorAction SilentlyContinue)) {
    throw 'Timed-out process not terminated'
}
Write-Host 'GODOT_RUNNER_SELFTEST_OK (four intentional failures detected)'
exit 0
