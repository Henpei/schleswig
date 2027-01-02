# MADNESS OF URANIBORG
### A retro raycaster set in an alternative reality of Skåne, 1676.
**v0.2.0-beta — Henpei Game Studios** *(repo working name: schleswig)*

Skåne, autumn 1676 — in an alternative reality. The Danish army is at the
walls. You have a musket, an axe, and a fortress to hold.

The v0.2.0-beta release is the five Danish siege maps, from The Outskirts to
The Citadel. The source in this repository has since grown into the full
campaign: 27 maps in seven acts — the moonlit forest, the sewers, the pitch-black
labyrinth, the citadel, the hattery, the laboratories and, at the top, Uraniborg.
The core loop: follow the path, fight what stands on it or run past it, look for
what the side trails hide, and find the way out.

## Play it

Download `madness-of-uraniborg-v0.2.0-beta-linux.zip` from the
[releases page](https://github.com/Henpei/schleswig/releases) — unzip it
and run `./schleswig` from the unzipped folder (Wayland-native Linux).

## Or build it yourself
1. Download QB64 Phoenix Edition (free) — https://qb64phoenix.com
2. Either open `Schleswig.bas` in the QB64-PE editor and press F11 (Make EXE),
   or compile from a terminal:

       qb64pe -c Schleswig.bas -o schleswig -x

No dependencies, no DRM, no launcher. The binary lands at the repository
root as `schleswig`; run it from there (`./schleswig`) so the `maps/`
folder and the font resolve.

## Run

    ./schleswig            # START MENU: [1] CAMPAIGN / [2] TEST ARENA / [3] QUIT
    ./schleswig campaign   # straight into the campaign (maps/levels.lst)
    ./schleswig selftest   # scripted self-test, log: /tmp/schleswig_selftest.log

## What's inside
- Software raycaster written in modern QB64 BASIC (`Schleswig.bas`, single source file)
- Nine weapons on keys 1-9, in the order the campaign hands them out: axe,
  hunting crossbow (silent bolts), musket, morningstar (slow crushing blow),
  fire siphon (a short jet of burning naphtha), machine musket, hand cannon
  (lobbed crushing shell), storm globe (lightning that jumps between enemies) and
  Tycho's own KRUTAL (hold to charge, release to fire)
- Three things to throw, three of each at most: torch (F), fire pot (G) and
  quicksilver pot (T). They leave burning or poisonous pools that hurt whoever
  stands in them, you included
- No limit on the ammunition you carry; magazines still have to be reloaded
- Every level has an EXIT: reaching it clears the level, enemies alive or not. On most
  levels the way is open from the start; the last level of every act has locked gates
  across the way (bronze, silver, gold), and each key lies beside the path before its
  gate. Side trails and locked vaults are optional. An iron and a platinum key, once
  found, stay with you for the rest of the campaign and open two vaults each
- Walls, floors and ceilings painted in code per place: bark and moss, log cabin,
  wet brick, cut stone, timber and plaster, steel and tile
- 27 maps, 19 enemy types and a boss at the end of most acts
- Per-cell lighting: campfires in the forest, torches, cressets, lanterns, green
  braziers and candles indoors, each flickering and lighting its own corner,
  and every act has its own mood
- Smarter Danes: they hunt where your shot came from, a woken Dane roars
  and nearby Danes hunt the sound, and every attack is telegraphed — the
  windup is visible before the shot
- Enemy state machine: PATROL / HUNT / ATTACK, line-of-sight fire gate
  (undetected enemies never shoot), and aggro-on-hit
- Enemies dodge incoming shots, and so can you: SPACE sidesteps with brief
  i-frames and a cooldown
- Corner minimap plus a full-screen map (M) with fog-of-war
- Checkpoint saves: CONTINUE / NEW GAME in the main menu
- Frame-rate independent simulation: identical behavior at any refresh rate
- Title screen: animated fire, menu blips, GET PSYCHED load screen
- Unified depth-sorted renderer (walls, sprites, projectiles, pickups)
- Procedural enemy sprites and procedural sound (no binary assets, no audio files)
- Scripted self-test suite: @@PASS@@ checks, all green

### Pickup color legend

Every pickup type has a UNIQUE floor-box color plus a small shape mark, so you
can tell them apart at a distance:

- Ammo `A` (musket): **yellow** box, dot mark
- Ammo `B` (fire siphon, naphtha): **orange** box, horizontal bar mark
- Ammo `C` (machine musket): **light blue** box, vertical bar mark
- Ammo `D` (hand cannon): **magenta** box, cross mark
- Ammo `q` (crossbow bolts): **steel gray** box
- Ammo `z` (storm globe, sulphur): **lime** box
- Ammo `v` (KRUTAL flasks): **mint** box
- Medkit `M`: red square box with a white cross
- Keys `b`/`s`/`g`/`j`/`a`: key silhouettes in bronze / silver / gold / iron (dark gray) / platinum (near-white)
- Weapon pickups: their own weapon color with a glint
- Throwables `o`/`i`/`u`: small pictures of a torch, a clay fire pot and a silver pot

## Credits (fully transparent)
- Direction, design, quality control: André Motoda
- Engine code: developed with an AI coding agent under human direction
- Sound: procedurally synthesized in code by the same engine (no audio files)
- The complete development log is public. We hide nothing.

## License
- Code: GPL-3.0 (see LICENSE)
- Assets & art: CC BY 4.0 (see LICENSE-ASSETS)

## Known issues (beta)
- Difficulty is unbalanced (the Danes show no mercy) — balancing pass is next
- The game window needs two keypresses to close after "press any key" on
  some Wayland setups

---
*Henpei Game Studios. Yes, "Henpei" means "flat foot" in Japanese.
Ask the captain why.*
