# GRAPHICS-BRIEF — MADNESS OF URANIBORG (schleswig)

Created 2026-12-04 on André's order, revised the same day (v2:
English throughout; the Citadel light range corrected to 16-20 — the
hattery is its own map; the torch entry corrected to the locked torch
ruling). All content is locked canon from the archive. English
documents per the standing repo rule; genuine Swedish proper nouns
stay, Swedish terms are glossed inline.

## 1. Art direction — brutal woodcut

- Style: **brutal woodcut** (brutalism). Formula locked 2026-11-29:
  the expressionists' contrasts (Die Brücke / Käthe Kollwitz: fat
  black blocks, violent contrasts) + Frans Masereel's silhouettes
  (chunky black/white blocks, readable at thumbnail size) + the
  genuine 17th-century woodcut (subjects: soldiers, churches,
  ramparts, portraits).
- The style needs the light/dark system to work (light/dark is half
  the style). "Definition of showable" locked: wall sprites +
  lighting must be in place before public images.
- All graphics procedurally painted in code, no image files (except
  the LiberationMono font in the repo root).

## 2. Light profiles (locked 0.4.0; one source in code: ProfileData)

| Act (maps) | Ambient | Hard floor | Ceiling | Fog | Visible sources |
|---|---|---|---|---|---|
| FOREST (1-5) | 116,132,180 | 0.45 | 56,68,100 | 158,172,220 | moonlight, fire pools, windows |
| SEWERS (6-10) | 40,48,44 | 0.24 | 20,26,24 | 72,88,80 | torches |
| LABYRINTH (11-15) | 16,18,22 | 0.10 | 8,10,12 | 32,36,44 | torches; the TRUE BLACK act |
| CITADEL (16-20) | 88,76,60 | 0.30 | 40,36,30 | 150,132,100 | 't' reads as a warm lantern |
| HATTERY (21) | 96,80,56 | 0.32 | 44,38,28 | 160,136,96 | lanterns |
| LABS (22-26) | 64,72,64 | 0.28 | 30,34,32 | 110,124,110 | torches, green braziers |
| TOWER (27) | 60,66,92 | 0.30 | 24,28,44 | 120,130,170 | candle stands, star-lit windows |

| Source | Map char | Color | Radius | Behavior |
|---|---|---|---|---|
| Fire pool | `p` | 255,140,40 | 3 | flicker ±15%, ~7 Hz |
| Alchemical brazier (LABS) | `p` | 120,220,140 | 3 | flicker as the fire pool |
| Window | `w` | 255,190,90 | 3 | steady |
| Star-lit window (TOWER) | `w` | 190,210,255 | 3 | steady |
| Wall torch / lantern | `t` | 255,150,50 | 4 | flicker as the fire pool |

- The light is a static per-cell map: profile floor + the sum of
  (1 - d/radius) from every source that sees the cell. d is measured
  from the light's cell, never from the player.
- LIGHT V2: every source, whatever its map char, is drawn as a small
  procedural campfire (logs, embers, flickering flames). Campfires are
  the diegetic light concept of the game and are never solid.
- 't' is a SOLID wall cell; its campfire burns on the floor at the foot
  of the wall, in each open neighbor cell. Every reachable open cell of an
  indoor map is within BFS 12 of one.
- Forest enemy eyes: 1px RGB(255,220,60).
- The profiles darken from the forest to the labyrinth, recover in
  the citadel (the human war) and darken again toward the tower.
- Moonlight is the only ambient light allowed without a visible
  source. Rule: no light without a visible source. Wall torches are
  LIGHT, nothing else; the thrown torch (F), whose burning fire pool
  lights and damages where it lands, is a separate weapon idea. The
  hand-cannon explosion gives transient light (a banked rider).

## 3. Enemy sprites — current locked palette (the e.3/e.4 final table)

| Type | Coat | Hat | Details |
|---|---|---|---|
| FOOT | neutral gray 118,118,118 | gray tricorne 88,88,88 | white strap, shouldered musket |
| OFFICER | off-white 235,232,220 | WHITE square hat 198,195,185 | BLACK strap + sword (gold forbidden) |
| MUSKETEER | deep forest green 18,42,26 | GREEN tricorne (~12,30,18) | gold emblem 255,205,60, white strap + black bandolier |
| CAPTAIN | blue 22,44,110 | blue wide hat + gold brim | gold buttons/epaulettes, gold sabre, scale 1.25 |
| GENERAL | red 150,28,28 | black wide hat + brim 40,40,40 | white feather, gold, mortar, scale 1.4 |

- House rules: hat = a darker shade of the coat (except the K/G
  elite/boss exceptions); gold = rank, ONLY K + G; white strap =
  standard (O wears black); face 205,170,130; boots 15,15,15.
- Standing rule: retint only, shapes locked, in every color pass —
  EXCEPTION: the enemy graphics pass before 1.0.0 is a DELIBERATE
  redesign.
- Enemy redesign (the 1.0.0 track): every type gets its own fancy
  hat design; F + U must get unique shapes (they share the tricorne
  today), K + G may share shape (the trim differs), O is already
  unique. Silhouette first: a black-blob test per type at play
  scale. Probes: phases 26/71 + delta-L/hue checks + silhouette
  distinction. A possible color shuffle is André's open question
  (not decided).
- The etCol& register is NOT the visible colors (the visible ones =
  the sp* palette); lesson: André's eyes over register readings.

## 4. Viewmodels

- Scale rule (the Wolf3D lesson): the weapon must be SO big it barely
  fits its corner (~22-28% of screen height), grip anchor near the
  lower corner. Too small = "an object at a distance".
- Per-weapon silhouette: axe (straight shaft + blade), musket,
  blunderbuss (double barrel), machine musket (multi barrels), hand
  cannon (thick short barrel), crossbow (stock + prod + string +
  bolt). The axe v3 (peat axe) form spec exists in the archive,
  parked.
- The axe swing (diagonal chop, ~0.20 s, contact frame) parked.

## 5. World / props / maps

- Wall sprites (decor) + floor/ceiling are required for anything
  showable. Per-area wall themes: the forest = moss/trunk + tarred
  black timber (the hunter's cabin), the citadel = stone, the other
  areas at their briefs.
- Props system: non-blocking decor sprites (trees/bushes, sewer
  puddles, hattery hats) per area palette; budget per map + distance
  culling (CPU rendering ~80 fps); walk-through convention (bushes
  natural, trees few/thin).
- Map lighting via 'p' (fire pool) / 'w' (window) / 't' (torch) in the
  map data + a visible emitter.

## 6. Steam assets (the 1.0 track)

- Capsules (aug-2024 rules): HEADER 920x430, SMALL 462x174, MAIN
  1232x706, VERTICAL 748x896 + hero (no text). Artwork + title only
  (+ possible subtitle) — no taglines/quotes. At least 5 screenshots
  1920x1080+ of real gameplay. Woodcut = high contrast = readable at
  thumbnail size.
- Strategy: stealth until André is satisfied; trailer first (the
  style lives in motion); "brutal woodcut style" = a feature, not an
  excuse.

## 7. Process for graphics passes

- Every graphics pass = ONE complete card per PROMPT_TEMPLATE
  section A (TARGET TABLE with exact values, GRAMMAR, references
  attached, PROBES, DONE-CRITERIA, GATE). No prompt without
  references + a full table.
- THINKING: high for new engine systems/rendering, medium for map
  data/docs.
- Reference images are collected BEFORE the prompt is written.
