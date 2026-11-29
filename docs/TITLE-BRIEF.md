# TITLE-BRIEF — the front door

**For: the working title project (repo: Schleswing) — release title:
MADNESS OF URANIBORG.**
Written 2026-11-28 after the captain's review of the current menu:
functional, but "not fun". Goal: a Wolfenstein-3D-class title/menu
screen in the game's träsnitt style. Keep what already works, add fire.

---

## What STAYS (it is already right — do not touch)

- Input model: 1/2 number keys, ARROWS or W/S to move, ENTER or E to start, ESC/Q quits. Unchanged.
- The two modes: CAMPAIGN, TEST ARENA. Unchanged.
- The help line at the bottom and the version string in the corner stay
  visible (studio standard: the version is always on screen).

## W1. The title, finally big

- Render the game title LARGE — roughly the upper 40% of the screen.
  Chunky pixel/bitmap font, carved or stenciled träsnitt look, with a
  drop shadow or 1px outline so it reads against a dark background.
- In this pass the title string becomes MADNESS OF URANIBORG (the rename
  paperwork happens in this same release cycle). If the working-title
  decision means the repo still shows Schleswig, the SCREEN still shows
  the release title — report exactly which string you shipped.
- Procedurally drawn text is PREFERRED for now (a hand-painted PNG logo
  may replace it at 1.0 without interface change). No new binary assets
  without reporting.

## W2. The fire

- Implement the classic PSX-Doom fire algorithm (public domain, ~50
  lines) along the bottom of the title screen: ignition row at the
  bottom, cooling as it rises.
- Palette: use existing fire-capable colors from the game's palette.
  Report which colors you used.
- The fire renders behind and below the menu boxes — never over text.
- Performance: the fire must not break the game's frame budget. If the
  suite has a frame/perf check, use it; otherwise verify no visible
  hitch and report your measurement.

## W3. Menu polish

- Keep the box style; the ACTIVE option gets a visible highlight
  (inverted or brightened box) and a blinking cursor.
- A small blip on menu movement (PC-speaker style via SOUND is fine; a
  WAV from existing assets is fine; do not add new binary assets).
- A distinct confirm blip on selection, then transition.
- Wrap-around top/bottom preserved. ESC/Q semantics unchanged — do not
  change flow behavior, only presentation.

## W4. The "Get Psyched" screen

- On selecting a mode: a brief loading screen with the mode name, the
  version, and (optional) the fire continuing — until the map is ready,
  then fade into the game.
- Text is fine; this is a mood screen, not art.

## Selftests (all green before commit)

- Navigation: up/down (arrows AND W/S) wraps both directions; 1 and 2
  select their
  modes; ENTER AND E select the active option; ESC/Q quits.
- Title: the title-draw path is invoked (assert it renders each frame;
  if the suite can capture the screen, assert the title string is
  present in the capture).
- Fire: fire buffer initialized; one algorithm step from a known fixed
  ignition input produces expected values (deterministic unit test);
  a 60-second burn does not crash and stays inside the frame budget.
- Version string still displayed; help line meaning unchanged.
- Full existing suite green — nothing else regressed.

## Standing rules

- All new text in English. (The quantum easter egg is not touched by
  this brief.)
- Palette discipline: no colors outside the existing palette without
  reporting.
- Report as always: what you built, which options you chose, what you
  measured, and every place the old title string appeared.
