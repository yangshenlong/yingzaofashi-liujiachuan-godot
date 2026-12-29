#requires -Version 5.1
<#
.SYNOPSIS
    Exports the iOS Xcode project from Windows. The IPA itself still needs macOS.

.DESCRIPTION
    Godot writes an Xcode project from any desktop. Copy the folder to a Mac,
    open the .xcodeproj, choose your Team under Signing & Capabilities, then
    Archive. Needs Godot 4.8 stable with the iOS export templates installed
    and Python 3.8+ for the check that closes the export.

    The iOS preset in export_presets.cfg stays exactly as committed. Godot
    refuses to export without an App Store Team ID and a bundle identifier, so
    the preset is edited for the export only. Team and identifier are not
    secrets, but yours belong in your signing setup, not in the repository.

.PARAMETER Godot
    Path to the Godot 4.8 stable console executable. Required.

.PARAMETER Team
    Your App Store Team ID (ten characters). Default: a placeholder Xcode
    replaces when you pick the team.

.PARAMETER BundleIdentifier
    The app's identifier. Default: the Android package name of this app.

.EXAMPLE
    .\tools\build_ios.ps1 -Godot C:\Godot\Godot_v4.8-stable_win64_console.exe

.EXAMPLE
    .\tools\build_ios.ps1 -Godot $godot -Team A1B2C3D4E5 -BundleIdentifier com.example.puzuo
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Godot,
    [string] $Team = 'XXXXXXXXXX',
    [string] $BundleIdentifier = 'com.yangshenlong.yingzao.puzuo'
)
$ErrorActionPreference = 'Stop'
$Version = '0.0.5'
$root = Split-Path $PSScriptRoot -Parent
$project = Join-Path $root 'project'
$editor = (Resolve-Path -LiteralPath $Godot).Path
# PowerShell variable names are case-insensitive, so the engine version is not called $version.
$engineVersion = (& $editor --version | Select-Object -First 1)
if ($engineVersion -notmatch '^4\.8\.stable') { throw "Godot 4.8 stable required. Got $engineVersion" }
if ($Team -notmatch '^[A-Z0-9]{10}$') { throw 'Team must be the ten-character App Store Team ID.' }
if ($BundleIdentifier -notmatch '^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$') { throw "Not a bundle identifier: $BundleIdentifier" }
# Xcode takes the project name from the file name Godot is given: dots would be
# cut off as extensions. Everything it writes lands next to that file, so the
# name is used twice to keep the project in a folder of its own.
$name = "Yingzao-Puzuo-v$($Version.Replace('.', '_'))"
$destination = Join-Path $root "ios\Xcode\$name"
$work = Join-Path $root 'build'
$presets = Join-Path $project 'export_presets.cfg'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$original = [IO.File]::ReadAllText($presets)
$python = Get-Command python -ErrorAction SilentlyContinue
if (-not $python) { $python = Get-Command python3 -ErrorAction SilentlyContinue }
if (-not $python) { throw 'Python 3.8+ is needed to check the exported project.' }

function Set-Option([string] $Section, [string] $Key, [string] $Value) {
    # Replaces the first line that sets the key, or adds one at the end.
    $newline = if ($Section.Contains("`r`n")) { "`r`n" } else { "`n" }
    $lines = $Section -split "`r?`n"
    for ($i = 0; $i -lt $lines.Length; $i++) {
        if ($lines[$i].StartsWith($Key + '=')) {
            $lines[$i] = $Key + '="' + $Value + '"'
            return ($lines -join $newline)
        }
    }
    return $Section.TrimEnd() + $newline + $Key + '="' + $Value + '"' + $newline
}

try {
    # Only the iOS preset is edited: its section is the last one in the file.
    $sections = ([regex]'(?m)(?=^\[preset\.3\.options\])').Split($original, 2)
    if ($sections.Length -ne 2) { throw 'Unexpected export_presets.cfg: the iOS options are not the last section.' }
    $ios = Set-Option $sections[1] 'application/export_project_only' 'true'
    $ios = Set-Option $ios 'application/app_store_team_id' $Team
    $ios = Set-Option $ios 'application/bundle_identifier' $BundleIdentifier
    [IO.File]::WriteAllText($presets, $sections[0] + $ios, $utf8)

    New-Item -ItemType Directory -Force -Path $work, $destination | Out-Null
    $log = Join-Path $work 'export_ios.log'
    $outFile = Join-Path $work 'export_ios.out'
    $errFile = Join-Path $work 'export_ios.err'
    # Output streams are redirected by the process, not by PowerShell: Windows
    # PowerShell 5.1 turns anything a native program writes to stderr into an error.
    $arguments = @('--path', $project, '--log-file', $log, '--headless', '--export-release', 'iOS', (Join-Path $destination $name))
    $quoted = $arguments | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
    $process = Start-Process -FilePath $editor -ArgumentList $quoted -RedirectStandardOutput $outFile -RedirectStandardError $errFile -NoNewWindow -PassThru
    # The handle is read before the wait: Windows PowerShell 5.1 leaves ExitCode empty otherwise.
    $null = $process.Handle
    $process.WaitForExit()
    $rc = $process.ExitCode
    if ($null -eq $rc) { throw "No exit code from Godot. See $log" }
    $console = [IO.File]::ReadAllText($outFile) + [IO.File]::ReadAllText($errFile)
    # Godot on a desktop other than macOS reports that it leaves the Xcode
    # project unbuilt, then that the export finished with warnings. Both are
    # what this script asks for. The first message is in the editor's language,
    # so it is told by the words every translation keeps: Xcode, .ipa, macOS.
    $console = $console -replace '(?m)^WARNING: Xcode [^\r\n]*\.ipa [^\r\n]*macOS[^\r\n]*\r?\n(?:[ \t]+at: [^\r\n]*\r?\n)*', ''
    $console = $console -replace '(?m)^WARNING: Project export for preset "[^"]*" completed with warnings\.\r?\n(?:[ \t]+at: [^\r\n]*\r?\n)*', ''
    if ($rc -ne 0 -or $console -match '(?im)^(?:SCRIPT |SHADER )?(?:ERROR|WARNING):|CHECK FAILED:|RID allocations|Objects? still in use') {
        $console -split "\r?\n" | Where-Object { $_ -match 'ERROR|WARNING' } | Select-Object -First 20 | Write-Output
        throw "Godot export_ios failed ($rc). See $log"
    }
}
finally {
    [IO.File]::WriteAllText($presets, $original, $utf8)
}

# Godot's Info.plist needs the landscape fix; the check also reads the Xcode
# project and the package for everything the lesson needs on a device.
& $python.Source -I (Join-Path $PSScriptRoot 'ios_project_fix.py') $destination
if ($LASTEXITCODE -ne 0) { throw "The exported Xcode project is incomplete. See the lines marked MISSING above." }
Write-Output ''
Write-Output "Xcode project: ios/Xcode/$name"
Write-Output 'Open the .xcodeproj on a Mac, choose your Team under Signing & Capabilities, set the bundle identifier to yours, then Archive.'
