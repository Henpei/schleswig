KEY-PROGRESSION-1: REQUIRED KEY GATES AND PROGRESSION-AWARE MAP VALIDATION

AGENT: Claude
TYPE: LOGIC / CAMPAIGN MAP PROGRESSION
THINKING: high
REPO: Henpei/schleswig
ENGINE: QB64-PE
CANONICAL LOCAL ROOT: <repo root>
EXPECTED BRANCH: main
EXPECTED HEAD: 46c289015211cd0471d889fd4fa0c75d84d910d6
EXPECTED PARENT: f5fb566bd374d2de7c4123c804221e0f372e85ca
CARD FILE: docs/cards/KEY-PROGRESSION-1.md
MODE: One focused implementation pass. Save this card as docs/cards/KEY-PROGRESSION-1.md and append the final results to it.

1. VERIFIED IDENTITY AND PRE-FLIGHT

Andre cancelled ARSENAL-9-1-R2-CORRECT-1 before this pass. Do not resume it and do not inherit its unlimited-ammo scope.

Andre supplied fresh local git output after the cancellation:

- Branch: main.
- HEAD: 46c289015211cd0471d889fd4fa0c75d84d910d6.
- Parent: f5fb566bd374d2de7c4123c804221e0f372e85ca.
- Local main and origin/main are at the same commit.
- HEAD subject: ARSENAL-9-1-R2: WIP/RED (pre-existing failures only) - nine weapons, unlimited bag.
- Modified tracked files:
  - tools/combat_replay_test.py
  - tools/replay_test.py
- Combined unstaged diff stat: 2 files changed, 17 insertions, 7 deletions.
- No staged diff was reported.
- Untracked files:
  - docs/cards/AMMO-FULLBC-1.md
  - end
  - fel.png
  - schleswig.sav
  - tools/__pycache__/

Remote main was also verified at:
https://github.com/Henpei/schleswig/commit/46c289015211cd0471d889fd4fa0c75d84d910d6

R2 is a WIP/RED baseline, not a green release baseline.

Before editing, rerun:

git status --short --branch
git log -3 --format='%H%n%P%n%s'
git diff --stat
git diff --cached --stat

If branch, HEAD, parent or tracked state differs materially from the verified state above, STOP and report. Do not fetch, pull, reset, rebase, stash, clean or revert.

Preserve the two modified replay files byte-for-byte, unstaged. This pass must not modify them. Preserve every untracked file, especially:

- docs/cards/AMMO-FULLBC-1.md
- end
- fel.png
- schleswig.sav
- tools/__pycache__/

Record their status before and after the pass. Never stage saves, binaries, caches, logs or scratch files. Never use git add -A.

Read before editing:

- AGENTS.md
- this card
- tools/genmaps/spec.py
- tools/genmaps/generate.py
- tools/genmaps/validate.py
- maps/levels.lst
- affected maps
- the current map loader, key, door, HUD and exit code in Schleswig.bas
- current campaign and audit bot code
- current selftest map-table and progression-related probes
- current build documentation

The pushed AGENTS.md describes R2 as the previous WIP/RED pass. That is last-pass status, not permission to start another arsenal pass. Sync its Working on section to KEY-PROGRESSION-1. If the actual local AGENTS.md contains a newer competing active pass or conflicts with the verified identity, STOP and report.

Set strBuild$ to the actual parent short hash, expected 46c2890, following repository convention.

Do not apply Wizard-FPS, Agent 1676, Godot or Quake rules, assets, maps, timing or defects to Schleswig.

2. DESIGN PROBLEM

The current map rules make keys optional:

- spec.py describes locked doors as optional side-room vaults.
- validate.py requires the exit to be reachable with every door shut.
- The generator therefore places keys and locked doors outside the required progression path.

Andre's ruling is that keys must be meaningful and required where intended. This pass must change the generator, validator, affected maps and progression bots together. Changing only door interaction is insufficient.

3. LOCKED PROGRESSION CONTRACT

Use the existing bronze, silver and gold key types. Do not add new key types in this pass.

Minimum required campaign structure:

