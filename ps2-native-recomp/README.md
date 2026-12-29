# Sub Rebellion on ps2-native-recomp: playable, with enhancements

This is the playable version: how to set it up, what every switch does, and how it works underneath. For what the project is
and how it performs, see the [front page](../README.md).

It is built with [ps2-native-recomp](https://github.com/exoteric33/ps2-native-recomp) by exoteric33, plus the changes in
`toolkit-changes.patch`. New here? Read "Setting it up", then the tables of switches. The long lists after them are technical
notes.

**No game data is in this folder.** That means no disc, no saves, no code generated from the game's
executable and no textures. You need your own disc. The HD texture pack is made from your own disc
with the tools in `texture-pack/`.

## What's here

| Path | What it is |
|---|---|
| `toolkit-changes.patch` | Every change to ps2-native-recomp, against commit `68626bb` |
| `games/Sub-Rebellion/` | The game's settings: `switches.txt` (the stable set: only the options that have run without trouble; `switches-full.txt` has every effect on, copy it over `switches.txt` to use it), `widescreen.txt` (21:9, draw distance, camera), `ui.txt` (HUD kept 4:3), `scene.txt` (camera, sun and lamps for the lighting) |
| `windows/` | `Rebuild Sub Rebellion.cmd` (checks the changes are in place, then rebuilds), `Switch Tester.cmd` (a window that turns the lighting effects on one at a time while the game runs and logs your verdict and the frame times for each; results in `games/Sub-Rebellion/switch-tests`), `Test station.cmd` (started once, it rebuilds the game and replays recorded runs by itself from a list, on copies; P pauses it, Q or closing its window stops it), `Install HD textures.cmd` (unpacks a pack made as below) and `Start.cmd` (the toolkit's launcher with its self-update turned off, since an update puts back the toolkit's own files) |
| `texture-pack/` | Tools that name and enlarge every texture on the disc |
| `upstream-report/REPORT.md` | The VU bug report and a summary of the features, written for the toolkit's author |

## Setting it up

1. Get ps2-native-recomp at commit `68626bb`, then set up Sub Rebellion with your disc as its
   README describes. Replace its `Start.cmd` with the one in `windows/`, or the app may update
   itself and put back the toolkit's own files.
2. In the toolkit's folder, run `git apply toolkit-changes.patch`.
3. Copy the files from `games/Sub-Rebellion/` into the toolkit's `games/Sub-Rebellion/`.
   In `switches.txt`, point `PS2_TEX_PACK` at your texture folder, or set it to 0.
4. Build. On Windows, put `windows/Rebuild Sub Rebellion.cmd` next to `Start.cmd` and run it.
   Anywhere else, run `bash scripts/port.sh Sub-Rebellion <your disc image> --native-only --no-explore`.
5. Play with `Start.cmd`.

## Changes from the stock toolkit

**Fix**
- Flickering seabed and polygons. The VU instruction `ERCPR` rounded differently from `DIV`, which
  made geometry z-fight. This was a bug in the toolkit, reported upstream (`upstream-report/`).
- Black loading screen. The game draws its loading picture (noise, the sonar sweep, the mission's
  name, NOW LOADING) at the very front and its fade box a hair behind it; the GPU keeps depth as a
  float that cannot tell the two apart, so the box covered everything. A shape of one depth no
  longer passes over pixels the depth buffer is known to hold a hair nearer (`PS2_Z_EXACT`, on).
- The lighting's water tint dimmed for a frame whenever a shot or blast was drawn: it took the fog
  colour from the last draw, and those effects are drawn with black fog. It now takes the colour
  most of the scene uses.
- Shots, torpedoes and blasts no longer light anything. Their lights (`PS2_LAMPS`, `PS2_TORPEDO_GLOW`)
  made the buildings, the hull and the surface's mirror blink with every shot, so they are gone: the
  `lamp` lines are out of `scene.txt` and the renderer no longer reads `PS2_LAMPS`.
- The sub's lamp glow (`PS2_SUB_LIGHTS`) only counts lights in the 3D scene near the camera, not
  the yellow of a menu's highlight.
- The lighting switches change while the game runs: the game watches `switches.txt` (the runner
  names it in `PS2_SWITCH_FILE`) and applies a lighting change within about a second. Switches
  outside the lighting (21:9, textures, camera, `PS2_VU1_GUARD_BAND`) still need a restart; the
  log says which. While the file is watched, the frame times since the last change go to
  `switch-test-perf.txt` next to it.

**Picture**
- 21:9 (`PS2_WIDE_ASPECT=43:18`). F1, Widescreen switches back to 4:3.
- HUD, text and menus keep their 4:3 shape in the wide picture (`PS2_UI_FIT`, `ui.txt`).
- Sharper text, redrawn from the game's own letters (`PS2_SHARP_TEXT`).
- Four times the draw distance, with the original fog put back. A safety puts back the game's own
  values for 10 s if its draw list gets too long.
- Other display-only limits raised: building and stage-object ranges. Physics, enemies, spawning and
  gameplay are untouched.
- 16x anisotropic filtering, and optional sharpening (`PS2_GS_FIXES=anisotropy=16,sharpen=N`).
- A wider view (`PS2_CAMERA_FOV`, off by default) and a chase camera further behind the sub
  (`PS2_CAMERA_BACK=1.4`, so the whole sub stays in the wide picture).
- The texture pack read into memory at the start (`PS2_GS_FIXES=precacheTextures=1`), so no texture
  waits on the disk when it first appears.
- Films (the intro and other movies) keep their 4:3 shape, with black bars, in the wide picture
  (`PS2_FILM_ASPECT`, on). A film is told by the video decoder being at work.
- The game draws past the edges of the screen (`PS2_VU1_GUARD_BAND=4`, up to 6 screen widths). Nothing
  of it is shown, but it reaches the shadow map. Only the VU1 tests that drop a triangle get the wider
  band, found by the flag check that follows each `CLIP`; the game's clipper keeps the true edges. The
  game's view test for whole models (`CXG_BboxCheck`, `scene.txt`'s `cull` line) is widened to match.

