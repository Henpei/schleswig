# PASS WALK-1-CORRECT-1: FEASIBLE NORMAL-WALK SPEED INCREASE

STATUS: **IMPLEMENTED AND GREEN against the TARGETED MOVEMENT SMOKE gate.**
One canonical build (exit 0), validator OK (27 maps), targeted phase run
28 PASS / 0 FAIL with terminal SELFTEST OK, new phase 134 PASS 12/12, normal-campaign
private-X11 smoke run clean, trustworthy-baseline runtime comparison done.
Full selftest / replay suites NOT run (card forbids) — full-gate debt remains open.

AGENT / TYPE: VIBE CLI - LOGIK
THINKING: medium
EXPECTED HEAD: 52037fa7405937c733df75f79dcf8a03514912b2
EXPECTED PARENT: 1bdb72410668798537881b8d763e8f30211c45a1
CARD FILE: docs/cards/WALK-1-CORRECT-1.md

## 1. IDENTITY — verified actual state (STEP 0)

- Branch: `main`; HEAD before: `52037fa7405937c733df75f79dcf8a03514912b2`
  (WALK-1 stop record, documentation-only); parent:
  `1bdb72410668798537881b8d763e8f30211c45a1` — both match the card exactly.
- git status before: tracked tree clean; untracked only the four protected files
  (docs/cards/AMMO-FULLBC-1.md, end, fel.png, schleswig.sav). No fetch/reset/rebase/
  stash/clean/revert performed.
- Protected MD5 before (re-verified identical before commit):
  schleswig.sav `6c650d6c72e30894007c4942b2c85d9b`, end
  `4a46a8303c68ba0e2a73df6444c1b02f`, fel.png `484cfb83de222ac560e409b1a6ee061c`,
  AMMO-FULLBC-1.md `c858e382b387f6f77f31355d49089907`.
- Phase inventory from source (SelftestDrive Case labels): Cases 0-133 consecutive,
  **no Case 134 body** (only a chain target from filter-only Case 133), Cases 135-140.
  Phase 134 confirmed genuinely unused -> used for the new probe (card rule).
  Case 133 is filter-only; sentinel 170 has no body (zero evidence).
- strBuild$ set to `"52037fa"` (actual parent short hash) after implementation.
- Sources read: AGENTS.md, docs/cards/WALK-1.md, WOLF-AGGRO-1.md,
  WOLF-AGGRO-1-CORRECT-1.md, NORMAL-PLAY-1.md, this card. No unambiguously named
  active Schleswig log exists (carried known deviation; not invented).

## 2. TARGET 1 — baseline verified statically (matches the card's references)

| Quantity | Source (parent 52037fa) | Value |
|---|---|---|
| moveStep | line 366 `moveStep = 0.0156` | walk base |
| speed | `speed = dt * 60` (only assignment) | frame scale |
| Forward walk | moveStep x 60 | **0.936 cells/s** (confirmed) |
| Strafe | 0.6 x walk product (movement blocks) | **0.5616 cells/s** |
| Sprint | `Const stamSprintMult! = 1.5` on the SAME base (spdMul) | **1.404 cells/s absolute** |
| Stamina | stamMax 100, stamDrain 20/s, stamRegen 12/s, stamPause 1 s post-empty, unlock at >0 | unchanged |
| Dodge burst | `moveStep * speed * spdMul * 3` | 2.808 cells/s walking, 4.212 sprinting |

Baseline binary: repo `./schleswig` MD5 `6603e90931d0bf94153e176b9528634c` =
the card's provenance hash -> **trustworthy**; preserved read-only at
`/tmp/walk1c1/schleswig_prewalk` before the build (the canonical build overwrites
the repo binary). Runtime baseline comparisons were therefore possible (section 6).

## 3. IMPLEMENTATION (all in Schleswig.bas; +159/-8 lines total incl. probe)

