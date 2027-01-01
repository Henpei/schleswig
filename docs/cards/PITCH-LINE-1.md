# PITCH-LINE-1 (graphics pass, TARGETED gate, commit/push not authorized)

## Card (condensed from the captain's prompt; the prompt is authoritative)
Priority: the persistent screenshot streaks. Supersedes the broad RENDER-LINE-1 prompt;
SELFTEST-EXIT-1 is paused. Out of scope: exit work, flakes, 15h re-pin, profiling, timing, audio.
Observations: (a) exactly two persistent streaks, one upper and one just below mid-screen, like
tearing but always present; (b) a line that follows the screen when pitching, as if attached at a
fixed distance from the character. Do not assume (a) and (b) share a cause.
Required: pitch, translation, layer isolation, presentation comparison, artifact identity.
Budget: one disposable diagnostic build plus at most one acceptance build.
Fix rule: minimal fix only when proven. If the line matches an intentional LOD/light/material
design feature: stop, report exact evidence and options, do not change the visual design.
Preserve the dirty tree and schleswig.sav; 15e/15h stay known-red.

## RESULT: root cause proven, NO source change (fix rule: intentional LOD feature)
Cause: DrawFloorCeil switches the floor/ceiling texture detail (fsLod) abruptly at the
perpendicular distances 1.6 / 4 / 9 / 18 cells. One distance is one screen row, and the ceiling row
mirrors the floor row, so each switch is a pair of full-width horizontal lines. Introduced with
MAPS V2 (dea5cf3). Shared by every map.

Rows at 1080p (horizon = 540 + pitch; offsets scale with RH):
| distance | ceiling | floor |
|---|---|---|
| 1.6 | -338 | +338 |
| 4 | -134 | +134 |
| 9 | -60 | +60 |
| 18 | -30 | +30 |

