#requires -Version 5.1
<#
.SYNOPSIS
    Runs every test suite, then exports the Android packages of the drawing lesson.

.DESCRIPTION
    Needs Godot 4.8 stable with its export templates installed, a JDK 17 and an
    Android SDK, both paths set in Godot's editor settings (Export > Android).

    An AAB is a Gradle build. Its first run downloads the Gradle distribution
    (services.gradle.org, which redirects to GitHub) and the Android Gradle
    Plugin with its dependencies (Google's Maven, Maven Central, Gradle plugin
    portal). godot-lib is not downloaded: the exporter copies it from the
    installed templates. The build leaves a Gradle daemon running, which stops
    on its own after three idle hours. Use -Mirror where GitHub is out of reach.

.PARAMETER Godot
    Path to the Godot 4.8 stable console executable. Required.

.PARAMETER Targets
    APK, AAB or Both. Default APK.

.PARAMETER Configuration
    Release (default) or Debug.

.PARAMETER Keystore, KeystoreUser, KeystorePass
    Signing identity for a Release build. Pass them on the command line or from a
    local script outside the repository. They are written into the export presets
    only for the duration of the export and are never committed.
    A Debug build is signed with Godot's own debug keystore.
    A Release build without a keystore is refused by Godot; to get an installable
    Release build for testing, pass the debug keystore here
    (%APPDATA%\Godot\keystores\debug.keystore, user androiddebugkey, pass android).

.PARAMETER Mirror
    For networks where GitHub and Google are slow or blocked. Puts Aliyun's
    mirrors of google() and mavenCentral() ahead of them in the Gradle project
    and points the Gradle wrapper at Tencent's mirror of the distribution,
    pinned to the SHA256 Gradle publishes for it. The edits are undone after
    the export. Nothing else is mirrored.

.PARAMETER SkipTests
    Export without running the desktop and touch suites. Not recommended.

.EXAMPLE
    .\tools\build_mobile.ps1 -Godot C:\Godot\Godot_v4.8-stable_win64_console.exe

.EXAMPLE
    .\tools\build_mobile.ps1 -Godot $godot -Configuration Debug -Targets Both -Mirror

