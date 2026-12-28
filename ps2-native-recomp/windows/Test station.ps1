# Test station: started once by "Test station.cmd", it waits for test lists from Claude (games\Sub-Rebellion\test-station\jobs.txt), builds the
# game anew when the list says so, plays the recorded runs in it one after the other and leaves the results beside the list.
# A list is only data: runs that were recorded before, how far, at what size, and the game's own PS2_ switches. Nothing in it is run as a
# command. It works on copies: saves, settings and recordings stay as they are. Closing the window stops it and what it started.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$game = Join-Path $root 'games\Sub-Rebellion'
$out = Join-Path $game 'test-station'
$list = Join-Path $out 'jobs.txt'
$last = Join-Path $out 'done.txt'
$exe = Join-Path $root 'build\native-Sub-Rebellion\ps2run.exe'
$hours = 14
$begin = Get-Date
$script:quit = $false
$script:paused = $false
New-Item -ItemType Directory -Force -Path $out | Out-Null
Add-Type -AssemblyName System.IO.Compression.FileSystem
# what this window starts ends with it; and the PC does not go to sleep while it is open
try {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Station {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr CreateJobObject(IntPtr a, string name);
    [DllImport("kernel32.dll")] static extern bool SetInformationJobObject(IntPtr job, int kind, IntPtr info, uint size);
    [DllImport("kernel32.dll")] static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
    [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
    [DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint flags);
    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int which);
    [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr console, out uint mode);
    [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr console, uint mode);
    static IntPtr job;
    // a click into the window marks text and holds everything up until a key is pressed: not here
    public static void NoMarking() {
        IntPtr input = GetStdHandle(-10);
        uint mode;
        if (GetConsoleMode(input, out mode)) SetConsoleMode(input, (mode & ~0x40u) | 0x80u);
    }
    public static bool Tie() {
        job = CreateJobObject(IntPtr.Zero, null);
        int size = IntPtr.Size == 8 ? 144 : 112;
        IntPtr info = Marshal.AllocHGlobal(size);
        for (int i = 0; i < size; i++) Marshal.WriteByte(info, i, 0);
        Marshal.WriteInt32(info, 16, 0x2000);
        return SetInformationJobObject(job, 9, info, (uint)size) && AssignProcessToJobObject(job, GetCurrentProcess());
    }
}
'@
    [Station]::NoMarking()
    if (-not [Station]::Tie()) { Write-Host 'Note: a game window it started may stay open when this window is closed.' }
} catch { Write-Host 'Note: a game window it started may stay open when this window is closed.' }
function Awake([bool]$screen) { try { [void][Station]::SetThreadExecutionState([uint32]$(if ($screen) { 2147483651L } else { 2147483649L })) } catch { } }

