# FEEL-GRAPHICS-2

Status: WIP / RED (see RESULTS). Card verbatim:

```text
PASS FEEL-GRAPHICS-2: COMPLETE GRAPHICS AND ACCEPTANCE PROBES

AGENT / TYPE: CLAUDE - GRAFIK
THINKING: medium
MODE: IMPLEMENTATION AND VERIFICATION
REPORTED GRAPHICS BASELINE: 0a52869f7bd3355a0b095ba9b2367d517e91605b
CARD FILE: docs/cards/FEEL-GRAPHICS-2.md

IDENTITY

Verify the actual local branch, HEAD, parent, git status and diff before
changing anything. The reported graphics baseline above is a reference, not
an assumed current HEAD. A later local Vibe pass may exist.

Expected branch: main. Record the actual starting HEAD and use its short hash
for strBuild$ after implementation.

If another coding-agent pass is still active or its required report has not
been delivered, STOP and report STATUS BLOCKED. Do not start a parallel pass.

If tracked modifications exist at startup, preserve them and STOP for a
captain scope decision. Do not overwrite, reset, rebase, stash, clean, revert
or commit unrelated work.

Expected protected untracked files:
- docs/cards/AMMO-FULLBC-1.md
- end
- fel.png
- schleswig.sav

Preserve every dirty and untracked file. Record their MD5 values before work
and verify them again before committing. Never stage saves, binaries, logs or
scratch files. Never use git add -A.

Read AGENTS.md, the active log only if unambiguously identified, and these
cards where present:
- docs/cards/FEEL-GRAPHICS-1.md
- docs/cards/WALK-1-CORRECT-1.md
- docs/cards/WOLF-AGGRO-1.md
- docs/cards/WOLF-AGGRO-1-CORRECT-1.md
- docs/cards/EYE-SIZE-2.md
- any later local correction card actually present

Stop if these sources conflict. Do not invent an active log or trust copied
HEAD values.

STEP 0 - RIDERS

Preserve all WALK-1-CORRECT-1 behavior:
- walkBoost 1.3 and the existing strafe ratio
- stamSprintMult 1.1538462 and absolute sprint of approximately 1.404 cells/s
- current stamina and dodge compensation
- phase 134 and its chain integration

Preserve WOLF-AGGRO gameplay and its historical RED/manual-pending status.
Do not claim captain approval.

The following remain parked and must not be fixed in this pass:
- stale tools/replay_test.py sprint assertion
- pre-existing phase 116 render hook
- footstep cadence
- full-gate and replay debt
- ammo, EXIT and known-red tracks

Wayland remains disabled. Use only tools/run_isolated.py with private
X11/Xvfb and a save-free temporary workdir. No inherited captain display, raw
nohup, nested compositor or broad pkill.

Phase 133 is filter-only and sentinel 170 has no test body or asserts. Both
count as ZERO evidence, even when included in a filter string.

TOKEN BUDGET: Plan statically before building. Make one deliberate correction
set, not a sequence of speculative edits. Do not brute-force builds, filters
or tests.

TARGET TABLE

1. Audit before editing:

Inspect the actual current source, diff and existing evidence. Determine which
FEEL-GRAPHICS-1 changes are present and whether a later Vibe pass changed them.
Do not redo correct work and do not attribute later changes to the wrong agent.

2. Calm wolf iris:

Target: a slightly dimmer, wolf-only calm iris that remains readable against
the fur.

The reported implementation used wolf-only spEyeCalmWolf& RGB(143,137,115),
versus shared spEyeCalm& RGB(170,164,140). Verify these values against the
actual source; treat them as references, not automatic instructions to change
correct code.

Preserve:
- dark pupil
- eye positions and count
- current wolf eye size
- aggro red RGB(255,60,60)
- aggro color and state logic
- shared iris color for every other creature

If the actual implementation is missing, too bright, too dark, unreadable or
applied globally, correct it. Document exact old and new values.

3. Rat eyes:

Target: modestly smaller than the pre-FEEL-GRAPHICS rat eyes while remaining
readable at near, middle and far distances and at small desktop heights.

The reported implementation changed the ET_RAT branch of EnemyEyePx% from
aggro 3/calm 2 texels to aggro 2/calm 1 texels, retaining a 3 px aggro floor
and a 2 px calm floor. Verify the actual code and measurements.

Preserve:
- eye positions and count
- aggro color and state logic
- readability and screen-size floors
- wolf eye size
- forest-patrol eyes

Correct any confirmed regression, invisible-eye result or broken floor. Do not
make an arbitrary further reduction if the current result already meets the
target.

4. Wolf corpse:

Target: a collapsed dead-wolf silhouette that reads as a dead wolf, not a
wrung-out rag.

Inspect the actual DrawWolfCorpse implementation and normal-play evidence.
Correct confirmed silhouette, orientation, framing or rendering defects.

Preserve:
- living wolf sprite
- corpse footprint and orientation
- existing buffer size and rendering destination
- corpse gameplay behavior and lifetime
- blood pool behavior and appearance, byte-identical unless a minimal
  alignment correction is strictly required and explicitly reported
- frame 2 mid-fall and frame 3 down behavior where currently implemented

Do not import external assets or redesign unrelated creatures.

5. Controls and unchanged systems:

Forest-patrol eyes, maps, UI, weapons, lighting, AI, movement, collision,
timing, audio, saves and runner infrastructure remain unchanged.

6. Directly related acceptance-probe repair:

You are authorized to repair only the visual probes required to validate the
three targets above.

If phase 141 still accumulates c141bad$ without checking it at the
scene-to-corpse transition, add explicit enforcement:
- nonzero c141bad$ must produce a detailed FAIL
- the failure must propagate to terminal SELFTEST FAIL or the runner's
  recognized failure result
- a test-only negative control must prove that the check can fail
- after fixture reset, the real transition must PASS with c141bad$ zero

If a later Vibe commit already fixed this, verify and preserve that fix. Do
not duplicate it. Do not redesign general test infrastructure.

GRAMMAR

This is a bounded graphics completion pass with directly related acceptance
probe repair. It is not a general logic, engine or test-harness rewrite.

Use the existing living wolf and current eye rendering as visual references.
Implement only confirmed missing or incorrect behavior. If a target already
passes static and visual inspection, leave it unchanged and record that fact.

If shared rendering architecture, gameplay code or unrelated systems must
change, STOP before building and report the scope conflict.

REFERENCES

- Actual current source and diff.
- docs/cards/FEEL-GRAPHICS-1.md and its existing evidence dumps.
- Current living wolf source and dumps as corpse anatomy reference.
- docs/cards/EYE-SIZE-2.md for eye-size history.
- GRAPHICS-BRIEF.md for palette and procedural-rendering rules.
- Actual later correction cards and logs if present.

PROBES AND EVIDENCE

Record the actual phase inventory before choosing a probe number. Use the
lowest genuinely unused real phase for any new check. Never use phase 133 or
sentinel 170 as evidence.

Required acceptance evidence:
- Validator PASS for all 27 maps.
- Directly related eye, corpse and movement probes PASS.
- Phase 26 sprint/stamina and phase 134 movement checks remain PASS where
  applicable.
- Calm and aggro wolf views at near, middle and far distances.
- Rat views at near, middle and far distances, including a small-desktop
  floor check.
- Wolf corpse close-up and normal-gameplay-distance views with blood pool.
- Forest-patrol control showing unchanged eyes.
- Negative-control evidence for any repaired c141bad$ enforcement, followed
  by positive real-transition evidence.
- At least one wolf/corpse and one rat view through the real normal-play
  rendering path, not only the selftest buffer.

Save captain-review dumps under docs/dumps/ with clear FEEL-GRAPHICS-2 names.
Include only intended evidence files in the commit. Keep logs and scratch
captures outside the repository.

GATE

Gate: TARGETED GRAPHICS AND PROBE SMOKE.

Plan all corrections statically before building. Use at most one canonical
build:

env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x

Use at most two isolated runner invocations after the build: one targeted
selftest invocation and one normal-play capture invocation. An internal
negative control inside the targeted phase is preferred.

Derive filter compositions from AGENTS.md and actual fixture dependencies.
Phase 27 can depend on phase 26 state. Corpse probes can depend on corpN reset
state and earlier kill probes. Do not blindly recombine filters or retry until
green.

Do not run full selftest, replay suites, ammo tests, EXIT tests or known-red
phases. If a required check fails after the build, preserve the evidence,
stop testing and report WIP/red honestly. Do not start a build/test loop.

Set an adequate build timeout. If an external timeout interrupts the build,
report it and do not silently retry.

DONE CRITERIA

Done requires:
- All three graphics targets implemented or verified already correct.
- No confirmed graphics regression left unreported.
- Directly related probes enforce their checks and pass on real fixtures.
- Negative-control evidence exists for any repaired enforcement hole.
- Validator and targeted gate evidence are complete within the build/run
  budget.
- Normal-play evidence is available for captain review.
- Protected files and save are unchanged.
- Exactly one selective local commit contains this pass's work, even if the
  result is WIP/red.

MANUAL FOLLOW-UP

Include exact manual captain steps in docs/cards/FEEL-GRAPHICS-2.md for:
- calm wolf iris brightness and readability
- unchanged aggro-wolf red eyes
- rat-eye size, readability and floors
- wolf corpse silhouette, framing and blood pool
- unchanged forest-patrol eyes
- unchanged walking, sprinting, stamina and dodge feel

Do not claim final visual or feel approval. André retains that decision.

WORK CONTRACT

You will receive NO mid-pass messages. Work from this card only until the
report is done. Record uncovered problems under DEVIATIONS without fixing them.

When asked for status, answer with status first: exact command, process state
and last output line. Then continue.

If anything material is ambiguous, ask before starting. Never improvise.

COMMIT

Update only:
- strBuild$ to the actual starting HEAD short hash
- directly related graphics and acceptance-probe code in Schleswig.bas
- AGENTS.md Working on: FEEL-GRAPHICS-2 and directly related notes
- docs/cards/FEEL-GRAPHICS-2.md with this card, actual values and results
- intended FEEL-GRAPHICS-2 evidence dumps

Make exactly one selective local commit containing this pass's files, even if
the result is WIP/red or incomplete. Mark it honestly. Review the cached diff
before committing.

If the identity or scope stop occurs before any work, do not commit; report
the stop instead.

Never push.

REPORT

Report:
- Actual branch, starting HEAD, ending HEAD and parent.
- Git status and diff before/after.
- Whether any later Vibe work was present and how it was preserved.
- Exact old/new calm-wolf iris values.
- Exact old/new rat-eye texel counts, floors and measured screen sizes.
- Corpse changes and preserved footprint, blood pool and rendering behavior.
- Confirmation that patrol eyes, living wolf and WALK behavior are unchanged.
- Phase 141/c141bad$ status and negative/positive enforcement evidence.
- Exact staged files and diff stat.
- Build command, timeout, exit code, invocation count and full binary MD5.
- Validator result and every runner filter composition with dependency reason.
- Targeted PASS/FAIL counts, excluding phases 133 and 170 from evidence.
- Repo-relative captain-review dump paths.
- Protected-file and save MD5 before/after.
- Process cleanup.
- Every deviation, interruption or rerun, with reasons.
- Unresolved findings without attempted fixes.
- Manual captain follow-up location.
- Full commit hash and message.
- Pushed: NO.

Stop after the report.
```

