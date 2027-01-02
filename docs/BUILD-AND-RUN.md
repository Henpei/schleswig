# SCHLESWIG

A Wolfenstein/Doom-like raycaster FPS written in BASIC for QB64-PE (Linux/Wayland).

## Build

From the repository root, using your local QB64-PE installation (`qb64pe`):

    qb64pe -c Schleswig.bas -o schleswig -x

The binary is always named `schleswig` (lowercase) at the repository root
(gitignored). Never assume a workdir — always read it from the task
instructions or AGENTS.md (repo root); the project can be moved by the user, so no
absolute machine paths are hardcoded here.

## Run

    ./schleswig            # no-arg START MENU: [1] CAMPAIGN / [2] TEST ARENA
    ./schleswig map.map    # single-map test mode (HUD: SINGLE)
    ./schleswig campaign   # campaign from maps/levels.lst, level 1 (no menu)
    ./schleswig --level N  # campaign starting at levels.lst position N (dev tool)
                           # in game: F9 in the start menu or in pause = dev menu (level select, reload)
                           # both grant a dev loadout: the weapons found on the earlier maps, with ammo
    ./schleswig selftest   # scripted self-test, log: /tmp/schleswig_selftest.log
    ./schleswig replay [map.map]
                                     # replay mode: NORMAL binary + real app flow (menu ->
                                     # StartRun -> fade -> playing), OS key events simulated
                                     # from /tmp/schleswig_replay.scr, telemetry ->
                                     # /tmp/schleswig_replay.log (6G; see tools/replay_test.py)
    ./schleswig audit      # 6H STEG 5: ammo-economy bot — plays campaign L1..L5
                                     # (musket-first hunt-bot), logs per level to terminal +
                                     # /tmp/schleswig_audit.log: enemies/HP, shots, ammo
                                     # pickups per type, pool minimum, starvation events

Checkpoint saves (v0.2.0): CONTINUE / NEW GAME in the main menu. The save
file's field count follows the current registers — saves from older
builds are loudly rejected as INCOMPATIBLE (0.3.0-d). Dev note: a
`schleswig.sav` left in the repo root sabotages the replay suites — keep
it out during suite runs.

## Real-input integration test (6G)

    python3 tools/replay_test.py path/to/schleswig

runs the normal binary headless (`replay` arg, SDL dummy drivers) through
the real menu->playing path and asserts movement/sticky/sprint from the telemetry
log. Keyboard tests must go through this real app path — the selftest's
injected variables do NOT cover the real `_KeyDown` pipeline (6G regression).

## Running from the QB64 IDE

F5 on Schleswig.bas (no command-line argument) opens the START MENU:
`[1] CAMPAIGN` (maps/levels.lst from level 1, HUD: LVL 1/27 ... — this is the
DEFAULT highlighted row) or `[2] TEST ARENA` (maps/default.map, HUD: ARENA).
Press 1 or 2, or move the highlight with W/S / arrow keys (W/up = row 1,
S/down = row 2) and confirm with ENTER or E.
Mouse click also works before the pointer lock. ESC or Q quits.

A map file is the ONLY way to play — there is no embedded fallback map.
Paths resolve relative to the executable's own directory (the canonical
repo root, where the `schleswig` binary lives); the loader also tries a
"schleswig/" prefix.
Missing file -> fullscreen "MAP FILE NOT FOUND: <path>. Press Q to quit.";
invalid map -> "INVALID MAP: <path> line <r> col <c>: <why>. Press Q to quit."
(Broken maps/levels.lst in campaign mode: "LEVELS FILE NOT FOUND" /
"INVALID LEVELS LIST line <r>: <why>", same fatal screen.)

## Campaign (maps/levels.lst)

`schleswig campaign` plays the campaign list maps/levels.lst: one level per
line, `<file.map>|<display name>|<profile>`; file order = play order and the LAST line
is the end of the campaign. A level is cleared by reaching its EXIT:
enemies do not have to be dead. Seven levels (5, 10, 15, 20, 21, 26, 27) have locked gates on the
way; their keys lie on the same level, each before its gate. Iron and platinum keys are kept across levels and open optional vaults only. Clearing a non-final level offers CONTINUE, which
loads the next level (score carries over, enemy/wave state is fully reset).
Clearing the last level shows the CAMPAIGN COMPLETE screen (total time,
shots, damage and score, per-level lines) with PLAY AGAIN / QUIT. Death offers RESTART LEVEL (same
level, per-segment score restored, restart counter in the HUD) / QUIT —
death never advances to the next level. `schleswig --level N` starts the
campaign at list position N (developer tool). A missing/broken levels.lst is
a loud fatal like map errors: "LEVELS FILE NOT FOUND" /
"INVALID LEVELS LIST line <r>: <why>". The shipped list has 27 levels: forest01-05,
sewers01-05, labyrinth01-05, citadel01-05, hattery01, labs01-05 and tower01.
Maps are data, written by the committed generator and checked by the validator:

    python3 -B tools/genmaps/generate.py maps   # rewrites the 27 maps (deterministic)
    python3 -B tools/genmaps/validate.py        # must print VALIDATOR OK