1. Keyless maps may retain an open exit and a valid speedrun route.
2. forest05 must teach one required key on the main route.
3. Every act final must have at least one required key gate on the main route:
   - forest05
   - sewers05
   - labyrinth05
   - citadel05
   - hattery01
   - labs05
   - tower01
4. These late maps must require all three key types:
   - citadel05
   - labs05
   - tower01
5. Other maps may remain keyless, contain one required key gate, or retain optional key vaults. Choose the exact per-map matrix within these minimums and document it in the card before editing.
6. Every required key must be placed on the same map as its required door and must be reachable before that door. Do not depend on key carry-over between campaign levels.
7. Optional vaults may remain as bonus rooms, but they must never be required to finish the map.
8. On a given map, use a key type either for required progression or for an optional vault, not both. Keep door semantics unambiguous.
9. Reaching the exit remains the level-completion rule. Do not introduce kill-all completion.
10. Every required key must be genuinely necessary. A required key may not be decorative, bypassable or replaceable by another key.

4. IMPLEMENTATION REQUIREMENTS

A. DATA MODEL IN spec.py

Add an explicit per-map progression definition that distinguishes:

- Required key types.
- Required main-route doors.
- Optional vault doors and their rewards.
- Keyless maps.

Update rosters and whitelists as required by the chosen matrix.

Preserve:

- The 27-map campaign order in maps/levels.lst.
- Map names, act identities and themes.
- Existing weapon types and their before-enemy placement rules.
- Existing enemy and ammo types.
- Existing campfire, torch and material-zone rules.

B. GENERATOR IN generate.py

Place required doors across genuine main-route chokepoints.

Place every required key earlier on a reachable portion of the main route.

Keep optional vaults on side branches.

Use staged placement so that:

- No key is behind its own door.
- No key is behind a later key's door.
- Every required key can be collected in a valid order.
- The exit becomes reachable after the required keys are collected.
- Optional vaults cannot block required progression.

Regenerate affected maps through the generator. Do not hand-edit generated maps. default.map may be edited only if required and explicitly documented.

Preserve enemy and ammo counts except for unavoidable relocation caused by the new gates. Report every such relocation. Do not intentionally increase or decrease difficulty in this pass.

C. VALIDATOR IN validate.py

Replace the single global rule "exit reachable with every door shut" with progression-aware validation.

Required checks:

1. On keyless maps, preserve the existing open-exit rule.
2. On required-key maps, the exit must be unreachable with the required doors shut.
3. Implement staged BFS progression:
   - Start with no keys.
   - Find reachable keys with the currently closed doors.
   - Collect reachable keys and open their matching doors.
   - Repeat until no new area becomes reachable.
4. Every required key must be reachable in a valid order.
5. The exit must be reachable after all required keys are collected.
6. Add a leave-one-key-out check for every required key:
   - Give the player every other required key.
   - Withhold the key being tested.
   - The exit must remain unreachable.
7. Optional vault doors must not be required by this progression proof.
8. No required key may be locked behind its own door or a later door.
9. All intended open areas must remain eventually reachable.
10. Report the validated key order and required-door order for every affected map.

The leave-one-key-out check is mandatory. It is the proof that each required key matters.

D. GAME CODE AND BOTS

Reuse the existing key, door, HUD and interaction systems where possible.

Verify that required doors:

- Block movement according to the existing door rules.
- Show the existing locked feedback.
- Open with the correct key and interaction input.
- Use the existing HUD key indicators.

Do not add a second parallel key system.

Update campaign and audit bots so they collect required keys and open required gates in the validated order before entering the exit.

Update selftest MapTable data and directly affected probes deliberately. Do not hide or delete failing assertions. Explain every re-pinned value.

A save-format change is not expected. If the implementation appears to require one, STOP before building and report the issue for a captain decision.

5. STRICT OUT-OF-SCOPE LIST

Do not change:

- Weapon slots, weapon roles or weapon acquisition order.
- Blunderbuss, flail or morningstar behavior.
- Weapon damage, enemy HP, cooldowns or reloads.
- Bag ammo, pickup ammo, magazines or ammo caps.
- Player movement, sprint, stamina or dodge.
- Enemy speed, density, AI, attack patterns or enemy types.
- Ammo graphics, weapon pickups or other visual assets.
- Audio.
- Unrelated bugs or test flakes.