1. **Walk x1.30**: new `Const walkBoost! = 1.3` declared before the moveStep init;
   `moveStep = 0.0156 * walkBoost!` -> 0.02028 -> forward walk **1.2168 cells/s**
   (exactly 1.30 x 0.936). Strafe blocks untouched (0.6 factor inside) ->
   **0.73008 cells/s**, ratio preserved. Selftest bots override moveStep=0.08, so
   bot speed is unchanged (4.8 cells/s) — verified by 5e-c walk-bot PASS.
2. **Sprint absolute preserved (card-authorized numeric decoupling)**:
   `Const stamSprintMult! = 1.1538462` (= 1.5/1.3). Sprint = 1.2168 x 1.1538462 =
   **1.404 cells/s** — absolute unchanged; sprint strictly faster than walk
   (+15.38%). Probes 6e-d/6f-h/6g-a assert spdMul against the stamSprintMult!
   Const, so they auto-adapt (verified PASS, no probe edits needed).
3. **Dodge burst preserved** (out of scope per target 6, so compensated):
   new `Const dodgeSprintMul! = 1.5` + `DIM SHARED dodgeMul!` (set to 1 /
   dodgeSprintMul! exactly where spdMul is set); dodge expression changed from
   `moveStep * speed * spdMul * 3` to `moveStep * speed * dodgeMul! * 3 / walkBoost!`.
   Math: walking 0.02028 x 1 x 3/1.3 = 0.0468 cells/frame = old 0.0156 x 3;
   sprinting 0.02028 x 1.5 x 3/1.3 = 0.0702 = old 0.0156 x 1.5 x 3. Burst speed
   byte-identical to pre-pass (2.808 / 4.212 cells/s). Verified by phase 134
   checks 10-11 and by 8d-player-dodge PASS.
4. **strBuild$ = "52037fa"**.
5. **New real phase 134** (WALK-1-CORRECT-1 movement probe) added to SelftestDrive
   and chained into the full run: 132 -> 134 -> 135 (was 132 -> 135). Frozen dt
   (1/60) with the simT! dt-accumulated clock as time base -> load-independent
   measurements on a private corridor map (/tmp/schleswig_walk134.map, written by
   the phase). 12 checks: walk 1.2168 +/-0.01; sprint 1.404 +/-0.01; sprint
   strictly faster; drain 20/s +/-0.5; strafe 0.73008 +/-0.01; strafe/walk ratio
   0.6 +/-0.01; regen 12/s +/-0.5; lock (spdMul=1, stamina=0); unlock after the
   1 s pause; dodge walk step 0.0468 +/-0.001; sprint-walk+dodge combined step
   0.0936 +/-0.001 (also pins the sprint walk step); stamina Consts unchanged.

No other systems touched: enemy speeds, AI, maps, collision, dt handling, camera,
animation, weapons, saves, audio, runner code all unchanged (git diff reviewed
hunk by hunk).

## 4. BUILD AND VALIDATOR

- Canonical build (exactly one, display vars unset):
  `env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x`
  -> **exit 0**, `Output: .../schleswig`, binary MD5
  **`1953f209bab4fd154010af56b8839901`**.
  Note: the first invocation of this same command was killed by the 300 s shell
  tool timeout during the C++ compile phase (translation had completed 100% with
  no errors); it was rerun unchanged as a managed background process and completed
  exit 0. Same single build, no code change between invocations, no retry loop.
- Validator: `python3 -B tools/genmaps/validate.py` -> **VALIDATOR OK** (all 27 maps).

## 5. TARGETED PHASE RUN (private X11 via tools/run_isolated.py, save-free workdir)

Command: `python3 tools/run_isolated.py --backend x11 --workdir /tmp/walk1c1/new -- ./schleswig selftest --phases 22,26,33,49,77,78,79,80,81,134,170`
(workdir = disposable copy outside the repo: binary + maps/ + font + docs/dumps/, no schleswig.sav)

