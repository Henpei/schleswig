# NORMAL-PLAY-1 — card (verbatim prompt) + results

Results are appended at the end of this file (see "RESULTS" section).

```text
PASS NORMAL-PLAY-1: RESTORE NORMAL CAMPAIGN INPUT AND ENEMY BODY PRESENTATION

AGENT / TYPE: VIBE CLI - LOGIK
THINKING: high
EXPECTED PARENT: 8f018c07356a06356131c9d7789ff7feddc05d1b
CARD FILE: docs/cards/NORMAL-PLAY-1.md

IDENTITY

Verify the actual local branch, HEAD, parent and git status before changing
anything. Expected branch: main. Expected HEAD: the full hash above.

If the actual state differs, STOP and report. Do not fetch, reset, rebase,
stash, clean or revert.

Record the actual selftest phase inventory. Do not trust copied phase totals.
After implementation, set strBuild$ to the actual parent short hash: 8f018c0.
All new comments, documentation and commit messages must be English.

STEP 0 - SOURCES AND RIDERS

Read:
- AGENTS.md
- docs/cards/EYE-SIZE-2.md
- docs/GRAPHICS-BRIEF.md
- this card
- any active Schleswig log only if repo documentation unambiguously identifies it

The previous pass could not identify a clear active log. That is a known
documentation deviation, not a reason to invent one or stop by itself.
Use AGENTS.md, the EYE-SIZE-2 card and this card as the explicit sources.
Stop if those sources conflict.

Preserve all existing dirty and untracked files. These four protected files
must remain untouched and untracked:
- docs/cards/AMMO-FULLBC-1.md
- end
- fel.png
- schleswig.sav

Record their MD5 values and the save MD5 before starting.

Never stage saves, binaries, logs or scratch files. Never use git add -A.

Standing riders:
- Wayland remains disabled. Use only the approved private X11/Xvfb runner.
- Do not resume AMMO-FULLBC-1 or any ammo investigation.
- Do not rerun known-red 15e@97, 8g@52 or 15h pin 105143926.
- The ordered full-gate debt remains open.
- Normal-desktop EXIT acceptance is separate. Do not run EXIT tests.
- Miniaudio/ALSA isolation is separate hardening. Do not change audio or
  tools/run_isolated.py unless the confirmed root cause is inside that file.
- Preserve EYE-SIZE-2 eye sizes, positions, counts, colors and aggro logic.

TARGET TABLE

1. Normal campaign level start:
   No "Illegal function call". Existing controls, including left and right
   Shift, must work without changing any key binding.

2. PhysKeyDown%:
   Statically trace its declaration, every call site and every key-code
   constant. Confirm the actual failure mechanism before editing.
   Apply the smallest type/range correction that covers all existing key codes.
   The reported 16-bit Shift-code explanation is a hypothesis, not a fact.

3. Enemy bodies:
   Existing enemy body sprites must be visible in the real normal campaign
   presentation path, with correct position, depth and occlusion.
   Eyes without bodies is a failure.

4. Corpses:
   Existing corpse sprites must be visible and remain visible through the
   same normal presentation path. Do not add corpse mechanics or new artwork.

5. Eyes:
   Preserve EYE-SIZE-2 exactly: aggro 3 sprite pixels with at least 3 screen
   pixels; calm 2 sprite pixels with at least 2 screen pixels and the approved
   dim bone-colored iris. Preserve positions, count and aggro color logic.
   Danish eye strips outside forest remain unchanged.

6. Out of scope:
   Maps, AI, aggro radii, timing, movement, collision, weapons, balance,
   saves, audio, EXIT behavior, lighting and visual redesign.

GRAMMAR

The real normal campaign drawing path is authoritative.
Selftest uses another drawing path and cannot prove this fix.
Replay evidence is secondary and useful only when it exercises the same
presentation path as normal play.

Restore presentation of the existing sprites. Do not redraw creatures,
invent replacement artwork or change gameplay to make the symptom disappear.

REFERENCES

Use the current local source and these read-only historical references:
- commit 1a5d7d8 for the reported input regression
- commit 65f6cd3 for the reported body-presentation regression
- docs/cards/EYE-SIZE-2.md
- the five EYE-SIZE-2 dumps in docs/dumps/

Inspect historical commits with read-only git show/diff commands.
Do not check out, revert or restore old versions.

PROBES AND ACCEPTANCE EVIDENCE

Required:
- Canonical build exit 0.
- Validator PASS for all 27 maps.
- Probes 27, 99 and 105 PASS, proving the eye contract did not regress.
- Phase 133 PASS on demand and refreshed EYE-SIZE-2 dumps if the presentation
  fix changes them. This is regression evidence, not proof of the normal-path fix.
- One real normal campaign run from the menu into forest01 on private X11:
  no fatal input error, working Shift input, visible live enemy body plus eyes,
  and visible corpse body after a kill.
- One targeted replay or normal-render probe that previously showed missing
  bodies now shows the existing body and corpse sprites.

Use the runner's documented campaign/input/dump facilities. If a scenario
cannot be driven without bypassing the normal presentation path, mark that
evidence MANUAL/PENDING instead of claiming it passed.

GATE

Gate: TARGETED NORMAL-PLAY SMOKE.

Reason: the intended diff is limited to key-code range handling and final
sprite-buffer presentation, with no simulation, timing, AI, collision or
render-inner-loop redesign.

Plan statically before building. Use at most one canonical build:

env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x

If static analysis shows that a broader render-inner-loop change is required,
STOP before building and report that the scope/gate needs a captain decision.
Do not silently expand the pass.

Do not run the full selftest, full replay suites, EXIT tests, ammo tests or
known-red phases. No build/test retry loops. If a required check fails, stop,
preserve the work and report WIP/red honestly.

ISOLATION

All game execution and dump capture must go through tools/run_isolated.py
using its documented private X11/Xvfb interface.

Never use the captain's inherited DISPLAY, WAYLAND_DISPLAY or
XDG_RUNTIME_DIR. Do not enable Wayland or any verification bypass.

No raw nohup launches, nested active-session compositors, real captain-display
negative controls or broad pkill commands. Clean up only pass-owned processes
by exact PID and report the cleanup.

WORK CONTRACT

You will receive no mid-pass messages. Work from this card only.
Fix only the two ordered blockers. Document every other finding under
DEVIATIONS without fixing it.

STATUS RULE: answer status questions with exact command, process state and
last output line first, then continue.

COMMIT

Update:
- strBuild$
- AGENTS.md Working on: NORMAL-PLAY-1
- docs/cards/NORMAL-PLAY-1.md with this card and final results
- only those probes, dumps or documents directly required by the fix

Make exactly one selective local commit containing only this pass's files,
even if the result is WIP/red or incomplete. Mark it honestly.
Review the cached diff before committing.

Never push.

REPORT

Report:
- branch, HEAD before/after and parent
- git status before/after
- confirmed root cause for each bug, with code references
- exact staged files and diff stat
- build command, exit code and binary MD5
- validator and targeted PASS/FAIL counts
- normal campaign evidence and exact scenario method
- dump paths
- protected-file and save MD5 before/after
- process cleanup
- deviations and unresolved findings
- full commit hash and message
- pushed: NO

Stop after the report.
```

