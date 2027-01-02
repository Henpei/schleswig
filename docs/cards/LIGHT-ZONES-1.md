# PASS LIGHT-ZONES-1 — Zone-specific visible emitters and darker light profiles

AGENT/TYPE: CLAUDE — GRAFIK. THINKING: high.

## IDENTITY
- Parent commit: cf72dbf69edfc3c8311a02e108bc81252b38ddd9. Expected branch: main.
- Expected parent of HEAD: b9c1ab01911b522bbbde39b6199cb86ab365a9f7.
- Baseline: the actual local selftest inventory at HEAD. Implementation strBuild$ = "cf72dbf". English comments.
- This updated complete card supersedes the earlier unstarted LIGHT-ZONES-1 card. If the earlier card has already been
  started, STOP and report its status; never run two passes.
- Vibe has not independently verified local branch/HEAD/status/AGENTS.md. Before any edit, run and record:
  `git branch --show-current`; `git rev-parse HEAD`; `git rev-parse HEAD^`; `git status --short`; `git log --oneline -3`.
  Read current AGENTS.md, docs/cards/KEY-PROGRESSION-1-CORRECT-5.md and this card. Save this complete card as
  docs/cards/LIGHT-ZONES-1.md and read it back. STOP on identity mismatch or substantive conflict. A stale "Working on"
  line naming completed CORRECT-5 is expected and must be updated to LIGHT-ZONES-1. Preserve every dirty and untracked
  file. No revert, cleanup, reset or checkout is authorized.
- Reported baseline binary: MD5 c9070eb0fd193e14beb4b32326b4d249, strBuild$ = "b9c1ab0". Verify provenance before using
  it for A/B captures. Do not rebuild the parent. Record the actual selftest inventory; CORRECT-5 ran no selftest phase,
  so do not invent a count.

## STEP 0 — riders
1. Preserve CORRECT-5 exactly. Only iron/platinum carry between levels; death/restart keeps them and new game clears them.
   Preserve bronze/silver/gold behavior, --level N/dev-menu grants, SAVE_VERSION 2, old-save behavior and every key/door
   coordinate.
2. CORRECT-5 manual play is pending. Its selftest map/door checks were updated but not run. Do not describe them as tested.
3. Report-only findings, not work here: old saves past sewers05/citadel05 cannot obtain the respective new key; a truncated
   save can load without iron/platinum and without warning.
4. Existing riders remain untouched: full-gate debt, known-red 15e@97, 8g@52 and 15h, ammo-hold, replay-capture commands,
   sound-awakened enemies and the audit-bot detour.
5. Protect tools/replay_test.py, tools/combat_replay_test.py, docs/cards/AMMO-FULLBC-1.md,
   docs/cards/KEY-PROGRESSION-1-CORRECT-1.md, end, fel.png, schleswig.sav and __pycache__, plus every other pre-existing
   dirty or untracked path. Back up schleswig.sav to a unique /tmp path before any game run and never stage it.
6. Do not edit any .map file, levels.lst or tools/genmaps content. Reuse existing p/w/t emitter cells and current
   ZoneData/MaterialData. If a zone lacks usable emitter cells, STOP and report.
7. Do not change weapons, ammo, enemies, AI, movement, collision, timing, saves, HUD behavior or unrelated systems.
   Gameplay-driven throwable, weapon, explosion and transient lights remain unchanged.
8. OUT OF SCOPE: hidden one-time iron/platinum bonus pickups, weapons behind locked vaults, boss-room entrance doors,
   boss-exit locking and period/map-specific exit graphics. Do not implement them here.
9. Schleswig/QB64-PE rules only. Do not import Wizard-FPS/Godot rules, assets, maps, timing or defects.

## TARGET TABLE — constraints and captain-delegated numeric values
Before the first code edit, measure ProfileData and references, then replace every MEASURE/PROPOSE field with exact values.
Once written, those values are locked for this pass. Use per-zone A/B evidence, never a guessed global multiplier. Later
necessary changes are a STOP/deviation, not a silent redesign.

