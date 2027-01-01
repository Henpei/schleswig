# PASS FEEL-GRAPHICS-1: CALM WOLF IRIS, RAT EYES AND WOLF CORPSE

AGENT / TYPE: VIBE CLI - GRAFIK ( executed by Mistral Vibe )
THINKING: medium
EXPECTED HEAD: c3b8a86872e2185e223d3df669e2d35c59efe98d
EXPECTED PARENT: 52037fa7405937c733df75f79dcf8a03514912b2
CARD FILE: docs/cards/FEEL-GRAPHICS-1.md

## IDENTITY (verified at pass start)

- Branch: main. HEAD: c3b8a86872e2185e223d3df669e2d35c59efe98d (WALK-1-CORRECT-1),
  parent 52037fa7405937c733df75f79dcf8a03514912b2 — exact match with the card.
- Tracked tree clean; only the four protected untracked files present.
- Repo binary MD5 1953f209bab4fd154010af56b8839901 = the card's beforeview
  provenance — the pre-pass binary is trustworthy for before-views.
- strBuild$ set to "c3b8a86" (Schleswig.bas is modified by this pass).

## PROTECTED FILES (MD5 before -> after, verified unchanged)

- schleswig.sav: 6c650d6c72e30894007c4942b2c85d9b
- end: 4a46a8303c68ba0e2a73df6444c1b02f
- fel.png: 484cfb83de222ac560e409b1a6ee061c
- docs/cards/AMMO-FULLBC-1.md: c858e382b387f6f77f31355d49089907

## RIDERS (standing)

- All WALK-1-CORRECT-1 behavior preserved (walkBoost 1.3, walk ~1.2168 cells/s,
  strafe 0.6, stamSprintMult 1.1538462, sprint ~1.404 cells/s, stamina, dodge,
  phase 134 + chain). No movement/collision/dt/AI/maps/weapons/stamina/saves/
  audio/test-runner changes in this pass.
- WOLF-AGGRO-1 remains historically RED against its gate contract; real-play
  acceptance and finding F1 remain MANUAL/PENDING. Not claimed approved.
- Parked WALK findings NOT fixed here: replay_test.py stale sprint==1.5
  assertion; phase-116 render hook / relative docs/dumps path; ~30% more
  footsteps; full-gate and replay debt.
- Phase 133 is filter-only (zero implementation evidence by itself); sentinel
  170 is a filter ceiling (zero evidence). Phase 141 is the new real evidence
  phase of this pass (filter-only like 133; the main chain 140->12 is untouched).
- Ammo hold active; no ammo work. No EXIT tests, no known-red phases
  (15e@97, 8g@52, 15h pin), no full selftest, no replay suites.
- Wayland disabled; all game execution through tools/run_isolated.py private
  X11/Xvfb only. No inherited captain display, no raw nohup, no nested
  compositor, no broad pkill (exact PIDs only).

## CARD TARGETS

1. Calm wolf iris dimmed SLIGHTLY, wolf-only. Preserve dark pupil, positions/
   count, wolf eye size, aggro red, aggro logic, readability.
2. Rat eyes MODESTLY smaller, readable, not invisible single-pixel dots.
   Preserve positions/count, aggro red + state logic. Wolf eye size and forest
   patrol eyes unchanged.
3. Redesign the dead-wolf corpse sprite (currently a vertical squash of the
   standing sprite = "wrung-out rag") into a collapsed pose, living wolf as
   anatomical reference, existing procedural pixel-art style. Preserve corpse
   footprint/collision, lifetime/gameplay, blood pool, render destination, all
   AI/combat. No external assets; living wolf sprite unchanged.
4. Everything else unchanged.

## CHOSEN VALUES (decided from source + committed before-dumps, BEFORE building)

### 1. Calm wolf iris (wolf-only)

- Old: shared calm iris spEyeCalm& = _RGB32(170, 164, 140) (bone), used by all
  creatures in the creature-eye render branch.
- New: wolf-only spEyeCalmWolf& = _RGB32(143, 137, 115) — ~16% dimmer, still
  clearly lighter than the wolf fur spWolfFur& = (96, 86, 74), so the iris
  never becomes a black hole. Dark pupil (spEyeDark& = (20,20,30)), eye
  positions (72,12)/(77,12), count 2, wolf eye size (EnemyEyePx% unchanged for
  ET_WOLF) and aggro red (255,60,60) all unchanged.
- Render: the calm branch at the creature-eye draw site becomes a multi-line
  IF (single-line-IF trap avoided): et2 = ET_WOLF -> spEyeCalmWolf&, else the
  shared spEyeCalm&. All other creatures keep the shared bone iris.
