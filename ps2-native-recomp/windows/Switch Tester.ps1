# Sub Rebellion switch tester: turns the lighting effects on one at a time while the game runs, starting from the stable set,
# and logs your verdict and the game's frame times for each one.
# The game watches switches.txt and applies a lighting change within about a second (a build from 25 Dec 2026 or later).
# Start it with "Switch Tester.cmd". Results go to games\Sub-Rebellion\switch-tests.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Root = $PSScriptRoot
$GameDir = Join-Path $Root 'games\Sub-Rebellion'
$SwitchFile = Join-Path $GameDir 'switches.txt'
$PerfFile = Join-Path $GameDir 'switch-test-perf.txt'
$HistoryFile = Join-Path $GameDir 'switch-test-history.txt'
$OutDir = Join-Path $GameDir 'switch-tests'
$Csv = Join-Path $OutDir 'results.csv'
$Txt = Join-Path $OutDir 'results.txt'

if (-not (Test-Path $SwitchFile)) {
    [System.Windows.Forms.MessageBox]::Show("Cannot find $SwitchFile.`nPut this file in the ps2-native-recomp folder, next to Start.cmd.", 'Switch tester') | Out-Null
    exit 1
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$Stamp = Get-Date -Format 'yyyy-MM-dd_HHmm'
$Backup = Join-Path $OutDir "switches-before-test-$Stamp.txt"
Copy-Item $SwitchFile $Backup -Force
$OriginalLines = [System.IO.File]::ReadAllLines($SwitchFile)

# The lighting switches the tester manages, at their stable values (all of them change live in the game except PS2_VU1_GUARD_BAND)
$Stable = [ordered]@{
    PS2_AO = '50'; PS2_AO_RADIUS = '6'; PS2_SHADOWS = '0'; PS2_GODRAYS = '0'; PS2_GODRAY_STREAKS = '75'; PS2_GODRAY_DENSITY = '160'
    PS2_REFLECTIONS = '50'; PS2_GLINTS = '0'; PS2_WATER_COLOUR = '50'; PS2_BLOOM = '30'; PS2_BLOOM_THRESHOLD = '80'
    PS2_CAUSTICS = '0'; PS2_CAUSTICS_WORLD = '0'; PS2_ABSORPTION = '0'; PS2_MURK = '0'; PS2_MURK_DISTANCE = '2500'; PS2_SHIMMER = '0'
    PS2_REFLECTION_FILL = '0'; PS2_LENS = '0'; PS2_SHADOW_MAP = '0'; PS2_RAY_SHADOWS = '0'; PS2_RAY_LIGHTS = '0'; PS2_RAY_REFLECTIONS = '0'; PS2_FSR = '0'; PS2_CARD_AWAKE = '0'; PS2_SHADOW_MAP_SIZE = '2048'; PS2_SHADOW_MAP_RANGE = '1600'
    PS2_SHADOW_SOFTNESS = '100'; PS2_SHADOW_PLAYER = '1'; PS2_WATER_STEADY = '1'; PS2_SUB_LIGHTS = '0'; PS2_SURFACE_WINDOW = '0'
    PS2_HEADLIGHTS = '0'; PS2_DISTANCE_BLUR = '0'; PS2_GODRAY_MAP = '0'; PS2_LIGHT_TEMPORAL = '0'; PS2_SHADOW_NEAR = '0'
    PS2_SHADOW_NEAR_RANGE = '400'; PS2_VU1_GUARD_BAND = '6'
}
$RestartOnly = @('PS2_VU1_GUARD_BAND')

function Step($title, $set, $look, $extra = $false) {
    [pscustomobject]@{ Title = $title; Set = $set; Look = $look; Extra = $extra }
}

# Safest first
$Steps = @(
    (Step 'Stable set (the starting point)' ([ordered]@{}) "Nothing extra. Play a minute: fire, turn, look up and down. This gives the starting frame times, and tells whether anything is wrong before the tests start."),
    (Step 'Stronger crease shading' ([ordered]@{ PS2_AO = '70'; PS2_AO_RADIUS = '8' }) "Corners, joints and the seabed under objects get a little darker.`r`nWatch for: dark outlines or halos around the sub, shading that crawls or flickers as you move."),
    (Step 'Stronger glow on bright things' ([ordered]@{ PS2_BLOOM = '35'; PS2_BLOOM_THRESHOLD = '75' }) "Lights and bright areas glow a little more.`r`nWatch for: glow that pulses or flickers, the whole picture getting lighter when something bright is on screen."),
    (Step 'Stronger reflections' ([ordered]@{ PS2_REFLECTIONS = '70' }) "The surface mirrors what is below it more clearly.`r`nWatch for: mirror images that jump, smear or show the wrong thing."),
    (Step 'Sun highlights on hulls' ([ordered]@{ PS2_GLINTS = '70' }) "Shiny spots of sunlight on the sub and buildings.`r`nWatch for: sparkles that flicker or crawl, highlights in places with no sun."),
    (Step 'Light ripples on the seabed' ([ordered]@{ PS2_CAUSTICS = '80' }) "Moving patterns of light on the ground near the surface.`r`nWatch for: patterns that jump or tear, ripples showing through shadows."),
    (Step 'Light ripples on everything' ([ordered]@{ PS2_CAUSTICS_WORLD = '35' }) "The ripples also on buildings and objects, not only the ground.`r`nWatch for: ripples that slide over objects in the wrong direction, flicker."),
    (Step 'Light rays from the surface' ([ordered]@{ PS2_GODRAYS = '45' }) "Beams of light coming down through the water.`r`nWatch for: visible seams or lines inside the rays, rays that flicker or pop as you turn."),
    (Step 'Water absorbs colour with distance' ([ordered]@{ PS2_ABSORPTION = '40' }) "Far things lose red and get bluer, like real water.`r`nWatch for: the whole picture changing colour when you fire, turn or look up and down."),
    (Step 'Shimmer' ([ordered]@{ PS2_SHIMMER = '40' }) "A slight wobble of distant things, like heat haze.`r`nWatch for: a ghost outline or doubling around the sub or near objects."),
    (Step 'Surroundings in reflections' ([ordered]@{ PS2_REFLECTION_FILL = '80' }) "Reflections also show things that are off screen.`r`nWatch for: ghostly mirror images, reflections of things that are not there."),
    (Step "The sub's lamps glow" ([ordered]@{ PS2_SUB_LIGHTS = '140' }) "The sub's yellow lamps stay bright in dark places, with a glow.`r`nWatch for: yellow blobs on menus or the HUD (open the pause menu and the base menu), lamps flickering."),
    (Step 'Shadows' ([ordered]@{ PS2_SHADOW_MAP = '100' }) "Sun shadows from the game's own geometry, including the sub's own shadow.`r`nWatch for: stripes, shadows that move or vanish when you pan the camera, frame drops."),
    (Step 'Ray-traced shadows' ([ordered]@{ PS2_SHADOW_MAP = '100'; PS2_RAY_SHADOWS = '4' }) "The same sun shadows, by rays through the scene. Needs a graphics card with ray tracing; without one the normal shadows stay.`r`nWatch for: shadows where nothing stands, grain in soft shadows, shadows that move or vanish, frame drops." $true),
    (Step 'Ray-traced lamps' ([ordered]@{ PS2_SHADOW_MAP = '100'; PS2_HEADLIGHTS = '60'; PS2_RAY_LIGHTS = '2' }) "The sub's headlight lights the place, and what stands in the way casts shadows in its light. Weapons do not change the light. Needs a graphics card with ray tracing.`r`nWatch for: light through walls, blinking, frame drops." $true),
    (Step 'Ray-traced reflections' ([ordered]@{ PS2_SHADOW_MAP = '100'; PS2_REFLECTIONS = '50'; PS2_RAY_REFLECTIONS = '1' }) "The water's surface mirrors the buildings and the seabed in their true shape, also those off the screen. Look up at the surface at a slant. Needs a graphics card with ray tracing.`r`nWatch for: shapes in the surface that jump or flicker, frame drops." $true),
    (Step 'FSR 4 upscaling' ([ordered]@{ PS2_FSR = '2' }) "The 3D picture is drawn at two thirds of the size you picked and AMD's FSR makes it full size (FSR 4 on RX 9000 cards, else FSR 3.1): faster, with smooth edges. The HUD stays at full size. Direct3D 12 only.`r`nWatch for: trails behind moving things, smeared small particles, shaking edges." $true),
    (Step 'Extra: sub headlights' ([ordered]@{ PS2_HEADLIGHTS = '60' }) "A beam of light from the sub's nose. Experimental, off in both sets.`r`nWatch for: a beam in the wrong place, flicker." $true),
    (Step 'Extra: bright window overhead' ([ordered]@{ PS2_SURFACE_WINDOW = '60' }) "A bright circle of sky when looking up at the surface. Experimental.`r`nWatch for: the window in the wrong place, hard edges." $true),
    (Step 'Extra: smoother effect edges' ([ordered]@{ PS2_LIGHT_TEMPORAL = '60' }) "Blends the lighting over frames for smoother edges. Experimental.`r`nWatch for: ghosting or smearing when moving." $true)
)

# The list on the right: untick an effect to turn it off; it stays off while you go on through the steps (until that effect's own
# step comes, or you tick it again). Ticking one that is off turns it on at the value shown here.
function Fx($name, $key, $on) { [pscustomobject]@{ Name = $name; Key = $key; On = $on } }
$Effects = @(
    (Fx 'Crease shading' 'PS2_AO' '50'), (Fx 'Water tint' 'PS2_WATER_COLOUR' '50'), (Fx 'Glow on bright things' 'PS2_BLOOM' '30'),
    (Fx 'Reflections' 'PS2_REFLECTIONS' '50'), (Fx 'Sun highlights' 'PS2_GLINTS' '70'), (Fx 'Light ripples' 'PS2_CAUSTICS' '80'),
    (Fx 'Ripples on everything' 'PS2_CAUSTICS_WORLD' '35'), (Fx 'Light rays (added)' 'PS2_GODRAYS' '45'), (Fx 'Absorption' 'PS2_ABSORPTION' '40'),
    (Fx 'Shimmer' 'PS2_SHIMMER' '40'), (Fx 'Surroundings in reflections' 'PS2_REFLECTION_FILL' '80'),
    (Fx "Sub's lamp glow" 'PS2_SUB_LIGHTS' '140'), (Fx 'Shadows' 'PS2_SHADOW_MAP' '100'),
    (Fx 'Ray-traced shadows' 'PS2_RAY_SHADOWS' '4'), (Fx 'Ray-traced lamps' 'PS2_RAY_LIGHTS' '2'), (Fx 'Ray-traced reflections' 'PS2_RAY_REFLECTIONS' '1'),
    (Fx 'Extra: headlights' 'PS2_HEADLIGHTS' '60'),
    (Fx 'Extra: window overhead' 'PS2_SURFACE_WINDOW' '60'), (Fx 'Extra: smoother edges' 'PS2_LIGHT_TEMPORAL' '60')
)

$State = [pscustomobject]@{
    Index = 0; Passed = [ordered]@{}; Forced = [ordered]@{}; Off = $false; StepStart = Get-Date; Finished = $false; Kept = $false; Counter = 0
    Refreshing = $false; Results = New-Object System.Collections.ArrayList; Smooth = '0'; SmoothOn = '60'
}
$AwakeOn = '8' # threads of the card that keep its clock up (PS2_CARD_AWAKE)
# Smooth motion as switches.txt has it now; the box puts back the same rate (60 when it was off)
foreach ($line in $OriginalLines) {
    if ($line -match '^\s*PS2_FSR\s*=\s*([1-5])\s*$') { $State.Forced['PS2_FSR'] = $Matches[1] }
    if ($line -match '^\s*PS2_CARD_AWAKE\s*=\s*([1-9]\d*)\s*$') { $State.Forced['PS2_CARD_AWAKE'] = $Matches[1]; $AwakeOn = $Matches[1] }
    if ($line -match '^\s*PS2_SMOOTH\s*=\s*(\d+)') { $State.Smooth = $Matches[1]; if ([int]$Matches[1] -gt 0) { $State.SmoothOn = $Matches[1] } }
}

function Current-Set([bool]$withStep) {
    $set = [ordered]@{}
    foreach ($k in $Stable.Keys) { $set[$k] = $Stable[$k] }
    if ($chkKeep.Checked) { foreach ($k in $State.Passed.Keys) { $set[$k] = $State.Passed[$k] } }
    if ($withStep -and $State.Index -lt $Steps.Count) {
        $s = $Steps[$State.Index].Set
        foreach ($k in $s.Keys) { $set[$k] = $s[$k] }
    }
    foreach ($k in $State.Forced.Keys) { $set[$k] = $State.Forced[$k] }
    $set['PS2_SMOOTH'] = $State.Smooth
    return $set
}

function Forced-Text { return (($State.Forced.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ' ') }

function Live-Tag {
    $t = Step-Tag
    if ($State.Off) { $t = "$t-off" }
    return $t
}

# ticks in the list as the game has them now
function Refresh-Effects {
    $State.Refreshing = $true
    $set = Current-Set (-not $State.Off)
    for ($i = 0; $i -lt $Effects.Count; $i++) {
        $v = 0.0
        [void][double]::TryParse([string]$set[$Effects[$i].Key], [ref]$v)
        $clbEffects.SetItemChecked($i, $v -gt 0)
    }
    $cmbFsr.SelectedIndex = [math]::Max(0, [array]::IndexOf($FsrModes, [string]$set['PS2_FSR']))
    $chkAwake.Checked = ([string]$set['PS2_CARD_AWAKE'] -ne '0')
    $State.Refreshing = $false
}

# Writes switches.txt: your own lines as they are, the managed switches set to $set, and PS2_TEST_STEP so the game's frame-time file
# says which step it is timing. Written to a new file first, then swapped in, so the game never reads half a file.
function Write-Switches($set, [string]$step) {
    $done = @{}
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($line in $OriginalLines) {
        if ($line -match '^\s*(PS2_[A-Za-z0-9_]+)\s*=') {
            $name = $Matches[1]
            if ($name -eq 'PS2_TEST_STEP') { continue }
            if ($set.Contains($name)) {
                if (-not $done.ContainsKey($name)) { $out.Add("$name=$($set[$name])"); $done[$name] = $true }
                continue
            }
        }
        $out.Add($line)
    }
    $added = $false
    foreach ($k in $set.Keys) {
        if (-not $done.ContainsKey($k)) {
            if (-not $added) { $out.Add('# set by the switch tester'); $added = $true }
            $out.Add("$k=$($set[$k])")
        }
    }
    if ($step -ne '') { $out.Add("PS2_TEST_STEP=$step") }
    $temp = "$SwitchFile.new"
    [System.IO.File]::WriteAllLines($temp, $out.ToArray(), (New-Object System.Text.UTF8Encoding($false)))
    for ($i = 0; $i -lt 10; $i++) {
        try { [System.IO.File]::Replace($temp, $SwitchFile, $null); return } catch { Start-Sleep -Milliseconds 100 }
    }
    Copy-Item $temp $SwitchFile -Force
    Remove-Item $temp -ErrorAction SilentlyContinue
}

function Read-Perf {
    $p = @{}
    try {
        foreach ($line in [System.IO.File]::ReadAllLines($PerfFile)) {
            $parts = $line.Split(' ', 2)
            if ($parts.Count -eq 2) { $p[$parts[0]] = $parts[1] }
        }
        $p['age'] = ((Get-Date) - (Get-Item $PerfFile).LastWriteTime).TotalSeconds
    } catch { }
    return $p
}

function Step-Tag { return "$($State.Index)-$($State.Counter)" }

function Apply-Step {
    $State.Counter++
    $State.Off = $false
    $btnAB.Text = 'Compare: turn this one off'
    if ($State.Index -ge $Steps.Count) { Show-Finished; Refresh-Effects; return }
    $s = $Steps[$State.Index]
    # this step's own effect is tested now, even if you had turned it off in the list
    foreach ($k in $s.Set.Keys) { if ($State.Forced.Contains($k)) { $State.Forced.Remove($k) } }
    Write-Switches (Current-Set $true) (Step-Tag)
    $State.StepStart = Get-Date
    $n = $Steps.Count
    $lblStep.Text = "Step $($State.Index + 1) of $n" + $(if ($s.Extra) { ' (extra)' } else { '' }) + ": $($s.Title)"
    if ($s.Set.Count -eq 0) { $lblSet.Text = 'Sets: nothing (the stable set)' }
    else { $lblSet.Text = 'Sets: ' + (($s.Set.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join '  ') }
    $restart = @($s.Set.Keys | Where-Object { $RestartOnly -contains $_ -and $s.Set[$_] -ne $Stable[$_] }).Count -gt 0
    $lblRestart.Visible = $restart
    $txtLook.Text = $s.Look
    $txtNotes.Text = ''
    $btnAB.Enabled = $s.Set.Count -gt 0
    $btnBack.Enabled = $State.Index -gt 0
    Refresh-Effects
}

function Log-Verdict([string]$verdict) {
    if ($State.Index -ge $Steps.Count) { return }
    $s = $Steps[$State.Index]
    $p = Read-Perf
    $tag = Live-Tag
    $ok = $p.ContainsKey('step') -and $p['step'] -eq $tag
    $sets = ($s.Set.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ' '
    $row = [pscustomobject]@{
        time = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); step = $State.Index + 1; name = $s.Title; sets = $sets; verdict = $verdict
        notes = ($(if ($State.Off) { '[judged with this effect switched off] ' } else { '' }) + $txtNotes.Text.Replace("`r", ' ').Replace("`n", ' ')); kept_before = (($State.Passed.Keys) -join ' ')
        changed_by_you = (Forced-Text)
        seconds = [math]::Round(((Get-Date) - $State.StepStart).TotalSeconds)
        game_saw_it = $ok
        frames = $(if ($ok) { $p['frames'] } else { '' }); avg_ms = $(if ($ok) { $p['avg_ms'] } else { '' })
        worst1pct_ms = $(if ($ok) { $p['p99_ms'] } else { '' }); max_ms = $(if ($ok) { $p['max_ms'] } else { '' })
        over_20ms = $(if ($ok) { $p['over_20ms'] } else { '' }); over_34ms = $(if ($ok) { $p['over_34ms'] } else { '' })
        lit_frames = $(if ($ok) { $p['lit_frames'] } else { '' })
    }
    $row | Export-Csv -Path $Csv -Append -NoTypeInformation -Encoding UTF8
    [void]$State.Results.Add($row)
    $line = "{0}  step {1}: {2} [{3}] -> {4}" -f $row.time, $row.step, $row.name, $(if ($sets) { $sets } else { 'stable set' }), $verdict
    if ($ok) { $line += "  | avg $($row.avg_ms) ms, 1% worst $($row.worst1pct_ms) ms, worst $($row.max_ms) ms, $($row.over_20ms) frames over 20 ms, $($row.frames) frames ($($row.lit_frames) lit)" }
    else { $line += '  | no frame times (the game had not picked up this step)' }
    if ($row.changed_by_you) { $line += "  | changed by you in the list: $($row.changed_by_you)" }
    if ($row.notes) { $line += "  | notes: $($row.notes)" }
    Add-Content -Path $Txt -Value $line -Encoding UTF8
    $lstDone.Items.Insert(0, "$($row.step). $($s.Title): $verdict")
    if ($verdict -eq 'Good') { foreach ($k in $s.Set.Keys) { $State.Passed[$k] = $s.Set[$k]; if ($State.Forced.Contains($k)) { $State.Forced.Remove($k) } } }
}

function Show-Finished {
    $State.Finished = $true
    $lblStep.Text = 'All steps done'
    $lblSet.Text = 'Kept (marked Good): ' + $(if ($State.Passed.Count) { (($State.Passed.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join '  ') } else { 'none' }) + $(if ($State.Forced.Count) { "   Changed by you: $(Forced-Text)" } else { '' })
    $lblRestart.Visible = $false
    $txtLook.Text = "Results: $Txt`r`n`r`n'Use what passed' writes switches.txt with the stable set plus everything you marked Good, with your changes in the list on top.`r`n'Back to stable' puts the stable set back.`r`nClosing without choosing puts switches.txt back as it was before the test."
    foreach ($b in @($btnGood, $btnFlicker, $btnWrong, $btnSlow, $btnCrash, $btnSkip, $btnAB)) { $b.Enabled = $false }
    $btnUse.Visible = $true
    $State.Counter++
    Write-Switches (Current-Set $false) (Step-Tag)
}

# ---- window ----
$form = New-Object System.Windows.Forms.Form
$form.Text = 'Sub Rebellion switch tester'
$form.Size = New-Object System.Drawing.Size(1090, 680)
$form.StartPosition = 'CenterScreen'
$form.Font = New-Object System.Drawing.Font('Segoe UI', 10)

$lblIntro = New-Object System.Windows.Forms.Label
$lblIntro.Text = "Start the game as usual and go into a mission (the lighting only runs in missions). Play each step for a minute, then pick a verdict. Each effect is turned on in the game within a second. Untick anything in the list on the right to turn it off; it stays off as you go on."
$lblIntro.SetBounds(12, 8, 740, 40)
$form.Controls.Add($lblIntro)

$lblStep = New-Object System.Windows.Forms.Label
$lblStep.Font = New-Object System.Drawing.Font('Segoe UI', 13, [System.Drawing.FontStyle]::Bold)
$lblStep.SetBounds(12, 52, 740, 28)
$form.Controls.Add($lblStep)

$lblSet = New-Object System.Windows.Forms.Label
$lblSet.ForeColor = [System.Drawing.Color]::DimGray
$lblSet.SetBounds(12, 82, 740, 22)
$form.Controls.Add($lblSet)

$lblRestart = New-Object System.Windows.Forms.Label
$lblRestart.Text = 'Restart the game for this step (part of it is only read at start).'
$lblRestart.ForeColor = [System.Drawing.Color]::DarkOrange
$lblRestart.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
$lblRestart.SetBounds(12, 104, 740, 22)
$lblRestart.Visible = $false
$form.Controls.Add($lblRestart)

$txtLook = New-Object System.Windows.Forms.TextBox
$txtLook.Multiline = $true
$txtLook.ReadOnly = $true
$txtLook.SetBounds(12, 128, 740, 92)
$form.Controls.Add($txtLook)

$grp = New-Object System.Windows.Forms.GroupBox
$grp.Text = 'In the game'
$grp.SetBounds(12, 226, 740, 74)
$form.Controls.Add($grp)
$lblApplied = New-Object System.Windows.Forms.Label
$lblApplied.SetBounds(10, 20, 720, 22)
$grp.Controls.Add($lblApplied)
$lblPerf = New-Object System.Windows.Forms.Label
$lblPerf.SetBounds(10, 44, 720, 22)
$grp.Controls.Add($lblPerf)

$btnAB = New-Object System.Windows.Forms.Button
$btnAB.Text = 'Compare: turn this one off'
$btnAB.SetBounds(12, 308, 240, 34)
$form.Controls.Add($btnAB)
$btnShift = New-Object System.Windows.Forms.Button
$btnShift.Text = 'It shifted just now'
$btnShift.SetBounds(262, 308, 200, 34)
$btnShift.BackColor = [System.Drawing.Color]::FromArgb(255, 235, 190)
$form.Controls.Add($btnShift)
$lblShift = New-Object System.Windows.Forms.Label
$lblShift.Text = 'Press it right after a tint shift: it saves what the game did over the last 10 seconds.'
$lblShift.ForeColor = [System.Drawing.Color]::DimGray
$lblShift.SetBounds(470, 304, 290, 40)
$form.Controls.Add($lblShift)

function New-Verdict($text, $x, $colour) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text
    $b.SetBounds($x, 352, 142, 44)
    if ($colour) { $b.BackColor = $colour }
    $form.Controls.Add($b)
    return $b
}
$btnGood = New-Verdict 'Good' 12 ([System.Drawing.Color]::FromArgb(200, 240, 200))
$btnFlicker = New-Verdict 'Flickers' 162 $null
$btnWrong = New-Verdict 'Looks wrong' 312 $null
$btnSlow = New-Verdict 'Too slow' 462 $null
$btnCrash = New-Verdict 'Crashed / froze' 612 ([System.Drawing.Color]::FromArgb(250, 210, 210))

$lblNotes = New-Object System.Windows.Forms.Label
$lblNotes.Text = 'Notes (optional, saved with the verdict):'
$lblNotes.SetBounds(12, 404, 400, 22)
$form.Controls.Add($lblNotes)
$txtNotes = New-Object System.Windows.Forms.TextBox
$txtNotes.SetBounds(12, 428, 740, 26)
$form.Controls.Add($txtNotes)

$chkKeep = New-Object System.Windows.Forms.CheckBox
$chkKeep.Text = 'Keep the effects I mark Good on for the next steps (builds up your set)'
$chkKeep.Checked = $true
$chkKeep.SetBounds(12, 462, 600, 24)
$form.Controls.Add($chkKeep)
$chkTop = New-Object System.Windows.Forms.CheckBox
$chkTop.Text = 'Keep this window on top'
$chkTop.SetBounds(12, 486, 220, 24)
$form.Controls.Add($chkTop)
$lblRate = New-Object System.Windows.Forms.Label
$lblRate.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$lblRate.Text = 'Smooth motion:'
$lblRate.SetBounds(240, 490, 104, 20)
$form.Controls.Add($lblRate)
$cmbSmooth = New-Object System.Windows.Forms.ComboBox
$cmbSmooth.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$SmoothRates = @('0', '60', '80', '160')
if ($SmoothRates -notcontains $State.Smooth) { $SmoothRates += $State.Smooth }
foreach ($r in $SmoothRates) { [void]$cmbSmooth.Items.Add($(if ($r -eq '0') { 'Off' } else { "$r fps" })) }
$cmbSmooth.SelectedIndex = [array]::IndexOf($SmoothRates, $State.Smooth)
$cmbSmooth.SetBounds(346, 486, 82, 24)
$form.Controls.Add($cmbSmooth)
$lblSmooth = New-Object System.Windows.Forms.Label
$lblSmooth.Text = 'Changes at once, and is kept when you close this window.'
$lblSmooth.ForeColor = [System.Drawing.Color]::DimGray
$lblSmooth.SetBounds(434, 490, 330, 20)
$form.Controls.Add($lblSmooth)
# switched on in a game that was started without it, it comes with the next start
$StartedSmooth = ([int]$State.Smooth -gt 0)

$lblFx = New-Object System.Windows.Forms.Label
$lblFx.Text = 'Effects on now (untick to turn off)'
$lblFx.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
$lblFx.SetBounds(770, 52, 296, 22)
$form.Controls.Add($lblFx)
$clbEffects = New-Object System.Windows.Forms.CheckedListBox
$clbEffects.CheckOnClick = $true
$clbEffects.IntegralHeight = $false
$clbEffects.SetBounds(770, 78, 296, 402)
foreach ($fx in $Effects) { [void]$clbEffects.Items.Add($fx.Name) }
$form.Controls.Add($clbEffects)
$lblFsr = New-Object System.Windows.Forms.Label
$lblFsr.Text = 'FSR 4 (drawn smaller, shown at full size)'
$lblFsr.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$lblFsr.SetBounds(770, 488, 296, 20)
$form.Controls.Add($lblFsr)
$cmbFsr = New-Object System.Windows.Forms.ComboBox
$cmbFsr.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$FsrModes = @('0', '1', '2', '3', '4', '5')
foreach ($m in @('Off', 'Native AA (full size, smooth edges)', 'Quality (1.5x)', 'Balanced (1.7x)', 'Performance (2x)', 'Ultra performance (3x)')) { [void]$cmbFsr.Items.Add($m) }
$cmbFsr.SelectedIndex = 0
$cmbFsr.SetBounds(770, 512, 296, 24)
$form.Controls.Add($cmbFsr)
$btnAllOff = New-Object System.Windows.Forms.Button
$btnAllOff.Text = 'All effects off'
$btnAllOff.SetBounds(770, 552, 145, 32)
$form.Controls.Add($btnAllOff)
$btnClear = New-Object System.Windows.Forms.Button
$btnClear.Text = 'Undo my changes'
$btnClear.SetBounds(921, 552, 145, 32)
$form.Controls.Add($btnClear)
$lblFxNote = New-Object System.Windows.Forms.Label
$lblFxNote.Text = "An effect's own step turns it on again for its test."
$lblFxNote.ForeColor = [System.Drawing.Color]::DimGray
$lblFxNote.SetBounds(770, 610, 296, 20)
$form.Controls.Add($lblFxNote)
$chkAwake = New-Object System.Windows.Forms.CheckBox
$chkAwake.Text = 'Keep the card awake (steadier 160)'
$chkAwake.SetBounds(770, 586, 296, 24)
$form.Controls.Add($chkAwake)

$lstDone = New-Object System.Windows.Forms.ListBox
$lstDone.SetBounds(12, 514, 470, 110)
$form.Controls.Add($lstDone)

$btnBack = New-Object System.Windows.Forms.Button
$btnBack.Text = 'Back a step'
$btnBack.SetBounds(492, 514, 128, 32)
$form.Controls.Add($btnBack)
$btnSkip = New-Object System.Windows.Forms.Button
$btnSkip.Text = 'Skip'
$btnSkip.SetBounds(626, 514, 126, 32)
$form.Controls.Add($btnSkip)
$btnStable = New-Object System.Windows.Forms.Button
$btnStable.Text = 'Back to stable'
$btnStable.SetBounds(492, 552, 128, 32)
$form.Controls.Add($btnStable)
$btnFolder = New-Object System.Windows.Forms.Button
$btnFolder.Text = 'Results folder'
$btnFolder.SetBounds(626, 552, 126, 32)
$form.Controls.Add($btnFolder)
$btnUse = New-Object System.Windows.Forms.Button
$btnUse.Text = 'Use what passed'
$btnUse.SetBounds(492, 590, 260, 34)
$btnUse.BackColor = [System.Drawing.Color]::FromArgb(200, 240, 200)
$btnUse.Visible = $false
$form.Controls.Add($btnUse)

$next = { param($v) Log-Verdict $v; $State.Index++; Apply-Step }
$btnGood.Add_Click({ & $next 'Good' })
$btnFlicker.Add_Click({ & $next 'Flickers' })
$btnWrong.Add_Click({ & $next 'Looks wrong' })
$btnSlow.Add_Click({ & $next 'Too slow' })
$btnCrash.Add_Click({ & $next 'Crashed / froze' })
$btnSkip.Add_Click({ $State.Index++; Apply-Step })
$btnBack.Add_Click({
    if ($State.Index -gt 0) {
        $State.Index--
        foreach ($k in $Steps[$State.Index].Set.Keys) { if ($State.Passed.Contains($k)) { $State.Passed.Remove($k) } }
        $State.Finished = $false
        foreach ($b in @($btnGood, $btnFlicker, $btnWrong, $btnSlow, $btnCrash, $btnSkip)) { $b.Enabled = $true }
        $btnUse.Visible = $false
        Apply-Step
    }
})
$btnAB.Add_Click({
    $State.Off = -not $State.Off
    $State.Counter++
    if ($State.Off) { Write-Switches (Current-Set $false) "$(Step-Tag)-off"; $btnAB.Text = 'Compare: turn it back on' }
    else { Write-Switches (Current-Set $true) (Step-Tag); $btnAB.Text = 'Compare: turn this one off' }
    $State.StepStart = Get-Date
    Refresh-Effects
})
$cmbSmooth.Add_SelectedIndexChanged({
    $State.Smooth = $SmoothRates[$cmbSmooth.SelectedIndex]
    $State.Counter++
    Write-Switches (Current-Set (-not $State.Off)) (Live-Tag)
    # in the saved copy too, which is put back when this window closes
    $kept = @([System.IO.File]::ReadAllLines($Backup) | Where-Object { $_ -notmatch '^\s*PS2_SMOOTH\s*=' }) + "PS2_SMOOTH=$($State.Smooth)"
    [System.IO.File]::WriteAllLines($Backup, [string[]]$kept, (New-Object System.Text.UTF8Encoding($false)))
    $lblSmooth.Text = $(if ([int]$State.Smooth -gt 0 -and -not $StartedSmooth) { 'On from the next start of the game.' } else { 'Changes at once, and is kept when you close this window.' })
    $State.StepStart = Get-Date
    Add-Content -Path $Txt -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  at step $($State.Index + 1): smooth motion $(if ($State.Smooth -eq '0') { 'off' } else { "$($State.Smooth) fps" }) (PS2_SMOOTH=$($State.Smooth))" -Encoding UTF8
})
$cmbFsr.Add_SelectedIndexChanged({
    if ($State.Refreshing) { return }
    $mode = $FsrModes[$cmbFsr.SelectedIndex]
    $State.Forced['PS2_FSR'] = $mode
    $State.Counter++
    Write-Switches (Current-Set (-not $State.Off)) (Live-Tag)
    # in the saved copy too, which is put back when this window closes
    $kept = @([System.IO.File]::ReadAllLines($Backup) | Where-Object { $_ -notmatch '^\s*PS2_FSR\s*=' }) + "PS2_FSR=$mode"
    [System.IO.File]::WriteAllLines($Backup, [string[]]$kept, (New-Object System.Text.UTF8Encoding($false)))
    $State.StepStart = Get-Date
    Add-Content -Path $Txt -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  at step $($State.Index + 1): FSR $($cmbFsr.SelectedItem) (PS2_FSR=$mode)" -Encoding UTF8
})
$chkAwake.Add_CheckedChanged({
    if ($State.Refreshing) { return }
    $value = $(if ($chkAwake.Checked) { $AwakeOn } else { '0' })
    $State.Forced['PS2_CARD_AWAKE'] = $value
    $State.Counter++
    Write-Switches (Current-Set (-not $State.Off)) (Live-Tag)
    # in the saved copy too, which is put back when this window closes
    $kept = @([System.IO.File]::ReadAllLines($Backup) | Where-Object { $_ -notmatch '^\s*PS2_CARD_AWAKE\s*=' }) + "PS2_CARD_AWAKE=$value"
    [System.IO.File]::WriteAllLines($Backup, [string[]]$kept, (New-Object System.Text.UTF8Encoding($false)))
    $State.StepStart = Get-Date
    Add-Content -Path $Txt -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  at step $($State.Index + 1): keep the card awake $(if ($chkAwake.Checked) { 'on' } else { 'off' }) (PS2_CARD_AWAKE=$value)" -Encoding UTF8
})
$clbEffects.Add_ItemCheck({
    param($sender, $e)
    if ($State.Refreshing) { return }
    $fx = $Effects[$e.Index]
    $k = $fx.Key
    if ($e.NewValue -eq [System.Windows.Forms.CheckState]::Checked) {
        # the value it would have from the stable set, what you kept or this step, else the list's own
        $v = [string]$Stable[$k]
        if ($State.Passed.Contains($k)) { $v = [string]$State.Passed[$k] }
        if ($State.Index -lt $Steps.Count -and $Steps[$State.Index].Set.Contains($k)) { $v = [string]$Steps[$State.Index].Set[$k] }
        $n = 0.0
        [void][double]::TryParse($v, [ref]$n)
        if ($n -le 0) { $v = $fx.On }
        $State.Forced[$k] = $v
        $what = "turned on $($fx.Name) ($k=$v)"
    } else {
        $State.Forced[$k] = '0'
        $what = "turned off $($fx.Name) ($k=0)"
    }
    $State.Counter++
    Write-Switches (Current-Set (-not $State.Off)) (Live-Tag)
    $State.StepStart = Get-Date
    Add-Content -Path $Txt -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  at step $($State.Index + 1): $what" -Encoding UTF8
})
$btnAllOff.Add_Click({
    foreach ($fx in $Effects) { $State.Forced[$fx.Key] = '0' }
    $State.Counter++
    Write-Switches (Current-Set (-not $State.Off)) (Live-Tag)
    $State.StepStart = Get-Date
    Add-Content -Path $Txt -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  at step $($State.Index + 1): turned every effect off" -Encoding UTF8
    Refresh-Effects
})
$btnClear.Add_Click({
    $State.Forced.Clear()
    $State.Counter++
    Write-Switches (Current-Set (-not $State.Off)) (Live-Tag)
    $State.StepStart = Get-Date
    Add-Content -Path $Txt -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  at step $($State.Index + 1): undid the changes made in the list" -Encoding UTF8
    Refresh-Effects
})
$btnStable.Add_Click({
    $r = [System.Windows.Forms.MessageBox]::Show('Put the stable set back in switches.txt now and stop testing?', 'Switch tester', 'YesNo')
    if ($r -eq 'Yes') { $State.Passed.Clear(); Write-Switches $Stable ''; $State.Kept = $true; $form.Close() }
})
$btnUse.Add_Click({ Write-Switches (Current-Set $false) ''; Copy-Item $SwitchFile (Join-Path $OutDir "switches-passed-$Stamp.txt") -Force; $State.Kept = $true; $form.Close() })
$btnFolder.Add_Click({ Start-Process explorer.exe $OutDir })
$btnShift.Add_Click({
    $name = "shift-$(Get-Date -Format 'yyyy-MM-dd_HHmmss').txt"
    $what = $txtNotes.Text.Replace("`r", ' ').Replace("`n", ' ')
    $set = Current-Set (-not $State.Off)
    $on = ($set.GetEnumerator() | Where-Object { $_.Value -ne '0' } | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ' '
    try {
        $lines = @("# marked $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') at step $($State.Index + 1); notes: $what", "# switches: $on") + [System.IO.File]::ReadAllLines($HistoryFile)
        [System.IO.File]::WriteAllLines((Join-Path $OutDir $name), $lines)
        Add-Content -Path $Txt -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  at step $($State.Index + 1): marked a tint shift, saved $name$(if ($what) { "  | notes: $what" })" -Encoding UTF8
        $btnShift.Text = 'Saved - press again next time'
    } catch {
        $btnShift.Text = 'No history yet (rebuild?)'
    }
})
$chkTop.Add_CheckedChanged({ $form.TopMost = $chkTop.Checked })
$form.Add_FormClosing({
    if (-not $State.Kept) {
        Copy-Item $Backup $SwitchFile -Force
    }
})

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 500
$timer.Add_Tick({
    if ($State.Finished) { $lblApplied.Text = ''; $lblPerf.Text = ''; return }
    $p = Read-Perf
    $want = Live-Tag
    if (-not $p.ContainsKey('step')) {
        $lblApplied.ForeColor = [System.Drawing.Color]::DarkOrange
        $lblApplied.Text = 'No word from the game yet: start it (rebuilt on 25 Dec or later) and go into a mission.'
        $lblPerf.Text = ''
    } elseif ($p['age'] -gt 3) {
        $lblApplied.ForeColor = [System.Drawing.Color]::DarkOrange
        $lblApplied.Text = 'The game is not running (or is paused).'
        $lblPerf.Text = ''
    } elseif ($p['step'] -ne $want) {
        $lblApplied.ForeColor = [System.Drawing.Color]::DarkOrange
        $lblApplied.Text = 'Waiting for the game to pick up this step...'
        $lblPerf.Text = ''
    } else {
        $lblApplied.ForeColor = [System.Drawing.Color]::DarkGreen
        $what = $(if ($State.Off) { 'Applied in the game (this effect OFF for comparison)' } else { 'Applied in the game' })
        if ([int]$p['lit_frames'] -eq 0 -and [double]$p['seconds'] -gt 3) { $what += ' - but the lighting is not running: go into a mission' }
        $lblApplied.Text = $what
        $lblPerf.Text = "For $($p['seconds']) s: frame time $($p['avg_ms']) ms on average, 1% worst $($p['p99_ms']) ms, worst $($p['max_ms']) ms, $($p['over_20ms']) frames over 20 ms"
    }
})
$timer.Start()

if (-not (Test-Path $Txt)) { Add-Content -Path $Txt -Value "Sub Rebellion switch tests (frame times: 16.7 ms is a steady 60 Hz; over 20 ms is a late frame)" -Encoding UTF8 }
Add-Content -Path $Txt -Value "---- test started $(Get-Date -Format 'yyyy-MM-dd HH:mm'), switches.txt saved as $(Split-Path $Backup -Leaf)" -Encoding UTF8
Apply-Step
[void]$form.ShowDialog()
$timer.Stop()
