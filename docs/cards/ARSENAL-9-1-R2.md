ARSENAL-9-1-R2: CLAUDE-OWNED NINE-WEAPON ARSENAL, UNLIMITED BAG AMMO AND THROWABLES

AGENT: Claude
TYPE: Consolidated weapon systems pass, logic and graphics, explicitly authorized by Andre
THINKING: xhigh
REPO: Henpei/schleswig
ENGINE: QB64-PE
CANONICAL LOCAL ROOT: <repo root>
EXPECTED PARENT: f5fb566bd374d2de7c4123c804221e0f372e85ca
MODE: One consolidated implementation pass. Save this card as docs/cards/ARSENAL-9-1-R2.md.
SUPERSESSION: This R2 card replaces the earlier ARSENAL-9-1 R1 prompt completely. Do not use R1's fixed weapon list.

1. NON-NEGOTIABLE PRE-FLIGHT

- Read AGENTS.md, this card, the current source, build documentation, map generator and validator before editing.
- Run `git status --short --branch` and `git log -3 --oneline --decorate`.
- Expected baseline: branch `main`, HEAD `f5fb566bd374d2de7c4123c804221e0f372e85ca`, parent `0a52869f7bd3355a0b095ba9b2367d517e91605b`.
- Remote main was verified at:
  https://github.com/Henpei/schleswig/commit/f5fb566bd374d2de7c4123c804221e0f372e85ca
- Vibe could not inspect the local working tree. If branch, HEAD or tracked status differs, STOP and report the actual state.
- If the tree already contains R1 weapon work, STOP and report it. Do not layer R2 on top of R1 without captain review.
- Do not pull, rebase, reset, clean or revert.
- Preserve all user work and these protected untracked files:
  `docs/cards/AMMO-FULLBC-1.md`, `end`, `fel.png`, `schleswig.sav`.
- AGENTS.md still describes FEEL-GRAPHICS-2 as WIP/RED. Andre's newer ruling supersedes that stale status: GLOBAL-EXIT-1 and both screen streaks are closed, and FEEL-GRAPHICS is visually accepted. Sync the top matter to ARSENAL-9-1-R2 without inventing screen-streak implementation details.
- Do not run FEEL-GRAPHICS-3, PHASE-141-EXIT-1, SCREEN-STREAK-DIAG-1, the canceled ENEMY-LIFE-1 draft or R1.
- Set `strBuild$` to the actual parent short hash, expected `f5fb566`, following repository convention.
- Do not apply Wizard-FPS, Agent 1676, Godot or Quake rules, assets, maps, timing or defects to Schleswig.

2. CLAUDE OWNS THE FINAL ARSENAL AND ORDER

Andre wants nine normal weapons with a better arrangement. Claude owns the final roster, names, roles, acquisition order, slot order and key mapping.

Theme:

- Alternative-history Scania around 1676.
- Scanian guerrilla warfare, Danish occupation, Tycho Brahe, Uraniborg, alchemy and escalating madness.
- Progression may move from historically plausible to anachronistic to completely insane.
- Even the insane weapons must look like Renaissance or 1600s constructions, not modern military hardware.
- Nine is only the required count. Do not copy Quake's weapon progression or Agent 1676's roster.

Roster rules:

- Exactly nine normal selectable weapons.
- Musket and blunderbuss must not remain as two names or two registry entries for effectively the same weapon. Collapse the duplicate or replace one with a distinct theme-appropriate design.
- Morningstar/flail, hand cannon and KRUTAL are mandatory.
- Petard is only a candidate, not a locked choice.
- Claude chooses the remaining weapons and any replacements needed to reach nine.
- Every weapon needs a distinct primary role, ammunition behavior, acquisition path, viewmodel, sound and functional use path.
- No placeholder weapons and no duplicate behavior under different names.
- Report the final nine, their order and a short reason for each role.

3. UNLIMITED BAG AMMO, NORMAL WEAPON LIMITS

Separate ammunition into two explicit concepts:

- WEAPON/MAGAZINE STATE: the ammunition currently loaded in the weapon. Existing weapon and magazine limits remain.
- BAG RESERVE: spare ammunition carried by the player. Remove the gameplay maximum from this reserve.

Required behavior:

- Ammo pickups add to bag reserve without clamping to the old reserve cap.
- Do not waste pickups because an old bag maximum has been reached.
- Reload transfers ammunition from bag reserve into the weapon up to its normal magazine capacity.
- Firing consumes magazine ammunition according to the existing weapon rules.
- HUD must distinguish loaded ammunition from bag reserve and must not show a false FULL state at the old bag cap.
- Saves, loads, pickups, dev loadout and tests must use the same rule.
- Do not introduce a replacement hidden gameplay cap elsewhere.
- Use a sufficiently wide integer type and guard arithmetic overflow. Any unavoidable numeric type limit must be documented, but it must not become a new designed gameplay limit.
- Ammo scarcity may come from pickup availability, not from a bag maximum.

Tests must prove pickup beyond the old cap, several consecutive reloads, correct HUD values and save/load preservation of a large reserve.

