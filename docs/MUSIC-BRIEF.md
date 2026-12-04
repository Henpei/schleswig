# MUSIC-BRIEF — MADNESS OF URANIBORG (schleswig)

Created 2026-12-04 on André's order, revised the same day (v2: English
throughout; the per-area theme table corrected to the locked 27-map
canon — the citadel is maps 16-20 and the hattery is its own map;
v2.1: the labyrinth boss is the Warden, not a wizard). All content is
locked canon from the archive. English documents per the standing repo
rule; composed theme names ("Freden i Lund", "Belägringen") stay as
names, glossed inline.

## 1. Instruments — period 1676, no modern sounds

- Allowed: **natural trumpet** (valveless baroque trumpet — warm,
  soft overtones, phase-modulation vibrato ~30 cents, late onset
  ~0.5 s), **flute** (breathing, ~15 cent vibrato), **lyre**
  (plucked, Karplus-Strong), **drum** (field drum; distant cannon =
  a short damped boom 55->32 Hz, no pure tone, NEVER a bass guitar),
  **side drum** (battle cues / the Rat King's fanfare ONLY —
  FORBIDDEN in the title theme).
- FORBIDDEN: modern instruments, valve trumpet, backbeat in the
  title theme.
- The Picardy twist (F# in Dm) is approved. No accumulating vibrato.
- Synth library (reusable, lives in the archive): schleswig_synth.py —
  make_mixer/render + all instruments above + the note table C4-G6.
  Workflow: copy to a fresh environment, compose per theme, André's
  ear iterates.

## 2. Title theme — the APPROVED v5 form (2026-12-01)

Solo lyre intro (one string at a time, the flute breathes in) ->
natural-trumpet fanfare **D-F-A** -> march (flute carries, lyre
arpeggiates, cannon pulse on beats 1 + 3) -> unison climax -> Picardy
D-major ending. D-F-A = the citadel motif; it returns as the title
theme + victory fanfares.

## 3. Theme per area (canon from the archive)

| Maps | Area | Theme |
|---|---|---|
| 1-5 | The Forest | mixolydian, T100-110, flute = wind, the skogsrå's call (the forest nymph's lure); the D-F-A motif is NOT declared here |
| 6-10 | The Sewers | dorian, T110, plodding "thump in the pipes"; the Rat King's fanfare: side drum + sixteenth-note flute |
| 11-15 | The Labyrinth | phrygian, T90, the Eb semitone; the labyrinth boss (the Warden): tritone threat T70-80, heartbeat drum |
| 16-20 | The Citadel | aeolian; the siege theme ("Belägringen"): distant cannon + a distant natural-trumpet signal across the moat; the D-F-A citadel motif |
| 21 | The Hattery (its own map) | theme NOT YET LOCKED — decided at the hattery/music pass |
| 22-26 | The Laboratories | the mercury/chemistry theme (decided at the laboratory brief) |
| 27 | The Tower | final boss Tycho: fanfare before the fight; the outro = "Freden i Lund" (the Peace of Lund) ensemble canon |

- Rules: church modes per area, the register rule (low/high), loop
  proof QA per piece, the ensemble canon = flute + lyre + drum (no
  modern kit).
- Music debut 0.3.0, area music 0.4.0 (per the roadmap). Every theme
  = its own micro-work in the synth library.

## 4. Process

- Music passes are written as ordinary pass cards (PROMPT_TEMPLATE
  section A) when the respective area is built; THINKING medium.
- Sound is data-driven (per-weapon/per-enemy sounds in the
  register) — music follows the same principle where it can.
