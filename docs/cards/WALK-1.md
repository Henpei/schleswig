# PASS WALK-1: SUBSTANTIAL NORMAL-WALK SPEED INCREASE

STATUS: **STOPPED BEFORE BUILDING — structural constraint conflict proven at the
static audit. NO code changes, NO build, NO game execution. Captain decision needed
(see section 6).** Committed honestly as stopped/red per the card's commit rule.

AGENT / TYPE: VIBE CLI - LOGIK
THINKING: medium
EXPECTED HEAD: 1bdb72410668798537881b8d763e8f30211c45a1
CARD FILE: docs/cards/WALK-1.md

## 1. IDENTITY — verified actual state (STEP 0)

- Branch: `main` (git branch --show-current)
- HEAD before: `1bdb72410668798537881b8d763e8f30211c45a1` (WOLF-AGGRO-1-CORRECT-1,
  documentation-only correction) — matches the expected HEAD exactly.
- Parent: `077c5683a6f85457dcf22892b685ee5b02a8d85b` (WOLF-AGGRO-1 gameplay).
- git status --short before: tracked tree CLEAN; only the four protected untracked
  files: `docs/cards/AMMO-FULLBC-1.md`, `end`, `fel.png`, `schleswig.sav`.
- git diff --stat before: empty (no tracked modifications).
- No fetch, reset, rebase, stash, clean or revert performed.

Protected-file MD5 before (recorded, re-verified identical before the report):
- schleswig.sav  `6c650d6c72e30894007c4942b2c85d9b`
- end            `4a46a8303c68ba0e2a73df6444c1b02f`
- fel.png        `484cfb83de222ac560e409b1a6ee061c`
- docs/cards/AMMO-FULLBC-1.md `c858e382b387f6f77f31355d49089907`

Selftest phase inventory recorded from source (SelftestDrive Case labels):
Cases 0-133 consecutive, NO Case 134, Cases 135-140 present. Case 133 is
filter-only (returns immediately). Sentinel 170 has no Case and asserts nothing
(zero evidence, per the standing rider). Earlier "132 phases" totals were not
trusted; this is the actual inventory.

strBuild$ decision: **left unchanged at "690ab47"**. The card conditions the bump
to "1bdb724" on implementation ("After implementation, set strBuild$ ..."); this
pass implemented nothing, so no bump was made.

Sources read: AGENTS.md, docs/cards/WOLF-AGGRO-1.md,
docs/cards/WOLF-AGGRO-1-CORRECT-1.md, docs/cards/NORMAL-PLAY-1.md, this card.
No unambiguously named active Schleswig log exists (known documentation deviation,
carried from previous passes; not invented).

## 2. TARGET 1 — current-state static audit (complete, source-verified)

All values from Schleswig.bas at HEAD 1bdb724 (gameplay code from 077c568):

| Quantity | Source | Value | Units |
|---|---|---|---|
| moveStep | line 366 `moveStep = 0.0156` | 0.0156 | cells per (dt*60) unit |
| speed | line 1001 `speed = dt * 60` (only assignment) | dt*60 | frame-scale factor |
| Normal walk (forward/back) | movement blocks lines 2116-2135: `moveStep * speed * spdMul` | **0.0156 x 60 = 0.936** | cells/s |
| Strafe (A/D) | lines 2128-2135, 0.6 x the walk product | 0.5616 | cells/s |
| Sprint multiplier | line 699 `Const stamSprintMult! = 1.5`; line 1939 `spdMul = stamSprintMult!` when sprinting (only spdMul assignments: 1 default, 1.5 sprint) | 1.5 | dimensionless |
| Sprint absolute | walk x 1.5 on the SAME moveStep base | **1.404** | cells/s |
| Stamina max | line 695 `stamMax! = 100` | 100 | points |
| Stamina drain | line 697 `stamDrain! = 20` while sprinting | 20 | points/s |
| Stamina regen | line 698 `stamRegen! = 12`, after `stamPause! = 1` s post-empty pause (line 696); unlock when stamina > 0 | 12 | points/s |
| Sprint gate | Shift (PhysKeyDown% 100304/100303) + mvF/mvB + stamina > 0 + not sprintLock | — | — |

