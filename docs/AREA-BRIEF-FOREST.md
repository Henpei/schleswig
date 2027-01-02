AREA-BRIEF-FOREST.md — the campaign's opening act: THE FOREST (maps 1-5).
MAPS V2 NOTE (2026-12-30, supersedes the older text below where they differ): every
forest map has one main path and an EXIT. Maps 1-4 need no key. Map 5 has one locked gate
across the path; its bronze key lies beside the path before it (KEY-PROGRESSION-1). forest02 carries a second crossbow before its bear. The hunter's cabin of map 5
stands open beside the path, with a door, lit windows and a fire inside; the musket
lies at its step; the store shed is an open side room. Rosters: tools/genmaps/spec.py.

Status: CANON, REVISED 2026-12-04 (v2: updated to the locked 27-map
campaign structure, the locked weapon timeline, the locked key chain
and the one-pass rule; supersedes the 2026-12-03 draft. Swedish
working terms are replaced with English per the repo rule; genuine
Swedish proper nouns — the Snapphanen, Skåne, the skogsrå — stay,
glossed inline. v2.1: renamed from AREA-BRIEF-SKOGEN.md to
AREA-BRIEF-FOREST.md — English filename per the repo rule; content
unchanged from v2). v2.2 (2026-12-05, the 0.3.0-e feel-test
correction shipped as pass 0.3.0-e.1): section 4 rewritten to the
LOCKED key progression — maps 1-4 are KEYLESS (no keys, no locked
doors, open exploration, level clear = all enemies dead); keys first
appear on map 5, where the fallen hunter's key opens the cabin zone.
Arena holders confirmed: the BEAR holds the arena on maps 2 and 4,
TWO bears on map 5, the largest wolf pack on maps 1 and 3. Section 9
pass plan updated (0.3.0-e feel-test NOT approved; 0.3.0-e.1 = the
correction).

## 1. IDENTITY
THE FOREST — the campaign's opening act: five 64x64 maps (maps 1-5).
Locked campaign order (27 maps total): THE FOREST 1-5 -> THE SEWERS
6-10 -> THE LABYRINTH 11-15 -> THE CITADEL 16-20 -> THE HATTERY 21
(its own map, the hatter as mid-boss, the pre-boss into the
laboratories) -> THE LABORATORIES 22-26 -> THE TOWER 27.
You are an unarmed snapphane (the Snapphanen, Skåne's own son)
sneaking through Danish-controlled Skåne, autumn 1676. The forest is
sick: the animals have eaten from the tainted land — AFFECTED, not
mutated. The madness is coming, and the forest is where the player
first meets it.

## 2. ENEMY ROSTER (the forest's identity = the wildlife;
   the Danes are the SECOND type, few in number)
- WOLF (pack animal, THE BACKBONE OF THE AREA): fast, low HP,
  melee lunge, pack cohesion — a wolf that spots the player
  YIPS and wakes every wolf in earshot (the roar-aggro
  channel, reused for packs; shipped delay 0.49 s — they hunt
  the cry). Packs of 3-5. Shipped (0.3.0-c): HP 3.
  CANDIDATE: dodge vs projectiles HIGH.
- BEAR (telegraphed miniboss): slow, heavy, huge HP, a
  visible windup before its charge; kills fast if ignored.
  Shipped (0.3.0-c): HP 40, windup 0.82 s, then a 3-step
  charge. CANDIDATE placement: maps 2, 4 and 5 (one bear
  each) — André's final call.
