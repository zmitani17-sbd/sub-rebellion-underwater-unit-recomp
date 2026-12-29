# Sub Rebellion on PC

Sub Rebellion is a 2002 submarine action game for the PlayStation 2, by Irem and Racjin. This project turns it into a
native Windows program and gives it the picture it could have had on today's hardware: ultrawide, sharp, smooth, and
lit like real water.

The game plays from the first mission to the last, with sound, films and saves.

**You need your own disc.** Nothing from the game is in this repository: no disc, no saves, no textures, and no code made
from the game. Everything is made from your own copy, on your own PC.

## The idea

- **Keep the game.** Physics, enemies, controls and missions stay as they were in 2002. What changes is how it looks and how
  smoothly it runs. The one exception is optional: a sonar ping that reaches farther.
- **Light it like an underwater place.** The sun comes down through waves, buildings and cliffs cast real shadows, and the
  water has a colour that fits each mission's sea.
- **Steady first.** An effect that flickers is worse than none. New effects start switched off and stay off until they have
  been tested. Every one has its own switch.

## What has been added

**Picture**
- Ultrawide 21:9 (up to 3440x1440 tested), with the HUD, menus and films in their proper shape
- Up to 8 times the PS2's resolution, with sharper text redrawn from the game's own letters
- Every texture on the disc enlarged 4 times (you make the pack from your own disc)
- Four times the viewing distance, with buildings drawn from farther away
- A camera a little farther back, so the whole sub fits the wide picture

**Light and water**
- Sunlight shadows from buildings, cliffs, enemies and your sub, soft at a distance and sharp up close
- Light shafts, rippling light on the seabed, and a sea surface that mirrors what is under it
- Soft shading in corners, highlights on hulls, and a gentle glow on bright things
- Water colour matched to each mission: clear blue in Bermuda, greener along the coast, and no sun ripples in the caves

Shadows and several other effects are off in the stable settings until their tests are done. A second settings file has
everything on.

**Motion**
- Smooth motion at 60, 80 or 160 pictures a second. The game itself still thinks 30 times a second, as it always did; the
  extra pictures are worked out in between, so nothing speeds up

**Fixes**
- The flickering seabed and polygons, traced to a rounding bug in the toolkit and reported to its author
- The loading screen that stayed black
- Effects that made the whole scene blink whenever something was fired
- The water's colour and the shadows going off for about a second after a shot. With many lights at once, the message that
  tells the lighting where the camera is got too long and was thrown away
- Speckled, flickering shadows on the sub in soft shadow edges
- The radar changing brightness when looking straight up at the surface

**Tools**
- A small window that switches each effect on or off while you play
- A test station that rebuilds the game and replays recorded runs by itself
- A flash detector inside the game: it compares every picture shown with the ones before and after it, at full speed, and
  writes down each one that does not fit, with how it was lit

**Newest, off by default**
- Shadows that no longer depend on where you look. The game only draws what the camera sees, so shadows used to come and go as
  you turned. They now come from the game's own map of the level.
- Ray-traced sun shadows, for graphics cards that can do it (off by default)
- Ray-traced headlight: the sub's light falls on walls and the seabed, and whatever stands in the way casts a shadow (off by
  default)
- Ray-traced reflections: seen from below, the water's surface mirrors buildings in their true shape (off by default)
- A switch that keeps the graphics card from slowing itself down between pictures (off by default). See Performance
- FSR 4 upscaling (off by default). The 3D picture is drawn smaller, and AMD's FSR builds the full size from it, with smooth
  edges. Text and gauges are still drawn at full size, so they stay sharp. Tried on an RX 9070 XT

## Performance

Measured on one PC: Ryzen 7 9800X3D, Radeon RX 9070 XT, 160 Hz screen, Direct3D 12. Other PCs have not been measured.

