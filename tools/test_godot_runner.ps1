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
New-Fixture hanging_error_checks @'
    await create_timer(0.65).timeout
    fail_inside_helper()
func fail_inside_helper() -> void:
    assert(false, "stuck after assertion")
    print("UNREACHED_OK")
    quit()
'@
New-Fixture graceful_checks @'
    create_timer(1.0).timeout.connect(func(): quit())
    print("GRACE_OK")
    assert(false, "quitting during grace")
'@
New-Fixture parse_checks @'
    var broken :=
    print("PARSE_OK")
    quit()
'@
New-Fixture benign_checks @'
    print("Example output: SCRIPT ERROR: Assertion failed.")
    push_warning("Example Parse Error: inside a warning")
    await create_timer(2.25).timeout
    print("BENIGN_OK")
    quit()
'@
New-Fixture photo_checks @'
    assert(DisplayServer.get_name() != "headless", "Graphics required")
    print("PHOTO_OK")
    quit()
'@
New-Fixture fence_checks @'
    # if DisplayServer.get_name() != "headless":
    await RenderingServer.frame_post_draw
    print("FENCE_OK")
    quit()
'@
New-Fixture readback_checks @'
    var view := SubViewport.new()
    var image := view.get_texture().get_image()
    print("READBACK_OK")
    quit()
'@
New-Fixture pixel_checks @'
    var renderer := DisplayServer.get_name() != "headless"
    if renderer:
        await RenderingServer.frame_post_draw
        assert(root.get_texture().get_image().get_pixel(0, 0).a > 0)
    print("PIXEL_OK")
    quit()
'@
New-Fixture optional_checks @'
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
    print("OPTIONAL_OK")
    quit(0)
func helper() -> void:
    print("UNRELATED_RENDER_OK")
'@
New-Fixture gallery_checks @'
    var args := OS.get_cmdline_user_args()
    if args.is_empty():
        print("GALLERY_OK")
    else:
        await capture(args[0])
    quit()
func capture(folder: String) -> void:
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(folder.path_join("gallery.png"))
    print("GALLERY_RENDER_OK")
'@
New-Fixture estate_quake_checks @'
    print("OTHER failures=0")
    quit()
'@
New-Fixture cultivation_trade_checks @'
    print("MORPH_CULTIVATION_TRADE_OK")
    quit()
'@

$runner = "$tools/run_godot_tests.ps1"
$plans = @{}
foreach ($plan in (& $runner -List)) { $plans[$plan.Test] = $plan }
foreach ($name in 'photo_checks','fence_checks','readback_checks') {
    if (-not $plans[$name].RequiresGraphics -or $plans[$name].Mode -ne 'Graphics') { throw "Missed required graphics: $name" }
}
if ($plans.pixel_checks.RequiresGraphics -or $plans.pixel_checks.Mode -ne 'Graphics') { throw 'Pixel check should prefer graphics' }
if ($plans.optional_checks.Mode -ne 'Headless' -or $plans.gallery_checks.Mode -ne 'Headless') { throw 'Enabled optional screenshots' }
if ('GALLERY_OK' -cnotmatch $plans.gallery_checks.Expected) { throw 'Wrong logic marker' }
$gallery = & $runner gallery_checks -List -ScriptArgs 'output folder'
if ($gallery.Mode -ne 'Graphics' -or 'GALLERY_RENDER_OK' -cnotmatch $gallery.Expected -or 'GALLERY_OK' -cmatch $gallery.Expected) {
    throw 'Gallery request did not select the render branch'
}
$optional = & $runner optional_checks -List -Mode Graphics -ScriptArgs 'other argument'
if ('OPTIONAL_OK' -cnotmatch $optional.Expected) { throw 'Unrelated helper replaced the final marker' }
$trade = & $runner cultivation_trade_checks -List -ScriptArgs guest,folder,2345
if ('MORPH_CULTIVATION_TRADE_PARTY_GUEST_OK' -cnotmatch $trade.Expected -or 'MORPH_CULTIVATION_TRADE_PARTY_HOST_OK' -cmatch $trade.Expected) {
    throw 'Wrong party role marker'
}
if ('OTHER failures=0' -cmatch $plans.estate_quake_checks.Expected -or 'ESTATE_QUAKE failures=0' -cnotmatch $plans.estate_quake_checks.Expected) {
    throw 'Ambiguous failure count marker'
}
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
& $runner -Godot $Godot -Tests 'hanging_error_checks,graceful_checks,parse_checks,benign_checks' -StopOnScriptError -TimeoutSeconds 15 -OutputRoot "$workspace/early"
if ($LASTEXITCODE -ne 1) { throw 'Wrong script-error exit status' }
$early = Get-Content "$workspace/early/*/summary.json" -Raw | ConvertFrom-Json
$stuck, $grace, $parse, $benign = $early.Results
if ($early.Total -ne 4 -or $early.Failed -ne 3 -or $benign.Issues.Count) { throw 'Interrupted a valid test' }
if ($stuck.Issues -notcontains 'stopped-on-script-error' -or $stuck.Issues -notcontains 'script-error' -or
    $stuck.Issues -contains 'timeout' -or (Get-Process -Id $stuck.ProcessId -ErrorAction SilentlyContinue)) {
    throw 'Did not terminate the stalled script after its assertion'
}
$log = Get-Content -Raw -LiteralPath "$($stuck.Directory)/godot.log"
if ($log -notmatch 'Assertion failed: stuck after assertion' -or $log -notmatch '\[0\] fail_inside_helper \(res://tests/hanging_error_checks.gd:') {
    throw 'Lost assertion or backtrace'
}
if ($grace.ExitCode -ne 0 -or $grace.Issues -notcontains 'script-error' -or $grace.Issues -contains 'stopped-on-script-error') {
    throw 'Did not allow normal exit after an assertion'
}
if ($parse.Issues -notcontains 'script-error' -or $parse.Issues -contains 'timeout') { throw 'Missed parse error' }
Write-Host 'GODOT_RUNNER_SELFTEST_OK (seven intentional failures detected)'
exit 0