## Controls

- SPACE or click START GAME: start the game
- W / S: forward / back, A / D: strafe
- SHIFT: sprint (x1.5 speed, 6F-FULL fix E; base walk speed also +30%) —
  drains the stamina bar under the HP box (max 100, 20/s); when empty,
  sprint locks immediately and regen pauses for 1 s (anti-puls), then
  stamina regens at 12/s and the lock releases as soon as stamina > 0
- Mouse: look around. NOTE (Wayland): pointer lock engages on the first mouse
  click in game (the protocol requires a user gesture)
- Left mouse button: attack / shoot (per weapon)
- Digit keys 1-9: select owned weapon (unowned = nothing happens); [ and ] or the mouse wheel:
  previous/next owned weapon.
- F / G / T: throw a torch / fire pot / quicksilver pot (at most 3 of each carried)
  Switching weapons CANCELS an ongoing reload (magazine stays as it is).
- R: manual reload (6H) — starts a reload if the current weapon's magazine isn't full
  and its bag > 0. Firing with an empty magazine also auto-starts a reload.
  When the reload finishes the magazine is filled FROM the ammo pool.
- Weapons (ARSENAL-9-1-R2), in slot order. A run starts with the AXE; the rest are found.
  A weapon pickup gives the weapon with a FULL magazine.

  | Key | Weapon (map char) | Fire | Magazine | Reload | Ammo (char, per pickup) |
  |---|---|---|---|---|---|
  | 1 | AXE (`y`) | melee, 3 damage | — | — | — |
  | 2 | HUNTING CROSSBOW (`x`) | silent bolt, 4 damage, 1.75 s | — (from the bag) | — | bolts `q` +6 |
  | 3 | MUSKET (`m`) | ball, 1 damage | 1 | 1.8 s | `A` +10 |
  | 4 | MORNINGSTAR (`n`) | 0.45 s windup, 6 crushing damage, 1.05 s recovery, reach 1.9 cells | — | — | — |
  | 5 | FIRE SIPHON (`f`) | jet of 3-4 cells, sets enemies on fire | 20 | 2.0 s | naphtha `B` +20 |
  | 6 | MACHINE MUSKET (`k`) | fast balls, 1 damage | 8 | 2.5 s | `C` +12 |
  | 7 | HAND CANNON (`c`) | lobbed shell, 40 crushing splash, 2 cells; hurts you too | 1 | 2.2 s | `D` +2 |
  | 8 | STORM GLOBE (`e`) | bolt at once, 7 cells, jumps twice: 6 / 4 / 3 damage | 4 | 1.8 s | sulphur `z` +4 |
  | 9 | KRUTAL (`k` on tower01) | hold 1.2 s, release: 24 splash, 3 cells, bosses x1.5; half of it hurts you and it pushes you away | 6 | 3.0 s | flasks `v` +2 |

  The bag has no limit: a pickup always gives its full amount. The counter is exact up to
  9000000000000000 rounds and stops there. Magazines are filled FROM the bag.
  Releasing KRUTAL below half charge fires nothing and keeps the flask.
- Throwables, 3 of each at most (a fourth stays on the floor): TORCH (`o`, F) lights its place and
  burns 10 s; FIRE POT (`i`, G) bursts for 8 damage and burns 6 s over a wider area; QUICKSILVER POT
  (`u`, T) poisons 14 s and gives no light. Every pool hurts the player as well, more than the enemy.
- SKELETONS (`N`, labyrinth): only the morningstar and the hand cannon hurt them. Everything else
  passes through them and hits what stands behind.
  Weapons and ammo carry over between campaign levels (only a fresh round resets them;
  RESTART LEVEL keeps weapons and restores ammo to the level-segment start).
- E: open door (keys needed for 1/2/3/4/5 doors)
- R (on the death screen): restart (campaign: RESTART LEVEL = same level; arena/single: full restart to menu)
- ESC: pause/quit