Do not run ammo_replay_test. Its separate hold remains active.

Do not rerun known-red 15e@97, 8g@52 or 15h, and do not chase old flakes.

Fix only what this card requires. Document every other finding under DEVIATIONS and do not improvise a fix.

6. REQUIRED GATE: TARGETED PROGRESSION SMOKE

Before building, write the complete per-map key matrix and the static progression proof into the card.

Required evidence:

1. Validator OK for all 27 maps, including the new staged-progression and leave-one-key-out checks.
2. At most one canonical build:

   env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x

3. Targeted selftests for:
   - Map rosters and map-table consistency.
   - Key and door behavior.
   - Required-key progression.
   - Campaign and audit bot key collection.
   - Directly affected movement and combat smoke probes.

Select the actual phase numbers from the current source and AGENTS.md. Exclude known-red phases and the ammo hold.

4. Do not run the full selftest or replay suites in this pass. Record the remaining full-gate debt honestly.
5. Use only tools/run_isolated.py with private X11/Xvfb and a disposable save-free workdir outside the repo for game execution and captures.
6. Wayland remains disabled. Never use Andre's active desktop.
7. Capture normal-play evidence for:
   - forest05 with its single required key.
   - One all-three-key map from citadel05, labs05 or tower01.
8. Evidence must show key pickup, locked-door feedback, correct unlocking and progression toward the exit.
9. Never read or write schleswig.sav during automated runs.
10. No build or test retry loops. If a required check fails, preserve the evidence and report WIP/RED honestly.

TOKEN BUDGET: Be deliberate, plan before acting, and prefer one well-reasoned attempt over retry loops. Do not brute-force builds, map seeds or tests. If blocked, stop, document the blocker and report.

7. MANUAL ACCEPTANCE

Include exact manual steps for Andre.

Begin the manual instructions by telling Andre to back up schleswig.sav before normal play. The agent must not perform that backup or touch the save.

Manual steps must cover:

- forest05: reach the exit without the key, confirm that the required route is blocked, collect the key, unlock the route and finish.
- One all-three-key map: test each required door and confirm that every key is necessary.
- One optional vault: confirm that it remains optional and contains its bonus reward.
- One keyless map: confirm that its open-exit route still works.
- Campaign bot or normal progression through at least one complete act final.

Andre retains final visual, feel and release approval. Do not claim final acceptance.

8. COMMIT

Update:

- strBuild$
- AGENTS.md Working on: KEY-PROGRESSION-1
- AGENTS.md with the final progression matrix, validation rules and results
- docs/cards/KEY-PROGRESSION-1.md with this card and final results
- Only directly related source, generator, validator, maps, bots, probes and documentation

Make exactly one selective local commit containing only this pass's files, even if the result is WIP/RED or incomplete.

Review the cached diff before committing. Never use git add -A.

Leave these pre-existing modified files untouched and unstaged:

- tools/combat_replay_test.py
- tools/replay_test.py

Leave every protected and untracked file untouched and unstaged.

Never push. No revert, reset, cleanup or stash without separate explicit authorization.

9. REPORT

Report:

- Actual branch, HEAD before/after and parent.
- Git status before/after.
- Confirmation that the two dirty replay files and all protected files were preserved.
- The complete per-map required-key and optional-vault matrix.
- The validated key order for every affected map.
- Leave-one-key-out results for every required key.
- Exact staged files and diff stat.
- Build command, exit code, build count and full binary MD5.
- Validator result for all 27 maps.
- Targeted PASS/FAIL counts and every failure or deviation.
- Normal-play capture locations and what they prove.
- Any enemy, ammo or pickup relocation.
- Remaining full-gate debt.
- Manual captain follow-up location.
- Full commit hash and English commit message.
- Pushed: NO.

Stop after the report. Do not start another pass.

---

# DESIGN (written before any map, tool or source edit)

## Per-map key matrix

B = bronze (b / door 1), S = silver (s / door 2), G = gold (g / door 3).