- fel.png (captain's screenshot, crosshair y = 388): predicted ceiling 50 / 254 and floor
  522 / 726. Breaks are present at 50, 254 and 726; 522 is the predicted d=4 floor row.
  View reproduced on default.map at about (12.74, 2.5) facing west, pitch 0.
- Pitch +300 / 0 / -300: the lines sit at the same offsets from the horizon every time.
- Translation 0.37-cell steps and a W walk: the switch rows stay put while the texture moves
  through them. The line is camera-anchored at a fixed distance, not world-anchored.
- Layers: floor/ceiling hidden -> lines gone (0.00-0.01 of columns), HUD still drawn. Walls,
  sprites and weapon hidden -> ceiling lines unchanged.
- Causal A/B: always-finest detail removes the 1.6 pair on all 8 maps tested (one per act +
  default.map). Mean RGB step at the 1.6 rows: 3.4-18.2 now, 0.2-1.4 with one detail level.
- Presentation: the lines are in the game's own image dumps, so this is renderer content, not
  tearing. Tearing as an additional effect is not excluded.
- Identity: evidence supports ONE mechanism for (a) and (b). Which of the pairs the captain means
  by "the two" is not certain; 4 cells (-134/+134) fits the wording best.

## Options for the captain (prototyped in the disposable build only)
fps: two runs each, default.map / sewers01, private virtual KWin 1920x1080.
| option | lines | fps |
|---|---|---|
| now | visible | 61-62 / 56 |
| A crossfade each level into the next | 1.6 pair gone, others blended | 54-55 / 49 |
| B switches pushed out to 4/9/18/30 | 1.6 pair gone, the 4-cell pair remains | 59 / 52-53 |
| C always finest detail | no switches; far texture busier, shimmer not judged in motion | 57-58 / 50 |
Steps that remain at the 4-cell floor row with A are texel edges that happen to fall there.

## Limits
- HUD-off toggle in the diagnostic build was faulty; the HUD is excluded by the floor/ceiling
  probe instead (HUD drawn, lines gone).
- Enemies, light flicker phase: light pinned; repeat shot differed only in 145 HUD-text pixels.
- Not run: acceptance build, selftest, replay suites (no source change).
- Finding for the PERF card: with WAYLAND_DISPLAY set the game ignores DISPLAY and uses Wayland;
  under X11 only it opened at 1280x1024. /tmp/perf-measure.py sets DISPLAY=:99 but keeps
  WAYLAND_DISPLAY, and its dumps are 1920x1080, so the "Xvfb-only" numbers were probably
  measured on the real desktop. Not verified.


---

# ADDENDUM CARD PITCH-LINE-1-A (verbatim)

PASS PITCH-LINE-1-A: ALIGNED FLOOR/CEILING LOD FADE

TYPE: GRAPHICS / CLAUDE
THINKING: high
REPO: https://github.com/Henpei/schleswig
ENGINE: QB64-PE
GATE: FULL GATE, but only after the targeted visual acceptance probes pass
Commit: none, not authorized
Push: no

CURRENT CAPTAIN RULING

Implement option A: fade between the floor and ceiling detail levels.

The important acceptance criterion is NOT merely a softer transition.
There must be no CLEAR line, and the textures must line up with each other.
A fade that only softens a misaligned seam is rejected.
The texture pattern must remain aligned through the transition, without jumping,
shifting, doubling, or ghosting.

This addendum supersedes the implementation portion of PITCH-LINE-1 while
retaining its diagnostic evidence. SELFTEST-EXIT-1 remains paused and is out
of scope.

IDENTITY

Verify and record the actual local branch, full HEAD and parent, git status,
strBuild$, active selftest baseline, and current source diff in STEP 0.
English comments are required for all new comments.

The previously reported branch main and HEAD
f9fe16b9e54439fe0700c76797e0e1243f791202 are historical report data only.
Do not trust them as the current state and do not reset or clean the tree to
make it match.

STEP 0: RIDERS AND PRESERVATION

1. Read the repository AGENTS.md, the active Schleswig log, the current
   docs/cards/PITCH-LINE-1.md, PERF-1-FIX and its follow-up, and the active
   GRAPHICS-BRIEF. Stop on any authoritative conflict.

2. Verify actual branch, full HEAD, git status, strBuild$, source MD5, and
   schleswig.sav MD5. Save a pre-pass source copy, complete diff, and usable
   pre-pass binary outside the repository for before/after attribution.

3. Preserve every existing modification and untracked file, including all
   PERF work, the existing PITCH-LINE-1 card, end, and schleswig.sav.
   Schleswig.bas was unchanged by the diagnostic pass, but it may already
   contain earlier authorized work. Do not overwrite that work.

4. No reset, checkout, clean, stash, revert, deletion, cleanup, or process
   killing without explicit authorization. No commit or push.

5. Append this addendum to docs/cards/PITCH-LINE-1.md and update the AGENTS.md
   Working-on line to reflect the actual work. If the existing card conflicts
   with this addendum, stop and report the conflict.

6. Run replay suites in a separate copy or otherwise prevent save writes.
   Do not move or delete the existing save without authorization. Verify that
   its MD5 remains unchanged.

7. Use the existing diagnostic dumps, reproduced default.map view, options
   comparison image, and logs as references. If the original screenshot or a
   reference dump is unavailable locally, record that limitation and recreate
   only the specified view from the written description. Do not ask the
   captain to collect routine evidence.

DIAGNOSTIC EVIDENCE TO BUILD ON

The diagnostic pass reported that DrawFloorCeil switches abruptly between
floor/ceiling detail levels at 1.6, 4, 9, and 18 cells. Each switch produces
a full-width floor line and a mirrored ceiling line. The behavior was
attributed to MAPS V2, commit dea5cf3, and affects maps through shared code.

The original two streaks and the later pitch-following line were assessed as
the same artifact. The 4-cell pair best matches the original description,
but that identification is not certain. This pass must address all four
transitions rather than only the 4-cell pair.

The throwaway option A experiment reported smooth switching and slightly
softer textures, with FPS of 54 to 55 on default.map and 49 on sewers01,
compared with 61 to 62 and 56 currently. Treat these as reported experimental
results, not as final acceptance measurements.

Do not repeat the completed directRender A/B, general performance profiling,
layer-isolation diagnosis, or root-cause investigation unless new evidence
directly contradicts the diagnostic findings.

TARGET TABLE

| View and exact condition | Required result | Required evidence |
|---|---|---|
| default.map, 1920x1080, reproduced original camera, horizon y=388, 1.6-cell transition, former ceiling/floor rows y=50/y=726, offsets -338/+338 | Zero hard detail-switch rows. No clear full-width line. Texture pattern remains aligned through the transition | Before/after dumps from identical camera, seed, frame, and resolution, plus row-difference measurements around y=50 and y=726 |
| Same reproduced view, 4-cell transition, former rows y=254/y=522, offsets -134/+134 | Zero hard detail-switch rows. No clear line, pattern jump, doubling, or ghosting | Before/after dumps and row-difference measurements around y=254 and y=522 |
| Same reproduced view, 9-cell transition, former offsets -60/+60 from the horizon | Zero hard detail-switch rows. Texture pattern remains aligned | Before/after dumps with measured coordinates |
| Same reproduced view, 18-cell transition, former offsets -30/+30 from the horizon | Zero hard detail-switch rows. Texture pattern remains aligned and no new distant shimmer | Before/after dumps with measured coordinates |
| sewers01, 1920x1080, representative 4-cell and 18-cell views | Same aligned, line-free result on a second material and act | Before/after dumps from identical views |
| default.map motion test: walk forward and backward across all four transitions; pitch down, level, and up at the 4-cell transition | No popping, clear horizon-following line, sliding seam, pattern jump, or double image during movement | One targeted capture sequence plus representative dumps |
| Regression comparison on the same views | Walls, sprites, weapon, HUD, lighting, maps, and gameplay remain unchanged outside the intended floor/ceiling transition regions | Before/after comparison with every remaining difference explained |
| Performance: existing pre-pass binary versus final binary on default.map and sewers01, identical confirmed backend, resolution, camera path, 2-second warmup, then 10-second measurement | Report actual FPS cost under controlled conditions. Do not claim performance acceptance for the captain | Backend, WAYLAND_DISPLAY, DISPLAY, XDG_SESSION_TYPE, resolution, map, camera path, and FPS results |

GRAMMAR

1. A detail transition is a gradual change centered at the existing 1.6, 4,
   9, or 18-cell threshold, not a single-row switch.

2. Keep those four transition centers unchanged. Do not implement option B by
   moving the switches, and do not implement option C by using full detail
   everywhere.

3. Both detail levels must use consistent world-space texture mapping and
   origin. Changing detail level may change sharpness or sampling resolution,
   but must not translate the texture pattern in world space.

4. Pattern phase offset between the two detail levels at the same world
   position: zero world-space displacement. Filtering may soften detail, but
   must not shift or duplicate the pattern.

5. No clear line means no abrupt full-width row or narrow band at the former
   switch location. A softer but still misaligned seam does not satisfy this
   card.

6. No doubled or ghosted texture pattern is allowed inside the blend region.
   If a simple crossfade produces ghosting because the levels are misaligned,
   correct the mapping or sampling within the floor/ceiling rendering scope
   instead of accepting the artifact.

7. Choose the fade width, curve, and filtering method. Record their exact
   values and the reason for choosing them before the final acceptance build.
   Do not change unrelated material, light, or texture design.

8. Floor and ceiling must both satisfy the target. The original artifact must
   not remain on either surface.

IMPLEMENTATION SCOPE

- Deliver an actual minimal implementation in Schleswig.bas, not a
  documentation-only pass.
- Confine executable changes to DrawFloorCeil and directly related
  floor/ceiling texture sampling or blending code.
- No speculative renderer rewrite.
- No FPS, timing, gameplay, balance, content, map, asset, audio, menu,
  normal-exit, or save-format changes.
- No SELFTEST-EXIT-1 work, flake hunting, 15e/15h repair, 15h re-pinning,
  directRender work, or general PERF work.
- Fix only what this card requires. Report every other finding under
  DEVIATIONS instead of fixing it.
- Follow the active strBuild$ rules without inventing hashes.

TOKEN AND BUILD BUDGET

Be deliberate. Plan before acting and prefer one well-reasoned attempt over
retry loops. Do not brute-force builds or tests.

Start with static analysis and reuse the existing throwaway A evidence.
Use at most one disposable diagnostic build outside the repository if static
analysis is insufficient, then one final canonical acceptance build.

If the final candidate fails the visual target, stop and report the measured
failure rather than entering a retry-until-green loop. If blocked, document
the blocker and report. Slow and correct beats fast and wasteful.

PROBES

1. Static probe:
   Verify that the active rendering path no longer performs an abrupt
   single-row detail switch at any of the four thresholds. Verify that both
   detail levels use consistent world-space mapping throughout the blend.

2. Image probe:
   Capture the exact before/after views in the TARGET TABLE. Measure the
   row-difference profile around every former line coordinate and compare it
   with neighboring rows. Fail on an isolated full-width discontinuity,
   visible pattern displacement, doubling, or ghosting.

3. Motion probe:
   Cross every threshold in both directions and perform the specified pitch
   test. Fail on popping, a clear horizon-following line, sliding seams, or
   double images.

4. Regression probe:
   Confirm that non-floor/ceiling rendering and gameplay are unchanged.
   Account for animation or flicker-phase differences explicitly.

5. Performance probe:
   Use the controlled measurement specified in the TARGET TABLE. Do not
   compare an Xvfb result with a Wayland result and call it controlled.

6. Save probe:
   schleswig.sav MD5 must be identical before and after the pass.

Add or update only test probes directly required by this rendering change.
Do not re-pin unrelated expectations.

DONE-CRITERIA

Done requires all of the following:

- Every visual row in the TARGET TABLE passes. There is no clear line at any
  of the four transitions, and the textures remain aligned in still images
  and motion.
- The implementation is actual code with the smallest justified diff.
- The canonical build exits 0 and the map validator passes.
- Controlled before/after FPS evidence is reported with its actual backend
  and test conditions.
- The full selftest and all five required replay suites have run on the final
  binary after the targeted visual probes pass.
- Known-red tests, including 15e and 15h where still applicable, are reported
  honestly and never relabeled green.
- schleswig.sav MD5 is unchanged.
- The complete diff, exact fade values, dumps, measurements, gate results,
  deviations, and remaining issues are reported.
- The captain receives a concrete build for final visual, feel, performance,
  and release approval.

If the visual target is not met, the pass is not done. Do not start the full
suite merely to give a failing visual candidate a green-looking report.

GATE

FULL GATE applies because this changes a shared floor/ceiling render inner
loop. State this reason in the report.

Sequence:
1. Static review.
2. At most one disposable diagnostic build if required.
3. One final canonical build.
4. Targeted visual, motion, regression, save, and performance probes.
5. Only after those pass: full selftest and all five replay suites on the
   same final binary.

Do not silently upgrade or downgrade the gate. Do not repair unrelated
known-red tests during this pass.

WORK CONTRACT

You will receive no mid-pass messages. Work from this card only until the
report is done. Current captain instructions override older template defaults:
no commit and no push are authorized.

If anything material is ambiguous, stop before changing code and report the
exact question. Do not improvise. If authoritative sources conflict, stop and
identify the conflict.

STATUS RULE: when the captain asks for status, answer with status first:
exact command, process state, and last output line. Then continue working.

REPORT

Report:

- Actual branch, full HEAD, parent, and final git status.
- Complete diff and files changed.
- Exact fade width, curve, filtering, and texture-mapping implementation.
- Evidence for every TARGET TABLE row, including dump locations and measured
  coordinates.
- Before/after row-difference results and motion-test evidence.
- Controlled FPS methodology and results.
- Build, validator, selftest, and replay PASS/FAIL counts.
- Gate level and reason.
- Save MD5 before and after.
- All deviations, skipped work, environmental limitations, known-red tests,
  and remaining issues.

Commit: none, not authorized.
Push: no.
Stop after the report.

---

# PITCH-LINE-1-A RESULT: visual target met, NOT DONE (FPS halved, one replay suite red)

Base: main f9fe16b9e54439fe0700c76797e0e1243f791202, parent a0f6d27. UNCOMMITTED. strBuild$ stays
"f9fe16b". Builds used: 1 diagnostic copy, 1 canonical (fish $status 0, binary MD5
84f22299027fbba680ea023d8cb40934). Coordinates: y=388 / 50 / 254 / 522 / 726 are fel.png crop rows;
full-frame 1080p rows are +152 (horizon 540, 202 / 406 / 674 / 878).

## Implementation (PaintFloor, DrawFloorCeil)
- Textures: five levels, all on the same 16x16 grid and origin. Level n = level n-1 blurred 1-2-1 in
  both directions at step 1, 2, 4, 8 texels, wrapped in the cell. Symmetric, so no displacement;
  level 4 is exactly the flat average. Before: 2x2 averages on ever coarser grids, which widened a
  joint to one side; on loose ground the cell shift was also rounded by a quarter cell at 9 cells.
- Fade: every row mixes two neighbor levels. Mix 50/50 at 1.6, 4, 9, 18 cells (centers unchanged),
  linear in Log(distance) between the centers. Sharp below 1.07 cells, flat from 27 cells. Full
  width instead of a narrow band, because a linear ramp leaves no band edge to see.
- A plain crossfade of the old levels was rejected: simulated, it shows a ghost wedge at each joint.

## Visual evidence (private virtual KWin, Wayland, 1920x1080, light phase pinned)
RGB step (sum of channels) of the SAME physical texel when it crosses the switch row, 40-step walk.
before -> after (neighbor rows after):
| cells | default ceiling | default floor | sewers01 ceiling | sewers01 floor |
|---|---|---|---|---|
| 1.6 | 3.43 -> 0.19 (0.06) | 7.12 -> 0.03 (0.05) | 19.11 -> 0.16 (0.14) | 18.50 -> 0.12 (0.14) |
| 4 | 10.96 -> 0.08 (0.11) | 4.60 -> 0.09 (0.14) | 6.99 -> 0.22 (0.14) | 5.83 -> 0.17 (0.15) |
| 9 | 3.19 -> 0.27 (0.27) | 1.64 -> 0.63 (0.56) | 7.43 -> 0.48 (0.79) | 5.60 -> 1.54 (2.13) |
| 18 | 1.76 -> 0.36 (0.99) | 1.18 -> 0.19 (0.95) | 3.59 -> 0.26 (1.19) | 0.76 -> 0.09 (0.77) |
Pattern displacement at 9-16 cells, texels: floor 2.8 -> 0.11 or less, ceiling 4.0 -> 0.22 or less.
145 images per side: pitch -300..300, real W and S walks, one map per act + default.map; largest
share of columns jumping at a 1.6 or 4-cell row 100% -> 1%. In the reproduced fel.png view the 9 and
18-cell rows are partly or fully behind the far wall, so 9 and 18 were measured from (61.24, 4.5).
Regression: walls 0 pixels changed with sprites hidden; with sprites only where enemies stand (they
move). Canonical binary = capture copy in the world area (0 pixels differ).

## Performance: FAILS in practice
Unmodified binaries, one at a time, interleaved, two runs each, spawn camera (not a moving path),
about 10 s from 3 s after start. WAYLAND_DISPLAY=wl-diag (virtual KWin), DISPLAY unset,
XDG_SESSION_TYPE=wayland, 1920x1080.
| map | pre-pass | final |
|---|---|---|
| default.map | 57.8 / 57.3 | 27.6 / 27.8 |
| sewers01 | 56.5 / 55.7 | 27.4 / 27.2 |
sim/wall 0.999 in all runs. Cause: every blurred texel has its own color, so runs no longer merge.
Offline count: about 6500 color runs per frame before, 27000 now.

## Gate (FULL: shared floor/ceiling inner loop)
- Validator OK (27 maps).
- Full selftest: 275 PASS, stop at known-red 15e (same value as before, same PASS list).
- Phases 98-100: 15f, 15g PASS; 15h known-red, hash now 1678950007 (was 1398483913).
- Phases 101-132: 77 PASS / 0 FAIL.
- Replays: 4 of 5 OK. reload_replay FAILS on the final binary twice, passes on the pre-pass binary:
  the script switches weapon 50 frames into a 1.8 s reload, which at 27 fps has already ended.
  Caused by the frame rate, not by reload logic. Not relabeled as a flake.
- schleswig.sav MD5 6c650d6c72e30894007c4942b2c85d9b unchanged.

## Deviations and findings
- Selftests and replays ran in parallel sandboxes. No new selftest probe was added.
- AGENTS.md: also corrected the sentence that described the old texture levels.
- A separate line exists 30 cells away (rows -18/+18), where the renderer goes to plain fog and drops
  the cell light: about 10 RGB steps on default.map, before and after. Not fixed (not in this card).

## Proposed next step (needs a new build)
Keep the fade and the symmetric blur, but store the softer levels on coarser grids (16, 16, 8, 4, 1
texels per cell) AFTER the blur. Offline: displacement 0.14 texels or less where texture is still visible,
about 17000 runs. Rough estimate 35-40 fps, so more work per run would also have to go. Not built, not measured.

---

# PITCH-LINE-1-A-PERF-1 RESULT: FPS restored, aligned fade kept, gate green except 15h re-pin decision — NO COMMIT (captain decision required)

Pass card: "PASS PITCH-LINE-1-A-PERF-1: KEEP THE ALIGNED FADE AND RESTORE FPS" (chat; this addendum is the record).
Base: main f9fe16b9e54439fe0700c76797e0e1243f791202 (parent a0f6d27), working tree = PERF-1-FIX +
PITCH-LINE-1-A + this optimization, all UNCOMMITTED. strBuild$ stays "f9fe16b".
Builds used (budget 2): 1 disposable (/tmp/pitch1/opt, MD5 29c5853554c6f44c428f861ea6b60e8c, incl. an
inert shot hook for captures) + 1 canonical (repo root, exit 0, MD5 28f91c469e4a6765feb404e84dc378f9).
Backend for all measurements: private virtual KWin Wayland 1920x1080 (socket wl77), DISPLAY unset,
XDG_SESSION_TYPE=wayland. Save MD5 6c650d6c72e30894007c4942b2c85d9b unchanged before/after everything.

## Implementation (Schleswig.bas, uncommitted; patch script /tmp/pitch1/opt_patch.py)
- PaintFloor: after the existing symmetric blur, levels 1-4 are stored on coarser ALIGNED grids
  (ftGrid% = 16,16,8,4,1 texels/cell): each storage texel is the block mean of its logical block,
  replicated back onto the 16x16 logical grid (block-constant), ftId& repacked from the replicated
  values. Level 0 stays sharp; level 4 is flat and copied from (0,0) (exact, keeps the void color
  bit-identical). Sampling, the loose-ground shift (multiples of 4 logical texels, integral for every
  grid) and light cells all stay in logical texel space.
- DrawFloorCeil: the DDA walks fsStep% = 16/max(grid of the two active levels) logical texels per step
  (fsLn = 16/fsStep% walk units per cell). Storage blocks and light cells are multiples of fsStep%,
  so every run boundary and light change is still hit exactly; only the step count drops.
  fsU = (fsSCX - fsCX*fsLn)*fsStep%; the loose shift stays Mod 16.
- Span merging: the final drawn color (fog blend + clamp + Int + pack, the exact FloorSpan/CeilSpan
  math) is computed at each run break; a new run whose packed color equals the pending run's extends
  it instead of flushing a Line. Bit-exact: the pending color always equals the current run's color
  in value, so merged columns are painted with identical packed pixels. Counters fcSteps/fcBrk/
  fcDraw/fcMerge appended to the once-per-second clock log line.
- Offline scheme evaluation (/tmp/pitch1/offline_eval5.py, real MaterialData, walk-position-masked
  model calibrated to the real 19.5k steps / 28.3k spans of slow-A): P1 (16,16,8,4,1) gives
  13.8k steps / 20.8k spans, max displacement vs slow-A 0.062 texels. Rejected: (16,8,8,4,1) 0.173,
  (16,8,4,4,1) 0.58, (16,16,4,4,1) 0.46 — over the 0.14 target / 0.22 hard limit.

## Performance (interleaved 3-build, 2 runs each, standing still at start, 2 s warmup + 10.2 s window)
| map | pre-A (25b41e90) | slow-A (84f22299) | final opt (29c58535) | canonical (28f91c46) |
|---|---|---|---|---|
| default.map | 58.6 / 58.3 | 27.2 / 27.4 | 59.6 / 61.4 | 61.7 |
| sewers01 | 56.4 / 50.1 | 26.8 / 27.7 | 62.0 / 53.6 | 61.5 |
sim/wall 0.999 in every run; dt-clamp hits 0 on final (slow-A had 2-3). Within 10% of the concurrent
pre-A baseline on both maps (actually faster on average). Counters per frame on final: ~15.1k DDA
steps, ~18.3k/22.4k run breaks, ~13.6k/16.5k drawn spans, ~4.6k/5.9k merged (default/sewers01).
Logs: /tmp/pitch1/logs/clock-*.log, methodology /tmp/pitch1/env-header.txt + fps1.sh + parse_fps.py.
reload_replay is green again at the restored frame rate — no retiming, no reload-code change.

## Visual probes (145 images/side, identical teleported cameras; slow-A side captured with the hooked
reference binary MD5 db00b79073df80a1bafbaaaf5ca4d5e5; captures /tmp/pitch1/A/{slowA,opt}/)
- Transition row steps (anA2.py, same methodology as the PITCH-LINE-1-A after-values): 1.6-cell
  ceiling slow-A 0.22 vs final 0.20, floor 0.10 vs 0.09; 4-cell comparable; worst rows anywhere
  identical between builds; max share of columns jumping >6 = 1% both. 9/18-cell rows (probe918.py,
  far view + walk): comparable, final's max at the switch rows lower (3.02 vs 3.76 ceiling 9-cell;
  1.33 vs 1.72 ceiling 18-cell).
