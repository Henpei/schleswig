# PASS WOLF-AGGRO-1-CORRECT-1: EVIDENCE AND REPORT CORRECTION

AGENT / TYPE: VIBE CLI - LOGIK
THINKING: medium
EXPECTED HEAD: 077c5683a6f85457dcf22892b685ee5b02a8d85b
CARD FILE: docs/cards/WOLF-AGGRO-1-CORRECT-1.md

## IDENTITY (verified this pass, read-only)

- Branch: main. HEAD: 077c5683a6f85457dcf22892b685ee5b02a8d85b (WOLF-AGGRO-1),
  parent 690ab478b04145821fa175c9403e3bfe1bd567c3 (NORMAL-PLAY-1). Matches the
  expected HEAD exactly.
- git status before: tracked tree clean; untracked exactly the four protected
  files (docs/cards/AMMO-FULLBC-1.md, end, fel.png, schleswig.sav).
- Scope honored: no build, no game execution, no selftest/replay/ammo/EXIT/
  known-red runs, no captain display, no wayland. Read-only inspection only
  (git show/diff/log, md5sum, grep/sed on source, existing logs in
  /tmp/wolfaggro1/).

## 1. Commit 077c568 diff audit (report only, nothing fixed)

Commit touches exactly: AGENTS.md, Schleswig.bas, docs/cards/WOLF-AGGRO-1.md,
docs/dumps/WOLF-AGGRO-1_crossbow-selected.png,
docs/dumps/WOLF-AGGRO-1_wolf-aggro-crossbow.png. No maps, levels.lst, tools,
runner, audio or asset files.

Schleswig.bas hunks and their classification:
- Gameplay hunks (all four are the card's ordered targets, nothing else):
  - InitEnemyTypes: etRoarR!(ET_WOLF) 8 -> 10 (target 1).
  - EnemyTakeHit lethal branch: victim death-scream gated
    `hitSilent = 1 And enType(hitE) = ET_WOLF` (target 2).
  - Case 1: wolfSearch guard skipping the arrival pull for arrived wolves
    (target 4).
  - Post-pass-2 separation relaxation pass, ET_WOLF pairs only (target 5).
- Test/fixture hunks: DIM probe vars, strBuild$, 10 direct EnemyTakeHit call
  sites setting hitSilent=0, probe 101/107 fixture rewrites, chain
  132 -> 135, new Cases 135-140.
- Scan of all +/- lines for balance/timing constants (wpCool/wpDmg/wpMag/
  etHP/etDmg/etSpd/ammo caps/moveStep/turnStep/stamina/dt): only probe-fixture
  setups that READ register values, log strings and comments. No weapon,
  damage, speed, timing, save-format or map changes.

Findings (reported, not fixed):
- F1: Probe 107's expected values were changed (swCount delta 0->1, roarCount
  delta 0->1, pack wolf calm->woken). This is a test-expectation change, but it
  was explicitly ordered by the WOLF-AGGRO-1 card target 2 (the old assertions
  directly contradicted the ordered behavior) and is documented in the card.
  Not out-of-scope; flagged so the captain can confirm the re-pin of
  expectations was intended.
- F2: The search guard and separation pass apply to ALL wolves in normal play
  (intended by targets 4/5); the death scream is deliberately minimal
  (crossbow + wolf only). No unintended species or weapon is affected.
- F3: No out-of-scope gameplay change found. The +983/-52 total is dominated by
  the six new probe Cases (~480 lines) and documentation.

## 2. Two-build deviation (recorded accurately)

- The WOLF-AGGRO-1 card allowed AT MOST ONE canonical build.
- TWO builds were used (both exit 0).
- Build 2 contained only probe-fixture corrections for probes 101/107 (no
  game-code change); build 1 had already proven all game code green
  (probes 135-140 all PASS on build 1).
- Therefore the pass does NOT have a contract-green gate, regardless of the
  final targeted PASS results. The targeted PASS results are reported evidence,
  not a contract-green gate.

## 3. Final binary MD5

Obtained read-only from the existing final binary at the repo root
(schleswig, timestamped at the build-2 completion):

    6603e90931d0bf94153e176b9528634c  schleswig

This matches the hash reported in the WOLF-AGGRO-1 card and report. Not
UNVERIFIED; no build was performed to obtain it.

## 4. Replay commands and execution counts (from existing logs)

Exact command form used for every suite (script /tmp/wolfaggro1/replaygate.sh,
one loop iteration per suite, strictly sequential):

    cd /home/andre/Dokument/Projekt/schleswig
    python3 tools/run_isolated.py --backend x11 --display 177 \
      --workdir /tmp/wolfaggro1/wd4 \
      --log /tmp/wolfaggro1/replay-<suite>-runner.log -- \
      python3 tools/<suite>.py /tmp/wolfaggro1/wd4/schleswig

Execution counts (each runner log contains exactly ONE ISO-RUN line = one game
process per suite):
- replay_test: executed ONCE -> "REPLAY TEST OK".
- combat_replay_test: executed ONCE -> "COMBAT REPLAY TEST OK ... x2 scenarios"
  (the suite's own two internal scenarios, one execution).
- ammo_replay_test: executed ONCE -> "AMMO REPLAY TEST OK x2". Clarification
  from tools/ammo_replay_test.py source: RUNS = 2 (line 89) and the header
  states "Every scenario runs TWICE (deterministic) — both runs must be green"
  (line 29); the verdict prints "OK x%d" % RUNS (line 255). So "x2" means TWO
  INTERNAL deterministic runs of the suite's scenarios inside ONE execution of
  the suite script — the suite was NOT executed twice.
- reload_replay_test: executed ONCE -> "RELOAD REPLAY TEST OK".
- pickup_zorder_replay: executed ONCE -> screenshot saved, rc=0.

AMMO RUN STATUS: NOT ACCEPTED AS AUTHORIZED EVIDENCE. The standing ammo hold
(AMMO-FULLBC-1) required a separate explicit captain order before any ammo
investigation; the WOLF-AGGRO-1 prompt listed "the five standard replay suites
defined in AGENTS.md" while also saying "Exclude separate EXIT and ammo
investigations" — ambiguous about whether ammo_replay_test (a standard suite
that is also an ammo test) was covered. It was run once as part of the five
standard suites; it is recorded here for completeness but is NOT accepted as
authorized evidence and was not rerun in this correction pass.