Grep-verified: no other speed/spdMul assignments exist anywhere in the file; all
four movement blocks (mvF/mvB/mvL/mvR) use the identical
`moveStep * speed * spdMul` product. The dodge burst (lines 2143-2144) also uses
`moveStep * speed * spdMul * 3` — it would scale with any moveStep change (side
effect noted; moot since no change was made). Selftest bots save/restore moveStep
and set 0.08 (lines ~12068, 12184, 12327, 14095) — self-adapting. Probe 6e-d
(Case 26) asserts `c26spdMax! = stamSprintMult!` (auto-adapts to the Const).

The previously reported ~0.94 cells/s walk reference is CONFIRMED by source
(0.936 cells/s).

## 3. TARGETS 2-3 — the structural conflict (proof)

Card constraints:
- (2) walk_new in [1.5, 2.0] x verified walk = [1.5, 2.0] x 0.936 = **[1.404, 1.872] cells/s**.
- (3a) sprint ABSOLUTE speed preserved = **1.404 cells/s** (and stamina
  drain/regen unchanged).
- (3b) sprint must remain **strictly faster** than normal walking:
  1.404 > walk_new  =>  walk_new < 1.404 cells/s.

(2) demands walk_new >= 1.404; (3b) demands walk_new < 1.404. Contradiction.
At exactly 1.5x (walk_new = 1.404) sprint and walk are EQUAL — not faster — so
even the lowest allowed value fails (3b).

Scale-invariance: sprint is structurally walk x 1.5 because `spdMul =
stamSprintMult!` multiplies the SAME `moveStep * speed` product in every movement
block (lines 2116-2135). Therefore sprint_abs = 1.5 x walk_current for ANY walk
value, and the constraint pair walk_new >= 1.5 x walk AND walk_new < 1.5 x walk is
unsatisfiable independent of the absolute walk speed. **No runtime measurement can
change this conclusion** — it follows from the source structure, not from measured
values.