# RESULTS - STATUS: WIP / RED (incomplete)

Two done criteria are NOT met:

1. **Wolf corpse, target 4: not reached on screen.** The buffer pose is repainted and reads as a
   dead wolf there, but the corpse projection draws every corpse at 35 % of its height
   (`kch = RH / kcdist * 0.9 * etScale!(kct) * 0.35`, since 0.3.0-c, all species). In the game the
   new pose is a strip about 420 x 41 px at 2 cells, where the buffer proportions would give about
   117 px height. Better than before (ear, head, dark back and paw can be told apart close up), but
   still flat. This scaling is the main cause of the "rag" look. I found it only in the rendered
   sheet, after the one build: my offline preview scaled the buffer without the factor.
2. **Normal-play evidence: missing.** The capture invocation ran (rc 0, the wolf was killed, the
   player backed off, the rat attacked), but ffmpeg x11grab recorded only the mouse cursor on black.
   The game's own last snapshot (every 120 frames, overwritten) shows neither corpse nor rat. The
   two-invocation budget was spent, so it was not repeated.

## Audit (step 1)

- Branch main, starting HEAD 0a52869f7bd3355a0b095ba9b2367d517e91605b, parent
  c3b8a86872e2185e223d3df669e2d35c59efe98d. No later Vibe commit, no tracked modifications at start.
  The Vibe process was open but idle (no child processes, no repo writes).
