[CmdletBinding()]
param(
    [string]$Zig,
    [string]$Godot,
    [string]$OutputDir = (Join-Path $PSScriptRoot 'bin')
)

$ErrorActionPreference = 'Stop'
if (!$Godot) {
    $Godot = Join-Path $PSScriptRoot '..\Godot_v4.7.2-stable_win64.exe'
    if (!(Test-Path -LiteralPath $Godot -PathType Leaf)) {
        $Godot = 'C:\Code\godotengine\Godot_v4.7.2-stable_win64.exe'
    }
}
if (!$Zig) {
    $onPath = Get-Command zig.exe -CommandType Application -ErrorAction SilentlyContinue
    if ($onPath) {
        $Zig = $onPath.Source
    } else {
        $Zig = Join-Path $env:LOCALAPPDATA 'ShanheBuildTools\zig-x86_64-windows-0.17.1\zig.exe'
    }
}
$zigCommand = Get-Command $Zig -CommandType Application -ErrorAction SilentlyContinue
if (!$zigCommand) { throw 'Cannot find zig.exe. Add Zig to PATH or pass -Zig <path-to-zig.exe>.' }
$compiler = $zigCommand.Source
$engine = (Resolve-Path -LiteralPath $Godot).Path
$source = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot 'street_kernels.c')).Path
$destination = (New-Item -ItemType Directory -Path $OutputDir -Force).FullName
$dllName = 'street_kernels.windows.x86_64.dll'
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')
$buildId = 'superbro-zig-' + [guid]::NewGuid().ToString('N')
$scratch = (New-Item -ItemType Directory -Path (Join-Path $tempRoot $buildId)).FullName
$staged = Join-Path $destination ($buildId + '.tmp')

try {
    Push-Location -LiteralPath $scratch
    try {
        # The executable supplies the exact GDExtension C ABI for this engine build.
        & $engine --headless --dump-gdextension-interface | Out-Host
        if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath 'gdextension_interface.h')) {
            throw 'Godot failed to generate gdextension_interface.h'
        }
        & $compiler cc -target x86_64-windows-gnu -std=c11 -O3 -DNDEBUG -Wall -Wextra -shared -s -I . $source -o $dllName
        if ($LASTEXITCODE -ne 0) { throw "zig cc exited with code $LASTEXITCODE" }
        Copy-Item -LiteralPath $dllName -Destination $staged
    } finally {
        Pop-Location
    }
    $target = Join-Path $destination $dllName
    if ([IO.File]::Exists($target)) {
        [IO.File]::Replace($staged, $target, [NullString]::Value)
    } else {
        [IO.File]::Move($staged, $target)
    }
    Write-Output $target
} finally {
    if (Test-Path -LiteralPath $staged) { Remove-Item -LiteralPath $staged -Force }
    if ((Split-Path $scratch -Parent) -eq $tempRoot -and (Split-Path $scratch -Leaf) -eq $buildId) {
        Remove-Item -LiteralPath $scratch -Recurse -Force
    }
}