Satisfying all three constraints would require redesigning movement (decoupling
sprint from the walk multiplier, e.g. an independent absolute sprint speed, or
raising the sprint absolute cap) — explicitly forbidden by the card ("localized
movement-balance pass, not a movement-engine rewrite"; "preserve the current
absolute sprint speed"; "Do not change ... shared movement architecture").

## 4. DECISION — STOP before building (card escape clause)

Card text: "If no value inside the range works without redesigning movement, STOP
before building and report the conflict."

Applied. Consequently:
- NO changes to Schleswig.bas (git status confirms tracked tree clean; Schleswig.bas
  MD5 25b0fc122da93bb3cea1346854cfcadb unchanged this pass).
- NO build (the one allowed canonical build was NOT used).
- NO game execution, NO selftest, NO replay suites, NO validator run, NO probes —
  all acceptance probes are implementation-path items and are moot without an
  implementation. Known-red phases (15e@97, 8g@52, 15h) were not touched.
- Runtime baseline: NOT MEASURED. Judgment call, documented: the existing binary
  (MD5 6603e90931d0bf94153e176b9528634c) has matching provenance with the expected
  pre-WALK source, but measuring walk/sprint on it cannot alter the scale-invariant
  structural proof in section 3, so execution was skipped to honor the standing
  safety riders (runner-only private X11, never the captain's session) with zero
  decision value gained. Static source baseline used instead.
- Manual captain follow-up (walk vs sprint comparison over a fixed course): MOOT —
  no new value was chosen; nothing to feel-test.

## 5. What a resolution would require (captain decision needed)

One of:
- (a) Lower the allowed walk-increase range below 1.5x (e.g. 1.2-1.4x), keeping
  sprint absolute at 1.404 cells/s and sprint strictly faster than walk; or
- (b) Allow raising the sprint ABSOLUTE speed (e.g. keep sprint = 1.5 x walk_new,
  so sprint rises to 2.1-2.8 cells/s) — this changes the "preserve sprint absolute"
  constraint and affects game balance; or
- (c) Decouple sprint from the walk base (independent sprint constant) — a movement
  redesign requiring a new card and a broader gate; or
- (d) Accept walk == sprint at exactly 1.5x (sprint no longer faster — violates
  the card's requirement, listed only for completeness).

Recommendation: (a) is the smallest change consistent with the card's intent
(substantial walk increase, sprint preserved and faster). The captain decides.

## 6. Riders honored

- WOLF-AGGRO-1 changes preserved untouched (scream radius 10, death scream, search,
  pack separation); probe 107 / finding F1 not altered.
- WOLF-AGGRO-1 remains RED against its gate contract and is NOT claimed as an
  approved baseline; its real-play scream/search acceptance stays MANUAL/PENDING.
- Ammo hold active: ammo_replay_test NOT run, no ammo work.
- No EXIT tests, no known-red phases run separately, full-gate debt remains open.
- Wayland disabled; no game execution at all this pass; no processes started, nothing
  to clean up.
- Sentinel 170 treated as zero evidence.
- Protected files untouched and untracked; MD5s identical before/after (section 7).
- English documentation and commit message.

## 7. REPORT data

- Branch: main (before and after).
- HEAD before: 1bdb72410668798537881b8d763e8f30211c45a1; parent
  077c5683a6f85457dcf22892b685ee5b02a8d85b.
- HEAD after: see commit hash in the session report (this card + AGENTS.md only).
- git status before: clean tracked tree + 4 protected untracked files (above).
- git status after: same 4 protected untracked files; this card and AGENTS.md
  committed; no other changes.
- Current vs new walk values: current 0.936 cells/s (walk), 0.5616 (strafe),
  sprint 1.404 cells/s absolute; NO new value chosen (stopped at conflict).
- Sprint calculation before/after: unchanged (spdMul = stamSprintMult! = 1.5 on the
  shared moveStep*speed base); absolute preservation moot (no change).
- Baseline binary provenance: existing ./schleswig MD5
  6603e90931d0bf94153e176b9528634c matches the expected pre-WALK provenance;
  runtime baseline measurement NOT PERFORMED (scale-invariant structural proof —
  see section 4).
- Build command: NOT RUN (stopped before building per the card escape clause).
  The unused allowed command was:
  `env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x`
- Binary MD5: N/A (no build).
- Validator / targeted probes / selftest / replays: NOT RUN (no implementation;
  all are implementation-path acceptance items).
- Normal-campaign smoke evidence: NONE (no execution; marked NOT RUN, not passed).
- Protected-file and save MD5 before/after: identical (section 1 values re-verified
  before this report).
- Process cleanup: no processes started this pass; nothing to clean up.
- Deviations: (1) runtime baseline not measured — justified in section 4;
  (2) no active Schleswig log exists (carried known deviation); (3) phase inventory
  recorded from source differs from older copied totals ("132 phases") — actual:
  Cases 0-133 + 135-140, no 134.
- Unresolved findings: the constraint conflict itself (section 3) awaits a captain
  decision (section 5).
- pushed: NO.

## 8. Original card text (verbatim, for the record)

PASS WALK-1: SUBSTANTIAL NORMAL-WALK SPEED INCREASE

AGENT / TYPE: VIBE CLI - LOGIK
THINKING: medium
EXPECTED HEAD: 1bdb72410668798537881b8d763e8f30211c45a1
CARD FILE: docs/cards/WALK-1.md

IDENTITY

Verify actual local branch, HEAD, parent and git status before changing anything.
Expected branch: main. Expected HEAD: the full hash above.

The expected HEAD is a documentation-only correction. The current gameplay code
comes from 077c5683a6f85457dcf22892b685ee5b02a8d85b.

If actual state differs, STOP and report. Do not fetch, reset, rebase, stash,
clean or revert.

Record the actual selftest phase inventory from source. Do not trust copied phase
totals. After implementation, set strBuild$ to the actual parent short hash:
1bdb724. All new comments, documentation and commit messages must be English.

STEP 0 - SOURCES AND RIDERS

Read:
- AGENTS.md
- docs/cards/WOLF-AGGRO-1.md
- docs/cards/WOLF-AGGRO-1-CORRECT-1.md
- docs/cards/NORMAL-PLAY-1.md
- this card
- any active Schleswig log only if unambiguously identified

Andre has explicitly postponed the manual WOLF-AGGRO feel-test and ordered this
pass now. Do not block on that manual test, but do not claim that WOLF-AGGRO-1 is
approved. Its original gate remains historically RED and its real-play scream/search
acceptance remains pending.

Preserve every WOLF-AGGRO gameplay and documentation change, including the wolf
scream radius, death scream, search behavior and pack separation. Do not alter
probe 107 or finding F1 in this pass.

Preserve all dirty and untracked files. These protected files must remain
untouched and untracked:
- docs/cards/AMMO-FULLBC-1.md
- end
- fel.png
- schleswig.sav

Record their MD5 values before starting. Never stage saves, binaries, logs or
scratch files. Never use git add -A.

Additional riders:
- Phase/filter sentinel 170 is not a probe and counts as zero evidence.
- The ammo hold remains active. Do not run ammo_replay_test or any ammo work.
- Do not run EXIT tests or known-red phases separately.
- Full-gate debt remains open.
- Wayland remains disabled. Use only tools/run_isolated.py private X11/Xvfb.
- Do not change audio or runner code.

TARGET TABLE

1. Current-state audit:
   Statically locate normal walking speed, sprint speed or multiplier, stamina
   drain/regeneration and every shared calculation between them. Report current
   source values and units. The previously reported walk speed of approximately
   0.94 cells/s is a reference, not a trusted current fact.

2. Normal walking speed:
   Increase normal player walking speed substantially. Choose one reasoned new
   value within 1.5-2.0 times the verified current walk speed. A marginal
   adjustment is not acceptable.

3. Sprint preservation:
   Preserve the current absolute sprint speed in cells/second and the current
   stamina drain/regeneration behavior. Sprint key bindings remain unchanged.

   If sprint is currently calculated as walk speed times a multiplier, adjust the
   calculation so sprint's absolute target remains equivalent while normal walking
   increases.

   Sprint must remain faster than normal walking. If the chosen increase conflicts
   with that requirement, choose a lower value inside the allowed range. If no value
   inside the range works without redesigning movement, STOP before building and
   report the conflict.

4. Unchanged systems:
   Do not change enemy speeds, AI, maps, collision, timestep/dt handling, camera,
   animation, weapons, stamina constants, saves or game balance outside normal
   player walking speed and the mathematically necessary sprint preservation.

GRAMMAR

This is a localized movement-balance pass, not a movement-engine rewrite.

The agent chooses the exact new walk value inside the allowed range and reports the
old value, new value, ratio and reasoning. Andre retains final feel approval.

Do not change animation or timing to hide a speed problem. Report any visual or feel
side effects without fixing them in this pass.

BASELINE

The existing pre-WALK binary may be used for baseline measurements only if its
provenance matches final binary MD5 6603e90931d0bf94153e176b9528634c and the
expected pre-WALK source.

Do not build the parent. If a trustworthy baseline binary is unavailable, use the
static source baseline and mark runtime baseline UNVERIFIED.

PROBES AND ACCEPTANCE EVIDENCE

Add or update focused movement probes using the next free real phase number. Never
use sentinel 170 as evidence.

Required:
- Validator PASS for all 27 maps.
- Existing targeted movement probes identified from AGENTS.md PASS.
- Normal walk measured over a fixed course matches the chosen new source target
  within the reported measurement tolerance.
- Measured walk increase is within the chosen 1.5-2.0x range.
- Sprint measured over the same course remains within 5 percent of its verified
  baseline absolute speed, or is marked UNVERIFIED if no trustworthy runtime
  baseline exists.
- Sprint stamina drain and regeneration match the baseline behavior.
- Sprint remains faster than normal walking.
- One normal-campaign private-X11 smoke run enters forest01 without dialogs and
  completes walking, sprinting and collision checks.

GATE

Gate: TARGETED MOVEMENT SMOKE.

Reason: the intended diff is limited to normal walk speed, mathematically necessary
sprint preservation and directly related probes. It must not alter timestep,
collision or shared movement architecture.

Plan statically before building. Use at most one canonical build:

env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x

If static analysis shows that shared movement architecture, collision or timestep
code must change, STOP before building and report that the scope and gate need a
captain decision.

Do not run full selftest, replay suites, ammo tests, EXIT tests or known-red phases.
No build/test retry loops. If a required check fails, preserve the evidence and
report WIP/red honestly.

MANUAL FOLLOW-UP

Include exact manual captain steps in the card for comparing normal walking and
sprinting over the same fixed course. Do not claim final feel approval.

COMMIT

Update:
- strBuild$
- AGENTS.md Working on: WALK-1
- docs/cards/WALK-1.md with this card and final results
- only directly related movement probes and documentation

Make exactly one selective local commit containing only this pass's files, even if
the result is WIP/red or incomplete. Mark it honestly. Review the cached diff before
committing.

Never push.

REPORT

Report:
- branch, HEAD before/after and parent
- git status before/after
- current and new walk values with units and ratio
- sprint calculation before/after and absolute speed preservation
- baseline binary provenance or UNVERIFIED
- exact staged files and diff stat
- build command, exit code and full binary MD5
- validator and targeted PASS/FAIL counts
- measured walk, sprint and stamina results with tolerances
- normal-campaign smoke evidence
- protected-file and save MD5 before/after
- process cleanup
- deviations and unresolved findings
- manual captain follow-up location
- full commit hash and message
- pushed: NO

Stop after the report.
