# RELEASE-BRIEF.md
## v0.1.0-beta — Henpei Game Studios första release
Order till gruv-agenten. Feel-test GODKÄNT av André 2026-11-27 ("helt ok för en v0.1.0-beta release"; svårhet noterad = 0.2.0-balance-item, ej release-blocker). Fullsviten grön: 164 PASS / 0 FAIL, commit fade532.

---

## 1. Pre-tag-checklist (allt FÖRE taggen)

- [ ] **README.md** — utkast nedan, verifiera filnamn/fakta mot repot innan commit
- [ ] **LICENSE** — GPL-3.0 (oförändrad fulltext från gnu.org)
- [ ] **LICENSE-ASSETS** — CC BY 4.0 (fulltext) + önskan-rad:
  > *"Use this music and art freely, commercially, proudly. Credit travels with it. We only ask one thing we can't legally require: don't use it for anything dishonest or hateful. The license lets you. We just hope you're better than that. — Henpei Game Studios"*
- [ ] **SPRITE-BRIEF.md** — engelsk översättning (kvar-lista från natt-passet)
- [ ] **AGENTS.md** — QTD-raden läggs in (kvar-lista från natt-passet)
- [ ] Version-sträng i källan = 0.1.0-beta (om version-flaggan finns i koden)

## 2. Tagg & release

- Tagg: **v0.1.0-beta** på main (efter fade532 eller senare grön commit)
- GitHub Release med release notes (utkast nedan)
- **Release-zip: SOURCE-ONLY** (beslut 2026-11-27): källkod + assets/banor + WAV:er + README + LICENSE-filerna. INGEN EXE (kompilering ej möjlig för stunden). Bygg-instruktioner i README är därför release-kritiska.

## 3. README-utkast (engelska, gruvan verifierar detaljer)

```markdown
# SCHLESWING
### A retro raycaster set in 1676 Skåne, during the Danish siege.
**v0.1.0-beta — Henpei Game Studios**

Skåne, autumn 1676. The Danish army is at the walls. You have a musket,
an axe, and a fortress to hold.

This beta contains the five Citadel levels: the core loop — explore,
fight, find the silver and gold keys, break the siege line.

## Build it yourself (no EXE in this release)
1. Download QB64 Phoenix Edition (free) — https://qb64phoenix.com
2. Open SCHLESWING.BAS in the editor
3. Compile (F11 / Make EXE). Done — no dependencies, no DRM, no launcher.

## What's inside
- Software raycaster written in modern QB64 BASIC
- Musket with magazine + reload cycle, axe for melee
- Enemy state machine: PATROL / HUNT / ATTACK, line-of-sight fire gate,
  and aggro-on-hit — hit a patroller from behind and it will hunt you
- Unified depth-sorted renderer (sprites, projectiles, pickups, walls)
- 164-assertion self-test suite, all green at release

## Credits (fully transparent)
- Direction, design, quality control: André Motoda
- Engine code: developed with an AI coding agent under human direction
- Music: composed by an AI composer agent, arranged and approved by ear
- The complete development log is public. We hide nothing.

## License
- Code: GPL-3.0 (see LICENSE)
- Assets & music: CC BY 4.0 (see LICENSE-ASSETS)

## Known issues (beta)
- Difficulty is unbalanced (the Danes show no mercy) — balancing pass is next
- A few self-test fixtures are timing-sensitive under heavy CPU load
- This release is source-only; binaries may follow

---
*Henpei Game Studios. Yes, "Henpei" means "flat foot" in Japanese.
Ask the captain why.*
```

## 4. Release notes-utkast (GitHub Release body)

> **SCHLESWING v0.1.0-beta** — first public release of Henpei Game Studios.
> A Wolfenstein-style raycaster in BASIC, set in 1676 Skåne: the Citadel
> beta (5 levels, musket + axe, patrol/hunt/attack AI with aggro-on-hit).
> Source-only: build with free QB64 Phoenix Edition in two clicks.
> Code GPL-3.0, assets CC BY 4.0. Full credits and dev log public.
> The Danes are hard. That is intended. The balance pass is next.

## 5. EFTER release: 0.2.0 öppnar direkt

- **Orderbricka 1:** MAP-BRIEF.md (kartmodulen, färdigspeccad — hörnminimap + M-karta)
- **Orderbricka 2:** AI-asymmetri + balans (aggro-grunden från fade532 är basen; svårhetsjusteringen hör hemma här)
- Sen: uniformsfärger, pickup-sprites, text-popups, HUD