| Level | Map | Required keys, in order | Optional vault |
|---|---|---|---|
| 1-4 | forest01-04 | none | none |
| 5 | forest05 | B | none (the store shed is now an open side room) |
| 6-9 | sewers01-04 | none | none |
| 10 | sewers05 | B | none (old vault is an open side room) |
| 11-14 | labyrinth01-04 | none | none |
| 15 | labyrinth05 | B | none (old vault is an open side room) |
| 16 | citadel01 | none | B |
| 17 | citadel02 | none | S |
| 18 | citadel03 | none | B and S |
| 19 | citadel04 | none | none |
| 20 | citadel05 | B, S, G | none (both old vaults are open side rooms) |
| 21 | hattery01 | B | none (old vault is an open side room) |
| 22-25 | labs01-04 | none | none |
| 26 | labs05 | B, S, G | none (old vault is an open side room) |
| 27 | tower01 | B, S, G | none |

Reasons: every map the card names gets exactly its minimum; no other map changes. On the seven gated maps the
old vault used a key type the gate now needs, so its door moves to the main route (rule 8) and the room behind
it stays, open, with its contents.

## Method

- The carved layouts stay. A separate gate pass at the end of the generator takes the old vault doors off the
  seven maps, sets gate doors across the main path and lays the keys down. The other 20 maps stay byte-identical.
- A gate = two door cells across a corridor; the rest of the corridor's width there becomes wall.
- Key n lies between gate n-1 and gate n, ONE step beside the main path: it is in plain view but has to be
  picked up on purpose, so a player can run into the locked gate without it.
- No gate splits a pack; enemies, ammo, medkits, weapons and throwables do not move.

## Static progression proof (validator output, before the build)

```
forest01: path 77
       keyless, exit open
forest02: path 88
       keyless, exit open
forest03: path 92
       keyless, exit open
forest04: path 98
       keyless, exit open
forest05: path 103
       required: key b at (30, 43) step 37 -> gate 1 step 50 -> exit step 103
       leave one out: without b: 414 cells reachable, exit NOT
sewers01: path 88
       keyless, exit open
sewers02: path 107
       keyless, exit open
sewers03: path 113
       keyless, exit open
sewers04: path 129
       keyless, exit open
sewers05: path 140
       required: key b at (19, 31) step 72 -> gate 1 step 92 -> exit step 140
       leave one out: without b: 427 cells reachable, exit NOT
labyrinth01: path 110
       keyless, exit open
labyrinth02: path 110
       keyless, exit open
labyrinth03: path 132
       keyless, exit open
labyrinth04: path 122
       keyless, exit open
labyrinth05: path 115
       required: key b at (22, 32) step 60 -> gate 1 step 89 -> exit step 115
       leave one out: without b: 756 cells reachable, exit NOT
citadel01: path 110
       optional vault 1 (key b): AA
citadel02: path 104
       optional vault 2 (key s): ABM
citadel03: path 110
       optional vault 1 (key b): ACM
       optional vault 2 (key s): AA
citadel04: path 119
       keyless, exit open
citadel05: path 110
       required: key b at (38, 43) step 23 -> gate 1 step 41 -> key s at (29, 29) step 52 -> gate 2 step 70 -> key g at (18, 13) step 79 -> gate 3 step 87 -> exit step 110
       leave one out: without b: 389 cells reachable, exit NOT, without s: 603 cells reachable, exit NOT, without g: 739 cells reachable, exit NOT
hattery01: path 118
       required: key b at (38, 32) step 44 -> gate 1 step 78 -> exit step 118
       leave one out: without b: 677 cells reachable, exit NOT
labs01: path 164
       keyless, exit open
labs02: path 156
       keyless, exit open
labs03: path 194
       keyless, exit open
labs04: path 194
       keyless, exit open
labs05: path 155
       required: key b at (15, 48) step 29 -> gate 1 step 53 -> key s at (35, 31) step 76 -> gate 2 step 93 -> key g at (55, 16) step 109 -> gate 3 step 130 -> exit step 155
       leave one out: without b: 247 cells reachable, exit NOT, without s: 588 cells reachable, exit NOT, without g: 807 cells reachable, exit NOT
tower01: path 211
       required: key b at (9, 45) step 38 -> gate 1 step 72 -> key s at (28, 17) step 103 -> gate 2 step 134 -> key g at (42, 44) step 154 -> gate 3 step 172 -> exit step 211
       leave one out: without b: 221 cells reachable, exit NOT, without s: 404 cells reachable, exit NOT, without g: 514 cells reachable, exit NOT
VALIDATOR OK
```