- DANISH FOREST PATROL (FOOT with muskets, few): the first
  RANGED threat; they carry the MUSKET pickups (the weave
  model — the Danes' arsenal is conquered as war booty). Per
  the locked weapon timeline the musket arrives on MAP 5
  ONLY — maps 1-4 are axe + crossbow only. They are
  "affected but not mutated" — stage one of the madness;
  their oddness foreshadows the later acts. Keep their
  count LOW; the wolves are the backbone of the area.
- ENEMY EYES pop YELLOW against the blue night (mercury
  glow; shipped as 1px dot eyes since 0.3.0-c, the halo is
  gone) — wolves and bear are readable in the dark.

## 3. LIGHTING (moonlight IS the light source)
- Cold BLUE base: desaturated blue-gray ambient, NEVER true
  black (true black is saved for the Labyrinth). Ceiling in
  a flat night-sky tone. Blue-gray fog between the trees.
- The burned farms' FIRE POOLS = warm islands against the
  cold base (inverted warm/cold contrast) — beacons visible
  across the map + 1676 lore. The hunter's cabin's window
  joins this family on map 5.
- Technique = the SAME static lightmap + flicker system as
  the 0.3.0 torch work (shipped in 0.3.0-b: map chars 'p'
  fire pool / 'w' lit window, BuildLightmap), different art
  direction: cold base + warm islands instead of dark base +
  warm torches. Wall torches are LIGHT sources, nothing
  else; the torch itself is a thrown weapon (F) whose
  burning fire pool lights — and damages — where it lands.
- Optional moon disc in the sky: LOW priority, flat tone
  first. Act 1 = tutorial: readable but unlit-feeling.

## 4. MAP & PROGRESSION DESIGN (LOCKED 2026-12-05, v2.2 — supersedes
   the 2026-12-03 "key chain on every map" ruling)
- MAPS 1-4 ARE KEYLESS: no keys, no locked doors of any kind,
  open exploration; progression there is enemy encounters and
  geometry, never locks. Level clear = all enemies dead
  (unchanged win condition).
- KEYS FIRST APPEAR ON MAP 5: the fallen hunter's key (bronze,
  standing in for the future RUSTY IRON KEY) south of the gate
  opens the cabin zone — the locked northern half of the map
  (gate row with a 2-wide bronze gate). Inside the locked zone:
  the cabin and its MUSKET + musket-ball ammo (locked weapon
  timeline: the musket arrives on map 5, from the patrol/cabin).
- The exit/boss-key machinery (RUSTY IRON KEY / EXIT KEY
  register types, exit doors) still ships in pass 0.3.0-f; until
  then the bronze key/door chars are the stand-in chain.
  Doors render as tarred wooden doors in the forest theme,
  readable via the moonlight lighting + lock color = key color.
- ARENA HOLDERS (confirmed): the BEAR holds the arena on maps 2
  and 4; TWO bears hold it on map 5; the largest WOLF PACK holds
  it on maps 1 and 3.
- Map 5 (finale): THE HUNTER'S CABIN — the locked hunter's
  cabin, tarred black timber against moonlit moss and
  stone, ONE amber-lit window glowing in the dark (the
  beacon that pulls the player across the whole map).
  The map key sits on the FALLEN HUNTER just south of the gate
  (corpse pickup — the story tells itself).
- "Find the X key" popup + key silhouettes from 0.3.0-a work
  unchanged.
- Density: every forest map is HALF-DENSE (solid cells >= 18% of
  the 64x64 grid) — clustered tree stands with clearings between
  them, a tree labyrinth, not an open field and not a uniform
  wall grid. Wolf packs are spread across >= 2 quadrants per map.