**Lighting** (PCSX2 renderer: Direct3D 11, Direct3D 12, Vulkan)

Each switch is a strength in percent, and 0 turns it off. The effects fade with the game's fog and
leave the HUD alone.

| Switch | Effect |
|---|---|
| `PS2_AO` | Ambient occlusion: soft shading in creases and where things meet |
| `PS2_SHADOWS` | Shadows from the game's sun. Buildings, rocks, the sub and enemies shade what lies behind them. Worked out from the picture alone, so they come and go as things leave the screen: use `PS2_SHADOW_MAP`, which works by itself |
| `PS2_GODRAYS` | Light shafts through the water, blocked by buildings and rocks, broken into columns by the waves |
| `PS2_REFLECTIONS` | The water's surface, seen from below, mirrors the seabed, buildings and the sub past the critical angle |
| `PS2_GLINTS` | The sun's highlights on hulls and nearby buildings, none in shadow |
| `PS2_WATER_COLOUR` | Things deeper than you get darker, shallower ones brighter, distant ones toward the water's hue |
| `PS2_BLOOM` | A soft glow around bright parts |
| `PS2_CAUSTICS` | The seabed's light ripples fade inside shadows |
| `PS2_RAY_SHADOWS` | The sun's shadows by rays through the scene's own triangles, so many a pixel (4 at 160, 8 for softer edges), in place of the shadow map's (off by default). Direct3D 12 with DXR 1.1 or Vulkan with ray queries; other cards keep the map. What the view has left stays in the scene for the rays, by the same rules as in the map. The Direct3D 12 shader comes compiled (`scripts/rayshadow_dxil.sh` makes it) |
| `PS2_RAY_LIGHTS` | The headlight's light by rays through the same triangles, so many a pixel (2 at 160, 4 for less grain; off by default). What stands in the way casts shadows, also in the light's glow in the water |
| `PS2_RAY_BLASTS` | With `PS2_RAY_LIGHTS`: blasts, shots and torpedoes are lamps too (off by default: their light tints the seabed with every shot, which was jarring in play) |
| `PS2_RAY_REFLECTIONS` | The surface's mirror by rays through the same triangles (off by default): what is mirrored has its true shape and place, on the screen or not. The picture gives the colour where it shows the same point; the rest is shaded with the sun, its shadows and the water's colour. `PS2_REFLECTIONS` sets how strong |
| `PS2_FSR` | AMD's FSR on the 3D picture (off by default; Direct3D 12): 2 to 5 draw it smaller than the chosen size (1.5, 1.7, 2 or 3 times each way) and FSR makes it full size; 1 draws it at full size and only smooths the edges. The HUD is always drawn at full size. FSR 4 on cards that have it, else FSR 3.1. Each picture is drawn a part of a pixel off, and motion comes from the game's own camera and the sub's matrix. AMD's signed libraries (`amd_fidelityfx_loader_dx12.dll`, `amd_fidelityfx_upscaler_dx12.dll`, from the FSR SDK) belong in `pcsx2-gs/bin/resources/ffx`; they are not in this repository |
| `PS2_SHADOW_MAP` | Shadows from a map of the sun's view. It is built each frame from the triangles the game draws, including those PCSX2 drops for lying just off the picture, put back in the world through the game's own matrices; what stands still in the place is read from the game's own models (`place` in `scene.txt`), so a building's shadow does not hang on whether the camera sees it (`PS2_SHADOW_PLACE=0`: only what is drawn, for comparison). `PS2_SHADOW_MAP_SIZE` (2048 in `switches.txt`: with the sub in a map of its own, 4096 looks the same), `PS2_SHADOW_MAP_RANGE` |
| `PS2_REFLECTION_FILL` | Where the surface's mirror finds nothing on the screen, it shows the surroundings as the camera saw them before, kept from frame to frame in a picture of every direction |
| `PS2_CAUSTICS_WORLD` | A moving net of focused sunlight fixed in the world, on the seabed and walls that face the sun, none in shadow |
| `PS2_GODRAY_DENSITY` | More, thinner light shafts that sway with the waves |
| `PS2_ABSORPTION` | Water takes red out of light first, then green, the farther the light travels |
| `PS2_MURK` | Distant things fade into the water's own colour sooner (`PS2_MURK_DISTANCE`) |
| `PS2_SHIMMER` | The water bends the light a little, more for distant things |
| `PS2_LENS` | Panini's projection for the wide picture: the sides are no longer stretched. The game's lock-on marks are still placed for the flat picture |
| `PS2_SHADOW_SOFTNESS` | Shadow edges that harden where a shadow meets what casts it and soften away from it (contact hardening, like AMD's CHS): a search of the map for what stands above a point sets how wide an area is then filtered |
| `PS2_SURFACE_WINDOW` | Looking up, the sky shows only within Snell's window straight above, its edge soft and bent by the waves (off by default) |
| `PS2_HEADLIGHTS` | A cone of light from the sub's nose, placed from the player's own matrix (`scene.txt`'s `player` line), so it follows the sub even with the free-look camera (off by default) |
| `PS2_DISTANCE_BLUR` | Far things a little blurred by the water (`PS2_DISTANCE_BLUR_START`; off by default) |
| `PS2_GODRAY_MAP` | Light shafts from the shadow map: each view ray is walked through the water at a quarter of the picture's size, and the map says where the sun gets through, so what is off the screen or behind the camera casts its shaft of shadow too; blurred, tinted and added (off by default) |
| `PS2_LIGHT_TEMPORAL` | The lighting blended with the last frames', moved with the camera to where each point was then and held within what the current frame has around each pixel; the effects' noise then changes each frame and averages out (off by default) |
| `PS2_SHADOW_NEAR` | A second, finer shadow map close to the camera (`PS2_SHADOW_NEAR_RANGE`), drawn over the far one inside its window and fading into it at its edge (off by default) |
| `PS2_SHADOW_PLAYER` | The player's sub in a small fine map of its own (half a unit a texel), drawn from this frame's triangles just before the lighting, so its shadow on itself and on the seabed keeps up with it instead of trailing a frame behind (on by default). Its draws are told by lying wholly within 60 units of the player's matrix |
| `PS2_WATER_STEADY` | The water's own colour, for absorption and murk, kept in a pixel from frame to frame and moved slowly toward the open water the picture shows; a frame that shows none (looking down at the seabed) keeps it (on by default) |

`scene.txt` also gives each mission its own sea, from its title card or its label on the world map:
Bermuda is clear, deep blue; the coast and the north are greener and murkier; the deep-sea missions
(6, 18, 19) are clear with a fainter net; the caves (12, 20) get no sunlight net. Every other mission
is open Atlantic.

The lighting runs on every frame of play, however few things the game draws (looking straight down
at the seabed or up at the surface). With the shadow map on, the screen-space shadows are left out:
they can only see what is on the screen, so they came and went as the camera turned. The map is drawn
on several CPU threads.

What keeps the shadows steady:
- Each read of the map is compared with the height the point's own surface has there (its plane, from
  a slope found on the side that lies flattest with the point), and the point is moved a little off its
  surface along its normal. A wide soft-edge read over a slope or a curved hull no longer finds the
  surface itself above the point, which had shaded it in stripes.
- A side turned from the sun gives way to the game's own light only where what shades it is its own
  thing; in the shadow of something standing well above it (a building over the seabed), it stays shaded,
  so the far sides of bumps no longer show through a shadow in stripes.
- The map keeps a cell's height when the camera could not see it (its top off the picture, where the game
  draws nothing), so the shadows of buildings above or beside the view stay as you look down; a cell the
  camera could see takes what was drawn there, or loses its height when nothing was. A change under one
  unit is no change, so the map holds still and only changed tiles go up to the GPU (`PS2_SHADOW_STEADY`
  sets the unit for tests).