| Setting | Result |
|---|---|
| 60, at 8x resolution in 3440x1440 | Holds 60 |
| Smooth motion 160, all effects, shadow map, 3x | 158 to 160 pictures a second |
| Smooth motion 160, all effects, ray-traced shadows, 3x | 158 to 160 pictures a second |
| Smooth motion 80, all effects, shadow map, 3x | 79 to 80 pictures a second |
| Smooth motion 160, ray-traced shadows, headlight and reflections, 3x, 4 and 2 rays | 159 to 160 |
| Smooth motion 160, the same plus FSR 4, 3x | 159 to 160, but for one pause of the whole game of about a second |
| Smooth motion 160, the same with 8 and 4 rays, 3x | 119 to 160, not steady |
| Smooth motion 160, everything ray-traced plus FSR 4 upscaling (quality), 4x, card kept awake | 158 to 160 over ten minutes of play, but for five stretches of ten seconds at 134 to 143 |
| The same without keeping the card awake, 4x | 107 to 157 |
| Eight minutes played by hand with the HD textures, everything ray-traced plus FSR 4 (quality), card not kept awake | 63 to 160 in the first minutes, while the resolution and FSR were being changed; then about five and a half minutes at 4x at 160, but for four stretches of ten seconds at 133 to 143 |
| Smooth motion 160, everything ray-traced plus FSR 4 upscaling (quality or balanced), 5x, card kept awake | 159 to 160 over a minute of play |
| Smooth motion 80, everything ray-traced plus FSR 4, 5x | 79 to 80 |
| Smooth motion 60, everything ray-traced plus FSR 4, 5x | Holds 60 for three minutes of play |
| Smooth motion 60, everything ray-traced plus FSR 4, 8x | 55 to 60, about 30 seconds of play |

In the smooth motion runs a picture takes about 2 to 4 milliseconds to draw; at 160 there are 6.25 to spare. The smooth
motion rows were measured on 28 December 2026, mostly over about 30 to 60 seconds of play each.

The card slowed itself down. It draws a picture in about 4 of the 6 milliseconds it has, takes a rest, and lowers its clock;
the next heavy picture then took up to three times as long, at every setting. `PS2_CARD_AWAKE=8` gives it a tiny task beside the
drawing, so the clock stays up. It uses a little more power, and it is off by default.

## How it is tested

Playing by hand finds problems, but it cannot show that they are gone. So runs are recorded and played back exactly, button
for button, to check changes.

- **Frame by frame.** The shadows are drawn alone and each frame is compared with the one before, with the camera's own movement
  taken out. What is left is a shadow that jumped. Four recorded runs, about 41,000 frames, were checked this way, once with
  the shadow map and once with ray tracing. That found three real faults, all fixed since. A fifth, longer run (every second
  of about 33,000 frames, ray tracing) showed none. What remains is camera cuts, menus and things moving past.
- **Against exact maths.** The ray-traced shadows were compared with a slow, exact calculation on a test frame: 38 of 28,672
  pixels differed.
- **At full speed.** The game compares every picture it shows with its neighbours while it plays. In a ten-minute run at 160
  (89,538 pictures) none lost its water colour or its shadows, and 9 differed a little from their neighbours. Before the fix,
  1,869 of 10,604 pictures in a shorter run had lost both. Slower tests could not see this one.
- **On the real PC.** Speed is only ever quoted from the PC above.
- **In play.** The first, a middle and the last mission were played by hand on Windows. Missions 3, 9, 14, 19, 20 and 21 were
  also checked in runs that play by themselves.

What is not covered yet: most missions have not been checked frame by frame, and only Direct3D 12 on one graphics card has been
played on.

## What comes next

1. Finish the shadow tests and turn steady shadows on for everyone
2. Check the other missions frame by frame, with the ray-traced effects and FSR 4 on
3. More ray tracing, such as particles that catch the light

These are plans, not promises.

## Play it

The steps are in [`ps2-native-recomp/`](ps2-native-recomp/README.md). In short: get the toolkit, add this project's changes, point
it at your disc, and build. The same page explains every switch.

## What is in here

| Folder | What it holds |
|---|---|
| [`ps2-native-recomp/`](ps2-native-recomp/README.md) | The playable version: the changes, the settings, the Windows tools and the full technical notes |
| [`docs/first-port-ps2recomp.md`](docs/first-port-ps2recomp.md) | The first attempt, on another toolkit. It reached mission 1, slowly and without sound. Kept for what it found out about the game |
| `patches/`, `overrides/`, `tools/`, `config/`, `cmake/`, `windows/` | Files of that first attempt; `tools/iso9660.py` also unpacks a disc image |

## Thanks

- [ps2-native-recomp](https://github.com/exoteric33/ps2-native-recomp) by exoteric33, which the playable version is built with
- [PCSX2](https://github.com/PCSX2/pcsx2), whose graphics renderer it uses
- [PS2Recomp](https://github.com/ran-j/PS2Recomp) by ran-j, which the first attempt was built with
- [Real-ESRGAN](https://github.com/xinntao/Real-ESRGAN) by xinntao, which enlarges the textures

Sub Rebellion belongs to its owners. This is a fan project with no connection to them. The changes to the toolkit are under
its licence, GPL-3.0.