Result: **28 PASS / 0 FAIL, terminal `SELFTEST OK (phase filter: ...)`**
(evidence: /tmp/walk1c1/selftest_targeted.log):
- Phase 22: 5e-a, 5e-b1, 5e-b2, 5e-c1..c4 (BFS==OpenCell + real walk-bot on
  citadel01/02 — bot speed unchanged), 5e-d ammo bot — all PASS.
- Phase 26: 6e-s1..s7, 6e-a, 6e-b, 6e-c, **6e-d PASS with `spdMul 1.153846`,
  measured `dist sprint/walk=1.15`** (auto-adapted to the new Const), 6e-e.
- Phase 33: **6g-a PASS with `spdMul=1.153846`** (input pipeline unchanged).
- Phase 49: **8d-player-dodge PASS** (dodge burst preserved).
- Phases 77-81: **11a, 11b, 11c, 11d, 11e all PASS** (dt-independence guard holds
  at the new speeds; 79 ran with its neighbours 78/80 per the neighbour rule).
- **Phase 134 PASS 12/12**: `walk=1.2167 cells/s = 1.30x pre-pass 0.936; sprint=1.404
  cells/s = absolute 1.404 preserved and strictly faster; strafe=.73 cells/s (0.6
  ratio); drain=20/s; regen=12/s; lock + 1 s pause + unlock ok; dodge burst steps
  preserved` (walk displays 1.2167 due to 4-decimal log truncation; within the
  0.01 tolerance).

Known-red phases (15e@97, 8g@52, 15h) were not run or touched; ammo hold honored
(no ammo_replay_test); no EXIT tests; Wayland never enabled.

### Incident during the first targeted run (documented, pre-existing, not from this diff)

The first filtered run hung after phase 81: the filter scan races through phase
numbers one per frame, and at phase 116 a pre-existing render hook fires
spuriously (its arming var `c116at!` DIM-inits to 0, so `simT! >= c116at!` is
true during any scan) and calls `_SaveImage "docs/dumps/0.3.0-e_forest_lightmap.bmp"`
with a RELATIVE path. The minimal save-free workdir had no `docs/dumps/`, so
QB64-PE raised "Illegal function call" (Line 4103) and showed a modal
Continue? dialog that blocked the main loop (evidence: screen capture
/tmp/walk1c1/stuck_frame.png). Resolution: added `docs/dumps/` to the disposable
workdirs (environment fix, no code change) and reran — complete SELFTEST OK.
The spurious hook firing during filter scans is a pre-existing hazard (it also
wrote two dump bmps into the disposable workdir); it is untouched by this pass's
diff and is reported here for a captain decision (candidate fix: initialize the
hook arming vars so they cannot fire before their phase body runs). No game code
was changed for this.

## 6. NORMAL-CAMPAIGN SMOKE + TRUSTWORTHY-BASELINE COMPARISON (private X11)

Smoke (new binary, `/tmp/walk1c1/new`, script /tmp/schleswig_replay.scr:
menu tap E -> CAMPAIGN, then W / D / SH+W / A legs; evidence
/tmp/walk1c1/smoke_new.log):
- Entered **forest01 via the real no-arg menu -> CAMPAIGN flow**: first playing
  frame px=32.5 py=59.5 ang=-1.58 (S=(32,59), faces up) — not the arena (32,37).
- States menu -> loadscr -> fadeout -> playing only; **no fatal/dialog states**.
- Walk leg 120 frames (py 59.48 -> ~56.9), strafe D 100 frames with **17 frozen
  frames while the key was held = wall collision stops movement**, strafe A 70
  frames back west, sprint leg with **telemetry spd=1.153846** and **stamina
  100 -> 41 (drain)**, then **stamina 45 -> 66 while walking (regen)**; walked over
  the forest01 crossbow ammo pickup ("+6 HUNTING CROSSBOW AMMO"). All smoke
  checks (walking, strafing, sprinting, stamina, collision, no dialogs) pass.

