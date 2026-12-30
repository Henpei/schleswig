PASS DEV MENU LOADOUT — appropriate weapons on dev-menu jumps

IDENTITY: parent commit = actual HEAD at start (expected 43d68b6 "DEV MENU").
Baseline: last fully green suite = 298 PASS at 68f6b5b; the suite on HEAD
aborts at 15f with known pre-existing failures — honest baseline arithmetic
in the report. strBuild$ = latest commit shortform (bump it). English
comments, English commit message.

STEP 0 — riders:
1. WORKTREE: verify clean tree at HEAD. If dirty: STOP and report.
2. Known pre-existing red, NOT yours: 15f (full-suite abort, parked for
   PERF-1), 10/15e intermittent, 15h, 97, 55-57, phase 13 (hangs when run
   alone, pre-existing chain dependency); flake watch 14c/15a/16d, 8l/8g.
   A fully green full suite is IMPOSSIBLE on this HEAD.
3. Keep schleswig.sav out of the repo root during test runs.
4. Save this card as docs/cards/DEV-MENU-LOADOUT.md and include it in the
   commit. Update the AGENTS.md "Working on:" row (it still says MAPS V2).

BACKGROUND (captain's ruling, 2026-12-30): the dev menu (43d68b6) works,
but jumps give a fresh start — axe + starting ammo only. His original
request was: jump to any map WITH APPROPRIATE WEAPONS for testing. Late
acts are untestable with an axe. This card closes that gap.

TARGET (what, not how — you propose the details, the captain judges):
- A jump through the dev menu must grant a loadout APPROPRIATE for the
  target map/act, so the map can be tested meaningfully. You decide what
  "appropriate" means per act, using the weapon register, the acts in
  levels.lst and the maps' own pickup placement as input. State your
  per-act loadout table in the report so the captain can judge it.
- The loadout is a DEV tool only: normal campaign start, CONTINUE and
  campaign progression must be untouched. No weapon balance changes, no
  map changes, no save-format changes.
- Reload map must not leave the captain weaponless mid-test: after a
  reload he keeps (or re-receives) a workable loadout. Your choice how.
- If the shared routine OpenCampaignLevel makes --level N grant the
  loadout too, that is acceptable (it is a documented dev tool) —
  document whichever behavior you choose in BUILD-AND-RUN.md and AGENTS.md.
- Existing dev-menu behavior stays: F9 open/close, level list by act,
  reload, back, close.

PROBES / EVIDENCE:
- Extend selftest 132 with loadout assertions for the maps you test
  (owned weapons + ammo after a jump).
- Smoke-test at least three jumps across acts (e.g. forest01, sewers01,
  tower01) and write one evidence dump: docs/dumps/DEV-MENU-LOADOUT_*.bmp.

GATE — SMOKE (standing batch rule for small cards): canonical build
exit 0 + validator OK + the jumps above + extended phase 132 + captain's
eye test. No full suite (it cannot go green on this HEAD). One commit.

SCOPE RULE: fix only what this card requires. Everything you change MUST
be tested (build + smoke at minimum). Other bugs: FINDINGS in the report,
do not fix.

TOKEN BUDGET: Be deliberate, plan before acting, prefer one well-reasoned
attempt over retry loops. Do not brute-force builds or tests. If blocked:
stop, document the blocker, report. Slow and correct beats fast and
wasteful.

WORK CONTRACT: no mid-pass messages. Problems the card does not cover:
DEVIATIONS in the report, no improvised fixes.

STATUS RULE: status questions answer with status FIRST (exact command,
process state, last output line), THEN continue.

AMBIGUITY RULE: if ANYTHING is ambiguous, ask BEFORE starting.

REPORT: your per-act loadout table, phases run with PASS/FAIL, gate +
reason, dump list, deviations, findings, commit hash, pushed: yes/no.
ONE commit + push. Stop after the report. End with the feel-test
checklist for the captain (AGENTS.md "SEN KLAR" convention): F9 jump to
forest01, sewers01 and tower01 — check the weapons you get on each.