- All FEEL-GRAPHICS-1 changes (Mistral Vibe) were present as reported. No active log could be
  identified; none was used.

## Targets

| Target | Result |
|---|---|
| Calm wolf iris | Verified, unchanged. Shared 170,164,140 (old) -> wolf-only 143,137,115 (FEEL-GRAPHICS-1). Wolf-iris px 64/16/8 at 3/6/10 cells, shared-iris px 0. Aggro red 255,60,60: 200/50/18 px. |
| Rat eyes | Verified, unchanged. Texels aggro 3 -> 2, calm 2 -> 1 (FEEL-GRAPHICS-1). Measured at 1080: aggro 7/4/3 px (old 10/5/3), calm 4/2/2 px (old 7/4/2). |
| Wolf corpse | Repainted (DrawWolfCorpse); on-screen target NOT met, see above. |
| Patrol eyes | Unchanged: the new sheet is pixel-identical to the FEEL-GRAPHICS-1 sheet. The rat sheet too. |
| Living wolf | Source unchanged. Its sheet differs from FEEL-GRAPHICS-1 only in which walk frame was caught. |
| Walk, sprint, stamina, dodge | Source unchanged; phase 134 12/12, phase 26 6e-d PASS. |

Rat floors by desktop height, aggro/calm px at 3, 6, 10 cells: 600: 4/2 2/2 2/2; 720: 5/2 3/2 2/2;
768: 5/3 3/2 2/2; 900: 6/3 3/2 2/2; 1080: 7/4 4/2 3/2; 1440: 10/5 5/2 3/2. These are calculated with
EnemyEyePx%, not rendered at those heights. The 3 px aggro floor gives way to 2 px where the
70 %-of-spacing cap is tighter (600 from 6 cells; 720-900 at 10 cells). The old formula gives the
same 2 px there, so this is EYE-SIZE-2 behaviour, not a regression; it keeps the two eyes apart.