- Long slivers (over 100 units long and a two-hundredth of that wide) are left out of the map: one of
  them cast a long line of shadow for a frame.
- The game does not draw faces turned from the camera, so a roof seen from below is not in the picture: a
  thing that has stood still for eight frames loses its shadow only when the camera sees past its place,
  not when it is merely not drawn. Moving things are let go at once.
- What stands still comes from the game's memory, not from the picture (`runtime/src/scene_place.hpp`): the field, the things
  placed in it and those that can be destroyed, about 120 things and 30,000 triangles in mission 1. Of what the game draws only
  the rest is taken (subs, enemies, torpedoes); a piece the clipper cut off a cliff counts as the cliff.
- Light casts no shadow: what is drawn by adding to the picture is left out. The game's own beams from the surface, three that
  follow the player and leap ahead as it goes, laid shadows the size of a building that came and went in a frame.
- With the camera above the sea nothing is learned from the picture: the waves are twenty thousand triangles that never lie still.
- The sea's surface casts no shadow. The game draws it with its depth a little off, by 8.2e-6 times the
  camera's depth times the distance, so the test for it allows for that.
- A frame whose scenery does not lie where the map has it (at a cut the camera can be the one of the frame
  before) is left out of the map.
- With smooth motion, pictures in between use the last finished map and do not wait for the next one.
- The shadows are worked out only for the pixels the effects read (a quarter of them at 3x and above),
  then spread into the picture's copy. The log says now and then how long the map takes to draw, how long
  a frame waited for it and how much went to the GPU.

