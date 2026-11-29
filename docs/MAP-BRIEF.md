# SCHLESWING — MAP-BRIEF.md

**Pass 0.2.0-a: the map module — corner minimap + M-key full map.**
Henpei Game Studios — internal order. Draft v2 (reconstruction — the original
draft was delivered as a download card and lives outside the repo).

---

## Goal

The player can currently get lost in the citadel's five levels. Navigation
aids are a clarity feature (0.2.0's theme), not quest-hand-holding:
no quest markers, no objective arrows, no auto-follow. Just honest maps.

## Feature 1 — Corner minimap (always on)

- Small map of the CURRENT level, fixed corner (propose which; avoid HUD
  collisions — ammo counter and status live there now).
- Shows: walls of visited cells (fog-of-war: only cells the player has
  seen, plus a small radius around the current position).
- Player position: one pixel/dot. Facing: optional, propose.
- Cheap to render: cache the visited-cell set; redraw only on cell change.
  The frame budget is sacred (the dt-clamp lesson applies).

## Feature 2 — Full map (M key, toggle)

- M opens/closes a larger view of the current level.
- Shows: full wall layout (explored cells per fog-of-war above), player
  position, level name, and the exit tile once discovered.
- No enemy dots, no item dots — first version. If trivial, leave hooks for
  future "discovered items" but ship nothing speculative.
- Game pauses or not while the map is open: propose and report your choice;
  if you can measure no exploit difference, pausing is acceptable for beta.

## Data & architecture

- Source of truth: the existing map files (level01–05.map + levels.lst).
  Parse once, share the parsed grid between collision and the map module.
- The minimap MUST derive from the same parsed data as collision — if the
  minimap can ever disagree with the walls, it is a bug, not a rendering
  choice. No silent fallbacks: unknown cell = unexplored, never a guess.

## Selftest phases (new, mandatory)

- Map parsing: cell counts per level file, all five levels + test64.
- Minimap bounds: render never exceeds its corner rect at all levels.
- Fog-of-war: visited-cell set only grows; no crash on any sequence.
- M-toggle: state machine — repeated M presses, open during combat, close
  during map change; no stuck state.
- Full suite green before every commit — the grinig standard.

## Report back

What you built, which selftests were added, suite results, the two proposed
choices (corner placement, pause-or-not) with your reasoning, and any
deviation from this brief — never improvise silently.