.EXAMPLE
    .\tools\build_mobile.ps1 -Godot $godot -Targets AAB -Keystore "$env:APPDATA\Godot\keystores\debug.keystore" -KeystoreUser androiddebugkey -KeystorePass android -SkipTests
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Godot,
    [ValidateSet('APK', 'AAB', 'Both')][string] $Targets = 'APK',
    [ValidateSet('Release', 'Debug')][string] $Configuration = 'Release',
    [string] $Keystore = '',
    [string] $KeystoreUser = '',
    [string] $KeystorePass = '',
    [switch] $Mirror,
    [switch] $SkipTests
)
$ErrorActionPreference = 'Stop'
$Version = '0.0.6'
$root = Split-Path $PSScriptRoot -Parent
$project = Join-Path $root 'project'
$destination = Join-Path $root 'android'
$work = Join-Path $root 'build'
$editor = (Resolve-Path -LiteralPath $Godot).Path
# PowerShell variable names are case-insensitive, so the engine version is not called $version.
$engineVersion = (& $editor --version | Select-Object -First 1)
if ($engineVersion -notmatch '^4\.8\.stable') { throw "Godot 4.8 stable required. Got $engineVersion" }
if ($Keystore) { $Keystore = (Resolve-Path -LiteralPath $Keystore).Path.Replace('\', '/') }
elseif ($Configuration -eq 'Release') {
    throw 'A Release build needs -Keystore, -KeystoreUser and -KeystorePass. See the help for a test build.'
}
New-Item -ItemType Directory -Force -Path $work, $destination | Out-Null
$utf8 = New-Object System.Text.UTF8Encoding($false)

# The Gradle distribution of Godot 4.8's Android template and the SHA256 Gradle
# publishes for it at downloads.gradle.org/distributions/gradle-8.14.5-bin.zip.sha256
$gradleVersion = '8.14.5'
$gradleSha256 = '6f74b601422d6d6fc4e1f9a1ab6522f642c2fdcbc15ae33ebd30ba3d7198e854'
$wrapper = Join-Path $project 'android\build\gradle\wrapper\gradle-wrapper.properties'

# Files that are edited for the duration of the export only.
$presets = Join-Path $project 'export_presets.cfg'
$gradleFiles = @(
    (Join-Path $project 'android\build\settings.gradle'),
    (Join-Path $project 'android\build\build.gradle'),
    $wrapper
)
$originals = @{}
foreach ($file in (@($presets) + $gradleFiles)) {
    if (Test-Path -LiteralPath $file) { $originals[$file] = [IO.File]::ReadAllText($file) }
}

function Invoke-Godot([string] $LogName, [string[]] $GodotFlags) {
    # Output streams are redirected by the process, not by PowerShell: Windows
    # PowerShell 5.1 turns anything a native program writes to stderr into an error.
    $log = Join-Path $work "$LogName.log"
    $outFile = Join-Path $work "$LogName.out"
    $errFile = Join-Path $work "$LogName.err"
    $arguments = @('--path', $project, '--log-file', $log) + $GodotFlags
    $quoted = $arguments | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
    $process = Start-Process -FilePath $editor -ArgumentList $quoted -RedirectStandardOutput $outFile -RedirectStandardError $errFile -NoNewWindow -PassThru
    # WaitForExit waits for Godot alone. Start-Process -Wait would also wait for
    # the Gradle daemon an AAB build leaves behind. The handle is read before
    # the wait: Windows PowerShell 5.1 leaves ExitCode empty otherwise.
    $null = $process.Handle
    $process.WaitForExit()
    $rc = $process.ExitCode
    if ($null -eq $rc) { throw "No exit code from Godot $LogName. See $log" }
    $console = [IO.File]::ReadAllText($outFile) + [IO.File]::ReadAllText($errFile)
    # Godot 4.8's Android export plugin reports this while a headless editor
    # exits after a Gradle build. The package is complete by then.
    $console = $console -replace '(?m)^ERROR: EditorSettings not instantiated yet when getting setting "export/android/shutdown_adb_on_exit"\.\r?\n(?:[ \t]+at: [^\r\n]*\r?\n)*', ''
    if ($rc -ne 0 -or $console -match '(?im)^(?:SCRIPT |SHADER )?(?:ERROR|WARNING):|CHECK FAILED:|RID allocations|Objects? still in use') {
        $console -split "\r?\n" | Where-Object { $_ -match 'CHECK FAILED|ERROR' } | Select-Object -First 20 | Write-Output
        throw "Godot $LogName failed ($rc). See $log"
    }
    return $console
}

function Assert-Marker([string] $Console, [string] $Pattern, [string] $LogName) {
    if ($Console -notmatch $Pattern) { throw "Missing completion marker in $LogName. See build\$LogName.console" }
    $Console -split "\r?\n" | Where-Object { $_ -match 'QA_END|TOUCH_DONE|TEXT_AUDIT|MOUSE_DONE' } | Write-Output
}

function Add-Mirrors([string[]] $Files) {
    foreach ($file in $Files) {
        if (-not (Test-Path -LiteralPath $file)) { continue }
        $text = [IO.File]::ReadAllText($file)
        $text = $text.Replace('google()', 'maven { url = "https://maven.aliyun.com/repository/google" }' + "`n        " + 'google()')
        $text = $text.Replace('mavenCentral()', 'maven { url = "https://maven.aliyun.com/repository/central" }' + "`n        " + 'mavenCentral()')
        if ($file -eq $wrapper) {
            $text = $text.Replace("https\://services.gradle.org/distributions/gradle-$gradleVersion-bin.zip",
                                  "https\://mirrors.cloud.tencent.com/gradle/gradle-$gradleVersion-bin.zip")
            if ($text -notmatch '(?m)^distributionSha256Sum=') { $text = $text.TrimEnd() + "`ndistributionSha256Sum=$gradleSha256`n" }
        }
        [IO.File]::WriteAllText($file, $text, $utf8)
    }
}

function Assert-Package([string] $Path) {
    # Opens the package as a zip. An APK keeps the engine under lib/ and the
    # lesson under assets/, an AAB under base/lib/ and an asset pack. Both must
    # carry the engine for the two ABIs, the joinery data, the scripts and the project.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($Path)
    try {
        $names = @($zip.Entries | ForEach-Object { $_.FullName })
        $wanted = @('arm64-v8a/libgodot_android.so', 'armeabi-v7a/libgodot_android.so', 'assets/joinery.json', 'project.binary',
                    'handdesk.gdc', 'joint_study.gdc', 'AndroidManifest.xml')
        $missing = @($wanted | Where-Object { $needle = $_; -not ($names | Where-Object { $_ -eq $needle -or $_.EndsWith('/' + $needle) }) })
        if ($missing) { throw "$([IO.Path]::GetFileName($Path)) is missing $($missing -join ', ')" }
    }
    finally { $zip.Dispose() }
}

try {
    if (-not $SkipTests) {
        Invoke-Godot 'import' @('--headless', '--import', '--quit') | Out-Null
        $desktop = Invoke-Godot 'input' @('--resolution', '1280x800', '--script', (Join-Path $PSScriptRoot 'input_test.gd'), '--quit-after', '720')
        Assert-Marker $desktop 'QA_END count=[0-9]+ failed=0 ' 'input'
        $phone = Invoke-Godot 'touch_phone' @('--resolution', '1280x576', '--script', (Join-Path $PSScriptRoot 'touch_test.gd'), '--quit-after', '6000', '--', '--puzuo-profile=phone', '--puzuo-dpi=236')
        Assert-Marker $phone 'TOUCH_DONE profile=phone .* failures=0' 'touch_phone'
        $tablet = Invoke-Godot 'touch_tablet' @('--resolution', '1600x960', '--script', (Join-Path $PSScriptRoot 'touch_test.gd'), '--quit-after', '6000', '--', '--puzuo-profile=tablet', '--puzuo-dpi=152')
        Assert-Marker $tablet 'TOUCH_DONE profile=tablet .* failures=0' 'touch_tablet'
        # The same phone window as a smaller screen measures: 57.6 mm across the short
        # edge (a 6.67-inch phone as the app measures it), then 51.5 mm (a larger
        # display-size setting). Both switch the phone layout to its compact tray.
        $small = Invoke-Godot 'touch_small' @('--resolution', '1280x576', '--script', (Join-Path $PSScriptRoot 'touch_test.gd'), '--quit-after', '6000', '--', '--puzuo-profile=phone', '--puzuo-dpi=254')
        Assert-Marker $small 'TOUCH_DONE profile=phone .* failures=0' 'touch_small'
        $tiny = Invoke-Godot 'touch_tiny' @('--resolution', '1280x576', '--script', (Join-Path $PSScriptRoot 'touch_test.gd'), '--quit-after', '6000', '--', '--puzuo-profile=phone', '--puzuo-dpi=284')
        Assert-Marker $tiny 'TOUCH_DONE profile=phone .* failures=0' 'touch_tiny'
    }

    # Signing identity goes into the presets for this export only.
    if ($Keystore) {
        $text = [IO.File]::ReadAllText($presets)
        $block = "keystore/debug=`"$Keystore`"`nkeystore/debug_user=`"$KeystoreUser`"`nkeystore/debug_password=`"$KeystorePass`"`n" +
                 "keystore/release=`"$Keystore`"`nkeystore/release_user=`"$KeystoreUser`"`nkeystore/release_password=`"$KeystorePass`"`n"
        if (([regex]::Matches($text, 'package/signed=true')).Count -ne 2) { throw 'Unexpected export_presets.cfg: expected two Android presets' }
        [IO.File]::WriteAllText($presets, $text.Replace('package/signed=true', $block + 'package/signed=true'), $utf8)
    }
    if ($Mirror) { Add-Mirrors $gradleFiles }

    $mode = if ($Configuration -eq 'Debug') { '--export-debug' } else { '--export-release' }
    $outputs = @()
    if ($Targets -in @('APK', 'Both')) {
        $apk = Join-Path $destination "Yingzao-Puzuo-v$Version-arm-$($Configuration.ToLower()).apk"
        Invoke-Godot "export_apk_$Configuration" @('--headless', $mode, 'Android APK', $apk) | Out-Null
        $outputs += $apk
    }
    if ($Targets -in @('AAB', 'Both')) {
        # The Gradle project is created from the template on first use. It is
        # committed, so this only happens to a checkout that lost it.
        if (-not (Test-Path -LiteralPath $gradleFiles[1])) {
            try { Invoke-Godot 'aab_setup' @('--headless', $mode, 'Android AAB', (Join-Path $work 'setup.aab')) | Out-Null }
            catch { Write-Output 'Gradle project created; continuing with the real build.' }
            # The wrapper properties did not exist when the mirrors were applied.
            if ($Mirror -and (Test-Path -LiteralPath $wrapper) -and -not $originals.ContainsKey($wrapper)) {
                $originals[$wrapper] = [IO.File]::ReadAllText($wrapper)
                Add-Mirrors @($wrapper)
            }
        }
        $aab = Join-Path $destination "Yingzao-Puzuo-v$Version-$($Configuration.ToLower()).aab"
        Invoke-Godot "export_aab_$Configuration" @('--headless', $mode, 'Android AAB', $aab) | Out-Null
        $outputs += $aab
    }

    foreach ($file in $outputs) {
        $item = Get-Item -LiteralPath $file
        if ($item.Length -lt 10MB) { throw "Suspiciously small package: $file" }
        Assert-Package $file
        Write-Output ("{0}  {1:N1} MB" -f $item.Name, ($item.Length / 1MB))
        Get-FileHash -LiteralPath $file -Algorithm SHA256 | Format-List
    }
}
finally {
    foreach ($file in $originals.Keys) { [IO.File]::WriteAllText($file, $originals[$file], $utf8) }
}