At 3x resolution and above, the lighting is worked out at half size (`PS2_LIGHT_HALF` overrides this).
An edge-aware filter then removes the sampling grain. `PS2_LIGHT_DEBUG=1..7` shows each part on its own.
`REPORT.md` describes how it works.

**Smooth motion** (`PS2_SMOOTH`, 60 to 300; off by default)
- The game still runs at 30 pictures a second; the PCSX2 renderer draws the pictures in between. Each
  picture's GS data is kept, and for every vertex the runtime works out where it was in the picture
  before, then draws the picture again with its vertices part of the way there (and the camera the
  lighting uses part of the way too), by the clock, ending with the picture as the game drew it.
- Where a vertex was: the game's camera for the world (the GS's X, Y and Z put back in the world by
  the picture's camera and out again by the one before), the player's own matrix for the player's
  sub, and the shape found the same in the picture before for whatever moves by itself (enemies,
  shots). A corner the game's clipper made (on the near plane, or far off the screen) stays where it
  is: it sits on the plane from picture to picture, not on the world. Corners
  cut at the picture's edge move with the rest (held there, they sheared whatever hung on them);
  `PS2_VU1_GUARD_BAND=6` has the game draw past its edges, so turning leaves no bare strip there (a
  shape beyond the band is cut at the visible edge, so a narrow band leaves strips near the ground).