---

# RESULTS — NORMAL-PLAY-1 (appended by the executing pass)

Status: COMPLETE — both ordered blockers fixed, TARGETED NORMAL-PLAY SMOKE gate green.
Agent: Vibe CLI. Parent 8f018c07356a06356131c9d7789ff7feddc05d1b (EYE-SIZE-2), branch main.
One canonical build, one selective local commit. Not pushed.

## STEP 0 verification (actual, not copied)

- branch main, HEAD 8f018c07356a06356131c9d7789ff7feddc05d1b, HEAD^ 7897973ff75151fa2c440a5dd11af2d268140e2d — matched the card exactly.
- git status: clean tracked tree; untracked exactly the four protected files.
- Protected MD5 before = after: AMMO-FULLBC-1.md c858e382b387f6f77f31355d49089907,
  end 4a46a8303c68ba0e2a73df6444c1b02f, fel.png 484cfb83de222ac560e409b1a6ee061c,
  schleswig.sav 6c650d6c72e30894007c4942b2c85d9b.
- Selftest phase inventory (grep testPhase, actual source): phases 1..134 present
  (135 distinct values incl. the 0 reset) — newer than the "132" quoted in older cards.
- Sources read: AGENTS.md, docs/cards/EYE-SIZE-2.md, docs/GRAPHICS-BRIEF.md, this card.
  No file unambiguously identifiable as "the active Schleswig log" exists (known
  deviation, same as the previous pass) — AGENTS.md + EYE-SIZE-2 + this card used.
  No conflicts between them.

## Root cause 1 — "Illegal function call" at normal game start (FIXED)

- PhysKeyDown% was declared `Function PhysKeyDown% (c%)` — a 16-bit signed INTEGER
  parameter. The sprint checks (source lines ~1920 and ~2058) call
  `PhysKeyDown%(100304) Or PhysKeyDown%(100303)` (VK+QBVK_LSHIFT/RSHIFT).
  100304/100303 overflow 16-bit signed: the code truncates to a negative value and
  `_KeyDown(negative)` raises "Illegal function call" on the first playing frame.
