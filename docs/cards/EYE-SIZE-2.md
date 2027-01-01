# EYE-SIZE-2: eye readability for every enemy type

Status: COMPLETE, MICRO gate green. Visual approval is the captain's. Not pushed.
Agent: Claude. Parent 7897973ff75151fa2c440a5dd11af2d268140e2d, branch main, 2027-01-01.

## Result

| State | Look | Size |
|---|---|---|
| Aggro | solid red 255,60,60 (unchanged color) | 3 sprite texels, at least 3 px |
| Calm | dark 20,20,30 pupil (unchanged color) in a dim bone iris 170,164,140 | 2 sprite texels, at least 2 px |

- Cause: the dots were 1 px (1-3 px in acts 2-7) on sprites drawn at several px per
  texel; calm dots were near-black on dark fur.
- One size source, EnemyEyePx%(type, sprite height, state). Dots are centered on the
  registered positions. Two eyes take at most 70% of their spacing and never merge.
- Positions, count and EnemyEyeColor& are unchanged. No halo, no glow.
- Danes outside the forest keep their 3x8 texel strips, which already read well. Every
  enemy on a forest map and every type from the wolf up uses the new dots. The crawler
  stays blind.

Side of one dot in px at 1080p, calm / aggro:

| Enemy | 3 cells | 6 cells | 10 cells |
|---|---|---|---|
| wolf | 6 / 10 | 3 / 5 | 2 / 3 |
| forest patrol | 9 / 14 | 5 / 7 | 3 / 4 |
| sewer rat | 7 / 10 | 4 / 5 | 2 / 3 |

## Evidence

- Build (one): `env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x`
  exit 0, binary MD5 bd488bd9074892c52293dfda31f27c98.
- Validator: VALIDATOR OK, 27 maps.
- Filter 26,27,99,105,170 (26 is the neighbour 27 leans on): SELFTEST OK.
  27 = 6f-a, 6f-b, 6f-c PASS; 99 = 15g PASS (200 px = two dots of side 10);
  105 = 16e PASS (98 px = two dots of side 7). No FAIL.
- Filter 133,170: 22a-eye-size PASS, 24 views counted.
- Probes 27, 99, 105 now require exact full squares (was: at least one px per eye / exactly 2 px).
- All game runs went through tools/run_isolated.py --backend x11 in save-free copies.
- Dumps, 1:1 pixels, columns 3/6/10 cells, top calm, bottom aggro:
  docs/dumps/EYE-SIZE-2_wolf.png, _forest-patrol.png (forest01), _rat.png (sewers01),
  _foot.png (citadel01). _before-after.png: phase 99 scene, old binary left, new right.
- schleswig.sav MD5 before and after: 6c650d6c72e30894007c4942b2c85d9b.

## OPEN BUGS, found and not fixed (out of scope)

### 1. Enemy bodies missing in normal play

Enemy and corpse bodies are missing in normal play. Outside the selftest and without screen
shake, directRender = 1 draws the world straight into display&, but the four sprite blits
of enemies and corpses still name buf& as target, and buf& is then never shown. Only the eye
dots (drawn with Line) appear. BuildShadedSprite also resets _Dest to buf&, so what is drawn
later in that frame can be lost too. Present since 65f6cd3. Seen in replay mode with both the
parent binary and the f9fe16b + PERF-1 working build; normal play uses the same path by code
reading. The selftest always uses the buf& path, so it cannot catch this.
The new eyes will look like floating dots until this is fixed.

### 2. "Illegal function call" when a normal game starts

The parent binary, run as `campaign` on the private display, stopped at an error dialog:
line 5765, `PhysKeyDown% = _KeyDown(c%)`. Likely cause, by code reading: c% is 16-bit, and the
sprint check passes the Shift codes 100304/100303, which overflow (the trap AGENTS.md records
under 6I-FU3). Present since 1a5d7d8. Automated modes return before that line, so no selftest
or replay can catch it. The older f9fe16b-based binary showed no dialog in the same test (its
capture was black).

## Deviations

1. The card's "Expected HEAD" is a 27 character fragment; the full hash in its header matches
   the real HEAD. Treated as a copy error.
2. No file recognizable as "the active Schleswig log" was found in or next to the repo.
3. Selftest phase 133 was added to produce the dumps. It runs only through the phase filter,
   not in the full chain.
4. docs/GRAPHICS-BRIEF.md: the rule "forest enemy eyes: 1px" was updated to the new size.
5. Sheets are PNG (lossless copies of the BMPs the game wrote) to keep them small.
6. One early capture used an outer timeout that killed the runner before its cleanup. Its
   Xvfb was stopped by PID and its runtime dir removed. Later timeouts ran inside the runner.