Corpse buffer: same 96x64 buffer, ground row 63, nose toward +x, columns 2-88 as before, destination,
lifetime and projection untouched. Blood pool: caller line untouched, exactly 180 px (45 x 4) of
spBlood&. Top row 45 -> 40 down, 35 -> 30 mid-fall. New: light belly, upright ears, open jaw with a
muted tongue (150,74,70), stiff light near legs, darker far legs.

## Probe repair (phase 141)

- New label C141Gate is the only check of c141bad$, called at the scene-to-corpse transition. Nonzero
  logs `FAIL 24a-feel-graphics <details>` and `SELFTEST FAIL`, then STExit. A run with a scene count
  other than 18 also fails.
- Negative control: the first scene is rendered AGGRO while the assertions expect calm. Log:
  `NEG-CONTROL (expected) FAIL 24a-feel-graphics calm-red:wolf wolf-iris-size:wolf`,
  `NEG-CONTROL (expected) SELFTEST FAIL`, `PASS 24a-negative-control`. Limit: the control holds back
  the final STExit so the run can go on; that one line was not itself executed.
- Positive: after the reset, 18 views, `PASS 24a-feel-graphics`, c141bad$ empty.
- Corpse section: 9 checks (was 7), corpses at 2 and 5 cells (was 3 and 7). They check the buffer and
  blood on screen, NOT the on-screen proportions - which is why 24b passes although the target is missed.