$script:said = ''
function Status([string]$text) {
    $now = Get-Date
    try { [IO.File]::WriteAllText((Join-Path $out 'status.txt'), "$($now.ToString('yyyy-MM-dd HH:mm:ss'))`n$text`n") } catch { }
    if ($text -ne $script:said) { Write-Host "$($now.ToString('HH:mm'))  $text"; $script:said = $text }
}
function Keys {
    try {
        while ([Console]::KeyAvailable) {
            $k = [Console]::ReadKey($true).Key
            if ($k -eq 'Q') { $script:quit = $true; Write-Host 'It stops after this step.' }
            if ($k -eq 'P') { $script:paused = -not $script:paused; Write-Host $(if ($script:paused) { 'Paused after this step. P goes on.' } else { 'Going on.' }) }
        }
    } catch { }
}
function TimeUp { return ((Get-Date) - $begin).TotalHours -ge $hours }
# waits while you play or have it paused
function Clear-Way {
    while (-not $script:quit) {
        Keys
        if ($script:paused) { Status 'paused (P goes on)' }
        elseif (Get-Process -Name ps2run -ErrorAction SilentlyContinue) { Status 'the game is open: waiting until it is closed' }
        else { return $true }
        Start-Sleep -Seconds 2
    }
    return $false
}
function Wait-For($p, [int]$minutes, [string]$text) {
    $null = $p.Handle
    $end = (Get-Date).AddMinutes($minutes)
    while (-not $p.WaitForExit(5000)) {
        Keys
        Status $text
        if ((Get-Date) -gt $end) { try { $p.Kill() } catch { }; return $false }
    }
    return $true
}
function Read-List {
    if (-not (Test-Path -LiteralPath $list)) { return $null }
    $batch = 0; $build = $false; $jobs = @(); $ended = $false; $bad = @()
    foreach ($line in [IO.File]::ReadAllLines($list)) {
        $line = $line.Trim()
        if (-not $line -or $line[0] -eq '#') { continue }
        if ($line -cmatch '^batch (\d{1,6})$') { $batch = [int]$Matches[1] }
        elseif ($line -ceq 'build') { $build = $true }
        elseif ($line -ceq 'end') { $ended = $true }
        elseif ($line -cmatch '^run ([a-z0-9-]{1,40}) (run_[0-9_-]{10,40}_f[0-9]{6}) ([0-9]{1,6}) ([1-8]) ([0-9]{1,4})((?: PS2_[A-Z0-9_]{1,40}=[A-Za-z0-9:,.=-]{0,60})*)$') {
            $jobs += , @{ name = $Matches[1]; run = $Matches[2]; frames = [int]$Matches[3]; scale = $Matches[4]; every = [int]$Matches[5]; switches = @($Matches[6].Trim() -split ' ' | Where-Object { $_ }) }
        }
        else { $bad += $line }
    }
    if (-not $ended -or -not $batch) { return $null }
    return @{ batch = $batch; build = $build; jobs = $jobs; bad = $bad }
}
$look = @'
PS2_WIDE_ASPECT=43:18
PS2_SHARP_TEXT=1
PS2_UI_FIT=1
PS2_GS_FIXES=anisotropy=16
PS2_AO=50
PS2_AO_RADIUS=6
PS2_SHADOWS=0
PS2_GODRAYS=45
PS2_GODRAY_STREAKS=75
PS2_REFLECTIONS=50
PS2_GLINTS=70
PS2_WATER_COLOUR=50
PS2_BLOOM=30
PS2_BLOOM_THRESHOLD=80
PS2_CAUSTICS=80
PS2_CAUSTICS_WORLD=35
PS2_GODRAY_DENSITY=160
PS2_ABSORPTION=40
PS2_SHIMMER=40
PS2_REFLECTION_FILL=80
PS2_SHADOW_MAP_SIZE=2048
PS2_SHADOW_MAP_RANGE=1600
PS2_VU1_GUARD_BAND=6
PS2_SHADOW_SOFTNESS=100
PS2_SHADOW_PLAYER=1
PS2_WATER_STEADY=1
PS2_SUB_LIGHTS=140
PS2_SURFACE_WINDOW=60
PS2_HEADLIGHTS=60
PS2_LIGHT_TEMPORAL=60
PS2_FILM_ASPECT=1
PS2_CAMERA_FOV=1
PS2_CAMERA_BACK=1.4
PS2_SONAR_RANGE=200
PS2_SMOOTH_LOG=1
'@ + "`nPS2_GS_SHADER_DIR=" + (Join-Path $root 'pcsx2-gs\bin\resources') + "`n"

function Do-Build($dir) {
    $log = Join-Path $dir 'build.log'
    $do = ". .\tools\portable\env.ps1 -Quiet; & .\tools\portable\mingit\usr\bin\bash.exe scripts/port.sh Sub-Rebellion games/Sub-Rebellion/disc.iso --native-only --no-explore; exit `$LASTEXITCODE"
    $p = Start-Process -FilePath 'powershell' -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -Command "' + $do + '"') -WorkingDirectory $root -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError (Join-Path $dir 'build.err')
    if (-not (Wait-For $p 40 'building the game (a few minutes)')) { return $false }
    if ($p.ExitCode -ne 0) { return $false }
    return -not (Select-String -LiteralPath $log -Pattern 'could not be built' -SimpleMatch -Quiet)
}
function Do-Run($j, $dir, [string]$text) {
    $from = Join-Path $game "states\$($j.run).inputs"
    if (-not (Test-Path -LiteralPath $from) -or -not (Test-Path -LiteralPath "$from.ps2")) { return 'its recording is not there' }
    $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($root))
    if ($j.every -and $drive.AvailableFreeSpace -lt 15GB) { return 'the drive needs 15 GB free for the pictures' }
    $at = Join-Path $dir $j.name
    New-Item -ItemType Directory -Force -Path (Join-Path $at 'pictures') | Out-Null
    foreach ($f in 'keys.ini', 'widescreen.txt', 'scene.txt', 'ui.txt') {
        $one = Join-Path $game $f
        if (Test-Path -LiteralPath $one) { Copy-Item -LiteralPath $one -Destination $at }
    }
    $keys = Join-Path $at 'keys.ini'
    $text0 = $(if (Test-Path -LiteralPath $keys) { [IO.File]::ReadAllText($keys) } else { '' }) -replace '(?m)^\s*scale\s*=.*$', "scale = $($j.scale)"
    if ($text0 -notmatch '(?m)^scale = ') { $text0 += "`nscale = $($j.scale)`n" }
    [IO.File]::WriteAllText($keys, $text0)
    # the shaders the game has made before, so that making them does not slow the test down
    $cache = Join-Path $game 'gs-cache'
    if (Test-Path -LiteralPath $cache) { Copy-Item -LiteralPath $cache -Destination $at -Recurse }
    [IO.File]::WriteAllText((Join-Path $at 'switches.txt'), $look + ($j.switches -join "`n") + "`n")
    Copy-Item -LiteralPath $from -Destination (Join-Path $at 'run.inputs')
    Copy-Item -LiteralPath "$from.ps2" -Destination (Join-Path $at 'run.inputs.ps2')
    Copy-Item -LiteralPath "$from.ps2" -Destination (Join-Path $at 'card.ps2')
    $a = '"{0}" --disc "{1}" --window --no-record --game-dir "{2}" --quick-dir "{2}" --memcard "{2}\card.ps2" --replay "{2}\run.inputs" --replay-continue --frames {3}' -f (Join-Path $game 'disc\SLUS_205.48'), (Join-Path $game 'disc.iso'), $at, $j.frames
    if ($j.every) { $a += ' --frames-dir "{0}\pictures" --frame-every {1}' -f $at, $j.every }
    $p = Start-Process -FilePath $exe -ArgumentList $a -WorkingDirectory (Split-Path $exe) -PassThru -RedirectStandardError (Join-Path $at 'err.log') -RedirectStandardOutput (Join-Path $at 'out.log')
    $whole = Wait-For $p 25 $text
    $code = $(if ($whole) { $p.ExitCode } else { 'stopped after 25 minutes' })
    Start-Sleep -Seconds 1
    if ($j.every) {
        Status "$text, packing the pictures"
        [IO.Compression.ZipFile]::CreateFromDirectory((Join-Path $at 'pictures'), (Join-Path $dir "$($j.name).zip"), [IO.Compression.CompressionLevel]::Optimal, $false)
    }
    Remove-Item -LiteralPath (Join-Path $at 'pictures') -Recurse -Force
    if (Test-Path -LiteralPath (Join-Path $at 'gs-cache')) { Remove-Item -LiteralPath (Join-Path $at 'gs-cache') -Recurse -Force }
    return "ended ($code)"
}