7. Two capture attempts ran `campaign` (normal mode, no selftest) on the private display:
   parent binary = open bug 2, older binary = black image. Neither was used as evidence of the eyes.
8. A filtered run passes phase 99 for one frame and overwrites 0.3.0-b1_forest_sprites.bmp
   in the work copy with a stray scene. The tracked dump in the repo is untouched.

## Card (verbatim)

```text
AGENT: Claude
TYPE: GRAFIK
CARD: EYE-SIZE-2
THINKING: medium
PROJECT: Henpei Game Studios / Madness of Uraniborg / Schleswig
EXPECTED PARENT: 7897973ff75151fa2c440a5dd11af2d268140e2d

STEP 0 — VERIFY BEFORE CHANGING ANYTHING

1. Verify the actual local branch, HEAD, parent and git status.
   Expected branch: main.
   Expected HEAD: 7897973ff75151fa2d268140e2d.
   If the actual state differs, STOP and report it. Do not fetch, reset,
   rebase, stash or clean.

2. Read AGENTS.md, the active Schleswig log, the current isolation card
   docs/cards/TEST-ISOLATION-1-CORRECT-2.md and this card.
   Stop if these sources conflict.

3. Preserve every existing dirty and untracked file.
   Leave these protected files untouched and untracked:
   - docs/cards/AMMO-FULLBC-1.md
   - end
   - fel.png
   - schleswig.sav

   Never stage saves, binaries, logs or scratch files.
   Never use git add -A.

4. Record the MD5 of schleswig.sav before starting.

SCOPE

Improve eye readability for every enemy type at combat distances.

Requirements:
- Aggro red must be readable immediately at medium distance.
- Calm eyes must remain discreet but visible enough to read the creature.
- Preserve eye positions, eye count and the existing aggro color logic.
- Do not add halo rings, glow boxes or other large visual effects.
- Claude proposes the exact sizes and calm-eye treatment.
- André retains final visual approval.

Use pre-0.4.0 commit 68f6b5b and these dumps as readability references:
- docs/dumps/0.3.0-e1_wolf.bmp
- docs/dumps/0.3.0-c_wolf.bmp

The reference concerns readability, not pixel counting. Older eyes could
also be 1px, but they were consistently bright. Do not restore the old
color logic; the aggro-driven color behavior from ac25b3e remains canonical.

Produce comparison dumps at near, medium and far distances for:
- calm and aggro wolf on forest01
- one Danish enemy
- one act 2–7 creature

Update probes 27, 99 and 105 deliberately to match the approved new
rendering expectations.

Do not change maps, AI, aggro radii, weapons, lighting, sound, saves,
gameplay, timing or balance. Do not hunt unrelated bugs. Report other
findings without fixing them.

BUILD AND TEST GATE

Gate level: MICRO.

Plan statically before building. Use at most one canonical build:

env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x

Required evidence:
- build exit 0
- validator PASS for all 27 maps
- targeted probes 27, 99 and 105 PASS
- requested near/medium/far dumps produced

Do not run the full selftest, replay suites, EXIT tests or ammo tests.
Do not rerun 8g, 15e@97 or 15h.
If a required check fails, do not enter a build/test retry loop.
Stop, preserve the work and report the result honestly as WIP/red.

ISOLATION

All game execution and dump capture must go through tools/run_isolated.py
using its documented private X11/Xvfb interface. Read its --help output
and AGENTS.md for the exact syntax.

Never use the captain's inherited DISPLAY, WAYLAND_DISPLAY or
XDG_RUNTIME_DIR. Wayland is disabled; do not enable or bypass it.

No raw nohup launches, nested active-session compositors, real captain-
display negative controls or broad pkill commands.

COMMIT

Update:
- strBuild$ to the actual parent short hash
- AGENTS.md Working on: EYE-SIZE-2
- docs/cards/EYE-SIZE-2.md with this card and the final results

Make exactly one selective local commit containing only this pass's files,
even if the result is WIP/red. Mark the commit and report honestly.
Review the cached diff before committing.

Never push.

REPORT

Report:
- branch, HEAD before/after and parent
- git status before/after
- exact staged files and diff stat
- build command, exit code and binary MD5
- validator and targeted PASS/FAIL counts
- dump paths
- save MD5 before/after
- process cleanup
- deviations and unresolved findings
- full commit hash and message
- pushed: NO

Stop after the report.
```