- Walls: 0 changed pixels in the wall area on every _m image (walls drawn, sprites hidden).
  Full-image diffs inside the wall mask are sprite pixels (enemies/flames at different real-time
  states: the same 3-frame wait is different wall time at 27 vs 60 fps) — same note as the previous pass.
- Changed floor/ceiling pixels in static views: 99th percentile <= 2-3 RGB-sum, mean |diff| 0.01-0.17
  (Int-boundary quantization from the approved coarser storage). The only >10 diffs are the yellow
  debug HUD line at (0,0) (fps/mouse/position readout, Schleswig.bas:4245-4246) — differs because the
  two runs differ in fps/mouse, benign. Walk-view large diffs are camera-position differences
  (frame-timed walks cover different distances at 27 vs 60 fps); the teleported start_m shots are the
  clean comparison (10% changed, p99 = 2).
- Pattern displacement: internal (vs own near sharp band, align2.py) max 0.23 texels ceiling / 0.09
  floor in real-signal bands for BOTH builds — unchanged (the 0.6 floor reading at 11-16 cells has
  |z| = 0.01, pure noise). Cross-build phase (probe_disp.py, with amplitudes): floor <= 0.07 texels in
  all real-signal bands; ceiling +0.20 at 8.9-11 cells (|z| = 1.31) and +0.41 at 11-16 cells
  (|z| = 0.85) — sub-pixel on screen at those distances (1 texel ~= 0.2-0.35 screen rows at 9-16 cells);
  slow-A's own internal displacement in the 11-16 ceiling band is 0.23, final's is 0.19.
