PASS PERF-1-FIX
TYPE: LOGIK / Vibe CLI
THINKING: high

This is a real fix pass for low render FPS and FPS-dependent simulation speed.
Do not turn it into a documentation-only or diagnosis-only pass. Measure first,
then fix the proven root causes within the scope below.

This prompt supersedes earlier PERF-1 chat prompts and their old parent IDs.

START:
Read repository AGENTS.md, the active Schleswig log, and the current pass card.
Save this prompt as the pass card only if required by AGENTS.md.

Expected starting point reported by the captain:
branch main
HEAD f9fe16b9e54439fe0700c76797e0e1243f791202
parent a0f6d27ef2bdb9e38df6029cb9ec594a6ff532b0

Verify the actual branch, full HEAD, and git status yourself. Do not trust these
copied values. Expected untracked files are only end and schleswig.sav.

Stop and report if the actual state conflicts with AGENTS.md, the active log,
or the expected starting point. Do not reset, revert, clean, commit, or push.
Preserve every dirty and untracked file, especially schleswig.sav and end.
Do not kill PID 94446 or Xvfb :99.

PROBLEM TO SOLVE:
1. The captain reports roughly 33 render FPS and sluggish play on all maps.
   Earlier Xvfb measurements around 53-56 FPS do not prove that the normal
   Wayland desktop is fixed.
2. Game speed appears to depend on render FPS, causing slow motion.
3. CLOCK-1 corrected the tested sim/wall ratio to approximately 1.0, but
   PERF-60 is not complete and the mixed wall-Timer/dt architecture remains.
4. The slowdown appeared after textured walls, floors, and ceilings were
   introduced, but that correlation is not yet a proven root cause.

Measure render FPS and simulation speed separately:
- render FPS = presented frames per wall-clock second
- simulation speed = simT advance per wall-clock second
- raw frame-time distribution and number of frames hitting the dt clamp

Use the same map, camera position, and scene for every comparison. Cover at
least two maps from different acts, preferably forest01 and sewers01 or the
equivalent maps named by the active log.

Measure on the captain's normal Wayland desktop when available. Otherwise use
the established Xvfb setup and label the results explicitly as Xvbf-only,
not as proof of desktop performance.

BASELINE AND PROFILING:
Identify the relevant pre-texture or pre-MAPS-V2 comparison point from actual
local history and the active log. Do not invent a last-known-good commit.

Reuse verified existing binaries where possible. Use at most:
- one deliberate baseline build
- one instrumented diagnostic build
- one final canonical build

Profile the shared update/timing path and the render sections separately:
walls, floor/ceiling, sprites/billboards, lighting, and HUD.

Use static inspection plus targeted measurements. No broad ablation matrix,
brute-force builds, retry loops, or rerun-until-green.

FIX ONLY THE PROVEN ROOT CAUSES:
For timing:
- Remove measured frame-rate-dependent behavior from update/logic code.
- Preserve CLOCK-1 and its wall-clock correction.
- Do not remove or raise the 0.05 dt clamp. If measurements show that the clamp
  itself is the dominant remaining cause, stop and report the evidence for a
  captain decision instead of silently changing the time doctrine.

For rendering:
- Optimize the measured hot path in the textured wall/floor/ceiling renderer
  or shared render loop.
- Prefer removing redundant per-pixel or per-frame work and caching invariant
  calculations over changing visual quality.
- Produce before/after dumps from the identical map and camera angle.
- The rendered result must remain visually equivalent. Any intentional visual
  change requires the captain's approval.

Preserve CLOCK-1, STExit, the fas15f fixes, the fas16d test-side fix, and swept
player-ball-vs-enemy hit testing.

Do not change maps, material assignments, texture style, lighting look, assets,
audio, menus, campaign content, weapon stats, HP, cadence, movement, enemy AI,
or balance. Enemy-ball-vs-player hit testing and the reload/melee balance issue
remain excluded.

The persistent visual streaks/texture-rendering artifact are a separate Claude
graphics pass. Do not mix that visual fix into this performance pass.

If another defect is found, report it without fixing it unless it is directly
on the measured root-cause path for this card.

