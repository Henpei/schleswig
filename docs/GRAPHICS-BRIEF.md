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

## 2. Light profiles (locked LIGHT-ZONES-1; sources in code: ProfileData, EmitterData)

| Act (maps) | Ambient | Hard floor | Ceiling | Fog | Visible sources |
|---|---|---|---|---|---|
| FOREST (1-5) | 92,106,148 | 0.36 | 42,52,80 | 118,130,172 | moonlight, campfires, windows |
| SEWERS (6-10) | 30,37,34 | 0.18 | 14,19,18 | 52,66,60 | iron bracket torches |
| LABYRINTH (11-15) | 13,15,19 | 0.08 | 5,6,8 | 24,27,34 | iron basket cressets; the TRUE BLACK act |
| CITADEL (16-20) | 64,56,46 | 0.22 | 28,25,21 | 108,95,72 | warm wall lanterns |
| HATTERY (21) | 70,58,42 | 0.24 | 32,27,20 | 116,98,70 | hanging oil lanterns |
| LABS (22-26) | 44,52,46 | 0.20 | 20,24,22 | 78,92,80 | green alchemical braziers |
| TOWER (27) | 42,47,68 | 0.21 | 16,19,32 | 84,92,124 | candle stands, star-lit windows |

| Source | Map char | Color | Radius | Behavior |
|---|---|---|---|---|
| Fire pool (FOREST) | `p` | 255,140,40 | 3 | flicker ±15%, ~7 Hz |
| Window (FOREST) | `w` | 255,190,90 | 3 | steady |
| Iron bracket torch (SEWERS) | `t` | 235,132,44 | 4 | flicker as the fire pool |
| Iron basket cresset (LABYRINTH) | `t` | 240,140,46 | 4 | flicker |
| Wall lantern (CITADEL) | `t` | 240,146,56 | 4 | flicker |
| Hanging oil lantern (HATTERY) | `t` | 235,148,58 | 4 | flicker |
| Alchemical brazier (LABS) | `t`, `p` | 90,190,110 | 4, 3 | flicker |
| Candle stand (TOWER) | `t` | 235,150,66 | 4 | flicker |
| Star-lit window (TOWER zone O) | `t` | 140,158,205 | 4 | steady |

- The light is a static per-cell map: profile floor + the sum of
  (1 - d/radius) from every source that sees the cell. d is measured
  from the light's cell, never from the player.
- Every source is visible. In the FOREST it is a small procedural campfire
  (logs, embers, flickering flames); indoors each act has a fitting of its
  own and never a campfire (LIGHT-ZONES-1). No light is ever solid.
- 't' is a SOLID wall cell; its light hangs on the wall or stands at its
  foot, in each open neighbor cell. Every reachable open cell of an
  indoor map is within BFS 12 of one.
- FOREST campfires are placed, not scattered (MAPS V2): on or beside the
  main path, each in sight of the next, one after every encounter. They
  mark the way, the rest points and the next goal.
- Forest and creature eyes: square dots that scale with the sprite
  (EYE-SIZE-2, EnemyEyePx%), aggro-driven (EnemyEyeColor&). Alert = solid red
  RGB(255,60,60), 3 sprite texels, at least 3px. Calm = dark RGB(20,20,30)
  pupil in a dim bone iris RGB(170,164,140), 2 texels, at least 2px. Two eyes
  take at most 70% of their spacing. No halo, no glow.
- Ceiling materials are dimmed by the ceiling color of the profile
  (DimCeilings), so the table above is what the eye sees overhead.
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
- MATERIALS (MAPS V2): every map cell belongs to a ZONE; the zone names
  the material of its walls, floor and ceiling. Zones are written into
  the map files by the generator (`@default`, `@zone`); the materials
  are painted in code, no image files (MaterialData / ZoneData in
  Schleswig.bas). Light and fog act on top and are unchanged.

| Zone | Act, where | Walls | Floor | Ceiling |
|---|---|---|---|---|
| F | FOREST, everywhere | BARK: trunks, dark gaps, moss at the foot | EARTH AND MOSS | OPEN SKY |
| K | FOREST, the wolf dens | ROCK: rough boulders | ROCK FLOOR | ROCK VAULT |
| R | FOREST, burned farms, the shed | CHARRED TIMBER: ragged top | ASH | OPEN SKY |
| H | FOREST, the hunter's cabin | LOG WALL: four round logs, pale chinking, dark eave | CABIN PLANKS | CABIN ROOF: boards and beams |
| V | FOREST, cabin windows | LOG WINDOW: a lit pane in the log wall | CABIN PLANKS | CABIN ROOF |
| S | SEWERS, tunnels | SEWER BRICK: brick arch, slime at the foot | WET SETTS | BRICK VAULT |
| G | SEWERS, silver chambers | CISTERN STONE: silver tide line | SILVER WATER | BRICK VAULT |
| L | LABYRINTH, walls and pillars | CUT STONE: two courses of squared blocks | FLAGSTONE | STONE SLABS (near black) |
| C | CITADEL | DRESSED STONE under a wooden beam | CASTLE SLABS | COFFERED WOOD |
| B | CITADEL, accents | BANNER: red with a white cross | CASTLE SLABS | COFFERED WOOD |
| A | HATTERY | PLASTER AND TIMBER, plank wainscot | SHOP PLANKS | LOFT BEAMS |
| D | HATTERY, drying loft | HAT LOFT: planks, a rail of drying hats | SHOP PLANKS | LOFT BEAMS |
| P | LABS, corridors | METAL PANEL: rivets, green enamel stripe | STEEL FLOOR | DUCT PLATES |
| T | LABS, rooms | WHITE TILE over a green dado | CHECK TILES | TILE CEILING |
| U | TOWER | TOWER STONE: narrow courses, upright timber | TOWER BOARDS | TOWER JOISTS |
| O | TOWER, observatory and accents | OBSERVATORY PANEL: timber, brass bands | TOWER BOARDS | STAR DOME |

  Two more materials belong to no zone: DOOR (planks and iron, tinted
  wood / bronze / silver / gold) and EXIT (a sign over a stair up to
  daylight, on the wall behind every exit). The average color of an act's
  default wall, floor and ceiling stays near its base colors in
  ProfileData, so the approved light keeps its look.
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