Negative controls, each on a changed copy in memory:

```
key behind its own gate -> REJECTED ['required keys are picked up in the order [], gates stand in the order 1', 'exit not reachable with all required keys']
hole in the gate wall -> REJECTED ['exit open without the required keys', 'gate 1 can be bypassed: exit reachable without key b']
bronze and silver swapped -> REJECTED ["required keys are picked up in the order ['2'], gates stand in the order 123", 'exit not reachable with all required keys']
silver gate missing -> REJECTED ['roster 2=0 want 2', 'doors on the map are not those of PROGRESSION']
locked door across a keyless map -> REJECTED ['roster 1=13 want 0', 'exit not reachable with the doors shut']
```

## Cells changed (old > new; everything not listed is unchanged, the other 20 maps are byte-identical)

```
forest05 [((45, 12), '1>.'), ((46, 12), '1>.'), ((31, 33), '.>#'), ((32, 33), '.>#'), ((33, 33), '.>1'), ((34, 33), '.>1'), ((33, 42), 'b>.'), ((30, 43), '.>b')]
sewers05 [((8, 22), '1>.'), ((9, 22), '1>.'), ((36, 30), '.>1'), ((19, 31), '.>b'), ((36, 31), '.>1'), ((8, 40), 'b>.')]
labyrinth05 [((11, 20), '1>.'), ((26, 20), '.>1'), ((11, 21), '1>.'), ((26, 21), '.>1'), ((22, 32), '.>b'), ((20, 45), 'b>.')]
citadel05 [((14, 6), '.>#'), ((14, 7), '.>#'), ((14, 8), '.>#'), ((14, 9), '.>3'), ((14, 10), '.>3'), ((18, 13), '.>g'), ((22, 17), '.>#'), ((22, 18), '.>#'), ((22, 19), '.>2'), ((22, 20), '.>2'), ((22, 21), '.>#'), ((22, 22), '.>#'), ((22, 23), '.>#'), ((30, 24), 'g>.'), ((45, 24), '3>.'), ((46, 24), '3>.'), ((29, 29), '.>s'), ((40, 30), '.>1'), ((41, 30), 's>.'), ((40, 31), '.>1'), ((40, 32), '.>#'), ((40, 33), '.>#'), ((40, 34), '.>#'), ((25, 43), '2>.'), ((38, 43), '.>b'), ((25, 44), '2>.')]
hattery01 [((33, 23), '1>.'), ((34, 23), '1>.'), ((38, 32), '.>b'), ((19, 37), '.>#'), ((20, 37), '.>1'), ((21, 37), '.>1'), ((22, 37), '.>#'), ((30, 38), 'b>.')]
labs05 [((36, 13), '.>3'), ((36, 14), '.>3'), ((36, 15), '.>#'), ((40, 16), '1>.'), ((41, 16), '1>.'), ((55, 16), '.>g'), ((12, 30), '.>1'), ((17, 30), 'b>.'), ((52, 30), '.>2'), ((12, 31), '.>1'), ((35, 31), '.>s'), ((52, 31), '.>2'), ((12, 32), '.>#'), ((52, 32), '.>#'), ((15, 48), '.>b')]
tower01 [((13, 14), '.>#'), ((13, 15), '.>#'), ((13, 16), '.>1'), ((13, 17), '.>1'), ((28, 17), '.>s'), ((13, 18), '.>#'), ((47, 30), '.>2'), ((48, 30), '.>2'), ((49, 30), '.>#'), ((31, 40), '.>3'), ((31, 41), '.>3'), ((42, 44), '.>g'), ((9, 45), '.>b')]
```

No enemy, ammo, medkit, weapon or throwable moved.

---

# RESULTS

Status: targeted progression gate GREEN. Full selftest and replay suites not run (card section 6.4). R2 remains a WIP/RED baseline.

- Parent 46c289015211cd0471d889fd4fa0c75d84d910d6, branch main.
- Build: `env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x`, one build,
  exit 0, MD5 c3ad172d7f30d1f4d8a0cbf878b4ca5e. Before it two syntax-only passes (`-z`, no binary) on a scratch copy.
