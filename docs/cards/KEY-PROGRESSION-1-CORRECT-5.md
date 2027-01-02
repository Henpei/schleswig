# KEY-PROGRESSION-1-CORRECT-5: earlier global keys with two vaults each

AGENT: Claude - LOGIK. Parent b9c1ab01911b522bbbde39b6199cb86ab365a9f7. strBuild$ = "b9c1ab0".

## CONTRACT (summary of the captain's card)
- Lock the 14 vault door cells again that KEY-PROGRESSION-1 opened on six maps.
- Iron key (door 4) on sewers05, opens one optional vault on labyrinth05 and one on citadel05.
- Platinum key (door 5) on citadel05 after gold, opens one optional vault on labs05 and one on tower01.
- Keys are not consumed. Required gates, key order, pickups, spawns, lights, materials unchanged.
- Light gate only: canonical build, validator, map-diff scope check. No selftest phase, no replay suite.
- Andre's ruling before the start: only iron and platinum are carried across levels; bronze, silver and gold are
  cleared at every level start as before, so every required gate still needs the key of its own map.

## RESULT: light gate GREEN
- Generator: `python3 -B tools/genmaps/generate.py maps`, Python 3.14.10. Its first run gave exactly the 14 cells.
  The "Python drift" of CORRECT-1 does not exist: a single-map run skips the overlap rule of the act.
- Validator: OK, 27 maps. New: check_carried (one pickup, two vaults, both on later maps).
- Build: one canonical build, exit 0, binary MD5 c9070eb0fd193e14beb4b32326b4d249.

| new thing | map | cells (x,y from 0) | contents |
|---|---|---|---|
| iron key j | sewers05 | (43,24), path step 111, behind the bronze gate | |
| iron vault 4 | labyrinth05 | doors (25,41) (25,42), room x 26-29, y 40-44 | M (29,40), q (29,42), i (29,44) |
| iron vault 4 | citadel05 | doors (30,35) (31,35), room x 29-32, y 36-39 | B (29,39), i (31,39), M (32,39) |
| platinum key a | citadel05 | (8,12), path step 96, behind the gold gate | |
| platinum vault 5 | labs05 | doors (37,33) (38,33), room x 36-40, y 34-37 | M (36,37), z (38,37), u (40,37) |
| platinum vault 5 | tower01 | doors (30,7) (30,8), room x 31-34, y 6-10 | M (34,6), z (34,8), v (34,10) |

- RGB: iron 96,96,96; platinum 228,238,248 (the door tint is the same color).
- Map diff against b9c1ab0: 100 cells on 7 maps = 14 restored doors + 84 vault cells (all from '#') + 2 keys (from '.').
  Material lines and the other 20 maps are identical.
- Save: SAVE_VERSION stays 2. One more line at the end (1 iron + 2 platinum). Older version 2 files load without the keys.
  Older builds refuse the new files loudly.

## DEVIATIONS AND OPEN POINTS
- The dev loadout (`--level N`, dev menu) grants the carried keys of the earlier maps, so the vaults can be tried directly.
- Selftest pins follow the maps (MapTable, map whitelists, door chars, ExitProbe), and phase 151 now tells a gate from a vault
  door of the same char. None of this was run; it has only been compiled.
- A save from before this pass that is already past sewers05 cannot get the iron key, and past citadel05 not the platinum key.
- A new save cut off exactly before its last line looks like an old one and loads without the carried keys.
- Riders of the earlier cards, full-gate debt, known-red phases and the ammo hold are untouched.

## MANUAL TEST (back up schleswig.sav first)
1. `./schleswig --level 10`: the gray iron key lies beside the path after the bronze gate. HUD: KEYS: B I.
2. Go on to level 15: the iron key is still in the HUD and opens the gray door; bronze is gone.
3. `./schleswig --level 20`: the iron vault; the near-white platinum key after the gold gate.
4. `./schleswig --level 26` and `--level 27`: the near-white doors open with E.
5. Save at a level clear, quit, CONTINUE: the carried keys are still there.
