#requires -Version 5.1
<#
.SYNOPSIS
    Runs the lesson on Android emulators and drives it with adb.

.DESCRIPTION
    This is the only test that runs the real Android runtime. It boots a
    phone-sized and a tablet-sized AVD without a window, installs an x86_64
    build of the lesson, starts it, and then taps, drags and turns it the way a
    finger would. After every step it saves a screenshot under
    build/emulator/ and checks what can be checked: the process is alive, the
    display is in landscape, the screen changed where the step should have changed
    it (screenshot hash), and logcat holds no Godot or runtime error. Two kinds of
    step go further: a finger held on a control is photographed while it is still
    down, and the control's rectangle must have changed colour against the resting
    screen; and a step may require the screen to be identical, hash for hash, to
    the screen there was before the model was turned. The screenshots are the
    visual evidence; look at them after a run.

    adb sends one finger at a time. Two-finger gestures, a second finger during
    a drag and double taps are covered by tools/touch_test.gd with synthetic
    events, not here.

    Needs hardware acceleration (Windows Hypervisor Platform on Windows), the
    SDK packages "emulator" and "system-images;android-34;default;x86_64", and
    platform-tools. The AVDs are created on first use and reused after that.
    The shipped packages are arm64; the x86_64 build this test installs is
    made from the same project for the emulator only.

.PARAMETER Godot
    Path to the Godot 4.8 stable console executable. Required unless -SkipBuild
    finds the emulator package already built.

.PARAMETER Profile
    Phone (Pixel 6: 1080x2400, 420 dpi, about 65 mm short edge), Tablet
    (Pixel Tablet: 2560x1600, 320 dpi, about 127 mm) or Both. Default Both.