Baseline comparison (trustworthy pre-WALK binary, MD5 6603e909..., workdir
/tmp/walk1c1/base, same runner): `selftest --phases 26,170` -> SELFTEST OK with
**`PASS 6e-d ... spdMul 1 vid gÅng / 1.5 vid sprint; dist sprint/walk=1.53`**
(evidence: /tmp/walk1c1/selftest_baseline_old.log). Chain of evidence for absolute
preservation: old binary runtime ratio 1.5 (measured 1.53 wall-clock) x old walk
0.936 (static source, same formula the new binary's phase 134 validates exactly)
= old sprint absolute 1.404; new binary phase 134 measures sprint absolute
**1.404** (frozen-dt exact) and walk **1.2167** = 1.30 x 0.936. Sprint absolute
preserved within the 0.01 tolerance; walk increase exactly 1.30x.

## 7. MEASURED VALUES (summary)

| Quantity | Pre-pass | Post-pass | Check |
|---|---|---|---|
| Forward walk | 0.936 cells/s | **1.2167-1.2168 cells/s** (phase 134, frozen dt) | 1.30x exact, +/-0.01 |
| Strafe | 0.5616 cells/s | **0.73 cells/s**, ratio 0.6 | preserved |
| Sprint absolute | 1.404 cells/s | **1.404 cells/s** (phase 134) | preserved, +/-0.01 |
| Sprint multiplier | 1.5 | 1.1538462 (=1.5/1.3) | runtime: old 1.5/ratio 1.53, new 1.153846/ratio 1.15 |
| Sprint vs walk | +50% | **+15.38%** | strictly faster |
| Stamina | 100 / 20/s / 12/s / 1 s pause | unchanged (Consts + measured drain/regen/lock/unlock) | preserved |
| Dodge burst | 2.808 / 4.212 cells/s | identical (0.0468 / 0.0702 cells per frame) | preserved |
| Bot speed (selftest) | 4.8 cells/s | unchanged (bots override moveStep) | 5e-c PASS |

## 8. MANUAL CAPTAIN FOLLOW-UP (feel-test, not yet performed)

On the new binary (normal desktop play, or private X11 via the runner):
1. Start CAMPAIGN (forest01). Walk forward along the path at normal speed — it
   should feel ~30% faster than before (0.94 -> 1.22 cells/s).
2. Hold Shift+W over the same stretch: sprint should feel only slightly faster
   than walking now (+15%), at the SAME absolute speed as before (1.404 cells/s).
3. Watch the stamina bar: drain 20/s while sprinting, empty -> lock + 1 s pause,
   regen 12/s; unchanged from before.
4. Strafe (A/D) into a wall: movement stops cleanly at the wall at the new speed.
5. Press SPACE (dodge): the burst should feel exactly as fast as before.
6. Note: footstep sounds now trigger ~30% more often (distance-accumulated every
   0.5 cells) — inherent to the faster walk; report feel, do not "fix" silently.
Final feel approval rests with André.

## 9. DEVIATIONS AND FINDINGS

1. Build invocation killed once by the 300 s shell tool timeout mid-C++-compile;
   rerun unchanged to completion (same single build, exit 0). No code changed
   between invocations.
2. Pre-existing filter-scan hazard (section 5 incident): render hooks keyed on
   testPhase fire spuriously during phase-filter scans (arming vars init to 0) and
   one uses a relative _SaveImage path that fails outside the repo root. Not
   caused by this diff; worked around environmentally (docs/dumps/ in workdir);
   reported for captain decision. Evidence: /tmp/walk1c1/stuck_frame.png.
3. **tools/replay_test.py line 147 hard-asserts `max(spds) == 1.5`** — stale after
   this pass (new sprint spdMul 1.1538462). NOT changed (rider: no test-runner
   changes; replay suites not run this pass). Needs a captain-ordered update in a
   later pass (assert against the new multiplier or the telemetry value).
4. Footstep sound frequency scales with walk speed (stepAcc >= 0.5 cells) —
   inherent feel side effect of the ordered increase; reported, not fixed.
5. Full selftest and the five replay suites were NOT run (card forbids); the
   full-gate debt remains open. Phase 134 is chained into the full run
   (132 -> 134 -> 135) for future full gates.
6. The sprint leg of the smoke run was partly wall-obstructed (winding forest
   corridor), so its per-frame average underestimates sprint speed; exact speeds
   come from phase 134 (frozen dt). Smoke evidence is qualitative for speed.
7. WOLF-AGGRO-1 remains historically RED against its original gate contract; its
   real-play scream/search acceptance and finding F1 remain MANUAL/PENDING;
   probe 107 untouched. Ammo hold honored. Known-red 15e@97 / 8g@52 / 15h
   untouched. Wayland disabled throughout; all game execution via
   tools/run_isolated.py private X11; no inherited captain display used.

## 10. HYGIENE

- Protected files untouched, untracked, unstaged; MD5s identical before/after
  (section 1). schleswig.sav never read or written by any run (all runs in
  save-free /tmp workdirs; verified no schleswig.sav in workdirs).
- No processes left running: every runner run cleaned up its game + Xvfb +
  runtime dir (verified by pgrep after each run); the pre-existing Xvfb :99
  (PID 208544, not started by this pass) was left untouched.
- Evidence (outside the repo): /tmp/walk1c1/ — schleswig_prewalk (baseline
  binary), selftest_targeted.log, selftest_baseline_old.log, smoke_new.log,
  stuck_frame.png, new/ and base/ workdirs.
- Commit: one selective local commit containing Schleswig.bas, AGENTS.md and this
  card only. Never `git add -A`. **pushed: NO**.

## 11. ORIGINAL CARD TEXT (verbatim, for the record)

PASS WALK-1-CORRECT-1: FEASIBLE NORMAL-WALK SPEED INCREASE

AGENT / TYPE: VIBE CLI - LOGIK
THINKING: medium
EXPECTED HEAD: 52037fa7405937c733df75f79dcf8a03514912b2
EXPECTED PARENT: 1bdb72410668798537881b8d763e8f30211c45a1
CARD FILE: docs/cards/WALK-1-CORRECT-1.md

IDENTITY

Verify actual local branch, HEAD, parent and git status before changing
anything. Expected branch: main. Expected HEAD and parent: the full hashes
above.

Expected tracked state: clean. Expected untracked files only:
- docs/cards/AMMO-FULLBC-1.md
- end
- fel.png
- schleswig.sav

If actual identity or tracked state differs, STOP and report. Do not fetch,
reset, rebase, stash, clean or revert.

The expected HEAD is the documentation-only WALK-1 stop commit. The current
gameplay code comes from 077c5683a6f85457dcf22892b685ee5b02a8d85b.

Read:
- AGENTS.md
- docs/cards/WALK-1.md
- docs/cards/WOLF-AGGRO-1.md
- docs/cards/WOLF-AGGRO-1-CORRECT-1.md
- docs/cards/NORMAL-PLAY-1.md
- this card
- an active Schleswig log only if one is unambiguously identified

Record the actual selftest phase inventory from source. After implementation,
set strBuild$ to the actual parent short hash: 52037fa. All new comments,
documentation and commit messages must be English.

STEP 0 - RIDERS

Preserve every WOLF-AGGRO gameplay and documentation change. WOLF-AGGRO-1
remains historically RED against its original gate contract. Its real-play
scream/search acceptance and finding F1 remain MANUAL/PENDING. Do not alter
probe 107 or claim captain approval.

The manual WOLF-AGGRO feel-test is postponed, not cancelled.

Preserve all dirty and untracked files. Record MD5 values before starting and
verify them again before committing. These protected files must remain
untouched, untracked and unstaged:
- docs/cards/AMMO-FULLBC-1.md
- end
- fel.png
- schleswig.sav

Never stage saves, binaries, logs or scratch files. Never use git add -A.

Additional riders:
- Phase/filter sentinel 170 has no test body or asserts and counts as zero
  evidence.
- Phase 133 is filter-only and also counts as zero implementation evidence.
- The ammo hold remains active. Do not run ammo_replay_test or any ammo work.
- Do not run EXIT tests or known-red phases separately.
- Full-gate debt remains open.
- Known-red 15e@97, 8g@52 and the 15h pin remain separate captain tracks.
- Wayland remains disabled.
- Use only tools/run_isolated.py with private X11/Xvfb for game execution.
- No inherited captain display, raw nohup, nested compositor or broad pkill.
- Do not change audio or test-runner code.
- Fix only what this card requires. Report other findings; do not fix them.

TOKEN BUDGET: Be deliberate, plan before acting, and prefer one well-reasoned
attempt over retry loops. Do not brute-force builds or tests. If blocked,
stop, document the blocker and report.

TARGET TABLE

1. Verify the current player movement baseline statically before editing.

The previous agent reported these values at the expected source state:
- Forward walk: 0.936 cells/second.
- Strafe: 0.5616 cells/second, using the existing 0.6 walk multiplier.
- Sprint: 1.404 cells/second, using a 1.5 multiplier on the same movement
  base.
- Stamina: maximum 100, drain 20/second, regeneration 12/second after the
  existing 1-second post-empty pause.

Treat these as verification references, not permission to skip reading the
source. If the actual baseline at the expected HEAD differs materially,
STOP before building and report the actual values. Do not silently rescale
around a different baseline.

2. Normal forward walking:

Set normal forward walk speed to exactly 1.30 times the verified pre-pass
forward walk speed.

If the reported baseline is confirmed, the target is:
- Old: 0.936 cells/second.
- New: 1.2168 cells/second.
- Increase: exactly 30 percent.

This supersedes the previous card's impossible 1.5-2.0x requirement.
Do not choose another increase factor.

3. Strafe:

Preserve the existing strafe/walk relationship of 0.6. Therefore strafe
scales by the same 1.30 factor if the reported baseline is confirmed:
- Old: 0.5616 cells/second.
- New: 0.73008 cells/second.

Do not independently retune strafe or introduce a new strafe ratio.

4. Sprint absolute speed:

Preserve the verified pre-pass absolute sprint speed in cells/second.
If the reported baseline is confirmed, sprint remains 1.404 cells/second.

Sprint key bindings remain unchanged.

You ARE authorized to change the numeric player sprint multiplier or its
calculation so that sprint's absolute speed remains fixed while the walk
base increases. This limited numeric decoupling is the explicit resolution
of the previous card's conflict.

Do not raise or lower sprint's absolute speed to make the target fit.
Sprint must remain strictly faster than normal walking. With the reported
values, expected sprint advantage over new walk is approximately 15.38
percent.

5. Stamina:

Preserve maximum stamina, drain, regeneration, regeneration delay and all
related timing exactly. Do not retune stamina to compensate for movement
changes.

6. Unchanged systems:

Do not change enemy speeds, AI, maps, collision, timestep/dt handling,
camera, animation, weapons, saves or game balance outside the player walk,
the mathematically related strafe scaling and the numeric sprint
preservation authorized above.

GRAMMAR

This is a localized numeric player-movement balance pass, not a movement
engine rewrite.

The previous conflict is resolved by lowering the walk increase to 1.30x,
not by changing sprint's absolute speed and not by redesigning movement.

Only the player walk calculation, its existing strafe relationship and the
numeric sprint calculation needed to preserve absolute sprint speed are in
scope.

If shared movement architecture, collision or timestep code must change,
STOP before building and report that the scope and gate need a captain
decision.

Do not change animation or timing to hide a speed problem. Report visual or
feel side effects without fixing them in this pass.

Andre retains final feel approval.

REFERENCES

- docs/cards/WALK-1.md: source audit and scale-invariant conflict proof.
- docs/cards/WOLF-AGGRO-1-CORRECT-1.md: current riders and evidence limits.
- No visual references are required for this numeric movement pass.

BASELINE

The existing pre-WALK binary may be used for baseline measurements only if
its provenance matches full binary MD5
6603e90931d0bf94153e176b9528634c and the expected pre-WALK gameplay source.

Do not build the parent. If a trustworthy baseline binary is unavailable,
use the verified static source baseline and mark affected runtime baseline
comparisons UNVERIFIED.

PROBES AND ACCEPTANCE EVIDENCE

Use real phase 134 only if the fresh source inventory confirms that it is
unused. Otherwise use the lowest genuinely unused real phase and report the
choice. Never use phase 133 or sentinel 170 as evidence.

Required:
- Validator PASS for all 27 maps.
- Existing targeted movement probes identified from AGENTS.md PASS.
- A new real movement phase measures forward walk over a fixed course and
  verifies the 1.30x source target within the reported measurement tolerance.
- The same fixed-course method measures sprint and compares its absolute
  speed with the trustworthy baseline.
- Sprint remains strictly faster than normal walking.
- Sprint stamina drain, regeneration and delay match the baseline behavior.
- Strafe retains the existing 0.6 relationship to forward walk.
- One normal-campaign private-X11 smoke run enters forest01 without dialogs
  and completes walking, strafing, sprinting, stamina and collision checks.

GATE

Gate: TARGETED MOVEMENT SMOKE.

Reason: the intended diff is limited to numeric player walk/strafe/sprint
calculations and directly related probes. It must not alter timestep,
collision, AI or shared movement architecture.

Plan statically before building. Use at most one canonical build:

env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x

Do not run full selftest, replay suites, ammo tests, EXIT tests or known-red
phases. No build/test retry loops. If a required check fails, preserve the
evidence and report WIP/red honestly.

MANUAL FOLLOW-UP

Include exact manual captain steps in the new card for:
- Walking the same fixed course at normal speed.
- Walking the same course with sprint.
- Comparing sprint against normal walking.
- Checking stamina drain and regeneration.
- Checking strafing and collision at the new speed.

Do not claim final feel approval.

WORK CONTRACT

You will receive NO mid-pass messages. Work from this card only until the
report is done. If you find a problem the card does not cover, record it
under DEVIATIONS and do not improvise a fix.

When asked for status, answer with status first: exact command, process
state and last output line. Then continue.

If anything material is ambiguous, ask before starting. Never improvise.

COMMIT

Update:
- strBuild$
- AGENTS.md Working on: WALK-1-CORRECT-1
- docs/cards/WALK-1-CORRECT-1.md with this card and final results
- only directly related movement probes and documentation

Preserve docs/cards/WALK-1.md as the historical stop record.

Make exactly one selective local commit containing only this pass's files,
even if the result is WIP/red or incomplete. Mark it honestly.
Review the cached diff before committing.

Never push.

REPORT

Report:
- Branch, HEAD before/after and parent.
- Git status before/after.
- Verified old and new walk values with units and exact ratio.
- Old and new strafe values and ratio preservation.
- Sprint calculation before/after and absolute speed preservation.
- Stamina values and timing preservation.
- Baseline binary provenance or UNVERIFIED.
- Exact staged files and diff stat.
- Build command, exit code, build count and full binary MD5.
- Validator and targeted PASS/FAIL counts.
- Measured walk, strafe, sprint and stamina results with tolerances.
- Normal-campaign smoke evidence.
- Protected-file and save MD5 before/after.
- Process cleanup.
- Deviations and unresolved findings.
- Manual captain follow-up location.
- Full commit hash and message.
- Pushed: NO.

Stop after the report.