- Only the game's 3D picture (packed vertices from its vector unit) moves. What the main CPU writes as
  registers (the HUD, its marks, text) stays as drawn, wherever its Z is (the HUD's sprites sit at Z
  60, beyond the far plane). A shape moves whole or not at all, and a picture where more than a tenth
  is too far to follow (a cut, a sudden turn) is shown as it is.
- By the clock, drawings come on a grid at the screen's rate (never more than its refresh rate, read
  from Windows), locked through the desktop compositor to land just after each refresh, and each is
  as far along from the picture before to the held one as its time is into the game's frame: at 160 Hz
  the 5.33 refreshes of a game frame each get a drawing that shows the motion as of that moment, and
  the held picture comes whole as the next one starts (a game frame of delay). When drawings come late
  the grid steps to every second or third refresh (80 or 53 a second at 160), so each stays on screen
  as long as the others; back up after four seconds without trouble. The game's cadence is kept (the
  last schedule's start a game frame on, nudged toward when this thread gets to the vertical blank).
  Tests (`PS2_SMOOTH_DUMP`) still draw a fixed number per frame, at once.
- The game's camera is checked against the scenery (shapes found the same in both pictures) and used
  when it fits. When it does not, or none came, the camera's movement is measured from the scenery
  itself; when that is not possible either, there is no picture in between. A download
  or a register read in the middle of a picture sends what is held of it so far and keeps the picture
  whole for its schedule; after the depth round trip it is shown as it is.
- Only while the game shows a new picture every second refresh, and only as many pictures in between
  as the card has time for (none when it has not). Menus, films and loading run as before.
- Pictures are shown from the buffer the game draws into, so the real picture comes a refresh earlier
  than the game would show it; it is still about one game frame behind, as any frame interpolation is.
- `PS2_SMOOTH=60` is the simple mode: one picture halfway between the game's pictures, then the
  game's own, always in that pattern (no grid). Not yet tried at full speed on a real card.
- Passes over the whole picture stay in place: one reading either of the two shown buffers (a motion
  blur laying the picture before over the new one).
  The log counts them and describes the first few.