4. MANDATORY WEAPON MECHANICS

MORNINGSTAR/FLAIL:

- Melee weapon with readable windup, strike and recovery.
- Distinct reach, viewmodel, swing and sound.
- Uses a crushing damage class.
- Effective against skeletons.

HAND CANNON:

- Retains its arcing mortar role.
- Its crushing splash is one of the two damage paths that can hurt skeletons.

KRUTAL:

- Chargeable BFG-style weapon, not a normal direct-fire rocket launcher.
- Hold fire to charge, then release a powerful visible shot or blast with large radial splash and strong boss damage.
- Prevent rapid-fire spam.
- Provide visible and audible charge, release and empty feedback.
- KRUTAL and hand cannon must have clearly different projectile behavior and feel.
- Any self-damage or knockback must be data-driven, tested and reported.
- Preserve the tower lore: KRUTAL remains Tycho's experimental weapon and the intended means to defeat him.
- Its scarcity comes from pickup availability, not a bag cap.

PETARD, ONLY IF CLAUDE SELECTS IT:

- Placeable breaching charge with short fuse, blast and limited carry count.
- Opens appropriately tagged pushwalls or locked doors.
- Never create a progression softlock.

5. THROWABLES OUTSIDE THE NINE-WEAPON REGISTRY

Implement a separate consumable system. These do not count toward the nine normal weapons:

- TORCH: throwable, dynamic light and a finite burning ground pool that damages over time.
- FIRE POT: grenade-like thrown consumable with impact blast and a finite fire area.
- QUICKSILVER POT: thrown consumable leaving a persistent but finite poison damage-over-time pool. No fire damage and no generic potion system.

Requirements:

- Data-driven impact, radius, duration and tick values.
- Delta-time-based effects.
- Visible pools, HUD counters and finite effect duration.
- Historical F=torch and G=fire pot are candidates only. Inspect current bindings and use them if free. Assign quicksilver to a free documented key.
- Determine, document and test whether the player is affected by each pool.
- Throwable carry limits are separate from the unlimited ammo-bag rule. Choose and document them explicitly.

6. SKELETON DAMAGE RULE

Implement data-driven damage classes and immunities:

- Skeletons are immune to everything except morningstar crushing melee and hand cannon crushing splash.
- Bullets, bolts, axe, fire, poison and other weapons deal zero damage.
- Where applicable, immune projectiles pass through without damage so they can hit enemies behind the skeleton.
- If a skeleton already exists, apply the rule to it.
- If none exists, add the planned LABYRINTH skeleton using existing AI foundations, a readable proportioned sprite and minimal placement for acceptance.
- No generic rectangle placeholder and no changes to unrelated enemy densities.
- Test every allowed and denied damage path, including pass-through.

7. CAMPAIGN AND SAVE INTEGRATION

- Use the map generator as source of truth.
- Place new weapons and throwables in sensible theme-appropriate existing maps and report the placements.
- Regenerate only affected maps and keep the validator green for all 27 maps.
- Do not change `levels.lst` order, map identities, enemy density or unrelated ammo pickup density.
- Follow the existing save doctrine when the registry changes. Older saves must fail loudly as incompatible where required, never silently corrupt.
- Update dev loadout for the final roster. KRUTAL must never be granted early.
- Number keys, scroll selection, HUD, pickups and tests must follow Claude's final order.

8. VISUAL AND AUDIO REQUIREMENTS

- Use the existing procedural or approved asset pipeline. No unapproved external assets.
- Give every new or replaced weapon a distinct silhouette, viewmodel, projectile or melee presentation and sound.
- Keep the Renaissance/1600s construction language even for anachronistic weapons.
- No generic rectangles or placeholder art.
- Andre retains final visual and feel approval. Do not claim final acceptance yourself.

9. TESTS AND REQUIRED GATE

Add selftests covering:

- Exactly nine normal weapons and throwables excluded from that count.
- No musket/blunderbuss duplicate behavior.
- Final selection order, HUD and functional use paths.
- Unlimited bag reserve with retained weapon/magazine limits.
- Pickup beyond the old cap, repeated reloads and save/load of large reserves.
- Morningstar, hand cannon and KRUTAL behavior and their distinct roles.
- Every throwable's arc, counter, pool, damage type and torch lighting.
- Skeleton immunities, allowed damage and projectile pass-through.
- Pickups, progression, saves and dev loadout.

Process:

- Review statically before building. Minimize builds and avoid retry loops.
- Required gate: canonical build exit 0 if achievable, validator OK for 27 maps, full selftest and all existing replay suites.
- Use `tools/run_isolated.py` with private X11/Xvfb and a save-free workdir. Wayland disabled. Protect `schleswig.sav`.
- Compare failures against the parent and label them pre-existing or new.
- Never hide known-red results or call the gate green with unreported failures.
- Capture normal-play evidence for the final viewmodels, KRUTAL, pools and skeleton interactions if supported. Otherwise mark visual evidence pending and provide exact manual steps.
- If the gate is red or incomplete, still make the selective local commit marked honestly as WIP/red and list all remaining failures.