| Zone / maps | Static emitter requirement | Outcome | Default A/B map |
|---|---|---|---|
| FOREST 1-5 | Every campfire graphic, placement, color, radius and flicker exactly at baseline. Moonlight/windows keep their grammar. | Darker ambient; campfires pixel-equivalent in matched captures. | forest01 |
| SEWERS 6-10 | Kind 1 IRON BRACKET TORCH on the wall. No logs, embers or campfire silhouette. | Darker; wet setts, brick arches, pickups and windups readable. | sewers01 |
| LABYRINTH 11-15 | Kind 2 IRON BASKET CRESSET on the wall. No campfire. | True-black identity, readable local pools, fair telegraphs. | labyrinth01 |
| CITADEL 16-20 | Kind 3 WARM WALL LANTERN (peaked roof). No campfire. | Darker; stone, banners, doors and windups readable. | citadel01 |
| HATTERY 21 | Kind 4 OIL LANTERN hanging on a chain from the ceiling. No campfire. | Darker warm pools; planks, beams and hats readable. | hattery01 |
| LABS 22-26 | Kind 5 GREEN ALCHEMICAL BRAZIER on a metal tripod. No logs/campfire. | Darker with green local light; panels, tiles, pickups and telegraphs readable. | labs01 |
| TOWER 27 | Kind 6 CANDLE STAND; kind 7 STAR-LIT WINDOW in the wall faces of zone O (observatory). No campfire. | Darker cold ambient with warm candle accents; stone, boards and telegraphs readable. | tower01 |

A default A/B map may be substituted within its zone before the first build only if it lacks usable emitter cells. Record
the substitution. Every zone pair, including FOREST, must have lower mean world luminance in the matched after capture,
subject to André's final readability review.

### LOCKED VALUES (written before the first code edit; before -> after)
| Zone | Ambient | Hard floor | Ceiling | Fog | Emitter light RGB, radius |
|---|---|---|---|---|---|
| FOREST | 116,132,180 -> 92,106,148 | 0.45 -> 0.36 | 56,68,100 -> 42,52,80 | 158,172,220 -> 118,130,172 | p 255,140,40 r3, w 255,190,90 r3: UNCHANGED |
| SEWERS | 40,48,44 -> 30,37,34 | 0.24 -> 0.18 | 20,26,24 -> 14,19,18 | 72,88,80 -> 52,66,60 | t 255,150,50 -> 235,132,44 r4 |
| LABYRINTH | 16,18,22 -> 13,15,19 | 0.10 -> 0.08 | 8,10,12 -> 5,6,8 | 32,36,44 -> 24,27,34 | t 255,150,50 -> 240,140,46 r4 |
| CITADEL | 88,76,60 -> 64,56,46 | 0.30 -> 0.22 | 40,36,30 -> 28,25,21 | 150,132,100 -> 108,95,72 | t 255,150,50 -> 240,146,56 r4 |
| HATTERY | 96,80,56 -> 70,58,42 | 0.32 -> 0.24 | 44,38,28 -> 32,27,20 | 160,136,96 -> 116,98,70 | t 255,150,50 -> 235,148,58 r4 |
| LABS | 64,72,64 -> 44,52,46 | 0.28 -> 0.20 | 30,34,32 -> 20,24,22 | 110,124,110 -> 78,92,80 | t 255,150,50 -> 90,190,110 r4 |
| TOWER | 60,66,92 -> 42,47,68 | 0.30 -> 0.21 | 24,28,44 -> 16,19,32 | 120,130,170 -> 84,92,124 | t 255,150,50 -> candle 235,150,66 r4; star window 140,158,205 r4, steady |

- Radii p 3, w 3, t 4, flicker 15% at 7 Hz and the material base colors are unchanged in every zone.
- No campaign map outside FOREST has 'p' or 'w'. For other maps (arena, test maps): LABS 'p' = kind 5; CITADEL, SEWERS,
  LABYRINTH, HATTERY 'p' = kind 8, the tripod brazier with a warm flame (240,146,56); every 'w' outside FOREST and TOWER 'p'
  = kind 6, the candle stand (235,150,66; 'w' steady). None is a campfire.
- Default A/B maps: no zone lacks emitter cells, so no substitution for missing cells.

### PROBE 1 — emitter cells and dispatch at the parent
| Maps 01-05 | p | w | t |
|---|---|---|---|
| forest | 6/7/8/8/10 | 0 | 0 |
| sewers | 0 | 0 | 14/16/15/19/20 |
| labyrinth | 0 | 0 | 17/18/19/17/19 |
| citadel | 0 | 0 | 19/18/18/19/19 |
| hattery01 | 0 | 0 | 20 |
| labs | 0 | 0 | 25/24/27/28/27 |
| tower01 | 0 | 0 | 24, of them 4 in zone O: (31,27) (27,28) (26,35) (35,35) |

Parent dispatch: BuildLightmap picks RGB and radius by map char (LABS 'p' and TOWER 'w' had their own colors);
ProjectCampfires turns EVERY light into billboard kind 8; `Case 8` calls DrawCampfire. So all seven zones showed log
campfires. Zone letters: F K R H V forest, S G sewers, L labyrinth, C B citadel, A D hattery, P T labs, U O tower.