- No new phase: inventory ends at 141, and the checks belong to 141.

## Gate

- Build, 1 invocation, exit 0, 14 min 15 s, in the background without a timeout:
  `env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x`.
  Binary MD5 041ee9f3bcf8fdbbaa604b5a49bf90b7.
- Validator: VALIDATOR OK, 27 maps.
- Invocation 1, private X11: `selftest --phases 26,27,87,99,101,102,103,104,105,133,134,141,170`
  -> SELFTEST OK. 27 needs 26 (prZ); 87 calls StartRun, which clears the corpses 26 leaves, so 104
  starts clean; 102-103 use the map 101 writes; 133 and 170 are not evidence.
  PASS/FAIL without 133 and 170: 26 PASS / 0 FAIL.
- Invocation 2, private X11: `replay maps/forest01.map` (a 24x44 test map in the scratch copy): ran,
  no usable picture.
- Not run: full selftest, replay suites, ammo, EXIT, known-red phases. That debt remains.

## Evidence

- docs/dumps/FEEL-GRAPHICS-2_wolf.png, _rat.png, _forest-patrol.png: 3/6/10 cells, calm above aggro.
- docs/dumps/FEEL-GRAPHICS-2_corpse.png: 2 and 5 cells. This shows the flattening.
- All four come from the selftest buffer, not from normal play.

## Deviations

- The two unmet criteria above.
- The captain's interruption came during the build; the build was not affected or restarted. The
  rejected command contained an `rm -f` in the scratch folder; the folders were made without deleting.
- The runner logs still show ALSA open attempts (known open item).

## Proposed next step (needs a captain order: one build, two runs)

Keep the projection and repaint the wolf corpse over the full 64 buffer rows, so that the 0.35 scaling
gives natural proportions. Only DrawWolfCorpse and the phase 141 top-row limits change; other species,
footprint and blood stay. Changing the 0.35 itself would alter the footprint, and for all species
unless made wolf-only. Capture normal play by copying /tmp/schleswig_replay.bmp during the run, not
with x11grab.

## Manual captain steps

1. Calm iris: CAMPAIGN, forest01, look at a calm wolf from more than 6 cells. Dimmer than before,
   still visible against the fur?
2. Let it detect you: eyes the same solid red as before.
3. sewers01: rat eyes at near, middle and far distance, calm and red. Smaller but visible? If you
   can, also at a 720 or 768 desktop height.
4. Kill a wolf with the axe, back off 2 and 5 cells. Expect a flat body (known, see above). Judge
   the head, ears, legs, framing and blood pool.
5. Forest patrol (forest02): eyes unchanged.
6. Walk, sprint until stamina is empty, recover, dodge: same feel as before.

Final visual and feel approval rests with Andre. WOLF-AGGRO-1 keeps its RED / manual-pending status.

## Protected files, MD5 identical before and after

schleswig.sav 6c650d6c72e30894007c4942b2c85d9b; end 4a46a8303c68ba0e2a73df6444c1b02f;
fel.png 484cfb83de222ac560e409b1a6ee061c; docs/cards/AMMO-FULLBC-1.md c858e382b387f6f77f31355d49089907.
Process cleanup: no game, runner or ffmpeg process left. Xvfb :99 was there before and was not touched.