## 5. THE AREA WEAPON: HUNTING CROSSBOW
- PICKUP ON MAP 1 (locked 2026-12-04: weapon order = campaign
  order; the crossbow is the first weapon after the axe,
  never behind the map's key, on the main path, telegraphed).
  The draft's hunter's-cabin placement (map 5) is SUPERSEDED.
- SILENT — a crossbow kill does NOT trigger the roar-aggro
  channel (neither the shot nor a bolt hit wakes anyone):
  pick off a Danish patrol without waking the pack.
- Shipped stats (0.3.0-d, commit ca7c7d4): register row
  WP_CROSSBOW = 5, damage 4, cooldown 1.75 s, visible bolt
  projectile (PR_BOLT: own shaft+head sprite, slower and
  straighter than a musket ball, FOREST lightmap shading),
  ammo type 5 (bolts), pool cap 20, bolt pickup +6, map
  chars 'x' (weapon) / 'q' (bolts), weapon key 6, HUD ammo
  panel extended. One bolt kills a wolf (HP 3).
- Niche protection: the silent tool no other weapon does.

## 6. WALL THEME & DÉCOR (per-map wall theme, cheap)
- Nature walls: mossy stone / dark trunk tone, blue-gray in
  the moonlight palette. Cabin walls: tarred black timber,
  distinct at a distance = "building, not terrain".
- DÉCOR sprites (the 0.3.0 props family): fire pools at the
  burned farms, the cabin's lit window, optional carved
  marks on trees near the cabin.
- Doors render as real gates (procedural, 0.3.0 plan); the
  forest needs almost none — the cabin door is THE door of
  the act.

## 7. MUSIC — THE FOREST THEME (sketch locked, composed at
   the music pass)
Mixolydian, T100-110. Flute = wind through the trees,
winding lines, and the SKOGRÅ motif needs its call: a
lure-note figure that answers itself (the skogsrå = the
forest nymph of Swedish folklore). Leitmotif discipline: the
D-F-A citadel motif is NOT declared here — the forest hums
before the war.

## 8. TECHNICAL STATUS (what is already in the engine)
- 0.3.0-b LIGHT-ENGINE: SHIPPED — static lightmap + flicker
  (BuildLightmap; 'p' fire pool / 'w' lit window map chars),
  the cold-blue/warm-island FOREST profile. The TIME DOCTRINE
  applies to all of it from birth.
- 0.3.0-c FOREST-ENEMIES: SHIPPED (commit 6d36917) — WOLF /
  BEAR / PATROL register rows (map chars W/R/P), procedural
  sprites, pack-yip via the shared roar channel, bear windup
  gate, patrol fire-gate (an undetected enemy NEVER fires —
  6M FIX 2 applies to all new types), one spawn of each in
  maps/default.map, probes 101-106.
- 0.3.0-d FOREST-WEAPON: SHIPPED (commit ca7c7d4) —
  crossbow register row, silent-fire rule, bolts, probes
  107-112, full suite 270 PASS / 0 FAIL. NOTE: save files
  follow the register field count; saves from older builds
  are loudly INCOMPATIBLE.
- Remaining for the maps: levels.lst grows to 10 in the
  FOREST CONTENT pass (cap 20 -> 30 + the AGENTS.md update
  in the same pass).
- Riders from 0.3.0-a: restore docs/dumps/0.2.0-o_title.bmp;
  README key-legend wording (colored box -> key silhouette).

## 9. PASS PLAN (revised: the one-pass rule; updated v2.2)
- EXECUTED: 0.3.0-b LIGHT-ENGINE, 0.3.0-c FOREST-ENEMIES
  (6d36917), 0.3.0-d FOREST-WEAPON (ca7c7d4), 0.3.0-e FOREST
  CONTENT (4690a82).
- 0.3.0-e FEEL-TEST: NOT APPROVED (2026-12-05 captain's verdicts:
  the moonlight was "way too dark", the wolf sprite "does not even
  look like anything", the maps read as "an open field with a few
  trees", and maps 1-4 must be keyless).
- EXECUTED: 0.3.0-e.1 FOREST CONTENT FIX — the feel-test
  correction: moonlight light profile retuned (ambient
  RGB(72,86,128), hard floor 0.30, ceiling RGB(28,38,64), fog
  RGB(104,120,168), fire pools / lit window as LOCAL r3 accents),
  a side-profile quadruped wolf sprite, maps 1-4 KEYLESS and
  half-dense (>= 18% solids) with spread wolf packs, forest05's
  cabin/key chain kept as shipped, per-map rosters locked
  (Table D of the 0.3.0-e.1 card).
- AFTER: 0.3.0-f — exit/boss-key machinery + score, per the
  locked key chain.
- Music: composed later at the music pass with André's
  iterating ear.
