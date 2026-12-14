#requires -Version 7.2
<#
.SYNOPSIS
串行运行 tests 下的 Godot 脚本。每项拥有独立存档和日志。任一失败返回 1。
.DESCRIPTION
-List 只列出运行模式和预期成功标记。不指定脚本时列出顶层 *_checks.gd。
-Tests 接受脚本名、tests/ 路径或 res://tests/ 路径。命令行可用逗号分隔。
-ScriptArgs 传给 -- 后的游戏脚本，-GodotArgs 传给引擎。多项共用这些参数。
-Mode Auto 为强制渲染和独立像素检查选择 Graphics。可选截图默认不启用，传入输出目录时启用。
-SuccessPattern 是匹配单行日志的正则表达式，可覆盖脚本的默认成功标记。
-StopOnScriptError 监听每项的 godot.log，脚本报错后最多等 1.5 秒再结束该项，继续下一项。默认关闭。
默认在 build/godot-tests 下生成每次运行的 summary.json 和每项的三份日志。
.EXAMPLE
pwsh -File tools/run_godot_tests.ps1 -Tests character_dna_checks,estate_land_protection_checks -TimeoutSeconds 60
.EXAMPLE
./tools/run_godot_tests.ps1 gaussian_checks -Mode Graphics -Godot $env:GODOT
.EXAMPLE
./tools/run_godot_tests.ps1 estate_country_checks -ScriptArgs 'C:\QA photos' -GodotArgs '--fixed-fps','60'
#>
[CmdletBinding()]
param(
    [Parameter(Position=0)][Alias('Test')][string[]]$Tests,
    [string]$Godot = $env:GODOT,
    [ValidateSet('Auto','Headless','Graphics')][string]$Mode = 'Auto',
    [Alias('Timeout')][ValidateRange(1,86400)][int]$TimeoutSeconds = 180,
    [string[]]$GodotArgs = @(),
    [Alias('TestArgs')][string[]]$ScriptArgs = @(),
    [string]$SuccessPattern,
    [string]$OutputRoot = "$PSScriptRoot/../build/godot-tests",
    [switch]$List,
    [switch]$StopOnScriptError
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath "$PSScriptRoot/..").Path
$scriptErrorPattern = '(SCRIPT ERROR:|Parse Error:|Compile Error:|Assertion failed)'

function Get-SuccessPattern([string]$Name, [string]$Source, [string]$Display) {
    if ($SuccessPattern) { return $SuccessPattern }
    $role = if ($ScriptArgs.Count -and $ScriptArgs[0] -cin 'host','guest') { $ScriptArgs[0].ToUpperInvariant() }
    # Older checks use summaries instead of a literal *_OK token.
    switch -Regex ($Name) {
        '^character_dna_checks$' { return '^Character DNA: .*checks passed$' }
        '^sdf_(avatar|avatar_fit|native)_checks$' { return '^SDF ' + ($Matches[1] -replace 'avatar_fit','fit') + ' checks: 0 failures$' }
        '^runtime_checks$' { return '^MORPH_RUNTIME_CHECKS_OK\b' }
        '^estate_projectile_checks$' { return '^estate projectile OK\b' }
        '^(estate_(crane_strike|moth_cast|owl_dive|quake))_checks$' { return '^' + $Matches[1].ToUpperInvariant() + ' failures=0$' }
        '^estate_harbor_foundation_checks$' { return '^HARBOR_FOUNDATIONS plots=\d+ .* failures=0$' }
        '^hat_crown_render_checks$' { return '^MORPH_HAT_CROWN_RENDER samples=\d+ inspected=\d+ failures=0$' }
        '^(estate_(parasol|pond_turtle)_pose)_checks$' { return '^' + $Matches[1].ToUpperInvariant() + ' ' }
        '^gait_checks$' { return '^rig=1 .* hz=60 ' }
        '^windows_remote_camera_checks$' {
            if ($Display -eq 'Headless') { return '^RDP_ABSOLUTE_REPLAY_OK\b' }
            return '^WINDOWS_RDP_CAMERA_OK\b'
        }
        '^gaussian_checks$' { if ($Display -eq 'Graphics') { return '^GAUSSIAN_RENDER_OK\b' } }
        '^cultivation_party_checks$' { return '^MORPH_CULTIVATION_PARTY_' + ($role ?? '(HOST|GUEST)') + '_OK\b' }
        '^cultivation_(field_art|trade)_checks$' {
            if ($role -and $ScriptArgs.Count -eq 3) {
                $kind = if ($Matches[1] -eq 'field_art') { 'FIELD' } else { 'TRADE' }
                return "^MORPH_CULTIVATION_$($kind)_PARTY_$($role)_OK\b"
            }
        }
    }
    # Several checks print intermediate markers and define more helpers after
    # quit(). Require the last marker in the main flow, not the first success.
    $pattern = '(?m)^[ \t]*(?:if[ \t]+[^#\r\n]+:[ \t]*)?print\(\s*["'']([A-Z][A-Z0-9_%s]*_OK)\b'
    $markers = [regex]::Matches($Source, $pattern)
    if ($markers.Count -eq 0) { return $null }
    $finish = [regex]::new('(?m)^[ \t]*quit\(\s*0?\s*\)').Match($Source, $markers[0].Index)
    $last = $markers[0]
    foreach ($marker in $markers) {
        if ($finish.Success -and $marker.Index -gt $finish.Index) { break }
        $last = $marker
    }
    $token = $last.Groups[1].Value
    if ($ScriptArgs.Count -and $ScriptArgs[0] -and $Display -eq 'Graphics') {
        # Only the paired gallery token can replace the main success marker.
        $render = $token -replace '_OK$','_RENDER_OK'
        foreach ($marker in $markers) {
            if ($marker.Groups[1].Value -ceq $render) { return '^' + $render + '\b' }
        }
    }
    return '^' + $token.Replace('%s',($role ?? '\w+')) + '\b'
}

