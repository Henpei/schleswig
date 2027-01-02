# SCHLESWIG — AGENT CONVENTIONS (AGENTS.md)
Read this FIRST in every session, then follow it.

## Project
QB64-PE raycaster game (Wayland-native). Source:
Schleswig.bas (repo root). Repo: Henpei/schleswig.
Working on: LIGHT-ZONES-1 (card docs/cards/LIGHT-ZONES-1.md) - every indoor act has a light fitting of its own instead
of the campfire, and all seven light profiles are darker. Smoke gate + A/B captures only, NO selftest phase beyond those
and no replay suite: see the last section. strBuild$ = "cf72dbf". UNVERIFIED: the star window (tower zone O) and attack
windups in the darker light, no capture shows them. Final visual approval rests with Andre.
Previous: KEY-PROGRESSION-1-CORRECT-5 (card docs/cards/KEY-PROGRESSION-1-CORRECT-5.md) - IMPLEMENTED, light gate
GREEN (canonical build, validator OK 27 maps, map-diff scope check; NO selftest phase and no replay suite was run,
by the captain's order). The 14 vault doors of CORRECT-1 are locked again; iron and platinum keys are carried
across levels and open two optional vaults each: see the last section. strBuild$ = "b9c1ab0". Final approval rests
with Andre.
Previous: KEY-PROGRESSION-1-CORRECT-1 - its tool edits are part of CORRECT-5. Its blocker ("Python 3.14 drift") was a
wrong conclusion: `generate.py <dir> forest05` skips the overlap rule against the other forest maps and so takes
another seed. The full run `python3 -B tools/genmaps/generate.py maps` reproduces all committed maps here (Python 3.14).
Never judge the generator by a single-map run.
Previous: KEY-PROGRESSION-1 (card docs/cards/KEY-PROGRESSION-1.md) - IMPLEMENTED. TARGETED
gate GREEN (173 PASS / 0 FAIL, validator OK 27 maps); full selftest and replay suites NOT run (card), so the
full-gate debt and the known-red items of ARSENAL-9-1-R2 stay open. Required key gates on seven maps: see the last
section. strBuild$ = "46c2890", binary MD5 c3ad172d7f30d1f4d8a0cbf878b4ca5e. Final approval rests with Andre.
Previous: ARSENAL-9-1-R2 (card docs/cards/ARSENAL-9-1-R2.md) - committed 46c2890, WIP / RED only on
failures the parent has too (15e@97; the sprint 1.5 assertions of replay_test and
combat_replay_test, stale since WALK-1). Nine weapons, unlimited bag, torch / fire pot /
quicksilver pot, skeletons, SAVE_VERSION 2: see the last section of this file. Final visual and
feel approval rests with Andre. strBuild$ = "f5fb566", binary MD5 b7004bff4f72f3cd2a9d86b7424ca17c.
Andre's ruling: GLOBAL-EXIT-1 and both screen streaks are closed, FEEL-GRAPHICS is visually
accepted; older status lines below that say otherwise are history.
Lessons: names are case-blind, so a local "rw" in main scope IS the shared RW (it shrank the whole
picture to one column while every logic test passed: always look at rendered frames). LOSCheck
reads two points in the SAME cell as blocked (left as it is for the AI); blasts and pools use ArsLOS.
An unoptimized build is not faster than the canonical one.
Previous: FEEL-GRAPHICS-2 (card docs/cards/FEEL-GRAPHICS-2.md) - committed as WIP / RED.
Iris and rat eyes verified, unchanged. DrawWolfCorpse repainted, but the corpse still
looks flat on screen: the corpse projection (kch, all species) scales height by 0.35,
so a corpse buffer must be painted about 3x too tall to look right. Judge corpse art on
the rendered sheet, never on the buffer alone. Phase 141 now enforces c141bad$ through
C141Gate (rendered negative control first); its corpse probe does not check on-screen
proportions. Normal-play evidence is missing: x11grab on the runner's Xvfb records only
the cursor; copy /tmp/schleswig_replay.bmp during the run instead. Filter that covers
26 and 104 in one run: put 87 between them (its StartRun clears the corpses).
strBuild$ = "0a52869", binary MD5 041ee9f3bcf8fdbbaa604b5a49bf90b7.
Previous: FEEL-GRAPHICS-1 (card docs/cards/FEEL-GRAPHICS-1.md) - IMPLEMENTED,
TARGETED VISUAL SMOKE gate GREEN (two isolated runner invocations, see card).
(1) Calm wolf iris now wolf-only spEyeCalmWolf& = _RGB32(143,137,115) (was the
shared bone spEyeCalm& 170,164,140; ~16% dimmer, still clearly lighter than the
fur 96,86,74); dark pupil, positions, count, wolf eye size and aggro red
unchanged; all other creatures keep the shared bone iris. Selftest 133's iris
hook counts both calm colors. (2) Rat eyes (ET_RAT branch of EnemyEyePx% only):
aggro 2 texels (floor kept at 3 px - the EYE-SIZE-2 aggro contract phase 27
asserts at every desktop height), calm 1 texel (min 2 px); measured vs old:
calm 7->4->2 px and aggro 10->7->4->3 px at 3/6/10 cells, never below the
floors; positions/count/aggro logic unchanged. (3) Dead wolf corpse repainted
as a collapsed body (new Sub DrawWolfCorpse, ET_WOLF frames 2/3 only; mid-fall
lift 10 / down lift 0; same 96x64 buffer, orientation, footprint and
byte-identical blood pool; all other types keep the old squash). New real
phase 141 (filter-only like 133; main chain 140->12 untouched): wolf/patrol/
rat sheets at 3/6/10 cells x calm/aggro + corpse section with buffer
assertions (top row 45 down / 35 mid-fall, front-ground px 92, tail-ground
px 30, blood buffer px 180). strBuild$ = "c3b8a86". One canonical build exit 0,
binary MD5 1333a04896e3b661fe0d0f0ab28d8049. Validator OK (27 maps). Targeted
runs through tools/run_isolated.py private X11: run A (phases 26,27,99,105,133,
141 + ceiling 170) SELFTEST OK - incl 6f-b all 18 types, 15g, 16e-wolf-eye-dots,
22a-eye-size (133 with the updated hook), 24b-wolf-corpse; run B (phases
101,102,103,104 + 170) SELFTEST OK - 16d-corpse PASS with the new corpse.
Normal-play private-X11 replay captures (real presentation path): charging wolf
with red aggro eyes, the collapsed corpse + blood pool framed after backing up,
and a rat at melee with readable red eyes (docs/dumps/FEEL-GRAPHICS-1_*.png).
Filter-composition lessons (pre-existing, not regressions): phase 27 leans on
26 (6f-c reads leftover prZ(0); AGENTS.md lists 27 as neighbour-dependent) and
phase 104 leans on a corpN-clean state (SpawnEnemies/StartRun reset corpN; phase
26's kill probes leave corpses) - compose filters with the neighbours or run
separate invocations. Open deviation (FIXED in FEEL-GRAPHICS-2): phase 141 accumulates c141bad$ but never
checks it at the scene->corpse transition (enforcement hole; all counts manually
verified green in the run log; one-line fix + rebuild needs a captain-ordered
follow-up pass - the one-build limit was already spent). Full selftest + replay
suites NOT run (card forbids) - full-gate debt remains open. WOLF-AGGRO-1 remains
RED against its gate contract, not an approved baseline; real-play scream/search
MANUAL/PENDING; ammo hold active; 15e@97 known-red; Wayland disabled. Manual
feel-test steps in the card; final visual/feel approval rests with Andre.
History below is unchanged.
NORMAL-PLAY-1 (committed). WOLF-AGGRO-1 COMPLETE (this pass): (1) wolf
yip/scream alert radius etRoarR!(ET_WOLF) 8 -> exactly 10 cells (other species
unchanged); (2) a LETHAL crossbow bolt hit (hitSilent=1) on a wolf now makes the
victim emit its existing death/aggro scream (EnemyRoar) BEFORE deactivation in
EnemyTakeHit — gated to silent-bolt hits on ET_WOLF only, so every other kill
path is unchanged and the enRoared latch prevents double screams; the projectile
itself stays silent (wpSoundR!(WP_CROSSBOW)=0); all 10 direct probe
EnemyTakeHit call sites now set hitSilent=0 explicitly (stale-global hazard);
(3) post-aggro wolf SEARCH: a wolf that arrived at its last-known point
(lostT>2 s, within 0.6 cells) skips the arrival pull (new wolfSearch guard in
Case 1) so the existing prowl (re-target every ~1.5 s, radius 2-3 cells, half
speed) runs ALONE instead of being overpowered by the full-speed pull — Danes
and other species keep the exact old order; sight re-acquisition (pass 1,
edist<6) ends the search automatically; (4) pack SEPARATION: a post-pass-2
relaxation pass (2 iterations, wolf pairs only) pushes overlapping wolves
(<0.5 cells) symmetrically apart to 0.5 cells, per-axis OpenCell-clamped;
wolves never damage packmates (melee targets only the player via edist).
Probe 101 fixture repositioned for radius 10 (observers perpendicular to the
player-spotter axis so patrol drift cannot cause sight-wake); probe 107
rewritten honestly (0.3.0-d silence ruling refined: projectile + non-lethal
hits stay silent, the lethal hit screams once and wakes the pack). New selftest
phases 135-140 (23a-23f) chained 132 -> 135 -> ... -> 140 -> STRestore -> 12:
23a lethal-bolt scream (9-cell observer woken hunting the scream origin,
11-cell calm), 23b non-lethal bolt silent + musket yip preserved, 23c
blunderbuss kill no double scream, 23d post-aggro search (3 wolves move
2.7/2.1/1.7 cells over 6 s, min pairwise 0.49), 23e search re-detection
(dist 4.43->2.7 chase resumed), 23f convergence separation (min pairwise 0.49).
GATE: build exit 0 (TWO builds — deviation documented in the card: build 2 was
a probe-fixture-only correction after build 1 proved all game code green;
binary MD5 6603e90931d0bf94153e176b9528634c, strBuild$="690ab47"), validator
OK 27 maps, targeted filter 26,27,99,101,105,107,135-140 = ALL PASS (27 needs
neighbor 26 filtered in — documented prZ scan-window dependency), full
selftest once = 275 PASS then known-red 15e@97 FAIL byte-identical to baseline
(ceil=0xFF17120E; 8g@52 passed this run; phases 98+ not reached, same as
baseline), all five replay suites OK (sequential, save-free, through the
runner). Real normal-campaign captures on the new build
(docs/dumps/WOLF-AGGRO-1_*.png): wolf body + red aggro eyes + crossbow HUD in
real play; the real-play crossbow kill / victim-scream pack alert could not be
driven blind within bounded effort (roaming wolves) — marked MANUAL/PENDING
for the captain; deterministic proof is probes 135/107. schleswig.sav and all
protected files byte-identical. Full-gate debt (phases 98+ in one ordered run),
known-red 15e@97/15h and final visual/feel approval remain with the captain.
EYE-SIZE-2 (8f018c0, card docs/cards/EYE-SIZE-2.md); TEST-ISOLATION-1-CORRECT-2 (card docs/cards/TEST-ISOLATION-1-CORRECT-2.md),
parent 262886a = TEST-ISOLATION-1-CORRECT-1 (committed). CORRECT-2 COMPLETE (this
pass): (A) the Wayland bypass is REMOVED — the CORRECT-1 opt-in flag
(--allow-wayland-unverified) and the entire kwin_wayland implementation were
deleted from tools/run_isolated.py; --backend wayland is now ALWAYS refused
before any preflight/display start, start_private_wayland() refuses too
(defense in depth), and no CLI, environment or configuration path can authorize
unverified wayland execution (statically verified: the runner reads no
authorization env var or config file). Future wayland enablement requires a NEW
captain-approved card containing static proof of headless and input isolation —
not a runtime override. (B) runner identity hardened from an existence-only
marker to a per-run UNGUESSABLE CONTENT-VALIDATED token: the runner generates
secrets.token_hex(32) only after backend verification, stores it 0600 in the
private 0700 runtime dir (<rt>/schleswig-iso-ok, content
"token=<hex> backend=<b> display=<id> runner=<pid> display_pid=<pid>"), reads it
back and compares exactly (refusal before the game PID exists), passes it to the
child as SCHLESWIG_TEST_TOKEN, and never logs the token value; the in-game
guard (IsoGuardOK% + new IsoField$) now validates the file CONTENT at every
checkpoint (pre-fullscreen, loop-top, pre-pointer-lock): token must equal the
runner-issued env token (min length 32), backend/display fields must match the
identity vars, and the runner PID must still be alive (/proc/<pid>/stat) —
missing, empty, stale, forged or incorrect tokens are REFUSED with a guard
marker before fullscreen, pointer lock or physical input reads.
GATE STATE (accurate): the TARGETED X11 ISOLATION GATE PASSED this pass
(runner-only negative controls: wayland refused incl. removed-flag/env/compositor
override attempts, environment scrubbing proven with fake captain-session values,
workdir/save/dead-tool refusals — all before any game PID; in-game negative
controls through the verified private X11 runner: 6 identity-corruption cases
(missing/empty/forged-file/wrong-token/stale-dead-runner/empty-file) all REFUSE
at pre-fullscreen with the guard's own marker, no window, no selftest log, clean
exit; positive control: phase 33 = 6g-a PASS with valid identity; input-leak
control: 1653-frame stand-still replay, px/py/mv/ammo/shots constant, the single
angle change is the deterministic start-angle init at the scripted menu->playing
transition — zero unscripted physical input). Wayland is UNVERIFIED and was NOT
executed this pass. The ordered single full selftest gate was NOT passed
(historical: full run aborted at 8g@52, documented load-dependent flake; filtered
groups covered 53-132) — the full-gate debt remains OPEN for a later
captain-ordered gate. FINAL ISOLATION APPROVAL HAS NOT BEEN GRANTED — the
captain decides after reviewing the CORRECT-2 report. Known-red unchanged:
15e@97 (byte-identical to baseline), 8g@52 flake journaled not reclassified,
15h captain-approved pin 105143926. OPEN HARDENING ITEM (recorded, not fixed):
miniaudio ignores SDL_AUDIODRIVER=dummy — automated runs still attempt ALSA
default-device opens (observed ALSA dmix/jack errors in runner logs); audio
isolation for automated runs needs a separate captain decision.
Standing rule (from TEST-ISOLATION-1, still mandatory): after the captain
stopped an earlier pass for running "headless" tests on his active Plasma
session, ALL automated runs (selftest/replay/audit/probe) MUST go through
tools/run_isolated.py, which creates and verifies a PRIVATE display itself
(runner-owned Xvfb for --backend x11 — the only backend currently available) and
refuses to launch anything otherwise (nonzero exit + clear ISO-REFUSE reason).
The game defense-in-depth: $SCREENHIDE (line 1) defers the runtime's startup
window to _ScreenShow, which sits AFTER the pre-fullscreen isolation guard
(IsoGuardOK%), so an unisolated automated run opens NO window at all; the guard
re-verifies the runner identity (env matching + token-file CONTENT) every frame
(loop-top) and before pointer lock; automated modes are physically sealed from
real keyboard/mouse state (PhysKeyDown%/PhysMouseButton%/DrainMouseQueue
wrappers, gated _KeyHit drain, gated keylog, gated menu/result/victory/dev-menu
mouse, replay/audit playing-input branch) — manual play is unchanged. Runtime
facts probe-verified: libqb creates a 640x400 window at process startup before
any BASIC code (hence $SCREENHIDE); _FileExists cannot see unix sockets
(S_ISREG) and EOF() is immediately true on procfs (st_size=0), so endpoint
verification lives in the runner and the game checks the runner-written token
file plus env matching; GLFW tries Wayland before X11 unless XDG_SESSION_TYPE
says otherwise (runner sets it explicitly); Xvfb's RANDR reports 1280x1024
regardless of -screen, so the runner starts Xvfb with -extension RANDR (game
then sees the true 1920x1080); X11 isolation is proven (Xvfb man page: "no
physical input devices"; private display exposed only virtual input devices).
Historical TEST-ISOLATION-1 gate record (superseded by the GATE STATE above):
validator OK; probes A-E PASS; full selftest through the runner on private
kwin --virtual: phases 1-51 PASS, aborted at 8g@52; filtered groups 53-132 no
new failure; 15e@97 FAIL byte-identical to parent baseline; 15h hash 105143926
== captain-approved pin; all five replay suites OK (sequential, save-free
copies). Those wayland executions predate the CORRECT-1/2 fail-closed changes
and are historical evidence only, not current approval.

## EVIDENCE DUMPS
Selftests and verifiers that need visual proof write screenshots to docs/dumps/.
Dumps are evidence — keep them few, small, and named <pass>_<purpose>.bmp.

## Language rules (STRICT)
- ALL commit messages: English.
- ALL new code comments: English.
- ALL in-game text: English.
- Variable/function names: English.
- ALL agent prompts/assignments: English. Swedish user context may be
  quoted verbatim, but instructions, requirements, and acceptance criteria
  MUST be unambiguous English.

## Input schema
- KeyUse = universal interaction key (E) — upcoming phases reuse this
  exact check (Const KeyUse + Function KeyUseHit% in Schleswig.bas).
  SPACE is NOT a menu selector; menus select with E, mouse click works
  in parallel where applicable.

## Build (CANONICAL workdir = the repo root)
  cd <repo root>
  qb64pe -c Schleswig.bas -o schleswig -x     (qb64pe = the QB64-PE compiler binary, on PATH or given as a full path)
- The compiler binary lives in the QB64-PE installation — that is the
  COMPILER's home, NOT the project. Any build area next to the compiler
  installation is André's manual playground: agents must never read or
  write there.
- MIGRATION LESSON (6G migration pass): NEVER assume a workdir — always read
  it from the task instructions or this AGENTS.md; the project can be moved
  by the user at any time.
- The repository is PUBLIC since v0.1.0-beta: all machine-specific paths
  were generalized (this section included) — absolute /home/ paths must
  never be re-introduced into shipped files.
- Requirement: exit code 0. Shell is FISH: check
  $status, not $?.
- Compile errors land in internal/temp/compilelog.txt,
  but that file can be STALE (old attempts): trust the
  terminal "Output:"-line + exit code. Never name the
  binary the same as the source folder ("Är en
  katalog" / "is a directory" build failure).
- The binary lands at <repo>/schleswig (ELF, gitignored via /schleswig);
  run it as ./schleswig from the repo root (QB64-PE sets the process cwd
  to the executable's own directory, so maps/ and the font resolve there).

## Run & selftest (from the canonical workdir)
- Run: ./schleswig
- Selftest: ./schleswig selftest
  → ALL phases must PASS, log:
  /tmp/schleswig_selftest.log
- Report exactly: "SELFTEST OK, n PASS / 0 FAIL".
- AUTOMATED RUNS (TEST-ISOLATION-1, mandatory): selftest/replay/audit/probe runs
  MUST go through the fail-closed isolated runner — the game refuses automated
  modes without a runner-issued identity (guard markers:
  /tmp/schleswig_isolation.log; a direct `./schleswig selftest` now exits cleanly
  WITHOUT running, by design, and opens no window):
    python3 tools/run_isolated.py --backend x11 --workdir <disposable-copy> -- ./schleswig selftest
      (X11 is the ONLY backend currently available; its isolation is proven.
      --backend wayland is ALWAYS refused (TEST-ISOLATION-1-CORRECT-2 target A):
      UNVERIFIED, the CORRECT-1 opt-in flag was removed, no CLI/env/config
      override exists — future enablement requires a new captain-approved card
      with static proof of headless+input isolation.)
  Runner identity (TEST-ISOLATION-1-CORRECT-2 target B): the runner issues
  SCHLESWIG_TEST_ISOLATION=1 / _BACKEND / _DISPLAY / _TOKEN (per-run unguessable
  token, 0600 file in the private 0700 runtime dir, never logged); the in-game
  guard validates the token file CONTENT (<private rt>/schleswig-iso-ok) against
  those vars and the live runner PID at every checkpoint — missing, empty,
  stale, forged or incorrect identity = clean refusal with a guard marker
  (/tmp/schleswig_isolation.log) before fullscreen, pointer lock or physical
  input reads.
  OPEN HARDENING ITEM (recorded, not fixed): miniaudio ignores
  SDL_AUDIODRIVER=dummy — automated runs still attempt ALSA default-device
  opens (observed ALSA dmix/jack errors in runner logs); audio isolation for
  automated runs needs a separate captain decision. No audio behavior changed.
  The workdir must be a disposable copy OUTSIDE the repo containing no
  schleswig.sav (the runner refuses otherwise) and MUST include README.md
  (phase 6d-c reads it from cwd) plus maps/, tools/, the font and the binary.
  Replay suites: wrap `python3 tools/<suite>.py` the same way, strictly
  sequentially (shared /tmp/schleswig_replay.scr). Phase filter: the HIGHEST
  listed phase is a terminal marker and is skipped when reached by the scan —
  list one extra higher phase after the ones you want. Never launch any GUI
  executable when DISPLAY/WAYLAND_DISPLAY/XDG_RUNTIME_DIR could resolve to the
  captain's active session; never run background jobs via nohup& inside a tool
  call (the runtime kills the tree on call end, orphaning displays) — use
  managed background processes.
- fas14c-dodge KNOWN FAILURE FIXED in 6M (root cause: the fixture set
  fireBtn=1 for a single frame, but with the 6H magazine an empty musket mag
  turns that frame into only a reload START (pool 1->0), so the ball never
  spawned — "seeded shot never landed: enHP=6 ammoN(1)=0". The FIXTURE now
  seeds a full magazine (wpMagNow=wpMag) like the other fire phases; the
  engine was correct). Known timing flakes: fas15a, 6e-c, 5e-d — document,
  do not "fix".

## Every pass (workflow)
1. Read this file + the prompt.
2. Implement + bump strBuild$ (use latest commit
   hash shortform).
3. One selective LOCAL commit after a green gate,
   English message. NO PUSH during ordinary passes —
   push and release only when the captain explicitly
   approves 0.4.0-beta as complete (captain rule,
   PITCH-LINE-1-A-PERF-1 card, supersedes the old
   "push origin/main" line). Any other push needs a
   separate explicit yes.
4. Report: changed lines (grep-proof where
   relevant), selftest status, commit hash, and a
   "SEN KLAR — André feel-test" checklist for
   hands-on verification.

## QB64-PE traps (learned the hard way)
- Variables read inside SUB/FUNCTION need DIM
  SHARED or they silently become local (=0).
- Image handles can be negative: check <> 0, not > 0.
- Wayland pointer lock: _MOUSEHIDE _DISABLE = lock
  (needs user click on Wayland); plain _MOUSEHIDE =
  hide only. NEVER use _MOUSESHOW: it was the cursor
  bug culprit. Session design: default Wayland
  cursor in main menu (before first lock), ONE
  _MOUSEHIDE _DISABLE at first fade end, no destroys
  except QuitGame.
- Procedural sound (GenSample# noise) consumes the
  global Rnd stream sample-by-sample, so Rnd is NOT
  predictable around PlaySound. For seeded/deterministic
  selftest checks use a dedicated LCG stream instead
  (see Function DodgeRnd# / dodgeSeed& in Schleswig.bas).
- _RGB32(r,g,b) sets alpha=255, so its return value is a
  NEGATIVE LONG (>= 2^31). Extract channels ALWAYS via
  _Red32/_Green32/_Blue32 — NEVER `\ 65536 Mod 256` on the
  raw value (negative long -> negative channels -> _RGB32
  clamps to 0 -> black, the 4B "black enemies" bug).
- GOSUB/labels share scope: a loop variable inside a shared
  label can clobber the caller's loop variable (the 4B
  last-kill crash, i/j case) -> use dedicated loop names per
  block (e.g. spi/aej) in any shared label.
- SINGLE-LINE IF TRAP (5D crash "subscript out of range"):
  `If a Then b: c` — c is part of the THEN clause and runs ONLY
  if a is true. NEVER put two independent clamps on one line
  (`If x0 < 0 Then x0 = 0: If x1 > RW-1 Then x1 = RW-1`) — when
  x0 >= 0 the x1-clamp is SKIPPED and wallDist(x1) goes out of
  range (that was the 5D crash: ball sprite near the RIGHT screen
  edge on the 64x64 arena). Always split clamps onto separate
  lines. Fixed at the ball-sprite clamps (bx/by, obx/oby) and the
  map-coordinate clamps (zigzag zx/zy, mortar mtx/mty).
- Map arrays (mapRow$/doorOpen%/bfsD/qx/qy) are REDIM'd to the
  ACTUAL map size in ParseMap at commit — no static map-dimension
  constant drives any loop (MAP_MAX=128 remains only as the input
  read cap for mapSrc$/mapTmp$ and the parse guard).
- MOVEMENT COORDINATE TRAP (5E — THE "invisible walls" bug): the
  vertical movement check must be
  `OpenCell%(Int(px), Int(ny + Sgn(ny-py)*0.2))` — it was
  `OpenCell%(Int(ny + Sgn(ny-py)*0.2), Int(px))` (x/y SWAPPED), so
  vertical moves were blocked by whatever wall happened to sit at
  (y-candidate, x-current) — phantom invisible walls at static
  spots. Fixed in all 4 movement blocks (mvF/mvB/mvL/mvR); guarded
  permanently by selftest 5e-c (BFS==OpenCell + real walk-bot).

## PARKED (do not reactivate without André's OK)
- Virtual cursor + arrow sprite (commit aa26eee):
  vCurX/vCurY, MoveVirtualCursor, ButtonHit%,
  DrawCursor, cursorBuf&.

## SAVE SYSTEM (0.2.0-f)
- Single-slot checkpoint: one text file "schleswig.sav" in the game's working
  directory. Line 1 = magic "SCHLESWIG-SAVE", line 2 = SAVE_VERSION (2 since ARSENAL-9-1-R2), then one
  integer field per line: level index, hp, doneScore, shotsFired, dmgTaken,
  runElapsed, segShots, segDmg, segElapsed, wpOwned mask, wpCur, wpMagNow per
  weapon, ammoN per type, thN per throwable, carried keys (1 iron + 2 platinum; the line is missing in version 2
  files from before KEY-PROGRESSION-1-CORRECT-5, which load without those keys). EVERY field is validated on load (numeric + range);
  any failure or missing file = INCOMPATIBLE.
- Written exactly once per level-clear advance (VIDARE), never mid-level.
  NEW GAME does NOT delete the save; it is overwritten at the next level clear.
- Loud-fail rule: corrupt/version-mismatched save -> on-screen
  "SAVE INCOMPATIBLE" + fresh-start fallback. Never crash, never load garbage.
- Menu: CONTINUE (row 1, shows saved level, grayed out when no readable save)
  above NEW GAME and QUIT GAME.
- HP canon: hp persists through VIDARE (LoadLevel with lvResetHp=0); death
  restart and NEW GAME reset to 100. Medkits are the only remedy — the
  checkpoint stores the hp the player ENTERED the level with.

## TIME & DETERMINISM (0.2.0-g + FPS-TIMING-CLOCK-1 interim)
- INTERIM CLOCK (FPS-TIMING-CLOCK-1, parent d17dcc3): the main-loop frame clock is
  _UPTIME (DOUBLE, ~30 ns resolution) instead of Timer (~55 ms ticks). The old
  `dt <= 0 -> 1/60` fabrication is REMOVED — a zero/negative measured delta
  contributes zero simulated time. The first delta after a state$ transition is
  forced to zero (never a large catch-up delta). The 0.05 s clamp is UNCHANGED.
  dtOverride and all other Timer sites are unchanged. Aggregate telemetry is
  appended at most once per second to /tmp/schleswig_clock.log (wall_s, frames,
  fps, rawAvg_s, rawMax_s, usedAvg_s, simT_s, simPerWall, clamped, zeroDelta).
  This is an INTERIM correction, not full FPS independence: below ~20 fps the
  clamp still loses time; CORE-1 (fixed 1/60 step + accumulator) replaces the
  variable-dt/clamp model.
- Game logic NEVER counts in frames: all speeds are per second, all timers in
  seconds (or dt-accumulated). `speed = dt * 60` is the frame-scale factor;
  per-frame decay/lerp constants are applied as `c ^ speed` (identical at 60 fps).
- dt clamp: dt is clamped to max 1/20 s. A long frame = slow-mo, NEVER a
  teleport or physics breach.
- Hit substepping: projectiles/pellets substep so NO single collision check
  advances more than 0.3 cells (code uses 0.1; prMaxStep! records the max per
  frame for probe 80) — continuous collision, no tunneling at any fps.
- Input stays per-frame (polled); consequences are dt-scaled.
- Save system untouched by dt: fields already seconds.
- Future systems (DoT pools etc.) MUST be dt-based from birth.
- Test hooks: dtOverride! > 0 forces a frozen dt per frame (clamped to 1/20);
  simT! is the dt-accumulated clock; in frozen mode CurRunTime% runs on
  simT! - simRunBase! so the highscore is Hz-invariant (probes 77-81).

## TIME DOCTRINE (locked 0.2.0-g)
- All gameplay timing is seconds or dt-multiplied units: speed registers
  are cells/s, movement = speed * dt. Frame counters in gameplay logic are
  FORBIDDEN in new code; timers are seconds.
- dt is clamped at 0.05 (1/20): a long frame means slow-motion, never
  teleportation or tunneling.
- Intended behavior (0.2.0-g): on machines faster than 60 fps the game runs
  at designed speed (previously some viewmodel counters ran hot on fast
  machines).
- Standing dt-independence guard = twin-run probes 11a-11e:
  11a dt=1/60 vs 1/200 agreement within tolerances, exact score;
  11b dt=1/18 clamp, no wall breach; 11c dt=1/390 zero behavior change;
  11d tunneling, max advance per collision check <= 0.3;
  11e Hz-invariant score, exact match across dt.
- Any change that reintroduces a frame-counted gameplay value must convert
  it to seconds/dt in the same pass and keep 11a-11e green.

## FLAKE WATCH LIST
- fas10-occlusion: parked TIMING-SENSITIVE flake. The 720p/1080p runs disproved the
  earlier screen-size hypothesis — the window is fixed 1280x1024 and fas10 failed
  identically on both screen sizes (deterministic frontPix/behindPix/apcx; eyePix
  varies run-to-run). A larger Xvfb screen does NOT fix it. May remain parked only
  when parent and child show the same failure class and reason.
  STABILITY-PASS (a0f6d27): PASSed in the classification run — NOT reproduced. Filter
  note: phase 10 needs phase 9 in --phases (9's PASS branch sets the fas10 fixture;
  without it the FAIL is a filter artifact, not a real failure). Latent probe
  fragilities recorded in the card (hardcoded 0.6/0.9 sprite metrics without
  etScale!/etAspect!, screen-space eye offsets 0.15/0.2 stale vs the 6F EnemyEyeRect
  buffer-coord eyes, fixture does not set enType(0)). Left unchanged.
- fas15f-killall-ball: RESOLVED (was misclassified above as timing). Root cause:
  the 8 s watchdog predates the 6H magazine — musket mag 1 + reload 1.8 s +
  cooldown 0.3 s (~2.1 s/shot) vs 6 aimed hits needed (2 enemies x HP 3, dmg 1,
  no pierce) made the check deterministically unpassable at ANY frame rate
  (max 4 shots in 8 s). Fixed selftest-only: fixture now pins wpCur/mag state,
  watchdog raised to 20 s. Do not re-add fas15f-killall-ball to timing-flake lists.
- fas15f-killall-splash: RESOLVED (FAS15F-2). Same root-cause class as killall-ball:
  12 s watchdog vs ~17-19 s needed (8 aimed hits at the measured 2.31 s/shot musket
  cadence to ball the two nearest FOOT down to <=2 alive) plus an unseeded weapon-state
  fixture. Fixed selftest-only: fixture pins wpCur/mag, watchdog 12->30 s sized from the
  measured cadence (~1.6-1.8x margin). One-blast mortar geometry unchanged and verified
  sound (survivors 1 cell apart; general splash 1.5 r / 25 dmg center, ~12.5 at 1 cell,
  lethal to both FOOT HP 4 and OFFICER HP 6).
- Projectile hit testing (FAS15F-2): player-ball-vs-enemy testing in UpdateProjectiles is
  now continuous swept segment-vs-circle (SegCircleHit%) across each frame's traveled
  segment — wall substeps unchanged; strict superset of the old final-position test.
  Regression probe: fas15f-lowfps-swept-hit (phase-15 entry, frozen dt=0.05) — old code
  deterministically tunnels (frame ends 0.4 > 0.35 from the enemy), swept code hits.
  OPEN remainder: enemy-ball-vs-player hit testing is still final-position-only
  (deliberately out of scope — sweeping it would change low-fps damage intake).
- fas14c, fas15a, fas16d (0.4.0, proven on the unmodified parent
  68f6b5b with identical messages): TIMING. Timer ticks every ~55 ms and a
  frame with dt = 0 counts as 1/60 s, so sim time depends on the frame rate.
  FAS15F-2 conditional review: none of the three shares the projectile
  hit-testing root cause — fas15a and fas14c are hit-asserting (the swept test
  is a strict superset of final-position hits; fas15a's prX assertion window
  holds at any fps, fas14c waits out the dodge glide before asserting) and
  fas16d is muzzle-flash viewmodel timing. Left unchanged. REMAINING open
  engine issue: enemy-ball-vs-player hit testing is still final-position-only
  (player-ball-vs-enemy is swept since FAS15F-2). Run the gate on an unloaded
  machine and rerun.
  STABILITY-PASS (a0f6d27): fas14c and fas15a NOT REPRODUCED (PASS in classification,
  targeted and full-suite runs) — left unchanged. fas16d ROOT-CAUSED and FIXED
  test-side (Case 16 only): a frame clamped to dt=0.05 decays muzzleT 0.05->0 in the
  same frame (the decay runs after SelttestDrive), so flag 2 observed mf16n=0 — a
  deterministic FAIL on any >=50 ms frame in the observation window. Fix: duration
  mark at the fire frame, transition frame counted, lifetime measured to the end of
  the zeroing frame (60 fps reads exactly 0.05 s). Assertion window [0.02,0.12]
  unchanged; no gameplay code touched.
- 8l, 8g: chronic environmental flakes, load-dependent (proven on the
  unmodified base commit). Interpretation: journal the fall, rerun, do not
  chase.
  STABILITY-PASS (a0f6d27): both NOT REPRODUCED — 8g PASS in the classification run,
  8l PASS in a filter 57,170 run (identical A/B trajectory hash). Left unchanged.
  TEST-ISOLATION-1 gate (child of a1012b4, private kwin --virtual 1920x1080):
  full run aborted at 8g@52 (ok=7/8 n=0) under pass load; 8g PASS on the filtered
  reclassification run (group 52-70, 30 PASS / 0 FAIL) — environmental, journaled,
  not chased. 15e@97 FAIL ceil=0xFF17120E byte-identical to baseline (known-red).
  Latent (unreachable in the current fixture): 8g's s3 store guard `c52n < 12` writes
  c52ang!(c52n+6) into arrays DIM 0 To 11 — out of range if >6 player pellets were
  ever active at that capture.
- 6g-a (input phase, hold k=65 mv=0, 20-frame window): fell 3x across the
  13-run 0.2.0-g mandate, every observed fall coincided with a load spike;
  judged environmental, input path untouched by that diff. Interpretation:
  a fall WITH a load spike = journal and continue; 3+ falls WITHOUT
  load-spike coincidence = treat as possible regression and investigate
  before continuing.
  STABILITY-PASS (a0f6d27): PASSed — NOT reproduced. Left unchanged. Unrelated finding
  (reported, not fixed): `pvx = (px - ox) / dt` divides by dt unguarded; post-CLOCK-1
  dt=0 occurs on state-transition frames (clockZero&), so NaN/Inf pvx is possible
  while a move key is held — not proven to cause any listed failure.
- 15e-danish-ceiling (phase 97 render pixel probe Point(RW\4,2) vs the CITADEL
  ceiling, tolerance 6): aborted the STABILITY-PASS full selftest after 275 PASS.
  Known intermittent pixel-probe flake class (prior cards list 15e as intermittent
  pre-existing); out of the pass scope — documented, not chased. Phases 98-132 were
  not executed in that run.
- Replay suites MUST run from a save-free working directory: with the captain's
  schleswig.sav in the cwd the real menu's CONTINUE row absorbs the scripted menu tap
  and the bot loads the save instead of the replay map (ammo_replay fails with
  0 pickup events, reload_replay with wrong pool counts). Run them against a binary
  copied to a save-free directory. reload_replay also showed one intermittent
  harness-timing flake (passed on both parent and child binaries in other runs) —
  journal, do not chase.

## PROCESS EXIT (GLOBAL-EXIT-1 — locked rule)
- ONE termination mechanism for every game-initiated terminal in EVERY run mode:
  Sub STExit = ShutdownSound + System. Callers log their own message first, then
  call STExit. Zero End statements remain in Schleswig.bas; System appears only
  inside STExit; the main loop is an infinite Do..Loop (no fall-through).
- Probe evidence (disposable probe outside the repo): with a real window (wl77
  Wayland, Xvfb :99) End and fall-through wait on the QB64-PE "Press any key"
  prompt — the process stays alive; headless SDL dummy exits rc=0 and masks the
  bug (why the headless replay suites never caught it). System exits the whole
  process rc=0 in ~0.3 s in every environment, window closed.
- Exit code is 0 on all paths (System default); PASS/FAIL authority is the log.
- Normal gameplay/menu quit included — no run mode keeps End. OS/window-X close
  is OS-initiated and out of scope. Never re-introduce a bare End or System
  outside STExit; new terminal paths must call STExit after their logging and
  cleanup.


- GLOBAL-EXIT-1-FLAKES-1 gate (parent 65f6cd3, wl77 1920x1080, save-free copies
  with README.md): full selftest 275 PASS then 15e-danish-ceiling@97 FAIL
  byte-identical to the parent baseline (ceil=0xFF17120E) — known-red, documented,
  not chased; phases 1-96 all PASS incl. fas10-occlusion, fas14c, fas15a, fas16d,
  6g-a, 8g, 8j/8k/8l (phases 55-57) — no parked timing/environmental flake
  reproduced. Segment 98-100: 15f/15g PASS, 15h PASS with the captain-approved
  pin C100_HASH_BASE& = 105143926 (wl77 backend hash 105143926 == pin; rendered-
  pixel hash verified on wl77 only — backend dependence untested elsewhere; do
  not re-pin without a separate captain decision). Segment 101-132: 77 PASS /
  0 FAIL. Replay suites: replay_test, combat_replay, pickup_zorder, reload_replay
  OK; ammo_replay run1 FAILED on the parent baseline on scenario fullBC
  (menu->playing reached, 0 pickup events) while run2 passed, and both runs
  passed on the fixed binary — intermittent harness-timing flake class (previous
  pass 4/4 ammo runs green); journal, do not chase; the two-run ammo requirement
  exists for exactly this reason.
- Test-copy requirement: selftest 6d-c reads README.md (fallback
  docs/BUILD-AND-RUN.md) from the cwd for the pickup-color legend check — every
  save-free test copy MUST include README.md, else the full selftest aborts at
  "FAIL 6d-c ok=1/2 bad=0 readme=0" (test-setup artifact, not a game failure).


## 0.2.0 backlog (opens right after the v0.1.0-beta release)
- MAP-BRIEF.md — the map module, fully specced (corner minimap + M-map).
- AI asymmetry + balance (the aggro-on-hit base from 6M/fade532 is the
  foundation; difficulty tuning belongs here — captain notes the Danes are
  hard, intended for now).

## Map format (.map) — Fas 5A / 5A-hotfix2
Load a map: `./schleswig path/to/map.map`. NO arg = `maps/default.map`
— the shipped 64x64 TEST ARENA (sealed border, 20x20 center room with a mid
wall row, an L-corridor block, an 8-cell straight street; S=(32,37); every
register enemy type F/O/U/K/G/W/R/P placed at least once; no keys/doors). Purpose:
combat-logic testing (mortar/grenade arcs, projectile flight, dodge in tight
corridors, musket sightlines) — NOT story. WHEN A NEW ENEMY TYPE IS ADDED TO
THE REGISTER: UPDATE maps/default.map with at least one spawn of it.
The selftest does NOT run on default.map: phases 1-16 use the classic 16x16
layout written to /tmp/schleswig_selftest16.map (Const selftestMap$) —
fas18c verifies the arena instead.
`selftest` = selftest. A MAP FILE IS THE ONLY WAY — there is NO embedded
fallback map anymore (removed in 5A-hotfix2). Rows = map rows, one char per cell.
CASE-SENSITIVE parse — TRAP: 'S' = player start, 's' = silver KEY; uppercase =
enemies, lowercase = keys:
  '#' wall    '.' floor    ' ' out-of-bounds (wall in BFS/render)
  'S' player start
  'X' EXIT (MAPS V2): walkable; reaching the cell clears the level. At most one per map
  'F' FOOT  'O' OFFICER  'U' MUSKETEER  'K' CAPTAIN  'G' GENERAL (enemy spawns)
  'W' WOLF  'R' BEAR  'P' FOREST PATROL (0.3.0-c forest enemies)
  'M' medkit   'A' ammo pickup TYPE 1 (musköt)
  'd' wood door (E always opens)   '1' bronze  '2' silver  '3' gold door (E + key)   '4' iron   '5' platinum
  'b' bronze key   's' silver key   'g' gold key   'j' iron key   'a' platinum key
0.3.0-b LIGHT CHARS (same normalize-to-'.' rule; recorded in the light list
spLX/spLY/spLT, lightmap built once in ParseMap via BuildLightmap):
  'p' FIRE POOL (warm point light RGB(255,140,40), radius 3, flicker ±15% ~7 Hz;
      outside the FOREST look and color come from EmitterMap / EmitterData)
  'w' LIT WINDOW (amber point light RGB(255,190,90), radius 3, steady; outside the
      FOREST a candle stand)
  't' TORCH / LANTERN (0.4.0, all profiles): a SOLID wall variant — wall for
      collision, BFS and DDA; replaces a '#', so solid counts do not change.
      Radius 4, flicker like the fire pool; color and look per act (EmitterMap). 't' vs 'T' TYCHO: different chars.
0.4.0 ENEMY CHARS: 'r' SEWER RAT  'Z' RAT KING  'C' CRAWLER  'L' LOST SOLDIER
  'Y' LOST CAPTAIN  'h' HATTER'S MAN  'H' THE HATTER  'E' EXPERIMENT
  'V' THE SPECIMEN  'T' TYCHO
ACT DIALECTS (0.4.0): two chars were already taken, so the act decides:
  'C' = CRAWLER in LABYRINTH, ammo type 3 everywhere else;
  'k' = KRUTAL in TOWER, machine musket everywhere else.
  'M' is the medkit in every act.
6A WEAPON/AMMO CHARS (6A — same normalize-to-'.' rule, no collisions with the
chars above; lowercase = weapon pickups, uppercase = ammo pickups):
  'y' YXA (axe, melee)   'm' MUSKÖT   'f' BLUNDERBUSS   'k' MASKINGEVÄR   'c' HANDKANON
  'x' HUNTING CROSSBOW (0.3.0-d, weapon key 6)
  'B' ammo type 2 (fire siphon)   'C' ammo type 3 (maskingevär)   'D' ammo type 4 (handkanon)
  'q' ammo type 5 (bolts / quarrels, +6 capped at 20 — 0.3.0-d; 'b' was
  impossible: it is already the bronze KEY char)
  ('A' stays ammo type 1 = musköt.)
MATERIAL LINES (MAPS V2), after the grid rows, any number up to 64:
  @default <zone>                    the zone of every cell not covered below
  @zone <zone> <x0> <y0> <x1> <y1>   inclusive rectangle; later lines win
  A zone is one letter (table in docs/GRAPHICS-BRIEF.md section 5; code: ZoneData)
  and gives the cell its wall, floor and ceiling material. A map without these
  lines uses the default zone of its act. Unknown zone / bad line = loud fatal.
The char whitelist per act is in tools/genmaps/spec.py (WHITELIST), checked by
tools/genmaps/validate.py and selftest 127 (20b-maps).
ARSENAL-9-1-R2 CHARS: weapons 'n' MORNINGSTAR, 'e' STORM GLOBE, 'f' is now the FIRE SIPHON;
  ammo 'z' sulphur (type 6), 'v' KRUTAL flasks (type 7); throwables 'o' TORCH, 'i' FIRE POT,
  'u' QUICKSILVER POT; enemy 'N' SKELETON (labyrinth only).
6B CASE-SENSITIVITY (empirically verified — do NOT "fix"): QB64-PE string
comparisons (=) and Select Case are CASE-SENSITIVE (test program: 'k' matches
Case "k", not Case "K"; "d" = "D" is FALSE). So the pairs 'k' (weapon) vs 'K'
(captain) and 'd' (door) vs 'D' (ammo type 4) are distinct by construction;
selftest 6b-c1/c2 prove both pairs on a temp map AND on citadel03/default.map.
Weapon pickups render on the floor as small squares in the weapon's register
color (wpCol&) — 6A originally had no floor sprite for them (invisible pickup).
Row length = width, row count = height. Historical maps: at least 64x64
(shipped test map: schleswig/maps/test64.map; MAP_MAX=128 is only the input
read cap — the committed arrays are REDIM'd to the real map size in ParseMap).
5E CHAR SEMANTICS (single source): ParseMap NORMALIZES every spawn/item char
(S/X/F/O/U/K/G/W/R/P/M/A/b/s/g/p/w/y/m/f/k/c/B/C/D) to '.' at commit, so a parsed grid only ever contains
'#', '.', ' ' (OOB=wall) and door chars. WallChar%/DoorChar% own the meaning of
a char; Solid% (built on them) is the ONLY collision/render query — render
DDA, LOS, projectiles, BFS and movement all go through it, so render and
collision can never disagree (no invisible walls). ParseMap also counts
leftover non-normalized cells into mapBadN (must be 0); Const dbgCellScan=1
shows a HUD debug line "BADCELLS n".
Malformed map (ragged rows / invalid char / not exactly one 'S') -> LOUD FATAL:
fullscreen "INVALID MAP: <path> line <r> col <c>: <why>. Press Q to quit."
(state$ = "fatal", Q/ESC quits) + log line. Missing file -> "MAP FILE NOT
FOUND: <path>. Press Q to quit." Same fatal path. NO silent/phantom map ever
reaches render. ParseMap stages into mapTmp$ and only COMMITS to mapRow$ on
full success (mapValid = 1) — a half-parsed grid can never reach render.
Map-declared enemies spawn as typed every wave; remaining slots are filled by
the register mix (etMinWave gating). Opened doors stay open for the round;
closed doors are walls for BFS/movement/render-hit.

## Map loading paths (5A-hotfix2)
QB64-PE sets the game process cwd to the EXECUTABLE's own directory
(the canonical repo root, where the binary lives), no matter where you start
it from — so map paths resolve relative to the repo root. The loader tries
the arg as-is, then "schleswig/" + arg (fallback for other exe locations).
Works from any shell cwd:
  ./schleswig maps/test64.map     (from the canonical repo root)
No arg -> maps/default.map. Build/run from the canonical workdir
(the repo root) — see the Build section above.
mapRow$ is THE single map grid — every read goes via CellAt$/Solid%/OpenCell%.
LoadMapAuto always runs before the first render frame.

## Command-line arguments (5C/5D)
  schleswig                  -> NO-ARG START MENU (5D/6B): title screen with
                                [1] CAMPAIGN (maps/levels.lst, level 1 — DEFAULT
                                highlight, selIdx starts at 1) / [2] TEST ARENA
                                (maps/default.map). Select with 1/2, or
                                W/S + arrows to highlight + ENTER/E; mouse click
                                works before the pointer lock; ESC/Q quits.
                                Same menu when run from the QB64 IDE: F5 -> pick 1 or 2.
  schleswig selftest         -> scripted selftest (mode "selftest", HUD "SINGLE")
  schleswig <file.map>       -> mode "single": that one map via the classic
                                START GAME menu, HUD "SINGLE"
  schleswig campaign         -> mode "campaign": maps/levels.lst from level 1,
                                SKIPS the menu (auto-start, AutoStartFromCmd%)
  schleswig --level N        -> mode "campaign" starting at lst position N (1-based,
                                clamped to the list; dev tool, also "--level=N"),
                                also skips the menu
"campaign"/"--level" parse via GameModeFromCmd$/LevelFromCmd%; a missing or
broken levels.lst is the SAME loud fatal as maps: "LEVELS FILE NOT FOUND: ..."
/ "INVALID LEVELS LIST line <r>: <why>" + state$ = "fatal" (Q/ESC quits).

## Campaign / levels.lst (Fas 5C + 0.3.0-e)
File: maps/levels.lst — ONE level per line, format
`<file.map>|<display name (English)>|<profile>` where profile is one of
FOREST / SEWERS / LABYRINTH / CITADEL / HATTERY / LABS / TOWER
(case-insensitive). The profile field is OPTIONAL: a 2-field line defaults to
CITADEL; the old DANISH token was retired in 0.4.0 and is unknown; an unknown profile
string is the SAME loud fatal as an invalid line ("INVALID LEVELS LIST line
<r>: unknown profile '<p>' (want one of the seven)"). Blank lines
skipped, file order = play order. DECISION: the LAST line of the list = the
end of the campaign — clearing it shows the victory screen (never a
CONTINUE). Map paths resolve like map args (as-is, then "schleswig/" prefix).
Max LVL_MAX = 30 levels (was 20 in 5C; every level array — lvlFile$/lvlName$/
lvlProfile/lvlTime/lvlScore& — is sized by the Const, the save's svLvl range
follows it; SAVE_VERSION stays 1, field semantics unchanged). A 30-line list
parses, a 31-line list fails loudly (selftest 18d).
PER-LEVEL PROFILE (0.4.0): LoadMapAuto sets the act (lvlProf + areaProfile)
BEFORE ParseMap / BuildLightmap: from levels.lst in campaign mode, from the
file name when a campaign map is opened on its own ("maps/sewers03.map" ->
SEWERS), CITADEL for every other map (arena, test maps). The values live in ONE
place, ProfileData in Schleswig.bas (ambient, hard floor, ceiling, fog, wall
base, floor base); the locked table is in docs/GRAPHICS-BRIEF.md section 2.
SPAWN INVARIANT: on every level outside the CITADEL profile only the
map-declared enemies may exist. SpawnEnemies gates on lvlProf: the Danish
legacy/mix fill never runs there, and on a FOREST level a fill pick < ET_WOLF is
converted to ET_WOLF as a second guard (selftest 18c samples waves + frames).
CLEAR RULE (MAPS V2): a map with an 'X' is cleared by reaching it — open from the
start, enemies alive or not; killing everything does NOT clear it. The run clock
stops at the exit. Maps without an 'X' (test64, selftest maps) keep the old
kill-all rule; the arena never clears.
Flow: MAP CLEARED on a non-final level -> result screen shows
"NEXT: LVL <n+1>/<total> <name>" + CONTINUE (click/E) -> pendingNext ->
LoadLevel: new ParseMap via LoadMapAuto + enemy/wave register reset via the
EXISTING SpawnEnemies with waveNo forced to 0 first (SpawnEnemies also clears
the projectile pool + BFS target) — level N's enemies/waves can never leak
into N+1. Score (shotsFired/dmgTaken/runT0 -> liveScore&) is KEPT across
levels; each level start snapshots segShots/segDmg/segT0/segStartT.
Death on level N -> RESTART LEVEL (same level reloaded, segment score
restored from the snapshot, restarts++ HUD counter) or QUIT — death NEVER
advances to the next level. Last level cleared -> state "victory" = the
CAMPAIGN COMPLETE screen (0.4.0): campaign total time, shots, damage and score,
per-level lines, best, and "The silver nose remains." + PLAY AGAIN (restart the
campaign at level 1, score/kills/restarts zeroed) / QUIT.
HUD mode line (HudLevelTag$): campaign "LVL <n>/<total> <name>  MAP <file>
#<gridhash>  RESTARTS <r>", single "SINGLE <file> #<hash>", arena
"ARENA <file> #<hash>".

## Campaign maps (MAPS V2: 27 maps)
Ladder (levels.lst): FOREST forest01-05 = 1-5, SEWERS sewers01-05 = 6-10,
LABYRINTH labyrinth01-05 = 11-15, CITADEL citadel01-05 = 16-20, HATTERY hattery01
= 21, LABS labs01-05 = 22-26, TOWER tower01 = 27.
MAPS ARE DATA. The game never generates one, nobody edits one by hand.
tools/genmaps/spec.py holds rosters, packs, zones and rules; generate.py carves the
maps (deterministic, `python3 -B tools/genmaps/generate.py maps`); validate.py
checks all 27 (`python3 -B tools/genmaps/validate.py`, must print VALIDATOR OK);
`validate.py --table` prints the MapTable DATA lines the selftest pins.
SHAPE: the map starts solid; one self-avoiding MAIN PATH is carved from 'S' (32,59)
to 'X', then dead-end SIDE BRANCHES with optional pickups. Unused space stays wall.
RULES (all in validate.check): exit reachable with every door shut (on a gated map: with the required
keys only, see KEYS), in a niche with
three walls; no second route; side branches at most 22 steps deep; enemies stand in
packs within 3 steps of the path, none within 12 steps of S, the boss last; weapons
and keys at most 1 step from the path and BEFORE the enemies that need them (the
crossbow of forest02 before its bear); q + A <= 10.
FOREST: a chain of campfires along the path, each in sight of the next, one after
every pack. INDOOR: every open cell within BFS 12 of a 't', at most 30.
KEYS (KEY-PROGRESSION-1, full rules in its section below): required gates on forest05, sewers05, labyrinth05,
hattery01 (bronze) and citadel05, labs05, tower01 (bronze, silver, gold); optional vaults on those maps and on citadel01/02/03.
ACT 1 ROSTER (unchanged from 0.4.0): wolves 4/10/12/10/12, bears 0/1/0/1/2,
patrols 0/1/1/2/2 on forest01-05, in packs of 2-4 along the path.

AMMO LADDER (A + q): forest 2/4/4/4/7, sewers 5/6/6/7/7, labyrinth 6/6/7/7/8,
citadel 8/8/9/9/10 (plus their shipped B/C/D), hattery 9, labs 9/9/10/10/10,
tower 10. Weapons: crossbow on forest01 and forest02, musket at the forest05 cabin, the
others in the citadel, KRUTAL on tower01. default.map (64x64 TEST ARENA): row 2
the weapon chars, row 3 B/C/D next to A — the test kitchen; it does not carry
the 0.4.0 enemies or KRUTAL yet.

## Ammo balance (5E + 6A + 6H + 6L-B)
SUPERSEDED by ARSENAL-9-1-R2 (last section): no caps, no FULL message, B = naphtha +20. History:
Const startAmmo = 15. 6A: ammo is PER TYPE — ammoN(1..4). 6H: per-type pickup
amounts amPickup(AMMO_N) = 10/4/12/2 (A=musköt, B=blunderbuss, C=maskingevär,
D=handkanon) and per-type caps capAmmo = 40/16/48/12 (B 12->16, D 8->12 in 6H).
Pickup chars: A=+10 typ1, B=+4 typ2, C=+12 typ3, D=+2 typ4 (capped).
6L: pickup message is per-type — hpMsg$ = "+"+amPickup(t)+" "+AmmoTypeName$(t)+" AMMO".
6L-B: cap visibility — pool already at cap -> "<NAME> AMMO FULL"; partial
truncation -> "+<actual gain> <NAME> AMMO (FULL: +<lost> lost)"; normal pickup
without truncation -> the unchanged 6L message (always the pickup's amount).
The Danish maps as shipped before 0.4.0 (level01-05, now citadel01-05; the
current totals are in the ammo ladder above): level01 A x3 M x1; level02 A x3 B x3 M x2; level03 A x5 B x2 C x2 M x2;
level04 A x6 B x1 C x2 D x1 M x2; level05 A x4 B x1 C x1 D x3 M x2 — every
level carries ammo for ALL weapons ownable at that point (L1 A / L2 A+B /
L3 A+B+C / L4 A+B+C+D / L5 D-rich + A+B+C+M). (The old 5E placeholder counts
1/2/2/3/4 A-cells are superseded by the real maps.) 6H STEG 5 audit added
A-pickups on L3/L4/L5 after the audit bot showed pool-A starvation; 6L-B
PART 2 (starvation-zero) added +1 A at (32,58) — the start corridor the bot
walks over from S=(32,59) — on L3/L4/L5 (L4: also removed A(57,30)/B(57,34),
which the spAmN<10 spawn cap silently dropped, and one redundant D(19,52),
so the new A stays within the 10-pickup cap). Audit x2 after the change:
L3/L4/L5 poolMin A = 8..28, starveEvents = 0 on all levels.
NOTE: the ammo spawn pool holds 16 pickups per map (0.4.0, was 10: the citadel
maps carry B/C/D on top of the ladder). Further ammo chars are normalized to
floor but never spawn.

## Weapon system (6A) — data-driven register
SUPERSEDED by ARSENAL-9-1-R2 (last section): nine weapons, new slots, WeaponData. History:
Same pattern as the enemy register (InitEnemyTypes -> InitWeapons fills
wpName$/wpDmg/wpCool!/wpRecoil!/wpShake!/wpSpread!/wpPellets/wpAmmoT/wpMag/
wpReload!/wpMelee/wpArc/wpBallSpd!/wpCol&/wpSplashR!/wpSplashDmg per weapon;
balance changes WITHOUT code-logic changes). WP_AXE=0, WP_MUSKET=1,
WP_BLUNDER=2, WP_MG=3, WP_CANNON=4 (WP_COUNT=5).
  AXE: melee, NO ammo, dmg 3, cooldown 1.2 s (6D FIX E: was 0.7 — at >=2 cells
    the musket (4 x 0.3 s + travel ~1.07 s) now beats the axe (2 hits = 1.2 s);
    6B-KOMPLETT: dmg was 8 / cd 0.8 — a foot soldier HP 4 now SURVIVES one hit
    with 1 HP margin, no one-shot),
    swing anim 3 frames, hit = cone in front (~1 cell, ~45°) aimed along the
    aim angle; enemy melee-dodge uses the LOWER etDodgeMelee! per type
    (FOOT 0.1 ... GENERAL 0). Start weapon.
  MUSKET: unchanged mechanics (dmg 1/ball, cooldown 0.3 s, ball speed 12
    (6D FIX D: was 6 — ~2x, still visible projectiles, NOT hitscan),
    ammo type 1). Reference viewmodel sprite (Fas 4C, unchanged).
  BLUNDERBUSS (6B-KOMPLETT, option iii = combination): 6 pellets x dmg 2 in a
    TIGHTER cone (spread 0.18 rad, was 4 x 1 @ 0.32), cooldown 0.9 s, ammo
    type 2, MAGAZINE 2 (dubbelpipa) + reload 1.2 s. Ball hit radius is 0.35
    cell, so at <2 cells >=2 pellets connect = >=4 dmg = kills a foot (HP 4)
    on a full hit; the spread IS the range falloff (fewer pellets connect far
    away). Brutal up close, weak per pellet at range.
  MACHINE MUSKET (maskingevär; 6B-KOMPLETT FIX G renamed from "MACHINE GUN"
    everywhere — HUD weapon list via wpName$, README, this file; sprite,
    mechanics and the 'k' pickup char are UNCHANGED): cooldown 0.08 s
    (3-4x musket), dmg 1, faster ball (16 — 6D FIX D, was 10; musket is 12),
    spread grows with distance (+0.015 rad/cell), ammo type 3.
  HAND CANNON: reuses the enemy MORTAR (arc + flight 1.2 s + splash), but
    prOwner=0 (player); target = the crosshair DDA hit cell; splash radius
    2.0 (6B-KOMPLETT FIX C: was 1.5 — covers a whole corridor crossing; the
    ENEMY general's mortar keeps etSplashR 1.5), dmg 40 with linear falloff (6E FIX F: var 25);
    cooldown 1.5 s, heavy recoil+shake; ammo type 4. Splash CAN hurt the
    player up close (radial risk documented) but not at safe distance.
    6B-KOMPLETT FIX C: ONE shared aim computation — CrosshairDDA (center-ray
    DDA -> chd!) + CannonAim (chd! -> clamped target cell mtx2/mty2) — used
    by BOTH firing (spTX/spTY) and the LIVE landing marker rendered every
    frame while the cannon is selected (steady cyan ring + crosshair dot at
    the floor-projected target cell, unlike the blinking in-flight mortar
    telegraph). No duplicate code. Selftest 6b-b proves a fired grenade
    lands within +/-0.5 cell of the computed target.

## Balance reference, before ARSENAL-9-1-R2 (6B-KOMPLETT + 6D FIX E) — time-to-kill FOOT SOLDIER (HP 4) at optimal range
  AXE            dmg 3 / 1.2 s   -> 2 hits, kill at ~1.2 s (6D: cd 0.7->1.2 so the
                                    axe is NOT strictly best at ALL ranges)
  MUSKET         dmg 1 / 0.3 s   -> 4 balls, kill at ~0.9 s + travel; at >=2 cells
                                    (~1.07 s total) the MUSKET beats the axe (1.2 s)
  BLUNDERBUSS    full hit <2 cells >= 4 dmg -> 1 shot (~0.9 s, +1.2 s reload / 2 shots)
  MACHINE MUSKET dmg 1 / 0.08 s  -> 4 shots, kill at ~0.24 s
  HAND CANNON    splash 40 (6E FIX F: var 25) -> foot dör av 1 granat i splash; K kräver 2 vid splash-kant (pd 1.7 ger 8/granat)
  (Enemy register 6B-KOMPLETT: etHP(ET_FOOT) 3 -> 4 — required so the axe
  dmg 3 does NOT one-shot a foot; fas14a asserts the new value.)

## Ammo isolation (6B-KOMPLETT FIX G — verified, line evidence)
  Fire decrements ONLY the current weapon's pool: `ammoN(wat) = ammoN(wat) - 1`
  with wat = wpAmmoT(wpn) (Schleswig.bas fire block; magazine weapons decrement
  wpMagNow instead). MUSKET = pool 1 (A), MACHINE MUSKET = pool 3 (C) —
  separate pools, no cross-drain. Pickup adds ONLY the pickup's own type:
  `ammoN(at2) = ammoN(at2) + ammoPickup` with at2 = amT(i) (A/B/C/D -> 1/2/3/4),
  capped at capAmmo(at2). Selftest 6b-e proves: musket fire A-1 & C unchanged;
  MG fire C-1 & A unchanged; A pickup loads only pool 1; C only pool 3; B/D
  parity incl. caps.
Ammo model: ammoN(AMMO_N) per type (ammoN(1) = the old 'ammo' musket pool).
HUD: ammo box shows the CURRENT weapon's ammo (magazine "n/m" for the
blunderbuss, pool count otherwise, "--" for the axe); weapon list row above
the HP box shows only OWNED weapons "1:AXE*" (selected marked *).
Controls: digit 1-5 = select owned weapon (unowned = NOP), [ ] = prev/next
owned. Weapon switch plays a ~0.15 s lowering animation (wpSwitchT!).
PERSISTENCE DECISION: LoadLevel (CONTINUE / RESTART LEVEL) does NOT touch
wpOwned/wpCur/ammoN — weapons AND ammo carry over between campaign levels.
Only StartRun (a fresh round from the menu / PLAY AGAIN) resets the register
to AXE + startAmmo. On RESTART LEVEL (death) the ammo pools are restored
from the per-level-segment snapshot segAmmoN (same principle as the score
snapshot segShots/segDmg); owned weapons are kept.
Viewmodels: gunBuf&(WP_COUNT) — ONE procedural sprite buffer per weapon
(DrawWeaponSprite), same vmCX/vmOffsetX/sway/bob/one-blit-offset pattern
(18b) for all; musket = the unchanged reference sprite. Per-weapon recoil
(wpRecoil!) and shake (wpShake!): axe swing, blunderbuss wide kick, MG small
quick kicks, cannon heavy screen shake.

## Dodge = glide, not teleport (6A)
EnemyDodge now sets a glide target (enDodgeSX!/SY! -> TX!/TY!, 0.2 s) instead
of teleporting; pass 2 interpolates in <=0.3-cell sub-steps with OpenCell%
checks (monotonic, never inside a wall, never a >0.5-cell frame hop).

## Enemy AI rules (detection / fire / aggro — 6M consolidated)
- Detection: pass 1 sets enSeen(i)=losOK at any distance, but PATROLL->JAKT
  only when losOK AND edist < 6 (ANFALL at edist < 0.8).
- Fire gate (6M FIX 2): an enemy fires ONLY when enState >= 1 (JAKT/ANFALL)
  AND enSeen AND past its per-type cadence — an undetected (PATROLL) enemy
  NEVER fires, even with LOS beyond 6 cells.
- Aggro on hit (6M FIX 3): any non-lethal player damage (projectile, axe
  melee, mortar splash — all funnel through EnemyTakeHit) makes THAT enemy
  JAKT immediately (enState=1, enLx/enLy=player, enLastSeen=Timer, ALERT sound
  with the 0.5 s per-enemy enAlertT cooldown; general plays SND_ALERT_G).
  Per-enemy only.

## SCHLESWIG 6D — aim, HUD panel, pickup colors, speeds, score model
FIX A (aim, ONE source): after `angle = angle + mmx * mouseSens * speed` the
  dirX/dirY pair is recomputed from the SAME angle in the same frame
  (`dirX = Cos(angle): dirY = Sin(angle)`), so render, crosshair DDA,
  player projectiles (ball dir = cos/sin aim, blunderbuss cone spreads around
  aim, axe cone aims along aim), hand-cannon target and melee all use ONE aim
  angle per frame. Selftest 6d-a: projectile per-frame delta == (cos,sin) of
  aim within 0.01 and hits an enemy placed 3 cells along the aim ray.
FIX B (HUD ammo panel): BuildAmmoHud builds `ammoHud$ = "AMMO  A:n  B:n  C:n
  D:n"` — ALWAYS all four pools, zeros visible; printed in the HUD and on the
  result/victory/death screens. The weapon list shows each owned weapon's OWN
  pool (`2:MUSKET*12`, axe `--`, magazine `n/m`). Selftest 6d-b asserts the
  panel text across fire/pickup.
FIX C (pickup readability): amCol&(1..4) — A yellow (255,220,0), B orange
  (255,120,0), C light blue (110,170,255) (6G eye-dom: was cyan 0,220,255),
  D magenta (255,0,200) — each ammo box is
  drawn in its type color plus a shape mark (A dot, B horizontal bar, C
  vertical bar, D cross); medkit stays red+cross, keys bronze/silver/gold,
  weapon pickups keep wpCol& + glint. README has the color legend table.
  Selftest 6d-c: pairwise-unique colors + distinct from medkit/key colors +
  README legend matches.
FIX D (projectile speed): plrBallSpd! 6 -> 12 (~2x, still visible
  projectiles, NOT hitscan); machine musket ball 10 -> 16 (> musket);
  ENEMY musketeer ball 5 -> 7 (proportionally up but still SLOWER than the
  player's 12 — fairness, dodgeable). Selftest 6d-d measures a real ball.
FIX E (axe balance): wpCool!(WP_AXE) 0.7 -> 1.2 s. TTK table updated above:
  at >=2 cells musket (~1.07 s incl. travel) beats axe (1.2 s); the axe stays
  best only in melee range. Selftest 6a-a register assertion updated to cd 1.2.
FIX F (v1.2 campaign maps): level01/02.map replaced — locked halves with
  gate + weapon + enemies behind the gate (see Campaign maps section above);
  clearing REQUIRES the gate. Selftest 6d-e: keyless BFS on L1 (doors
  closed) reaches 0 cells north of y=33 and neither northern F, while key b
  is reachable south; opening the gate makes >100 north cells reachable.
  6c hash/door-count expectations updated (L1/L2 doors = 3 each).
FIX G (score model): lvlScore&(lvlIdx) = CalcSegScore&(segShots, segDmg,
  segStartT - segT0) computed at the win trigger (SAME weights as CalcScore&:
  10000 - 5*s - 10*shots - 25*dmg, min 0, on the level SEGMENT delta);
  doneScore& += lvlScore&(lvlIdx) (running TOTAL of cleared levels);
  liveScore& = doneScore& + CalcSegScore&(current segment) while playing, so
  liveScore& IS the running total. Result screen shows the cleared level's
  score + TOTAL; victory shows L1..L5 lines + TOTAL (= sum); death screen
  shows the current segment + TOTAL. RESTART LEVEL zeroes ONLY the current
  level's segment (existing seg*-snapshot restore). StartRun / PLAY AGAIN
  reset doneScore& = 0 and lvlScore&(0..19) = 0. Selftest 6d-f: scripted
  3-level temp campaign asserts lvlScore&(n) == CalcSegScore& at each result,
  score == doneScore&, and victory TOTAL == L1+L2+L3.

## SCHLESWIG 6E — danska-makeover + balans (design-sanning: doc/SPRITE-BRIEF.md)
FIX A (nya fiende-sprites): "ögon-kuberna" borta. InitEnemySprites skapar
  enBuf&(typ, 2 gång-frames) ESW x ESH = 48x72, transparent bakgrund;
  DrawEnemySprite ritar zoner A(0-20% mössa/hatt) B(20-45% ansikte)
  C(45-85% rock+vapen) D(85-100% ben/stövlar) per typ: F musket lutad,
  U musket i ansats + bandolär + gul emblem-pixel, O mellan-hatt (INGEN guld —
  brief-regel: guld endast K+G), K bred hatt + guldkant + guldknappar +
  epåletter + kommandostav, G bred hatt + fjäder + RÖD rock + mörser-pose.
  Paletten är EN källa i kod (InitEnemyPalette, spUniformBlue& osv — kan ej
  vara Const då _RGB32() är funktionsanrop); värdena = briefens _RGB32-tabell,
  selftest 6e-s1 speglar alla 14. Ögon ritas vid render i ZONE B (~30% ner)
  via EN funktion EnemyEyeColor&(state): PATROLL mörka, JAKT/ANFALL röda
  (6e-s7). Gång-animation: enAnimF togglar vid positions-flytt (enLastAX/Y),
  max 4 Hz (6e-s6). Render: avståndsskuggning = alpha-överlägg per kolumn
  (min 20% ljushet som väggarna); snabbväg = EN skalad blit när hela spriten
  passerar wallDist, annars per-kolumn z-clip (prestanda: per-kolumn _PutImage
  gjorde 64x64-selftestet för långsamt).
FIX B (G boss-skala): etScale!(G) = 1.4 (höjd), etAspect!(G) = 0.8 mot 0.667
  för övriga (bredd/höjd) -> mätt: höjd x1.4, bredd x1.68 (6e-s3 via
  renEH!/renEW! render-prober).
FIX C (z-order): synbara fiender samlas i visI/visDist/..., sorteras på
  avstånd FJÄRRAN först (bubble sort), ritas närmast sist, per-kolumn z-clip
  mot wallDist — närmaste occluderar (6e-s5: ritordning + 5x5-pixel-probe
  läst inuti render efter buf->display, före _Display; zDrawOrder$/zProbe*).
  VIKTIGT: sprites blitas till världsbuffern buf& (samma _Dest som väggarna),
  INTE display& (annars skrivs de över av buf->display-blitten).
FIX D (attack-verifiering): U:s kulor färdas mot spelarens position VID
  AVFYRNING (redan korrekt — spDX/spDY = riktning mot (px,py) + liten seedad
  spridning; 6e-a: dir == atan2 inom 0.1 rad, vägg mellan -> ingen kula spawnas
  eftersom enSeen=0). Inga träffar genom väggar/stängda dörrar (LOS + projektil-
  Solid% per substeg; 6e-b på tempkarta med stängd dörr). Närstrid: edist<0.8,
  cd 0.7 s, alla typer. G: mörser mot förutsedd position, edist<12, LOS krävs.
  BUGGRÄTTNING: MortarLand sätter nu hitMelee=0 före fiende-loopen (splash är
  aldrig melee — annars kunde stale hitMelee=1 trigga melee-dodge på granat).
FIX E (ammo-caps): maxAmmo 20->40, capAmmo 40/12/48/8 (var 20/6/24/4).
  6d-b justerad (pickup A 11+10=21, ej cap). 5e-d/6c-d körda om: ammo når
  aldrig 0.
FIX F (handkanon): wpSplashDmg 25->40. TTK: foot dör av 1 granat i splash,
  K (HP 12) kräver 2 vid pd 1.7 (8/granat); spelaren oskadd på säkert avstånd
  (6e-c).
FIX G (sprint+stamina): Shift = sprint x1.25 (spdMul, appliceras på
  rörelseblocken; mouse-look påverkas ej). stamina 100: drän 20/s vid sprint,
  tom -> sprintLock tills stamina >= 30 (låset gäller direkt, även på framen
  då stamina når 0); återhämtning 10/s vid gång, 20/s stillastående.
  HUD: smal bar under HP-boxen (hudY+23..26), grön/gul/röd, grå vid lås.
  Reset i StartRun och LoadLevel. Selftest 6e-d (hermetisk via sprintInj).
FIX H (ljud oktav ner): SND_ALERT 620->310 / 930->465 Hz (sub-ton 110->55);
  NY SND_ALERT_G = 10: 155->232 Hz, 0.5 s — generalens egen upptäckt (ännu
  lägre general-bas), spelas vid PATROLL->JAKT för ET_GENERAL (6e-e: register
  + live-probe sndLastId/sndLastF0!).

## SCHLESWIG 6F-LITE — quick-fix evening before the public beta
FIX A (ghost box gone): the enemy distance-shade was drawn as an alpha overlay
  over the WHOLE sprite rect (`Line (ex0,ey0)-(ex1,ey1), _RGBA32(0,0,0,ealpha), BF`,
  fast path + per-column path), so the TRANSPARENT margins of enBuf were darkened
  too -> a semi-transparent box around every visible enemy. That overlay is
  debug/collision visualization only: it now sits behind `Const dbgEnemyBox = 0`
  (OFF by default; 1 = draw the full-rect debug box). With the flag OFF no extra
  translucent layer exists in the sprite rect beyond the billboard. Selftest
  6f-a: two-pass pixel-scan (background without the enemy vs with) — every
  transparent-buffer pixel in the sprite rect must be unchanged (0 darkened).
FIX B (eyes inside the face): eye offsets were computed in SCREEN coords from the
  unclamped height (`eoy = ey0 + eh*0.30`, `eox = ecx +- ew*0.18`) — at buffer
  level 0.18*ESW = 8.6 px from center lands OUTSIDE the face span (bx0+8..bx1-8 =
  15..31 of ESW 48), so the right eye rendered on transparent pixels, sometimes
  off the sprite entirely. Now the eyes are defined in SPRITE-BUFFER coords inside
  ZONE B (y 0.26..0.36 of ESH, x ESW\2 +- 4..6) and mapped through the SAME scale
  as the blit by ONE placement source, `Sub EnemyEyeRect` (buffer rect -> screen
  rect, CLIPPED against the sprite rect ex0..ex1/ey0..ey1). Patrol (dark) and
  ALERT (red) eyes share it — only the color (EnemyEyeColor&) differs. Selftest
  6f-b: pixel-scan in ZONE B per type for ALL 5 types incl G (scale 1.4) + one
  ALERT pass: both eyes found, every eye pixel maps back into ZONE B + face span.
FIX C (enemy balls readable): enemy ball (prOwner=1) was 2-3 px light gray. Now
  `Const enBallScale! = 0.6` with clamp `enBallPxMin = 5` / `enBallPxMax = 9`
  (>= 1.5x the old 2-3 px at ANY distance, still smaller than the player's
  7-12 px) with hot orange glow `enBallGlow& = _RGB32(255,110,0)` + white-hot
  core `enBallCore& = _RGB32(255,240,180)` inset 1 px + the shared dark 1 px rim.
  Player ball stays plain white — different COLOR. Selftest 6f-c: rendered glow
  width >= 1.5x the old formula at the same distance + core present + the color
  constants differ from the player ball white. (README has the projectile legend.)
NOT in 6F (6F-full later): ammo-pickup regression, hand-cannon tunneling
  (swept collision) — untouched on purpose.

## Menu render gating (6B FIX F — no menu blink between levels)
The title/pick menu is rendered ONLY when state$ is still "menu" at render
time (inside the menu/fadeout branch). pendingStart (VIDARE / paus-RESTART),
pendingNext (campaign CONTINUE) and PickAction are handled BEFORE the render
in the same frame and switch state to "fadeout" — so result->CONTINUE,
death->RESTART, victory->PLAY AGAIN and pick never render a single menu frame.
Instrumentation: menuRenderN counts real menu renders; selftest 6b-d asserts
menuRenderN is UNCHANGED across all those transitions (and that it DOES increase
at a real title screen — positive control).

## Selftest hermeticity (6B-KOMPLETT)
The selftest must be hermetic: real mouse buttons and real _KeyDown are IGNORED
while selftest=1 (KeyUseHit% checks k$ only; result/victory/menu branches skip
_MouseButton when selftest). A phantom click/key from the live Wayland session
otherwise fires CONTINUE mid-test (observed: fas12a flake). All selftest input
is injected via k$ (c22key$/c23key$/c24key$) or explicit mb=1 lines.
6c-d bot note: the campaign bot picks the best OWNED weapon per range (axe in
melee — free; cannon/blunderbuss/MG before the musket) and keeps a musket
reserve (fires musket only while ammoN(1) > 3), because FOOT HP 3->4 made a
musket-only bot run pool 1 dry. Also: case-25's state machine hunts only when
c25j=1 (otherwise the c25j=2 reset branch is dead code and the bot stalls on
the 2nd result screen), and fas12 zeroes shotsFired/dmgTaken at entry (the
score assertion measures the current round only).

## SCHLESWIG 6G — real-input regression (känntest) + test-library rule
Root cause of "WASD dead in real play" (6G FIX 1, commit 5fbd34d): QB64-PE's
_KeyDown reports letters as UPPERCASE (65..90) only while Shift/CapsLock is
held and lowercase (97..122) otherwise (libqb keyboard.cpp TranslateLetter /
keydown_unicode; key-up removes whichever code the release maps to). 6F FIX A
polled only Asc("W") -> unshifted WASD dead, Shift+W moved and could stick.
Shift itself is VK+QBVK_LSHIFT/RSHIFT = 100304/100303 — NOT 42/54 (those are
numpad codes), so the old sprint check never fired in real play. Fix:
KeyDown2% polls BOTH letter cases (plus the replay keySim% table).
LESSON (rule): keyboard tests must go through the real app path
(menu->start->playing), not direct state manipulation — 6g regression.
The sandbox cannot deliver real OS key events headless, so 6G added
`replay` mode (arg "replay [map]"): the NORMAL binary runs the NORMAL state
machine; a script /tmp/schleswig_replay.scr ("<frame> <token>", token "x" =
one-frame InKey$ tap, "X+"/"X-" = held keySim%, "SH+"/"SH-" = Shift) feeds the
SAME KeyDown2% polling predicate real _KeyDown feeds; telemetry ->
/tmp/schleswig_replay.log. External driver: tools/replay_test.py (asserts
W/A/S/D move, release stops within 1 frame, Shift+W sprints x1.5 + drains
stamina). Selftest phase 33 (6g-a) covers the same pipeline in-app.

## SCHLESWIG 6I — sticky-W under mouse-spam (real play)
Symptom: after releasing W mid click-spam, the player kept walking (W "stuck" in
the engine's eyes; W+S = net zero). Replay repro (tools/combat_replay_test.py)
proved the GAME logic clean (W- honored within 1 frame even mid-spam), so the
root cause is at the libqb/GLFW event level: a key RELEASE delivered while the
window is unfocused is dropped before keyheld_remove()
(GLUT_KEYBOARD_BUTTON_FUNC returns early when !WindowIsFocused), leaving
_KeyDown stuck; _KeyClear does NOT clear keyheld_buffer. Fix (6I): an
event-driven overlay keyEv%(0..255) drained from _KeyHit every frame at loop
top (_KeyHit = positive on down, NEGATIVE on release); KeyDown2% lets an
event-level "up" (keyEv%=-1) override a stuck _KeyDown (replayMode keeps keySim%
authoritative). Debug capture: run with SCHLESWIG_KEYLOG=1 -> /tmp/schleswig_keylog.txt.
6I-FU2 (André's log: kd87=-1 but ev87=1 for 40+ frames): the _KeyHit buffer is
a RingBuffer<8192, OverwriteOnFull=true> — under key-repeat spam it EVICTS the
oldest events, and _KeyClear clears it WITHOUT clearing keyheld, so the overlay
can go stale in BOTH directions. Final rule in KeyDown2% (6I-FU2): RELEASE
ALWAYS WINS — DOWN requires _KeyDown polling down AND keyEv%<>-1; polling up
wins over a stale keyEv%=1; keyEv%=-1 wins over a stuck keyheld. Keylog now
logs only events/anomalies (OVERLAY-STALE / STICKY-OVERRIDE)/state changes +
heartbeat, not per frame. Also fixed a replay-harness bug: token "SH+" fell
into a single-line If-Else and also set keySim%(Asc("S"))=1 (Shift pressed S);
use multi-line If/ElseIf for token parsing. NOTE: this QB64-PE build (V4.7.0-GLFW)
does NOT expose _HasFocus to BASIC ("Invalid variable name") — func__hasfocus
exists in window-gui.cpp but is not registered.
6I-FU3 (dead/stuttery keys under sprint): _KeyHit reports a letter as 65..90
(upper, Shift/CapsLock) OR 97..122 (lower) depending on modifiers at event
time, and press/release can be translated with DIFFERENT modifier states
(asymmetric: down=87, release=-119; Shift itself = VK+QBVK_LSHIFT=100304).
Fix: KeyNorm& folds 97..122 -> 65..90 so every code variant of one physical
key maps to ONE overlay slot (keyEv%); KeyDown2% = release-always-wins on
normalized ids (DOWN requires _KeyDown-polling down AND keyEv%<>-1). Trap
learned: QB64 % is 16-bit — passing 100304 through a % parameter overflows;
use & for key codes (kcn&). Replay test tokens "E<code>" inject raw overlay
events (combat_replay_test.py scenario "e"). Keylog uses monotonic lifeFr&
(frames resets each second for FPS).

## SCHLESWIG 6M — pre-release fixes (billboard occlusion, undetected fire, aggro-on-hit, fas14c gate)
FIX 1 (fel.png — billboards occluded FULL screen columns): the 6K approach
(SprMark lowering sprDist per drawn column) made a floor pickup hide
everything in its columns, including a far enemy high above the small box.
6M REMOVES inter-sprite sprDist marking entirely: sprDist(RW) is the WALL
depth buffer only (init from wallDist, per-column clip unchanged). ALL
billboards (medkits, ammo, keys, weapon pickups, enemies, balls, mortar
shells) are projected into ONE visibility list (sbK/sbI/sbD!/rect arrays,
~99 entries), depth-sorted far->near (bubble sort), and drawn in that order
(painter's algorithm) — a nearer sprite overwrites a farther one with its
ACTUAL pixels only (_PutImage keeps transparent margins; Line draws only the
sprite's own rect). The enemy vis* arrays are rebuilt in draw order after the
sort so the 6e-s5/6f-b probes keep working (6e-s5 still passes). Mortar
telegraph rings, the cannon landing marker and the splash ring draw AFTER the
billboards as floor decals (center-column clip vs sprDist, no sprDist writes).
The viewmodel (gunBuf&) and the HUD are rendered LAST, untouched. Selftest
phase 37 (6m-a): pixel-probes a pickup-in-front-of-far-enemy setup (enemy
pixels ABOVE the pickup rect must exist, pixels inside the rect are the
pickup color) + a wall-corner case still clips.
FIX 2 (enemies fired without detecting the player): pass 1 set
enSeen(i)=losOK at ANY distance, but only the PATROLL->JAKT transition was
gated by the 6-cell detect range; the fire gate never checked enState, so an
enemy with LOS beyond 6 cells (still PATROLL) shot. The fire gate now reads
`If etShoot(...) > 0 And enSeen(i) And enState(i) >= 1 And Timer >= enFireT(i)`
— an undetected enemy NEVER fires; once JAKT/ANFALL the per-type
range/cadence applies unchanged. Selftest phase 38 (6m-b): officer at dist 8
with clear LOS, PATROLL -> 0 projectiles across several fire intervals; same
officer promoted to JAKT -> fires within range. 6e-b fixture updated (player
next to the door, musketeer in fire range, promoted to JAKT) so the closed
door — not the new state gate — is the only blocker it tests.
FIX 3 (aggro-on-hit, André-approved): damaging an enemy reveals the player to
THAT enemy. Implemented once in EnemyTakeHit — the single damage funnel for
projectile hits, axe melee hits AND mortar splash — on non-lethal hits:
enState(hitE)=1 (JAKT), enLx/enLy=player pos, enLastSeen=Timer, and the ALERT
sound with the existing 0.5 s per-enemy cooldown (enAlertT; the general plays
SND_ALERT_G). Per-enemy only — a hit does not reveal the player to others.
Selftest phase 39 (6m-c): PATROLL foot beyond detect range hit by a real
player ball -> enState=1 same frame + position/last-seen/alert armed; the
un-hit second enemy stays PATROLL.
FIX 4 (fas14c release gate): see the selftest note above — fixture-only fix
(seed full musket magazine before the single-frame fireBtn).
6M ENGINE FIX (found once fas14c unblocked phases 22+): the 6H reload tick
charged the pool a FULL magazine (take2 = min(wpMag, ammoN)) even when the mag
was partially full (R-reload path) — an 8-mag MG at 7/8 drained 8 from the
pool for +1 round. Now the reload moves only the DEFICIT
(take2 = wpMag - wpMagNow, clamped to the pool). Selftest 6b-e proves it.
Masked 6H-era fixture fixes (the old fas14c stop at phase 14 hid all of these;
all are fixture-only, engine paths were already proven by the replay suites):
- 6b-e: arm both reload timers explicitly (6H has no auto-reload of a partial
  mag; reload starts only on an empty-mag fire attempt or R) + pass count 4->5
  (the reload check can now actually fire).
- 6d-b: arm the musket reload the same way before asserting pool 12->11.
- 6f-e: re-seed the musket mag between the three single-frame shots.
- 5e-d ammo bot: self-contained weapon state (wpCur=WP_MUSKET + full mag — an
  axe-swinging bot never spends pool 1), full mag at each LoadLevel, axe in
  melee range (bd<1.3, no LOS needed — a point-blank ball whiffs forever since
  it spawns at the player and the 0.35 hit radius is already behind it), seeded
  Randomize, per-level timeout 40->150 s (6H reload cycle ~2.1 s/shot).
Fixture-change log for 6M: fas14c setup (full-mag seed), 6e-b setup (player
(7.5,8.5), musketeer (12.5,8.5) in fire band, enState=1), 6b-e/6d-b/6f-e/5e-d
as above. 6e-a needed no change (its musketeer is at dist 4 < 6 and
self-promotes to JAKT in pass 1).

## SCHLESWIG 0.2.0-a — map module (MAP-BRIEF) + W1 wall-clip investigation
Map module (corner minimap + M full map), per MAP-BRIEF.md:
- Corner minimap ALWAYS on in playing, TOP-RIGHT corner (HP/ammo/weapon list
  live bottom-left, so top-right is collision-free). Cell size clamp(160\mapW/H, 1..4).
- Fog-of-war: visited%(x,y) marks all cells within radius 2 of the player each
  playing frame (monotonic set, reset in ParseMap); only VISITED wall/door cells
  are drawn. Source of truth = the SAME parsed mapRow$ as collision (Solid%) —
  the minimap can never disagree with the walls; unvisited = simply not drawn,
  never guessed.
- Frame budget: the visited layer is cached in mapFogBuf& and rebuilt ONLY on
  map/door/visited/cell-size change (mapHash&, doorStamp, visitedStamp, bufCs);
  per frame it costs ONE _PutImage + player dot + facing tick.
- M toggles the full map (edge-triggered via mapKeyPrev; KeyDown2% + replay/selftest
  k$ path). Full map = centered dimmed panel with the level tag (HudLevelTag$),
  same fog rules, bigger cells clamp(...,2..12). Game NOT paused while open
  (reported choice: pausing would need update-path changes and the map reveals
  nothing time-sensitive; no exploit either way). LoadMapAuto always sets
  mapFull=0, so a map change can never leave a stuck-open overlay.
- MAP-BRIEF v1: NO enemy dots, NO item dots on either map. DEVIATION from the
  brief: the "exit tile once discovered" does not exist in v0.1.0 (level clear =
  all enemies dead; the map format has no exit cell char) — the full map shows
  the level tag instead. Facing tick on the player dot included (brief: optional).
Selftest phases 40-44 (chain 39->40->41->42->43->44->12); suite 181 PASS / 0 FAIL:
- 40 (7a-map-parse-counts): all 6 shipped maps (level01-05 + test64) through the
  REAL LoadMapAuto/ParseMap path: 64x64, exactly one S, mapBadN=0, exact solid
  counts 2268/2236/2192/2173/2229/327.
- 41 (7b-minimap-bounds-render): per map, fully explored: minimap rect inside the
  screen + pixel probes (wall cell gray, player dot blue — probed at the dot
  CORNER, the white facing tick crosses the center pixel).
- 42 (7c-fog-of-war): visited set monotonic over a 4-stop walk (25 cells at
  start), unvisited wall (0,0) never drawn, visited walls gray, no crash.
- 43 (7d-M-toggle): 5 edge-taps -> mapFull 1,0,1,0,1 with pixel probes; a JAKT
  officer fired while the map was open (combat continues); LoadMapAuto closed the
  overlay. No stuck state.
- 44 (7e-w1-wallclip, COMBAT-BRIEF W1 investigation ONLY — the fix itself is pass
  0.2.0-c): enemy adjacent to wall cell (7,13), dodge forced TOWARD the wall with
  seeded DodgeRnd#: 3 glides + 2 teleports, Solid%(Int(enX),Int(enY))=0 EVERY
  frame, all 5 dodges executed. W1 answers: (a) LOSCheck never tests the START
  cell, only cells stepped into — measured (3,2)->(2,2)=1 (open neighbor) vs
  (12,2)->(11,2)=0 (wall neighbor): an in-wall enemy WOULD get losOK and pass the
  fire gate, but its ball dies on the first in-wall projectile substep, so no
  shot ever leaves geometry; and the W1 invariant proves no displacement path
  puts an enemy inside a wall in the first place -> NOT patch-priority on current
  evidence; the LOS start-cell blind spot is a latent hardening note for 0.2.0-c.
  (b) Diagnosis of the dodge displacement path: fully clamped — EnemyDodge
  OpenCell%-checks the side cell (chosen side first, then the other) before
  gliding/teleporting, and the glide pass interpolates in <=0.3-cell substeps
  with per-axis OpenCell% margin checks; spawn, PATROLL drift and BFS walks are
  likewise OpenCell-clamped. No wall clip reproduced.

## SCHLESWIG 6K — sprite z-order (SUPERSEDED by 6M FIX 1)
6K introduced the per-column sprite zbuffer sprDist + SprMark (every drawn
sprite lowered sprDist in its columns). 6M removed SprMark again — see the
6M section above: sprDist is wall-only, inter-sprite order is the unified
painter-sorted billboard list.

## Viewmodel design note (5A-hotfix2)
The viewmodel sits deliberately ~half a gun-width RIGHT of center
(Const vmOffsetX! = 0.06) — Wolfenstein/Quake design. DO NOT "fix" it to
center. Sway/bob/recoil apply to the WHOLE sprite via one gunX/gunY offset.

## SCHLESWIG 0.2.0-b — feel-test pass (captain's notes 2026-11-28)
JOB 1 (minimap bigger + Score HUD collision): corner-minimap cell size one
  step up — base 160 -> 224 in DrawMapOverlay, so 64x64 maps render at cell
  size 3 (192px + border, clamp 1..4 unchanged; full-map clamp 2..12
  unchanged). The live SCORE readout moved from the TOP-RIGHT corner into the
  bottom-left HUD cluster (printed at (hpX0, hudY-68), above the ammo panel,
  yellow as before) — top-right now belongs to the minimap alone.
  Selftest 41 (7b) auto-adapts via the mmcs/mmx0 vars and still asserts the
  rect inside the screen + wall/player-dot pixel probes on all 6 maps.
JOB 2 (fog-of-war radius): reveal radius 2 -> 4 (the playing-frame visited
  mark loop is now Int(p)-4..Int(p)+4). Selftest 42 (7c) re-probed: 81 cells
  visited at the (7,4) start (9x9, none clipped), monotonic growth, hidden/
  visited wall probes unchanged.
JOB 3 (start angle faces UP — RULE, not constant): new shared init
  PlayerStartInit sets px/py from the map 'S' AND angle = -_Pi/2 when the S
  row >= 32 (faces up; Y grows downward), else +_Pi/2 (faces down). Applied
  at the 3 real init sites: StartRun, LoadLevel, dead-R->menu reset.
  Campaign maps (S row 59) land on UP; test64 (S row 1) on DOWN (into the
  interior). DEVIATION vs 6G FIX 5, reported: FaceNearestEnemy is NO LONGER
  CALLED at StartRun/LoadLevel (the label remains; selftest 36 still tests
  the label directly) — otherwise the up/down rule could never be the
  effective start facing and "campaign start: player faces UP" would not
  hold in real play. Consequence for the replay fixtures (tools/*.py): they
  were aimed at the old 6G nearest-enemy/east facing; since every fixture
  map has < 32 rows the rule faces them SOUTH, so ammo/reload/combat/
  zorder fixtures now place S near the north edge with the target
  (pickups/weapon/enemy) along the south column (combat got a long south
  walkway so sprint scenarios cannot corner the player). New selftest
  phase 45 (7f-start-angle): per shipped map
  asserts the rule after PlayerStartInit (6 maps) + a minimap facing-tick
  pixel probe (tick endpoint white) on level01 (up) and test64 (down);
  chain 44 -> 45 -> 12.
JOB 4 (dodge doc): README "What's inside" gained one factual line: enemies
  dodge incoming shots.

## SCHLESWIG 0.2.0-c — COMBAT (fire discipline, readable fights, player dodge)
JOB 1 (W1 closure): LOSCheck now tests the START cell too — an in-wall unit
  can never get losOK (0.2.0-a measured the blind spot in selftest 44's log
  note; the note text is updated). Selftest 46 (8a): in-wall JAKT musketeer
  enSeen=0 + 0 balls in 1.5 s; open->open LOS unaffected + positive-control
  fire. W1 is CLOSED: no fix required beyond this hardening; phase 44 remains
  the permanent regression guard (dodge displacement paths proven clamped).
JOB 2 (fire discipline):
  (a) enFireT = Timer + 1.0 s is armed at the PATROLL->JAKT transition (pass 1)
      AND at aggro-on-hit (EnemyTakeHit, only on the 0->1 transition) — no shot
      the same frame as detection. The detect alert sound stays as-is.
  (b) Ball shooters U/O/K get a visible windup ~0.5 s before EACH ball:
      enWindOn/enWindT! state, a bright marker above the sprite head in render,
      and a trigger-click (new SND_CLICK). G's mortar keeps its own telegraph.
      Windup cancels when the fire gate closes or the shooter leaves its band.
  Selftest 47 (8b): first ball lands >= 1.4 s after detection (1.0 arm +
  0.5 windup), windup flag observed, no shot within 1.0 s.
JOB 3 (ranges + spread): etMinR/etRange raised — O 2-10 (was 2-8), U 3-9
  (was 3-5.5), K 2.5-11 (was 2.5-7), G mortar 0-12 unchanged. Detection is
  still 6 cells, but once JAKT the player cannot back off past etRange.
  Enemy ball spread now scales with distance: spr! = (AiRnd#-0.5)*(0.08 +
  edist*0.02) — same pattern as the player MG. Selftest 48 (8c): register
  values, same-seed dev near(3) < far(9), edist 11 > range -> no ball.
JOB 4 (PLAYER DODGE, design locked 2026-11-27): SPACE = sidestep burst.
  Direction = current strafe key (A left / D right), else a short backstep.
  0.25 s burst at 3x speed with the SAME OpenCell% wall clamps as walking
  (no clip; selftest 49 probes Solid% every dodge frame). i-frames 0.25 s
  (plIF gates enemy balls, melee AND mortar splash). Cooldown 1.8 s
  (plDodgeCD!, edge-triggered via plDodgeKeyPrev). FOV kick = shakeT + new
  SND_DODGE whoosh. Reset in StartRun/LoadLevel/dead-R. Selftest 49 (8d):
  dodge fired+moved, cooldown blocked spam, i-frame ball in range = no
  damage, control ball without i-frames = damage (slow ball spSpd=1 so the
  0.35 hit radius is reliable at any fps — a fast ball tunnels past it).
  README Controls line next to the enemy-dodge line.
JOB 5 (Shift+weapon switch): InKey$ reports Shift+1 as "!" etc., which never
  matched the "1".."5" digit test. The switch now maps ! @ # $ % -> 1..5
  (dkey$), plain digits unchanged. Selftest 50 (8e): "!" "@" "#" "$" switch
  owned weapons, "%" on unowned = NOP, plain "2" still works.
New sound ids: SND_DODGE = 11, SND_CLICK = 12 (SND_COUNT = 12; fas11 loops
  1..SND_COUNT so they are covered automatically).
Selftest chain: ... 44 -> 45 -> 46 -> 47 -> 48 -> 49 -> 50 -> fas12.

## SCHLESWIG 0.2.0-c addendum (jobs 2c + 6, on top of 7bcb087)
JOB 2c (muzzle-consistent enemy shots): enemy balls now spawn at the MUZZLE —
  0.35 cells from the shooter center along the final (spread) shot direction,
  same flat z — so the first frame is IN FRONT of the sprite (nearer depth =
  drawn after it) instead of above the head/overlapping the stomach. Guard:
  if the offset cell is solid, the offset clamps back (0.35 -> 0.15 -> 0) —
  a ball NEVER spawns inside geometry. Selftest 51 (8f-muzzle): 3 real enemy
  balls, each with positive offset toward the player and an OPEN spawn cell.
JOB 6 (blunderbuss random scatter): the wpPellets>1 branch (blunderbuss only)
  now draws per-pellet RANDOM angle pang = angle + (Rnd-0.5)*2*wpSpread! plus
  ±10% per-pellet speed jitter — a scattered disc, not a rigid starburst.
  Register UNCHANGED (6 pellets / dmg 2 / spread 0.18 — the L8506 lock phase
  passes untouched); MG distance-spread path untouched; player balls still
  have no lifetime counter (die on collision only). Selftest 52 (8g): seeded
  Rnd — all pellets within ±0.18 of aim, speed jitter within ±10%, two seeds
  give different angle sets, close-range shot damages, wall shot dies on
  geometry. Chain: 50 -> 51 -> 52 -> fas12. Suite 198 PASS / 0 FAIL.
NOTE: the replay suites share /tmp/schleswig_replay.scr + .log — run them
STRICTLY SEQUENTIALLY, never in parallel (parallel runs clobber the shared
script/log and fail on timing artifacts, not on game bugs).

## SCHLESWIG 0.2.0-c.2 — windup = weapon lift, ball from the gun (feel-test follow-up 2)
- Amber box above the head RETIRED (André read it as a projectile). enBuf& has
  only 2 walk frames — NO aim-ansatz frame exists — so ALL ball-shooter types
  (U/O/K) get the painted weapon-raise overlay: a barrel line rising from the
  hand zone (62% of ESH) to aim height (34%) over the 0.5 s windup, bottom-up,
  mapped buffer->screen via EnemyEyeRect and z-clipped per column. SND_CLICK
  stays at the end of the windup.
- Ball origin = the gun: spawn z enZ+0.5 -> enZ+0.65 (weapon/chest height;
  hit band |prZ-0.5|<0.5 still connects since |0.65-0.5|=0.15<0.5; walls at
  z<1 still stop it), forward muzzle offset 0.35 -> 0.5 cells (guard chain
  0.5 -> 0.15 -> 0, never inside geometry).
- Selftest 47 (8b) re-probed: cue = enWindOn overlay state + c47amber pixel
  probe (NO amber above the head). Selftest 51 (8f) re-probed: offset >= 0.5
  toward player, open spawn cell, z=0.65. Suite 198 PASS / 0 FAIL.

## SCHLESWIG 0.2.0-c.4 — TESTRANGE mode (ARENA / default.map only; campaign untouched)
ARSENAL-9-1-R2: godmode is now J (G throws the fire pot), N spawns a skeleton, H tops the bag up.
DESIGNNOTE: testrange is André's feel-test tool, NOT game content. The campaign
weapon-progression rule (axe + musket at start, the rest earned) is unaffected.
No new map chars.
- START-GRANT on ARENA (StartRun, gameMode$="arena" only): all 5 weapons owned,
  all mags full, all ammo pools at cap (fixes 6a-j "pickups far among enemies").
- Auto wave spawner OFF on ARENA: SpawnEnemies still resets the pool but sets
  nSlots=0 and deactivates all slots on arena; the win trigger is also disabled
  on arena (K-clear / empty arena must never flip to result).
- Spawn keys (ARENA only, edge-triggered): Z X C V B = FOOT/OFFICER/MUSKETEER/
  CAPTAIN/GENERAL via TestRangeSpawn — target ~5 cells ahead of aim, snapped to
  the nearest OPEN cell with LOS to the player (else HUD "NO SPAWN CELL"), max
  10 active (else "MAX 10 ACTIVE"), JAKT-promoted from register data with the
  0.2.0-c fire-discipline arm (enFireT=Timer+1). enZigT=0 so etHold re-rolls.
- K = clear all enemies; G = godmode toggle (hp locked each frame on arena, hit
  feedback + dmgTaken still count); H = heal + refill (hp=100, pools at cap,
  mags full). HUD hint (arena only, bottom-right): "TEST: Z X C V B spawn ·
  K clear · G god · H refill".
- Selftest phase 54 (8h): (a) arena grant + campaign start untouched, (f) 10 s
  no-auto-spawn, (b) Z/X/C/V/B exact register types on LOS cells JAKT, (c) spawned
  musketeer engages from its band + fires via the real spawn path, (d) K/G/H,
  (e) keys NOP on level01. Chain 52 -> 54 -> fas12. Suite 207 PASS / 0 FAIL.
  DEVIATION noted: no phase 53 exists at the parent commit (c.3 not in this
  tree), so 54(c) is self-contained; and the musketeer does NOT sustain fire
  while closing to melee in open terrain (etHold is only a BFS tie-break) —
  flagged for the later balance pass, not fixed here.

## SCHLESWIG 0.4.0 — THE FULL CAMPAIGN
LIGHT ENGINE: BuildLightmap runs once per map load and never reads the player
position. light!(cell) = profile floor + the sum of (1 - d/radius) for every
'p'/'w'/'t' that reaches the cell; d is always light cell -> shaded cell, and a
DDA (LightLOS) stops the light at walls and closed doors. The map is static: a
door opened later does not change it. Walls sample the hit cell per rendered column; floor and
ceiling project every screen position to its map cell. Flicker modulates each
light's CONTRIBUTION, never the profile floor, from a seeded LCG per light, so
selftest frames are deterministic. Old single-color floor path: deleted.
CAMPFIRES (LIGHT V2; since LIGHT-ZONES-1 in the FOREST only): the campfire is the diegetic
light of the forest (ProjectCampfires / DrawCampfire, billboard kind 8 with sbT 0, procedural,
flames driven by the light's flicker step). The other acts draw the emitters of the last
section. The map char is the type field. Lights are NON-SOLID. 'p'/'w' burn in their own cell;
't' stays a solid wall cell, its emitter shows in each open neighbor cell. Never draw rings or
decals at a light origin.
BESTIARY: one DATA line per type (BestiaryData), including buffer size, eye dots
and colors. Bipeds and beasts with ET >= ET_RAT, the wolf and the bear are drawn
by DrawBeast in their own buffers; the older Danes keep DrawEnemySprite.
  | char | type | HP | speed | melee | zig | dodge |
  | r | SEWER RAT | 1 | 0.70 | 4 | 3 | 0.20 |
  | C | CRAWLER (blind, no eye dots) | 1 | 0.80 | 5 | 3 | 0.10 |
  | L | LOST SOLDIER | 6 | 0.30 | 10 | 0 | 0 |
  | Y | LOST CAPTAIN (boss, labyrinth05) | 15 | 0.35 | 15 | 1 | 0.10 |
  | Z | RAT KING (boss, sewers05) | 25 | 0.45 | 18 | 2 | 0.10 |
  | h | HATTER'S MAN | 4 | 0.45 | 8 | 2 | 0.30 |
  | H | THE HATTER (boss, hattery01) | 20 | 0.50 | 14 | 2 | 0.40 |
  | E | EXPERIMENT | 8 | 0.40 | 10 | 1 | 0.20 |
  | V | THE SPECIMEN (boss, labs05) | 30 | 0.35 | 20 | 1 | 0.10 |
  | T | TYCHO (boss, tower01; balls dmg 12, 1.0 s) | 40 | 0.45 | 12 | 2 | 0.30 |
KRUTAL (superseded by ARSENAL-9-1-R2, last section; WP_KRUTAL, 'k' on tower01): the player side of the mortar path, 6 flasks
and no other ammo, splash radius 1.5, at least 12 damage anywhere in the splash
(kills every regular enemy). Slot 4 toggles with the machine musket; key 7 also
selects it. The save format follows WP_COUNT, so older saves are INCOMPATIBLE.
SELFTEST: phases 126-131 (registers, 27 maps, light engine, KRUTAL, CAMPAIGN
COMPLETE, evidence dumps docs/dumps/0.4.0-*). The phase filter skips the highest
listed phase; list one extra (for example 170) after the ones you want. Phases
that lean on a neighbour (7, 15, 16, 27, 79) fail when filtered out alone.
Several probes mix a frozen dt with a wall-clock limit: run them unloaded.

## MAPS V2 — main path, exits, materials
EXIT: ParseMap records exX/exY; the trigger sits where the kill-all trigger was
(winNow). FreezeAtLastKill does nothing on a map with an exit; the clock freezes in
FreezeRunTime at the exit. ExitWall picks the wall opposite the niche's open side;
its face seen from the exit cell shows the EXIT material (sign, stair, daylight,
self-lit). Both maps mark the exit green once its cell has been seen.
MATERIALS: MaterialData (name, pattern, parameter, six colors) and ZoneData (letter,
act, wall, floor, ceiling) in Schleswig.bas are the only source; InitMaterials paints
them once. Walls are 32 texel columns stored as vertical color runs; floors and
ceilings 16x16 texels with four blurred levels, faded by distance. PITCH-LINE-1-A-PERF-1:
the blurred levels are stored on coarser aligned grids after the blur (ftGrid% =
16,16,8,4,1 texels per cell; block mean replicated back onto the 16x16 logical
grid, so every read keeps its logical texel index and the per-cell loose-ground
shift (multiples of 4 logical texels) stays integral), the DDA walks
fsStep% = 16/max(grid of the two active levels) logical texels per step, and
same-final-color runs merge into one Line. The light, fog
and side-shade formulas are the 0.4.0 ones; a material only replaces the base color
(pfWall*/pfGnd*/pfCeil* remain the reference averages). Patterns are pure functions
(TexHash%, never Rnd). A new material = one DATA line, plus a Case in WallTex% or
FloorTex% if the pattern is new; a new zone = one ZoneData line + spec.py ZONES.
BOTS: the campaign bot (phase 25) fights 5 s per level, then walks the last steps
into the exit with enemies still alive; the audit bot walks to the exit.
SELFTEST: ExitProbe (exit, keys, enemies reachable with doors shut; nothing sealed) is
used by phases 25, 92, 113, 114, 127; 114 = the cabin, 122 = crossbow before the bear.

## CREATURE AGGRO EYES (pass on top of MAPS V2 c1dd92c)
Forest/creature eye dots render in the aggro-driven color again:
EnemyEyeColor&(enState(i)) — calm = spEyeDark& (20,20,30), JAKT/ANFALL =
spEyeAlertRed& (255,60,60). Positions and count still per type (etEyeX/etEyeY,
mirrored by EnemyEyeBand); only the color source changed. Since 0.4.0 (519c706)
they were fixed per-type etEyeC& colors; at 0.3.0-e.1 (68f6b5b) every enemy used
the aggro-driven color. Affects every enemy on a FOREST-profile map and every
type >= ET_WOLF on any profile. Selftest pins updated: phase 27 (6f-b) sweeps
creature types AGGRO (red expected for all types, one color source for all),
phase 99 + 105 fixtures run their forest enemy AGGRO and count spEyeAlertRed&.
EYE-SIZE-2: the dots are squares centered on the registered positions, sized by
EnemyEyePx%(type, sprite height px, state): aggro 3 sprite texels (min 3 px), calm 2
texels (min 2 px, iris spEyeCalm& + pupil EnemyEyeColor&), capped at 70% of the eye
spacing. The Danes outside the forest keep their EnemyEyeRect strips. Probes 27, 99 and
105 count the exact squares. Phase 133 (22a-eye-size, only with `--phases 133,170`, not
in the full chain) writes the contact sheets docs/dumps/EYE-SIZE-2_*.bmp.

## DEV MENU (pass on top of ac25b3e)
F9 in the start menu or in pause opens state "devmenu" (DevMenuOpen / DevMenuFrame): all
levels of levels.lst grouped by act, plus reload map, back to the start menu, close.
W/S or arrows choose, A/D or left/right change column, E or ENTER goes, F9 or ESC closes;
the mouse works before the first pointer lock. F9 does nothing while playing: pause first.
- A level jump and `--level N` share OpenCampaignLevel (then StartRun), so a jump is a fresh
  run: hp 100, score 0, and the DEV LOADOUT. Clearing the level writes the checkpoint as
  usual (it OVERWRITES the CONTINUE save, granted weapons included).
- DEV LOADOUT (DevLoadout, called by StartRun while devRun = 1): the weapons found on the
  EARLIER maps of levels.lst, read from the map files, so it follows the maps by itself. Level
  1 grants its own crossbow. KRUTAL is never granted, its pickup on tower01 brings it. Pools
  of owned weapons: bagStock minus one pickup (A30 B40 C36 D10 q14 z8); magazines full. In hand: the
  machine musket, else the musket, else the crossbow.
- devRun is set by a jump, a dev reload and `--level N` with N given; cleared by the start-menu
  rows, PLAY AGAIN and "back to the start menu". `campaign`, `audit` and CONTINUE never grant.
- Reload reads the current map file again, runs StartRun and grants the loadout of that map
  again (a map outside levels.lst: that of the end of the campaign; the arena: its own full
  grant). RESTART in pause does the same during a dev run. Back to the start menu gives
  the no-argument start menu (campaign / arena); a map opened as an argument keeps its own.
- Look: a printed sheet of 1676 (paper, black ink, red lead on the chosen line), headings in
  the carved title letters (ttlG$). Selftest 132 (21a-dev-menu, 21b-dev-loadout) drives it
  with real keys, logs the loadout of all levels and writes docs/dumps/dev-menu_register.bmp
  and DEV-MENU-LOADOUT_jumps.bmp. It is the end of the phase chain.

## SCHLESWIG WOLF-AGGRO-1 — victim screams, post-aggro search, pack separation (pass on top of 690ab47)
- Wolf alert radius: etRoarR!(ET_WOLF) = 10 cells (was 8; bear stays 10, Danes 6).
- Victim death-scream: in EnemyTakeHit's LETHAL branch, BEFORE AddCorpse/enActive=0,
  `If hitSilent = 1 And enType(hitE) = ET_WOLF Then roarE = hitE: Gosub EnemyRoar`.
  Only silent-bolt (crossbow) lethal hits on wolves scream; every other kill path is
  unchanged; the enRoared latch prevents a second scream after an earlier yip; the
  projectile stays silent (wpSoundR!(WP_CROSSBOW)=0, fire block only calls SoundWake
  when wpSoundR!>0). SoundWake wakes only CALM (enState=0) enemies within the radius,
  forest animals after the 0.3-0.5 s seeded delay, hunting the SCREAM ORIGIN.
- Direct probe EnemyTakeHit call sites set hitSilent=0 explicitly (10 sites) — hitSilent
  is a shared global and stale values would otherwise trigger screams in fixtures.
- Post-aggro search (Case 1, inside `If bearGo = 0`): new wolfSearch flag — an ET_WOLF
  with lostT = Timer - enLastSeen > 2 s AND within 0.6 cells of its enLx/enLy skips the
  whole arrival-pull movement block (`If wolfSearch = 0 Then ... End If`), so the existing
  prowl (enCalmT re-target every ~1.5 s, seeded AiRnd#, radius 2-3 cells around
  enLx/enLy, OpenCell-clamped, move at enSpd*dt*0.5) runs ALONE. Previously both ran in
  the same frame and the full-speed pull back to enLx/enLy overpowered the half-speed
  prowl = frozen wolf at the destination. Other species keep the exact old order. Pass 1
  sight (losOK And edist<6) refreshes enLastSeen/enLx/enLy -> lostT<=2 -> chase resumes.
- Pack separation: after the pass-2 enemy loop, before UpdateProjectiles, two relaxation
  iterations over active ET_WOLF pairs (j>i); pairs closer than 0.5 cells are pushed
  symmetrically apart toward exactly 0.5 cells along their axis (exact stack -> +x),
  per-axis OpenCell-clamped with the same 0.2 margin as movement. Melee only ever
  damages the player (edist), so wolves never hurt packmates.
- Selftest: probe 101 (16a-pack-yip) fixture repositioned for radius 10 — observers sit
  perpendicular to the player-spotter axis (patrol drift 0.2 cells/s must never bring
  them within the 6-cell sight range); probe 107 (17a) rewritten for the refined silence
  ruling (projectile + non-lethal hits silent; lethal hit = exactly one scream, pack
  woken hunting the scream origin; enLx/enLy tolerance 0.35 absorbs pre-impact patrol
  drift). New phases 135-140 (23a-23f) chained 132 -> 135 -> 136 -> 137 -> 138 -> 139 ->
  140 -> STRestore -> 12 (fas12); filter example: `--phases 135,136,137,138,139,140,170`.
  Phase 27 (6f-c ball scan) depends on neighbor 26 leaving prZ(0)=0.5 — filter 26 in.
- Chosen values (captain retains feel approval): search re-target interval ~1.5 s,
  search radius 2-3 cells, search speed enSpd x 0.5, separation radius 0.5 cells,
  arrival threshold 0.6 cells, lostT threshold 2 s (all pre-existing prowl constants
  reused; only the pull-skip and the separation pass are new).

## SCHLESWIG ARSENAL-9-1-R2 — nine weapons, unlimited bag, throwables, skeletons
Register = WeaponData / AmmoData / ThrowData in Schleswig.bas, two DATA lines per weapon; balance
changes need no code. Slot order = key order = order of first appearance in the campaign:
  | key | const | found on | fire path | role |
  | 1 | WP_AXE 0 | start | swing | free, always there |
  | 2 | WP_CROSSBOW 1 | forest01 | bolt | silent, 4 dmg, slow |
  | 3 | WP_MUSKET 2 | forest05 | ball | the plain gun |
  | 4 | WP_STAR 3 | labyrinth01 | SwingStep: windup .45 / strike .1 / recovery 1.05 s | 6 CRUSH, skeletons |
  | 5 | WP_SIPHON 4 | citadel02 | flame jet, life .5 s, burn 1 per .5 s for 2.5 s | crowd at 3-4 cells |
  | 6 | WP_MG 5 | citadel03 | fast balls | rate of fire |
  | 7 | WP_CANNON 6 | citadel04 | mortar arc, CRUSH splash 2 / 40 | corners, skeletons |
  | 8 | WP_GLOBE 7 | labs01 | GlobeDischarge: hitscan cone .35, 7 cells, jumps 2.5 | 6 / 4 / 3, packs |
  | 9 | WP_KRUTAL 8 | tower01 | ChargeStep + KrutalBlast, 1.2 s, splash 3 / 24, min 12 | Tycho, x1.5 on bosses |
The FIRE SIPHON took the place of the blunderbuss (a second musket in all but name).
- SELF-DAMAGE is data (wpSelf!, wpKnock!): cannon x1, KRUTAL x.5 and a push of up to 1 cell.
- BAG: ammoN(1..7) is _INTEGER64, only BagAdd adds to it. No cap. bagMax&& = 9000000000000000 is the
  numeric guard (below 2^53, so Str$/Val in the save stay exact). bagStock = what arena, refill (H) and
  dev loadout hand out; it is never a limit. Magazines: 1/20/8/1/4/6 (musket, siphon, MG, cannon, globe,
  KRUTAL); the crossbow loads from the bag. HUD: "AMMO: n/max  BAG n".
- DAMAGE CLASSES: every caller of EnemyTakeHit sets hitCls (CL_*); the funnel resets it. ImmTo%(type,
  class) is the one immunity rule: ET_SKEL takes CL_CRUSH only (morningstar, cannon shell). Flights ask
  ImmTo% too, so a shot that cannot hurt an enemy passes through it.
- THROWABLES: thN(1..3), thCap 3 of each, keys F / G / T. FlyThrow = ballistic, substeps of 0.1 cell.
  Pools (poK/poX!/poY!/poT!/poN!, POOL_MAX 12, the one nearest its end gives way) tick in ArsUpdate,
  seconds of dt. Enemy / player damage per tick: torch 1/2 per .5 s (r .8, 10 s), fire pot 2/4 per .5 s
  (r 1.4, 6 s, blast 8 in 1.5), quicksilver 2/3 per 1 s (r 1.6, 14 s). Fire pools light the map through
  dynL!, apart from the static lightmap; quicksilver does not.
- SAVE_VERSION 2. Version 1 saves are INCOMPATIBLE (loud). Payload: 11 fields, magazines, bag, throwables.
- MAPS: spec.py EXTRAS places the new things; generate.py carves the same levels as before and only adds
  them. default.map is edited by hand. KRUTAL flasks exist on tower01 only.
- SELFTEST: 142-149 (25a-25h) chained 140 -> 142 -> ... -> 149 -> 151; 150 (25i, filter only)
  writes docs/dumps/ARSENAL-9-1-R2_{weapons,action,world}.bmp. Helpers ATRoom / ATEnemy / ATStep run the
  real weapon code with a chosen dt and no frames in between.

## SCHLESWIG KEY-PROGRESSION-1 — required key gates
| maps | required, in order | optional vaults |
|---|---|---|
| forest05, sewers05, hattery01 | bronze | bronze |
| labyrinth05 | bronze | bronze, iron |
| citadel05 | bronze, silver, gold | silver, gold, iron |
| labs05 | bronze, silver, gold | bronze, platinum |
| tower01 | bronze, silver, gold | platinum |
| citadel01 / 02 / 03 | none | bronze / silver / bronze + silver |
| the other 17 | none | none |
- DATA: spec.PROGRESSION (keys, gates, vaults with their contents). A key type may serve a gate
  AND a vault of one map (CORRECT-1): they are told apart by their cells, gate = on the main path.
- GENERATOR: Map.gate_pass runs last, on the finished map, without random numbers: it takes off the vault keys of the
  carved layout (the b/s/g of ROSTER; its vault doors stay locked), closes narrow places of the main path between two packs with two door
  cells (+ wall for the rest of the width) and lays key n ONE step beside the path between gate n-1 and gate n, so it is
  seen but has to be picked up on purpose. Nothing else moves; maps without gates are not touched.
- VALIDATOR: main path = S -> X with the required gates open. check_keys: staged BFS from no keys; exit shut without
  the required keys; leave-one-key-out per key; no key behind its own or a later gate; keys in gate order; no enemy
  within 4 path steps of a gate; vaults never needed, contents as in PROGRESSION; nothing closed for good.
  `--table` prints the gates as the last MapTable column.
- ENGINE: doors, keys, HUD and save are the old ones. ExitProbe finds the required gates from the map itself (epReq$,
  leave one out) and the pick-up order (epOrd$); MapCheck compares both with the table. It leaves all doors shut:
  before measuring a walk use epOpen$ = epReq$: Gosub EpDoors.
- BOTS: BotGoal = the exit if the keys in hand lead there, else the nearest key in reach; BotBfs counts doors whose key
  is held as open. The audit bot and the campaign bot (6c-d) both use it. 6c-d no longer teleports to
  pickups behind closed doors and checks the key / gate order on every gated map.
- REPLAY TOKENS: "@x,y,deg" walks to a cell and faces deg, "!name" saves /tmp/schleswig_replay_name.bmp.
- SELFTEST: 149 -> 151 (26a-key-gates) -> 152 (26b-key-bot) -> STRestore -> 12.
- PARALLEL RUNS: every selftest writes /tmp/schleswig_*; run groups side by side only with a private /tmp each:
  unshare -Urmn sh -c 'mount -t tmpfs t /tmp; ... python3 tools/run_isolated.py --backend x11 ...'.

### KEY-PROGRESSION-1-CORRECT-5 — carried keys
| key | char | door | RGB (key = door tint) | pickup | optional vaults |
|---|---|---|---|---|---|
| iron | j | 4 | 96,96,96 | sewers05 (43,24) | labyrinth05, citadel05 |
| platinum | a | 5 | 228,238,248 | citadel05 (8,12), behind the gold gate | labs05, tower01 |
- SCOPE (Andre's ruling): only iron and platinum are carried across levels (hasIron, hasPlat). Bronze, silver and gold are
  cleared at every level start, so each required gate still needs the key of its own map. No key is ever consumed.
- StartRun alone clears the carried keys. Death and RESTART LEVEL keep them. The dev loadout grants those of the earlier maps.
- HUD order: B I S G P. SAVE_VERSION stays 2, one more line at the end of the file.
- DATA: spec.CARRIED, PROGRESSION carry / vaults. GENERATOR: Map.carry_pass runs after gate_pass, without random numbers,
  and only turns '#' into the new room and '.' into the key. VALIDATOR: check_carried = one pickup, exactly two vaults,
  both on later maps; check_keys = exit and required keys reachable with every vault door blocked.
- BOTS never open 4 / 5 (BotBfs). Selftest pins and phase 151's gate search were adapted but NOT run.

## SCHLESWIG LIGHT-ZONES-1 — one light fitting per act, darker profiles
| act | kind (EmitterData) | light RGB | where |
|---|---|---|---|
| FOREST | 0 campfire, unchanged | p 255,140,40 / w 255,190,90 | floor |
| SEWERS | 1 BRACKET TORCH | 235,132,44 | on the wall |
| LABYRINTH | 2 BASKET CRESSET | 240,140,46 | on the wall |
| CITADEL | 3 WALL LANTERN | 240,146,56 | on the wall |
| HATTERY | 4 HANGING OIL LANTERN | 235,148,58 | on a chain from the ceiling |
| LABS | 5 ALCHEMICAL BRAZIER (green) | 90,190,110 | tripod on the floor |
| TOWER | 6 CANDLE STAND | 235,150,66 | floor |
| TOWER zone O | 7 STAR WINDOW, steady | 140,158,205 | painted on the wall face |
- DATA: EmitterMap (kind per act for t, p, w), EmitterData (color, flame, place, size, picture in letters), EmitterColors. A new
  fitting = one EmitterData record + a number in EmitterMap. Kind 8 = the tripod with a warm flame for 'p' outside forest and labs
  (no campaign map has one). Radii and flicker stay with the map char.
- CODE: BuildLightmap -> EmitterKind sets emK(li); ProjectCampfires branches to ProjectEmitter when emK(li) > 0; Case 8 of the
  billboard draw picks DrawCampfire / DrawEmitter / DrawStarWindow by sbT. The window has its own depth per screen column.
- CEILINGS: ceiling materials hold finished colors, pfCeil was never drawn. DimCeilings now scales them once at start by
  ProfileData ceiling / CeilingPaint (the ceiling they were mixed for). MaterialData itself is unchanged.
- Radii must not exceed 4: RecolorLight only visits that far.
- The selftest pins (ProfileLock, phases 113-128, LM_HASH_F01&) carry the new values but were NOT run.