Write-Host ''
Write-Host 'Sub Rebellion test station. Leave this window open; Claude sends the tests and picks up the results.'
Write-Host "P: pause, to play in between.  Q: stop after the current step.  Closing the window stops it at once. It ends by itself after $hours hours."
Write-Host ''
while (-not $script:quit -and -not (TimeUp)) {
    Keys
    Awake $false
    $done = 0
    if (Test-Path -LiteralPath $last) { [void][int]::TryParse([IO.File]::ReadAllText($last).Trim(), [ref]$done) }
    $l = $null
    try { $l = Read-List } catch { }
    if (-not $l -or $l.batch -le $done) {
        Status $(if ($script:paused) { 'paused (P goes on)' } else { "waiting for the next tests (the last ones: $done)" })
        Start-Sleep -Seconds 5
        continue
    }
    if (-not (Clear-Way)) { break }
    $dir = Join-Path $out "batch-$($l.batch)"
    $report = Join-Path $dir 'report.txt'
    try {
        if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        foreach ($b in $l.bad) { Add-Content -LiteralPath $report -Value "not understood, left out: $b" }
        $ok = $true
        if ($l.build) {
            $ok = Do-Build $dir
            Add-Content -LiteralPath $report -Value $(if ($ok) { 'built' } else { 'build failed' })
        }
        if ($ok -and -not (Test-Path -LiteralPath $exe)) { $ok = $false; Add-Content -LiteralPath $report -Value 'the game is not built' }
        $n = 0; $total = 0; $gone = 0; $start = Get-Date
        foreach ($j in $l.jobs) { $total += $j.frames }
        foreach ($j in $l.jobs) {
            if (-not $ok -or $script:quit) { break }
            if (-not (Clear-Way)) { break }
            $n++
            Awake $true
            $left = [math]::Ceiling($(if ($gone) { ((Get-Date) - $start).TotalMinutes * ($total - $gone) / $gone } else { $total / 3600 * 1.3 }))
            $how = try { Do-Run $j $dir "test $n of $($l.jobs.Count): $($j.name), about $left minutes left in all" } catch { "stopped: $($_.Exception.Message)" }
            Add-Content -LiteralPath $report -Value "$((Get-Date).ToString('HH:mm:ss')) $($j.name): $how"
            $gone += $j.frames
        }
    } catch {
        try { Add-Content -LiteralPath $report -Value "stopped: $($_.Exception.Message)" } catch { }
    }
    if ($script:quit -and $n -lt $l.jobs.Count) { Add-Content -LiteralPath $report -Value 'stopped with Q before the end' }
    else { Add-Content -LiteralPath $report -Value 'all done' }
    [IO.File]::WriteAllText($last, "$($l.batch)")
}
Awake $false
Status $(if ($script:quit) { 'stopped with Q' } else { "ended after $hours hours" })