function Get-GraphicsPolicy([string]$Name, [string]$Source) {
    # Required blocks a forced headless run. Preferred still offers a reduced
    # logic-only path when a caller explicitly selects Headless.
    $driver = 'DisplayServer\.get_name\(\)\s*'
    if ($Source -match ('assert\(\s*' + $driver + '!=\s*["'']headless["'']\s*[,)]') -or
        $Source -match ($driver + '==\s*["'']headless["'']\s*:\s*(push_error|printerr|quit\(1\))') -or
        $Name -match '_(review|capture)$' -or
        $Name -in @('estate_field_bench','estate_view_bench','hairstyle_atlas','render_portraits','render_preview')) {
        return 'Required'
    }
    if ($Name -eq 'windows_remote_camera_checks' -and $ScriptArgs -contains '--simulate-rdp') { return 'Preferred' }
    if ($Source -notmatch '\bawait\s+RenderingServer\.frame_(pre|post)_draw\b|\.get_texture\(\)\s*\.get_image\(') {
        return 'Optional'
    }
    # A frame fence never fires on Godot's dummy renderer. Many game checks
    # put the fence in a helper, but gate the call on the driver or a photo path.
    $guarded = $Source -match ($driver + '[!=]=\s*["'']headless["'']')
    $gallery = $Name -notmatch '_lan_' -and $Source -match 'get_cmdline_user_args\(' -and
        $Source -match '\.save_(png|jpg|webp|exr)\('
    $requested = $gallery -and $ScriptArgs.Count -and $ScriptArgs[0]
    switch ($Name) {
        'cultivation_waterworks_checks' { $requested = $ScriptArgs.Count -gt 1 -and $ScriptArgs[1] }
        'estate_staff_motion_checks' { $requested = $ScriptArgs -ccontains 'review' }
        'estate_star_pose_checks' { $requested = $ScriptArgs -ccontains 'review' }
        'estate_swim_checks' { if ($ScriptArgs -ccontains 'frames') { return 'Required' } }
    }
    if (-not $guarded -and (-not $gallery -or $requested)) { return 'Required' }
    # Standalone pixel comparisons check something a logic-only run skips.
    # Screenshots taken alongside gameplay stay opt-in.
    if ($requested -or ($Source -match '\.get_pixelv?\(' -and $Source -notmatch '\.save_')) { return 'Preferred' }
    return 'Optional'
}