10. COMMIT AND REPORT

- Make one selective local commit in this pass, including only this card's source, tests, documentation and required generated map changes.
- Review the cached diff before committing. Never use `git add -A`.
- Do not commit binaries, saves, scratch files or unrelated dumps.
- No push. No revert, reset or cleanup.
- Report actual branch, parent HEAD, new commit hash, final `git status`, changed files, exact test totals and every failure or deviation.
- Report the final nine weapons, their order and keys, the chosen replacement for the musket/blunderbuss duplicate, throwable keys and the exact bag-versus-magazine ammo behavior.
- Include build MD5 if available and exact manual acceptance steps.
- Stop after the report. Do not start another pass.

# RESULTS

Status: IMPLEMENTED, gate RED only on pre-existing failures (WIP / RED by the rule of section 10).
Visual and feel approval: Andre. Additional ruling by Andre during the pass: at most 3 of each throwable.

## The nine
1 AXE, 2 HUNTING CROSSBOW, 3 MUSKET, 4 MORNINGSTAR, 5 FIRE SIPHON, 6 MACHINE MUSKET, 7 HAND CANNON,
8 STORM GLOBE, 9 KRUTAL: the order in which the campaign hands them out (levels 1, 5, 11, 17, 18, 19,
22, 27). Roles and numbers: last section of AGENTS.md. The blunderbuss is gone; the FIRE SIPHON (naphtha
jet, sets enemies on fire) has its place, pickups and ammo cells.

## Placements
Throwables: torch forest03, forest05, sewers02, sewers04; fire pot sewers03, labyrinth02, citadel02,
citadel04, hattery01; quicksilver pot sewers03, hattery01, labs03, labs05. Morningstar labyrinth01. Storm
globe labs01. Sulphur labs01-05, tower01. KRUTAL flasks: 2 pickups on tower01. Skeletons: one on
labyrinth03, two on labyrinth04. Everything is placed by tools/genmaps; default.map by hand.

## Self-damage (data-driven, tested)
Cannon: full splash, 26 HP at one cell. KRUTAL: half of its damage and a push of up to one cell (7 HP and
0.6 cells at 1.4 cells). Pools hurt the player more than the enemy: 2 s in them cost 8 / 16 / 6 HP.

## Gate
- Canonical build exit 0, MD5 b7004bff4f72f3cd2a9d86b7424ca17c. Validator OK, 27 maps.
- Full selftest: 275 PASS, 1 FAIL: 15e-danish-ceiling@97 ceil=0xFF17120E, PRE-EXISTING, same value as the
  parent; it ends the run there. Phases 98-132, 134-140, 142-149 by filter: 98 PASS, 0 FAIL.
  Evidence phases 133 / 141 / 150: 1 / 3 / 1 PASS, 0 FAIL. New failures: none.
- Replay suites: reload OK, ammo OK (two runs), pickup_zorder OK. replay_test 1 FAIL and combat_replay_test
  2 FAIL, all "sprint spd=1.5" against 1.153846: PRE-EXISTING, same on the parent binary 041ee9f3.
- Evidence: docs/dumps/ARSENAL-9-1-R2_{weapons,action,world}.png are real frames posed by phase 150;
  ARSENAL-9-1-R2_normal-play.png is normal play from the real menu with real keys on a fixture map (star,
  cannon, globe, KRUTAL charge and shot, the three throws, an attacking skeleton). Not captured in normal
  play: siphon, machine musket, crossbow fire.

## Deviations
- Two canonical builds, plus one unoptimized build and one aborted attempt in scratch. The first
  canonical build drew one screen column (a local named rw overwrote RW) and blasts spared enemies in
  the same cell (LOSCheck).
- Crossbow and musket viewmodels were redrawn (Andre's permission).
- Arena: godmode moved from G to J, because G throws; N spawns a skeleton.
- Old tests that pinned the blunderbuss, the caps or the slot numbers now pin the new rules; ammo_replay and
  reload_replay were updated the same way.

## Findings, not fixed
- LOSCheck reads two points in the same cell as blocked; enemy AI still uses it unchanged.
- The sprint assertions of two replay suites are stale since WALK-1.
- The spread value of the machine musket has no effect with one ball per shot; a second copy of an owned
  weapon vanishes without a gain.
- QUICKSILVER is also the name of an older mechanic (the QTD vials); the pot is separate from it.

## Manual acceptance
1. ./schleswig --level 26 : keys 2-8, fire each; F, G, T; stand in a pool.
2. ./schleswig --level 27 : find KRUTAL, key 9, hold until the tone, release; a short press must fizzle;
   fire at a wall one cell away; then Tycho.
3. ./schleswig --level 14 : skeletons with musket and axe (nothing), then morningstar and hand cannon
   (the cannon only in the test arena, it is found later).
4. Test arena: N skeleton, J god, H refill; reload with a large bag, read the HUD.
5. CONTINUE with a save from before this pass: SAVE INCOMPATIBLE, a new game starts.