.PARAMETER SkipBuild
    Reuse build/emulator/*-x86_64-debug.apk instead of exporting it again.

.EXAMPLE
    .\tools\emulator_test.ps1 -Godot C:\Godot\Godot_v4.8-stable_win64_console.exe
#>
[CmdletBinding()]
param(
    [string] $Godot = '',
    [ValidateSet('Phone', 'Tablet', 'Both')][string] $Profile = 'Both',
    [switch] $SkipBuild
)
$ErrorActionPreference = 'Stop'
$Version = '0.0.4'
$root = Split-Path $PSScriptRoot -Parent
$project = Join-Path $root 'project'
$work = Join-Path $root 'build\emulator'
New-Item -ItemType Directory -Force -Path $work | Out-Null
$sdk = $env:ANDROID_HOME
if (-not $sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
if (-not (Test-Path -LiteralPath $sdk)) { throw "Android SDK not found at $sdk. Set ANDROID_HOME." }
$adb = Join-Path $sdk 'platform-tools\adb.exe'
$emulator = Join-Path $sdk 'emulator\emulator.exe'
$avdmanager = Join-Path $sdk 'cmdline-tools\latest\bin\avdmanager.bat'
$image = 'system-images;android-34;default;x86_64'
foreach ($tool in @($adb, $emulator, $avdmanager, (Join-Path $sdk "system-images\android-34\default\x86_64\system.img"))) {
    if (-not (Test-Path -LiteralPath $tool)) { throw "Missing $tool. Install with sdkmanager: emulator, $image, platform-tools, cmdline-tools" }
}
$utf8 = New-Object System.Text.UTF8Encoding($false)
$package = 'com.yangshenlong.yingzao.puzuo'
$failures = 0
$checks = 0
$retries = 0
Add-Type -AssemblyName System.Drawing

function Note([string] $Text) { Write-Output $Text }
function Check([bool] $Condition, [string] $What) {
    $script:checks++
    if (-not $Condition) { $script:failures++; Write-Output "FAILED: $What" } else { Write-Output "ok     $What" }
}
# adb prints CRLF; trailing whitespace breaks comparisons.
function Adb([string] $Serial, [string[]] $Arguments) {
    # adb writes ordinary notices to stderr; under ErrorActionPreference Stop
    # Windows PowerShell 5.1 turns each into a terminating error, so the
    # preference is relaxed for the call and the lines are taken as text.
    $preference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $lines = & $adb -s $Serial @Arguments 2>&1
    }
    finally {
        $ErrorActionPreference = $preference
    }
    return (($lines | ForEach-Object { "$_".TrimEnd() }) -join "`n")
}
function Shot([string] $Serial, [string] $Name) {
    # The screenshot is binary: it goes to its file through a redirected stream,
    # never through PowerShell's pipeline.
    $png = Join-Path $work "$Name.png"
    $process = Start-Process -FilePath $adb -ArgumentList @('-s', $Serial, 'exec-out', 'screencap', '-p') -RedirectStandardOutput $png -RedirectStandardError (Join-Path $work 'screencap.err') -NoNewWindow -PassThru
    $null = $process.Handle
    $process.WaitForExit()
    Start-Sleep -Milliseconds 300
    return $png
}
function PngSize([string] $Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -lt 24) { return @(0, 0) }
    $w = ([int]$bytes[16] -shl 24) -bor ([int]$bytes[17] -shl 16) -bor ([int]$bytes[18] -shl 8) -bor [int]$bytes[19]
    $h = ([int]$bytes[20] -shl 24) -bor ([int]$bytes[21] -shl 16) -bor ([int]$bytes[22] -shl 8) -bor [int]$bytes[23]
    return @($w, $h)
}
function Rotation([string] $Serial) {
    # Matched here rather than in the shell: the pattern would have to travel
    # through adb and the device shell with its quotes intact.
    $text = Adb $Serial @('shell', 'dumpsys', 'window', 'displays')
    if ($text -match 'mDisplayRotation=(\w+)') { return $Matches[1] }
    return ''
}
function Alive([string] $Serial) {
    return (Adb $Serial @('shell', 'pidof', $package)).Trim() -ne ''
}
function LogErrors([string] $Serial) {
    # Godot's warnings reach logcat with the E level as well; only errors count.
    $text = Adb $Serial @('logcat', '-d', '-s', 'godot:E', 'AndroidRuntime:E')
    return @($text -split "`n" | Where-Object { $_ -match 'ERROR:|FATAL|Exception' -and $_ -notmatch 'SurfaceSyncGroup' })
}
function Wait-Alive([string] $Serial, [int] $Seconds) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    $alive = Alive $Serial
    while ((Get-Date) -lt $deadline -and -not $alive) {
        Start-Sleep -Seconds 2
        $alive = Alive $Serial
    }
    return $alive
}
function Mean-Colour([string] $Path, [int[]] $Box) {
    # Mean colour of a rectangle of screen pixels, x y width height.
    $bitmap = New-Object System.Drawing.Bitmap $Path
    try {
        $r = 0.0; $g = 0.0; $b = 0.0; $count = 0
        for ($y = $Box[1]; $y -lt ($Box[1] + $Box[3]); $y += 4) {
            for ($x = $Box[0]; $x -lt ($Box[0] + $Box[2]); $x += 4) {
                $c = $bitmap.GetPixel($x, $y)
                $r += $c.R; $g += $c.G; $b += $c.B; $count++
            }
        }
        # A comma binds tighter than a slash in PowerShell: each quotient needs its brackets.
        return @(($r / $count), ($g / $count), ($b / $count))
    }
    finally { $bitmap.Dispose() }
}

# The shipped presets exclude x86_64. It is switched on in the APK preset for
# this export only; the file is put back afterwards whatever happens.
$apk = Join-Path $work "Yingzao-Puzuo-v$Version-x86_64-debug.apk"
if (-not $SkipBuild -or -not (Test-Path -LiteralPath $apk)) {
    if (-not $Godot) { throw '-Godot is required to build the emulator package (or pass -SkipBuild with one already built).' }
    $editor = (Resolve-Path -LiteralPath $Godot).Path
    $presets = Join-Path $project 'export_presets.cfg'
    $original = [IO.File]::ReadAllText($presets)
    try {
        $index = $original.IndexOf('architectures/x86_64=false')
        if ($index -lt 0 -or $original.IndexOf('architectures/x86_64=false', $index + 1) -lt 0) { throw 'Unexpected export_presets.cfg: expected two Android presets.' }
        [IO.File]::WriteAllText($presets, $original.Substring(0, $index) + 'architectures/x86_64=true' + $original.Substring($index + 'architectures/x86_64=false'.Length), $utf8)
        Remove-Item -LiteralPath $apk -ErrorAction SilentlyContinue
        $out = Join-Path $work 'export.out'
        $err = Join-Path $work 'export.err'
        $arguments = @('--headless', '--path', $project, '--export-debug', 'Android APK', $apk)
        $quoted = $arguments | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
        $process = Start-Process -FilePath $editor -ArgumentList $quoted -RedirectStandardOutput $out -RedirectStandardError $err -NoNewWindow -PassThru
        $null = $process.Handle
        $process.WaitForExit()
        $console = [IO.File]::ReadAllText($out) + [IO.File]::ReadAllText($err)
        if ($null -eq $process.ExitCode -or $process.ExitCode -ne 0 -or $console -match '(?im)^(?:SCRIPT |SHADER )?ERROR:|CHECK FAILED:') { throw "Building the emulator package failed. See $out" }
    }
    finally {
        [IO.File]::WriteAllText($presets, $original, $utf8)
    }
}
Note "emulator package: $apk"

# Device profiles: the taps are in pixels of these panels, so a profile with
# other dimensions needs its own steps.
$profiles = @(
    @{ name = 'phone'; avd = 'puzuo_phone'; device = 'pixel_6'; port = 5554 },
    @{ name = 'tablet'; avd = 'puzuo_tablet'; device = 'pixel_tablet'; port = 5556 }
)
if ($Profile -ne 'Both') { $profiles = @($profiles | Where-Object { $_.name -eq $Profile.ToLower() }) }

foreach ($p in $profiles) {
    $name = $p.name
    $serial = "emulator-$($p.port)"
    $tag = "[$name]"
    Note ""
    Note "$tag === $name ($($p.device)) ==="
    if (-not (Test-Path -LiteralPath (Join-Path $env:USERPROFILE ".android\avd\$($p.avd).avd"))) {
        # Run through cmd so the semicolons in the package name reach avdmanager
        # intact. Its notices go to stderr, which must not stop the script.
        $ErrorActionPreference = 'Continue'
        $null = & cmd.exe /c "`"$avdmanager`" create avd -n $($p.avd) -k `"$image`" -d $($p.device)" 2>&1
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($code -ne 0) { throw "Could not create the AVD $($p.avd)." }
    }
    $boot = Start-Process -FilePath $emulator -ArgumentList @('-avd', $p.avd, '-no-window', '-no-audio', '-no-boot-anim', '-no-snapshot', '-gpu', 'host', '-memory', '2048', '-port', "$($p.port)") -RedirectStandardOutput (Join-Path $work "$name.emulator.out") -RedirectStandardError (Join-Path $work "$name.emulator.err") -NoNewWindow -PassThru
    try {
        $null = $boot.Handle
        $deadline = (Get-Date).AddMinutes(6)
        $booted = $false
        while ((Get-Date) -lt $deadline -and -not $booted) {
            if ($boot.HasExited) { throw "The emulator exited during boot. See $name.emulator.err" }
            $booted = (Adb $serial @('shell', 'getprop sys.boot_completed')).Trim() -eq '1'
            if (-not $booted) { Start-Sleep -Seconds 3 }
        }
        Check $booted "$name booted within six minutes"
        # Straight after sys.boot_completed the system is still settling: an
        # app launched at once was seen to fail starting or to come up frozen.
        Start-Sleep -Seconds 25
        $size = Adb $serial @('shell', 'wm size')
        Note "$tag wm size: $size"

        $null = Adb $serial @('install', '-r', $apk)
        Check ((Adb $serial @('shell', 'pm', 'list', 'packages', $package)) -match [regex]::Escape($package)) "$name package installed"
        $launch = @('shell', 'monkey', '-p', $package, '-c', 'android.intent.category.LAUNCHER', '1')
        $null = Adb $serial @('logcat', '-c')
        $null = Adb $serial @($launch)
        $alive = Wait-Alive $serial 30
        if (-not $alive) {
            # Seen once on a phone AVD straight after a cold boot: the engine
            # gave up starting ("!_start_success" in logcat) and the second
            # launch worked. One retry; what the first attempt logged is kept.
            Note "$tag first launch did not start, launching again:"
            foreach ($line in (LogErrors $serial)) { Note "       $line" }
            # Everything the attempt logged, for finding out why.
            $firstLog = Join-Path $work "$name.first-launch.log"
            [IO.File]::WriteAllText($firstLog, (Adb $serial @('logcat', '-d', '-s', 'godot', 'Godot', 'GodotActivity', 'AndroidRuntime')), $utf8)
            Note "       full log: $firstLog"
            $script:retries++
            Start-Sleep -Seconds 10
            $null = Adb $serial @('logcat', '-c')
            $null = Adb $serial @($launch)
            $alive = Wait-Alive $serial 30
        }
        Check $alive "$name process alive after launch"
        # A phone panel is portrait until the app asks for landscape; a tablet
        # panel is landscape to begin with.
        if ($name -ne 'tablet') {
            $deadline = (Get-Date).AddSeconds(20)
            while ((Get-Date) -lt $deadline -and (Rotation $serial) -in @('ROTATION_0', 'ROTATION_180', '')) { Start-Sleep -Seconds 2 }
            Check ((Rotation $serial) -notin @('ROTATION_0', 'ROTATION_180', '')) "$name display turned to landscape on launch ($((Rotation $serial)))"
        }
        Start-Sleep -Seconds 3

        $steps = switch ($name) {
            'phone' { @(
                @{ what = 'front'; taps = @(); shot = 1 },
                @{ what = 'notice dismissed'; taps = ,@(1548, 528); shot = 1 },
                @{ what = 'start tapped'; changes = $true; taps = ,@(550, 914); shot = 1 },
                @{ what = 'turned the other way up'; rotate = $true; shot = 1 },
                @{ what = 'turned back'; rotateBack = $true; shot = 0 },
                @{ what = 'stage 2 opened'; changes = $true; taps = ,@(2028, 948); shot = 1 },
                @{ what = 'cap beam dragged into place'; changes = $true; swipes = ,@(1842, 966, 1031, 468, 1200); shot = 1 },
                @{ what = 'detail sheet held open'; changes = $true; swipes = ,@(1842, 474, 1842, 474, 900); shot = 1 },
                @{ what = 'back closed the sheet'; keys = @(4); shot = 0 },
                @{ what = 'back cleared the selection'; keys = @(4); shot = 0 },
                @{ what = 'back asked about leaving'; changes = $true; keys = @(4); shot = 1 },
                @{ what = 'drawer folded'; changes = $true; taps = @(1578, 714), @(1580, 330); shot = 1 },
                # A finger held on the top-bar help button: the button must change
                # colour while the finger is down. Letting go opens the help sheet,
                # whose licence button and close icon are then used in place.
                @{ what = 'help button held down'; hold = @(2262, 112, 3000); pressBox = @(2190, 60, 150, 100); changes = $true; shot = 1 },
                @{ what = 'licences opened'; changes = $true; taps = ,@(1956, 134); shot = 1 },
                @{ what = 'licence text scrolled'; changes = $true; swipes = ,@(1500, 800, 1500, 200, 600); shot = 1 },
                @{ what = 'licences closed'; changes = $true; taps = ,@(2218, 134); shot = 1 },
                # One finger across the sketch turns the model; the side-view key
                # brings back exactly the screen there was before.
                @{ what = 'sketch dragged, model turned'; turns = $true; swipes = ,@(700, 700, 1000, 560, 500); shot = 1 },
                @{ what = 'side view restored'; restores = $true; taps = ,@(1368, 298); shot = 1 }
            ) }
            'tablet' { @(
                @{ what = 'front'; taps = @(); shot = 1 },
                @{ what = 'notice dismissed'; taps = ,@(1478, 401); shot = 1 },
                @{ what = 'start tapped'; changes = $true; taps = ,@(438, 1078); shot = 1 },
                @{ what = 'stage 2 opened'; changes = $true; taps = ,@(2157, 1446); shot = 1 },
                @{ what = 'card tapped'; changes = $true; taps = ,@(2340, 963); shot = 1 },
                @{ what = 'marker tapped, piece placed'; changes = $true; taps = ,@(913, 497); shot = 1 },
                @{ what = 'help button held down'; hold = @(2213, 108, 3000); pressBox = @(2128, 71, 174, 75); changes = $true; shot = 1 },
                @{ what = 'licences opened'; changes = $true; taps = ,@(776, 1295); shot = 1 },
                @{ what = 'licence text scrolled'; changes = $true; swipes = ,@(1280, 1100, 1280, 500, 600); shot = 1 },
                # The licence sheet is wider than the help sheet, so its close icon sits further right.
                @{ what = 'licences closed'; changes = $true; taps = ,@(2035, 292); shot = 1 },
                @{ what = 'sketch dragged, model turned'; turns = $true; swipes = ,@(700, 900, 1000, 760, 500); shot = 1 },
                @{ what = 'side view restored'; restores = $true; taps = ,@(1126, 296); shot = 1 }
            ) }
        }
        # In PowerShell, @(@(x, y)) collapses to a flat list, which would turn a
        # tap into two broken commands without a word of complaint. The lists
        # above are written to stay nested; this makes sure they did.
        foreach ($step in $steps) {
            if ($step.taps) { foreach ($t in $step.taps) { if ($t.Count -ne 2) { throw "Step '$($step.what)': a tap needs two numbers." } } }
            if ($step.swipes) { foreach ($s in $step.swipes) { if ($s.Count -ne 5) { throw "Step '$($step.what)': a swipe needs five numbers." } } }
            if ($step.hold -and $step.hold.Count -ne 3) { throw "Step '$($step.what)': a hold needs three numbers." }
            if ($step.pressBox -and $step.pressBox.Count -ne 4) { throw "Step '$($step.what)': pressBox needs four numbers." }
        }
        $n = 0
        $firstRotation = ''
        $script:lastHash = ''
        foreach ($step in $steps) {
            $n += $step.shot
            if ($step.turns) { $script:markHash = $script:lastHash }
            if ($step.hold) {
                # One finger that stays down: a swipe of one pixel over a long
                # duration, started in the background. The screenshot is taken while
                # the finger is still down, so the pressed control can be compared
                # with the resting screen; the finger then lifts by itself.
                $resting = Shot $serial ("{0}_press_resting" -f $name)
                $h = $step.hold
                $finger = Start-Process -FilePath $adb -ArgumentList @('-s', $serial, 'shell', 'input', 'swipe', "$($h[0])", "$($h[1])", "$([int]$h[0] + 1)", "$($h[1])", "$($h[2])") -RedirectStandardOutput (Join-Path $work 'hold.out') -RedirectStandardError (Join-Path $work 'hold.err') -NoNewWindow -PassThru
                $null = $finger.Handle
                Start-Sleep -Milliseconds ([int]($h[2] * 0.55))
                $held = Shot $serial ("{0}_{1:D2}_held_{2}" -f $name, $n, ($step.what -replace '[^a-z]+', '_').Trim('_'))
                if (-not $finger.WaitForExit(20000)) { Note "$tag the held touch has not ended" }
                Start-Sleep -Milliseconds 1500
                if ($step.pressBox) {
                    $box = $step.pressBox
                    $a = Mean-Colour $resting $box
                    $b = Mean-Colour $held $box
                    $delta = [Math]::Sqrt(($a[0] - $b[0]) * ($a[0] - $b[0]) + ($a[1] - $b[1]) * ($a[1] - $b[1]) + ($a[2] - $b[2]) * ($a[2] - $b[2]))
                    Check ($delta -gt 6) ("{0} control changed colour while the finger was down ({1:N1} of 255)" -f $name, $delta)
                }
            }
            if ($step.taps) { foreach ($t in $step.taps) { $null = Adb $serial @('shell', 'input', 'tap', "$($t[0])", "$($t[1])"); Start-Sleep -Milliseconds 1800 } }
            if ($step.swipes) { foreach ($s in $step.swipes) { $null = Adb $serial @('shell', 'input', 'swipe', "$($s[0])", "$($s[1])", "$($s[2])", "$($s[3])", "$($s[4])"); Start-Sleep -Milliseconds 2200 } }
            if ($step.keys) { foreach ($k in $step.keys) { $null = Adb $serial @('shell', 'input', 'keyevent', "$k"); Start-Sleep -Milliseconds 1500 } }
            if ($step.rotate) {
                $firstRotation = Rotation $serial
                $null = Adb $serial @('emu', 'rotate')
                Start-Sleep -Seconds 3
                $now = Rotation $serial
                Check ($now -ne $firstRotation) "$name display turned ($firstRotation -> $now) with the app in front"
            }
            if ($step.rotateBack) {
                # One call turns the virtual device by 90 degrees; the app only
                # allows landscape, so it takes a few calls to arrive back.
                for ($i = 0; $i -lt 4 -and (Rotation $serial) -ne $firstRotation; $i++) {
                    $null = Adb $serial @('emu', 'rotate')
                    Start-Sleep -Seconds 2
                }
                Check ((Rotation $serial) -eq $firstRotation) "$name display back to $firstRotation"
            }
            if ($step.shot) {
                $file = Shot $serial ("{0}_{1:D2}_{2}" -f $name, $n, ($step.what -replace '[^a-z]+', '_').Trim('_'))
                $dims = PngSize $file
                Check ($dims[0] -gt $dims[1]) ("{0} screenshot {1} is landscape ({2}x{3})" -f $name, (Split-Path $file -Leaf), $dims[0], $dims[1])
                Check (Alive $serial) "$name process alive after '$($step.what)'"
                $hash = (Get-FileHash -LiteralPath $file -Algorithm MD5).Hash
                if ($step.changes) {
                    Check ($hash -ne $script:lastHash) ("{0} screen changed after '{1}'" -f $name, $step.what)
                }
                if ($step.restores) {
                    Check ($hash -eq $script:markHash) ("{0} screen back to what it was before the model was turned" -f $name)
                }
                $script:lastHash = $hash
            }
        }
        $errors = LogErrors $serial
        Check ($errors.Count -eq 0) ("{0} logcat shows no Godot or runtime error" -f $name)
        foreach ($line in $errors) { Note "       $line" }
    }
    finally {
        $null = Adb $serial @('emu', 'kill')
        if (-not $boot.HasExited) { $null = $boot.WaitForExit(20000) }
    }
}

Note ""
Note "EMULATOR profiles=$($profiles.Count) checks=$checks failures=$failures retries=$retries"
Note "screenshots: $work"
if ($failures -gt 0) { exit 1 }
exit 0
