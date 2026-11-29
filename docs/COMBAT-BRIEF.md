# SCHLESWING — COMBAT-BRIEF.md

**Pass 0.2.0-c: combat upgrade — dodge, enemy fire range, QTD, wall-clip.**
Henpei Game Studios — internal order. Draft v1, captain-approved scope 2026-11-27/28.

---

## Context

v0.1.0-beta is released and public. The captain's feel-test found:

- The optimal tactic is **"straff-pop"**: hide behind a wall, pop out with the blunderbuss, retreat behind cover. This works because the LOS fire-gate is honest — walls are real cover. The tactic must remain viable, but become riskier.
- Difficulty verdict: *"hard but fair — completely OK for beta."*
- **Bug:** an enemy dodged into a wall cell and slowly walked back out. Suspected cause: dodge displacement bypasses the walk-collision clamp. QTD's quantum mode (dodges become teleports) may be the same code path.
- The player has no answer to enemy shots on open ground. Hence: the dodge.

## Work items — in this order

### W1. Wall-clip verification (selftest FIRST, before any dodge work)
Deterministic selftest phase: enemy placed adjacent to a wall cell, forced dodge/teleport displacement toward the wall, seeded Rnd.
Assert: the enemy's position is never inside a wall cell.
Report findings explicitly:
- If enemies can shoot from inside geometry: flag as patch-priority immediately.
- Else: known-issue; fix anyway in this pass (see W2).

### W2. One clamped move routine ("two birds, one clamp")
Refactor dodge/teleport displacement to go through the same collision-clamped
movement as walking — one shared move routine. This fixes the enemy wall-clip
AND is the foundation for W3.
New selftest coverage: enemy dodge near walls (from W1) + teleport variants
(QTD active), all never ending inside a wall cell.

### W3. Player dodge
- Input: quick lateral burst, e.g. double-tap strafe. If a dedicated key is
  cheaper and just as readable, your call — report the choice.
- Duration ~0.20–0.25 s, distance ~1.5–2 cells, cooldown ~1.5 s.
- During the burst only: incoming enemy shots cannot hit (i-frames on the
  dodge, nowhere else).
- MUST use the W2 clamped move routine. No wall-phasing, no leaving the map.
- New selftest phases: dodge into wall does not clip; cooldown enforced;
  i-frames only during the burst; dodge never ends inside a wall cell.

### W4. Enemy fire range + telegraph
- Extend enemy fire range. Target: roughly 1.5–2x current, tuned so that
  pure cover-camping is riskier while straff-pop still works.
- Add a telegraph: a brief windup (~0.4–0.6 s) with a readable visual
  (enemy raises weapon / brightens) before the shot. The player must be able
  to read "incoming" and answer with dodge or cover.
- The LOS fire-gate stays: no shooting through walls. Non-negotiable.
- New selftest phase: telegraph timing, no shot without LOS, range constant
  verified against spec.

### W5. QTD (quantum mode) — minimal fix, keep the easter egg
- NEW TRIGGER LOCATION (captain's call 2026-11-28): the real-play trigger
  MOVES to an unassuming key: F7. If F7 is already bound to anything in the
  game, take the nearest unused F-key and report the choice. The
  replay/selftest trigger (msg=QUANTUM) stays exactly as it is — that is
  how the tests invoke it. Simple and dumb beats clever.
- Do NOT translate the Swedish text. It is the easter egg.
- NEW (captain report 2026-11-28): Swedish characters (åäö) currently
  render wrong in-game. Fix the text rendering so the easter egg text is
  readable — investigate the QB64 string encoding vs the TTF glyph
  mapping BEFORE touching the strings themselves. Do not "solve" it by
  removing the Swedish.
- Write the AGENTS.md line as: "QTD — intentional easter egg, Swedish by
  design, keep it."
- No README or release-notes mention. Secrets stay secret.
- Selftest: F7 injected through the real input path toggles the mode on,
  duration 60 s, dodge-threshold x3 while active, teleport variant clamped
  per W2.

## Constraints

- QB64, existing architecture. No silent fallbacks. No removing existing selftests.
- Every work item lands with its own new selftest phase(s). Full suite green
  before every commit — the grinig standard.
- No damage/HP changes in this pass. Balance comes last, in the balance pass,
  after the first external playtest.

## Tuning — OPEN (waits for the first external player)

Placeholder section. The captain's daughter's session lands here:
which enemy type feels unfair, whether the telegraph is readable, whether the
dodge feels mandatory or optional, and where she dies. No numbers change in
0.2.0-c without this data.

## Report back

Per work item: what changed, which selftests were added, suite result, and
any deviation from this brief with reasons. If reality disagrees with the
brief, fix the doc or flag the conflict — never improvise silently.