### Enemy types — who shoots (6F-FULL FIX D)

All types EXCEPT the weakest (FOOT) shoot when the player is in line of sight
within range (same LOS check as detection). FOOT is a pure melee charge.

| Type | HP | Shoots | Projectile | Cadence | Range | Behavior at distance |
|---|---|---|---|---|---|---|
| FOOT SOLDIER (`F`) | 4 | no — melee only | melee hit 10 | — | < 0.8 | charges |
| OFFICER (`O`) | 6 | yes | ball spd 8, dmg 8 | 1.0 s | 2–8 cells | run-and-shoot |
| MUSKETEER (`U`) | 5 | yes | ball spd 7, dmg 10 | 1.2 s | 3–5.5 cells | stops and shoots (holds ~4 cells) |
| CAPTAIN (`K`) | 12 | yes | ball spd 9, dmg 12 | 0.8 s | 2.5–7 cells | run-and-shoot |
| GENERAL (`G`) | 25 | yes | mortar, splash 1.5, dmg 25 | 2.0 s | ≤ 12 cells | stops, lobs over obstacles at predicted position |

The GENERAL (boss) shoots most aggressively. Enemy balls are slower than
the player's (dodgeable) and orange-hot with a white core; see the projectile
legend below.

### Forest enemies (0.3.0-c)

- WOLF (`W`): HP 3, fast pack animal (packs of 3-5), melee lunge. A wolf
  that spots the player YIPS through the shared roar-aggro channel
  (0.49 s delay) and every wolf in earshot hunts the cry.
- BEAR (`R`): HP 40, slow and heavy, melee only; a visible 0.82 s windup
  telegraphs the charge (three charge steps).
- FOREST PATROL (`P`): musket-armed Danish FOOT variant; inherits the fire
  gate + aim frame from 6M — an undetected patrol NEVER fires. The forest
  act's first ranged threat.
- Shared: 4-frame death animation; corpses persist as floor decals
  (cap 20) under the sprites, FOREST-shaded; 1px dot eyes (the halo is gone).

### Act 2-7 enemies (0.4.0)

All melee except TYCHO, who fires musket balls. Values live in one register
(`BestiaryData` in Schleswig.bas).

| Char | Type | Act | HP | Melee damage |
|---|---|---|---|---|
| `r` | SEWER RAT | sewers | 1 | 4 |
| `Z` | RAT KING (boss) | sewers05 | 25 | 18 |
| `C` | CRAWLER (blind) | labyrinth | 1 | 5 |
| `L` | LOST SOLDIER | labyrinth | 6 | 10 |
| `Y` | LOST CAPTAIN (boss) | labyrinth05 | 15 | 15 |
| `h` | HATTER'S MAN | hattery01 | 4 | 8 |
| `H` | THE HATTER (boss) | hattery01 | 20 | 14 |
| `E` | EXPERIMENT | labs, tower | 8 | 10 |
| `V` | THE SPECIMEN (boss) | labs05 | 30 | 20 |
| `T` | TYCHO (boss) | tower01 | 40 | 12, balls 12 every 1.0 s |

## Status

In active development. **v0.2.0-beta released 2026-11-27**: the five
Citadel levels + corner minimap + full map with fog-of-war, dodge,
telegraphed enemies, checkpoint saves, the MADNESS OF URANIBORG title
screen. Since then, unreleased: the forest act and the HUNTING CROSSBOW
(0.3.0), and the full 27-map campaign with the per-cell light engine, seven
act profiles, wall torches, ten new enemy types and KRUTAL (0.4.0). The
scripted self-test suite reports **@@PASS@@ PASS / 0 FAIL**
(log: /tmp/schleswig_selftest.log).
Enemy AI: patrol / hunt / attack state machine with LOS detection and a
BFS flow field; procedural sound (shot/hit/enemy death/pickup/hurt/
detect-alert/footsteps via a data-driven registry); death screen with
restart. Score model (6D FIX G): per-level score = 10000 - 5×s - 10×shots
- 25×damage (min 0, computed from the level segment); the victory screen
shows the per-level scores and the summed TOTAL; live score = running
total + current segment; best scores saved to .schleswig_scores.txt.
Result screen with time/shots/damage/score/best; win screen on reaching the exit
(click to continue — Wayland locks the mouse on that click).

## License

- Code: GPL-3.0 (see LICENSE) — shipped since the v0.1.0-beta release.
- Assets & music: CC BY 4.0 (see LICENSE-ASSETS).