## GRAMMAR
- Brutal woodcut procedural graphics only, no external image assets.
- Static light remains per-cell, measured from the source cell with existing wall occlusion; do not redesign lightmap or
  sampling architecture. Zone/material data selects the emitter subtype; map characters keep their collision and gameplay
  meanings. A solid t wall cell remains solid; its emitter may be drawn on the wall or adjacent open cell without changing
  collision.
- No static light without a visible source; forest moonlight is the sole source-less ambient exception; tower starlight
  enters visible windows.
- Outside FOREST, static emitters must not reuse campfire logs, ember beds or ground-campfire silhouettes. FOREST campfires
  remain exactly recognizable and positioned as before, even if surrounding ambient becomes darker.
- Darkness never justifies unreadable pickups, doors, enemies or attack telegraphs; revise zone light values, not enemy
  logic or map geometry.
- Do not change shared render inner loops or shared render state. Isolated emitter routines and zone-based dispatch are
  allowed. If shared changes are required, STOP before building and report the scope/gate decision.
- Reuse existing snapshot/_SaveImage and dev/capture paths; no new probe framework or capture infrastructure.

## REFERENCES (local at verified HEAD)
1. docs/GRAPHICS-BRIEF.md sections 1, 2, 5, 7 (current local code wins over copied historical numbers).
2. docs/dumps/PITCH-LINE-1-A_acts.png and PITCH-LINE-1-A-PERF-1_acts.png.
3. docs/dumps/DEV-MENU-LOADOUT_jumps.bmp.
4. docs/dumps/NORMAL-PLAY-1_menu_forest01.png, maps-v2_cabin-inside.bmp, maps-v2_cabin-outside.bmp.
5. docs/dumps/ARSENAL-9-1-R2_world.png and ARSENAL-9-1-R2_action.png.
If a required local reference is missing, mark it UNVERIFIED and STOP before implementation; do not substitute another
game's art direction.

## PROBES
1. Before editing, dump current ProfileData, ZoneData/MaterialData and static emitter dispatch. Record current values and
   p/w/t cells per zone. STOP if the target table cannot be made exact.
2. Before building, verify that the preserved baseline binary and existing snapshot tooling can produce matched views.
   Otherwise mark A/B UNVERIFIED and STOP; do not rebuild the parent or write new tooling.
3. Validator must report OK on all 27 maps. The diff against cf72dbf for maps, levels.lst and tools/genmaps must be empty.
   Any such diff is FAIL.
4. Static audit must show no non-FOREST static campfire path and no change to FOREST campfire
   placement/graphics/color/radius/flicker values.
5. Produce matched before/after captures from identical map, player cell, camera angle and animation frame. FAIL any zone
   with equal/higher after world luminance, no visible static emitter, or changed FOREST campfires.
6. Include existing attack-windup views where already available. Do not spawn/move/alter enemies for probes. Unreadable
   windups are FAIL; missing coverage is UNVERIFIED, not PASS.
7. Quick smoke must load one map per zone and complete a short existing bot/run path without a new crash or dialog. Capture
   runs may satisfy it.

## DONE-CRITERIA
- Every target row implemented with exact before/after values reported; every zone measurably darker in matched captures.
- No non-FOREST static campfire remains; FOREST campfires preserved.
- Visible emitters, pickups, doors, materials and covered telegraphs remain readable in the delivered captures.
- Build, validator and quick smoke reported honestly; map/generator diff empty.
- Final A/B images and a captain manual-review list delivered. André's final visual approval remains pending and is never
  claimed.

## GATE
SMOKE GATE + TARGETED A/B VISUAL CAPTURES, because the intended diff is limited to per-zone ProfileData, isolated emitter
routines and zone-based dispatch, with no map, AI, movement, timing, collision or shared inner-loop change. At most ONE
canonical build, exit 0, plus validator OK 27/27, quick smoke and at most two existing-tool capture runs: preserved baseline
and new binary. No full selftest, replay suites, new probe infrastructure or retry loops. If shared render inner loops/shared
state, map edits or another large system must change, STOP before build. Do not silently upgrade or downgrade.

## WORK CONTRACT
- NO mid-pass messages. Work from this card only until the report is done. Problems outside the card go under DEVIATIONS; do
  not improvise fixes.
- STATUS RULE: when the captain asks for status, answer with status FIRST (exact command, process state, last output line),
  THEN continue.
- AMBIGUITY RULE: if ANYTHING in this card is ambiguous, ask BEFORE starting. Never improvise.

