AREA-BRIEF-SKOGEN.md — Act 1 of five. Status: PROPOSED CANON
(owner: André; this brief collects locked rulings + fills the
remaining gaps with marked CANDIDATE values for his call).

## 1. IDENTITY
THE FOREST — the campaign's opening act: five 64x64 maps.
Order: SKOGEN -> LABYRINTEN -> KLOAKERNA -> CITADELLET -> TORNET.
You are an unarmed snapphane sneaking through Danish-controlled
Skåne, summer 1676. The forest is sick: the animals have eaten
from the tainted land — PÅVERKADE, not mutated. The madness is
coming, and the forest is where the player first meets it.

## 2. ENEMY ROSTER (the forest's identity = the wildlife;
   the Danes are the SECOND type, few in number)
- WOLF (pack animal, THE SPINE OF THE AREA): fast, low HP,
  melee lunge, pack cohesion — a wolf that spots the player
  YIPS and wakes every wolf in earshot (the roar-aggro
  channel, reused for packs). Packs of 3-5. CANDIDATE:
  HP 3, dodge vs projectiles HIGH.
- BEAR (telegraphed miniboss): slow, heavy, huge HP, a
  visible windup before its lunge; kills fast if ignored.
  CANDIDATE placement: maps 2, 4 and 5 (one bear each).
- DANISH FOREST PATROL (FOOT with muskets, few): the first
  RANGED threat; they carry the MUSKET pickups (the weave
  model — the Danes' arsenal is conquered as war booty).
  They are "påverkade men inte muterade" — stage one of the
  madness; their oddness foreshadows the later acts. Keep
  their count LOW; the wolves are the stommen.
- ENEMY EYES pop YELLOW against the blue night (mercury
  glow) — wolves and bear are readable in the dark.

## 3. LIGHTING (moonlight IS the light source)
- Cold BLUE base: desaturated blue-gray ambient, NEVER true
  black (true black is saved for the Labyrinth). Ceiling in
  a flat night-sky tone. Blue-gray fog between the trees.
- The burned farms' FIRE POOLS = warm islands against the
  cold base (inverted warm/cold contrast) — beacons visible
  across the map + 1676 lore. The jägarstuga's window joins
  this family on map 5.
- Technique = the SAME static lightmap + flicker system as
  the 0.3.0 torch work, different art direction: cold base
  + warm islands instead of dark base + warm torches.
- Optional moon disc in the sky: LOW priority, flat tone
  first. Act 1 = tutorial: readable but unlit-feeling.

## 4. MAP & PROGRESSION DESIGN
- Maps 1-4: KEYLESS. Progression via encounters — wolf
  packs hold the paths, a bear blocks a pass. Open,
  explorative rhythm as a deliberate contrast to the lock-
  and-chain areas later (Kloakerna/Citadellet).
- Map 5 (finale): THE JÄGARSTUGA — the locked hunter's
  cabin, tarred black timber against moonlit moss and stone,
  ONE amber-lit window glowing in the dark (the beacon that
  pulls the player across the whole map). Inside: the area's
  weapon reward. The key sits on the FALLEN HUNTER near the
  cabin (corpse pickup — the story tells itself) —
  CANDIDATE for André: pack-alpha drop as the alternative.
- "Find the X key" popup + key silhouettes from 0.3.0-a work
  unchanged.

## 5. THE AREA WEAPON: JAKTARMBORST (hunting crossbow)
SILENT — a crossbow kill does NOT trigger the roar-aggro
channel: pick off a Danish patrol without waking the pack.
Slow but hard. CANDIDATE stats: one bolt kills a wolf,
cooldown ~1.5-2 s, visible bolt projectile (new flight
behavior), ammo type 5 (bolts), found in the jägarstuga.
Niche protection: the silent tool no other weapon does.

## 6. WALL THEME & DÉCOR (per-bana väggtema, cheap)
- Nature walls: mossy stone / dark trunk tone, blue-gray in
  the moonlight palette. Cabin walls: tarred black timber,
  distinct at a distance = "building, not terrain".
- DÉCOR sprites (the 0.3.0 props family): fire pools at the
  burned farms, the cabin's lit window, optional carved
  marks on trees near the cabin.
- Doors render as real gates (procedural, 0.3.0 plan); the
  forest needs almost none — the cabin door is THE door of
  the act.

## 7. MUSIC — SKOGSTEMAT (sketch locked, compose at the
   music pass)
Mixolydian, T100-110. Flute = wind through the trees,
slingrande/winding lines, and the SKOGSRÅ-LOCK motif needs
its call: a lure-note figure that answers itself. Leitmotiv
discipline: the D-F-A citadel motif is NOT declared here —
the forest hums before the war.

## 8. TECHNICAL REQUIREMENTS (for the implementation passes)
- New enemy types = register rows + procedural sprites +
  AT LEAST ONE spawn of each in maps/default.map (AGENTS.md
  rule) + probes: pack-yip wake propagation, bear windup
  gate, patrol fire gate (undetected never fires — 6M FIX 2
  applies to all new types).
- New ammo type 5 + crossbow register row + phase-23-style
  hard-locked values (balance edits force conscious probe
  edits).
- Lightmap system = new engine machinery: dt-based, the
  TIME DOCTRINE applies from birth.
- Campaign: levels.lst grows to 10 (forest maps 1-5 before
  the Danish five — the area restructure locks here).
- Riders from 0.3.0-a: restore docs/dumps/0.2.0-o_title.bmp;
  README key-legend wording (colored box -> key silhouette).

## 9. PROPOSED PASS PLAN (each pass gets its own card)
- 0.3.0-b LIGHT-ENGINE: lightmap + flicker machinery, the
  cold-blue/warm-island art direction. THINKING: high.
- 0.3.0-c FOREST-ENEMIES: wolf/bear/patrol register rows +
  procedural sprites + pack-yip + probes. THINKING: high.
- 0.3.0-d FOREST-WEAPON: crossbow register row, silent-fire
  rule, bolts. THINKING: high.
- 0.3.0-e FOREST-MAPS: the five maps + jägarstuga + wall
  theme + levels.lst. THINKING: medium.
- Music pass: composed later at the music pass with André's
  iterating ear.