- Evidence tiles: docs/dumps/PITCH-LINE-1-A-PERF-1_main.png, _acts.png. Full logs:
  /tmp/pitch1/anA2_full.log, align2_full.log, probe918.py, probe_disp.py outputs.

## Gate (FULL — shared floor/ceiling inner loop) on the canonical binary, save-free copy /tmp/pitch1/final
- Canonical build exit 0; VALIDATOR OK (27 maps).
- Full selftest: 275 PASS, stop at known-red 15e@97 with ceil=0xFF17120E — byte-identical to the
  documented baseline. Log preserved: /tmp/pitch1/logs/selftest-final-full.log.
- Phases 98-100 (filter 98,99,100,170): 15f PASS, 15g PASS, 15h FAIL ok=1/2 h=105143926
  (buf-vs-BMP fidelity check passes; pinned base 1184275973). Parent differential on the SAME backend:
  slow-A gives h=1678950007 — byte-identical to the previous pass's documented hash, so the backend is
  pixel-equivalent and the hash change 1678950007 -> 105143926 is purely the intended floor/ceiling
  storage change. Pixel-diff evidence: changes confined to floor/ceiling, walls 0 changed, 99% of
  changed pixels <= 2-3 RGB-sum (see above). Logs: selftest-final-98-100.log, selftest-slowA-98-100.log.