- Empirical baseline (parent binary bd488bd9…, `./schleswig campaign` on private
  X11): Qt dialog "Line: 5810 (in main module) — Illegal function call"; line 5810
  at HEAD is exactly `PhysKeyDown% = _KeyDown(c%)`
  (docs/dumps/NORMAL-PLAY-1_baseline_dialog.png).
- Why no test caught it: automated modes exit the function before the `_KeyDown`
  read (`If AutoMode% Then Exit Function`), so selftest/replay never execute the
  failing call. Present since 1a5d7d8 (TEST-ISOLATION-1 introduced the wrapper and
  routed the Shift checks through it) — confirmed by read-only git show.
- Fix (smallest type/range correction): parameter `c%` → `c&` (LONG) in the
  declaration and the `_KeyDown(c&)` call. All existing call-site codes
  (27, 32, 71, 82, 18432, 19200, 19712, 20480, 100303, 100304) fit LONG.
  KeyDown2% call sites were audited too — all pass codes ≤ 90 (Asc letters/32),
  so no change needed there. PhysMouseButton% (buttons 1-3) unaffected.
- No key binding changed; the input seal (automated modes never read physical
  input) is unchanged.

## Root cause 2 — enemy/corpse bodies invisible in normal play (FIXED)

- PERF-1-FIX/65f6cd3 added directRender: when selftest=0 and shakeT<=0 the world is
  drawn straight into display& and the buf&→display& copy is skipped. The four
  enemy/corpse sprite blits still named buf& as their _PutImage destination
  (source lines ~3626/3637 enemy fast+per-column, ~3754/3761 corpse fast+per-column),
  so on the normal path the bodies landed in a buffer that is never presented.
  Line-drawn billboards (eyes, pickups, balls, campfires) follow _Dest=display&
  and stayed visible — hence "floating eyes". BuildShadedSprite also ended with
  `_Dest buf&`, losing every later _Dest-relative draw of that frame on cache-miss
  frames. Present since 65f6cd3 — confirmed by read-only git show.
- Empirical baseline (parent binary, replay mode = same directRender path):
  docs/dumps/NORMAL-PLAY-1_ab_parent_eyes_only.png — world, HUD, pickups and
  viewmodel render, but the attacking musketeer appears as two floating eye dots
  with no body (HP 50, "-10 HP" messages active).
- Fix (smallest presentation correction): new module-level `worldDest&` set once
  per frame next to the directRender decision (display& on the direct path, buf&
  otherwise); the four sprite blits now target `worldDest&`; BuildShadedSprite
  restores `_Dest worldDest&` instead of `_Dest buf&`. In selftest and shake frames
  worldDest& = buf& — byte-identical behavior to before (proven by the passing
  probes below). No render-inner-loop change; no visual change on the buf& path.
- A/B proof, same scenario (replay default.map, strafe west, musketeer attacking,
  HP 50 both): parent = eyes only (ab_parent_eyes_only.png) vs fixed = full body
  hat/face/eyes/coat/strap/boots (ab_fixed_body.png, px≈25.3 both).

## Build / gate evidence

- Canonical build (exactly one):
  `env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x`
  → exit 0, `Output: .../schleswig`, BUILD_RC=0. Binary MD5 31478f63d58aa7d46ef5a17ff73851c7
  (parent binary was bd488bd9074892c52293dfda31f27c98). strBuild$ = "8f018c0"
  (visible in the menu capture bottom-right: "v0.2.0-beta 8f018c0").