- What the vector unit draws after the game has copied its finished picture aside (a film on the lens
  with the picture painted on it), and whatever lies wholly at the near plane, stays where it is drawn;
  the plane's depth is the middle one of the last fifteen pictures'. A shape found the same elsewhere
  still goes by the camera when it stood where the camera says, or shares corners with the scenery
  (tiles look alike; the ground's layers must move together).
- Corners are placed by the camera halfway between the two pictures, not midway on the screen.
- The game's own clipper (VU1, 0x2378) cuts at the exact sides of the picture, which left bare strips at its edges in the pictures
  in between; with `PS2_VU1_GUARD_BAND` at 4 or more it cuts four times as far out (`PS2_VU1_GUARD_CUT=0`: as the game has it).
- A corner that moves nearer or farther takes its texture's perspective (S, T, Q) with it; without that, textures on walls and the
  seabed close to the camera lurched, up to 22 pixels in every picture in between.
- Menus are 3D pictures too; the underwater effects now stay out of them (they are told from the sea by its coloured fog).
- `PS2_SMOOTH=0` in switches.txt (the list in the switch tester: off, 60, 80, 160) turns it off while playing, and back
  on, in a game started with it on.
- The drifting specks in the water and small particles move with the camera like the scenery.
- `PS2_SMOOTH_LOG=1` writes how it goes every 10 seconds; `PS2_SMOOTH_DUMP=<folder>` (tests) saves
  every drawing as a picture and draws them at once.

**Gameplay**
- The sonar ping (cross) reaches farther: `PS2_SONAR_RANGE`, in percent (200 in `switches.txt`, 100 the
  original, 25 to 400). The ping is a cone that travels 300 units a frame for 14 frames (7 in the cave
  missions) and outlines the buildings and rocks it touches; a second sweep finds enemies out to 4000
  units. On its first frame (`CSN_LiveFunction`, `scene.txt`'s `sonar` line) it is given that much
  longer to live and that much more range, so both reach farther at the same speed. Needs a rebuild,
  and takes effect at the next start.

**HD textures**
- All of the game's textures enlarged 4x and saved as BC7 DDS files with mipmaps. Light, glow and
  caustic patterns, and letter sheets, are left as the game has them. The water surface, caustic and
  glow pictures in `texture-pack/soft-names.txt` are enlarged gently, without the enlarger's detail.

## Making the HD texture pack

The tools read every texture straight from the disc's `CDDATA.DIG`, and give each one the name
PCSX2's renderer looks it up by. So the pack covers the whole game without playing it. Copy
`CDDATA.DIG` off your disc first. Any ISO tool works on a .iso, such as 7-Zip; for a raw .bin image
use `tools/iso9660.py` from this repo. Then run:

```
pip install numpy pillow onnx onnxruntime opencv-python-headless etcpak xxhash
cd texture-pack
python texnames.py <path to>/CDDATA.DIG fromdisc
# Real-ESRGAN general x4v3 and its weak-denoise twin (BSD-3-Clause, xinntao), from the Real-ESRGAN v0.2.5.0 release:
#   realesr-general-x4v3.pth, realesr-general-wdn-x4v3.pth
python pth2npz.py realesr-general-x4v3.pth w.npz
python pth2npz.py realesr-general-wdn-x4v3.pth wdn.npz
python mk.py                      # x4v3.onnx
python mk2.py 0.25 mix0.25.onnx   # a quarter of x4v3, three quarters of the weak-denoise model
python makepack.py fromdisc hd-textures --model mix0.25.onnx --lock 1.5 --detail 0.85
```

The last line uses the pack's settings: colour and brightness are kept as the original below 1.5
pixels, and 85% of the enlarger's added detail is kept. On a CPU it takes about half an hour. Then
the water and glow pictures again, gently (into the same folder, replacing those files):

```
python makepack.py fromdisc hd-textures soft-names.txt --model mix0.25.onnx --lock 1.5 --detail 0.2
```

## Testing

- Six missions were checked in automated runs: 3 ("A Narrow Passage between Land and Sea"), 9
  ("Bermuda"), 14 ("The Moon"), 19 ("Hot Pursuit"), 20 ("The Sealed Corridor") and 21.
- The first, a middle and the last mission were played on Windows with everything on.
- The Direct3D 11 and 12 code compiles against the Windows headers. Direct3D 12 has been played on;
  Direct3D 11 hasn't been run.
- The guard band was checked by comparing pictures with shadows off: with the band, under 0.5% of
  pixels differ, and the shadow map's heights show no stray triangles.
- Recorded runs are replayed with the shadows drawn alone, and every frame is compared with the one before it, the camera's own
  movement taken out. In 6,800 frames of one run of mission 1, about 20 sudden jumps came down to 6 places: one fault, since
  fixed, and five that were camera or object motion. Mission 3 was looked at the same way for 400 frames under water, just after a dive.
- Smooth motion at 80 and 160 with shadows: no flashing in replays of one scene that place pictures by the clock, as the PC does.
- Speed on the Ryzen 7 9800X3D and RX 9070 XT, everything on, 3x, about 30 seconds each: 158 to 160 pictures a second at 160 with
  the shadow map and with rays, 79 to 80 at 80.
- Not checked yet: the other missions frame by frame, smooth motion above 3x since its last changes, and any other graphics card.

## Licences

The patch changes ps2-native-recomp, which is GPL-3.0; its parts from ps2-web-recomp are MIT.
`texture-pack/tables.json` holds the GS memory layout tables from PCSX2 (GPL-3.0). Real-ESRGAN's
weights are BSD-3-Clause and are not included here.