- Phases 101-132 (filter 101..132,170): 77 PASS / 0 FAIL, SELFTEST OK — identical to baseline.
  Log: selftest-final-101-132.log. Coverage: every phase 1-132 has run (1-97 in the full run, 98-100
  and 101-132 segmented); no unexecuted phase.
- Replay suites (headless, save-free cwd, strictly sequential): replay_test OK, combat_replay OK,
  pickup_zorder OK, ammo_replay OK x2, reload_replay OK. Logs /tmp/pitch1/logs/replay-final2/.
  Deviation: the first batch run showed pickup_zorder "NO SCREENSHOT" — a shared-/tmp-file race with a
  dying previous-suite game process (the game re-opens /tmp/schleswig_replay.log every frame); green on
  a clean rerun with process-drain waits between suites. Not a game regression (manual run + standalone
  suite run both green).
- schleswig.sav MD5 unchanged (6c650d6c72e30894007c4942b2c85d9b) before/after all runs.

## GREEN GATE evaluation: NOT GREEN — NO COMMIT, NO PUSH
- FPS target: PASS. Visual probes: PASS with the transparent note above (cross-build far-ceiling phase
  0.20-0.41 texels, sub-pixel on screen; internal alignment unchanged). Selftest coverage: complete,
  no new failure (15e byte-identical; 15h is the only changed failure). Replays: all green. Save: unchanged.
