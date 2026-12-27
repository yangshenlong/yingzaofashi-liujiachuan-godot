#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Godot,
    [string] $Template,
    [switch] $SkipInputTest
)
$ErrorActionPreference = 'Stop'
$Version = '0.0.4'
$root = Split-Path $PSScriptRoot -Parent
$project = Join-Path $root 'project'
$editor = (Resolve-Path -LiteralPath $Godot).Path
# PowerShell variable names are case-insensitive, so the engine version is not called $version.
$engineVersion = (& $editor --version | Select-Object -First 1)
if ($engineVersion -notmatch '^4\.8\.stable') { throw "Godot 4.8 stable required. Got $engineVersion" }
$work = Join-Path $root 'build'
$destination = Join-Path $root 'windows'
New-Item -ItemType Directory -Force -Path $work, $destination | Out-Null
$target = Join-Path $destination "Yingzao-Puzuo-v$Version-Windows-x64.exe"
$presets = Join-Path $project 'export_presets.cfg'
$original = [IO.File]::ReadAllText($presets)
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Invoke-GodotChecked([string] $LogName, [string[]] $GodotFlags) {
    # Output streams are redirected by the process, not by PowerShell: Windows
    # PowerShell 5.1 turns anything a native program writes to stderr into an error.
    $log = Join-Path $work "$LogName.log"
    $outFile = Join-Path $work "$LogName.out"
    $errFile = Join-Path $work "$LogName.err"
    $arguments = @('--path', $project, '--log-file', $log) + $GodotFlags
    $quoted = $arguments | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
    $process = Start-Process -FilePath $editor -ArgumentList $quoted -RedirectStandardOutput $outFile -RedirectStandardError $errFile -NoNewWindow -Wait -PassThru
    $rc = $process.ExitCode
    $console = [IO.File]::ReadAllText($outFile) + [IO.File]::ReadAllText($errFile)
    if ($rc -ne 0 -or $console -match '(?im)^(?:SCRIPT |SHADER )?(?:ERROR|WARNING):|CHECK FAILED:|RID allocations|Objects? still in use') {
        throw "Godot $LogName failed ($rc). See $log"
    }
    if ($LogName -eq 'input') {
        if ($console -notmatch 'QA_END count=[0-9]+ failed=0 ') { throw "Missing input test completion marker. See $log" }
        if ($console -notmatch 'JOINTS_OK study=5 pick_points=7 placement_actions=48' -or $console -notmatch 'ANGLE_CASES 12 FIT_EVENTS 588') {
            throw "Incomplete joinery or camera coverage. See $log"
        }
        $console -split "\r?\n" | Where-Object { $_ -match 'JOINTS_OK|MOUSE_DONE|ANGLE_CASES|QA_END' } | Write-Output
    }
}
try {
    if ($Template) {
        $exe = (Resolve-Path -LiteralPath $Template).Path.Replace('\', '/')
        $custom = $original.Replace('custom_template/release=""', 'custom_template/release="' + $exe + '"')
        [IO.File]::WriteAllText($presets, $custom, $utf8)
    }
    Invoke-GodotChecked 'import' @('--headless', '--import', '--quit')
    if (-not $SkipInputTest) {
        Invoke-GodotChecked 'input' @('--resolution', '1280x800', '--script', (Join-Path $PSScriptRoot 'input_test.gd'), '--quit-after', '720')
    }
    Invoke-GodotChecked 'export' @('--headless', '--export-release', 'Windows Desktop', $target)
    $result = Get-Item -LiteralPath $target
    if ($result.VersionInfo.FileVersion -ne "$Version.0" -or $result.Length -lt 1000000) {
        throw 'Unexpected version or invalid Windows binary'
    }
    if (Test-Path -LiteralPath ([IO.Path]::ChangeExtension($target, 'pck'))) { throw 'Expected a single executable with embedded PCK' }
    Get-FileHash -LiteralPath $target -Algorithm SHA256 | Format-List
}
finally {
    if ($Template) {
        [IO.File]::WriteAllText($presets, $original, $utf8)
    }
}
