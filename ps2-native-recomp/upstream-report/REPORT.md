# ps2-native-recomp: one VU bug fix and some optional features (found while porting Sub Rebellion)

Tested on commit `9cd5c98` with Sub Rebellion (USA, SLUS-20548), Windows 11 (RX 9070 XT) and Linux. The patch is
`toolkit-changes.patch` (18 files). It holds no game data. Everything new is off unless a switch or a per-game file turns it on.
The only exception is the VU fix in part 1, which is a plain correctness fix.

## 1. Bug: VU `ERCPR` rounds differently from `DIV` (flickering, z-fighting geometry)

**Symptom:** the seabed in Sub Rebellion flickers badly whenever the camera moves, in both renderers and at every resolution.
PCSX2 draws it cleanly.

**Cause:** `efu_other` case `0x7A` (`ERCPR`) used `efu_reciprocal` (`efu_quotient(1, x)`), and its last bit comes out one higher
than `DIV 1/x` for about half of all inputs. The game's VU1 vertex loop takes `1/w` from `DIV` for one vertex and from `ERCPR` for
the next. Where the two results differ, a shared corner gets two slightly different depths, so overlapping layers z-fight.

**Fix:** `efu_ercpr()` in `runtime/include/ps2/vu_ops.hpp` returns the 24-bit truncated quotient, i.e. the same value `DIV`
gives for `1/x`. Over 49 million inputs it now matches the `DIV` path exactly. On a replay of the reported scene, the shared
corners that got two depths went from 38 to 0, and the seabed is clean while moving.

## 2. Suggestion: say loudly when the PCSX2 renderer fails to build

If the PCSX2 renderer fails to compile, `port.sh` still succeeds. The only sign is one line
("the new graphics could not be built on this PC…"). A user then plays with the classic renderer without noticing. A warning at
the end of the build, or a non-zero exit, would help.

## 3. Optional features (all off by default)

| Switch / file | What it does |
|---|---|
| `PS2_WIDE_ASPECT=43:18` (or a number) | Wide shapes other than 16:9 (21:9 here). The PCSX2 renderer gets it as its custom aspect ratio; the F1 menu shows the shape. |
| `widescreen.txt` lines with place 8, 9, 10 | 8 multiplies a float the game rewrites each stage (e.g. far plane). 9 moves one toward 1 (fog start as a share of depth). 10 is a safety: it watches the game's draw-list pointer and puts the game's own values back for 10 s when the list gets long, so a longer view never overflows the buffer. Written values carry a 12-bit mark, so save states are not scaled twice. |
| `ui.txt` + `scripts/ui_hook.py`, `PS2_UI_FIT` | Keeps 2D (HUD, text, menus) in its 4:3 shape in a wide picture. The build adds a call at the start of the function that takes each finished draw packet. Return addresses on the stack say which part of the game made it. Its sprite corners move toward the left or right edge, the middle, or the spot they mark, and are first cut back to the 4:3 picture, so nothing the TV never showed appears. Generic; the per-game list is a few dozen addresses. |
| `PS2_SHARP_TEXT=1` (PCSX2 renderer) | Text and other flat 4/8-bit pictures with see-through gaps are redrawn 4–8x larger from the game's own picture (cubic, then pushed toward the local min/max), cached in the hash cache. |
| `widescreen.txt` places 11, 12, 13 and a fifth column | 11 scales a float inside an object the game allocates (pointer + offset), negative values included (e.g. a chase-camera offset). 12 is like 8 but never reverted by the safety. 13 grows a screen-sized value with the field of view (tan ratio), merged into an existing line for the same float. A fifth column names a switch (e.g. `PS2_CAMERA_FOV`) whose number becomes the factor; the line is left out when it isn't set or is 1. |
| `PS2_GS_FIXES`: `anisotropy=N`, `textureFiltering=N`, `sharpen=N` | PCSX2's MaxAnisotropy (1–16), TextureFiltering (0–3), and CAS sharpen-only (1–100), which the option list did not expose. |
| `PS2_AO`, `PS2_SHADOWS`, `PS2_GODRAYS`, `PS2_REFLECTIONS`, `PS2_GLINTS`, `PS2_WATER_COLOUR`, `PS2_BLOOM`, `PS2_LAMPS`, `PS2_CAUSTICS` (PCSX2 renderer: D3D11, D3D12, Vulkan) | A lighting pass over the 3D picture once a frame (`DoSceneLighting`, `shaders/*/scenelight.*`), run when the game first draws a sprite into (or reads back) the colour target its depth-writing triangles went to, so the HUD is untouched. Ambient occlusion needs only the depth. Shadows (screen-space walks toward the sun), light shafts (radial occlusion toward the sun plus world-fixed wave columns) and reflections of the water surface seen from below (screen-space, past the critical angle) need the game's camera and sun: a game's `scene.txt` names its view, projection and screen matrices and its light vector, and a hook (`scripts/scene_hook.py`, like `ui_hook.py`) sends them each frame through the drawing queue (`queue::kScene`, `Backend::scene`) in order with the frame's drawing. The utility path gets a second texture slot for a copy of the colour (Vulkan binding 1, D3D12 a two-entry SRV table, D3D11 t1); the utility push-constant size goes from 96 to 128 bytes. `PS2_GLINTS` (sun highlights from smoothed depth normals), `PS2_WATER_COLOUR` (darker with depth, hue shift with distance) and `PS2_BLOOM` (bright pass and two blur levels at half and a quarter of the PS2 picture) join them. The passes run as separate entry points of one shader (`DoSceneLighting(SceneLightPass, ...)`): the effects go into their own texture, at half size when the picture is 3x the PS2's or more (`PS2_LIGHT_HALF`), and a depth-aware 3x3 filter composites them, which removes the sampling grain without crossing edges. `PS2_LAMPS`: `scene.txt` can also name functions that draw something that gives light (`lamp <function> <position> <size> <colour> <reach> [r g b]`, offsets into the object in a0); the hook calls `ps2::lamp_drawn(c, n)` there, the eight biggest each frame travel with the scene, and an added pass lights what lies within their reach (sides facing them most) and adds a faint glow in the water along the view, three lamps per draw. `PS2_CAUSTICS` lets bright ripple patterns fade inside the computed shadows. `PS2_LIGHT_DEBUG=1..7` shows each part. `PS2_GS_SHADER_DIR` reads the shaders from a folder instead of the embedded copies, for trying changes. |
| `PS2_TEX_DUMP=1` with `PS2_TEX_PACK` (PCSX2 renderer) | Dumping for the PCSX2 renderer: dumps go into `<pack>/dumps`. A small PNG writer is added (stored deflate), since the build has no libpng and `SavePNGImage` always failed. |

## 4. Note for texture packs: names can be computed offline

PCSX2's texture name depends only on the texture's GS blocks (or expanded indices for small or partial formats), its palette as
`GSClut` expands it, and the format bits. It does not depend on where the texture sits in GS memory. For a game that stores
textures as GS-ready pieces (as this one does), every texture on the disc can be named without playing: put the pieces in a model
of GS memory, then hash them as `HashTextureLevel` and `PaletteKeyHash` do. For Sub Rebellion this matched every dumped texture
that comes from a game file (270 of 270). The only exceptions are letter sheets the game builds at run time.
