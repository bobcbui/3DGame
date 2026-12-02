param(
    [string]$Zig = 'C:\Code\zig-x86_64-windows-0.17.1\zig.exe',
    [string]$Godot = 'C:\Code\godotengine\Godot_v4.7.2-stable_win64.exe'
)
$ErrorActionPreference = 'Stop'
$headers = Join-Path ([System.IO.Path]::GetTempPath()) ('morph-cloth-' + [guid]::NewGuid())
$null = New-Item -ItemType Directory -Path $headers
Push-Location $PSScriptRoot
try {
    $process = Start-Process -FilePath $Godot -ArgumentList '--headless','--dump-gdextension-interface' -WorkingDirectory $headers -PassThru -Wait -WindowStyle Hidden
    if ($process.ExitCode -ne 0) { throw 'Godot could not generate its GDExtension header.' }
    $null = New-Item -ItemType Directory -Force -Path bin
    & $Zig build-lib kernel.zig extension.c -I $headers -lc -luser32 -lwtsapi32 -dynamic -target x86_64-windows-gnu -mcpu baseline -O ReleaseFast -fstrip -fno-emit-implib "-femit-bin=$headers/cloth.dll"
    if ($LASTEXITCODE -ne 0) { throw "Zig exited with code $LASTEXITCODE." }
    $destination = Join-Path $PSScriptRoot 'bin/morph_cloth.dll'
    $stage = "$destination.$([guid]::NewGuid()).tmp"
    try {
        Copy-Item -LiteralPath "$headers/cloth.dll" -Destination $stage
        if ([IO.File]::Exists($destination)) {
            [IO.File]::Replace($stage, $destination, [System.Management.Automation.Language.NullString]::Value)
        } else {
            [IO.File]::Move($stage, $destination)
        }
    } finally {
        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage }
    }
} finally {
    Pop-Location
    Get-ChildItem -LiteralPath $headers -File | Remove-Item -Force
    Remove-Item -LiteralPath $headers
}