## Maps (.map files, Fas 5A)

    ./schleswig maps/test64.map    # load a specific map (64x64 test map shipped)
    ./schleswig                    # no arg = maps/default.map

`maps/default.map` is the shipped 64x64 TEST ARENA: sealed border, a 20x20
center room with a mid wall row, an L-shaped corridor block, an 8-cell
straight street, and at least one spawn of every enemy type (the Danish
F/O/U/K/G and the forest W/R/P since 0.3.0-c).
It exists for combat-logic testing (mortar arcs, projectile flight, dodge,
sightlines), not for story. When a new enemy type is added to the register,
add a spawn of it to this map (the 0.4.0 enemies are not there yet).

One char per cell, rows = map rows (CASE-SENSITIVE: 'S' start vs 's' silver key):
`#` wall, `.` floor, ` ` out-of-bounds, `S` player start,
`F`/`O`/`U`/`K`/`G` = foot/officer/musketeer/captain/general spawn,
`W`/`R`/`P` = wolf/bear/forest patrol spawn (0.3.0-c),
`X` exit (reaching it clears the level; a map without one is cleared by killing
everything), `M` medkit, `A` ammo (type 1), `d` wood door (E opens), `1`/`2`/`3`/`4`/`5` = bronze/silver/gold/iron/platinum
door (E needs the key), `b`/`s`/`g`/`j`/`a` = bronze/silver/gold/iron/platinum key pickups,
`y`/`x`/`m`/`n`/`f`/`k`/`c`/`e` = weapon pickups (axe/crossbow/musket/morningstar/fire
siphon/machine musket/hand cannon/storm globe),
`B`/`C`/`D`/`q`/`z`/`v` = ammo pickups types 2-7 (naphtha/machine musket/cannon/bolts/
sulphur/KRUTAL flasks), `o`/`i`/`u` = torch/fire pot/quicksilver pot, `N` = skeleton,
`p` = campfire (warm point light, flicker), `w` = window light (amber point
light, steady) (0.3.0-b light chars; both normalize to floor),
`t` = wall-side light (0.4.0: a solid wall cell; its campfire burns at the wall's foot),
`r`/`Z`/`C`/`L`/`Y`/`h`/`H`/`E`/`V`/`T` = act 2-7 enemies (table above). Two chars
depend on the act: `C` is the CRAWLER in the labyrinth, `k` is KRUTAL in the tower.
See AGENTS.md for the full table.

After the grid rows a map may name its materials: `@default <zone>` and
`@zone <zone> <x0> <y0> <x1> <y1>`. The zone letters and what they look like are in
docs/GRAPHICS-BRIEF.md, section 5.

### Pickup color legend (6D)

Every pickup type has a UNIQUE floor-box color plus a small shape mark, so you
can tell them apart at a distance:

- Ammo `A` (musket): **yellow** box, dot mark
- Ammo `B` (fire siphon, naphtha): **orange** box, horizontal bar mark
- Ammo `C` (machine musket): **light blue** (RGB 110,170,255) box, vertical bar mark
- Ammo `D` (hand cannon): **magenta** box, cross mark
- Ammo `q` (crossbow bolts): **steel gray** box
- Ammo `z` (storm globe, sulphur): **lime** box
- Ammo `v` (KRUTAL flasks): **mint** box
- Medkit `M`: red **square** box with a centered white cross (square = distinct
  from the rectangular ammo boxes)
- Keys `b`/`s`/`g`/`j`/`a`: bronze / silver / gold / iron (dark gray) / platinum (near-white) colored keys
- Weapon pickups: keep their own weapon color with a glint
- Throwables `o`/`i`/`u`: small pictures of a torch, a clay fire pot and a silver pot

The HUD ammo panel always shows all pools by weapon name (zeros visible),
and each owned magazine weapon in the weapon list shows `mag/magCap`
(e.g. `3:MUSKET*1/1`). The same panel is printed on the result, victory and
death screens.

### Projectile colors (6F)

- Player balls: plain **white** (7-12 px, distance-scaled) with a dark 1 px rim
- Enemy balls (musketeer): **hot orange glow** (5-9 px, >= 1.5x the old 2-3 px)
  with a **white-hot core** and the same dark rim — clearly a different color
  from the player's white balls, visible at range
- Mortar grenades: dark red in flight; blinking amber ring (enemy) / cyan ring
  (player hand cannon) at the landing cell
- Crossbow bolts (PR_BOLT, 0.3.0-d): own shaft+head sprite, visible in
  flight — slower and straighter than a musket ball, FOREST lightmap shaded