## 5. Phase 170 identification

Identified from source and AGENTS.md. There is NO Case 170 in Schleswig.bas.
AGENTS.md (0.4.0 selftest note) documents the convention: "The phase filter
skips the highest listed phase; list one extra (for example 170) after the ones
you want." The filter scan (SelftestDrive) advances testPhase through
unselected phases and terminates via PhaseAnyAbove% / the phase-12 terminal
marker; a listed number above the highest real phase acts as the terminal
sentinel so the scan does not stop early. Phase 133's own comment uses the same
form (`--phases 133,170`). Phase 170 was included in the targeted filter lists
ONLY as this documented sentinel — it runs no test body and asserts nothing.
It is not a probe and provides no evidence.

## 6. Statuses preserved without reinterpretation

- Full selftest stopped at known-red 15e@97 (275 PASS before it, byte-identical
  ceil=0xFF17120E); phases 98+ were NOT reached in that run.
- The full-gate debt remains OPEN (no ordered full run has reached phases 98+).
- Real-play crossbow kill / victim-scream pack-alert evidence remains
  MANUAL/PENDING.
- The targeted probe PASS results remain reported evidence from the pass, not
  independent verification by Vibe in this correction pass (nothing was
  executed here).

## 7. Verdict (also added to docs/cards/WOLF-AGGRO-1.md as a correction addendum)

"Targeted functional evidence is strong, but the pass is RED against its gate
contract and is not yet an approved baseline for the next feature pass."

Reasons: (a) the one-build contract was exceeded (two builds), so the gate
contract was not met regardless of results; (b) the ammo replay run is not
accepted as authorized evidence (standing ammo hold); (c) the full-gate debt
and the MANUAL/PENDING real-play items remain open.

## 8. Manual captain test steps (for the existing final binary, MD5
## 6603e90931d0bf94153e176b9528634c — do not rebuild)

Manual play is the normal manual path (the isolation guard only affects
automated modes). Run from the repo root on your own desktop:

    cd <repo root>
    ./schleswig campaign          # forest01, level 1 of 27

If any automated capture/verification is wanted afterwards, it MUST go through
the approved runner (AGENTS.md, TEST-ISOLATION-1 mandatory rule), e.g.:

    python3 tools/run_isolated.py --backend x11 --workdir <disposable-copy> -- ./schleswig selftest
    python3 tools/run_isolated.py --backend x11 --workdir <disposable-copy> -- ./schleswig campaign

(--backend wayland is always refused; use a disposable save-free copy outside
the repo; never run automated modes directly.)

Test steps (no blind long-range aiming automation required — all are hands-on):

1. Crossbow kill near a pack — victim scream wake:
   - Start the campaign, pick up the crossbow at forest01 (29,56) and bolts at
     (33,56), select it with key 6.
   - Approach a wolf pack but stay MORE than 6 cells away from every wolf
     (outside sight range) with a clear line of sight, and shoot one wolf.
   - Expected: the bolt itself is silent; on the lethal hit the victim emits
     its death/aggro scream, and calm wolves within 10 cells of the victim wake
     after the 0.3-0.5 s forest reaction delay and converge on the VICTIM's
     cell (the scream origin), not on your live position. Watch for red aggro
     eyes appearing on previously calm packmates.
2. 11-cell control (sight must not independently cause aggro):
   - In the same situation, note a second calm wolf roughly 11 cells from the
     victim (outside the 10-cell scream radius) and more than 6 cells from you.
   - Expected: it stays calm (dark eyes, patrol) — the scream does not reach
     it and your distance keeps sight from aggroing it. If it wakes, the radius
     or sight gating is wrong.
3. Post-aggro search (no permanent stack):
   - Let a wolf (or the pack) aggro you, then break line of sight (round a
     corner or run away) so they lose you.
   - Expected: the wolves run to your last-known position, arrive, and then
     keep moving LOCALLY around that point (searching, direction changes every
     ~1.5 s within ~2-3 cells) instead of freezing on the spot; packmates do
     not stack on identical coordinates (they settle ~0.5 cells apart) and do
     not damage each other.
4. Re-acquisition:
   - While they search, reappear within 6 cells with line of sight.
   - Expected: sight refreshes their last-known position, the search ends and
     the chase resumes immediately (they close on you again).

Record observations against these expectations; deviations go to the captain
as feel/balance notes, not as agent fixes.

## GATE

DOCUMENTATION/EVIDENCE CORRECTION only. No build, no game execution. Every
item above is resolved from existing evidence or explicitly marked; nothing is
UNVERIFIED except where stated (none — binary MD5, replay counts, ammo RUNS=2
and phase 170 were all resolved from existing binary/logs/source).

## COMMIT

One selective local documentation commit: docs/cards/WOLF-AGGRO-1.md,
docs/cards/WOLF-AGGRO-1-CORRECT-1.md, AGENTS.md (Working-on line only).
Never push.