- Selftest 133's iris-count hook updated to count BOTH calm colors, otherwise
  133 would fail on the wolf scene (its iris assertion is color-agnostic).

### 2. Rat eyes (ET_RAT only, in EnemyEyePx%)

- Old: aggro 3 sprite texels (min 3 px), calm 2 texels (min 2 px) — the shared
  formula, with the 70%-of-spacing cap (rat eye spacing 4 texels).
- New (ET_RAT branch only): aggro 2 texels (floor kept at 3 px — the EYE-SIZE-2
  aggro contract that phase 27 asserts at every desktop height; RH is the
  desktop height, so a 2 px floor could break phase 27 on small desktops),
  calm 1 texel (min 2 px). Expected effect (tx! = sprite px per texel, at the
  runner's 1600x900): near (3 cells) aggro 8->6 px, calm 6->3 px; mid (6 cells)
  aggro 4->3 px, calm 3->2 px; far (10 cells) floor/cap-bound, ~unchanged.
  Never below the standing floors, never a single-pixel dot; positions (56/60),
  count 2, aggro red and state logic unchanged. Wolf, bear, patrol and all
  other types keep the old formula. New <= old is mathematically guaranteed
  (same cap, same floors, smaller texel factor), so phase 27 stays green
  exactly where the old code was green.
- The phase-141 probe logs old-formula vs new side per distance/state and
  hard-asserts new <= old (mathematically guaranteed) plus render==register
  pixel counts.

### 3. Wolf corpse (new Sub DrawWolfCorpse, ET_WOLF frames 2/3 only)

- Old: frames 2/3 = the standing frame-0 sprite vertically squashed (55% /
  30% height) + blood pool. Reads as a wrung-out rag (see committed before-dump
  docs/dumps/NORMAL-PLAY-1_corpse_blood.png).
- New: DrawWolfCorpse(lift!) paints a collapsed body in the same 96x64 buffer,
  ground row 63, nose toward +x (same orientation as the living wolf, so the
  billboard projection, footprint and collision are unchanged):
  - lift! = 0 -> frame 3 (fully down); lift! = 10 -> frame 2 (mid-fall, body
    raised 10 px, legs still reaching the ground row).
  - Limp tail trailing behind on the ground (x 2-24, rows ~58-63).
  - Far legs tucked under the body in spWolfDark&.
  - Low torso slab Line(22,48-lift)-(58,61-lift) spWolfFur& + haunch
    SpEll(30,54-lift,12,7) + chest SpEll(52,53-lift,13,8); dark saddle rows
    47-48; light underside stripe spWolfBelly&.
  - Near front legs folded forward along the ground toward +x with dark paws
    (reaching x ~80, row 63).
  - Neck SpLimb down-forward, low head SpEll(73,58-lift*0.5,7,5), snout
    SpLimb to (87,62) in the living wolf's light snout color, belly jaw,
    dark nose at (86-88, 60-62).
  - Ears laid back along the neck; closed-eye slit Line(71,56)-(75,56) in
    spEyeDark&.
  - Topmost pixel row 47 (frame 3) / 37 (frame 2) vs the living wolf's row 0 —
    a low collapsed silhouette, not a standing squash.
  - The blood pool Line is drawn after the body, byte-identical to every other
    type (rows 60-63, x 26-70, spBlood&) — blood behavior/appearance unchanged.
- All other enemy types keep the existing squash path untouched.
- Anti-squash assertions in phase 141 (the old squash has ZERO pixels in both
  regions, the new corpse has pixels in both): front-ground region
  (x >= 74, y >= 56: snout/nose/paw) and tail-ground region (x <= 12, y >= 60);
  plus top3 >= 40, top2 < top3 (fall anim), exact spBlood& pixel count in the
  buffer, corpN = 2, and red-dominant pixels > 5 in the rendered corpse rect
  (same test phase 104 uses).

### 4. New evidence phase 141 (filter-only, like 133; main chain untouched)

- Scenes (own DATA label FeelSceneData): wolf (forest01, ET_WOLF), forest-patrol
  (forest01, ET_PATROL — unchanged control), rat (sewers01, ET_RAT).
- Same machinery as 133: SceneFind mode 7 long view, enemy placed at 3/6/10
  cells, enState held calm/aggro by a dedicated hook, render hook counts
  spEyeAlertRed& / spEyeCalmWolf& / spEyeCalm& pixels in the visible sprite rect
  and copies the view center into a contact sheet.
- Assertions: wolf calm -> wolfIris == 2*(w^2-p^2) AND sharedIris == 0 (proves
  the wolf-only color); wolf aggro -> red == 2*w^2 (unchanged); rat calm/aggro
  -> counts match the NEW EnemyEyePx% register (shared iris, no wolf color);
  patrol calm/aggro -> counts match the OLD register (unchanged control);
  calm scenes have zero red; old-formula vs new side logged per distance.
- Corpse section (testFlag=3): forest01 mode-7 view, two wolf corpses added via
  AddCorpse at 3 and 7 cells ahead with corpT0! backdated (frame 3), buffer
  assertions above + rendered-corpse-rect blood scan + center-crop dump.
- Dumps: docs/dumps/FEEL-GRAPHICS-1_wolf.bmp, _forest-patrol.bmp, _rat.bmp,
  _corpse.bmp (written by the selftest into the runner workdir's docs/dumps/
  and copied into the repo only as intended evidence).
- Chain: 141 -> 12 (terminal). Nothing chains INTO 141; the main chain
  132->134->135->...->140->12 is byte-untouched.

## BEFORE-EVIDENCE (reviewed, trustworthy)

- docs/dumps/EYE-SIZE-2_wolf.png — calm bone iris (bright) vs aggro red, 3/6/10
  cells. Committed, from the real render path.
- docs/dumps/EYE-SIZE-2_rat.png — large pale eye blocks on the small rat head.
- docs/dumps/NORMAL-PLAY-1_corpse_blood.png — the "wrung-out rag" corpse:
  a flat dark smear with a blood line, real normal-play path.
- /tmp/walk1c1/before_frames/f05.png — living wolf in the real normal-play
  path (private X11 replay capture, pre-pass binary MD5 1953f209...).
- The pre-pass replay run on /tmp/forest99.map also confirmed: wolf B axe-killed
  at melee range (corpse directly under the player, not visible in f01-f04) —
  the after-capture script therefore backs up after the kill to frame the corpse.

## GATE

TARGETED VISUAL SMOKE. At most ONE canonical build:
  env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x
No full selftest, no replay suites, no ammo/EXIT/known-red phases. No retry
loops; failures reported WIP/red honestly.

## RESULTS (final)

### Build and validator

- ONE canonical build (background process, display vars unset):
  `env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x`
  exit 0, "Output:" line confirmed. Invocation count: 1. Binary MD5:
  **1333a04896e3b661fe0d0f0ab28d8049** (19,313,152 bytes). Pre-pass binary
  preserved at /tmp/walk1c1/walkbin/schleswig (MD5 1953f209bab4fd154010af56b8839901).
- Validator: `python3 -B tools/genmaps/validate.py` -> **VALIDATOR OK** (27 maps).

### Targeted selftest (all through tools/run_isolated.py private X11/Xvfb, save-free workdir)

Two isolated invocations (replay/selftest share /tmp files, so strictly sequential):

- **Run A** `--phases 26,27,99,105,133,141,170` -> **SELFTEST OK**. PASS lines:
  6e-s1..s7, 6e-a..6e-e (phase 26 in full), 6f-a, 6f-b (all 18 types incl the
  rat with the new sizing), 6f-c, 15g-forest-sprite-shade (99),
  16e-wolf-eye-dots (105), 22a-eye-size (133, with the updated both-colors iris
  hook), 24b-wolf-corpse (141 corpse section).
- **Run B** `--phases 101,102,103,104,170` -> **SELFTEST OK**.
  16a-pack-yip, 16b-bear-windup, 16c-patrol-fire-gate, **16d-corpse PASS with
  the new collapsed wolf corpse** (blood px rendered, fall frame->3, z-order,
  FOREST shading, 60 s persist, cap).

### Phase 141 measurements (run A log)

- Wolf calm: wolfIris = 64/16/8 px at 3/6/10 cells with **sharedIris = 0**
  (wolf-only color proven); counts match 2*(w^2-p^2) exactly. Wolf aggro:
  red = 200/50/18 = 2*w^2, side == oldSide at every distance (unchanged).
- Rat calm: side 4/2/2 px vs old 7/4/2; sharedIris 30/8/8 = 2*(w^2-p^2),
  wolfIris = 0. Rat aggro: side 7/4/3 vs old 10/5/3; red = 2*w^2. Never below
  the floors; new <= old everywhere.
- Forest-patrol control: side == oldSide at all six setups, sharedIris matches
  the old formula, wolfIris = 0 — unchanged.
- Corpse buffer assertions (24b PASS): top row 45 (down) / 35 (mid-fall),
  front-ground px 92, tail-ground px 30, blood buffer px 180 (exact pool),
  corpN = 2, on-screen corpse-rect red-dominant px 3682.

### Filter-composition incidents (pre-existing neighbour dependencies, NOT regressions)

1. First attempt `--phases 27,99,104,105,133,141,170` aborted at 6f-c
   (ballN=0): phase 27's 6f-c fixture never sets prZ(0); the ball only projects
   into the midY+-40 scan band when a preceding phase left prZ(0)~0.5. AGENTS.md
   lists 27 as neighbour-dependent; the identical FAIL signature exists in the
   historical /tmp/verify_batch4.log, and 6f-c PASSes when 26 precedes 27
   (/tmp/st_old_targeted.log). None of the involved lines are in this pass's diff.
2. Second attempt (adding 26,101,102,103) aborted at 16d-corpse with corpN=3:
   phase 104's fixture does not reset corpN; phase 26's kill probes leave 2
   corpses and only SpawnEnemies/StartRun/LoadLevel reset the register
   (Schleswig.bas line ~5644). Historical proof of the correct composition:
   /tmp/gate2-filter-101-132.log (SELFTEST OK, filter 101..132, no phase 26).
   Resolved by splitting into runs A and B above — no game code changed.

### Normal-play evidence (real presentation path, private X11 replay captures)

- docs/dumps/FEEL-GRAPHICS-1_normal-wolf-aggro.png — charging wolf, bright red
  aggro eyes unchanged, full body visible (forest99.map scenario).
- docs/dumps/FEEL-GRAPHICS-1_normal-corpse.png — after the axe kill the player
  backed up; the collapsed corpse + dark red blood pool lie on the floor ahead
  (telemetry: wolf B killed at melee, player retreated to y 38.3, corpse ~3.6
  cells ahead). Compare the before-dump docs/dumps/NORMAL-PLAY-1_corpse_blood.png.
- docs/dumps/FEEL-GRAPHICS-1_normal-rat.png — rat at melee range in the SEWERS
  profile with two clearly readable red aggro eye dots (sewers99.map scenario;
  the idle player was eventually killed by the rat, REPLAY DIED auto-exit).
- Selftest-path sheets: FEEL-GRAPHICS-1_wolf.png, _rat.png, _forest-patrol.png,
  _corpse.png (committed as PNG per the EYE-SIZE-2 precedent; the .bmp originals
  remain in the runner workdir).

### Open deviation (captain decision needed)

Phase 141 accumulates c141bad$ from its eye-scene assertions but never checks it
at the scene->corpse transition (the END branch goes straight to the corpse
fixture), so a violated eye assertion would be logged but not fail the phase.
All counts were manually verified green against the expected formulas in the
run A log (the accumulator would be empty), and phase 133's own checked
assertions independently passed with the new wolf iris color. The fix is one
line (check c141bad$ before entering the corpse section) plus a rebuild — not
done here because the card's one-canonical-build limit was already spent and
the work contract forbids improvising beyond the card. Recommend a
captain-ordered follow-up pass.

### Manual captain follow-up (feel/visual approval rests with André)

1. Calm wolf iris: start CAMPAIGN forest01, approach a calm wolf (beyond 6
   cells) and compare the iris brightness against the old bright bone (before:
   docs/dumps/EYE-SIZE-2_wolf.png top row; after: FEEL-GRAPHICS-1_wolf.png top
   row). It must stay visible against the fur, not read as a black hole.
2. Aggro wolf: let a wolf detect you — the eyes must be the unchanged solid red.
3. Rat eyes: sewers01 — rats must read as smaller but still visible eyes at
   near and normal combat distance, red when aggro.
4. Wolf corpse: kill a wolf with the axe, step back 3-4 cells and look at the
   body — it must read as a collapsed dead wolf with the blood pool, not a
   flattened rag (before: NORMAL-PLAY-1_corpse_blood.png; after:
   FEEL-GRAPHICS-1_normal-corpse.png).
5. Forest patrol eyes: unchanged (control sheet FEEL-GRAPHICS-1_forest-patrol.png).

### Hygiene

- Protected files MD5 before == after (schleswig.sav 6c650d6c72e30894007c4942b2c85d9b,
  end 4a46a8303c68ba0e2a73df6444c1b02f, fel.png 484cfb83de222ac560e409b1a6ee061c,
  docs/cards/AMMO-FULLBC-1.md c858e382b387f6f77f31355d49089907) — re-verified
  before the commit.
- All game execution through tools/run_isolated.py private X11; every game
  process terminated by exact PID from the runner log; runner cleanup verified
  (no Xvfb, no /tmp/schleswig-iso-* runtime dirs, no game processes remain).
- Full selftest, replay suites, ammo, EXIT and known-red phases NOT run (card
  forbids); full-gate debt remains open. Wayland not executed.