- Validator: `python3 -B tools/genmaps/validate.py` → VALIDATOR OK (all 27 maps).
- Selftest filter 26,27,99,105,170 (through the runner, private X11):
  SELFTEST OK — 17 PASS / 0 FAIL, including 6f-a/6f-b/6f-c (phase 27 chain),
  15g-forest-sprite-shade (phase 99: "eye px in sprite rect = 200 = two dots of
  side 10") and 16e-wolf-eye-dots (phase 105: "exactly 98 px aggro red = two dots
  of side 7"). Eye contract (EYE-SIZE-2) intact.
- Phase 133 on demand (filter 133,170): PASS 22a-eye-size, SELFTEST OK. The
  regenerated EYE-SIZE-2 sheets are visually identical to the tracked dumps
  (same poses, eye sizes/colors at 3/6/10 cells, calm/aggro); small pixel diffs
  (~1.1%) were characterized as capture-time wall-texture phase variance (the same
  two brick shades swap places; run1-vs-run2 of the same binary are identical for
  3 of 4 sheets) — the selftest buf& path is untouched by this fix, so no dump
  refresh was required. Tracked dumps untouched (runs happened in a disposable copy).
- Not run (per card): full selftest, full replay suites, EXIT tests, ammo tests,
  known-red phases (15e@97, 8g@52, 15h). Full-gate debt remains open.

## Normal-play evidence (real input path, private X11 via the runner)

Method: tools/run_isolated.py --backend x11 --display 177 with disposable save-free
copies; input injected as REAL X11 events via XTest (ctypes libXtst) so the game's
physical _KeyDown/_MouseButton path is exercised; screen captured with ImageMagick
import. Environment note discovered this pass: on Xvfb without a WM, GLFW's
fullscreen window maps far off-screen (observed 1920x1080+-22197+32738), so root
captures are black and XTest input would not reach the game; the driver moves the
window on-screen and focuses it first (XMoveWindow/XRaiseWindow/XSetInputFocus).
This is a capture-harness fact, not a game defect (the captain's desktop has a WM).

1. Menu → campaign → forest01 (no-arg `./schleswig`, real "1" key tap):
   menu_forest01.png — "LVL 1/27 The Forest Path MAP maps/forest01.map",
   player at S (32.5, 59.5), HP 100, NO error dialog. The parent binary shows the
   Illegal-function-call dialog in the same situation (baseline_dialog.png).
2. Movement + both Shift keys (campaign auto-start run, real W/Shift_L/Shift_R):
   dot (32,59) → walk W 1.2 s → (32,58) → Shift_L+W 1.2 s → (32,56) (2 cells vs 1
   in equal time = sprint) with STA draining to 79 (sprint_sta79.png) → regen back
   to 100 → Shift_R+S 1.2 s → (32,58) backward sprint. Both Shift codes
   (100304/100303) now work through PhysKeyDown%.
3. Live enemy body + eyes in the normal campaign: BFS navigation (minimap-dot
   localization, real WASD) from S to the wolf pack; wolf aggroed at (20,42);
   wolf_body_eyes.png — full quadruped wolf body with two solid red aggro eye
   squares at close range, HP 88, "-6 HP" wolf hit, player turned to face it
   (ang -46) via real arrow keys.
4. Corpse after a real kill: aim-and-click fight loop (real arrow-key turning +
   mouse-button clicks, axe); HUD showed "ENEMY DOWN"; corpse_blood.png — the dead
   wolf lying flat on the forest floor with its dark-red blood pool (player stepped
   back and pitched down with real S key + mouse motion).
5. Targeted A/B replay probe (same directRender presentation path as normal play):
   ab_parent_eyes_only.png vs ab_fixed_body.png (see root cause 2).

## Deviations / notes

1. The card's normal-run scenario was driven with real XTest input on the private
   X11 display — no bypass of the normal presentation path was needed; nothing is
   marked MANUAL/PENDING. The campaign runs used both the `campaign` auto-start arg
   and the no-arg menu ("1" tap) — both reach forest01 cleanly.
2. Replay-mode axe-kill scripts (frame-timed) were attempted twice and abandoned:
   the musketeer attacks from outside the north-facing cone and replay tokens cannot
   turn (no arrow/mouse tokens); the kill evidence was instead produced in normal
   mode with real turning input, which is stronger evidence anyway. Two replay runs
   ended in player death (REPLAY DIED) — expected combat outcomes, not defects.
3. Game walk speed is ~0.94 cells/s (moveStep 0.0156 × 60), strafe 0.56 cells/s —
   slow by design; early script timings assumed faster movement (agent error, not a
   game issue). Sprint requires W/S (not strafe) per the sprint gate.
4. Screen capture on bare Xvfb requires moving the GLFW fullscreen window on-screen
   first (see method note above) — harness fact, documented for future passes.
5. Phase inventory is 1..134 (not 132 as older cards say).
6. All game execution went through tools/run_isolated.py (private X11 only);
   Wayland remained disabled; no EXIT/ammo/known-red tests were run; audio and
   tools/run_isolated.py untouched; EYE-SIZE-2 eye code untouched.
7. Protected files byte-identical before/after (MD5s above); no pass-owned process
   or runtime directory remains; pre-existing processes untouched.

## Files changed

- Schleswig.bas: PhysKeyDown% parameter c%→c& (+comment); worldDest& DIM + per-frame
  set; four enemy/corpse blits target worldDest&; BuildShadedSprite restores
  _Dest worldDest&; strBuild$ → "8f018c0".
- AGENTS.md: Working-on row → NORMAL-PLAY-1 with both root causes and gate state.
- docs/cards/NORMAL-PLAY-1.md: this card + results.
- docs/dumps/NORMAL-PLAY-1_*.png (7 evidence captures, 308 KB total).

Commit: one selective local commit (see git log). Pushed: NO.