function Get-TestPlan([string]$Name) {
    $name = $Name.Trim().Replace('\','/') -replace '^(res://|\./)?tests/', '' -replace '\.gd$', ''
    if ($name -notmatch '^[\w-]+(/[\w-]+)*$') { throw "Expected a script under tests/: $Name" }
    $source = [IO.File]::ReadAllText("$root/tests/$name.gd")
    $source = $source -replace '(?m)(^|[ \t]+)#[^\r\n]*',''
    $policy = Get-GraphicsPolicy $name $source
    $display = if ($Mode -ne 'Auto') { $Mode } elseif ($policy -ne 'Optional') { 'Graphics' } else { 'Headless' }
    $expected = Get-SuccessPattern $name $source $display
    [pscustomobject]@{ Test = $name; Mode = $display; RequiresGraphics = $policy -eq 'Required'; Expected = $expected }
}

function Wait-GodotExit([Diagnostics.Process]$Child, [string]$Log) {
    $limit = $TimeoutSeconds * 1000
    if (-not $StopOnScriptError) {
        if (-not $Child.WaitForExit($limit)) { return 'timeout' }
        return
    }

    $clock = [Diagnostics.Stopwatch]::StartNew()
    $reader = $null
    $buffer = [char[]]::new(32768)
    $partial = ''
    try {
        while ($clock.ElapsedMilliseconds -lt $limit) {
            $remaining = [Math]::Max(0, $limit - [int]$clock.ElapsedMilliseconds)
            if ($Child.WaitForExit([Math]::Min(500, $remaining))) { return }
            if (-not $reader) {
                if (-not [IO.File]::Exists($Log)) { continue }
                try {
                    $share = [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
                    $reader = [IO.StreamReader]::new([IO.File]::Open($Log,'Open','Read',$share))
                } catch [IO.IOException], [UnauthorizedAccessException] {
                    # The writer can still be opening its log. Keep the normal timeout.
                    continue
                }
            }
            # Keep one cursor. Read appended text in bounded blocks, preserving the
            # prefix of any split line until its newline arrives.
            while ($clock.ElapsedMilliseconds -lt $limit -and ($count = $reader.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $text = $partial + [string]::new($buffer, 0, $count)
                $end = $text.LastIndexOf([char]10) + 1
                $partial = $text.Substring($end, [Math]::Min(256, $text.Length - $end))
                if ($end -and ($text.Substring(0, $end) -replace '\x1b\[[0-9;]*m','') -cmatch "(?m)^[ \t]*$scriptErrorPattern") {
                    # Allow normal shutdown and the remaining backtrace to flush.
                    $remaining = [Math]::Max(0, $limit - [int]$clock.ElapsedMilliseconds)
                    if ($Child.WaitForExit([Math]::Min(1500, $remaining))) { return }
                    if ($remaining -lt 1500) { return 'timeout' }
                    return 'stopped-on-script-error'
                }
            }
        }
        return 'timeout'
    } catch [IO.IOException], [UnauthorizedAccessException] {
        # A lost log stream must not abort a healthy process.
        $remaining = [Math]::Max(0, $limit - [int]$clock.ElapsedMilliseconds)
        if (-not $Child.WaitForExit($remaining)) { return 'timeout' }
    } finally {
        if ($reader) { $reader.Dispose() }
    }
}

function Invoke-GodotProcess($Plan, [string]$Folder, $Result) {
    $start = [Diagnostics.ProcessStartInfo]::new($Godot)
    $start.WorkingDirectory = $root
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.WindowStyle = 'Hidden'
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $userData = [IO.Directory]::CreateDirectory("$Folder/user").FullName
    foreach ($key in 'APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME','HOME') {
        $start.Environment[$key] = $userData
    }
    $flags = if ($Plan.Mode -eq 'Graphics') { '--windowed','--rendering-method','gl_compatibility' } else { '--headless' }
    foreach ($item in @('--path',$root,'--log-file',"$Folder/godot.log") + $flags + $GodotArgs + @('--script',"res://tests/$($Plan.Test).gd")) {
        $start.ArgumentList.Add($item)
    }
    if ($ScriptArgs.Count) {
        $start.ArgumentList.Add('--')
        foreach ($item in $ScriptArgs) { $start.ArgumentList.Add($item) }
    }
    $child = [Diagnostics.Process]::new()
    $child.StartInfo = $start
    $started = $false
    $stdout = $stderr = $null
    try {
        $stdout = [IO.File]::Create("$Folder/stdout.log")
        $stderr = [IO.File]::Create("$Folder/stderr.log")
        $started = $child.Start()
        $Result.ProcessId = $child.Id
        # Drain both pipes concurrently; Godot can fill stderr before it exits.
        $out = $child.StandardOutput.BaseStream.CopyToAsync($stdout)
        $err = $child.StandardError.BaseStream.CopyToAsync($stderr)
        $reason = Wait-GodotExit $child "$Folder/godot.log"
        if ($reason) {
            $Result.Issues += $reason
            if (-not $child.HasExited) { $child.Kill($true) }
            if (-not $child.WaitForExit(5000)) { throw 'Godot did not terminate' }
        }
        $Result.ExitCode = $child.ExitCode
        if ($child.ExitCode -ne 0) { $Result.Issues += 'nonzero-exit' }
        if (-not [Threading.Tasks.Task]::WaitAll(@($out,$err),5000)) { throw 'Log pipes did not close' }
    } finally {
        # Only the process tree started above is ours, also on Ctrl+C.
        if ($started -and -not $child.HasExited) { $child.Kill($true) }
        $child.Dispose()
        if ($stdout) { $stdout.Dispose() }
        if ($stderr) { $stderr.Dispose() }
    }
}

function Read-GodotResult($Plan, [string]$Folder, $Result) {
    $passed = $false
    $diagnostics = @{
        'script-error' = "^\s*$scriptErrorPattern"
        'engine-error' = '^\s*((USER |SHADER |FATAL )?ERROR:|FATAL:|.*crashed with signal)'
        'resource-leak' = 'leaked at exit|resources? still in use at exit|pages in use exist at exit|leaked instance:|RID.*leak'
    }
    foreach ($log in 'stdout.log','stderr.log','godot.log') {
        if (-not [IO.File]::Exists("$Folder/$log")) { continue }
        foreach ($line in [IO.File]::ReadLines("$Folder/$log")) {
            $text = $line -replace '\x1b\[[0-9;]*m',''
            if ($text -cmatch $Plan.Expected) { $passed = $true }
            foreach ($kind in $diagnostics.Keys) {
                if ($text -match $diagnostics[$kind] -and $kind -notin $Result.Issues) {
                    $Result.Issues += $kind
                    $Result.Messages += $text.Trim()
                }
            }
        }
    }
    if (-not $passed) {
        $Result.Issues += 'missing-success-marker'
        $Result.Messages += "Expected: $($Plan.Expected)"
    }
}

if (-not $Tests) {
    if (-not $List) { throw 'Supply -Tests name[,name] or use -List.' }
    $Tests = (Get-ChildItem "$root/tests/*_checks.gd").BaseName
}
$plans = foreach ($name in ($Tests -split ',')) { Get-TestPlan $name }
if ($List) { $plans; return }
if (-not $Godot) {
    $local = 'C:\Code\godotengine\Godot_v4.7.2-stable_win64.exe'
    $Godot = if ($IsWindows -and (Test-Path -LiteralPath $local)) { $local } else { 'godot' }
}
$Godot = (Get-Command $Godot -CommandType Application | Select-Object -First 1).Source
if ($GodotArgs -match '^(--|--path|--script|-s|--log-file|--windowed|--headless|--display-driver|--rendering-method|--editor|-e)$') {
    throw 'Use -Mode, -Tests and -ScriptArgs instead of overriding runner flags.'
}
$run = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
$dir = [IO.Directory]::CreateDirectory($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath("$OutputRoot/$run")).FullName
$index = 0
$failed = 0
Write-Host "Results: $dir"
$results = foreach ($plan in $plans) {
    $index++
    $folder = [IO.Directory]::CreateDirectory("$dir/$index-$($plan.Test.Replace('/','-'))").FullName
    $result = [pscustomobject]@{
        Test=$plan.Test; Mode=$plan.Mode; Expected=$plan.Expected; Directory=$folder
        ProcessId=$null; ExitCode=$null; Seconds=0; Issues=@(); Messages=@()
    }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    try {
        if ($plan.RequiresGraphics -and $plan.Mode -eq 'Headless') { throw 'This test needs -Mode Graphics.' }
        if (-not $plan.Expected) { throw 'No known success marker. Supply -SuccessPattern.' }
        Invoke-GodotProcess $plan $folder $result
        Read-GodotResult $plan $folder $result
    } catch {
        $result.Issues += 'runner-error'
        $result.Messages += $_.Exception.Message
    }
    $result.Seconds = [math]::Round($timer.Elapsed.TotalSeconds,2)
    $status = 'PASS'
    if ($result.Issues.Count) { $status = 'FAIL'; $failed++ }
    Write-Host "$status $($plan.Test) [$($plan.Mode)] $($result.Seconds)s $($result.Issues -join ', ')"
    foreach ($message in $result.Messages) { Write-Host "  $message" }
    $result
}
[pscustomobject]@{ Total=$index; Failed=$failed; Results=@($results) } |
    ConvertTo-Json -Depth 5 | Set-Content -LiteralPath "$dir/summary.json" -Encoding utf8
Write-Host "Total $index, failed $failed"
exit [int]($failed -gt 0)