## REPORT
Preflight branch/HEAD/parent/status/log, source-conflict check, actual selftest inventory, exact before/after target table,
files changed, empty map/generator diff evidence, build command/exit/MD5/strBuild$, validator, smoke, capture
paths/luminance, every probe as PASS/FAIL/UNVERIFIED, gate level/reason, deviations/skipped work, protected-file
verification, commit hash, pushed yes/no and remote proof.

## COMMIT + PUSH — André's standing instruction for this and future passes
Every implementation pass ends with ONE selective local commit, including WIP/red/incomplete work, marked honestly. A
preflight STOP before any edit remains uncommitted. Never stage protected or unrelated dirty files. After the commit, push
main once: `git push origin main`. Then verify: `git ls-remote origin refs/heads/main`. Report local HEAD, remote HEAD and
every published commit. Expected existing ancestors include b9c1ab01911b522bbbde39b6199cb86ab365a9f7 and
cf72dbf69edfc3c8311a02e108bc81252b38ddd9 plus the new pass commit. If no commit was created, do not push. No force push,
tags, other branches, pull or rebase. End with a short manual visual-review list for André and STOP after the report.

---

# RESULTS
Gate: SMOKE GATE + TARGETED A/B CAPTURES. GREEN for what it covers; the star window and attack windups are UNVERIFIED.
- Preflight: main, HEAD cf72dbf, parent b9c1ab0: all as expected. No conflict, no earlier LIGHT-ZONES-1 card.
- Selftest inventory (static count, not run): 152 phase numbers, 287 distinct PASS labels. Run here: phases 131 and 152 only.
- Build: `qb64pe -c Schleswig.bas -o schleswig -x`, one build, exit 0, MD5 71537067472baf10b372a3d7b2bac70c, strBuild$ cf72dbf.
- Validator: VALIDATOR OK. `git diff cf72dbf -- maps tools/genmaps` is empty.

| View (map) | Mean world luminance, before -> after |
|---|---|
| forest-moonlight / forest-fire-pool (forest01) | 69.0 -> 51.3 / 76.5 -> 59.4 |
| sewers-torch (sewers01) | 32.3 -> 23.9 |
| labyrinth-torch (labyrinth01) | 52.0 -> 46.8 |
| exit / bear (citadel01) | 46.2 -> 33.8 / 65.4 -> 53.3 |
| hattery-torch (hattery01) | 81.3 -> 69.4 |
| labs-torch (labs01) | 42.4 -> 31.2 |
| tower-torch (tower01) | 42.2 -> 31.6 |
| rat-king, lost-captain, hatter, specimen, tycho | 54.3 -> 45.1, 28.7 -> 25.1, 72.2 -> 60.3, 92.2 -> 83.6, 59.0 -> 48.7 |
| wolf, cabin-inside | 80.2 -> 63.8, 62.7 -> 47.8 |

(HUD, minimap and weapon masked out. Same map, cell, angle and frame; the minimaps are pixel-equal in all 16 pairs.)

| Probe | Result |
|---|---|
| 1 data and emitter cells | PASS |
| 2 baseline binary and capture tooling | PASS |
| 3 validator, empty map diff | PASS |
| 4 static audit: DrawCampfire has one call site, reached only with kind 0 = FOREST | PASS |
| 5 matched captures, all darker; campfire pixels identical in 4 forest views | PASS |
| 5 star-lit window of tower zone O | UNVERIFIED: in no existing view, and both capture runs are used |
| 6 attack windups | UNVERIFIED: no existing capture |
| 7 smoke: phase 152, bot through forest05 sewers05 labyrinth05 citadel05 hattery01 labs05 tower01 | PASS |

Evidence (left before, right after): docs/dumps/LIGHT-ZONES-1_zones_before-after.png (one row per zone, FOREST to TOWER) and
LIGHT-ZONES-1_creatures_before-after.png.

## DEVIATIONS
1. The ceiling colors of ProfileData were never drawn: each ceiling material holds its own finished color. To make the locked
   ceiling values real, DimCeilings scales the ceiling materials once at start, per act. MaterialData and the render loops
   are unchanged.
2. The capture copies used their own levels.lst (labyrinth01, labs01, citadel01 in place of 02, 03 and forest02), so that the
   existing capture phase shows the default A/B maps. The repo's levels.lst is untouched.
3. Selftest pins were moved to the new values but not run. The forest01 lightmap hash was computed offline with a copy of the
   algorithm that also reproduces the old pin.
4. The smoke bot walks in the selftest, not at normal play speed.
Final visual approval rests with Andre.