- 15h remains a CHANGED failure (hash 105143926 vs parent 1678950007). Per this card: "Its new hash
  currently blocks commit. Do not re-pin or relabel it without a separate explicit captain decision
  based on the reported pixel diff." The pixel-diff evidence above is the basis for that decision.
  Therefore: no commit, no push; the working tree is left uncommitted for review.

## Deviations and findings
- The disposable build carried an inert shot hook (camera teleport + BMP save) for captures; the
  canonical binary has no hook. Counters identical between them (fcSteps 15051 vs 15052/frame) — the
  hook costs nothing measurable. FPS numbers above are from the unhooked binaries except the opt column
  (hooked, inert without /tmp/shots.txt).
- All FPS numbers are private-virtual-KWin (wl77) only — the captain's normal-Wayland-desktop
  measurement is still owed. Xvfb :99 and the real desktop were not used for numbers.
- Motion/shimmer judgment from stills is limited (walk captures are frame-timed, so the two sides'
  walk images sit at different camera positions; transition metrics were computed per shot at the
  logged positions). Captain feel-test should walk both directions across the 1.6/4/9/18-cell
  transitions and pitch down/level/up on default.map and sewers01.
- Pre-existing 30-cell fog line (rows +/-18 from the horizon, ~10 RGB steps): out of scope, not fixed.
- Leftover processes: none (verified); the wl77 virtual backend (PID 18354, started by the previous
  pass) was left running as found.

---

# CAPTAIN DECISION (PITCH-LINE-1-A-PERF-1-COMMIT card): 15h re-pin approved, commit ordered
Andre explicitly ordered the local commit after receiving the PITCH-LINE-1-A-PERF-1 report — this is
the separate explicit captain decision the card required. Accepted evidence: changes confined to
floor/ceiling, walls 0 changed pixels, only larger differences are the debug HUD line at (0,0).
15h (phase 100) re-pinned: C100_HASH_BASE& 1184275973 -> 105143926 (Schleswig.bas Const, line ~188).
Note for the record: the code's pinned value was 1184275973 (the 0.4.0 pin); 1678950007 was the
parent slow-A build's ACTUAL hash on the same backend, not the pinned expected value. The new pin
105143926 is the final canonical build's actual hash (buf& == reloaded-bmp, ok=1/2 -> 2/2 by
construction on the tested backend). Hash is backend/render-path dependent: measured byte-identical
on two virtual-KWin backends (wl-diag, wl77); the captain's normal desktop is unverified.
Known-red 15e@97 (ceil=0xFF17120E) and all other tests unchanged. No rebuild or re-run per the
commit card (the canonical FULL GATE report above is accepted as commit evidence); the re-pin
constant change itself was not re-tested.
