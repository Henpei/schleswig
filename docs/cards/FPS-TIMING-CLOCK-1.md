# CARD: FPS-TIMING-CLOCK-1 — INTERIM MAIN-LOOP CLOCK FIX

TYPE: LOGIK / Vibe CLI
 Parent: d17dcc3229f7e80e1f49d3331559aaab39480b79.
 strBuild$: "43d68b6" -> bump to "d17dcc3".

## Scope (interim — NOT full FPS independence)
1. Main-loop frame-clock block ONLY: Timer-based curTime/prevTime replaced with
   _UPTIME using DOUBLE clock/delta variables (clockNow#/clockPrev#/clockDelta#/
   clockUsed#/clockLast#).
2. Previous clock initialized on the first frame and on state$ transitions so the
   first delta is zero, never a large catch-up delta (clockPrevState$ guard).
3. The normal-path substitution `dt <= 0 -> 1/60` is REMOVED. A zero or negative
   measured delta contributes zero simulated time.
4. The existing 0.05 s clamp is kept unchanged.
5. No accumulator / fixed-step loop yet (that is CORE-1).
6. dtOverride and every other Timer site unchanged; no probe rewrites.
7. Aggregate telemetry only, appended at most once per second (inside the existing
   once-per-second FPS trigger), never per-frame Open/Close:
   /tmp/schleswig_clock.log — wall_s, frames, fps, rawAvg_s, rawMax_s, usedAvg_s,
   simT_s, simPerWall, clamped, zeroDelta. Counter semantics (cumulative vs
   per-window, dtOverride! application point, window derivation, limitations)
   are corrected in the CORRECT-1 addendum at the end of this card.
8. This card must not claim full FPS independence; CORE-1 replaces the
   variable-dt/clamp model with the fixed-step architecture.

## Probes
1. Static proof: clock block uses _UPTIME, no dt<=0->1/60; unrelated Timer sites unchanged.
2. Canonical build exit 0 + validator OK (27 maps).
3. Same route on forest01 and sewers01, parent and child, >=10 s per run:
   wall time, rendered frames, render FPS, raw delta, used dt, simT delta,
   sim/wall, clamped frames.
4. In windows where no frame exceeds 50 ms, child sim/wall must be 0.98-1.02.
   Clamped windows reported separately.
5. Full selftest + five replay suites once, parent differential. No retry loops.
   Any failure not proven pre-existing on parent: stop without commit.

## Gate
FULL GATE (main-loop timing changes). Targeted probes first, one full-gate
attempt afterward. ONE commit + push only if all done criteria are met.

## Result — INCOMPLETE / NO COMMIT (corrected by FPS-TIMING-CLOCK-1-CORRECT-1)
- The CLOCK-1 implementation exists in the working tree (uncommitted) and was
  built cleanly (exit 0) with VALIDATOR OK, but the card's gate was never
  completed: the FAS7 follow-up pass stopped without commit (child fas7 player
  death, stop rule), and the FAS7-ISOLATE pass was interrupted by captain stop
  order before its commit decision. NO COMMIT was made by any pass.
- Evidence that exists is listed in the Verification sections below and in the
  FAS7-ISOLATE stop report; phase coverage was NOT exact (see Verification).
- Remaining CORE-1 work: fixed 1/60 simulation step + _UPTIME accumulator,
  max 15 steps (0.25 s) catch-up per rendered frame with droppedTime accounting,
  edge-trigger latching consumed exactly once per sim step, gameplay Timer-site
  migration to sim time, dtOverride/probe 11a-11e/77-81 migration, render
  interpolation (out of scope here).

## ADDENDUM — FPS-TIMING-CLOCK-1-FAS7 follow-up (captain's ruling)

### Ruling on fas7
Git history establishes fas7 as a functional "shoot until the enemy dies" test
(55d5a3e introduced it with a six-second failsafe; b10e596 describes three shots
plus ammo verification; 9d498d set the precedent for deterministic sim-time tests).
Its six-second wall-clock limit is a WATCHDOG, not a documented TTK or balance
requirement. CLOCK-1's gate found fas7 failing on the child because the corrected
sim/wall timing (1.0 instead of the parent's inflated ~1.4-1.5) shifts the third
shot from ~5.7 s to ~6.2 s wall — past the old 6 s watchdog. Reload timers are
dt-driven (Schleswig.bas line ~2155), so the corrected clock legitimately changes
wall-clock shot cadence.

### Changes applied (test code only, SelftestDrive Case 7)
- Watchdog increased 6 -> 20 WALL seconds; the check stays on wall Timer.
- Required comment added verbatim near the watchdog: "Watchdog only, not a TTK or
  balance assertion. The current fire cooldown uses wall Timer; sim-time conversion
  alone would not make this probe deterministic."
- Dedicated sim-time mark captured on fas7 entry (fas7SimMark!, fas7WallMark).
- Per-shot and enemy-death telemetry logged to the selftest log: wall elapsed,
  sim elapsed, enHP, ammoN(1), magazine state (wpMagNow/wpMag), shot count
  (fas7 shot n=... / fas7 death ... lines; dedicated variables fas7Entered,
  fas7WallMark, fas7SimMark!, fas7ShotMark&, fas7LastShots&, fas7ShotN&).
- Every functional assertion preserved at the time of the FAS7 pass (PASS message,
  fas7b ammo-tick checks, watchdog FAIL message). SUPERSEDED (CORRECT-1): the
  "phase transitions preserved" part of the original claim is stale — the
  FAS7-ISOLATE pass changed the watchdog failure path (it now terminates instead
  of advancing to fas8) and added the dead-state loud handler; see "Loud failure
  handling" below. No gameplay, weapon, reload, enemy, movement, map, or save
  value changed.

### Verification — INCOMPLETE / NO COMMIT (corrected by CORRECT-1)
The FAS7 pass ended NO COMMIT (stop rule: child fas7 player death, not proven
pre-existing on parent). Evidence that exists: static diff evidence, build
exit 0 + VALIDATOR OK (both binaries rebuilt clean), targeted clock telemetry
on forest01/sewers01 (parent vs child), parent full selftest (aborted at the
parked fas10 flake), child full selftest (hung at fas7 player death), fas7
wall/sim shot timestamps. NOT completed: exact phase coverage (the child run
never passed fas7, so phases after it were not executed), the five replay
suites on the child (not run after the stop rule fired), and any commit.
Already-happened deviations: parent full run aborted at fas10 (parked
intermittent flake); child full run hung in dead state during fas7 (the
pre-isolation code had no dead-state handler for phase 7).

### Remaining limitations
- CLOCK-1 is an INTERIM wall-clock correction: below ~20 fps the 0.05 clamp still
  loses time; the mixed wall-Timer/dt architecture (fire cooldown on wall Timer,
  reload/AI timers on dt) remains for CORE-1/TIMERS-1. No fixed-step 60 Hz
  simulation yet; PERF-60 not complete; render FPS is separate from sim elapsed.
- fas10-occlusion remains parked (intermittent). SUPERSEDED (CORRECT-1): the
  earlier screen-size claim ("environmental contributor was the 1280x1024 window
  on a 1280x720 screen") is stale — the 720p/1080p runs disproved it; see the
  "fas10 description correction" section below. Do not investigate fas10 here.

---

## Addendum: FPS-TIMING-CLOCK-1-FAS7-ISOLATE (captain's ruling)

### Parent/child shot timestamps and player-death evidence (FAS7 pass, clean builds)
Parent (clean d17dcc3): fas7 PASSED — player survived with hp~10, shots at wall
~1.7 s / ~3.7 s / ~5.7 s, ammoN(1) 5->2. Child (CLOCK-1, sim/wall ~1.0): the player
DIED at wall ~5.5-6 s, before shot 3 (~6.3 s). Child fas7 telemetry:
shot n=1 wall=1.978516 sim=1.980620; shot n=2 wall=4.286133 sim=4.289354
(interval 2.31 s wall); then hp 40->30->30->20->10->0 (dead). Root cause: the enemy
melee cooldown is wall Timer (Schleswig.bas line ~2672, `Timer - enLastHit(i) >= 0.7`,
damage `hp = hp - enDmg(i)` line ~2674) while the player reload is dt-driven (line
~2155) — the corrected clock slowed the player's wall-clock reload cadence ~30%
relative to the unchanged wall-Timer enemy melee, so the player loses the point-blank
DPS race the parent won by hp~10.

### Phase-local isolation ruling (applied in SelftestDrive Case 7)
- fas7 entry logs fixture state BEFORE isolation: `fas7 entry hp=... enDmg(0)=...
  wall=... sim=...` (entry HP must be > 0; <= 0 is a STOP-and-report condition).
- `enDmg(0)` (the current phase-local melee-damage field; applied at line ~2674
  `hp = hp - enDmg(i)`; the fas7 fixture sets `enDmg(0)=10` at line ~8905) is saved
  to `fas7SavedDmg` and set to 0 for this fixture only. The global enemy register is
  untouched; no magazine seeding, no enemy HP/ammo/speed/cooldown/reload/player-stat
  changes, no player healing.
- Required comment added verbatim: "fas6 proves melee damage and fas8 proves player
  death. Fas7 isolates projectile hits and ammo accounting. Melee damage is disabled
  only in this fixture. Combat balance is tracked separately."
- `enDmg(0)` is restored from `fas7SavedDmg` on the fas7 PASS exit (strictly
  phase-local; SpawnEnemies also resets enDmg(i)=10 at line ~5324).
- Every explicit shot/hit/enemy-death/ammo assertion preserved, including fas7b
  ammo-tick checks.

### Fas8 lethal fixture verified (no edit needed)
Fas8 setup explicitly sets its own lethal scenario: `hp = 25` (line ~8986), enemy 1
placed adjacent (`enX(1) = px + 1`) with `enHP(1)=3: enDmg(1)=10` (line ~8988).
The fas7 isolation touched only `enDmg(0)` (restored on exit anyway), so fas8 still
proves real player death through enemy 1 melee. No fas8 edit was required.

### Loud failure handling (applied)
- Dead-state branch: if `selftest And testPhase = 7`, logs
  `FAIL fas7-dod-av-skott player-died enHP=... ammoN(1)=... shots=... wall=... sim=...`
  + `SELFTEST FAIL`, calls ShutdownSound and Ends. SUPERSEDED (CORRECT-1): the
  absolute claim "player death during fas7 can never hang" is withdrawn. What the
  code and the negative-control log prove: game-logic termination is immediate
  (FAIL + SELFTEST FAIL logged at the death frame, zero further game output, no
  advance to fas8, never converted to PASS). The OS-level process may still
  linger on End (observed on all binaries this pass); clean selftest process
  exit belongs to SELFTEST-EXIT-1.
- Fas7 watchdog failure path (20 wall s): now logs `SELFTEST FAIL`, ShutdownSound,
  End — instead of silently advancing to fas8. Fas8 is reached only after a genuine
  fas7 PASS.

### OPEN BALANCE ISSUE (captain decision required — NOT resolved by this pass)
With sim/wall corrected to ~1.0, the player's dt-driven reload cadence is ~30%
slower in wall time relative to the wall-Timer enemy melee (0.7 s cadence). In a
point-blank musket fight against a melee enemy the player now dies before shot 3
(parent build: survived with hp~10). This is a real combat-balance consequence of
the clock correction, not a test artifact. This pass does NOT approve or fix it:
no weapon cooldown, reload, damage, enemy stat, player speed, map or save value was
changed. The captain must decide whether the new cadence is acceptable; PERF-60,
CORE-1, TIMERS-1 and the final balance/release gates remain separate. Note: at
sim/wall 1.0, unifying the clock (TIMERS-1/CORE-1) does not by itself change the
relative combat cadence — the melee/reload clock mix is the issue.

### fas10 description correction
fas10-occlusion is a parked TIMING-SENSITIVE flake. The 720p/1080p runs disproved
the earlier screen-size hypothesis: the window is fixed 1280x1024 and fas10 failed
identically on both screen sizes (deterministic frontPix/behindPix/apcx; eyePix
varies run-to-run). Do not claim a larger Xvfb screen fixes fas10.

### Verification — INCOMPLETE / NO COMMIT (corrected by CORRECT-1; pass interrupted by captain stop order)
Evidence that exists (logs preserved under /tmp/fas7iso-*):
- Static diff evidence; clean parent/child rebuilds (exit 0) + VALIDATOR OK (27 maps).
- Targeted group `1,2,3,4,5,6,7,8,9,170`: parent all PASS; child fas7 entry
  `hp=90 enDmg(0)=10` logged before isolation, isolation held, 3 shots with
  wall≈sim telemetry, `fas7 death … enHP=0`, PASS fas7 / fas7b / fas8 (real
  player death) / fas9.
- Negative control (disposable copy, 1-line forced-melee injection, since
  discarded): `FAIL fas7-dod-av-skott player-died enHP=1 ammoN(1)=3 shots=2
  wall=6.371094 sim=6.384187` + `SELFTEST FAIL` at the death frame, zero further
  game output, no advance to fas8.
- Targeted clock probes (25 s replay, forest01/sewers01): child worst 1-s window
  0.9996 (derived by differencing consecutive cumulative telemetry lines),
  cumulative 0.9986/0.9984, clamped=0, zeroDelta=4 (boot/state-transition frames);
  parent still inflated (~1.4-1.5 by stamina anchors). Actual render FPS 40-58.
- Full selftest once per binary, no retries: 26 PASS / 1 FAIL both, identical
  sequence, both abort at `FAIL fas15f-killall-ball alive=1 killsTotal=1`
  (byte-identical, pre-existing parked). Covers phases 1-11, 14, 15-partial.
- Filtered groups on both binaries: S1b (17-96 + 97-partial; both abort at
  `FAIL 15e-danish-ceiling ceil=0xFF17120E`, byte-identical), S2/S2b (98, 99,
  100; both abort at `FAIL 15h-citadel-pinned-frame … h=1398483913 …`,
  byte-identical), S3 (101-132: 88 PASS / 0 FAIL both, SELFTEST OK, normalized
  diff 0 lines), S4a (12: fas12a + fas12b PASS both, identical values).
- All five replay suites sequential on both binaries, exit 0 (child reload
  passed on a clean rerun after an invalidated first attempt — see deviations).
- Save MD5 unchanged (6c650d6c72e30894007c4942b2c85d9b before/after).
NOT completed / not claimed:
- NO exact phase coverage. Unexecuted on BOTH binaries (Cases proven
  byte-identical to parent): phase 13 (structurally unreachable in filtered
  groups — needs testFlag=6 from Case 12's exit; scan-reach hangs), phase 16
  (needs phase 15's StartRun fixture; parent probe: FAIL fas16a-recoil
  recoil=0), phase 15 sub-probes after fas15f, phase 97 sub-probe after
  15e-danish-ceiling (15e-render-profiles), fas12c/fas12d (need phase 13 first).
- Group T (full terminal sequence 12→13→12 incl. fas13 series and fas12c/12d)
  was started on parent only and aborted at a group-composition artifact
  (`FAIL 15f-default-profile … areaProfile=1` at phase 98; the same check
  passed in S2) — invalid as terminal-sequence evidence; never run on child;
  interrupted by captain stop order. Not rerun.
- NO COMMIT and NO PUSH were made; the working tree remains uncommitted.
Already-happened reruns and deviations (recorded, not rerun): parent S1 attempt 1
log lost to a delete-before-copy error (regenerated as S1b); parent S2 log
clobbered by a late wrapper trailing cp (regenerated as S2b); child S1 attempt 1
aborted at `FAIL 6d-c readme=0` (run dir lacked README.md — environment
artifact, fixed by copying README.md + docs/BUILD-AND-RUN.md); child reload
suite first attempt invalid (orphaned game process from a killed driver
contaminated the shared replay log; clean rerun passed); several runs ended with
the known pre-existing QB64-PE post-End OS hang (exit 124 after the terminal log
line) — game-logic termination was immediate in every case.

---

## ADDENDUM — FPS-TIMING-CLOCK-1-CORRECT-1 (static correction, captain directive)
No builds, selftests, replay suites, or game sessions were run for this
correction. Static edits only; AGENTS.md and all other files left unchanged.

### 1. FAS7 entry HP guard (Schleswig.bas, SelftestDrive Case 7 entry block)
Implemented the card's missing guard: if player hp <= 0 on FAS7 entry, log a
loud FAIL with the HP value and stop through the existing selftest termination
path (STLog + `SELFTEST FAIL` + ShutdownSound + End — the same path used by the
fas4/fas11/fas14c/fas15f failure branches). Selftest-only; no gameplay change.
Quoted as applied (directly after the existing `fas7 entry …` log line, before
the melee isolation):

```qb64
                ' FPS-TIMING-CLOCK-1-CORRECT-1: FAS7 entry guard — entry HP must be > 0 (selftest-only)
                If hp <= 0 Then
                    stMsg$ = "FAIL fas7-entry-hp hp=" + Str$(Int(hp)) + " (FAS7 entry HP must be > 0; loud stop, no advance)"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
```

### 2. Telemetry semantics — corrected to match the actual code
The Scope item 7 field list was accurate but incomplete. Actual semantics
(Schleswig.bas main-loop clock block and the once-per-second append block):
- ALL counters are CUMULATIVE since process start (zero points `clockTeleT0#` /
  `clockTeleSim0!`): `wall_s`, `frames`, `rawAvg_s`, `usedAvg_s`, `simT_s`,
  `clamped`, `zeroDelta` never reset per window; `simPerWall` as written is the
  CUMULATIVE ratio since start, not a per-window value; `rawMax_s` is the
  running maximum raw frame delta since start (it includes the boot map-load
  frame, e.g. ~3.4 s) and is never reset.
- The append trigger is the existing once-per-second WALL-clock FPS trigger
  (`If clockNow# - clockLast# >= 1`). Measurement windows are therefore
  wall-clock ~1 s, aligned to that trigger — NOT sim-time windows.
- Per-window sim/wall is NOT written by the game. It is derived post-hoc by
  differencing consecutive cumulative lines (ΔsimT_s / Δwall_s), which is how
  the FAS7-ISOLATE pass verified the 0.98-1.02 window requirement.
- `dtOverride!` is applied AFTER the clock path: `dt = clockUsed#` (clamped
  measured delta), then `If dtOverride! > 0 Then dt = dtOverride! …`. `simT!`
  accumulates the POST-override dt, while `usedAvg_s`/`clockUsedSum#`
  accumulate the PRE-override `clockUsed#`. Under `dtOverride!` the two
  diverge; the telemetry's `usedAvg_s` does not reflect the forced dt.
- Limitation (documented, not redesigned): the current telemetry cannot
  directly prove any specific per-window ratio or per-window raw maximum — it
  writes only cumulative counters. Any per-window claim must be derived from
  consecutive lines, the first window includes boot/state-transition
  zero-delta frames, and a per-window raw max cannot be recovered at all.

### 3. Claims removed or marked superseded in this card
- FAS10 screen-size claim in "Remaining limitations" — marked SUPERSEDED (the
  720p/1080p runs disproved it; see "fas10 description correction").
- "phase transitions preserved" in the FAS7 addendum — marked SUPERSEDED (the
  FAS7-ISOLATE pass changed the watchdog failure path and added the dead-state
  handler).
- Absolute "can never hang" in "Loud failure handling" — marked SUPERSEDED;
  restated to what code and logs prove (immediate game-logic termination; OS
  process may linger on End; clean process exit belongs to SELFTEST-EXIT-1).
- Both "Verification" sections and the "Result" section rewritten to
  INCOMPLETE / NO COMMIT with exact evidence and gaps (above).