- Validator OK, 27 maps.
- Selftests, each group once through tools/run_isolated.py (private X11, save-free copy, private /tmp per group):

| group | phases | PASS | FAIL |
|---|---|---|---|
| keys | 151, 152 | 2 | 0 |
| maps | 40, 41, 45, 89, 91, 92, 113-115, 119-122, 126-130, 149 | 103 | 0 |
| bots, walk, weapons | 22, 23, 25 | 42 | 0 |
| doors, input, movement, combat | 17, 33, 46-49, 101, 102, 135-140 | 26 | 0 |

- 26a: all 13 required gates refuse without a key and with the two other keys, open with their own.
- 26b: the audit bot walks all seven gated maps from S into the exit: b1, and b1s2g3 on the three-key maps.
- 6c-d: the campaign bot finishes 1-27 with the keys and gates of the seven maps in order, 0 test assists.

## Normal-play evidence

Real menu, real movement, E key, pickups and doors through replay mode on private X11:
- docs/dumps/KEY-PROGRESSION-1_forest05.png: gate beside its campfire; refused; key in the HUD; gate open; beyond it; MAP CLEARED.
- docs/dumps/KEY-PROGRESSION-1_citadel05.png: for bronze, silver, gold: refused; key taken; gate open.
- Telemetry, in order: forest05 NEED BRONZE KEY, GOT BRONZE KEY, DOOR OPEN, result screen. citadel05 the same for
  bronze, silver and gold, then the result screen.
- The enemies were taken off both maps in the disposable copies, so the walk shows the keys and not the fights. citadel05 then
  got the engine's four stock Danes (the citadel fill for a map without enemies): one is in the last picture.

## Re-pinned values

- MapTable: new last column (required gates); rosters and solid counts of the seven maps (doors, keys, gate walls).
  Path lengths, ammo and torch counts are unchanged.
- ExitProbe / MapCheck, phases 92, 121, 25 (6c-a) and 127: "exit open with every door shut" became "exactly the required gates of the
  table, in order, then the exit". Maps without gates are still held to the old rule.
- 6c-d: the bot no longer picks things up or fights behind closed doors by teleport. It walks the last steps to every key, gate and exit.

## DEVIATIONS AND FINDINGS

- One wrapper-path slip and one shell slip ended launches before any game started; no test was run twice.
- Two replay tokens were added for the evidence ("@x,y,deg", "!name"); replay mode only.
- Required keys moved one step beside the path. The old bronze, silver and gold keys lay ON it and were picked up by just walking.
- The former vaults of forest05, sewers05, labyrinth05, citadel05, hattery01 and labs05 are open side rooms now. Their contents are unchanged
  but easier to get. Andre may want to judge that.
- Not fixed: an enemy woken by sound behind a closed gate cannot reach the player until it opens (read from the code, not observed in play).
- Not fixed: the audit bot chases a pickup within 2 cells even when a wall makes the way long (26b takes the pickups away).
- Full-gate debt: full selftest in one run, phases not listed above, all replay suites, known-red 15e@97, 8g@52, 15h, ammo hold.

## MANUAL ACCEPTANCE (Andre)

0. Back up schleswig.sav first, for example `cp schleswig.sav schleswig.sav.bak`. Clearing a level overwrites it.
1. `./schleswig --level 5` (forest05). Follow the path past the cabin and two wolf packs to the big double gate beside a campfire.
   Press E without the key: "Find the bronze key". Look for a way round: there is none. The key lies beside the path
   between the first two packs. Take it, open the gate, finish.
2. `./schleswig --level 20` (citadel05). Press E at each gate before taking its key: bronze, then silver, then gold. Each one has to refuse. Finish.
   The same structure: level 26 (labs05) and 27 (tower01).
3. `./schleswig --level 16` (citadel01). Walk to the exit without the key: it is open. Run it again, take the bronze key, open the vault:
   two boxes of musket ammo.
4. `./schleswig --level 6` (sewers01). No key, no locked door, open exit.
5. Play levels 6-10 in a row through the act final sewers05.