TESTING:
Run tests from a disposable, save-free working directory so schleswig.sav does
not alter menu input and docs/dumps/*.bmp are not overwritten. Verify the save
MD5 before and after testing.

Everything changed must be tested. Review the complete diff statically before
the final build.

Required final gate:
- canonical build exit 0
- validator OK for all 27 maps
- before/after FPS, simulation-speed, and frame-time measurements
- before/after visual dumps for affected rendering
- one full canonical selftest
- the five replay suites once from a save-free cwd

If the full selftest stops at the known out-of-scope 15e-danish-ceiling failure
in phase 97, document it and execute the previously uncovered phases 98-132
once using the correct phase-filter semantics. Verify from the log which phases
actually executed. Do not chase or repeatedly rerun phase 97.

If an in-scope gate fails, fix its root cause and rerun only the affected gate
once. Document out-of-scope failures without chasing them.

FINISH:
Update only the Working-on status and pass card required by the repository
workflow. Set strBuild$ from the actual parent HEAD if required by AGENTS.md.

Leave all implementation changes uncommitted for Vibe review. Do not commit or
push.

Report:
- actual branch, HEAD, and git status
- baseline and final render FPS and simulation speed, with environment labeled
- measured root cause and exact code changes
- files changed and complete diff
- build, selftest, replay, and visual-comparison evidence
- remaining failures and unexecuted coverage
- confirmation that manual visual, feel, and release approval is still pending

If no root cause is proven, make no speculative optimization. Preserve the
working tree and report the measurements and exact blocker.

TOKEN BUDGET:
Be deliberate, plan before acting, and prefer one well-reasoned attempt over
retry loops. Do not brute-force builds or tests. If blocked, stop, document the
blocker, and report. Slow and correct beats fast and wasteful.

---

# RESULTS ADDENDUM (pass completed, UNCOMMITTED — awaiting Vibe review)

## Identity
- Branch main, parent HEAD f9fe16b9e54439fe0700c76797e0e1243f791202 (STABILITY-PASS).
- strBuild$ bumped a0f6d27 -> "f9fe16b". Files changed: Schleswig.bas (implementation),
  AGENTS.md (Working-on only), this card. schleswig.sav and end untouched
  (sav MD5 6c650d6c72e30894007c4942b2c85d9b before and after all runs).

## Measured root cause (all numbers Xvfb :99 1920x1080 only — NOT desktop proof)
- Profile (instrumented diagnostic build, per-section _UPTIME markers): floor/ceiling
  spans 6.8-8.4 ms + wall DDA loop 6.2-9.1 ms = 75-80% of frame; full-screen
  buf&->display& blit 2.82 ms (13-17%); update/lighting/billboards/HUD/present all
  <= 0.5 ms. Render-bound, not simulation-bound.
- Regression window: pre-texture 519c706 baseline 94.2/86.6 fps (forest01/sewers01)
  vs current-binary-on-old-maps 55.6/45.6 fps -> the material/texture layer cost
  ~1.7-1.9x, confirmed as the slowdown source.

## Changes (Schleswig.bas only)
1. Solid%: char-code decisions (35/32/116 wall, 46 floor, 100/49/50/51 door with
   doorOpen%, OOB solid) — semantics verified char-for-char identical to
   CellAt$/WallChar%/DoorChar%; removes Mid$ alloc + string compares from the DDA.
2. Wall run Line color: inline _RGB32 packing (0xAARRGGBB, red high byte).
3. FloorSpan/CeilSpan: inline LtClamp% (Int + clamp 0..255, exact replica) + packing.
4. DrawFloorCeil per-row hoists (mapW*fsLn, mapH*fsLn, pfZone(areaProfile)).
5. directRender: when selftest=0 and shakeT<=0, render straight to display& and skip
   the full-screen blit (selftest/shake keep the buf& path; probes unaffected).
6. DIMs for the new working vars; strBuild$ -> "f9fe16b".
Equivalence proof: wall br!/bg!/bb! proven within [0,255] on every path (shaded
branch clamps <=255 explicitly and all factors >=0; lit branch only runs for
materials with colors <=255 x wsS!<1 — DOOR's 290/360 colors never reach the lit
branch, mtP!=6); LtClamp% replicated exactly; E5 pure loop-invariant hoists;
E6 straight 1:1 blit skip with full-screen floor+ceiling coverage every frame.

## Builds (deliberate, sequential)
1. Baseline 519c706 worktree build (exit 0). 2. Instrumented diagnostic build
   (exit 0). 3. Final canonical build (exit 0) — first attempt had R/B swapped in
   the inline packing (red cast, caught by the visual gate). 4. Rebuild after the
   packing fix (exit 0) — gate-fix rerun, documented. Final binary MD5
   25b41e90ec41b56a876310ab4fccb442 (== repo binary, newer than source).

## Before/after (Xvfb :99, replay mode, fixed spawn camera, 15 s playing)
- forest01: 59.0 -> 76.1 fps (+29%); sewers01: 45.7 -> 56.7 fps (+24%).
- sim/wall ~0.9975 both before and after; dt clamp (0.05) never hit; rawMax frame
  time improved 31-37 ms -> 27-31 ms. CLOCK-1 sim timing preserved.
- Captain's ~33 FPS Wayland desktop report NOT reproduced here (Xvfb gives 46-76);
  desktop measurement instructions left for the captain — all numbers Xvfb-only.

## Visual equivalence evidence
- forest01: before/after world pixels BYTE-IDENTICAL; only HUD text differs
  (FPS counter 59 vs 75, SCORE 9975 vs 9980 — dumps ~1 s apart in sim time).
- sewers01: 8-run statistical study (4 runs per binary, random kill times).
  Cross-binary diff distribution (meanAbs 0.71-15.4) fully overlaps within-binary
  distributions (before 1.59-10.76, after 0-12.09); near-phase-matched cross pair
  B1 vs A2 meanAbs 0.708 with signed channel means <= 0.34 (no systematic shift);
  large >24 diffs occur equally within the same binary (fire flicker ±15% on lit
  walls). Two after runs byte-identical when the same flicker step is caught.
- 15h-citadel-pinned-frame pixel hash byte-identical parent vs child
  (h=1398483913 bh=1398483913 rh=1184275973 on both).
- Harness lesson: QB64-PE buffers log writes until close, so mid-run frame-triggered
  dump capture via log tailing is unreliable; _SaveImage itself overwrites correctly
  (verified by mtime/md5 sampling).

## Gate evidence
- Canonical build exit 0; VALIDATOR OK (all 27 maps).
- Full selftest (from save-free /tmp/perf-gate): 275 PASS, stop at the known
  out-of-scope 15e-danish-ceiling (phase 97) — byte-identical stop to the parent
  baseline recorded in AGENTS.md (275 PASS + 15e@97). First gate attempt aborted
  earlier at 6d-c only because the disposable cwd lacked README.md (test reads it
  relative to cwd); environment fixed, rerun documented — not a code failure
  (color-uniqueness check itself passed, bad=0).
- Phase filter coverage of the rest: 98-100 group -> 15f/15g PASS, 15h FAIL
  (parked; parent run with identical filter gives the byte-identical signature);
  101-132 group -> 77 PASS / 0 FAIL, SELFTEST OK. Filter logs preserved at
  /tmp/gate-child-filter-98-132.log, /tmp/gate-parent-filter-98-132.log,
  /tmp/gate-child-filter-101-132.log. (The full-run log was overwritten by the
  filter runs; its counts and FAIL line are quoted in the pass report.)
- Five replay suites, strictly sequential, binary in save-free /tmp/perf-gate:
  replay_test OK, combat_replay_test OK, pickup_zorder_replay exit 0,
  ammo_replay_test OK x2, reload_replay_test OK.
- No maps, levels.lst, assets, audio, menus, balance, AI, or save-format changes.
  CLOCK-1, STExit, fas15f fixes, fas16d fix, swept hit testing all preserved.

## Remaining / owed
- Captain's normal-Wayland-desktop FPS + feel measurement (this pass could not run
  on the active desktop session without stealing his pointer lock).
- Render interpolation and the mixed wall-Timer/dt architecture remain CORE-1/
  TIMERS-1 work; PERF-60 is not claimed complete.
- Manual visual, feel, and release approval still pending. NO COMMIT made per card.

---

# FOLLOWUP ADDENDUM (PERF-1-FIX-FOLLOWUP pass — audit + verification, NO code change)

## Scope decision
Static audit + A/B measurement found **no defect in directRender and no proven
rendering bug**, so this pass changed **no code**. Schleswig.bas is byte-identical
to the previous pass's uncommitted state (diff still +64/-16 content lines;
`git diff | wc -l` = 175 raw lines incl. headers/context; AGENTS.md +19/-9
Working-on only). All measurement binaries were disposable copies in /tmp.

## Which render path each previous measurement exercised (verified from code)
- Previous FPS runs and visual dumps: replay mode (`replay <map>`), selftest=0,
  no shots fired (script "5 e") so shakeT=0 → the after-binary ran the
  **directRender normal path** (display& direct). Valid normal-path evidence.
- 15h (phase 100) hashes **buf& in selftest mode** → directRender=0 → it never
  exercised directRender; it covers E1-E5 (Solid%, color math, hoists) only.
- Menu frames always rendered direct to display& with a full-screen fill
  (pre-existing behavior, unchanged by PERF-1-FIX).

## directRender audit (static)
- display& = _NewImage(_DesktopWidth,_DesktopHeight) and RW/RH = its dimensions,
  so buf& and display& are always the same size; the skipped blit is a straight
  1:1 copy; directRender draws in the same coordinate space.
- All 76 Point( sites are selftest-guarded (spot-checked the two in the main
  render flow: phase-37 probe and lpHook, both inside `If selftest ...` blocks;
  lpHook even manages _Source explicitly) → no mid-frame pixel read can differ
  between paths in normal play.
- Floor+ceiling spans cover every screen row at any pitch (2-row-tall spans,
  contiguous from horizon both directions, row-end flush present, edge rows
  covered by clipped lines) → no stale-content path in either branch.
- Blit guard consistent within the frame; shake and selftest keep the buf& path.

## directRender A/B (same binary MD5 7c2877d95507334f52e0be61856a413a, strBuild$
## "f9fe16b"; only env SCHLESWIG_RD=0 differs; disposable /tmp/perf2 copy with
## env toggle + section profiling; Xvfb :99 1920x1080, replay mode, spawn camera)
FPS (playing, uniform from replay-log frame counts):
- current forest01: RD=1 (on) 72.7/73.3 vs RD=0 (off) 61.4/60.2 → **+12 fps (~20%)**
- current sewers01: RD=1 56.3/56.0/56.0 vs RD=0 47.7/47.8/47.7 → **+8.3 fps (~17%)**
- old sewers01 (interleaved 3 pairs): RD=1 55.2/54.8/48.5 vs RD=0 47.1/43.5/46.8
  → RD=1 wins every pair (~+7 fps)
- sim/wall ≈ 0.997 and dt-clamp hits = 0 in every run, both paths.
Visual A/B (final dumps, normal path, world rect excl. HUD text):
- forest01: within-A, within-B and ALL cross pairs **byte-identical (0.00%)**
- sewers01: two cross pairs **byte-identical**; all other diffs are flicker-phase
  noise with identical signatures within-A, within-B and cross (e.g. meanAbs
  17.770 appears in all three categories); cross signed channel means symmetric
  around zero (mean dR +0.43). → **directRender ON vs OFF is pixel-equivalent.**

## Re-profile of the optimized code (SCHLESWIG_PROF=1, same disposable binary;
## cumulative averages diluted by fast menu frames — proportions authoritative)
sewers01 RD=1: floor/ceiling ≈4.5 ms + wall DDA ≈4.7 ms (diluted) ≈ **85% of
frame**; update ≈1.2 ms; billboards ≈0.08 ms; **blit ≈0.0001 ms (skipped)** vs
≈1.2 ms diluted (~2-3 ms real, confirmed by clean A/B fps deltas 2.7-3.1 ms)
with RD=0; HUD ≈0.3 ms; present ≈0.2 ms. Histogram: most frames 16.7-22 ms,
zero frames ≥50 ms (no clamp). Rendering into buf& vs display& shifts cost
between sections (floor spans slower into buf&, wall Lines faster) but RD=1 is
net faster in every measured pair. **Remaining hot spot = the textured
floor/ceiling + wall renderer itself** — inherent to the material layer, not a
fixable bug; further gains need design decisions (resolution scaling, renderer
rework, LOD blending) — captain's call, not guessed here.

## Like-for-like verification (this session, same harness, Xvfb :99, identical
## map content verified by MD5; old maps = pre-MAPS-V2 files)
- 519c706 baseline binary re-run this session: old forest01 **91.9 fps**, old
  sewers01 **85.7 fps** (previous session: 94.2/86.6 — consistent).
- f9fe16b parent on the same old maps: **52.4 / 44.3-44.5 fps** → the
  texture-era regression is **1.75x / 1.93x** — the captain's "halving" IS
  reproduced, like-for-like, within one session.
- PERF-1-FIX optimized on the same old maps: **69.1 / ~48-55 fps** (interleaved
  mean ~52) → the optimization recovers +32% (forest) / ~+17% (sewers) of the
  loss; on current maps parent→optimized = 57.5→72.7-73.3 (forest, +27%) and
  42.1→56.0-56.3 (sewers, +33%).
- Residual vs 519c706 after optimization: 1.33x (old forest) / ~1.65x (old
  sewers) — the textured material renderer itself; see hot-spot note above.
- Correction to the previous addendum: the 519c706 comparison isolates ALL
  renderer changes since 519c706 (materials + light engine V2 + CLOCK-1 + ...),
  not the texture layer alone; absolute fps values from the previous session
  were not re-verified except the 519c706 baseline (re-run, consistent).
- Cross-session fps comparisons are unreliable (load variance; one 40.0 fps
  outlier on old sewers01 was a load spike — interleaved repeats gave 48.5-55.2).

## 15h reconciliation (exact assertion, parent/child, preserved logs)
Phase 100 asserts TWO things: (1) live buf& hash == saved+BMP-reloaded hash
(save fidelity), (2) hash == pinned Const C100_HASH_BASE& = 1184275973
(re-pinned at 519c706/0.4.0). FAIL signature ok=1/2 h=1398483913 bh=1398483913
rh=1184275973 means check 1 PASSED (h==bh) and check 2 FAILED: the rendered
frame hash no longer matches the pinned reference. Root cause: **MAPS V2
(dea5cf3/c1dd92c) introduced the material layer, which changed the pinned
frame's pixels; C100_HASH_BASE& was never re-pinned** (constant unchanged since
519c706; default.map itself unchanged since ca7c7d4/0.3.0-d). Parent and child
produce the byte-identical hash 1398483913 → **no regression from PERF-1-FIX**;
this also hash-proves E1-E5 pixel-equivalence in the buf& path. Re-pinning the
constant is a test-evidence decision proposed for a separate small card (the
reference must reflect intended rendering; previous cards parked 15h).
Logs preserved: /tmp/gate2-full.log (275 PASS + 15e@97, signature
ceil=0xFF17120E identical to parent baseline), /tmp/gate2-filter-98-100.log
(15f/15g PASS, 15h FAIL identical signature), /tmp/gate2-filter-101-132.log
(77 PASS/0 FAIL, SELFTEST OK), plus previous session's
/tmp/gate-child-filter-98-132.log, /tmp/gate-parent-filter-98-132.log,
/tmp/gate-child-filter-101-132.log. The previous session's full-run log was
overwritten by its filter runs — marked unverified and re-run once this pass;
result identical (275 PASS + same 15e@97 stop).

## Artifact investigation (captain's bands/streaks/abrupt changes)
- directRender association: **disproven** (pixel-identical A/B dumps, normal path).
- All abrupt changes observed in dumps trace to DESIGN features introduced with
  the MAPS V2 material/light layer: per-cell light quantization (hard brightness
  steps at cell boundaries on floor/ceiling), per-cell wall texture tiling
  (vertical seams where patterns restart each cell), floor LOD density switches
  at fixed distances 1.6/4/9/18 cells + fog-only beyond 30 (one confirmed exactly
  at its predicted screen row: sewers01 row 568 = the d=18 boundary), walls
  switching to flat TX_AVG average color beyond 20 cells, 4-band vertical wall
  shading (hard horizontal edges at point-blank range), loose-ground per-cell
  pattern shift (checkerboard floor patches).
- No misaligned spans, gaps, or non-cell-aligned streaks found in any dump.
- Presentation-level tearing on the captain's Wayland/VRR desktop cannot be
  reproduced or excluded from Xvfb; the game presents via _Display with no
  _Limit and no explicit vsync control. Remains a captain-desktop observation.
- Changing any of the design features above (light interpolation, LOD blending,
  texture atlasing) is a visual design decision — reported, not guessed.

## Replay suites (this pass, sequential, save-free cwd /tmp/perf-gate,
## binary = repo binary MD5 25b41e90ec41b56a876310ab4fccb442)
1. replay_test: OK (rc=0)
2. combat_replay_test: OK (rc=0)
3. pickup_zorder_replay: OK (rc=0)
4. ammo_replay_test: OK (rc=0) — the "x2" is the tool's internal design
   (RUNS=2, each scenario run twice), not an accidental duplicate run
5. reload_replay_test: OK (rc=0, all 15 assertions) — first attempt was cut off
   by the shell's 300 s timeout (not a test failure); the completed run passed
   on its first full attempt. Its previously observed flake history stands.

## State after this pass
- No code change; repo diff unchanged (Schleswig.bas +64/-16, AGENTS.md Working-on).
- schleswig.sav MD5 6c650d6c72e30894007c4942b2c85d9b unchanged; repo
  docs/dumps untouched; no stray processes (pre-existing Xvfb :99 PID 208544 left).
- All evidence under /tmp/perf2-logs/ (A/B + profile + walk runs), /tmp/gate2-*.log.
- Still owed: captain's Wayland-desktop FPS/feel measurement, visual judgment of
  the design-level artifacts above, 15h re-pin decision, manual release approval.
- NO COMMIT made (per card: leave uncommitted for Vibe review).
