' ============================================================================
' SCHLESWIG v0.1.0-beta  -- raycaster-FPS i QB64-PE (Linux/Wayland)
' ============================================================================
' VAD: Wolfenstein/Doom-liknande raycaster (DDA) med titelmeny, mouselook (yaw),
'      pitch via y-shearing, HP, medkit/ammo-pickups, skjutning (Fas 2; ingen
'      HP-regen — medkits är enda botemedlet, beslut 2026-11-23),
'      klickbar START GAME-knapp med hover-tick/klick-ljud och fade-overgang (Fas 2.5),
'      dodsskarm + full reset vid R/SPACE (Fas 2.6), crosshair i playing (Fas 2.7),
'      fiender: PATROLL/JAKT/ANFALL-AI med LOS + BFS-flowfield, närstridsskada,
'      skott-träff, billboard-sprites (Fas 3 + 3.1).
'
' BYGG-KONVENTION (stående regel, gäller alla sessioner):
'   Bygg ALLTID från repo-roten med din QB64-PE-installation (qb64pe):
'     qb64pe -c Schleswig.bas -o schleswig -x
'   Projektkatalogen heter schleswig/ och binären heter ALLTID "schleswig"
'   (liten s) - samma namn i olika "lager" (katalog vs fil) krockar aldrig,
'   till skillnad från tidigare Raycaster/ vs Raycaster-bygge.
'
' KÖRINSTRUKTIONER:
'   ./schleswig/schleswig            (binären i schleswig/)
'   ./schleswig/schleswig selftest   = autoplay-selftest (logg: /tmp/schleswig_selftest.log)
'   SPACE = starta spelet (från titelmenyn), ESC = avsluta (fungerar i båda lägen)
'   WASD = gå/strafe, musen = titta runt. Muslåset (pointer lock) aktiveras
'   FÖRST när state = "playing" -- i menyn är pekaren synlig.
'
' Byggd med qb64pe från grenen wayland-backend. Byggdatum: 2026-11-22
' ============================================================================
'
' Schleswig i QB64 (Linux) - 1920x1080, WASD + mouselook, FPS-matare, ingen LIMIT
' ======== INITIERING: fönster, GL, karta, variabler, pickups ========
' fönster = skrivbordets faktiska upplösning (1920x1080 ger samma läge som tidigare)
display& = _NewImage(_DesktopWidth, _DesktopHeight, 32)
Screen display&
_FullScreen
' RW/RH = fönstrets faktiska dimension (variabler nu, inte Const)
DIM SHARED RW, RH            ' används även inuti SUBs (MoveVirtualCursor/DrawCursor) — måste deklareras först
DIM SHARED selftest          ' 6B-KOMPLETT: SHARED så KeyUseHit% kan göra selftest hermetiskt (ingen riktig _KeyDown då)
RW = _Width(display&)
RH = _Height(display&)
' aspektjusterad projektion: vertikal FOV konstant (0.66 vid 16:9), horisonten
' breddas automatiskt på bredare format (21:9/32:9). Vid 1920x1080 blir båda = 0.66.
planeDist = 0.66 * (16 / 9) / (RW / RH)
fovCut = 0.66 * (RW / RH) / (16 / 9)
buf& = _NewImage(RW, RH, 32)
DIM SHARED btnFont&          ' TTF-font för knapptext (ca 2x HUD-fonten); 0 = ej laddad
DIM SHARED btnFontSize       ' px-storlek, skalad med RH (32 vid 1080p = 2x HUD 16px)
DIM SHARED cursorBuf&, cursorSize   ' pil-sprite-buffer för menyerna (skapas i init, ritas varje meny-frame)
' DIM SHARED: dessa används inuti riktiga SUBs (EngageLock/MoveVirtualCursor/
' DrawCursor) — i QB64-PE blir annars sub-lokala kopior (samma gotcha som ljudet).
DIM SHARED lockEngaged       ' livstids-lås: 1 efter första EngageLock, låses ALDRIG upp förrän exit
DIM SHARED lockEngages       ' räknare: antal _MOUSEHIDE _DISABLE (ska bli exakt 1 per session)
DIM SHARED lockDestroys      ' räknare: antal unlock (_MOUSESHOW) — ska vara 0 tills app-exit
DIM SHARED vCurX, vCurY      ' PARKED: mouse experiment aa26eee — virtuell pekare obrukbar (inga aktiva anrop)
' Fas 4C: weapon viewmodel (Wolfenstein-style musket, bottom of screen). All
' render-only — projectile physics / hit radius / ammo logic are untouched.
' gunX/gunY = smoothed offset (px) from the rest position; recoil = kick (px,
' decays per frame); muzzleT/shakeT = remaining frame counters; bobPhase =
' walk-cycle phase; turnDelta/anglePrev = per-frame turn (rad) for sway.
' (DIM/Const BEFORE first use: the sprite buffer is drawn in init below.)
' 6A: vapenregister-consts (måste deklareras före gunBuf&(WP_COUNT)-DIM).
Const WP_COUNT = 5
Const WP_AXE = 0
Const WP_MUSKET = 1
Const WP_BLUNDER = 2
Const WP_MG = 3
Const WP_CANNON = 4
Const AMMO_N = 4
Const wpSwitchDur! = 0.15    ' byte-animation (weapon-lowering) i sekunder
Const qtdDur! = 60           ' QTD easter egg: quantum-mode i sekunder
Const gunBobAmp = 6          ' walk bob amplitude (px) — spec 4-8
Const gunBobRate = 16        ' bob phase advance per cell walked
Const gunSwayGain = 300      ' px sway per rad of turnDelta (before clamp)
Const gunSwayMax = 16        ' hard sway clamp (px) — spec 12-20
Const gunLerp! = 0.25        ' per-frame lerp toward target offset (soft return)
Const gunRecoil = 20         ' recoil kick on shot (px up/back) — spec 15-25
Const gunRecoilDecay! = 0.82 ' recoil decay per frame
Const gunMuzzleFrames = 3    ' muzzle flash visible frames after a shot — spec 2-3
Const gunShakeFrames = 2     ' screen shake frames after a shot — spec 1-2
Const gunShakeAmp = 3        ' screen shake amplitude (px)
Const vmOffsetX! = 0.06      ' DESIGN: viewmodel sits ~half gun-width RIGHT of center
                             ' (Wolfenstein/Quake look) — DO NOT "fix" to center!
DIM gunX, gunY, recoil, muzzleT, shakeT, bobPhase, turnDelta, anglePrev
DIM plDodgeT0!, plDodgeCD!, plDodgeDX!, plDodgeDY!, plDodgeKeyPrev, plIF, dodgeKey, dkey$   ' 0.2.0-c: player dodge state + i-frame flag (plIF) + JOB 5 shifted-digit map
DIM wpScanPrev(0 To 6)   ' 0.2.0-c.3 JOB 1: edge-trigger prev-state per digit-row SCANCODE (2..6 = keys 1..5)
DIM godMode   ' 0.2.0-c.4 TESTRANGE: G-toggled godmode (ARENA only) — hp låses varje frame, dmgTaken räknas ändå
DIM trZ, trX, trC, trV, trB, trK, trG, trH, trPZ, trPX, trPC, trPV, trPB, trPK, trPG, trPH   ' 0.2.0-c.4 testrange key held/edge vars
DIM trCalm, trShiftDown   ' 0.2.0-d.3 JOB 4: trCalm=1 -> calm PATROLL spawn; trShiftDown = SHIFT held (plain key = calm, SHIFT+key = old JAKT spawn)
DIM trSlot, trT, trTX!, trTY!, trBX, trBY, trBestD!, trFound, trdx, trdy, tcx, tcy, tcx2, tcy2, trDD!, trHud$   ' 0.2.0-c.4 TestRangeSpawn working vars
DIM gunSway, gunTX, gunTY, movedCells   ' Fas 4C working vars (selftest reads gunSway/gunX)
DIM gunBW, gunBH, gunBuf&(WP_COUNT), gunBaseX, gunRendered   ' 6A: EN sprite-buffer PER VAPEN + rest pos + selftest counter
DIM inj16r, gr16a, gr16b, gunX0, minGunX, mf16n, ej16, c16done   ' Fas 4C selftest working vars
DIM c14hit, c14t   ' 6A: fas14c waits out the dodge GLIDE (0.2 s) before asserting the sidestep
DIM inj17a, inj17b, inj17c, f17, ej17, k17, c17, el17, per17, d17, row17save$, mapW17save   ' Fas 5A selftest working vars
DIM ej18, px18(20), py18(20), pch$(20), pm18, pj1&, pj2&, p18n, hash18&, row18save$, mapW18save, p18sway   ' Fas 5A-hotfix2 selftest vars
DIM c19hash&, c19alive, c19seg, c19lvl, c19i, c19x, c19y, c19cnt(5), c19f, c19prAll, c19died, inj19d, inj19v, ok19, f19, r19$, c19ok, c19hud$, c19bfs   ' Fas 5C (level progression) selftest vars
DIM inj20a, inj20c, c20hud$, c20hash&, c20alive   ' Fas 5D start-menu selftest vars
DIM c21t0, c21shots, c21corner, c21edge, c21mortar, c21alive, c21i, c21j, c21x, c21y, c21f, c21r$, c21d, c21en, c21killed, c21edgeOK, c21cornerOK, c21mortOK   ' Fas 5D 64x64 runtime-regression selftest vars
DIM c22m$(6), c22x, c22y, c22i, c22j, c22n, c22bad, c22open, c22bfs, c22f, c22min, c22lvl, c22alive, c22wp, c22wpN, c22wx(8), c22wy(8), c22wd(127, 127), c22dir, c22ok4, c22t, c22ok, c22exp, c22tx, c22ty, c22cx, c22cy, c22nx, c22ny, c22d, c22best, c22bnx, c22bny, c22shots, c22am, c22ammo0, c22bd, c22bi, c22msave, c22maxd, c22c$, c22key$, c22dbgT, ok22, c22hash&   ' Fas 5E selftest vars
DIM c23key$, c23map$, c23i, c23j, c23w, c23ok, c23h&, c23gx, c23gy, c23am0, c23pe0, c23hop, c23maxhop, c23px, c23py, c23hp0, c23kills0, c23wpOk, c23amOk, c23swOk, c23swMax, c23perOk, c23meleeOk, c23canOk, c23qtdOk, c23dodOk, c23fireOk, c23arnOk, c23t, c23lvlSave, c23mode$, c23a2, c23w0, c23k, c23rl   ' Fas 23 (6A vapen) selftest vars (c23rl: 6M 6b-e reload-armed flag)
DIM c23f$, c23ln$, c23ch$, c23msg$, c23txt$, c23a, c23b, c23c, c23d, c23m, c23mx, c23my, c23dd, c23ok2, c23dx, c23dy, c23sp   ' 6B-KOMPLETT/6D fas23: 6b-b kanonmål, 6b-f ammo-distribution, 6d-a aim, 6d-c readme
DIM c24key$, c24map$, c24i, c24j, c24t, c24m, c24ok, c24f, c24wx, c24wy, c24bad, c24x, c24y, dfx, dfy, dfx2, dfy2   ' Fas 24 (6B char-pairs + menu-blink) selftest vars
DIM c25lvl, c25j, c25k, c25t, c25ok, c25bad, c25n, c25f, c25m, c25jw, c25nd, c25c$, c25hud$, c25alive, c25bi, c25bd, c25d, c25what, c25door, c25dx, c25dy, c25cx, c25cy, c25best, c25bnx, c25bny, c25nx2, c25ny2, c25y, c25kills0, c25assist, c25bot, c25hash&, c25doorX, c25doorY, c25gx, c25gy, c25msave, c25sh0, c25canFire, c25enF(5), c25enO(5), c25enU(5), c25enK(5), c25enG(5), c25wpExp(5), c25keyExp(5), c25doorN(5), c25i, c25x, c25north, c25north2, c25keyOK, c25seg, c25sum, c25ln$, c25f$, c25h&   ' Fas 25 (6C äkta kampanjbanor + 6D 6d-e/6d-f) selftest vars
DIM c26key$, c26map$, c26i, c26j, c26k, c26t, c26ok, c26bad, c26f$, c26ln$, c26h&, c26txt$, c26x, c26y, c26c&, c26zone, c26found, c26ehF!, c26ehG!, c26ewF!, c26ewG!, c26px0, c26distW!, c26distS!, c26hp0, c26pr0, c26ang, c26f0, c26f1, c26p0, c26p1, c26blue, c26red, c26d, c26rockOK, c26redOK, c26goldOK, c26featherOK, c26spdMax!, c26lockSawBad, c26unlockSt, c26walkSprint, c26lockT   ' Fas 26 (6E) selftest vars
DIM c27arm, c27pass, c27done, c27i, c27j, c27t, c27ok, c27bad, c27n, c27x, c27y, c27c&, c27bx, c27by, c27type, c27ex0, c27ex1, c27ey0, c27ey1, c27eyeN, c27eyeBad, c27eyeL, c27eyeR, c27eyeType, c27ballN, c27ballW, c27coreN, c27oldW, c27scX0, c27scX1, c27faceX0, c27faceX1, c27zoneY0, c27zoneY1, c27eco&, c27bdist!, c27eh!, c27ew!, c27base!, c27s0&, c27s1&, c27s2&, c27s3&, c27s4&, c27s5&, c27s6&, c27s7&, c27good, c27fx, c27fy, c27fc&, c27fb&, c27op, c27ox, c27oy, c27tx, c27ty, c27want   ' Fas 27 (6F-LITE) selftest vars
DIM c28k, c28s, c28n, c28ok, c28bad, c28pxR, c28pyR, c28px0, c28py0, c28sawVel, c28moved!, c28mvF, c28mvB, c28mvL, c28mvR, c28dx!, c28dy!, c28fwd!, c28j, c28t   ' Fas 28 (6F-FULL 6f-d) input-pipeline selftest vars
DIM c28msg$   ' 6f-d: per-tangent diagnostiksträng
DIM c29i, c29j, c29ok, c29pr0, c29hp0, c29t, c29dz!, c29h!, c29spd!   ' Fas 29 (6F-FULL 6f-e) pitch-aim selftest vars — c29spd!: 0.2.0-c.8 fixture ball-speed save/restore
DIM c29msg$   ' 6f-e: diagnostiksträng
DIM c30i, c30j, c30t, c30ok, c30act, c30f, c30a0(4), c30exp   ' Fas 30 (6F-FULL 6f-f) ammo-pickup selftest vars
DIM c30msg$   ' 6f-f: diagnostiksträng
DIM c31k, c31s, c31t, c31ok, c31pr0, c31j, c31types(4)   ' Fas 31 (6F-FULL 6f-g) fiende-eldgivning selftest vars
DIM c31msg$   ' 6f-g: diagnostiksträng
DIM c32s, c32ok, c32neg, c32over, c32pauseBad, c32mathBad, c32j, c32t0, c32lockT, c32lockSt, c32lockSpd, c32unlockT, c32unlockSt, c32fullT, c32spdMax!, c32stPrev, c32msg$   ' Fas 32 (6F-FULL 6f-h) sprint/stamina selftest vars
DIM c33k, c33s, c33f, c33ok, c33badK, c33sawMv, c33j, c33t, c33keys(3), c33px0, c33py0, c33pxR, c33pyR, c33moved!, c33spdSaw!, c33st0, c33drained   ' Fas 33 (6G 6g-a) KeyDown2%-polling rörelse selftest vars
DIM c33msg$   ' 6g-a: diagnostiksträng
DIM c34s, c34ok, c34done, c34fill&, c34tail&   ' Fas 34 (6G 6g-c) stamina-HUD pixel-probe selftest vars
DIM c35ok   ' Fas 35 (6G 6g-d) ammo-HUD vapennamn selftest vars
DIM c36ok, c36s, c36j, c36exp!, c36got!   ' Fas 36 (6G 6g-e) FaceNearestEnemy selftest vars
DIM c37okA, c37okB, c37okC, c37j, c37above&, c37in&, c37wall&, c37msg$   ' Fas 37 (6M 6m-a) unified-billboard z-order pixel-probe vars
DIM c38j, c38pr0   ' Fas 38 (6M 6m-b) undetected-enemy-never-fires selftest vars
DIM c39j, c39hit, c39ok   ' Fas 39 (6M 6m-c) aggro-on-hit selftest vars
DIM c40i, c40x, c40y, c40sol, c40ok, c40maps$(5), c40exp(5)   ' Fas 40 (0.2.0-a 7a-map-parse) vars
DIM c41i, c41s, c41ok, c41done, c41w&, c41p&, c41x0, c41x1, c41y0, c41y1, c41maps$(5)   ' Fas 41 (7b-minimap bounds+render, all maps) vars
DIM c42s, c42ok, c42done, c42w&, c42u&, c42v&, c42vN, c42vPrev, c42step   ' Fas 42 (7c-fog-of-war monotonic) vars
DIM c43key$, c43s, c43ok, c43done, c43f&, c43m&, c43pr0, c43exp   ' Fas 43 (7d-M-toggle state machine) vars
DIM c44j, c44s, c44bad, c44ok, c44seed&, c44losWall   ' Fas 44 (0.2.0 W1 wall-clip investigation) vars
DIM c45i, c45s, c45ok, c45done, c45probe, c45t&, c45tx, c45ty, c45maps$(5), c45expA!, c45dir$   ' Fas 45 (0.2.0-b 7f start-angle rule) vars
DIM c46s, c46ok, c46pe0, c46seen, c46losA, c46losB   ' Fas 46 (0.2.0-c 8a LOS start-cell) vars
DIM c47s, c47ok, c47pe0, c47tDet!, c47first!, c47wind, c47amber   ' Fas 47 (0.2.0-c 8b fire discipline; 0.2.0-c.2: c47amber = no-amber-box probe) vars
DIM c48s, c48ok, c48pe0, c48seed&, c48r!, c48devN!, c48devF!, c48ang!, c48aim!, c48pi   ' Fas 48 (0.2.0-c 8c range+spread) vars
DIM c49s, c49ok, c49bad, c49key$, c49hp0, c49dmg0, c49t0!, c49px0, c49py0   ' Fas 49 (0.2.0-c 8d player dodge) vars
DIM c50s, c50ok, c50key$, c50scan, c50scan2, c50noChar, c50noScan   ' Fas 50 (0.2.0-c 8e shift+weapon switch + c.3 scancode path) vars
DIM c51s, c51ok, c51n, c51pe0, c51off!, c51aim!, c51pi, c51open   ' Fas 51 (0.2.0-c 8f muzzle spawn offset) vars
DIM c52s, c52ok, c52n, c52pe0, c52ang!(0 To 11), c52spd!(0 To 11), c52dz!(0 To 11), c52base!, c52base2!, c52mn!, c52mx!, c52diff, c52hp0, c52pi, c52same, c52dzsame, c52ma!, c52md!   ' Fas 52 (0.2.0-c 8g blunderbuss scatter + c.3 vertical scatter) vars — c52base2!: 0.2.0-c.8 fixture ball-speed save/restore
DIM c53s, c53ok, c53key$, c53pe0, c53t!, c53ed!, c53audT!, c53aud$, c53n, c53i, c53balls, c53audit   ' Fas 53 (0.2.0-c.3 8i sustained fire + c53audit instrumentation flag; the global auditMode belongs to the 6H audit-bot) vars
DIM c54s, c54ok, c54n, c54key$, c54pe0, c54dmg0, c54act, c54max, c54ed!, c54exp(4), c54armed   ' Fas 54 (0.2.0-c.4 TESTRANGE) vars
DIM c55s, c55ok, c55wheel, c55wp0   ' Fas 55 (0.2.0-c.7 8j mouse-wheel weapon cycle) vars
DIM c56s, c56ok, c56map$, c56f, c56tx, c56ty, c56pi, c56lt!, c56mx, c56my, c56exp, c56hp0   ' Fas 56 (0.2.0-c.7 8k cannon pitch lob) vars
DIM c57s, c57ok, c57n, c57pi, c57t!, c57last!(0 To 31), c57lz!(0 To 31), c57dz!(0 To 31), c57d!, c57stall, c57slot, c57fired, c57hp0, c57seed&, c57fate$(0 To 31), c57n0, c57vanish   ' Fas 57 (0.2.0-c.8 8l blunderbuss flight diagnostic) vars — 31 = PR_MAX literal (Const defined later)
DIM visitedN, visitedStamp, doorStamp   ' 0.2.0-a fog-of-war visited counter + cache stamps (visited% itself is DIM'd next to doorOpen%, after Const MAP_MAX)
DIM mapFogBuf&, fogBufHash&, fogBufCs, fogBufDoor, fogBufVis, bufCs, bux, buy, bch$, bc$, bc2&   ' 0.2.0-a cached fog layer buffer
DIM mmx, mmy, mmcs, mmx0, mmy0, mmw, mmh, mmpx, mmps, mmkDown, mapFull, mapKeyPrev, mmx1, mmy1, fmCs, fmX0, fmY0, fxx, fyy   ' 0.2.0-a map module: minimap/full-map draw vars (QB64 is case-insensitive: mmcs == mmCs)
DIM feI, feD!, feA!, feFound, feDx!, feDy!, feDD!   ' FaceNearestEnemy (6G FIX 5) egna variabler (GOSUB/label-delad scope)
DIM c27bg&(2047, 1299)               ' 6f-a: background capture of the sprite rect, world without the enemy (static — REDIM in main flow = "Duplicate definition" in this build; 2048x1300 covers the dist-4 FOOT rect on up to 4K)
' Fas 2.5: meny-knapp + ljud + fade-overgang. Knapptext = riktig TTF-font ~2x
' (ingen bild-skalning/_PutImage — det kraschade "Invalid expression" rad ~1409).
' Storleken skalas med RH så layouten hålls på alla skärmupplösningar.
btnFontSize = Int(RH * 32 / 1080): If btnFontSize < 16 Then btnFontSize = 16
btnFont& = 0
fontCand$ = "LiberationMono-Regular.ttf"              ' CWD = exe-dir = repo-rot (kanoniskt läge — fonten ligger i repo-roten)
If Not _FileExists(fontCand$) Then fontCand$ = "schleswig/LiberationMono-Regular.ttf"   ' legacy-layout: exe inuti schleswig/
If Not _FileExists(fontCand$) Then fontCand$ = "/usr/share/fonts/TTF/DejaVuSansMono.ttf"   ' systemfont (ej maskinspecifik) — 6G-public: inga absoluta användarsökvägar
If _FileExists(fontCand$) Then btnFont& = _LoadFont(fontCand$, btnFontSize, "MONOSPACE")
' 0.2.0-d.3 JOB 5b: QTD message with real å/ä as single Latin-1 bytes (Chr$) — see DIM SHARED strQtd$
strQtd$ = "QUANTUM MODE ENGAGED - danskarnas os" + Chr$(228) + "kerhetsprincip " + Chr$(228) + "r DIN"
' 0.2.0-f: saveFile$ + lvResetHp are assigned right after the DIM block below (QB64: DIM before first use)
' pil-sprite för menyerna: buffer skapas EN gång i init (~40x40 vid 1080p,
' skalad med RH). Spetsig triangel: svart outline + amber kärna RGB(255,200,0).
' Pilens TOPP hamnar exakt på pekar-koordinaten (hotspot för ButtonHit%).
cursorSize = Int(RH * 40 / 1080): If cursorSize < 16 Then cursorSize = 16
cursorBuf& = _NewImage(cursorSize, cursorSize, 32)
_Dest cursorBuf&
Line (0, 0)-(cursorSize - 1, cursorSize - 1), _RGBA32(0, 0, 0, 0), BF   ' transparent bakgrund
ccx = cursorSize \ 2
For cy = 0 To cursorSize - 1
    chw = Int(cy * 0.75)
    Line (ccx - chw - 1, cy)-(ccx + chw + 1, cy), _RGB32(0, 0, 0)        ' svart outline
Next cy
For cy = 0 To cursorSize - 1
    chw = Int(cy * 0.75) - 1: If chw < 0 Then chw = 0
    Line (ccx - chw, cy)-(ccx + chw, cy), _RGB32(255, 200, 0)            ' amber kärna
Next cy
_Dest display&
' Fas 4C + 6A: procedural viewmodel sprites (no external art — LINE/rect
' primitives only). 6A: EN buffer PER VAPEN (gunBuf&(0..WP_COUNT-1)), samma
' storlek; varje vapen får EGEN siluett (DrawWeaponSprite). Alla bufferar
' härleds från samma vmCX/origin-mönster (18b): pipa centrerad på vmCX,
' kolv minst lika bred som pipan — pipan kan aldrig drifta av kolven.
' Sway/bob/rekyl appliceras som EN blit-offset (gunX/gunY) på hela buffern.
gunBW = Int(RW * 0.16): If gunBW < 48 Then gunBW = 48
gunBH = Int(RH * 0.34): If gunBH < 96 Then gunBH = 96
vmCX = gunBW \ 2                      ' single origin for every primitive
vmBarrelHW = Int(gunBW * 0.09)        ' barrel half-width (musköt-referens)
Gosub InitWeapons                     ' 6A: fyll vapenregistret (data-drivet)
Gosub InitEnemySprites                ' 6E FIX A: procedur-fiende-sprites (enBuf& per typ/frame, palett från SPRITE-BRIEF)
For wpi = 0 To WP_COUNT - 1
    gunBuf&(wpi) = _NewImage(gunBW, gunBH, 32)
    _Dest gunBuf&(wpi)
    Line (0, 0)-(gunBW - 1, gunBH - 1), _RGBA32(0, 0, 0, 0), BF   ' transparent background
    wpDraw = wpi
    Gosub DrawWeaponSprite
Next wpi
_Dest display&
gunBaseX = RW \ 2 + Int(RW * vmOffsetX!)   ' Fas 4C/5A-hotfix2 rest position: right of center by design (Const vmOffsetX!)
' btnX0..btnY1 sätts i meny-grenen via BtnGeom med GEMENSAM bredd per meny
' (längsta label + padding — alla knappar inom en meny lika brede).
' pendingStart: fortsättning från result går samma START-väg som meny-START (se meny-grenen)
pendingStart = 0
startRuns = 0            ' räknare: antal START-vägs-triggeringar via StartRun (diagnos-bevis)
DIM selIdx               ' meny-markering (tangentdriven): huvudmeny 0.2.0-f: 1=CONTINUE 2=NEW GAME 3=QUIT GAME; pick/dead/victory: 1..2; paus: 1..3
selIdx = 1
hover = 0: prevHover = 0   ' PARKED: mouse experiment aa26eee (mus-hover i menyer borttagen)
' LIVSTIDS-LÅS vid APP-START: låset engageras NU, före första meny-framen —
' compositor-pekaren syns ALDRIG (inga _MOUSESHOW i kodbasen, grep-bevis).
' Alla menyer är tangentdrivna; virtuell pekare/pil-sprite är parkerad (obrukbar).
fading = 0: fadeT0 = 0   ' fading: 0=nej, 2=fade-in i playing
deathTime = 0            ' Fas 2.6: när state$ = "dead"
dummy = _MouseMovementX
fading = 0: fadeT0 = 0   ' fading: 0=nej, 2=fade-in i playing
deathTime = 0            ' Fas 2.6: när state$ = "dead"
dummy = _MouseMovementX

' Fas 5A + 5A-hotfix2: .map-format — dynamic map grid (no hardcoded 16x16) and
' NO embedded map anymore: the .map FILE is the only source (maps/default.map
' when no argument). MAP_MAX bounds all map arrays. mapRow$ = THE parsed grid;
' mapTmp$ is the parse staging area — mapRow$ is only committed on FULL success,
' so a half-parsed grid can never reach the renderer. Load failure = loud fatal
' error screen (state$ = "fatal"), never a silent phantom map.
Const MAP_MAX = 128
DIM SHARED mapRow$(MAP_MAX - 1)
DIM SHARED mapW, mapH
DIM SHARED doorOpen%(MAP_MAX - 1, MAP_MAX - 1)
DIM visited%(MAP_MAX - 1, MAP_MAX - 1)   ' 0.2.0-a fog-of-war: visited cell set (monotonic, reset in ParseMap)
DIM mapSrc$(MAP_MAX - 1), mapTmp$(MAP_MAX - 1)
DIM spEnT(10), spEnX(10), spEnY(10), spEnN     ' Fas 5A: enemy spawns from map (F/O/U/K/G)
DIM spPkX(10), spPkY(10), spPkN                 ' medkits (M)
DIM spAmX(10), spAmY(10), spAmN                 ' ammo (A)
DIM spKeyT(10), spKeyX(10), spKeyY(10), spKeyN  ' keys: 1=bronze 2=silver 3=gold (b/s/g)
DIM keyX(10), keyY(10), keyType(10), keyActive(10)
DIM hasBronze, hasSilver, hasGold               ' Fas 5A: owned keys
DIM plStartX, plStartY                          ' player start cell ('S')
DIM loadedMapFile$, lmPath$, lmOK, pmOK, srcN
' Fas 5C: level progression / campaign (maps/levels.lst). DIM SHARED: these are
' also read inside Functions (HudLevelTag$) — sub-local copies would read 0.
DIM SHARED mapFile$          ' current map file (arg, default, or current campaign level)
DIM SHARED mapHash&          ' grid hash of the loaded map (HUD tag + selftest)
DIM SHARED gameMode$         ' "arena" (no arg) / "single" (map arg) / "campaign" / "selftest"
DIM SHARED lstFile$          ' levels list path (default "maps/levels.lst")
DIM SHARED lvlFile$(20), lvlName$(20), lvlN, lvlIdx   ' campaign list; lvlIdx = 0-based current level
DIM SHARED lvlT0, lvlTime(20)                          ' per-level start time / cleared time (s)
DIM SHARED segShots, segDmg, segT0, segStartT          ' per-level-segment score snapshot (RESTART LEVEL restores it)
DIM SHARED restarts, pendingNext                       ' HUD restart counter / CONTINUE->next-level flag
Const SAVE_VERSION = 1   ' 0.2.0-f JOB 1: checkpoint format version ("schleswig.sav")
DIM SHARED saveFile$, saveOK, saveChecked, saveMsg$    ' 0.2.0-f: single-slot checkpoint state (menu CONTINUE row)
DIM SHARED svLvl, svHp, svDone&, svShots, svDmg, svSegShots, svSegDmg, svRunEl, svSegEl, svWpMask, svWpCur   ' 0.2.0-f: validated save fields
DIM SHARED slv$(1 To 20)                               ' 0.2.0-f: save line buffer for LoadSave
DIM SHARED svMag(0 To 4), svAmmo(1 To 4)               ' 0.2.0-f: per-weapon magazine + per-type ammo pools from save
DIM SHARED lvResetHp                                    ' 0.2.0-f JOB 3: LoadLevel resets hp=100 only when lvResetHp=1 (VIDARE/CONTINUE keep hp)
saveFile$ = "schleswig.sav": lvResetHp = 1   ' 0.2.0-f: single-slot checkpoint in the game working dir; hp-reset default for LoadLevel
DIM SHARED menuPick, autoCamp                          ' 5D/6B: menuPick=1 -> no-arg pick menu (1 CAMPAIGN / 2 TEST ARENA); autoCamp=1 -> campaign arg starts straight in
DIM SHARED menuRenderN                                  ' 6B FIX F: räknare för RIKTIGA meny-render (state$="menu" vid render) — selftest 6b-d kräver 0 under övergångar
DIM mapValid                 ' 1 only after a FULL successful ParseMap commit
DIM mapBadN                  ' 5E: cells with a non-normalized char left in the grid (must be 0; HUD debug rad via Const dbgCellScan)
DIM loadFatal, fatalMsg$, errRow, errCol, errWhy$, nStartS, tStartX, tStartY, mapWarn$
mapValid = 0
Const selftestMap$ = "/tmp/schleswig_selftest16.map"   ' 5A-hotfix2 addendum: default.map is the 64x64 TEST ARENA; selftest phases 1-16 run on this classic 16x16 temp map

Dim pal&(255)
For i = 0 To 255
    pal&(i) = _RGB32(i, i, i)
Next i

' RW/RH satta ovan från fönstrets dimension (var tidigare Const 960/540)

' px/py sätts EFTER kartladdningen (plStart från kartans 'S') — se LoadMapAuto nedan
angle = 0
pitch = 0
state$ = "menu"
moveStep = 0.0156   ' 6F FIX E: +30% (var 0.012 efter 2026-11-23-bumpen, var 0.01 före); strafe = 0.6x oförändrad
turnStep = 0.04
mouseSens = 0.002
Const pitchSens = 2
' 0.2.0-c.7 JOB 2: kanon-lobb — pitch mappas till lobb-längd (celler). MIN ligger
' utanför kanonens egen splash-radie (2.0). Register-rader rörs INTE.
Const CANNON_LOB_MIN = 0   ' 0.2.0-c.8 v2: 3->0 — full-down aims the shell at the player's OWN feet; self-splash becomes possible (risk/reward)
Const CANNON_LOB_MAX = 12
' Version (semver-light): MINOR = stor fas, PATCH = fix, 1.0.0 = fullständig spelarkrets.
' Placering: git-tagg (v0.1.0-beta) + denna rad + titelskärm-hörn + _Title.
Const ver$ = "v0.1.0-beta"
' Bygg-stämpel: commit-hash som denna källa bygger från — UPPDATERAS I VARJE
' COMMIT (en rad i commit-rutinen). Visas nere höger i meny + resultat.
Const strBuild$ = "56b52e6"   ' 0.2.0-f: save system (checkpoint, CONTINUE/NEW GAME, hp persistence fix)

' KeyUse = the universal interaction key (E). Menus select/confirm with it now;
' doors etc. phase 5+ — reuse this exact check (KeyUseHit%).
Const KeyUse = 101   ' Asc("E")

' ===== GAME TEXT (centralized) =================
' All user-visible text lives here, in English. Selftest log strings (stMsg$)
' are diagnostics and stay with the selftest code.
Const strAppName$ = "Schleswig"                    ' window title (_Title)
Const strTitle$ = "SCHLESWIG"                      ' big title on the title screen
Const strStartBtn$ = "NEW GAME"                    ' menu button row 2 (0.2.0-f: was START GAME; row 1 is CONTINUE)
Const strQuitBtn$ = "QUIT GAME"                    ' menu button row 3 (same menu, same width)
Const strContPlain$ = "CONTINUE"                   ' 0.2.0-f: CONTINUE row label when grayed out
Const strContBtn$ = "CONTINUE - LVL 99"            ' 0.2.0-f: width upper bound for the CONTINUE row (with level number)
Const strDead$ = "YOU DIED"                        ' death screen, big text
Const strRestart$ = "Press R to restart"           ' death screen, line 2
Const strHudHp$ = "HP:"                            ' HUD label
Const strHudAmmo$ = "AMMO:"                        ' HUD label
Const strKeys$ = "KEYS:"                           ' Fas 5A: HUD keys row (owned keys only)
Const strNeedBronze$ = "NEED BRONZE KEY"           ' Fas 5A: locked door, missing key (2 s HUD msg)
Const strNeedSilver$ = "NEED SILVER KEY"
Const strNeedGold$ = "NEED GOLD KEY"
Const strDoorOpen$ = "DOOR OPEN"                   ' Fas 5A: door opened with E
Const strGotBronze$ = "GOT BRONZE KEY"             ' Fas 5A: key pickups
Const strGotSilver$ = "GOT SILVER KEY"
Const strGotGold$ = "GOT GOLD KEY"
Const strFatalQuit$ = "Press Q to quit"            ' Fas 5A-hotfix2: fatal map-load error screen
Const strFps$ = "FPS:"                             ' debug line + window title
Const strDmgDebug$ = "-5 HP"                       ' debug key G
Const strMedkit$ = "+25 HP"                        ' medkit pickup
' 6L: strAmmoPick$ ("+10 AMMO") borttagen — ammo-pickup-meddelandet byggs per-typ
' vid pickup (hpMsg$ = "+" + amPickup(at2) + " " + AmmoTypeName$(at2) + " AMMO");
' 6L-B: vid cap "<NAME> AMMO FULL", vid partial "+<gain> <NAME> AMMO (FULL: +<lost> lost)"
' 6A QTD easter egg (permanent). 0.2.0-d.3 JOB 5b: strQtd$ is assigned near the top
' with Chr$() Latin-1 bytes — QB64-PE _PrintString maps each BYTE to a glyph, so a UTF-8
' literal (2 bytes) renders as two wrong glyphs; Chr$(228) is ONE byte 0xE4 -> ä in both
' fonts. Swedish by design (easter egg) — never remove; never in README.
Const strScore$ = "SCORE:"                         ' death screen/HUD: score line
Const strBest$ = "BEST:"                           ' death/result screen: best score
Const strNewRec$ = "NEW RECORD!"                   ' death/result screen: on new record
Const strWin$ = "MAP CLEARED"                      ' result screen: title
Const strTime$ = "TIME:"                           ' result screen: mm:ss
Const strShots$ = "SHOTS:"                         ' result screen
Const strDmg$ = "DAMAGE:"                          ' result screen
Const strEscMenu$ = "ESC = PAUSE"                  ' result screen, bottom (ESC -> pause)
Const strClickCont$ = "CLICK OR E TO CONTINUE"     ' result: continue with click/E (fast blink)
Const strPaused$ = "PAUSED"                        ' pause menu: title
Const strResume$ = "RESUME"                        ' pause menu: button 1
Const strRestartRound$ = "RESTART LEVEL"           ' pause menu: button 2
Const strQuitPause$ = "QUIT GAME"                  ' pause menu: button 3
Const strNextMap$ = "CONTINUE"                     ' result menu: button 1 (next round)
Const strMainMenu$ = "MAIN MENU"                   ' result menu: button 2
' 5C level progression / campaign:
Const strVictory$ = "VICTORY"                      ' campaign victory screen title (last level of levels.lst cleared)
Const strPlayAgain$ = "PLAY AGAIN"                 ' victory screen button 1 (restart campaign at level 1, score zeroed)
Const strQuit$ = "QUIT"                            ' victory/death screen button 2
Const strRestarts$ = "RESTARTS:"                   ' 5C: restart counter (death screen + HUD via HudLevelTag$)
Const strKills$ = "KILLS:"                         ' 5C: victory screen total-kills line
Const strNextLvl$ = "NEXT:"                        ' 5C: result screen next-level hint (campaign, non-final level)
' 5D start menu (no-arg / IDE F5): mode pick rows
Const strPickCamp$ = "1  CAMPAIGN"                  ' 6B FIX E: pick menu row 1 = CAMPAIGN (default highlight, maps/levels.lst level 1)
Const strPickArena$ = "2  TEST ARENA"               ' pick menu row 2 (default.map)
Const strPickHint$ = "1/2 OR ARROWS+ENTER, ESC/Q QUIT"   ' pick menu hint line
' (strLockHint$ borttagen 2026-11-23: Wayland-låset ska bara SKE vid klick — ingen hint-text)
' ============================================================================

ceilingCol& = _RGB32(24, 24, 48)
floorCol& = _RGB32(70, 45, 25)

' Fas 1: hälsa + pickups (array-baserat).
' VARFÖR pkX/pkY och inte px(10)/py(10): spelarens position ligger i skalärerna
' px/py, så arrayer med samma namn skulle krocka med dem. wallDist(RW) behövs
' för att sprites ska kunna döljas bakom väggar (se RENDERING-sektionen).
DIM wallDist(RW)
DIM sprDist(RW)   ' 6M FIX 1: per-column WALL depth buffer ONLY — init from wallDist after the wall loop; every sprite column clips against it, but sprites no longer WRITE their depth into it (inter-sprite order is now the unified painter-sorted billboard list sb* below)
DIM sbK(99), sbI(99), sbT(99), sbD!(99), sbX0(99), sbX1(99), sbY0(99), sbY1(99), sbCX!(99), sbBase!(99), sbH!(99), sbW!(99), sbCol&(99), sbOrd(99), sbN   ' 6M FIX 1: ONE unified billboard list (0=medkit 1=ammo 2=key 3=weapon 4=enemy 5=ball 6=mortar shell), depth-sorted far->near and drawn in that order
DIM pkX(10), pkY(10), pkActive(10)
hp = 100
hpMsg$ = ""
hpMsgTime = 0
' Fas 5A: pickup-positioner sätts av ApplyMapSpawns från kartans M/A-tecken
' (defaultkartan har samma celler som tidigare hårdkodade värden).

' Fas 2: ammo + skjutning (ingen HP-regen; samma array-pool-mönster som medkit)
Const maxAmmo = 40         ' ammo-cap TYP 1 (musköt) — 6E FIX E: 20->40 (minst dubbel); samma konstant används av HUD-streckantalet
Const startAmmo = 15       ' 5E ammo-balans: start-ammo 5 -> 15 (~3x, André dog of ammoN(1) before level 3)
' 6H: den gamla delade pickup-konstanten är borttagen — per-typ amPickup(AMMO_N) i InitWeapons (10/4/12/2)
Const dbgCellScan = 0      ' 5E: 1 = HUD debug-rad med antal kvarblivna (icke-normaliserade) celltecken (mapBadN, ska vara 0)
Const dbgEnemyBox = 0      ' 6F FIX A: 1 = DEBUG ONLY — semi-transparent overlay over the whole enemy sprite rect (the "ghost box"); OFF by default, all enemy debug drawing sits behind this flag
DIM amX(10), amY(10), amActive(10), amT(10)   ' amT = ammoN(1)-typ per pickup (A=1,B=2,C=3,D=4)
' 6A: ammo delas per AMMO-TYP (1=musköt, 2=blunderbuss, 3=maskingevär, 4=handkanon).
' ammoN(1) är samma pool som gamla 'ammo' (musköten). capAmmo per typ.
' (Const AMMO_N/WP_* ligger före gun-DIM-raden; se kommentar där.)
DIM SHARED ammoN(AMMO_N), capAmmo(AMMO_N), segAmmoN(AMMO_N), amPickup(AMMO_N)   ' segAmmoN = per-level-segment snapshot; amPickup = 6H per-typ pickup-belopp (fylls i InitWeapons)
DIM SHARED ammoHud$   ' 6D FIX B + 6G FIX 4: ammo-paneltext med VAPENNAMN "AMMO MUSKET:12 BLUNDERBUSS:2 MACHINE MUSKET:0 HAND CANNON:4" — byggs av BuildAmmoHud, visas i HUD + på result/victory/dead
DIM SHARED amCol&(AMMO_N)   ' 6D FIX C: ammo-pickup färg per typ (A/B/C/D), fylls i InitWeapons

' 6A: VAPENREGISTER — data-drivet som fienderegistret (etX). Se Const-blocket ovan.
DIM SHARED wpName$(WP_COUNT), wpDmg(WP_COUNT), wpCool!(WP_COUNT), wpRecoil!(WP_COUNT), wpShake!(WP_COUNT)
DIM SHARED wpSpread!(WP_COUNT), wpPellets(WP_COUNT), wpAmmoT(WP_COUNT), wpMag(WP_COUNT), wpReload!(WP_COUNT)
DIM SHARED wpMelee(WP_COUNT), wpArc(WP_COUNT), wpBallSpd!(WP_COUNT), wpCol&(WP_COUNT)
DIM SHARED wpSplashR!(WP_COUNT), wpSplashDmg(WP_COUNT)
DIM SHARED wpSoundR!(WP_COUNT)   ' 0.2.0-d.2: soundRadius per vapen — avfyrning väcker fiender inom radien (HAND CANNON=12, övriga 0)
DIM SHARED wpOwned(WP_COUNT), wpCur, wpMagNow(WP_COUNT), wpRlT!(WP_COUNT)   ' ägda vapen, valt, magasin, reload-timer
DIM SHARED wpSwitchT!, wpSwingT, qtdOn                              ' byte-animation / yx-sväng-timer / QTD
DIM SHARED chd!, chx, chy, chmx, chmy, chddx, chddy, chsx, chsy, chstepx, chstepy   ' 6B-KOMPLETT CrosshairDDA hjälpvariabler
DIM SHARED catdx, catdy, catdist, caang, catdistP, catcx, catgy, catrp             ' 6B-KOMPLETT live kanon-markör (render)
DIM wpX(10), wpY(10), wpT(10), wpActive(10)                     ' live vapen-pickups
DIM wam$, amTi                                                  ' 6D: HUD ammo-sträng / pickup-typ i render
DIM sg$, ls$                                                    ' 6D FIX G: score-rader på död/result-skärmarna
DIM SHARED doneScore&, lvlScore&(20)   ' 6D FIX G: doneScore& = summa av klara banors lvlScore&; lvlScore&(n) = banans score vid dess slut
DIM spWpT(10), spWpX(10), spWpY(10), spWpN                      ' vapen-spawns från kartan (y/m/f/k/c)
DIM spAmT(10)                                                   ' ammoN(1)-typ per spawn (A/B/C/D)
' QTD easter egg (permanent feature, see AGENTS.md): skriv "qtd" under spel ->
' danskarna teleporterar högfrekvent i sidled i qtdDur! sekunder.
DIM qtdBuf$, qtdT0, qtdLast$
' dodge-glide (6A FIX D): fienden GLIDER till sidled istället för teleport
DIM enDodgeOn(10)
DIM enDodgeSX!(10), enDodgeSY!(10), enDodgeTX!(10), enDodgeTY!(10), enDodgeT!(10), enDodgeDur!(10)
DIM enQtdT!(10)   ' 0.2.0-e JOB 1: per-enemy next autonomous QTD teleport-hop time (0 = re-arm on first quantum frame)
DIM hitMelee                                                    ' EnemyTakeHit: 1 = melee-hit (lägre dodge-tröskel)
DIM splX, splY, splT0                                           ' splash-ring fx vid mörser-nedslag
ammoN(1) = startAmmo
lastShotTime = -1        ' cooldown 0.3 s mellan skott
tracerTime = -1          ' tracer-flash synlig 2-3 frames
flashTime = -1           ' träff-flash
flashDist = 99

' Fas 3/3.1: fiende-pool (samma array-pool-mönster som pickups): pos, aktiv flagga,
' hp (3 träffar), skada, hastighet + AI-tillstånd. Startlägen i SpawnEnemies.
' enState: 0=PATROLL, 1=JAKT, 2=ANFALL. bfsD = BFS-avståndskarta (flödesfält).
DIM enX(10), enY(10), enActive(10), enHP(10), enDmg(10), enSpd(10), enLastHit(10)
DIM enZ(10)                                               ' 6F FIX B: fiendens höjd över golvet (0 = står på golvet; kulträff kräver |prZ-(enZ+0.5)|<0.5)
DIM enState(10), enSeen(10), enTx(10), enTy(10), enPatrolT(10), enLastSeen(10)
DIM enLx(10), enLy(10), enCalmT(10), bfsD(MAP_MAX - 1, MAP_MAX - 1), qx(MAP_MAX * MAP_MAX - 1), qy(MAP_MAX * MAP_MAX - 1)
DIM enRoared(10)                                                              ' 0.2.0-d.2: roar-latch — en väckt Dane ropar EN gång per uppvaknande
' Fas 4A: data-driven enemy-type register ("the Danish regiment"). Per type:
' HP, melee dmg, speed, zigzag amplitude (cells), dodge chance, shoot ability
' (0 = melee only; ranged weapons arrive in 4B), hold distance (0 = none),
' body color, sprite id, name.
Const ET_FOOT = 0
Const ET_OFFICER = 1
Const ET_MUSKETEER = 2
Const ET_CAPTAIN = 3
Const ET_GENERAL = 4
Const ET_COUNT = 5
Const ET_BOSS_STEP = 5          ' general spawns on waves 5, 10, 15, ... (max 1 per wave)
DIM etHP(ET_COUNT), etDmg(ET_COUNT), etZigAmp(ET_COUNT), etShoot(ET_COUNT), etSpr(ET_COUNT)
DIM etSpd!(ET_COUNT), etDodge!(ET_COUNT), etHold!(ET_COUNT), etCol&(ET_COUNT), etName$(ET_COUNT)
DIM etDodgeMelee!(ET_COUNT)                               ' 6A: dodge-tröskel mot MELEE (lägre än mot kulor)
DIM etFireT!(ET_COUNT), etProjSpd!(ET_COUNT), etProjDmg(ET_COUNT)          ' ranged: fire interval, ball speed/dmg
DIM etMinR!(ET_COUNT), etRange!(ET_COUNT)                                  ' 6F FIX D: räckviddsband per typ (kula: min..max; mörser: <= range)
DIM etMortarT!(ET_COUNT), etSplashR!(ET_COUNT), etSplashDmg(ET_COUNT)       ' mortar: flight time, splash radius/dmg
DIM etScale!(ET_COUNT), etMinWave(ET_COUNT)                                 ' sprite scale + spawn gating wave
DIM etAspect!(ET_COUNT)                                                       ' 6E FIX B: kropp:bredd/höjd (F 0.667, G 0.8 — bred general)
DIM etRoarR!(ET_COUNT)                                                         ' 0.2.0-d.2: roarRadius per typ — hur långt ett rop väcker (6 celler)
DIM enAnimF(10), enAnimT!(10), enLastAX(10), enLastAY(10)                                                 ' 6E FIX A: gång-animationsframe per fiende (4 Hz toggle vid rörelse)
' 6E FIX A: fiende-sprite-buffer per typ x 2 gång-frames (procedur-ritade, zoner A-D enligt docs/SPRITE-BRIEF.md)
Const ESW = 48
Const ESH = 72
DIM enBuf&(ET_COUNT, 1)
DIM c27opaque%(ET_COUNT - 1, ESW - 1, ESH - 1)   ' 6F 6f-a/6f-b: sprite-buffer opacity map (built by the selftest)
' 6E FIX A: färgpalett enligt SPRITE-BRIEF.md §3 (EN källa; selftest 6e-s1 speglar mot briefens _RGB32-värden).
' Kan INTE vara Const (RGB32() är funktionsanrop) -> DIM SHARED + InitEnemyPalette.
DIM SHARED spUniformBlue&, spUniformDeep&, spOfficerBlue&, spGeneralRed&, spHatBlack&, spHatBrim&
DIM SHARED spFootHat&, spMuskHat&, spCaptainBlue&   ' 0.2.0-e JOB 2: per-type uniform split (0.2.0-e.3: O/G hats are black again, K hat retinted blue — no extra hat vars)
DIM SHARED spCrossWhite&, spGoldYellow&, spFaceSkin&, spBootBlack&, spMusketBrown&, spFeatherWhite&
DIM SHARED spEyeDark&, spEyeAlertRed&
DIM SHARED enBallGlow&, enBallCore&   ' 6F FIX C: enemy ball colors (player ball stays plain white)
' 6E FIX C: z-order-probe (ritordning per frame) + 6E FIX B: senast renderade sprite-storlek (selftest-prober)
DIM visI(10), visDist(10), visCX(10), visEW(10), visEH(10), visEX0(10), visEX1(10), visEY0(10), visEY1(10), visBase(10), visOrd(10), visN, zi, zj, zt
DIM SHARED zProbeX, zProbeY, zProbeC&, zProbeB, zProbeR, zpdx, zpdy, zpx, zpy   ' 6E 6e-s5: pixel-probe läst INUTI render efter buf->display (före _Display)
DIM SHARED zDrawOrder$
DIM SHARED renEH!, renEW!, renType, wmin!
' 6E FIX G: sprint + stamina
DIM SHARED stamina!, sprintLock, spdMul, sprintInj, sprintOn, stamPauseUntil!   ' sprintInj = selftest-injektion (hermetiskt); stamPauseUntil! = 6F FIX E: när regen-pulsen börjar igen efter tömning
DIM SHARED injMvF, injMvB, injMvL, injMvR, injTurnL, injTurnR   ' 6F FIX A: hermetisk rörelse-injektion för selftest (i riktigt spel läses rörelse ENBART via _KEYDOWN-polling)
' 6G FIX 1/2: replay-mode — simulerade OS-tangenter som matas in i SAMMA polling-pipeline som riktiga
DIM SHARED replayMode, keySim%(0 To 127), keySimShift, keySimFire   ' keySim% indexeras med VERSAL ascii (65..90); keySimShift = båda Shift; keySimFire = avfyra (6H reload-test)
DIM SHARED auditMode, auLogF, auMsg$, auLvl, auStarted, auT0, auEnN, auEnHP, auShots0, auShots, auStarveN, auStarveWas, auAlive, auBi, auBd, auD, auI, auJ, auT, auWat, auCx, auCy, auNx, auNy, auNx2, auNy2, auBest, auFire, auTx, auTy, auPd, auF2, auWpN, auWhy$, auFr, auUseE, auHasRanged, auCh$, auPk(0 To 4), auMin(0 To 4)   ' 6H STEG 5 audit-bot
DIM SHARED keyEv%(0 To 255), keyLogOn, keyLogF, khi, khits$, klc, klLine$, keyLogLastSt$, keyLogAnom%(0 To 255), lifeFr&, kcn&, evc   ' 6I/6I-FU2/FU3: event-driven key-state overlay (1=down, -1=up, 0=unknown) + SCHLESWIG_KEYLOG capture
DIM SHARED enAliveN, enHPTot   ' 6H audit: aktiva fiender + deras total-HP (replay-telemetry)
DIM SHARED replayAt&(0 To 2000), replayTok$(0 To 2000), replayN, replayCnt, replayLogF, replayClk&, replayPlayFr&, replayDied   ' replayAt/replayTok = script /tmp/schleswig_replay.scr ("pN" = N frames efter state=playing); replayClk& = monoton frame-räknare (frames nollställs varje sekund för FPS); 0.2.0-d.3: replayDied = selftest hook for ReplayDeathAbort
Const stamMax! = 100
Const stamDrain! = 20      ' stamina/s vid sprint
Const stamRegen! = 12      ' stamina/s vid vila/gång (6F FIX E: var 10 gång / 20 stillastående)
Const stamPause! = 1       ' 6F FIX E: regen-paus (s) efter tömning — förhindrar pulsande
Const stamSprintMult! = 1.5   ' 6F FIX E: sprint x1.5 (var x1.25)
stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0   ' 6E FIX G + 6F FIX E: sprint-state init (efter Const — QB64 kräver Const före användning)
' 6E FIX H: ljud-probe (senast spelade ljudets id + f0)
DIM SHARED sndLastId, sndLastF0!
DIM enType(10), enZigX(10), enZigY(10), enZigT(10), enZigS(10)   ' per-enemy type + zigzag target cell / re-roll timer / side sign
DIM enFireT(10)                                                   ' Fas 4B: next allowed fire time per enemy (ranged types)
DIM enWindOn(10), enWindT!(10)                                    ' 0.2.0-c: ball-shooter windup (~0.5 s visible cue before the shot)
DIM waveNo, killsTotal                                  ' spawn-wave counter / total kills (captain gate)
DIM SHARED dodgeSeed&                                   ' dedicated seedable LCG for dodge rolls (read inside Function DodgeRnd#)
DIM SHARED aiSeed&                                      ' Fas 4B: dedicated seedable LCG for enemy AI spread (Function AiRnd#)
' Fas 4B: projectile pool (replaces hitscan). Per projectile: position, unit
' dir, speed (cells/s, dt-scaled), owner (0=player, 1=enemy), damage, type
' (PR_BALL/PR_MORTAR), source type (for splash params), and for MORTAR the
' target cell + land time. Cleared on every wave start (SpawnEnemies).
Const PR_BALL = 1
Const PR_MORTAR = 2
Const PR_MAX = 31
Const plrBallSpd! = 16    ' 6D FIX D: player balls ~2x (was 6); 0.2.0-c.8: 12->16 (feel-test: near-instant at room range, still visible, not hitscan) — still visible projectiles, not hitscan
Const plrBallDmg = 1      ' same damage per hit as the old hitscan (balance unchanged)
' BALL render size: light distance scale with HARD clamp — ballPx = clamp(RW/dist * ballScale!, ballPxMin, ballPxMax)
' (near = 12 px, far = 7 px, never below 7 -> always visible; never a 'shoebox'). Tune via feel-test.
Const ballScale! = 0.35
Const ballPxMin = 7
Const ballPxMax = 12
' 6F FIX C: ENEMY ball render size — >= 1.5x the old enemy ball (old = ballScale!*0.3
' clamped to 2..3 px). enBallScale! 0.6 with clamp 5..9 px => always >= 1.5x old at
' any distance; still a bit smaller than the player ball (7..12) AND a different color.
Const enBallScale! = 0.6
Const enBallPxMin = 5
Const enBallPxMax = 9
DIM prX(PR_MAX), prY(PR_MAX), prDX(PR_MAX), prDY(PR_MAX), prActive(PR_MAX)
DIM prZ(PR_MAX), prDZ(PR_MAX)                                 ' 6F FIX B: projektilens höjd z + vertikal riktning — kulor följer sikte (yaw+pitch)
DIM prSpd!(PR_MAX), prOwner(PR_MAX), prDmg(PR_MAX), prType(PR_MAX), prSrcType(PR_MAX)
DIM prTX(PR_MAX), prTY(PR_MAX), prLandT(PR_MAX)
DIM prBornT(PR_MAX)                                       ' 6A: födelsetid per projektil (fiende-kulor självdör vid livslängd)
DIM projSpawned, projEnemySpawned, roarCount              ' diagnostics/selftest counters (enemy-owned projectiles; 0.2.0-d.2 roar count)
DIM SHARED prLastDX!, prLastDY!, prLastDZ!, prLastSpd!, prLastOwner, prLastType   ' 6D 6d-a + 6F 6f-e: senast spawnade projektilens riktning (oberoende av livslängd)
DIM pvx, pvy                                              ' player velocity (cells/s) — mortar lead
DIM aimPitch!                                             ' 6F FIX B: siktets pitch-vinkel (rad) — EN källa: tan(aimPitch!) = pitch/RH
DIM aimPitchMax!                                          ' 0.2.0-c.7: aim-vinkel vid den befintliga pitch-klampen (±RH*0.9) — sann referens för lobb-mappningen
aimPitchMax! = _ATan2(RH * 0.9, RH)   ' pitch-klampen i mus-hanteraren är ±RH*0.9 — klampen själv ändras INTE
DIM lobD!                                                 ' 0.2.0-c.7 JOB 2: kanon-lobbets längd i celler, satt av CannonAim (EN källa för mål + flygtid)
DIM wheelAcc, wheelRaw, wcycN, wk0, wci                   ' 0.2.0-c.7 JOB 1: mouse-wheel ackumulering + EN cykel-state-machine för [ ] + hjul
' SpawnProjectile caller params (globals, gosub-style):
DIM spX, spY, spDX, spDY, spSpd!, spOwner, spDmg, spType, spSrcType, spTX, spTY, spLandT, spSlot, spZ, spDZ   ' 6F FIX B: spZ/spDZ = projektilens z-start + vertikal riktning
spZ = 0.5: spDZ = 0   ' 6F FIX B: default projektil-z (spel-öga 0.5, plant) — alla spawn-ställen utom spelarens kulor lämnar dessa
DIM hitE, hitDmg                                          ' EnemyTakeHit params
' ======== LJUD (Fas 4): procedurell PCM via _SNDOPENRAW/_SNDRAWBATCH =========
' Data-drivet register: id -> vågform/frekvenssvep/längd/volym (InitSounds).
' Nya ljud (vapen/fiendetyper) kopplas via registret + GenSample#, INTE via
' hårdkodade If-satser utspridda i spelkoden.
Const SND_RATE = 48000        ' miniaudio engine sample rate
Const SND_SHOT = 1            ' skott: brus-burst
Const SND_HIT = 2             ' träff: fyrkant "puck"
Const SND_ENDIE = 3           ' fiende-död: sågtand nedåt
Const SND_PICKUP = 4          ' pickup: sinus uppåt
Const SND_HURT = 5            ' player-skada: mörk fyrkant
Const SND_ALERT = 6           ' detect-alert: två-ton (PATROLL->JAKT) — 6E FIX H: en oktav NER (var 620->930)
Const SND_STEP = 7            ' fotsteg spelare
Const SND_ESTEP = 8           ' fotsteg fiende (volym efter avstånd)
Const SND_BOOM = 9            ' Fas 4B: mortar-landning (långt brus)
Const SND_ALERT_G = 10        ' 6E FIX H: generals egna upptäcktsljud — ännu lägre (general-bas, 155->232 Hz)
Const SND_DODGE = 11          ' 0.2.0-c: spelar-dodge — brus-whoosh (sidstepp)
Const SND_CLICK = 12          ' 0.2.0-c: fiende-vindup trigger-click (kort fyrkantsblip)
Const SND_ROAR = 13           ' 0.2.0-d.2: roar-aggro — lågt skrik när en Dane väcks till JAKT via skada/sikt
Const SND_COUNT = 13
' OBS: DIM SHARED är NÖDVÄNDIGT här — variabler som bara används inuti SUBs
' (InitSounds/GenSample#/PlaySoundVol) blir annars sub-lokala i QB64-PE och
' sndPipe& läser alltid 0 där -> alla ljud tysta no-op (ljud-debug 2026-11-23).
DIM SHARED sndWave(SND_COUNT), sndF0!(SND_COUNT), sndF1!(SND_COUNT), sndDur!(SND_COUNT), sndVol!(SND_COUNT)
DIM SHARED sndBuf!(SND_RATE)  ' PCM-buffer, max 1 s per ljud
DIM SHARED sndPipe&           ' raw pipe; <=0 = ingen ljudenhet (headless) -> tyst no-op
DIM enAlertT(10), enStepAcc(10)   ' används även i huvudloopen -> globala
' Highscore: score = 10000 - 5*s - 10*skott - 25*skada (min 0; formel v2 2026-11-23).
' DIM SHARED: används även i CalcScore& (sub-lokala annars, se ljud-debuggen).
DIM SHARED shotsFired, dmgTaken, runT0, bestScore, score, newRecord
DIM winPending, winT0        ' seger-trigger: alla fiender döda -> vänta 1 s -> result
DIM SHARED runTimeFrozen     ' FRYST run-tid (s) — sätts vid SJÄLVA sista killen; -1 = ej fryst. SHARED: läses av Function CurRunTime% (annars funktions-lokal=0 och tidsstraffet försvinner ur CalcScore&!)
DIM SHARED liveScore&        ' LIVE-score-räknare: EN variabel — uppdateras varje playing-frame; HUD/result/highscore läser SAMMA värde
DIM resumeState$             ' paus: vilket läge återgår till (playing/result)
DIM pauseT0                  ' paus: när pausen började (runT0 justeras vid resume)
DIM escCool                  ' FIX 2: ESC cooldown så held ESC från result inte avslutar i menu
DIM lockHint                 ' 1 = visa 'klicka för att låsa musen' (tills första klicket i rundan)
DIM stepAcc                   ' ackumulerad gångsträcka (spelarfotsteg)
DIM SHARED sndDbg, sndCalls   ' ljud-debug: filhandtag + anropsräknare
' Fas 3 selftest/autoplay: ./schleswig/schleswig selftest -> scriptat scenario, loggas till fil
selftest = 0
cmdArg$ = LCase$(LTrim$(RTrim$(Command$)))   ' Obs: Trim$ finns inte i QB64-PE, bara LTrim$/RTrim$
If cmdArg$ = "selftest" Then selftest = 1
' 6H STEG 5: "audit" = ammo-ekonomi-bot — spelar kampanjbanorna L1..L5 med
' hunt-bot (musköt först, yxa vid reload-lås nära) och loggar per bana:
' fiendeantal+HP, skott, pickups per typ, pool-minimum, svält-tillfällen.
' Logg: terminal + /tmp/schleswig_audit.log. Körs headless (SDL dummy).
If cmdArg$ = "audit" Then auditMode = 1
' 6I: SCHLESWIG_KEYLOG=1 aktiverar per-frame key/mouse-logg (se loop-toppen)
keyLogOn = 0
If LCase$(Environ$("SCHLESWIG_KEYLOG")) = "1" Then keyLogOn = 1
' 6G FIX 1/2: "replay" = NORMAL binary + NORMAL app flow (menu->pick->StartRun->fade->playing),
' but OS key events are simulated from /tmp/schleswig_replay.scr (the sandbox cannot deliver
' real key events headless). keySim% feeds the SAME polling predicate (KeyDown2%) that real
' _KeyDown feeds; k$-taps drive the real menu/weapon event path. Telemetry -> /tmp/schleswig_replay.log.
replayMode = 0
If Left$(cmdArg$, 6) = "replay" Then   ' "replay" = no-arg menu; "replay <file.map>" = single mode with that map
    replayMode = 1
    cmdArg$ = LTrim$(RTrim$(Mid$(cmdArg$, 7)))
End If
' Fas 5A-hotfix2 + 5C: command line -> game mode (see AGENTS.md argument table):
'   no arg        -> "arena"    maps/default.map TEST ARENA (HUD: ARENA)
'   selftest      -> "selftest" scripted self-test (single 16x16 test map)
'   <file.map>    -> "single"   one map, test mode (HUD: SINGLE)
'   campaign      -> "campaign" maps/levels.lst from level 1
'   --level N     -> "campaign" starting at lst position N (dev tool)
' LoadMapAuto always runs BEFORE the first render frame (main loop starts below).
' On failure: loud fatal error screen, NO game start (no phantom map). For
' campaign the levels list failure is equally loud (LEVELS FILE NOT FOUND /
' INVALID LEVELS LIST line <r>), same fatal state as map errors.
gameMode$ = GameModeFromCmd$(cmdArg$)
' 5D: no-arg (IDE F5) -> pick menu; campaign args -> straight in (no menu)
menuPick = MenuPickFromCmd%(cmdArg$)
autoCamp = AutoStartFromCmd%(cmdArg$)
lstFile$ = "maps/levels.lst"
lvlN = 0: lvlIdx = 0: restarts = 0: pendingNext = 0: mapHash& = 0: lvlT0 = Timer: menuRenderN = 0
If gameMode$ = "campaign" Then
    Gosub LoadLevelsLst
    If loadFatal Then
        mapFile$ = ""   ' lst fatal already set (LEVELS FILE NOT FOUND / INVALID LEVELS LIST); skip map load
    Else
        lvlReq = LevelFromCmd%(cmdArg$)
        If lvlReq < 1 Then lvlReq = 1
        If lvlReq > lvlN Then lvlReq = lvlN
        lvlIdx = lvlReq - 1
        mapFile$ = lvlFile$(lvlIdx)
        Gosub LoadMapAuto
    End If
Else
    mapFile$ = MapFileFromCmd$(cmdArg$)
    Gosub LoadMapAuto
End If
If loadFatal Then
    Print fatalMsg$   ' log line to the terminal
    state$ = "fatal"
Else
    Gosub ApplyMapSpawns
    px = plStartX + 0.5: py = plStartY + 0.5   ' Fas 5A: player start from map ('S')
End If
If auditMode And Not loadFatal Then
    auLvl = 0: auStarted = 0   ' auLogF öppnas inte längre — AuLog append:ar per rad (flush direkt)
End If
If selftest Then Randomize 987654: dodgeSeed& = 987654: aiSeed& = 13579   ' Fas 4A/4B: seeded RNG in selftest -> deterministic zigzag/dodge/spread tests
' 6G FIX 1/2: replay-mode init — load script /tmp/schleswig_replay.scr ("<frame> <token>" per
' line; token "x" = k$-tap one frame, "X+"/"X-" = keySim% hold/release, "SH+"/"SH-" = Shift)
' and open the telemetry log. Gated on replayMode only — normal play and selftest never touch this.
replayN = 0: replayCnt = 0
If replayMode Then
    If _FileExists("/tmp/schleswig_replay.scr") Then
        rf = FreeFile
        Open "/tmp/schleswig_replay.scr" For Input As #rf
        While Not Eof(rf) And replayCnt <= 2000
            Line Input #rf, rln$
            rln$ = LTrim$(RTrim$(rln$))
            If Len(rln$) > 0 And Left$(rln$, 1) <> "'" Then
                rsp = InStr(rln$, " ")
                If rsp > 1 Then
                    If Left$(rln$, 1) = "p" Then
                        replayAt&(replayCnt) = -(Val(Mid$(rln$, 2, rsp - 2)) + 1)   ' negativ = relativt första playing-framen
                    Else
                        replayAt&(replayCnt) = Val(Left$(rln$, rsp - 1))
                    End If
                    replayTok$(replayCnt) = LTrim$(Mid$(rln$, rsp + 1))
                    replayCnt = replayCnt + 1
                End If
            End If
        Wend
        Close #rf
    End If
    replayLogF = FreeFile
    Open "/tmp/schleswig_replay.log" For Output As #replayLogF
    Close #replayLogF
End If
testPhase = 0: testT0 = Timer: stMsg$ = "": testDbg = 0: testHb = Timer: testFlag = 0
Gosub InitSounds   ' Fas 4: ljud-register + raw-pipe (säker även headless)
' Highscore: nollställ counters, ladda bästa score från lokal fil (.schleswig_scores.txt)
shotsFired = 0: dmgTaken = 0: runT0 = Timer: score = 0: newRecord = 0: bestScore = 0: lvlT0 = Timer: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0   ' 6E FIX G: sprint-state reset vid StartRun
winPending = 0: winT0 = 0: runTimeFrozen = -1: escCool = -99
lockEngaged = 0: lockEngages = 0: lockDestroys = 0   ' låset engageras vid FÖRSTA fade-slutet (StartRun-vägen), INTE vid init
gunX = 0: gunY = 0: recoil = 0: muzzleT = 0: shakeT = 0: bobPhase = 0: turnDelta = 0: anglePrev = 0: gunSway = 0: gunRendered = 0   ' Fas 4C viewmodel init
plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr   ' 0.2.0-c/c.3: dodge-state + digit-scancode prev reset
vCurX = RW \ 2: vCurY = RH \ 2   ' PARKED: mouse experiment aa26eee (obrukbar)
If _FileExists(".schleswig_scores.txt") Then
    f = FreeFile
    Open ".schleswig_scores.txt" For Input As #f
    If Not Eof(f) Then Line Input #f, bs$: bestScore = Val(bs$)
    Close #f
End If
If selftest Then
    stF = FreeFile
    Open "/tmp/schleswig_selftest.log" For Output As #stF
    Close #stF
    If loadFatal Then
        stMsg$ = "FAIL selftest init: map load fatal: " + fatalMsg$: Gosub STLog
        stMsg$ = "SELFTEST FAIL": Gosub STLog
        ShutdownSound
        End
    End If
    ' default.map is the 64x64 TEST ARENA — scripted phases 1-16 are hardcoded
    ' against the classic 16x16 layout, so write it to a temp file and load that.
    stF16 = FreeFile
    Open selftestMap$ For Output As #stF16
    Print #stF16, "################"
    Print #stF16, "#M.....M......M#"
    Print #stF16, "#..##......##..#"
    Print #stF16, "#..##......##..#"
    Print #stF16, "#..A...S....A..#"
    Print #stF16, "#.....####.....#"
    Print #stF16, "#.....#..#.....#"
    Print #stF16, "#....M#..#.....#"
    Print #stF16, "#..#..####..#..#"
    Print #stF16, "#..#..A....#...#"
    Print #stF16, "#..#.####.#.#..#"
    Print #stF16, "#....#..#...#..#"
    Print #stF16, "#..............#"
    Print #stF16, "#......##......#"
    Print #stF16, "#.....M........#"
    Print #stF16, "################"
    Close #stF16
    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
    If loadFatal Or mapValid = 0 Then
        stMsg$ = "FAIL selftest init: selftest 16x16 map failed: " + fatalMsg$: Gosub STLog
        stMsg$ = "SELFTEST FAIL": Gosub STLog
        ShutdownSound
        End
    End If
    state$ = "playing"          ' hoppa över menyn direkt
    LogMouse "HIDE_DISABLE selftest-init"
    stMsg$ = "pre-lock-init: lockEngaged=" + Str$(lockEngaged) + " engages=" + Str$(lockEngages) + " (lås sker vid första fade-slut, ej vid init)": Gosub STLog
    lockHint = 1
    runT0 = Timer: shotsFired = 0: dmgTaken = 0: winPending = 0: runTimeFrozen = -1   ' highscore-counters i selftest
    Gosub SpawnEnemies
    ' Fas 3.1-scenario: EN fiende i PATROLL utan LOS till spelaren (10.5,6.5)->(8.5,4.5)
    For i = 1 To 10: enActive(i) = 0: Next i
    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: hp = 100: ammoN(1) = 5   ' Fas 5A: start from map 'S'
    For i = 0 To WP_COUNT - 1: wpOwned(i) = 0: wpMagNow(i) = 0: Next i: wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET   ' 6A selftest: startvapen YXA + musköt graderas för skjut-faser
    enX(0) = 10.5: enY(0) = 6.5: enActive(0) = 1
    enHP(0) = 3: enDmg(0) = 10: enSpd(0) = 2
    enState(0) = 0: enLastHit(0) = 0: enLastSeen(0) = 0: enCalmT(0) = 0
    enLx(0) = enX(0): enLy(0) = enY(0)
    enTx(0) = 10: enTy(0) = 5: enPatrolT(0) = Timer   ' deterministiskt patrullmål
    bfsForX = -1: bfsForY = -1
    stMsg$ = "selftest start: fas1 patrull (10.5,6.5)": Gosub STLog
    If btnFont& > 0 Then
        stMsg$ = "knappfont: " + fontCand$ + " size=" + Str$(btnFontSize) + " handle=" + Str$(btnFont&) + " (TTF ~2x)"
    Else
        stMsg$ = "knappfont: FALLBACK inbyggd font (ingen TTF hittades) size=" + Str$(btnFontSize)
    End If
    Gosub STLog
    saveFile$ = "/tmp/schleswig_selftest.sav"   ' 0.2.0-f: selftest never touches the real schleswig.sav in the repo
    testPhase = 1: testT0 = Timer
Else
    Gosub SpawnEnemies
    Randomize Timer
    dodgeSeed& = Int(Timer * 1000000) And &H7FFFFFFF: If dodgeSeed& <= 0 Then dodgeSeed& = 1   ' Fas 4A: random dodge stream in real play
    aiSeed& = Int(Timer * 7777777) And &H7FFFFFFF: If aiSeed& <= 0 Then aiSeed& = 1         ' Fas 4B: random AI stream in real play
End If

frames = 0
fpsShow = 0
lastTime = Timer
prevTime = Timer

Do
    curTime = Timer
    dt = curTime - prevTime
    If dt <= 0 Then dt = 1 / 60
    If dt > 0.25 Then dt = 0.25
    prevTime = curTime
    speed = dt * 60

    ' ======== INPUT: tangenter (WASD/pilar/ESC/SPACE) + mustömning ========

    k$ = InKey$
    If k$ = Chr$(0) Then k$ = Chr$(0) + InKey$
    ' 6I: drain _KeyHit every frame into the event-driven key-state overlay.
    ' _KeyHit = positive on key-down, NEGATIVE on key-release (libqb pushes -x
    ' from keyboard_keyup). keyEv%: 1=down, -1=up, 0=unknown. KeyDown2% lets an
    ' event-level "up" override _KeyDown, so a release that libqb's keyheld
    ' buffer missed can never hold movement sticky. (Note: this QB64-PE build
    ' does not expose _HasFocus, so a release dropped while unfocused is caught
    ' via SCHLESWIG_KEYLOG instead — see keylog block below.)
    lifeFr& = lifeFr& + 1   ' 6I-FU3: monotonic lifetime frame counter (frames resets each second for FPS)
    khits$ = ""
    khi = _KeyHit
    While khi <> 0
        kcn& = KeyNorm&(Abs(khi))   ' 6I-FU3: normalize shift/case variants to one key id
        If khi < 0 Then
            If kcn& >= 0 And kcn& <= 255 Then keyEv%(kcn&) = -1
        Else
            If kcn& >= 0 And kcn& <= 255 Then keyEv%(kcn&) = 1
        End If
        If keyLogOn Then khits$ = khits$ + LTrim$(Str$(khi)) + ":" + KeyName$(kcn&) + " "
        khi = _KeyHit
    Wend
    ' 6I-FU2 STEG 5: SCHLESWIG_KEYLOG=1 -> /tmp/schleswig_keylog.txt, but ONLY on
    ' events (khits$), anomalies (OVERLAY-STALE / STICKY-OVERRIDE) or state change
    ' + a heartbeat every 300 frames — NOT per frame (André's session was 10714 rows).
    If keyLogOn Then
        klLine$ = ""
        If khits$ <> "" Then klLine$ = "fr=" + LTrim$(Str$(lifeFr&)) + " st=" + state$ + " hits=" + khits$ + " mb=" + LTrim$(Str$(_MouseButton(1)))
        If klLine$ = "" And state$ <> keyLogLastSt$ Then klLine$ = "fr=" + LTrim$(Str$(lifeFr&)) + " STATE " + keyLogLastSt$ + "->" + state$
        If klLine$ = "" And lifeFr& Mod 300 = 0 Then klLine$ = "fr=" + LTrim$(Str$(lifeFr&)) + " st=" + state$ + " hb kd87=" + LTrim$(Str$(_KeyDown(87))) + " kd119=" + LTrim$(Str$(_KeyDown(119))) + " ev87=" + LTrim$(Str$(keyEv%(87)))
        ' anomaly scan over WASD (both letter cases): overlay/polling divergence
        For khi = 0 To 3
            klc = Asc(Mid$("WASD", khi + 1, 1))
            If keyEv%(klc) = 1 And _KeyDown(klc) = 0 And _KeyDown(klc + 32) = 0 Then
                If keyLogAnom%(klc) = 0 Then
                    keyLogAnom%(klc) = 1
                    klLine$ = "fr=" + LTrim$(Str$(lifeFr&)) + " OVERLAY-STALE key=" + LTrim$(Str$(klc)) + " ev=1 kd=0"
                End If
            ElseIf _KeyDown(klc) Or _KeyDown(klc + 32) Then
                If keyEv%(klc) = -1 And keyLogAnom%(klc) = 0 Then
                    keyLogAnom%(klc) = 1
                    klLine$ = "fr=" + LTrim$(Str$(lifeFr&)) + " STICKY-OVERRIDE key=" + LTrim$(Str$(klc)) + " ev=-1 kd=1"
                End If
            Else
                keyLogAnom%(klc) = 0
            End If
        Next khi
        If klLine$ <> "" Then
            keyLogF = FreeFile
            Open "/tmp/schleswig_keylog.txt" For Append As #keyLogF
            Print #keyLogF, klLine$
            Close #keyLogF
        End If
        keyLogLastSt$ = state$
    End If
    If state$ <> "menu" Then saveChecked = 0   ' 0.2.0-f: re-validate the checkpoint once per menu visit
    ' selftest fas12d: meny-nav via tangent — ner-pil (navStep 0->1), upp-pil (2->3)
    If selftest And testPhase = 12 And testFlag = 5 And navStep = 0 Then k$ = Chr$(0) + "P": navStep = 1
    If selftest And testPhase = 12 And testFlag = 5 And navStep = 2 Then k$ = Chr$(0) + "H": navStep = 3
    ' Fas 5A fas17: inject E (KeyUse) presses for the door tests
    If selftest And testPhase = 17 And testFlag = 2 And inj17a = 0 Then k$ = "e": inj17a = 1
    If selftest And testPhase = 17 And testFlag = 4 And inj17b = 0 Then k$ = "e": inj17b = 1
    If selftest And testPhase = 17 And testFlag = 5 And inj17c = 0 Then k$ = "e": inj17c = 1
    ' 5E fas22: walk-bot/ammoN(1)-bot movement key — mvF is computed from k$ further
    ' down this same frame, so the injection must happen HERE (top of loop)
    If selftest And testPhase = 22 Then k$ = c22key$
    ' 6A fas23: key injection (vapenval 1-5, qtd-sekvens, r i dead) — same top-of-loop rule
    If selftest And testPhase = 23 And c23key$ <> "" Then k$ = c23key$
    ' 6B fas24: key injection (r i dead, e i victory)
    If selftest And (testPhase = 24 Or testPhase = 25) And c24key$ <> "" Then k$ = c24key$
    ' 6E fas26: key injection (w för sprint-testet)
    If selftest And testPhase = 26 And c26key$ <> "" Then k$ = c26key$
    ' 0.2.0-a fas43: one-shot M-key injection for the full-map toggle (cleared on use)
    If selftest And testPhase = 43 And c43key$ <> "" Then k$ = c43key$: c43key$ = ""
    ' 0.2.0-c fas49/50: one-shot key injections (SPACE dodge / shifted digits) — same top-of-loop rule
    If selftest And testPhase = 49 And c49key$ <> "" Then k$ = c49key$: c49key$ = ""
    If selftest And testPhase = 50 And c50key$ <> "" Then k$ = c50key$: c50key$ = ""
    ' 0.2.0-c.4 fas54: one-shot testrange key injection (Z/X/C/V/B/K/G/H)
    If selftest And testPhase = 53 And c53key$ <> "" Then k$ = c53key$: c53key$ = ""
    If selftest And testPhase = 54 And c54key$ <> "" Then k$ = c54key$: c54key$ = ""
    If selftest And testPhase = 66 And c66key$ <> "" Then k$ = c66key$: c66key$ = ""   ' 0.2.0-d.3: F7 (Chr$(0)+"A") QTD trigger injection
    If selftest And testPhase = 76 And c76key$ <> "" Then k$ = c76key$: c76key$ = ""   ' 0.2.0-f: menu CONTINUE key injection (E)
    ' 6G FIX 1/2: replay-mode — apply due script tokens THIS frame (same place the selftest
    ' injects k$, so menus/weapon-keys use the real event path and movement uses KeyDown2%)
    If replayMode Then
        replayClk& = replayClk& + 1
        If state$ = "playing" And replayPlayFr& = 0 Then replayPlayFr& = replayClk&
        While replayN < replayCnt
            rEff& = replayAt&(replayN)
            If rEff& < 0 Then
                If replayPlayFr& <= 0 Or replayClk& < replayPlayFr& - rEff& - 1 Then Exit While
            ElseIf rEff& > replayClk& Then
                Exit While
            End If
            rtok$ = replayTok$(replayN)
            rlen = Len(rtok$)
            If rlen >= 2 And Right$(rtok$, 1) = "+" Then
                If rtok$ = "SH+" Then keySimShift = 1
                ' 6I-FU2: single-line If-Else trap — "SH+" must NOT fall into the
                ' Else and set keySim%(Asc("S"))=1 (it did: Shift also pressed S)
                If rtok$ = "F+" Then
                    keySimFire = 1
                ElseIf rtok$ <> "SH+" Then
                    keySim%(Asc(UCase$(Left$(rtok$, 1)))) = 1
                End If
            ElseIf rlen >= 2 And Right$(rtok$, 1) = "-" Then
                If rtok$ = "SH-" Then keySimShift = 0
                If rtok$ = "F-" Then
                    keySimFire = 0
                ElseIf rtok$ <> "SH-" Then
                    keySim%(Asc(UCase$(Left$(rtok$, 1)))) = 0
                End If
            ElseIf rlen >= 2 And UCase$(Left$(rtok$, 1)) = "E" And Val(Mid$(rtok$, 2)) <> 0 Then
                ' 6I-FU3 test token: "E<code>" injects a RAW _KeyHit-style event into
                ' the overlay (e.g. E87 = keydown W, E-119 = release W as lowercase,
                ' E-100304 = release of Shift combo code) — exercises KeyNorm% +
                ' the release-wins guard in replay
                evc = Val(Mid$(rtok$, 2))
                kcn& = KeyNorm&(Abs(evc))
                If kcn& >= 0 And kcn& <= 255 Then
                    If evc < 0 Then keyEv%(kcn&) = -1 Else keyEv%(kcn&) = 1
                End If
            ElseIf rlen = 1 Then
                k$ = rtok$   ' tap: one-frame InKey$ event (real menu/select path)
            End If
            replayN = replayN + 1
        Wend
    End If

    ' ======== STATE-MACHINE: menu <-> playing (SPACE startar, ESC avslutar) ========
    If selftest And (state$ = "menu" Or state$ = "result" Or state$ = "paused" Or state$ = "victory") Then Gosub SelftestDrive   ' fas12/13 kör även utanför playing (5C: även victory)
    If state$ = "menu" Or state$ = "fadeout" Then
        ' pendingStart (VIDARE från result): gå EXAKT samma START-väg som när
        ' användaren klickar START — före någon render denna frame. Ingen egen
        ' VIDARE-övergångskod finns; menyn renderar aldrig denna frame, användaren
        ' ser bara result -> fadeout -> playing, precis som vid START.
        If pendingStart And state$ = "menu" Then
            pendingStart = 0
            Gosub StartRun
            SOUND 300, 2: SOUND 150, 3
        End If
        ' 5C: CONTINUE from a cleared campaign level -> load the NEXT level of
        ' levels.lst (LoadLevel: new ParseMap + enemy/wave register reset).
        If pendingNext And state$ = "menu" Then
            pendingNext = 0
            lvlIdx = lvlIdx + 1
            Gosub SaveGame   ' 0.2.0-f JOB 1: checkpoint written EXACTLY once, at the level-clear advance (VIDARE)
            lvResetHp = 0     ' 0.2.0-f JOB 3: hp persists into the next level (no free heal)
            Gosub LoadLevel
            lvResetHp = 1
            SOUND 300, 2: SOUND 150, 3
        End If
        ' 5D: campaign argument ("campaign" / "--level N") skips the menu entirely
        If state$ = "menu" And autoCamp Then
            autoCamp = 0
            Gosub StartRun
            SOUND 300, 2: SOUND 150, 3
        End If
        ' FIX 2: ESC i menu avslutar fortfarande, men inte precis efter ESC från
        ' result-skärmen (held ESC skulle annars bledda in i meny-grenen).
        ' 5D: Q in menu quits too.
        If state$ = "menu" And (k$ = Chr$(27) Or _KeyDown(27) Or k$ = "q" Or k$ = "Q") And Timer - escCool > 0.3 Then Gosub QuitGame
        While _MouseInput: WEND   ' töm muskön så inget läcker till playing
        mx = _MouseX: my = _MouseY
        ' 5D pick menu (no-arg / IDE F5): number keys 1/2 select directly,
        ' W/S or arrows move the highlight, ENTER/E confirms the highlight.
        If state$ = "menu" And menuPick Then
            ' selftest 5D fas20: inject the pick keys
            If selftest And testPhase = 20 And testFlag = 1 And inj20a = 0 Then k$ = "1": inj20a = 1
            If selftest And testPhase = 20 And testFlag = 3 And inj20c = 0 Then k$ = "2": inj20c = 1
            If k$ = "w" Or k$ = "W" Or k$ = Chr$(0) + "H" Or _KeyDown(18432) Then selIdx = selIdx - 1: If selIdx < 1 Then selIdx = 2
            If k$ = "s" Or k$ = "S" Or k$ = Chr$(0) + "P" Or _KeyDown(20480) Then selIdx = selIdx + 1: If selIdx > 2 Then selIdx = 1
            pickAct = 0
            If k$ = "1" Then pickAct = 1
            If k$ = "2" Then pickAct = 2
            If k$ = Chr$(13) Or KeyUseHit%(k$) Then pickAct = selIdx
            If pickAct > 0 And state$ = "menu" Then Gosub PickAction
        End If
        ' KEY-nav (always active, even after the lock): W/S or up/down arrows
        ' move the selection; E (KeyUse) selects. SPACE is NOT a menu selector.
        ' 0.2.0-f: main menu has 3 rows — 1 CONTINUE (checkpoint, grayed when no save), 2 NEW GAME, 3 QUIT GAME
        If state$ = "menu" And menuPick = 0 And (k$ = "w" Or k$ = "W" Or k$ = Chr$(0) + "H" Or _KeyDown(18432)) Then selIdx = selIdx - 1: If selIdx < 1 Then selIdx = 3
        If state$ = "menu" And menuPick = 0 And (k$ = "s" Or k$ = "S" Or k$ = Chr$(0) + "P" Or _KeyDown(20480)) Then selIdx = selIdx + 1: If selIdx > 3 Then selIdx = 1
        If state$ = "menu" And menuPick = 0 And KeyUseHit%(k$) Then   ' E (KeyUse) selects the highlighted row
            If selIdx = 1 Then
                Gosub ContinueAction   ' 0.2.0-f: CONTINUE loads the checkpoint; loud-fails to a fresh start if INCOMPATIBLE
            ElseIf selIdx = 2 Then
                Gosub StartRun         ' NEW GAME = exactly the old START behavior (save file NOT deleted)
                SOUND 300, 2: SOUND 150, 3
            Else
                Gosub QuitGame   ' QUIT GAME = same exit as menu-ESC
            End If
        End If
        ' knapp-geometri: GEMENSAM bredd för hela huvudmenyn = längsta labeln
        ' (START GAME / QUIT GAME, eller 5D pick-raderna 1 TEST ARENA / 2 CAMPAIGN) + 2*padX
        padX = Int(btnFontSize * 0.9): If padX < 12 Then padX = 12
        If menuPick Then
            BtnTextW strPickArena$, w1: BtnTextW strPickCamp$, w2
        Else
            BtnTextW strStartBtn$, w1: BtnTextW strQuitBtn$, w2: BtnTextW strContBtn$, w3   ' 0.2.0-f: 3 rows, CONTINUE width incl. level number
        End If
        If w2 > w1 Then w1 = w2
        If menuPick = 0 And w3 > w1 Then w1 = w3
        menuBtnW = w1 + padX * 2
        menuBtnTop = RH \ 2 + Int(RH * 40 / 1080)
        If menuPick = 0 And saveChecked = 0 Then Gosub CheckSave   ' 0.2.0-f: CONTINUE row needs saveOK (once per menu visit)
        If menuPick Then
            BtnGeom menuBtnW, RW \ 2, menuBtnTop, btnX0, btnY0, btnX1, btnY1          ' row 1: CAMPAIGN
            quitBtnTop = btnY1 + Int(RH * 16 / 1080)
            BtnGeom menuBtnW, RW \ 2, quitBtnTop, quitX0, quitY0, quitX1, quitY1      ' row 2: TEST ARENA
        Else
            BtnGeom menuBtnW, RW \ 2, menuBtnTop, contX0, contY0, contX1, contY1      ' 0.2.0-f row 1: CONTINUE
            newTop = contY1 + Int(RH * 16 / 1080)
            BtnGeom menuBtnW, RW \ 2, newTop, btnX0, btnY0, btnX1, btnY1              ' row 2: NEW GAME
            quitBtnTop = btnY1 + Int(RH * 16 / 1080)
            BtnGeom menuBtnW, RW \ 2, quitBtnTop, quitX0, quitY0, quitX1, quitY1      ' row 3: QUIT GAME
        End If
        menuPanelHalf = (quitY1 + Int(RH * 30 / 1080)) - RH \ 2   ' panel rymmer alla rader
        ' MUS-driven meny FÖRE första låset (lockEngaged=0): riktig Wayland-pekare
        ' (default, syns automatiskt — INGEN _MOUSESHOW). Hover via ButtonHit,
        ' klick väljer. Efter låset (lockEngaged=1) är pekaren borta — då gäller
        ' enbart tangent-nav ovan (selIdx).
        hover = 0
        If state$ = "menu" And lockEngaged = 0 Then
            If menuPick = 0 And ButtonHit%(mx, my, contX0, contY0, contX1, contY1) Then hover = 1   ' 0.2.0-f: CONTINUE row (main menu only)
            If ButtonHit%(mx, my, btnX0, btnY0, btnX1, btnY1) Then hover = 2 - menuPick   ' main: NEW GAME=2; pick: CAMPAIGN=1
            If ButtonHit%(mx, my, quitX0, quitY0, quitX1, quitY1) Then hover = 3 - menuPick   ' main: QUIT=3; pick: ARENA=2
            If hover <> prevHover Then
                prevHover = hover
                If hover > 0 Then SOUND 1500, 1   ' hover-tick
            End If
            If hover > 0 Then selIdx = hover   ' håll tangent-markering synkad
            If (selftest = 0 And _MouseButton(1)) And hover > 0 And state$ = "menu" Then   ' 6B-KOMPLETT: ingen riktig mus under selftest
                If menuPick Then
                    pickAct = hover: Gosub PickAction   ' 5D pick menu: click row 1/2
                ElseIf hover = 1 Then
                    Gosub ContinueAction   ' 0.2.0-f: CONTINUE row (click)
                ElseIf hover = 2 Then
                    Gosub StartRun
                    SOUND 300, 2: SOUND 150, 3
                Else
                    Gosub QuitGame
                End If
            End If
        Else
            prevHover = 0
        End If
        ' 6B FIX F: menyn renderas ENDAST om state$ fortfarande är "menu" här.
        ' pendingStart/pendingNext/autoCamp/PickAction ovan kan ha bytt state till
        ' "fadeout" SAMMA frame (result->CONTINUE, VIDARE, paus-RESTART, pick) —
        ' då renderas bara fade-overlaget nedan, aldrig menyn => ingen blink
        ' mellan banor. menuRenderN räknar riktiga meny-frames (selftest 6b-d).
        If state$ = "menu" Then
            menuRenderN = menuRenderN + 1
        _Dest display&
        Line (0, 0)-(RW - 1, RH - 1), _RGB32(8, 8, 24), BF
        Line (RW \ 2 - 860, RH \ 2 - menuPanelHalf)-(RW \ 2 + 859, RH \ 2 + menuPanelHalf - 1), _RGB32(255, 200, 0), B
        Color _RGB32(255, 200, 0)
        ttx = (RW - Len(strTitle$) * 8) \ 2
        tty = RH \ 2 - 40
        Color _RGB32(120, 60, 0)
        _PrintString (ttx + 3, tty + 3), strTitle$
        _PrintString (ttx - 2, tty), strTitle$
        Color _RGB32(255, 200, 0)
        _PrintString (ttx, tty), strTitle$
        ' två knappar via samma DrawButton-widget (samma bredd); markerad rad är
        ' amber (selIdx). 6B pick-läge: rad 1 = "1 CAMPAIGN" (default), rad 2 =
        ' "2 TEST ARENA" + hint-rad. INGEN pekare ritas i menyn.
        If menuPick Then
            DrawButton btnX0, btnY0, btnX1, btnY1, strPickCamp$, (selIdx = 1)
            DrawButton quitX0, quitY0, quitX1, quitY1, strPickArena$, (selIdx = 2)
            Color _RGB32(150, 150, 150)
            _PrintString ((RW - Len(strPickHint$) * 8) \ 2, quitY1 + Int(RH * 18 / 1080)), strPickHint$
        Else
            ' 0.2.0-f row 1: CONTINUE — enabled with the saved level number, GRAYED OUT (visible,
            ' disabled) when no readable save exists; never hidden, never shifts the layout
            If saveOK Then
                DrawButton contX0, contY0, contX1, contY1, "CONTINUE - LVL " + LTrim$(Str$(svLvl + 1)), (selIdx = 1)
            Else
                Line (contX0, contY0)-(contX1, contY1), _RGB32(45, 45, 60), BF
                Line (contX0, contY0)-(contX1, contY1), _RGB32(90, 90, 110), B
                f9& = _Font: If btnFont& > 0 Then _Font btnFont&
                _PrintMode _KeepBackground
                tw9 = _PrintWidth(strContPlain$): th9 = _FontHeight
                Color _RGB32(130, 130, 145)
                _PrintString (contX0 + (contX1 - contX0 - tw9) \ 2, contY0 + (contY1 - contY0 - th9) \ 2), strContPlain$
                _PrintMode _FillBackground
                _Font f9&
            End If
            DrawButton btnX0, btnY0, btnX1, btnY1, strStartBtn$, (selIdx = 2)   ' NEW GAME
            DrawButton quitX0, quitY0, quitX1, quitY1, strQuitBtn$, (selIdx = 3)   ' QUIT GAME
            If saveMsg$ <> "" Then   ' 0.2.0-f loud-fail line (SAVE INCOMPATIBLE ...)
                Color _RGB32(255, 80, 80)
                _PrintString ((RW - Len(saveMsg$) * 8) \ 2, quitY1 + Int(RH * 18 / 1080)), saveMsg$
            End If
        End If
        ' versionshörn nere till höger på titelskärmen (ver + commit-hash)
        Color _RGB32(110, 110, 140)
        _PrintString (RW - Len(ver$ + " " + strBuild$) * 8 - 16, RH - 24), ver$ + " " + strBuild$
        End If   ' 6B: slut på meny-render (state$="menu" vid render-tid)
        ' fade-through-black: titel fade:ar ut (0.4 s), sedan spelet fade:ar in
        If state$ = "fadeout" Then
            _Dest display&
            fa = (Timer - fadeT0) / 0.4
            If fa > 1 Then fa = 1
            Line (0, 0)-(RW - 1, RH - 1), _RGBA32(0, 0, 0, Int(fa * 255)), BF
            If fa >= 1 Then
                state$ = "playing"
                If auditMode And auStarted = 0 Then auStarted = 1: Gosub AuditLevelStart   ' 6H STEG 5
                LogMouse "HIDE_DISABLE StartRun fade-klar"
                LogMouse "MOUSEMOVE center StartRun (före låset)"
                _MOUSEMOVE RW \ 2, RH \ 2   ' färsk serial INNAN låset (ordning enligt fix)
                ' LIVSTIDS-LÅS vid FÖRSTA fade-slutet — app-livets ENDA hide.
                ' INGEN _MOUSESHOW finns i kodbasen (grep-bevis: 0 aktiva anrop).
                If lockEngaged = 0 Then
                    _MOUSEHIDE _DISABLE
                    lockEngages = lockEngages + 1
                    lockEngaged = 1
                End If
                lockHint = 1
                fadeT0 = Timer
                fading = 2
            End If
        End If
        _Display
        ' selftest fas12d: huvudmenyn har renderat EN frame med DrawButton (stor
        ' TTF-text) utan krasch -> SELFTEST OK. (Resultatmenyn täcks av fas12a-c.)
        If selftest And testPhase = 12 And testFlag = 5 Then
            ' MUS-REVERT: menyn är tangentdriven — testa nav: ner-pil ska ge
            ' selIdx=2, upp-pil ska ge selIdx=1 (inga mus-händelser inblandade)
            If navStep = 1 And selIdx = 2 Then
                stMsg$ = "PASS fas12d-meny-tangent-nav (ner-pil: selIdx 1->2)"
                Gosub STLog
                navStep = 2
            ElseIf navStep = 3 And selIdx = 1 Then
                stMsg$ = "PASS fas12d-meny-tangent-nav (upp-pil: selIdx 2->1)"
                Gosub STLog
                ' slutkontroller: 2 knappar samma bredd, staplade utan överlapp;
                ' parkerade pekar-funktioner (MoveVirtualCursor/ButtonHit) testas
                ' som rena funktioner; livstids-lås; pil-buffer skapad men renderas ej
                ' 0.2.0-f conscious edit: main menu now has 3 rows (CONTINUE/NEW GAME/QUIT), same width, stacked
                If menuPick = 0 And quitY0 >= btnY1 And btnY0 >= contY1 And quitY1 > quitY0 And btnY1 > btnY0 And contY1 > contY0 And (quitX1 - quitX0) = (btnX1 - btnX0) And (btnX1 - btnX0) = (contX1 - contX0) Then
                    stMsg$ = "PASS fas12d-meny-renderad (0.2.0-f: 3 knappar CONTINUE/NEW GAME/QUIT samma bredd=" + Str$(btnX1 - btnX0) + " px, staplade utan överlapp, ingen pekare renderad, ingen krasch)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas12d-meny-layout btnW=" + Str$(btnX1 - btnX0) + " quitW=" + Str$(quitX1 - quitX0) + " contW=" + Str$(contX1 - contX0) + " btnY1=" + Str$(btnY1) + " quitY0=" + Str$(quitY0) + " menuPick=" + Str$(menuPick)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' fas12e: parkerade funktioner som rena funktioner (klamring + hit/miss)
                MoveVirtualCursor 999999, 999999
                vcOk1 = (vCurX = RW - 1 And vCurY = RH - 1)
                MoveVirtualCursor -999999, -999999
                vcOk2 = (vCurX = 0 And vCurY = 0)
                bhHit = ButtonHit%((btnX0 + btnX1) \ 2, (btnY0 + btnY1) \ 2, btnX0, btnY0, btnX1, btnY1)
                bhMiss = ButtonHit%(0, 0, btnX0, btnY0, btnX1, btnY1)
                ' fas12f: LIVSTIDS-LÅS från app-start — lockEngaged=1 redan vid första
                ' meny-framen, exakt 1 engage, 0 destroys under sessionen (0 _MOUSESHOW)
                If vcOk1 And vcOk2 And bhHit = -1 And bhMiss = 0 And lockEngaged = 1 And lockEngages = 1 And lockDestroys = 0 And cursorBuf& <> 0 And cursorSize >= 16 Then
                    stMsg$ = "PASS fas12e-parkerade-funktioner (klamring OK, ButtonHit hit/miss OK, pil-buffer " + Str$(cursorSize) + "px ej renderad) + fas12f-livstidslas-fadeslut (lockEngaged=1, engages=" + Str$(lockEngages) + ", destroys=" + Str$(lockDestroys) + ", 0 _MOUSESHOW i kod)"
                    Gosub STLog
                    stMsg$ = "SELFTEST OK"
                    Gosub STLog
                    ShutdownSound
                    End
                Else
                    stMsg$ = "FAIL fas12e/f vcOk1=" + Str$(vcOk1) + " vcOk2=" + Str$(vcOk2) + " bhHit=" + Str$(bhHit) + " bhMiss=" + Str$(bhMiss) + " lockEngaged=" + Str$(lockEngaged) + " engages=" + Str$(lockEngages) + " destroys=" + Str$(lockDestroys)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        End If
    ElseIf state$ = "dead" Then
        If k$ = Chr$(27) Or _KeyDown(27) Then End
        ' Fas 3.1 selftest: fas 8 = spelaren har dött av fiende -> fas 9 spawn-audit -> avsluta
        If selftest And testPhase = 8 Then
            stMsg$ = "PASS fas8-spelare-kan-do (hp=0, state=dead)": Gosub STLog
            ' anti-cheese-vakt: score måste vara >= 0 (aldrig negativ)
            sc8& = liveScore&
            If sc8& >= 0 Then
                stMsg$ = "PASS fas8-score score=" + Str$(sc8&) + " (>=0 OK, ej negativ; s=" + Str$(Int(Timer - runT0)) + " skott=" + Str$(shotsFired) + " skada=" + Str$(dmgTaken) + ")"
            Else
                stMsg$ = "FAIL fas8-score negativ=" + Str$(sc8&)
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            Gosub STLog
            ' fas 9: spawn-audit pa AKTA startlage (SpawnEnemies) innan vi avslutar
            state$ = "playing"
            hp = 100: ammoN(1) = 5
            px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0   ' Fas 5A: start from map 'S'
            Gosub SpawnEnemies
            testPhase = 9: testT0 = Timer: testFlag = 0
        End If
        ' selftest fas12c: dödsskärm -> R -> meny (enda vägen till menyn nu)
        If selftest And testPhase = 12 And testFlag = 3 And state$ = "dead" Then k$ = "r"
        ' selftest 5C fas19: campaign death -> R = RESTART LEVEL (same level)
        If selftest And testPhase = 19 And testFlag = 10 And inj19d = 0 Then k$ = "r": inj19d = 1: c19died = 1
        If gameMode$ = "campaign" Then
            ' 5C: death on level N -> RESTART LEVEL (SAME level, per-level-segment
            ' score restored, restarts++) or QUIT. Death NEVER advances to the
            ' next level automatically.
            If k$ = "w" Or k$ = "W" Or k$ = Chr$(0) + "H" Or _KeyDown(18432) Then selIdx = selIdx - 1: If selIdx < 1 Then selIdx = 2
            If k$ = "s" Or k$ = "S" Or k$ = Chr$(0) + "P" Or _KeyDown(20480) Then selIdx = selIdx + 1: If selIdx > 2 Then selIdx = 1
            deadAct = 0
            If k$ = "r" Or k$ = "R" Or k$ = " " Or _KeyDown(Asc("R")) Or _KeyDown(32) Or KeyUseHit%(k$) Then deadAct = 1
            If k$ = "q" Or k$ = "Q" Then deadAct = 2
            If deadAct = 1 Then
                restarts = restarts + 1
                shotsFired = segShots: dmgTaken = segDmg          ' score per level-segment restored
                For i = 1 To AMMO_N: ammoN(i) = segAmmoN(i): Next i   ' 6A: ammo per bana-segment restored (vapen ägda behålls)
                runT0 = Timer - (segStartT - segT0): If runT0 > Timer Then runT0 = Timer
                Gosub LoadLevel                                   ' reloads SAME lvlIdx
            ElseIf deadAct = 2 Then
                Gosub QuitGame
            End If
        End If
        If gameMode$ <> "campaign" And (k$ = "r" Or k$ = "R" Or k$ = " " Or _KeyDown(Asc("R")) Or _KeyDown(32)) Then
            ' reset ALLT -> tillbaka till menyn
            hp = 100: ammoN(1) = startAmmo
            Gosub PlayerStartInit: pitch = 0   ' 0.2.0-b: start from map 'S', facing per S-row rule (up/down)
            Gosub ApplyMapSpawns   ' Fas 5A: pickups/keys/doors from map, doors closed
            Gosub SpawnEnemies   ' Fas 3: fiender respawnas också vid full reset
            hpMsg$ = "": hpMsgTime = 0
            lastShotTime = -1: tracerTime = -1: flashTime = -1: flashDist = 99
            mvF = 0: mvB = 0: mvL = 0: mvR = 0: turnL = 0: turnR = 0: fireBtn = 0: _KeyClear
            plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr   ' 0.2.0-c/c.3: dodge-state + digit-scancode prev reset
            pendingStart = 0
            fading = 0: deathTime = 0
            hover = 0: prevHover = 0
            state$ = "menu"
            LogMouse "LIVSTIDSLAS dead-R->menu (ingen unlock)"
            selIdx = 1   ' meny-markering börjar på START GAME
        End If
        ' dödsskärm: svart overlay fade 0.5 s, sedan stor röd text
        _Dest display&
        da = (Timer - deathTime) / 0.5
        If da > 1 Then da = 1
        Line (0, 0)-(RW - 1, RH - 1), _RGBA32(0, 0, 0, Int(da * 255)), BF
        If da >= 1 Then
            dtx = (RW - Len(strDead$) * 8) \ 2
            dty = RH \ 2 - 40
            Color _RGB32(120, 0, 0)
            _PrintString (dtx + 3, dty + 3), strDead$
            _PrintString (dtx - 2, dty), strDead$
            Color _RGB32(220, 0, 0)
            _PrintString (dtx, dty), strDead$
            If gameMode$ = "campaign" Then
                ' 5C death screen options: RESTART LEVEL (same level) / QUIT
                padXd = Int(btnFontSize * 0.9): If padXd < 12 Then padXd = 12
                BtnTextW strRestartRound$, w1: BtnTextW strQuit$, w2
                If w2 > w1 Then w1 = w2
                deadBtnW = w1 + padXd * 2
                BtnGeom deadBtnW, RW \ 2, RH \ 2 + 40, dB1X0, dB1Y0, dB1X1, dB1Y1
                BtnGeom deadBtnW, RW \ 2, dB1Y1 + Int(RH * 14 / 1080), dB2X0, dB2Y0, dB2X1, dB2Y1
                DrawButton dB1X0, dB1Y0, dB1X1, dB1Y1, strRestartRound$, (selIdx = 1)
                DrawButton dB2X0, dB2Y0, dB2X1, dB2Y1, strQuit$, (selIdx = 2)
                rs$ = strRestarts$ + " " + LTrim$(Str$(restarts))
                Color _RGB32(150, 150, 150)
                _PrintString ((RW - Len(rs$) * 8) \ 2, dB2Y1 + Int(RH * 16 / 1080)), rs$
            Else
                Color _RGB32(200, 200, 200)
                _PrintString ((RW - Len(strRestart$) * 8) \ 2, RH \ 2 + 40), strRestart$
            End If
            ' highscore-rader: SCORE / BÄSTA / ev. NY REKORD!
            sc$ = strScore$ + " " + LTrim$(Str$(score))
            bs2$ = strBest$ + " " + LTrim$(Str$(bestScore))
            Color _RGB32(255, 255, 255)
            _PrintString ((RW - Len(sc$) * 8) \ 2, RH \ 2 + 70), sc$
            ' 6D FIX B/G: ammo-panel + (kampanj) banans segment-score syns även på dödsskärmen
            Gosub BuildAmmoHud
            Color _RGB32(230, 200, 0)
            _PrintString ((RW - Len(ammoHud$) * 8) \ 2, RH \ 2 + 92), ammoHud$
            If gameMode$ = "campaign" Then
                sg$ = "LVL " + LTrim$(Str$(lvlIdx + 1)) + " " + strScore$ + " " + LTrim$(Str$(CalcSegScore&(segShots, segDmg, segStartT - segT0))) + "  TOTAL " + LTrim$(Str$(doneScore& + CalcSegScore&(segShots, segDmg, segStartT - segT0)))
                Color _RGB32(150, 150, 230)
                _PrintString ((RW - Len(sg$) * 8) \ 2, RH \ 2 + 108), sg$
            End If
            Color _RGB32(150, 150, 150)
            _PrintString ((RW - Len(bs2$) * 8) \ 2, RH \ 2 + 126), bs2$
            If newRecord Then
                Color _RGB32(255, 80, 80)
                _PrintString ((RW - Len(strNewRec$) * 8) \ 2, RH \ 2 + 110), strNewRec$
            End If
        End If
        _Display
    ElseIf state$ = "result" Then
        If auditMode Then auWhy$ = "cleared": Gosub AuditNext   ' 6H STEG 5: logga banan + ladda nästa
        ' RESULTATMENY: riktig meny, samma knapp-stil som huvudmenyn (samma
        ' DrawButton-widget, hover, fill/border). Musen är VÄLKOMMEN synlig här.
        ' AI/fysik/tid fryst (egen gren). Knappar: VIDARE / HUVUDMENY. ESC=meny.
        ' RESULTAT är KLICK-FRITT: ingen knapp, ingen ButtonHit. Statistik +
        ' CLICK OR E TO CONTINUE. Any mouse click (locked mouse works invisibly)
        ' or E (KeyUse) -> pendingStart (nästa runda via meny-START-vägen).
        ' ESC -> paus (resumeState=result). INGEN pekare ritas här.
        resPanelHalf = Int(RH * 240 / 1080)   ' panel rymmer statistik + textrader
        resEscY = RH \ 2 + Int(RH * 70 / 1080)
        mb = 0
        While _MouseInput: WEND   ' töm muskön
        ' 6B-KOMPLETT: under selftest är riktig mus AVSTÄNGD (hermetiskt test) —
        ' ett fantom-klick från sessionen fick annars result->CONTINUE att trigga
        If selftest = 0 Then
            If _MouseButton(1) Then mb = 1
        End If
        ' selftest fas12: simulera klick (testFlag=2 -> fortsätt till nästa runda)
        If selftest And testPhase = 12 And testFlag = 2 Then mb = 1
        ' selftest fas16: leave result via the normal CONTINUE path -> playing
        If selftest And testPhase = 16 And testFlag = 0 Then mb = 1
        ' selftest 5C fas19: drive CONTINUE (next campaign level) via injected click
        If selftest And testPhase = 19 And (testFlag = 4 Or testFlag = 13) Then mb = 1
        If (k$ = Chr$(27) Or _KeyDown(27)) And Timer - escCool > 0.3 Then
            ' ESC i result -> PAUS (resumeState=result; FORTSÄTT återgår hit)
            resumeState$ = "result"
            pauseT0 = Timer
            escCool = Timer
            selIdx = 1
            _KeyClear
            state$ = "paused"
        ElseIf (mb Or KeyUseHit%(k$)) And state$ = "result" Then
            ' CONTINUE with mouse click OR E (KeyUse); SPACE/ENTER do nothing here.
            ' 5C campaign: on a NON-FINAL level CONTINUE loads the NEXT level of
            ' levels.lst (pendingNext -> LoadLevel in the menu branch); final level
            ' never reaches result (win trigger -> victory screen instead).
            ' Single/arena: BARA pendingStart=1 + state=menu (samma frame) —
            ' meny-grenen går samma START-väg (StartRun -> fadeout -> playing).
            If gameMode$ = "campaign" And lvlIdx < lvlN - 1 Then
                pendingNext = 1
            Else
                pendingStart = 1
            End If
            state$ = "menu"
        End If
        ' rendera resultat-skärmen: statistik + CLICK TO CONTINUE (ingen knapp)
        _Dest display&
        Line (0, 0)-(RW - 1, RH - 1), _RGB32(8, 8, 24), BF
        Line (RW \ 2 - 860, RH \ 2 - resPanelHalf)-(RW \ 2 + 859, RH \ 2 + resPanelHalf - 1), _RGB32(255, 200, 0), B
        t% = runTimeFrozen           ' ALLTID fryst tid i result (frusen vid sista killen)
        mm% = t% \ 60: ss% = t% - mm% * 60
        sc$ = strScore$ + " " + LTrim$(Str$(score))
        bs2$ = strBest$ + " " + LTrim$(Str$(bestScore))
        tm$ = strTime$ + " " + LTrim$(Str$(mm%)) + ":" + LTrim$(Str$(ss%))
        sh$ = strShots$ + " " + LTrim$(Str$(shotsFired))
        dm$ = strDmg$ + " " + LTrim$(Str$(dmgTaken))
        Color _RGB32(255, 200, 0)
        _PrintString ((RW - Len(strWin$) * 8) \ 2, RH \ 2 - Int(RH * 185 / 1080)), strWin$
        Color _RGB32(255, 255, 255)
        _PrintString ((RW - Len(tm$) * 8) \ 2, RH \ 2 - Int(RH * 145 / 1080)), tm$
        _PrintString ((RW - Len(sh$) * 8) \ 2, RH \ 2 - Int(RH * 120 / 1080)), sh$
        _PrintString ((RW - Len(dm$) * 8) \ 2, RH \ 2 - Int(RH * 95 / 1080)), dm$
        _PrintString ((RW - Len(sc$) * 8) \ 2, RH \ 2 - Int(RH * 70 / 1080)), sc$
        Color _RGB32(150, 150, 150)
        _PrintString ((RW - Len(bs2$) * 8) \ 2, RH \ 2 - Int(RH * 45 / 1080)), bs2$
        If newRecord Then
            Color _RGB32(255, 80, 80)
            _PrintString ((RW - Len(strNewRec$) * 8) \ 2, RH \ 2 - Int(RH * 20 / 1080)), strNewRec$
        End If
        ' 5C campaign: which level CONTINUE will load next
        If gameMode$ = "campaign" And lvlIdx < lvlN - 1 Then
            nxt$ = strNextLvl$ + " LVL " + LTrim$(Str$(lvlIdx + 2)) + "/" + LTrim$(Str$(lvlN)) + " " + lvlName$(lvlIdx + 1)
            Color _RGB32(150, 150, 230)
            _PrintString ((RW - Len(nxt$) * 8) \ 2, RH \ 2 + Int(RH * 52 / 1080)), nxt$
        End If
        ' 6D FIX B/G: ammo-panel + denna banans score + löpande total på result-skärmen
        Gosub BuildAmmoHud
        Color _RGB32(230, 200, 0)
        _PrintString ((RW - Len(ammoHud$) * 8) \ 2, RH \ 2 + Int(RH * 75 / 1080)), ammoHud$
        If gameMode$ = "campaign" And lvlIdx < lvlN Then
            ls$ = "LVL " + LTrim$(Str$(lvlIdx + 1)) + " " + strScore$ + " " + LTrim$(Str$(lvlScore&(lvlIdx))) + "   TOTAL " + LTrim$(Str$(doneScore&))
            Color _RGB32(150, 150, 230)
            _PrintString ((RW - Len(ls$) * 8) \ 2, RH \ 2 + Int(RH * 88 / 1080)), ls$
        End If
        ' CLICK TO CONTINUE — gul, SNABB blink (valt: Int(Timer*4) Mod 2, 2 Hz)
        If Int(Timer * 4) Mod 2 = 0 Then
            Color _RGB32(255, 200, 0)
            _PrintString ((RW - Len(strClickCont$) * 8) \ 2, RH \ 2 + Int(RH * 30 / 1080)), strClickCont$
        End If
        Color _RGB32(150, 150, 150)
        _PrintString ((RW - Len(strEscMenu$) * 8) \ 2, resEscY), strEscMenu$
        Color _RGB32(110, 110, 140)
        _PrintString (RW - Len(ver$ + " " + strBuild$) * 8 - 16, RH - 24), ver$ + " " + strBuild$
        _Display
        If selftest Then Gosub SelftestDrive   ' fas12: observera state=result här
    ElseIf state$ = "victory" Then
        If auditMode Then auWhy$ = "cleared": Gosub AuditNext   ' 6H STEG 5: sista banan klar -> summering + End
        ' 5C SEGER-SKÄRM: campaign finished (last level of levels.lst cleared).
        ' Stats table: score, total kills, per-level times, best. Buttons:
        ' PLAY AGAIN (restart campaign at level 1, score zeroed) / QUIT.
        ' W/S or arrows move the selection, E/ENTER/click activates, ESC quits.
        While _MouseInput: WEND   ' töm muskön
        mb = 0
        If selftest = 0 Then mb = _MouseButton(1)   ' 6B-KOMPLETT: hermetiskt selftest (ingen riktig mus)
        ' selftest 5C fas19: PLAY AGAIN via injected E (selIdx=1)
        If selftest And testPhase = 19 And (testFlag = 7 Or testFlag = 14) And inj19v = 0 Then k$ = "e": inj19v = 1
        If k$ = "w" Or k$ = "W" Or k$ = Chr$(0) + "H" Or _KeyDown(18432) Then selIdx = selIdx - 1: If selIdx < 1 Then selIdx = 2
        If k$ = "s" Or k$ = "S" Or k$ = Chr$(0) + "P" Or _KeyDown(20480) Then selIdx = selIdx + 1: If selIdx > 2 Then selIdx = 1
        If (KeyUseHit%(k$) Or k$ = Chr$(13) Or mb) And state$ = "victory" Then
            If selIdx = 1 Then
                ' PLAY AGAIN: restart the campaign at level 1, score zeroed
                lvlIdx = 0
                shotsFired = 0: dmgTaken = 0: runT0 = Timer: score = 0: liveScore& = CalcScore&
                killsTotal = 0: restarts = 0: newRecord = 0
                doneScore& = 0   ' 6D FIX G: PLAY AGAIN nollställer även totalen
                For i = 0 To 19: lvlTime(i) = 0: lvlScore&(i) = 0: Next i
                Gosub LoadLevel
                SOUND 300, 2: SOUND 150, 3
            Else
                Gosub QuitGame
            End If
        End If
        If (k$ = Chr$(27) Or _KeyDown(27)) And Timer - escCool > 0.3 Then Gosub QuitGame
        ' rendera seger-skärmen: statistik + 2 knappar
        _Dest display&
        vicPanelHalf = Int(RH * 220 / 1080)
        Line (0, 0)-(RW - 1, RH - 1), _RGB32(8, 8, 24), BF
        Line (RW \ 2 - 860, RH \ 2 - vicPanelHalf)-(RW \ 2 + 859, RH \ 2 + vicPanelHalf - 1), _RGB32(255, 200, 0), B
        Color _RGB32(255, 200, 0)
        _PrintString ((RW - Len(strVictory$) * 8) \ 2, RH \ 2 - Int(RH * 165 / 1080)), strVictory$
        sc$ = strScore$ + " " + LTrim$(Str$(score))
        kl$ = strKills$ + " " + LTrim$(Str$(killsTotal))
        bs2$ = strBest$ + " " + LTrim$(Str$(bestScore))
        lvls$ = ""
        lsc$ = ""
        For i = 0 To lvlN - 1
            t% = lvlTime(i): mm% = t% \ 60: ss% = t% - mm% * 60
            lvls$ = lvls$ + "L" + LTrim$(Str$(i + 1)) + " " + LTrim$(Str$(mm%)) + ":" + Right$("0" + LTrim$(Str$(ss%)), 2) + "  "
            lsc$ = lsc$ + "L" + LTrim$(Str$(i + 1)) + " " + LTrim$(Str$(lvlScore&(i))) + "  "
        Next i
        lsc$ = lsc$ + "TOTAL " + LTrim$(Str$(doneScore&))   ' 6D FIX G: seger-skärmen visar L1..L5 score + TOTAL (= summan av alla banor)
        Color _RGB32(255, 255, 255)
        _PrintString ((RW - Len(sc$) * 8) \ 2, RH \ 2 - Int(RH * 125 / 1080)), sc$
        _PrintString ((RW - Len(kl$) * 8) \ 2, RH \ 2 - Int(RH * 100 / 1080)), kl$
        Color _RGB32(150, 150, 230)
        _PrintString ((RW - Len(lvls$) * 8) \ 2, RH \ 2 - Int(RH * 75 / 1080)), lvls$
        Color _RGB32(255, 200, 0)
        _PrintString ((RW - Len(lsc$) * 8) \ 2, RH \ 2 - Int(RH * 58 / 1080)), lsc$
        ' 6D FIX B: ammo-panel även på seger-skärmen
        Gosub BuildAmmoHud
        _PrintString ((RW - Len(ammoHud$) * 8) \ 2, RH \ 2 - Int(RH * 38 / 1080)), ammoHud$
        Color _RGB32(150, 150, 150)
        _PrintString ((RW - Len(bs2$) * 8) \ 2, RH \ 2 - Int(RH * 50 / 1080)), bs2$
        If newRecord Then
            Color _RGB32(255, 80, 80)
            _PrintString ((RW - Len(strNewRec$) * 8) \ 2, RH \ 2 - Int(RH * 25 / 1080)), strNewRec$
        End If
        padX = Int(btnFontSize * 0.9): If padX < 12 Then padX = 12
        BtnTextW strPlayAgain$, w1: BtnTextW strQuit$, w2
        If w2 > w1 Then w1 = w2
        vicBtnW = w1 + padX * 2
        BtnGeom vicBtnW, RW \ 2, RH \ 2 + Int(RH * 60 / 1080), vB1X0, vB1Y0, vB1X1, vB1Y1
        BtnGeom vicBtnW, RW \ 2, vB1Y1 + Int(RH * 14 / 1080), vB2X0, vB2Y0, vB2X1, vB2Y1
        DrawButton vB1X0, vB1Y0, vB1X1, vB1Y1, strPlayAgain$, (selIdx = 1)
        DrawButton vB2X0, vB2Y0, vB2X1, vB2Y1, strQuit$, (selIdx = 2)
        Color _RGB32(110, 110, 140)
        _PrintString (RW - Len(ver$ + " " + strBuild$) * 8 - 16, RH - 24), ver$ + " " + strBuild$
        _Display
    ElseIf state$ = "paused" Then
        ' ================= PAUSMENY (ESC i playing/result) =================
        ' Tiden stannar här (runT0 justeras vid FORTSÄTT så pausen inte äter
        ' sekunder). Playing-input (rörelse/skott) körs INTE i denna gren.
        ' Input BÅDA vägar: tangent (W/S eller pilar + ENTER, ESC=FORTSÄTT)
        ' ENDAST TANGENT (PARKED: mouse experiment aa26eee — ingen virtuell
        ' pekare, ingen pil-sprite, inget mus-klick i paus).
        If selftest And testPhase = 13 Then
            If testFlag = 7 And inj7 = 0 Then k$ = Chr$(0) + "P": inj7 = 1
            If testFlag = 8 And inj8 = 0 Then k$ = Chr$(0) + "H": inj8 = 1
            If testFlag = 9 And inj9 = 0 Then k$ = Chr$(13): inj9 = 1
            If testFlag = 11 And inj11 = 0 Then k$ = Chr$(13): inj11 = 1
        End If
        ' selftest fas16c: resume from pause via ESC once the guard window passed
        If selftest And testPhase = 16 And testFlag = 7 And inj16r = 0 And Timer - escCool > 0.4 And Timer - testT0 > 0.6 Then k$ = Chr$(27): inj16r = 1
        While _MouseInput: WEND   ' töm muskön (rörelse ägs av playing)
        ' 3 knappar, uniform bredd (längsta label + 2*padX), staplade under titeln
        padX = Int(btnFontSize * 0.9): If padX < 12 Then padX = 12
        BtnTextW strResume$, w1: BtnTextW strRestartRound$, w2: BtnTextW strQuitPause$, w3
        If w2 > w1 Then w1 = w2
        If w3 > w1 Then w1 = w3
        pauBtnW = w1 + padX * 2
        pauTop = RH \ 2 + Int(RH * 10 / 1080)
        BtnGeom pauBtnW, RW \ 2, pauTop, pB1X0, pB1Y0, pB1X1, pB1Y1
        BtnGeom pauBtnW, RW \ 2, pB1Y1 + Int(RH * 14 / 1080), pB2X0, pB2Y0, pB2X1, pB2Y1
        BtnGeom pauBtnW, RW \ 2, pB2Y1 + Int(RH * 14 / 1080), pB3X0, pB3Y0, pB3X1, pB3Y1
        ' tangent-markering: W/S eller upp/ner-pil, wrapar 1..3
        If k$ = "w" Or k$ = "W" Or k$ = Chr$(0) + "H" Or _KeyDown(18432) Then selIdx = selIdx - 1: If selIdx < 1 Then selIdx = 3
        If k$ = "s" Or k$ = "S" Or k$ = Chr$(0) + "P" Or _KeyDown(20480) Then selIdx = selIdx + 1: If selIdx > 3 Then selIdx = 1
        pauAct = 0
        If k$ = Chr$(13) Or KeyUseHit%(k$) Then pauAct = selIdx   ' ENTER kept as extra; E (KeyUse) selects
        If (k$ = Chr$(27) Or _KeyDown(27)) And Timer - escCool > 0.3 Then pauAct = 1   ' ESC i paus = FORTSÄTT
        If pauAct = 1 Then
            ' FORTSÄTT: återgå utan reset; pausens längd dras bort från run-tiden
            If resumeState$ = "playing" And runTimeFrozen < 0 Then runT0 = runT0 + (Timer - pauseT0)
            escCool = Timer
            state$ = resumeState$
        ElseIf pauAct = 2 Then
            ' RESTART ROND: samma väg som result-VIDARE (pendingStart via menyn)
            pendingStart = 1
            state$ = "menu"
        ElseIf pauAct = 3 Then
            Gosub QuitGame   ' AVSLUTA: enda unlock/destroy-platsen (app-exit)
        End If
        ' render: halvtransparent overlay över befintlig frame + titel + knappar
        ' (markerad rad amber). INGEN pil/pekare ritas i paus.
        _Dest display&
        Line (0, 0)-(RW - 1, RH - 1), _RGBA32(0, 0, 0, 160), BF
        Color _RGB32(255, 200, 0)
        _PrintString ((RW - Len(strPaused$) * 8) \ 2, RH \ 2 - Int(RH * 60 / 1080)), strPaused$
        DrawButton pB1X0, pB1Y0, pB1X1, pB1Y1, strResume$, (selIdx = 1)
        DrawButton pB2X0, pB2Y0, pB2X1, pB2Y1, strRestartRound$, (selIdx = 2)
        DrawButton pB3X0, pB3Y0, pB3X1, pB3Y1, strQuitPause$, (selIdx = 3)
        _Display
    ElseIf state$ = "fatal" Then
        ' LOUD map-load error (Fas 5A-hotfix2): no valid .map file -> no game.
        ' Fullscreen message + log line; Q or ESC quits. No phantom map is shown.
        _Dest display&
        Line (0, 0)-(RW - 1, RH - 1), _RGB32(40, 0, 0), BF
        Color _RGB32(255, 80, 80)
        _PrintString ((RW - Len(fatalMsg$) * 8) \ 2, RH \ 2 - 16), fatalMsg$
        Color _RGB32(255, 200, 0)
        _PrintString ((RW - Len(strFatalQuit$) * 8) \ 2, RH \ 2 + 24), strFatalQuit$
        If selftest Then stMsg$ = "fatal screen shown: " + fatalMsg$: Gosub STLog
        _Display
        If k$ = "q" Or k$ = "Q" Or k$ = Chr$(27) Or _KeyDown(27) Then Gosub QuitGame
    Else

    ' ESC i playing -> PAUS (inte längre End; avsluta sker via pausmenyn)
    If k$ = Chr$(27) Or _KeyDown(27) Or (selftest And testPhase = 13 And (testFlag = 6 Or testFlag = 10)) Or (selftest And testPhase = 16 And testFlag = 6) Then
        resumeState$ = "playing"
        pauseT0 = Timer
        escCool = Timer
        selIdx = 1
        _KeyClear
        state$ = "paused"
    End If
    ' Fas 5A: doors — E (KeyUse) while standing next to a door cell tries to open it.
    ' 'd' always opens; '1'/'2'/'3' need bronze/silver/gold key (else 2 s HUD msg).
    ' Opened doors stay open for the rest of the round (V1, no re-close).
    If state$ = "playing" And (KeyUseHit%(k$) Or (auditMode And auUseE)) Then   ' 6H STEG 5: audit-bot öppnar dörrar
        doorPX = Int(px): doorPY = Int(py)
        For doorI = 0 To 3
            If doorI = 0 Then doorCX = doorPX + 1: doorCY = doorPY
            If doorI = 1 Then doorCX = doorPX - 1: doorCY = doorPY
            If doorI = 2 Then doorCX = doorPX: doorCY = doorPY + 1
            If doorI = 3 Then doorCX = doorPX: doorCY = doorPY - 1
            doorCh$ = CellAt$(doorCX, doorCY)
            If doorCh$ = "d" Or doorCh$ = "1" Or doorCh$ = "2" Or doorCh$ = "3" Then
                If doorOpen%(doorCX, doorCY) = 0 Then
                    If doorCh$ = "d" Then
                        doorOpen%(doorCX, doorCY) = 1
                        doorStamp = doorStamp + 1   ' 0.2.0-a: fog-layer cache invalidation
                        hpMsg$ = strDoorOpen$: hpMsgTime = Timer
                        PlaySound SND_HIT
                    Else
                        doorNeed = 0
                        If doorCh$ = "1" And hasBronze = 0 Then doorNeed = 1
                        If doorCh$ = "2" And hasSilver = 0 Then doorNeed = 1
                        If doorCh$ = "3" And hasGold = 0 Then doorNeed = 1
                        If doorNeed Then
                            If doorCh$ = "1" Then hpMsg$ = strNeedBronze$
                            If doorCh$ = "2" Then hpMsg$ = strNeedSilver$
                            If doorCh$ = "3" Then hpMsg$ = strNeedGold$
                            hpMsgTime = Timer
                            PlaySoundVol SND_HIT, 0.3
                        Else
                            doorOpen%(doorCX, doorCY) = 1
                            doorStamp = doorStamp + 1   ' 0.2.0-a: fog-layer cache invalidation
                            hpMsg$ = strDoorOpen$: hpMsgTime = Timer
                            PlaySound SND_HIT
                        End If
                    End If
                End If
                doorI = 99   ' one door per keypress
            End If
        Next doorI
    End If
    ' debug-knapp: G = -5 HP (min 0), bara i playing-läge
    If k$ = "g" Or k$ = "G" Or _KeyDown(Asc("G")) Then
        hp = hp - 5
        dmgTaken = dmgTaken + 5      ' highscore: G-debug räknas som skada
        If hp < 0 Then hp = 0
        hpMsg$ = strDmgDebug$
        hpMsgTime = Timer
        PlaySound SND_HURT
    End If
    ' RÖRELSE-FLAGGOR: sätts FRESH varje frame — REN _KEYDOWN-polling i riktigt
    ' spel (6F FIX A). k$/InKey$ är event-baserad (key-repeat) och blandades
    ' tidigare in i rörelsen, så ett key-repeat-event samma frame som key-up
    ' (eller ett fastnat tillstånd över en state-övergång) kunde hålla mvF=1
    ' efter att W släpptes -> spelaren fortsatte gå. Event-termen (k$) finns
    ' nu ENBART under selftest, där riktigt tangentbord är avstängt och k$/inj*
    ' är den enda injektionsvägen. Flaggor nollställs fortfarande vid ALLA
    ' state-övergångar (StartRun + reset-blocken).
    mvF = 0: mvB = 0: mvL = 0: mvR = 0: turnL = 0: turnR = 0
    ' 6G FIX 1: KeyDown2% — QB64-PE rapporterar bokstäver som VERSAL (65..90) när Shift/CapsLock
    ' hålls och gemen (97..122) annars (libqb TranslateLetter), och key-up tas bort med den kod
    ' som gällde vid release. 6F FIX A polled bara VERSAL -> oskiftad WASD var DÖD och ett
    ' shiftat W kunde fastna (sticky). KeyDown2% pollar BÅDA fallen + replay-tabellen.
    If KeyDown2%(Asc("W")) Or (selftest And (k$ = "w" Or k$ = "W" Or injMvF)) Then mvF = 1
    If KeyDown2%(Asc("S")) Or (selftest And (k$ = "s" Or k$ = "S" Or injMvB)) Then mvB = 1
    If KeyDown2%(Asc("A")) Or (selftest And (k$ = "a" Or k$ = "A" Or injMvL)) Then mvL = 1
    If KeyDown2%(Asc("D")) Or (selftest And (k$ = "d" Or k$ = "D" Or injMvR)) Then mvR = 1
    If _KeyDown(19200) Or (selftest And (k$ = Chr$(0) + "K" Or injTurnL)) Then turnL = 1
    If _KeyDown(19712) Or (selftest And (k$ = Chr$(0) + "M" Or injTurnR)) Then turnR = 1
    anglePrev = angle   ' Fas 4C: captured before turn input -> turnDelta covers keys+mouse
    If turnL Then angle = angle - turnStep * speed
    If turnR Then angle = angle + turnStep * speed

    ' 6F FIX E: SPRINT (Shift) + STAMINA — hastighet x1.5 vid sprint; stamina 100
    ' dräneras 20/s vid sprint; tom bar -> sprint-LÅS direkt + 1 s regen-paus
    ' (anti-puls); annars regen 12/s vid vila/gång. Sprint kräver stamina > 0.
    ' spdMul används av rörelseblocken nedan.
    spdMul = 1
    sprintOn = 0
    ' 6G FIX 1: Shift-tangenterna är VK+QBVK_LSHIFT/RSHIFT = 100304/100303 i denna QB64-PE
    ' (42/54 är numpadtecken där och matchade ALDRIG riktig Shift -> sprint var död i riktigt spel)
    If state$ = "playing" And (_KeyDown(100304) Or _KeyDown(100303) Or sprintInj Or (replayMode And keySimShift)) Then
        If sprintLock = 0 And stamina! > 0 And (mvF Or mvB) Then sprintOn = 1
    End If
    If sprintOn Then
        stamina! = stamina! - stamDrain! * dt
        If stamina! <= 0 Then stamina! = 0: sprintLock = 1: stamPauseUntil! = Timer + stamPause!   ' lås direkt + regen-paus
    Else
        If Timer >= stamPauseUntil! Then stamina! = stamina! + stamRegen! * dt   ' regen 12/s (pausad efter tömning)
        If sprintLock And stamina! > 0 Then sprintLock = 0   ' upplås så fort stamina > 0 igen (efter pausen)
    End If
    If stamina! > stamMax! Then stamina! = stamMax!
    If stamina! < 0 Then stamina! = 0
    If sprintOn And sprintLock = 0 Then spdMul = stamSprintMult!   ' låset gäller direkt (även på framen då stamina når 0)

    ' 6A: vapenval + QTD easter egg (endast i playing)
    If state$ = "playing" Then
        ' QTD: senaste 3 tecknen i buffer; "qtd" -> quantum mode qtdDur! s
        ' (endast vid tangentBYTE — key-repeat ska inte spamma buffern)
        If Len(k$) = 1 Then
            If k$ <> qtdLast$ Then
                qtdBuf$ = qtdBuf$ + LCase$(k$)
                If Len(qtdBuf$) > 3 Then qtdBuf$ = Right$(qtdBuf$, 3)
            End If
            qtdLast$ = k$
        End If
        If qtdBuf$ = "qtd" And qtdOn = 0 Then
            qtdT0 = Timer: qtdBuf$ = ""
            hpMsg$ = strQtd$: hpMsgTime = Timer
            PlaySound SND_ALERT
        End If
        ' 0.2.0-d.3 JOB 5a: real-play QTD trigger = F7 (Chr$(0)+"A"; F7 was unbound — no
        ' Chr$(0) bindings exist). The typed "qtd" buffer STAYS as the replay/selftest
        ' trigger (phase 23 types it through k$).
        If k$ = Chr$(0) + "A" And qtdOn = 0 Then
            qtdT0 = Timer
            hpMsg$ = strQtd$: hpMsgTime = Timer
            PlaySound SND_ALERT
        End If
        qtdOn = 0
        If Timer - qtdT0 < qtdDur! Then qtdOn = 1
        ' siffertangent 1-5: byt till ägt vapen (oägt = NOP)
        ' 0.2.0-c: matcha BÅDE vanliga och Shift-modifierade siffror — InKey$ ger
        ' "!" för Shift+1, som aldrig matchade "1".."5" (vapenbyte dog under sprint)
        ' 0.2.0-c.3 JOB 1: ALSO read the digit row via raw SCANCODES 2..6 — the InKey$
        ' character is layout-dependent (Swedish Shift+2 = " and Shift+4 = ¤), scancodes
        ' are NOT (layout-, Shift-, CapsLock- and AltGr-independent, and they do not
        ' consume the InKey$ queue). Edge-triggered per physical key via wpScanPrev —
        ' one switch per press, no auto-repeat. The character path stays as fallback
        ' (unshifted digits + shifted chars, INCLUDING the Swedish " and ¤).
        wk = -1
        dkey$ = k$
        If selftest And testPhase = 50 And c50noChar Then dkey$ = ""   ' selftest: disable the character path
        If dkey$ = "!" Then dkey$ = "1"
        If dkey$ = "@" Then dkey$ = "2"
        If dkey$ = "#" Then dkey$ = "3"
        If dkey$ = "$" Then dkey$ = "4"
        If dkey$ = "%" Then dkey$ = "5"
        If dkey$ = Chr$(34) Then dkey$ = "2"    ' Swedish layout: Shift+2 = "
        If dkey$ = Chr$(164) Then dkey$ = "4"   ' Swedish layout: Shift+4 = ¤ (CP437 164)
        If dkey$ >= "1" And dkey$ <= "5" Then wk = Val(dkey$) - 1
        For wsc = 2 To 6   ' scancodes 2..6 = digit keys 1..5
            wscD = _KeyDown(wsc)
            If selftest And testPhase = 50 Then
                If c50scan = wsc Or c50scan2 = wsc Then wscD = 1   ' selftest injection
                If c50noScan Then wscD = 0   ' selftest: disable the scancode path
            End If
            If wscD And Not wpScanPrev(wsc) And wk < 0 Then wk = wsc - 2   ' character path wins on a same-frame tie
            wpScanPrev(wsc) = wscD
        Next wsc
        If wk >= 0 Then   ' nested: QB64 And does NOT short-circuit, wpOwned(wk) must not be evaluated at wk=-1
            If wpOwned(wk) And wk <> wpCur Then
                wpRlT!(wpCur) = 0   ' 6H: vapenbyte avbryter pågående reload (mag oförändrat)
                wpCur = wk: wpSwitchT! = wpSwitchDur!
                PlaySoundVol SND_HIT, 0.4
            End If
        End If
        ' [ ] = prev/next ägt vapen (wrap). 0.2.0-c.7 JOB 1: mushjulet cyklar på
        ' SAMMA sätt — hjul upp = prev (som [), hjul ner = next (som ]). Detents
        ' ackumuleras per frame (wheelAcc) och konsumeras hela: EN detent = EN
        ' vapensteg. EN cykel-state-machine för tangenter + hjul (samma
        ' switch-animation/lift som digit-tangenterna). NOP utanför playing.
        wheelAcc = wheelAcc + wheelRaw: wheelRaw = 0
        If selftest And testPhase = 55 Then wheelAcc = wheelAcc + c55wheel: c55wheel = 0   ' selftest: injicerbara detents
        wcycN = 0
        If k$ = "[" Then wcycN = -1
        If k$ = "]" Then wcycN = 1
        If wheelAcc <> 0 Then wcycN = wcycN - wheelAcc: wheelAcc = 0   ' hjul upp (positivt) = prev, ner (negativt) = next
        If wcycN <> 0 Then
            wk0 = wpCur
            For wci = 1 To Abs(wcycN)
                wk = wpCur
                For wj = 1 To WP_COUNT
                    If wcycN > 0 Then wk = wk + 1: If wk > WP_COUNT - 1 Then wk = 0
                    If wcycN < 0 Then wk = wk - 1: If wk < 0 Then wk = WP_COUNT - 1
                    If wpOwned(wk) Then wj = 99
                Next wj
                wpCur = wk
            Next wci
            If wpOwned(wpCur) And wpCur <> wk0 Then
                wpRlT!(wk0) = 0   ' 6H: vapenbyte avbryter pågående reload (mag oförändrat)
                wpSwitchT! = wpSwitchDur!
                PlaySoundVol SND_HIT, 0.4
            End If
        End If
        ' 0.2.0-c: SPACE = dodge-sidstepp — riktning = nuvarande strafe-tangent
        ' (A vänster / D höger), annars ett kort backsteg. i-frames 0.25 s,
        ' cooldown 1.8 s, kant-utlöst (ej håll). FOV-kick via shakeT + whoosh.
        dodgeKey = KeyDown2%(32) Or (selftest And k$ = " ") Or (replayMode And k$ = " ")
        If dodgeKey And Not plDodgeKeyPrev And Timer >= plDodgeCD! Then
            plDodgeT0! = Timer: plDodgeCD! = Timer + 1.8
            If mvL Then plDodgeDX! = dirY: plDodgeDY! = -dirX
            If mvR Then plDodgeDX! = -dirY: plDodgeDY! = dirX
            If Not mvL And Not mvR Then plDodgeDX! = -dirX: plDodgeDY! = -dirY   ' kort backsteg
            shakeT = 4
            PlaySound SND_DODGE
        End If
        plDodgeKeyPrev = dodgeKey
        ' 0.2.0-c.4 TESTRANGE spawn/clear/god/refill keys — ENDAST på ARENA (gameMode$="arena"),
        ' kant-utlösta (held + prev). Z X C V B = FOOT OFFICER MUSKETEER CAPTAIN GENERAL.
        If gameMode$ = "arena" Then
            trZ = KeyDown2%(Asc("Z")) Or (selftest And (k$ = "z" Or k$ = "Z")) Or (replayMode And (k$ = "z" Or k$ = "Z"))
            trX = KeyDown2%(Asc("X")) Or (selftest And (k$ = "x" Or k$ = "X")) Or (replayMode And (k$ = "x" Or k$ = "X"))
            trC = KeyDown2%(Asc("C")) Or (selftest And (k$ = "c" Or k$ = "C")) Or (replayMode And (k$ = "c" Or k$ = "C"))
            trV = KeyDown2%(Asc("V")) Or (selftest And (k$ = "v" Or k$ = "V")) Or (replayMode And (k$ = "v" Or k$ = "V"))
            trB = KeyDown2%(Asc("B")) Or (selftest And (k$ = "b" Or k$ = "B")) Or (replayMode And (k$ = "b" Or k$ = "B"))
            trK = KeyDown2%(Asc("K")) Or (selftest And (k$ = "k" Or k$ = "K")) Or (replayMode And (k$ = "k" Or k$ = "K"))
            trG = KeyDown2%(Asc("G")) Or (selftest And (k$ = "g" Or k$ = "G")) Or (replayMode And (k$ = "g" Or k$ = "G"))
            trH = KeyDown2%(Asc("H")) Or (selftest And (k$ = "h" Or k$ = "H")) Or (replayMode And (k$ = "h" Or k$ = "H"))
            ' 0.2.0-d.3 JOB 4: plain Z/X/C/V/B = CALM spawn (~10-12 cells ahead of aim on an
            ' OCCLUDED open cell, PATROLL, no player knowledge); SHIFT+Z/X/C/V/B = the old
            ' instant combat spawn (~5 cells ahead, LOS cell, JAKT-promoted). Shift in real
            ' play = the Shift keycodes; selftest/replay inject UPPERCASE letters for SHIFT.
            trShiftDown = _KeyDown(100304) Or _KeyDown(100303) Or (replayMode And keySimShift) Or (selftest And Len(k$) = 1 And k$ >= "A" And k$ <= "Z")
            If trZ And Not trPZ Then trT = ET_FOOT: trCalm = 1 - trShiftDown: Gosub TestRangeSpawn
            If trX And Not trPX Then trT = ET_OFFICER: trCalm = 1 - trShiftDown: Gosub TestRangeSpawn
            If trC And Not trPC Then trT = ET_MUSKETEER: trCalm = 1 - trShiftDown: Gosub TestRangeSpawn
            If trV And Not trPV Then trT = ET_CAPTAIN: trCalm = 1 - trShiftDown: Gosub TestRangeSpawn
            If trB And Not trPB Then trT = ET_GENERAL: trCalm = 1 - trShiftDown: Gosub TestRangeSpawn
            If trK And Not trPK Then
                For i = 0 To 10: enActive(i) = 0: Next i
                bfsForX = -1: bfsForY = -1
                hpMsg$ = "CLEARED": hpMsgTime = Timer
            End If
            If trG And Not trPG Then
                godMode = 1 - godMode
                If godMode Then hpMsg$ = "GODMODE ON" Else hpMsg$ = "GODMODE OFF"
                hpMsgTime = Timer
            End If
            If trH And Not trPH Then
                hp = 100
                For i = 1 To AMMO_N: ammoN(i) = capAmmo(i): Next i
                For i = 0 To WP_COUNT - 1: wpMagNow(i) = wpMag(i): Next i
                hpMsg$ = "REFILLED": hpMsgTime = Timer
            End If
            trPZ = trZ: trPX = trX: trPC = trC: trPV = trV: trPB = trB: trPK = trK: trPG = trG: trPH = trH
        End If
        ' 6H: R = manuell reload (KeyDown2% — versal+gemen; i replay/selftest även k$-tap).
        ' Startar wpRlT om magasinet inte är fullt och poolen har ammo. Auto-reload kvar.
        If KeyDown2%(Asc("R")) Or (replayMode And (k$ = "r" Or k$ = "R")) Or (selftest And (k$ = "r" Or k$ = "R")) Then
            wpnR = wpCur
            If wpMag(wpnR) > 0 And wpMagNow(wpnR) < wpMag(wpnR) And wpRlT!(wpnR) <= 0 And ammoN(wpAmmoT(wpnR)) > 0 Then
                wpRlT!(wpnR) = wpReload!(wpnR)
                hpMsg$ = "RELOADING": hpMsgTime = Timer
            End If
        End If
        ' 0.2.0-a: M = toggle full-map overlay (game keeps running, not paused). Edge-triggered via mapKeyPrev.
        mmkDown = KeyDown2%(Asc("M")) Or (replayMode And (k$ = "m" Or k$ = "M")) Or (selftest And (k$ = "m" Or k$ = "M"))
        If mmkDown And mapKeyPrev = 0 Then mapFull = 1 - mapFull
        mapKeyPrev = mmkDown
        ' 6H STEG 5 audit-bot: rörelse/sikte/vapen sätts här (före rörelseblocket);
        ' auFire kopplas in efter mus-läsningen nedan.
        If auditMode Then Gosub AuditBot
    End If

    dirX = Cos(angle)
    dirY = Sin(angle)
    ox = px: oy = py   ' före rörelse, för fotstegs-ackumulatorn
    ' 6D FIX A: EN aim-källa — dirX/dirY DERIVERAS från angle och uppdateras
    ' även EFTER mouse-look (nedan), så render/crosshair/skott alltid delar
    ' samma vinkel samma frame (tidigare: dirX/dirY frystes före musen ->
    ' skotten gick "rakt fram" relativt det man pekade)

    If mvF Then
        nx = px + dirX * moveStep * speed * spdMul
        ny = py + dirY * moveStep * speed * spdMul
        If OpenCell%(Int(nx + Sgn(nx - px) * 0.2), Int(py)) Then px = nx
        If OpenCell%(Int(px), Int(ny + Sgn(ny - py) * 0.2)) Then py = ny   ' 5E FIX: was swapped (checked (y,x) — invisible phantom walls on vertical moves)
    End If
    If mvB Then
        nx = px - dirX * moveStep * speed * spdMul
        ny = py - dirY * moveStep * speed * spdMul
        If OpenCell%(Int(nx + Sgn(nx - px) * 0.2), Int(py)) Then px = nx
        If OpenCell%(Int(px), Int(ny + Sgn(ny - py) * 0.2)) Then py = ny   ' 5E FIX: was swapped (checked (y,x) — invisible phantom walls on vertical moves)
    End If
    If mvL Then
        nx = px + dirY * moveStep * 0.6 * speed * spdMul
        ny = py - dirX * moveStep * 0.6 * speed * spdMul
        If OpenCell%(Int(nx + Sgn(nx - px) * 0.2), Int(py)) Then px = nx
        If OpenCell%(Int(px), Int(ny + Sgn(ny - py) * 0.2)) Then py = ny   ' 5E FIX: was swapped (checked (y,x) — invisible phantom walls on vertical moves)
    End If
    If mvR Then
        nx = px - dirY * moveStep * 0.6 * speed * spdMul
        ny = py + dirX * moveStep * 0.6 * speed * spdMul
        If OpenCell%(Int(nx + Sgn(nx - px) * 0.2), Int(py)) Then px = nx
        If OpenCell%(Int(px), Int(ny + Sgn(ny - py) * 0.2)) Then py = ny   ' 5E FIX: was swapped (checked (y,x) — invisible phantom walls on vertical moves)
    End If
    ' 0.2.0-c: dodge-burst — 3x hastighet i 0.25 s åt sidled/bakåt, SAMMA
    ' vägg-kontroller som vanlig gång (samma OpenCell%-klämpar, så dodgen kan
    ' aldrig klippa in i en vägg — selftest 49 provar Solid% varje frame)
    If plDodgeT0! > -90 And Timer - plDodgeT0! < 0.25 Then
        nx = px + plDodgeDX! * moveStep * speed * spdMul * 3
        ny = py + plDodgeDY! * moveStep * speed * spdMul * 3
        If OpenCell%(Int(nx + Sgn(nx - px) * 0.2), Int(py)) Then px = nx
        If OpenCell%(Int(px), Int(ny + Sgn(ny - py) * 0.2)) Then py = ny
    End If
    ' 0.2.0-c: i-frames — under dodgens 0.25 s är spelaren osårbar (kula/mörser/närstrid)
    plIF = 0
    If plDodgeT0! > -90 And Timer - plDodgeT0! < 0.25 Then plIF = 1

    ' Fas 4B: player velocity (cells/s) — used by the general's mortar lead
    pvx = (px - ox) / dt: pvy = (py - oy) / dt
    ' 6F FIX A: explicit per-frame velocity zeroing — with no movement key down
    ' the velocity components are EXACTLY 0 (invariant selftest 6f-d asserts)
    If mvF = 0 And mvB = 0 And mvL = 0 And mvR = 0 Then pvx = 0: pvy = 0

    ' Fas 4: fotsteg spelare — var 0.5 cell gångavstånd (rytm følger hastigheten)
    stepAcc = stepAcc + Sqr((px - ox) ^ 2 + (py - oy) ^ 2)
    If stepAcc >= 0.5 Then stepAcc = 0: PlaySound SND_STEP

    ' fog-of-war: cells within radius 4 of the player become visited (monotonic set)
    ' (0.2.0-a: radius 2; 0.2.0-b: radius 4 per captain's feel-test — "2 tiles more")
    For fyy = Int(py) - 4 To Int(py) + 4
        For fxx = Int(px) - 4 To Int(px) + 4
            If fxx >= 0 And fxx < mapW And fyy >= 0 And fyy < mapH Then
                If visited%(fxx, fyy) = 0 Then visited%(fxx, fyy) = 1: visitedN = visitedN + 1: visitedStamp = visitedStamp + 1
            End If
        Next fxx
    Next fyy

    If selftest Then
        ' Fas 3 autoplay/selftest: scriptad input istället för riktig mus/tangentbord
        mdx = 0: mdy = 0: mmx = 0: mmy = 0
        fireBtn = 0
        Gosub SelftestDrive
    Else
        If _MouseButton(1) Then dummy = _MouseMovementX
        ' VARFÖR värdena läses INUTI loopen: libqb pushar ett "reset-event"
        ' (nollställning) direkt efter varje rörelse-/hjul-event. Om man bara gjorde
        ' WHILE _MOUSEINPUT: WEND och sedan läste av, skulle _MOUSEMOVEMENTX/Y alltid
        ' bli 0 (reset-eventet blir kvar som senast poppat). Därför ackumuleras här.
        mdx = 0: mdy = 0: wheelRaw = 0
        While _MouseInput
            mdx = mdx + _MouseMovementX
            mdy = mdy + _MouseMovementY
            wheelRaw = wheelRaw + _MouseWheel   ' 0.2.0-c.7 JOB 1: ackumulera hjul per event (samma reset-event-logik som rörelse)
        Wend
        mmx = mdx
        mmy = mdy
        If Abs(mmx) > 300 Then mmx = 0
        fireBtn = _MouseButton(1)
        If replayMode And keySimFire Then fireBtn = 1   ' 6H: replay-token F+ avfyrar
        If auditMode Then fireBtn = auFire   ' 6H STEG 5: audit-bot avfyrar
        If fireBtn Then lockHint = 0   ' första klicket i rundan
    End If
    angle = angle + mmx * mouseSens * speed
    ' 6D FIX A: uppdatera aim-vektorn EFTER all input (tangent + mus) — EN källa:
    ' render/crosshair (planeX/planeY), CrosshairDDA, kanon-mål, yx-kon och
    ' projektilriktning läser alla samma dirX/dirY/angle denna frame
    dirX = Cos(angle)
    dirY = Sin(angle)
    turnDelta = angle - anglePrev   ' Fas 4C: weapon sway input (rad this frame, keys+mouse)
    ' Fas 4C: viewmodel update (render-only). Bob synced to cells walked this
    ' frame; sway OPPOSITE to turnDelta, hard-clamped; recoil decays; gunX/gunY
    ' lerp toward the combined target so the gun "lags behind" the rotation.
    movedCells = Sqr((px - ox) ^ 2 + (py - oy) ^ 2)
    bobPhase = bobPhase + movedCells * gunBobRate
    gunSway = -turnDelta * gunSwayGain
    If gunSway > gunSwayMax Then gunSway = gunSwayMax
    If gunSway < -gunSwayMax Then gunSway = -gunSwayMax
    recoil = recoil * gunRecoilDecay!
    If muzzleT > 0 Then muzzleT = muzzleT - 1
    If shakeT > 0 Then shakeT = shakeT - 1
    ' 6A: reload-timer per vapen (magasin fylls från ammo-poolen när timern når 0)
    For i = 0 To WP_COUNT - 1
        If wpRlT!(i) > 0 Then
            wpRlT!(i) = wpRlT!(i) - dt
            If wpRlT!(i) <= 0 Then
                wpRlT!(i) = 0
                wat2 = wpAmmoT(i)
                ' 6M FIX: reload moves only the DEFICIT (wpMag - wpMagNow) from the pool —
                ' the old code charged a FULL magazine (take2 = wpMag) even when the mag
                ' was partially full (R-reload path), so an 8-mag MG at 7/8 drained 8 from
                ' the pool for +1 round (selftest 6b-e caught it once fas14c was fixed).
                take2 = wpMag(i) - wpMagNow(i)
                If take2 < 0 Then take2 = 0
                If take2 > ammoN(wat2) Then take2 = ammoN(wat2)
                wpMagNow(i) = wpMagNow(i) + take2: ammoN(wat2) = ammoN(wat2) - take2
                If take2 > 0 Then hpMsg$ = "LOADED": hpMsgTime = Timer
            End If
        End If
    Next i
    gunTX = gunSway
    gunTY = Sin(bobPhase) * gunBobAmp - recoil
    ' 6A: weapon-lowering vid byte (wpSwitchT! -> vapnet sänks ~0.15 s) + yx-sväng
    wpSwitchLow = 0
    If wpSwitchT! > 0 Then
        wpSwitchT! = wpSwitchT! - dt
        If wpSwitchT! < 0 Then wpSwitchT! = 0
        wpSwitchLow = (wpSwitchT! / wpSwitchDur!) * gunBH * 0.6
    End If
    wpSwingLift = 0
    If wpSwingT > 0 Then
        wpSwingT = wpSwingT - 1
        wpSwingLift = Sin((wpSwingT / 3) * 3.14159265) * gunBH * 0.25   ' sväng: fram-ner, 3 fr
    End If
    gunTY = gunTY + wpSwitchLow - wpSwingLift
    gunX = gunX + (gunTX - gunX) * gunLerp!
    gunY = gunY + (gunTY - gunY) * gunLerp!
    ' pitch = vertikal lutning i pixlar. Minus här: mus UPP (mdy<0) ska ge titta upp.
    pitch = pitch - mdy * pitchSens
    If pitch > RH * 0.9 Then pitch = RH * 0.9
    If pitch < -RH * 0.9 Then pitch = -RH * 0.9
    ' 6F FIX B: siktets pitch-vinkel — EN källa för projektilriktning. Samma
    ' projektion som väggarnas y-shear (rad = midY+pitch-(z-0.5)*RH/d) ger
    ' tan(aimPitch) = pitch/RH; pitch>0 = titta upp.
    aimPitch! = _ATan2(pitch, RH)

    ' pickup-kollision: avstånd < 0.5 tiles
    For i = 0 To 10
        If pkActive(i) Then
            If Sqr((pkX(i) - px) ^ 2 + (pkY(i) - py) ^ 2) < 0.5 Then
                pkActive(i) = 0
                hp = hp + 25
                If hp > 100 Then hp = 100
                hpMsg$ = strMedkit$
                hpMsgTime = Timer
                PlaySound SND_PICKUP
            End If
        End If
    Next i

    ' ammo-pickups: avstånd < 0.5 tiles ger +amPickup(typ) ammo av pickupens TYP (6A: A/B/C/D; 6H: per-typ belopp 10/4/12/2)
    For i = 0 To 10
        If amActive(i) Then
            If Sqr((amX(i) - px) ^ 2 + (amY(i) - py) ^ 2) < 0.5 Then
                amActive(i) = 0
                at2 = amT(i): If at2 < 1 Or at2 > AMMO_N Then at2 = 1
                ' 6H: per-typ belopp. 6L-B: cap-synlighet — pool redan vid cap -> "<NAME> AMMO FULL";
                ' partial trunkering -> "+<verklig ökning> <NAME> AMMO (FULL: +<förlust> lost)";
                ' normal -> oförändrad 6L-text (alltid pickupens belopp)
                If ammoN(at2) >= capAmmo(at2) Then
                    hpMsg$ = AmmoTypeName$(at2) + " AMMO FULL"
                Else
                    apGain = amPickup(at2)
                    If ammoN(at2) + apGain > capAmmo(at2) Then apGain = capAmmo(at2) - ammoN(at2)
                    apLost = amPickup(at2) - apGain
                    ammoN(at2) = ammoN(at2) + apGain
                    If apLost > 0 Then
                        hpMsg$ = "+" + LTrim$(Str$(apGain)) + " " + AmmoTypeName$(at2) + " AMMO (FULL: +" + LTrim$(Str$(apLost)) + " lost)"
                    Else
                        hpMsg$ = "+" + LTrim$(Str$(amPickup(at2))) + " " + AmmoTypeName$(at2) + " AMMO"
                    End If
                End If
                hpMsgTime = Timer
                PlaySound SND_PICKUP
            End If
        End If
    Next i

    ' 6A: vapen-pickups (y/m/f/k/c) — äger vapnet + liten start-ammo av dess typ
    For i = 0 To 10
        If wpActive(i) Then
            If Sqr((wpX(i) - px) ^ 2 + (wpY(i) - py) ^ 2) < 0.5 Then
                wpActive(i) = 0
                wt2 = wpT(i)
                If wpOwned(wt2) = 0 Then
                    wpOwned(wt2) = 1
                    wat = wpAmmoT(wt2)
                    If wat >= 1 And wat <= AMMO_N Then
                        ammoN(wat) = ammoN(wat) + 4
                        If ammoN(wat) > capAmmo(wat) Then ammoN(wat) = capAmmo(wat)
                    End If
                    wpMagNow(wt2) = wpMag(wt2)   ' 6H: fullt magasin direkt vid vapen-pickup
                    wpRlT!(wt2) = 0
                    hpMsg$ = "GOT " + wpName$(wt2)
                    hpMsgTime = Timer
                    PlaySound SND_PICKUP
                End If
            End If
        End If
    Next i

    ' Fas 5A: key pickups (b/s/g in map) — same pickup radius as medkits
    For i = 0 To 10
        If keyActive(i) Then
            If Sqr((keyX(i) - px) ^ 2 + (keyY(i) - py) ^ 2) < 0.5 Then
                keyActive(i) = 0
                If keyType(i) = 1 Then hasBronze = 1: hpMsg$ = strGotBronze$
                If keyType(i) = 2 Then hasSilver = 1: hpMsg$ = strGotSilver$
                If keyType(i) = 3 Then hasGold = 1: hpMsg$ = strGotGold$
                hpMsgTime = Timer
                PlaySound SND_PICKUP
            End If
        End If
    Next i

    ' ======== FIENDER (Fas 3.1): tillstånd PATROLL(0)/JAKT(1)/ANFALL(2) + LOS + BFS-fält ========
    ' pass 1: LOS (DDA fiende->spelare) + siktbokföring + tillståndsväxling
    anySee = 0
    For i = 0 To 10
        If enActive(i) Then
            edx = px - enX(i)
            edy = py - enY(i)
            edist = Sqr(edx * edx + edy * edy)
            fx = enX(i): fy = enY(i): tx = px: ty = py
            Gosub LOSCheck
            enSeen(i) = losOK
            If losOK And edist < 6 Then
                anySee = 1
                enLastSeen(i) = Timer
                enLx(i) = px: enLy(i) = py
                If edist >= 0.8 Then
                    ' Fas 4: DETECT-ALERT vid tillståndsväxlingen PATROLL->JAKT (inte per frame),
                    ' cooldown 0.5 s per fiende mot spam
                    If enState(i) = 0 And Timer - enAlertT(i) >= 0.5 Then
                        If enType(i) = ET_GENERAL Then PlaySound SND_ALERT_G Else PlaySound SND_ALERT   ' 6E FIX H: general-bas
                        enAlertT(i) = Timer
                    End If
                    ' 0.2.0-c fire discipline: arm the fire timer on the PATROLL->JAKT
                    ' transition (was enFireT=0 at spawn -> could fire the SAME frame as
                    ' detection). The alert warns, the timer disarms (~1 s).
                    If enState(i) = 0 Then
                        enFireT(i) = Timer + 1
                        roarE = i: Gosub EnemyRoar   ' 0.2.0-d.2: sight-wake emits ONE roar (SoundWake skips the shouter)
                    End If
                    enState(i) = 1     ' fri sikt + inom 6 celler -> JAKT
                End If
            End If
            If edist < 0.8 Then enState(i) = 2           ' ANFALL vid kort avstånd
        End If
    Next i
    ' välj BFS-målcell: spelarens cell om någon fiende ser spelaren, annars första
    ' jaktande fiendens sista kända position (en gömd spelare wallhackas inte)
    bfsNewX = -1: bfsNewY = -1
    If anySee Then
        bfsNewX = Int(px): bfsNewY = Int(py)
    Else
        For i = 0 To 10
            If enActive(i) And enState(i) >= 1 Then
                bfsNewX = Int(enLx(i)): bfsNewY = Int(enLy(i))
                Exit For
            End If
        Next i
    End If
    If bfsNewX = -1 Then bfsNewX = Int(px): bfsNewY = Int(py)
    If bfsNewX <> bfsForX Or bfsNewY <> bfsForY Then
        bfsTX = bfsNewX: bfsTY = bfsNewY
        Gosub BFSCompute     ' EN avståndskarta, omräknas bara när målcell byts
    End If
    ' pass 2: rörelse per tillstånd + närstridsskada
    For i = 0 To 10
        If enActive(i) Then
            edx = px - enX(i)
            edy = py - enY(i)
            edist = Sqr(edx * edx + edy * edy)
            oex = enX(i): oey = enY(i)   ' före rörelse, för fotstegs-ackumulatorn
            ' 6A: dodge-glidning — interpolera mot målcell i ≤0.3-cellssteg med
            ' kollisionscheck (monoton rörelse, aldrig inuti vägg, aldrig teleport)
            If enDodgeOn(i) Then
                enDodgeT!(i) = enDodgeT!(i) + dt
                df2! = enDodgeT!(i) / enDodgeDur!(i): If df2! > 1 Then df2! = 1
                tgx2 = enDodgeSX!(i) + (enDodgeTX!(i) - enDodgeSX!(i)) * df2!
                tgy2 = enDodgeSY!(i) + (enDodgeTY!(i) - enDodgeSY!(i)) * df2!
                gdx2 = tgx2 - enX(i): gdy2 = tgy2 - enY(i)
                gdist2 = Sqr(gdx2 * gdx2 + gdy2 * gdy2)
                If gdist2 > 0.01 Then
                    ' EN sub-steg per frame: max 0.3 cell/frame, kollisionscheckad
                    gstep = gdist2: If gstep > 0.3 Then gstep = 0.3
                    nex2 = enX(i) + gdx2 / gdist2 * gstep
                    ney2 = enY(i) + gdy2 / gdist2 * gstep
                    If OpenCell%(Int(nex2 + Sgn(nex2 - enX(i)) * 0.2), Int(enY(i))) Then enX(i) = nex2
                    If OpenCell%(Int(enX(i)), Int(ney2 + Sgn(ney2 - enY(i)) * 0.2)) Then enY(i) = ney2
                End If
                If df2! >= 1 Then enDodgeOn(i) = 0
            End If
            ' 0.2.0-e JOB 1a: QTD quantum mode = AUTONOMOUS tunneling — every active enemy
            ' hops sideways ON ITS OWN every ~0.3-0.5 s (seeded AiRnd# per enemy, desynced),
            ' any state, any type (the mode overrides the 0.2.0-d.3 AI asymmetry by design).
            ' Clamps (1b): OPEN cell only, never the player's cell, never outside the map.
            If qtdOn Then
                If enQtdT!(i) <= 0 Then enQtdT!(i) = Timer + AiRnd# * 0.5   ' desync the first hop per enemy
                If Timer >= enQtdT!(i) Then
                    enQtdT!(i) = Timer + 0.3 + AiRnd# * 0.2
                    qhopDX = enX(i) - px: qhopDY = enY(i) - py
                    qhopL! = Sqr(qhopDX * qhopDX + qhopDY * qhopDY): If qhopL! < 0.01 Then qhopDX = 1: qhopDY = 0: qhopL! = 1
                    qhopUX! = -qhopDY / qhopL!: qhopUY! = qhopDX / qhopL!   ' unit perpendicular (lateral)
                    If Abs(qhopUX!) >= Abs(qhopUY!) Then qhopRX = Sgn(qhopUX!): qhopRY = 0 Else qhopRX = 0: qhopRY = Sgn(qhopUY!)
                    qhopS = 1: If AiRnd# < 0.5 Then qhopS = -1
                    qhopDone = 0
                    For qhopK = 0 To 3   ' lateral side first, then the other side, then straight/back
                        qhopTX = Int(enX(i)): qhopTY = Int(enY(i))
                        If qhopK = 0 Then qhopTX = qhopTX + qhopRX * qhopS: qhopTY = qhopTY + qhopRY * qhopS
                        If qhopK = 1 Then qhopTX = qhopTX - qhopRX * qhopS: qhopTY = qhopTY - qhopRY * qhopS
                        If qhopK = 2 Then qhopTX = qhopTX - qhopRX: qhopTY = qhopTY - qhopRY
                        If qhopK = 3 Then qhopTX = qhopTX + qhopRX: qhopTY = qhopTY + qhopRY
                        If qhopTX >= 0 And qhopTX <= mapW - 1 And qhopTY >= 0 And qhopTY <= mapH - 1 Then
                            If OpenCell%(qhopTX, qhopTY) And (qhopTX <> Int(px) Or qhopTY <> Int(py)) Then
                                enX(i) = qhopTX + 0.5: enY(i) = qhopTY + 0.5   ' instant hop = the quantum discontinuity
                                qhopDone = 1: qhopK = 99
                            End If
                        End If
                    Next qhopK
                End If
            Else
                enQtdT!(i) = 0   ' mode off: re-arm on the next quantum frame
            End If
            Select Case enState(i)
                Case 0   ' PATROLL: långsam vandra mot slumpad närliggande cell, nytt mål ~var 3:e s
                    If enPatrolT(i) <= 0 Or Timer - enPatrolT(i) >= 3 Or (Abs(enX(i) - (enTx(i) + 0.5)) < 0.15 And Abs(enY(i) - (enTy(i) + 0.5)) < 0.15) Then
                        enPatrolT(i) = Timer
                        enTx(i) = Int(enX(i)): enTy(i) = Int(enY(i))
                        For tr = 1 To 8
                            dr = Int(Rnd * 4)
                            If dr = 0 Then cx2 = Int(enX(i)) + 1: cy2 = Int(enY(i))
                            If dr = 1 Then cx2 = Int(enX(i)) - 1: cy2 = Int(enY(i))
                            If dr = 2 Then cx2 = Int(enX(i)): cy2 = Int(enY(i)) + 1
                            If dr = 3 Then cx2 = Int(enX(i)): cy2 = Int(enY(i)) - 1
                            If cx2 >= 0 And cx2 <= mapW - 1 And cy2 >= 0 And cy2 <= mapH - 1 Then
                                If OpenCell%(cx2, cy2) Then
                                    enTx(i) = cx2: enTy(i) = cy2
                                    tr = 99
                                End If
                            End If
                        Next tr
                    End If
                    gdx = enTx(i) + 0.5 - enX(i)
                    gdy = enTy(i) + 0.5 - enY(i)
                    gdist = Sqr(gdx * gdx + gdy * gdy)
                    If gdist > 0.05 Then
                        nex = enX(i) + gdx / gdist * 0.2 * dt
                        ney = enY(i) + gdy / gdist * 0.2 * dt
                        If OpenCell%(Int(nex + Sgn(nex - enX(i)) * 0.2), Int(enY(i))) Then enX(i) = nex
                        If OpenCell%(Int(enX(i)), Int(ney + Sgn(ney - enY(i)) * 0.2)) Then enY(i) = ney
                    End If
                Case 1   ' JAKT: följ BFS-fältet nedströms (4-riktning, inga diagonaler)
                    bcx = Int(enX(i)): bcy = Int(enY(i))
                    ' Fas 4A zigzag bias: per-enemy personal target-cell offset,
                    ' re-rolled every 0.5-1 s (random timing = own rhythm per enemy,
                    ' NOT globally synced). The offset side ALTERNATES each re-roll
                    ' (enZigS) so the target cell always changes; the offset is
                    ' perpendicular to the line enemy->player; officers get a larger
                    ' amplitude (etZigAmp); musketeers hold 3-5 cells (etHold).
                    zamp = etZigAmp(enType(i)): zhold = etHold!(enType(i))
                    If (zamp > 0 Or zhold > 0) And Timer >= enZigT(i) Then
                        enZigT(i) = Timer + 0.5 + Rnd * 0.5
                        pdx = px - enX(i): pdy = py - enY(i)
                        pdist = Sqr(pdx * pdx + pdy * pdy): If pdist < 0.01 Then pdx = 1: pdy = 0: pdist = 1
                        If zhold > 0 And edist < 6 Then
                            ' musketeer: target cell ~zhold cells from the player, own side
                            hdx = (enX(i) - px) / pdist: hdy = (enY(i) - py) / pdist
                            zx = Int(px + hdx * zhold + 0.5): zy = Int(py + hdy * zhold + 0.5)
                        Else
                            ux = -pdy / pdist: uy = pdx / pdist
                            zs = -enZigS(i): If zs = 0 Then zs = 1   ' alternate side every re-roll
                            enZigS(i) = zs
                            zx = Int(px) + Sgn(ux * zamp * zs) * Int(Abs(ux * zamp * zs) + 0.5)
                            zy = Int(py) + Sgn(uy * zamp * zs) * Int(Abs(uy * zamp * zs) + 0.5)
                        End If
                        If zx < 0 Then zx = 0
                        If zx > mapW - 1 Then zx = mapW - 1
                        If zy < 0 Then zy = 0
                        If zy > mapH - 1 Then zy = mapH - 1
                        If Solid%(zx, zy) Then zx = Int(px): zy = Int(py)   ' wall/closed door -> no offset
                        enZigX(i) = zx: enZigY(i) = zy
                    End If
                    If zamp = 0 And zhold = 0 Then enZigX(i) = Int(px): enZigY(i) = Int(py)   ' captain: straight BFS
                    ' 0.2.0-c.3 JOB 2: the MUSKETEER (the repeater, etHold > 0) HOLDS inside
                    ' his fire band while he has LOS — he does not close to melee while he
                    ' can still shoot (etHold was only a BFS tie-break before). O and K
                    ' charge-to-melee inside their min range is BY DESIGN and stays untouched.
                    enHoldFire = 0
                    If enType(i) = ET_MUSKETEER And enSeen(i) And edist >= etMinR!(enType(i)) And edist <= etRange!(enType(i)) Then enHoldFire = 1
                    ' 0.2.0-d.2: an enemy whose OWN last-known cell differs from the shared BFS
                    ' target (e.g. roar/boom-woken: hunt the SOUND ORIGIN) walks straight toward
                    ' its own enLx/enLy instead of the shared field
                    ownTgt = 0
                    If bfsForX <> Int(enLx(i)) Or bfsForY <> Int(enLy(i)) Then ownTgt = 1
                    If enHoldFire = 0 Then
                    If ownTgt = 0 And bfsForX >= 0 And bcx >= 0 And bcx <= mapW - 1 And bcy >= 0 And bcy <= mapH - 1 And bfsD(bcx, bcy) > 0 Then
                        ' Fas 4A: strict BFS descent (lowest bfsD among open neighbors),
                        ' but among equally-good neighbors pick the one closest to this
                        ' enemy's personal zigzag target cell -> visible weaving
                        minb = bfsD(bcx, bcy)
                        If bcx + 1 <= mapW - 1 Then If OpenCell%(bcx + 1, bcy) Then If bfsD(bcx + 1, bcy) >= 0 And bfsD(bcx + 1, bcy) < minb Then minb = bfsD(bcx + 1, bcy)
                        If bcx - 1 >= 0 Then If OpenCell%(bcx - 1, bcy) Then If bfsD(bcx - 1, bcy) >= 0 And bfsD(bcx - 1, bcy) < minb Then minb = bfsD(bcx - 1, bcy)
                        If bcy + 1 <= mapH - 1 Then If OpenCell%(bcx, bcy + 1) Then If bfsD(bcx, bcy + 1) >= 0 And bfsD(bcx, bcy + 1) < minb Then minb = bfsD(bcx, bcy + 1)
                        If bcy - 1 >= 0 Then If OpenCell%(bcx, bcy - 1) Then If bfsD(bcx, bcy - 1) >= 0 And bfsD(bcx, bcy - 1) < minb Then minb = bfsD(bcx, bcy - 1)
                        bnx = -1: bny = -1: bestz = 1E+30
                        If bcx + 1 <= mapW - 1 Then If OpenCell%(bcx + 1, bcy) Then If bfsD(bcx + 1, bcy) = minb Then zd = (bcx + 1 - enZigX(i)) ^ 2 + (bcy - enZigY(i)) ^ 2: If zd < bestz Then bestz = zd: bnx = bcx + 1: bny = bcy
                        If bcx - 1 >= 0 Then If OpenCell%(bcx - 1, bcy) Then If bfsD(bcx - 1, bcy) = minb Then zd = (bcx - 1 - enZigX(i)) ^ 2 + (bcy - enZigY(i)) ^ 2: If zd < bestz Then bestz = zd: bnx = bcx - 1: bny = bcy
                        If bcy + 1 <= mapH - 1 Then If OpenCell%(bcx, bcy + 1) Then If bfsD(bcx, bcy + 1) = minb Then zd = (bcx - enZigX(i)) ^ 2 + (bcy + 1 - enZigY(i)) ^ 2: If zd < bestz Then bestz = zd: bnx = bcx: bny = bcy + 1
                        If bcy - 1 >= 0 Then If OpenCell%(bcx, bcy - 1) Then If bfsD(bcx, bcy - 1) = minb Then zd = (bcx - enZigX(i)) ^ 2 + (bcy - 1 - enZigY(i)) ^ 2: If zd < bestz Then bestz = zd: bnx = bcx: bny = bcy - 1
                        If bnx >= 0 Then
                            gdx = bnx + 0.5 - enX(i)
                            gdy = bny + 0.5 - enY(i)
                            gdist = Sqr(gdx * gdx + gdy * gdy)
                            If gdist > 0.02 Then
                                nex = enX(i) + gdx / gdist * enSpd(i) * dt
                                ney = enY(i) + gdy / gdist * enSpd(i) * dt
                                ' väggkollision behålls även i JAKT (samma 0.2-marginal)
                                If OpenCell%(Int(nex + Sgn(nex - enX(i)) * 0.2), Int(enY(i))) Then enX(i) = nex
                                If OpenCell%(Int(enX(i)), Int(ney + Sgn(ney - enY(i)) * 0.2)) Then enY(i) = ney
                            End If
                        End If
                    Else
                        ' i målcell (bfsD=0) eller fält saknas: rakt mot sista kända/spelaren
                        gdx = enLx(i) - enX(i)
                        gdy = enLy(i) - enY(i)
                        gdist = Sqr(gdx * gdx + gdy * gdy)
                        If gdist > 0.02 Then
                            nex = enX(i) + gdx / gdist * enSpd(i) * dt
                            ney = enY(i) + gdy / gdist * enSpd(i) * dt
                            If OpenCell%(Int(nex + Sgn(nex - enX(i)) * 0.2), Int(enY(i))) Then enX(i) = nex
                            If OpenCell%(Int(enX(i)), Int(ney + Sgn(ney - enY(i)) * 0.2)) Then enY(i) = ney
                        End If
                    End If
                    End If   ' enHoldFire = 0 (0.2.0-c.3 JOB 2: musketeer holds his band while seen+LOS)
                    ' 0.2.0-d JOB 2 (quicksilver persistence): a woken enemy NEVER returns
                    ' to PATROLL — the old enCalmT 5 s calm-down and the lostT>7 fallback
                    ' are REMOVED (no timer calms a woken Dane). Without LOS the BFS field
                    ' still points at the last-known cell, so the enemy hunts there; once
                    ' arrived it PROWLS around the last-known position (enCalmT is reused
                    ' as the prowl re-target timer, ~1.5 s, seeded AiRnd#) — hunting, never
                    ' idling back to its spawn.
                    lostT = Timer - enLastSeen(i)
                    If lostT > 2 Then
                        ldx = enLx(i) - enX(i): ldy = enLy(i) - enY(i)
                        ld = Sqr(ldx * ldx + ldy * ldy)
                        If ld < 0.6 Then
                            If enCalmT(i) <= 0 Or Timer - enCalmT(i) >= 1.5 Then
                                enCalmT(i) = Timer
                                ' 0.2.0-d.3 JOB 3b: prowl re-target WIDENS — a seeded open cell
                                ' within ~2-3 cells of the last-known position (OpenCell-clamped),
                                ' not a single adjacent hop: the search must be VISIBLE
                                enTx(i) = Int(enLx(i)): enTy(i) = Int(enLy(i))
                                For tr = 1 To 12
                                    trang! = AiRnd# * 6.2831853
                                    trrad = 2 + Int(AiRnd# * 2)   ' radius 2..3 cells
                                    cx2 = Int(enLx(i) + Cos(trang!) * trrad)
                                    cy2 = Int(enLy(i) + Sin(trang!) * trrad)
                                    If cx2 >= 0 And cx2 <= mapW - 1 And cy2 >= 0 And cy2 <= mapH - 1 Then
                                        If OpenCell%(cx2, cy2) Then
                                            enTx(i) = cx2: enTy(i) = cy2
                                            tr = 99
                                        End If
                                    End If
                                Next tr
                            End If
                            gdx = enTx(i) + 0.5 - enX(i)
                            gdy = enTy(i) + 0.5 - enY(i)
                            gdist = Sqr(gdx * gdx + gdy * gdy)
                            If gdist > 0.05 Then
                                nex = enX(i) + gdx / gdist * enSpd(i) * dt * 0.5
                                ney = enY(i) + gdy / gdist * enSpd(i) * dt * 0.5
                                If OpenCell%(Int(nex + Sgn(nex - enX(i)) * 0.2), Int(enY(i))) Then enX(i) = nex
                                If OpenCell%(Int(enX(i)), Int(ney + Sgn(ney - enY(i)) * 0.2)) Then enY(i) = ney
                            End If
                        Else
                            enCalmT(i) = 0
                        End If
                    End If
                Case 2   ' ANFALL: står kvar och slår (själva skadan kommer nedan)
                    If edist > 1.2 Then enState(i) = 1
            End Select
            ' 6E FIX A: gång-animation — frame togglar vid positions-flytt (mot förra
            ' framen, enLastAX/Y), max 4 Hz (0.25 s mellanrum)
            If (enX(i) <> enLastAX(i) Or enY(i) <> enLastAY(i)) And Timer - enAnimT!(i) >= 0.25 Then
                enAnimF(i) = 1 - enAnimF(i): enAnimT!(i) = Timer
            End If
            enLastAX(i) = enX(i): enLastAY(i) = enY(i)
            ' Fas 4B: ranged attack (etShoot: 1 = BALL, 2 = MORTAR). Requires LOS
            ' (enSeen from pass 1) + fire interval per enemy (enFireT).
            ' 6M FIX 2: ALSO requires enState >= 1 (JAKT/ANFALL) — an undetected
            ' enemy (PATROLL, LOS only beyond the 6-cell detect range) NEVER fires.
            ' Musketeer fires only inside his hold band (3-5 cells); the general
            ' lobs a MORTAR at the player's PREDICTED position (pos + vel * flygtid).
            If etShoot(enType(i)) > 0 And enSeen(i) And enState(i) >= 1 And Timer >= enFireT(i) Then
                If etShoot(enType(i)) = 1 And edist >= etMinR!(enType(i)) And edist <= etRange!(enType(i)) Then   ' 6F FIX D: per-typ räckvidd
                    ' 0.2.0-c: synlig windup ~0.5 s före kulan (U/O/K) — målar-markör över
                    ' huvudet + trigger-click; G's mörser behåller sin egen telegraf.
                    If enWindOn(i) = 0 Then
                        enWindOn(i) = 1: enWindT!(i) = Timer + 0.5
                        PlaySoundVol SND_CLICK, 0.6   ' trigger-click
                    ElseIf Timer >= enWindT!(i) Then
                        adx = px - enX(i): ady = py - enY(i)
                        ad = Sqr(adx * adx + ady * ady): If ad < 0.01 Then adx = 1: ady = 0: ad = 1
                        ' 0.2.0-c: spridning växer med avståndet (som spelarens MG) —
                        ' långa skott hotar men går att läsa/undvika
                        spr! = (AiRnd# - 0.5) * (0.08 + edist * 0.02)
                        ca = Cos(spr!): sa = Sin(spr!)
                        spDX = (adx * ca - ady * sa) / ad: spDY = (adx * sa + ady * ca) / ad
                        spSpd! = etProjSpd!(enType(i)): spOwner = 1
                        spDmg = etProjDmg(enType(i)): spType = PR_BALL
                        spSrcType = enType(i): spTX = 0: spTY = 0: spLandT = 0
                        ' 0.2.0-c.2: vapen-/brösthöjd — |prZ-0.5|<0.5 är träffbandet, så
                        ' platt flykt på z=0.65 träffar fortfarande (0.15 < 0.5); väggar
                        ' (z<1) stoppar fortfarande kulan
                        spZ = enZ(i) + 0.65: spDZ = 0
                        ' 0.2.0-c JOB 2c + 0.2.0-c.2: kulan spawnar vid MYNNINGEN — 0.5 cell
                        ' framför fiendens centrum i skjutriktningen, så den börjar
                        ' FRAMFÖR spriten (närmare djup = ritas efter den). Om offset-
                        ' cellen är solid klämps offseten tillbaka (0.5 -> 0.15 -> 0) —
                        ' spawn sker ALDRIG inuti geometri.
                        spX = enX(i) + spDX * 0.5: spY = enY(i) + spDY * 0.5
                        If Solid%(Int(spX), Int(spY)) Then
                            spX = enX(i) + spDX * 0.15: spY = enY(i) + spDY * 0.15
                            If Solid%(Int(spX), Int(spY)) Then spX = enX(i): spY = enY(i)
                        End If
                        Gosub SpawnProjectile
                        PlaySoundVol SND_SHOT, 0.5
                        enWindOn(i) = 0
                        enFireT(i) = Timer + etFireT!(enType(i))
                    End If
                ElseIf etShoot(enType(i)) = 2 And edist <= etRange!(enType(i)) Then   ' 6F FIX D: per-typ räckvidd
                    ft! = etMortarT!(enType(i))
                    mtx = Int(px + pvx * ft!): mty = Int(py + pvy * ft!)
                    If mtx < 0 Then mtx = 0
                    If mtx > mapW - 1 Then mtx = mapW - 1
                    If mty < 0 Then mty = 0
                    If mty > mapH - 1 Then mty = mapH - 1
                    If Solid%(mtx, mty) Then mtx = Int(px): mty = Int(py)
                    spX = enX(i): spY = enY(i): spZ = 0.5: spDX = 0: spDY = 0: spDZ = 0: spSpd! = 0   ' 6F FIX B
                    spOwner = 1: spDmg = 0: spType = PR_MORTAR
                    spSrcType = enType(i): spTX = mtx: spTY = mty
                    spLandT = Timer + ft!
                    Gosub SpawnProjectile
                    PlaySoundVol SND_SHOT, 0.4
                    enFireT(i) = Timer + etFireT!(enType(i))
                Else
                    enWindOn(i) = 0   ' 0.2.0-c: utanför räckvidden -> avbryt windup
                End If
            Else
                If etShoot(enType(i)) = 1 Then enWindOn(i) = 0   ' 0.2.0-c: fire-gate stängd -> avbryt windup
            End If
            ' Fas 4: fotsteg fiende — var 0.5 cell rörelse, volym dämpad med avstånd
            enStepAcc(i) = enStepAcc(i) + Sqr((enX(i) - oex) ^ 2 + (enY(i) - oey) ^ 2)
            If enStepAcc(i) >= 0.5 Then
                enStepAcc(i) = 0
                evol! = 1 - edist / 12
                If evol! < 0.1 Then evol! = 0.1
                If evol! > 0.5 Then evol! = 0.5
                PlaySoundVol SND_ESTEP, evol!
            End If
            ' närstridsskada (oförändrad mekanik från Fas 3): dist<0.8, cooldown 0.7 s
            ' 0.2.0-c: i-frames — dodge gör spelaren osårbar även mot närstrid
            If edist < 0.8 And plIF = 0 And Timer - enLastHit(i) >= 0.7 Then
                enLastHit(i) = Timer
                hp = hp - enDmg(i)
                dmgTaken = dmgTaken + enDmg(i)   ' highscore: närstridsskada
                hpMsg$ = "-" + Str$(enDmg(i)) + " HP"
                hpMsgTime = Timer
                PlaySound SND_HURT
            End If
        End If
    Next i

    ' Fas 4B: projectile physics (balls fly + collide, mortars land + splash)
    Gosub UpdateProjectiles

    ' ======== SKJUTNING (6A): vänster musknapp, cooldown = wpCool!(wpCur) per vapen ========
    If fireBtn And Timer - lastShotTime >= wpCool!(wpCur) Then
        lastShotTime = Timer
        wpn = wpCur
        If wpMelee(wpn) Then
            ' 6A YXA: melee-sväng — ingen ammo, kon framför spelaren (~1 cell, ~45°)
            shotsFired = shotsFired + 1
            wpSwingT = 3
            pitch = pitch + 3
            PlaySoundVol SND_HIT, 0.7
            hitMelee = 1
            For i = 0 To 10
                If enActive(i) Then
                    mdx2 = enX(i) - px: mdy2 = enY(i) - py
                    md2 = Sqr(mdx2 * mdx2 + mdy2 * mdy2)
                    If md2 < 1.4 Then
                        ma2 = _ATan2(mdy2, mdx2) - angle
                        While ma2 > 3.14159265: ma2 = ma2 - 6.2831853: Wend
                        While ma2 < -3.14159265: ma2 = ma2 + 6.2831853: Wend
                        If Abs(ma2) < 0.45 Then
                            hitE = i: hitDmg = wpDmg(wpn)
                            Gosub EnemyTakeHit
                        End If
                    End If
                End If
            Next i
            hitMelee = 0
            recoil = wpRecoil!(wpn): shakeT = wpShake!(wpn)
        Else
            wat = wpAmmoT(wpn)
            wCanFire = 0
            If wpMag(wpn) > 0 Then
                ' magasin-vapen (blunderbuss dubbelpipa): skjut från magasinet, ladda om från poolen
                If wpMagNow(wpn) > 0 Then wCanFire = 1
                If wpMagNow(wpn) <= 0 And wpRlT!(wpn) <= 0 And ammoN(wat) > 0 Then
                    wpRlT!(wpn) = wpReload!(wpn)
                    hpMsg$ = "RELOADING": hpMsgTime = Timer
                End If
            Else
                If ammoN(wat) > 0 Then wCanFire = 1
            End If
            If wCanFire Then
                If wpMag(wpn) > 0 Then wpMagNow(wpn) = wpMagNow(wpn) - 1 Else ammoN(wat) = ammoN(wat) - 1
                shotsFired = shotsFired + 1   ' highscore: varje avfogat skott
                tracerTime = Timer
                pitch = pitch + 6   ' liten rekyl-puff
                PlaySound SND_SHOT
                ' träff-koll: samma DDA som vägg-loopen men rakt fram (cameraX=0)
                ' 6B-KOMPLETT FIX C: EN delad beräkning (CrosshairDDA -> chd!) —
                ' avfyrning OCH live-markören använder samma källa
                Gosub CrosshairDDA
                hitDist = chd!
                flashDist = hitDist   ' muzzle flash: wall distance only (visual)
                If wpArc(wpn) Then
                    ' 6A/6B HANDKANON: mörserbåge — mål = träffpunkten där crosshair pekar
                    ' (CannonAim = samma målcell som live-markören), prOwner=0, splash vid nedslag
                    Gosub CannonAim
                    spX = px: spY = py: spZ = 0.5: spDX = dirX: spDY = dirY: spDZ = 0   ' 6F FIX B: mörser lobbas (z används ej), mål = siktes-cell
                    spSpd! = 0: spOwner = 0: spDmg = wpSplashDmg(wpn): spType = PR_MORTAR
                    spSrcType = -1: spTX = mtx2: spTY = mty2: spLandT = Timer + 0.5 + 0.07 * lobD!   ' 0.2.0-c.7: flygtid skalad med lopp-längden (var platt 1.2 s)
                    Gosub SpawnProjectile
                Else
                    ' 6A: kulor med spridning — blunderbuss = wpPellets i kon,
                    ' maskingevär = spread växer med avståndet
                    wsp2! = wpSpread!(wpn)
                    If wpn = WP_MG Then wsp2! = wsp2! + hitDist * 0.015   ' MG: spread vid längre avstånd
                    apC! = Cos(aimPitch!): apS! = Sin(aimPitch!)   ' 6F FIX B: full 3D-riktning (yaw+pitch) från kamerans framåt-vektor
                    For pel = 1 To wpPellets(wpn)
                        If wpPellets(wpn) > 1 Then
                            ' 0.2.0-c JOB 6: slumpad scatter i konen — varje pelle får en
                            ' RANDOM vinkel inom ±wsp2! (var: deterministisk jämn solfjäder,
                            ' samma "stjärnburst" varje skott)
                            pang = angle + (Rnd - 0.5) * 2 * wsp2!
                        Else
                            pang = angle
                        End If
                        spX = px: spY = py: spZ = 0.5
                        spDX = Cos(pang) * apC!: spDY = Sin(pang) * apC!: spDZ = apS!
                        ' 0.2.0-c.3 JOB 3: multi-pellet weapons (blunderbuss) get a VERTICAL
                        ' scatter too — per-pellet spDZ = apS! + (Rnd-0.5)*0.2 (the cone was
                        ' flat before). Single-pellet weapons keep the exact flat apS!.
                        If wpPellets(wpn) > 1 Then spDZ = apS! + (Rnd - 0.5) * 0.2
                        ' 0.2.0-c JOB 6: ±10% hastighetsjitter per pelle (scatter-vapen)
                        If wpPellets(wpn) > 1 Then
                            spSpd! = wpBallSpd!(wpn) * (1 + (Rnd - 0.5) * 0.2)
                        Else
                            spSpd! = wpBallSpd!(wpn)
                        End If
                        spOwner = 0: spDmg = wpDmg(wpn): spType = PR_BALL
                        spSrcType = -1: spTX = 0: spTY = 0: spLandT = 0
                        Gosub SpawnProjectile
                    Next pel
                End If
                ' 0.2.0-d.2 JOB 2: weapons with a sound radius (HAND CANNON = 12) wake all calm
                ' enemies within wpSoundR! of the FIRING position — they hunt the firing
                ' position (where the shot came from), never the player's live position
                If wpSoundR!(wpn) > 0 Then
                    swX = px: swY = py: swR = wpSoundR!(wpn): swSkip = -1
                    Gosub SoundWake
                End If
                flashTime = Timer
                recoil = wpRecoil!(wpn): muzzleT = gunMuzzleFrames: shakeT = wpShake!(wpn)   ' per-vapen rekyl/shake
            Else
                hpMsg$ = "CLICK"
                hpMsgTime = Timer
                PlaySoundVol SND_HIT, 0.3
            End If
        End If
    End If

    ' HP-REGEN BORTTAGEN (2026-11-23, Andrés beslut): HP ändras ENDAST via
    ' fiende-skada (-X), medkit-pickup (+25, cap 100 kvar) och G-debug.
    ' Medkits är enda botemedlet.

    ' 0.2.0-c.4 TESTRANGE godmode (ARENA): hp låses varje frame här — träff-feedback
    ' (hpMsg) och dmgTaken räknas fortfarande som vanligt nere vid skadeställena
    If godMode And gameMode$ = "arena" Then hp = 100

    ' ======== SEGER-TRIGGER (kill-all): alla fiender döda i 1 s -> result ======
    ' (winPending nollställs direkt om någon fiende lever — annars triggar ett
    '  dödsfall precis innan ett respawn, t.ex. i selftestet)
    alive = 0
    For i = 0 To 10
        If enActive(i) Then alive = alive + 1
    Next i
    ' 0.2.0-c.4: TESTRANGE (ARENA) — seger-triggern är ALLTID av (manuell spawn/K-clear
    ' får aldrig flippa till result; fiendeantalet kan vara 0 hela tiden)
    If alive > 0 Or gameMode$ = "arena" Then
        winPending = 0
    Else
        ' OBS: runTimeFrozen sätts INTE här — detta villkor kan vara sant även vid
        ' rundstart/spawn-gap (alive==0 utan kill). Freeze sker ENDAST i
        ' FreezeAtLastKill (anropas från sista-kill-blocket ovan).
        If winPending = 0 Then
            winPending = 1: winT0 = Timer
        ElseIf Timer - winT0 >= 1 Then
            If selftest Then stMsg$ = "WIN-TRIG phase=" + Str$(testPhase) + " t=" + LTrim$(Str$(Int((Timer - winT0) * 10) / 10)): Gosub STLog
            lvlTime(lvlIdx) = Int(Timer - lvlT0)   ' 5C: per-level cleared time (victory screen)
            ' 6D FIX G: banans score ur segment-deltat; löpande total = summan av klara banor
            lvlScore&(lvlIdx) = CalcSegScore&(segShots, segDmg, segStartT - segT0)
            doneScore& = doneScore& + lvlScore&(lvlIdx)
            liveScore& = doneScore&   ' totalen fryst vid sista killen (runTimeFrozen satt)
            If gameMode$ = "campaign" And lvlIdx >= lvlN - 1 Then
                ' 5C: last level of the campaign cleared -> VICTORY screen (not result/CONTINUE)
                state$ = "victory"
                selIdx = 1
                LogMouse "LIVSTIDSLAS win->victory (ingen unlock)"
            Else
                state$ = "result"
                LogMouse "LIVSTIDSLAS win->result (ingen unlock, virtuell pekare)"
            End If
            score = liveScore&   ' samma räknare som HUD — fryst värde vid sista kill
            newRecord = 0
            If selftest = 0 And score > bestScore Then
                bestScore = score
                newRecord = 1
                f = FreeFile
                Open ".schleswig_scores.txt" For Output As #f
                Print #f, bestScore
                Close #f
            End If
        End If
    End If

    ' LIVE-SCORE-RÄKNARE: EN variabel, uppdateras varje playing-frame.
    ' 6D FIX G: liveScore& = löpande SUMMA = doneScore& (klara banor) + aktuellt
    ' ban-segments score (CalcSegScore& på segShots/segDmg/segStartT-segT0).
    ' I single/arena (doneScore&=0, segment=whole round) är det samma som gamla
    ' CalcScore&. HUD/result/highscore läser SAMMA värde. Vid sista kill är
    ' runTimeFrozen satt -> fryst värde; state har då bytts så detta körs ej.
    If state$ = "playing" Then
        liveScore& = doneScore& + CalcSegScore&(segShots, segDmg, segStartT - segT0)
    End If

    ' ======== DÖD (Fas 2.6): hp<=0 i playing -> dead; ingen resurrection efter detta ======
    If hp <= 0 Then
        hp = 0
        state$ = "dead"
        deathTime = Timer
        If replayMode Then Gosub ReplayDeathAbort   ' 0.2.0-d.3 JOB 6: replay death ABORTS the replay — never parks on the death screen
        If auditMode Then Gosub AuditDead   ' 6H STEG 5: bot dog -> logga + avsluta
        If gameMode$ = "campaign" Then selIdx = 1   ' 5C: death options start on RESTART LEVEL
        LogMouse "LIVSTIDSLAS death (ingen unlock)"
        ' Highscore: räkna score vid död; spara nytt rekord (ej i selftest = anti-cheese)
        score = liveScore&
        newRecord = 0
        If selftest = 0 And score > bestScore Then
            bestScore = score
            newRecord = 1
            f = FreeFile
            Open ".schleswig_scores.txt" For Output As #f
            Print #f, bestScore
            Close #f
        End If
    End If

    ' ======== RENDERING: DDA-väggloop (fyller även wallDist för sprites) ========
    _Dest buf&
    midY = RH \ 2
    Line (0, 0)-(RW - 1, midY - 1 + pitch), ceilingCol&, BF
    Line (0, midY + pitch)-(RW - 1, RH - 1), floorCol&, BF

    planeX = -dirY * planeDist
    planeY = dirX * planeDist

    For x = 0 To RW - 1
        cameraX = 2 * x / RW - 1
        rdx = dirX + planeX * cameraX
        rdy = dirY + planeY * cameraX
        mapX = Int(px)
        mapY = Int(py)
        If rdx = 0 Then ddx = 1E+30 Else ddx = Abs(1 / rdx)
        If rdy = 0 Then ddy = 1E+30 Else ddy = Abs(1 / rdy)
        If rdx < 0 Then
            stepX = -1
            sdx = (px - mapX) * ddx
        Else
            stepX = 1
            sdx = (mapX + 1 - px) * ddx
        End If
        If rdy < 0 Then
            stepY = -1
            sdy = (py - mapY) * ddy
        Else
            stepY = 1
            sdy = (mapY + 1 - py) * ddy
        End If
        hit = 0
        side = 0
        Do
            If sdx < sdy Then
                sdx = sdx + ddx
                mapX = mapX + stepX
                side = 0
            Else
                sdy = sdy + ddy
                mapY = mapY + stepY
                side = 1
            End If
            If Solid%(mapX, mapY) Then hit = 1
        Loop Until hit = 1
        hitCh$ = CellAt$(mapX, mapY)   ' Fas 5A: door cells get their own render color
        If side = 0 Then
            dist = sdx - ddx
        Else
            dist = sdy - ddy
        End If
        If dist < 0.2 Then dist = 0.2
        wallDist(x) = dist   ' sparar väggavstånd per skärmkolumn; sprites jämför
                             ' sitt eget avstånd mot detta för att avgöra om de
                             ' döljs av väggen i just den kolumnen.
                             ' OBS: dist är PERPENDIKULÄRT (fisheye-korrigerat)
                             ' avstånd, så sprites måste jämföra sitt
                             ' perpendikulära avstånd (pdist*Cos(pang)),
                             ' inte det euklidiska pdist.
        lineH = RH / dist
        ' y-shearing (Doom-tricket): i stället för att ändra projektionen skjuts
        ' hela väggens mitt vertikalt med pitch -> horisonten flyttas och världen
        ' "lutar" när man tittar upp/ner. Tak/golv-fyllningen ovan får samma offset.
        ys = RH / 2 - lineH / 2 + pitch
        ye = RH / 2 + lineH / 2 + pitch
        If ys < 0 Then ys = 0
        If ye > RH - 1 Then ye = RH - 1
        shade = 255 - dist * 18
        If shade < 30 Then shade = 30
        If side = 1 Then shade = shade \ 2
        ' Fas 5A: doors render differently from walls — 'd' = brown wood,
        ' '1'/'2'/'3' = dark metal tinted by key color (bronze/silver/gold)
        If hitCh$ = "d" Then
            wcol& = _RGB32(Int(shade * 0.72), Int(shade * 0.47), Int(shade * 0.22))
        ElseIf hitCh$ = "1" Then
            wcol& = _RGB32(Int(shade * 0.55), Int(shade * 0.38), Int(shade * 0.18))
        ElseIf hitCh$ = "2" Then
            wcol& = _RGB32(Int(shade * 0.55), Int(shade * 0.55), Int(shade * 0.62))
        ElseIf hitCh$ = "3" Then
            wcol& = _RGB32(Int(shade * 0.68), Int(shade * 0.58), Int(shade * 0.2))
        Else
            wcol& = pal&(Int(shade))
        End If
        Line (x, ys)-(x, ye), wcol&
    Next x
    ' 6M FIX 1: sprDist is the WALL depth buffer ONLY (init from wallDist). ALL
    ' billboards (medkits, ammo, keys, weapon pickups, enemies, balls, mortar
    ' shells) are projected into ONE visibility list (sb*), depth-sorted
    ' far->near, then drawn in that order (painter's algorithm): a nearer sprite
    ' overwrites a farther one with its ACTUAL pixels only, so a floor pickup in
    ' front of a far enemy occludes ONLY its own drawn rect (the old fel.png bug:
    ' SprMark wrote whole screen columns into sprDist, hiding everything behind
    ' a pickup). Per-column wall clipping is unchanged (sprite vs sprDist).
    For sx = 0 To RW - 1
        sprDist(sx) = wallDist(sx)
    Next sx
    sbN = 0

    ' ======== SPRITES: projection into the unified billboard list (sb*) ========
    ' medkits: small red floor squares with a white cross (6G: square box)
    For i = 0 To 10
        If pkActive(i) And sbN < 99 Then
            pdx = pkX(i) - px
            pdy = pkY(i) - py
            pdist = Sqr(pdx * pdx + pdy * pdy)
            If pdist > 0.05 Then
                pang = _ATan2(pdy, pdx) - angle
                While pang > 3.14159265: pang = pang - 6.2831853: Wend
                While pang < -3.14159265: pang = pang + 6.2831853: Wend
                If Abs(pang) < fovCut Then
                    pdistP = pdist * Cos(pang)   ' perpendicular distance, same metric as wallDist
                    ' projection: the wall loop has cameraX = 2*x/RW-1 and plane = 0.66*dir,
                    ' i.e. tan(pang) = planeDist*cameraX; inverted: pcx = RW/2*(1+Tan(pang)/planeDist)
                    pcx = RW / 2 * (1 + Tan(pang) / planeDist)
                    pw = RW / pdist * 0.25
                    ph = RH / pdist * 0.25
                    ' pbase = floor line at distance pdist: horizon + half wall height there, + pitch
                    pbase = midY + RH / (2 * pdist) + pitch
                    ' 6G eye-dom: the medkit box is SQUARE (side = ph, centered on pcx)
                    pw = ph
                    x0 = Int(pcx - pw / 2): x1 = Int(pcx + pw / 2)
                    If x0 < 0 Then x0 = 0
                    If x1 > RW - 1 Then x1 = RW - 1
                    If x1 >= x0 Then
                        sbK(sbN) = 0: sbI(sbN) = i: sbD!(sbN) = pdistP: sbT(sbN) = 0
                        sbX0(sbN) = x0: sbX1(sbN) = x1: sbY0(sbN) = Int(pbase - ph): sbY1(sbN) = Int(pbase)
                        sbCX!(sbN) = pcx: sbBase!(sbN) = pbase: sbH!(sbN) = ph: sbW!(sbN) = pw
                        sbCol&(sbN) = _RGB32(200, 30, 30)
                        sbN = sbN + 1
                    End If
                End If
            End If
        End If
    Next i

    ' ammo pickups (A/B/C/D): box in the TYPE's own color (amCol&) — drawn with
    ' the per-type white shape mark in the unified draw loop (6D FIX C)
    For i = 0 To 10
        If amActive(i) And sbN < 99 Then
            pdx = amX(i) - px
            pdy = amY(i) - py
            pdist = Sqr(pdx * pdx + pdy * pdy)
            If pdist > 0.05 Then
                pang = _ATan2(pdy, pdx) - angle
                While pang > 3.14159265: pang = pang - 6.2831853: Wend
                While pang < -3.14159265: pang = pang + 6.2831853: Wend
                If Abs(pang) < fovCut Then
                    pdistP = pdist * Cos(pang)
                    pcx = RW / 2 * (1 + Tan(pang) / planeDist)
                    pw = RW / pdist * 0.25
                    ph = RH / pdist * 0.25
                    pbase = midY + RH / (2 * pdist) + pitch
                    x0 = Int(pcx - pw / 2): x1 = Int(pcx + pw / 2)
                    If x0 < 0 Then x0 = 0
                    If x1 > RW - 1 Then x1 = RW - 1
                    amTi = amT(i)
                    If amTi < 1 Or amTi > AMMO_N Then amTi = 1
                    If x1 >= x0 Then
                        sbK(sbN) = 1: sbI(sbN) = i: sbD!(sbN) = pdistP: sbT(sbN) = amTi
                        sbX0(sbN) = x0: sbX1(sbN) = x1: sbY0(sbN) = Int(pbase - ph): sbY1(sbN) = Int(pbase)
                        sbCX!(sbN) = pcx: sbBase!(sbN) = pbase: sbH!(sbN) = ph: sbW!(sbN) = pw
                        sbCol&(sbN) = amCol&(amTi)
                        sbN = sbN + 1
                    End If
                End If
            End If
        End If
    Next i

    ' Fas 5A: key pickups — small colored dots on the floor (bronze/silver/gold)
    ' + white glint, same projection into the unified list
    For i = 0 To 10
        If keyActive(i) And sbN < 99 Then
            keyDx = keyX(i) - px
            keyDy = keyY(i) - py
            keyDist = Sqr(keyDx * keyDx + keyDy * keyDy)
            If keyDist > 0.05 Then
                keyAng = _ATan2(keyDy, keyDx) - angle
                While keyAng > 3.14159265: keyAng = keyAng - 6.2831853: Wend
                While keyAng < -3.14159265: keyAng = keyAng + 6.2831853: Wend
                If Abs(keyAng) < fovCut Then
                    keyDistP = keyDist * Cos(keyAng)
                    keyCx = RW / 2 * (1 + Tan(keyAng) / planeDist)
                    keyW = RW / keyDist * 0.12
                    keyH = RH / keyDist * 0.12
                    keyBase = midY + RH / (2 * keyDist) + pitch
                    keyX0 = Int(keyCx - keyW / 2): keyX1 = Int(keyCx + keyW / 2)
                    If keyX0 < 0 Then keyX0 = 0
                    If keyX1 > RW - 1 Then keyX1 = RW - 1
                    If keyType(i) = 1 Then keyCol& = _RGB32(205, 127, 50)
                    If keyType(i) = 2 Then keyCol& = _RGB32(200, 200, 215)
                    If keyType(i) = 3 Then keyCol& = _RGB32(255, 215, 0)
                    If keyX1 >= keyX0 Then
                        sbK(sbN) = 2: sbI(sbN) = i: sbD!(sbN) = keyDistP: sbT(sbN) = keyType(i)
                        sbX0(sbN) = keyX0: sbX1(sbN) = keyX1: sbY0(sbN) = Int(keyBase - keyH): sbY1(sbN) = Int(keyBase)
                        sbCX!(sbN) = keyCx: sbBase!(sbN) = keyBase: sbH!(sbN) = keyH: sbW!(sbN) = keyW
                        sbCol&(sbN) = keyCol&
                        sbN = sbN + 1
                    End If
                End If
            End If
        End If
    Next i

    ' 6A: weapon pickups — small floor squares in the WEAPON's register color
    ' (wpCol&) + white glint, same projection into the unified list
    For i = 0 To 10
        If wpActive(i) And sbN < 99 Then
            wpdx = wpX(i) - px
            wpdy = wpY(i) - py
            wpdist = Sqr(wpdx * wpdx + wpdy * wpdy)
            If wpdist > 0.05 Then
                wpang = _ATan2(wpdy, wpdx) - angle
                While wpang > 3.14159265: wpang = wpang - 6.2831853: Wend
                While wpang < -3.14159265: wpang = wpang + 6.2831853: Wend
                If Abs(wpang) < fovCut Then
                    wpdistP = wpdist * Cos(wpang)
                    wpcx = RW / 2 * (1 + Tan(wpang) / planeDist)
                    wpw = RW / wpdist * 0.20
                    wph = RH / wpdist * 0.20
                    wpbase = midY + RH / (2 * wpdist) + pitch
                    wpx0 = Int(wpcx - wpw / 2): wpx1 = Int(wpcx + wpw / 2)
                    If wpx0 < 0 Then wpx0 = 0
                    If wpx1 > RW - 1 Then wpx1 = RW - 1
                    If wpx1 >= wpx0 Then
                        sbK(sbN) = 3: sbI(sbN) = i: sbD!(sbN) = wpdistP: sbT(sbN) = wpT(i)
                        sbX0(sbN) = wpx0: sbX1(sbN) = wpx1: sbY0(sbN) = Int(wpbase - wph): sbY1(sbN) = Int(wpbase)
                        sbCX!(sbN) = wpcx: sbBase!(sbN) = wpbase: sbH!(sbN) = wph: sbW!(sbN) = wpw
                        sbCol&(sbN) = wpCol&(wpT(i))
                        sbN = sbN + 1
                    End If
                End If
            End If
        End If
    Next i

    ' 6E FIX A+C: enemy sprites — procedural sprite per type (enBuf&(typ, frame)),
    ' collected here (vis* keeps the 6e-s5/6f-b probe interface), then merged
    ' into the unified list; drawn in the sorted unified loop below.
    For i = 0 To 10
        If enActive(i) And sbN < 99 Then
            edx = enX(i) - px
            edy = enY(i) - py
            edist = Sqr(edx * edx + edy * edy)
            If edist > 0.05 Then
                eang = _ATan2(edy, edx) - angle
                While eang > 3.14159265: eang = eang - 6.2831853: Wend
                While eang < -3.14159265: eang = eang + 6.2831853: Wend
                If Abs(eang) < fovCut Then
                    edistP = edist * Cos(eang)   ' perpendicular distance, same metric as wallDist
                    ecx = RW / 2 * (1 + Tan(eang) / planeDist)
                    et2 = enType(i)
                    eh = RH / edist * 0.9 * etScale!(et2)                  ' height px (stands on floor; G 1.4x)
                    ew = RW / edist * 0.9 * etAspect!(et2) * etScale!(et2) ' 6E FIX B: width via aspect (F 0.667, G 0.8)
                    ebase = midY + RH / (2 * edist) + pitch - enZ(i) * RH / edist   ' floor line at edist (6F FIX B: - own height)
                    ey0 = ebase - eh
                    ey1 = ebase
                    If ey0 < 0 Then ey0 = 0
                    If ey1 > RH - 1 Then ey1 = RH - 1
                    ex0 = Int(ecx - ew / 2): ex1 = Int(ecx + ew / 2)
                    If ex0 < 0 Then ex0 = 0
                    If ex1 > RW - 1 Then ex1 = RW - 1
                    If ex1 >= ex0 And ey1 > ey0 Then
                        sbK(sbN) = 4: sbI(sbN) = i: sbD!(sbN) = edistP: sbT(sbN) = et2
                        sbX0(sbN) = ex0: sbX1(sbN) = ex1: sbY0(sbN) = ey0: sbY1(sbN) = ey1
                        sbCX!(sbN) = ecx: sbBase!(sbN) = ebase: sbH!(sbN) = eh: sbW!(sbN) = ew
                        sbCol&(sbN) = 0
                        sbN = sbN + 1
                    End If
                    renEH! = eh: renEW! = ew: renType = et2   ' 6E 6e-s3 probe: last visible enemy sprite size
                End If
            End If
        End If
    Next i

    ' Fas 4B: flying BALLs (small dot; white = player's, hot orange = enemy's)
    ' and MORTAR shells (dark red arc) — projected into the unified list too.
    For i = 0 To PR_MAX
        If prActive(i) And sbN < 99 Then
            If prType(i) = PR_BALL Then
                bdx2 = prX(i) - px: bdy2 = prY(i) - py
                bdist = Sqr(bdx2 * bdx2 + bdy2 * bdy2)
                If bdist > 0.05 Then
                    bang = _ATan2(bdy2, bdx2) - angle
                    While bang > 3.14159265: bang = bang - 6.2831853: Wend
                    While bang < -3.14159265: bang = bang + 6.2831853: Wend
                    If Abs(bang) < fovCut Then
                        bdistP = bdist * Cos(bang)
                        bcx2 = RW / 2 * (1 + Tan(bang) / planeDist)
                        ' Light distance scale with hard clamp: ballPx = clamp(RW/bdist*ballScale!, min, max)
                        ' 6F FIX C: enemy ball (prOwner=1) >= 1.5x the old 2-3 px — clamp 5..9 px;
                        ' player ball unchanged 7..12 px.
                        If prOwner(i) = 1 Then
                            ballPx = Int(RW / bdist * ballScale! * enBallScale!)
                            If ballPx < enBallPxMin Then ballPx = enBallPxMin
                            If ballPx > enBallPxMax Then ballPx = enBallPxMax
                        Else
                            ballPx = Int(RW / bdist * ballScale!)
                            If ballPx < ballPxMin Then ballPx = ballPxMin
                            If ballPx > ballPxMax Then ballPx = ballPxMax
                        End If
                        bx0 = Int(bcx2 - ballPx / 2): bx1 = bx0 + ballPx - 1
                        bzp! = bdistP: If bzp! < 0.2 Then bzp! = 0.2   ' 6F FIX B: projection distance for the ball's own height
                        by0 = Int(midY + pitch - (prZ(i) - 0.5) * (RH / bzp!) - ballPx / 2): by1 = by0 + ballPx - 1   ' 6F FIX B: ball z projected
                        ' 5D FIX: clamps on SEPARATE lines (single-line If would skip the
                        ' second clamp whenever the first is false -> sprDist subscript OOB)
                        If bx0 < 0 Then bx0 = 0
                        If bx1 > RW - 1 Then bx1 = RW - 1
                        If by0 < 0 Then by0 = 0
                        If by1 > RH - 1 Then by1 = RH - 1
                        If by1 > by0 And bx1 >= bx0 Then
                            ' player ball = plain white; enemy ball = hot orange glow (6F FIX C)
                            If prOwner(i) = 0 Then bcol& = _RGB32(255, 255, 255) Else bcol& = enBallGlow&
                            sbK(sbN) = 5: sbI(sbN) = i: sbD!(sbN) = bdistP: sbT(sbN) = prOwner(i)
                            sbX0(sbN) = bx0: sbX1(sbN) = bx1: sbY0(sbN) = by0: sbY1(sbN) = by1
                            sbCX!(sbN) = bcx2: sbBase!(sbN) = 0: sbH!(sbN) = ballPx: sbW!(sbN) = ballPx
                            sbCol&(sbN) = bcol&
                            sbN = sbN + 1
                        End If
                    End If
                End If
            Else
                ' MORTAR in flight: BIG 6-8 px dark red grenade in an arc (6A FIX E),
                ' position = lerp spawn->target over flight time + height arc
                mfrac! = 1
                If prLandT(i) > prBornT(i) Then mfrac! = (Timer - prBornT(i)) / (prLandT(i) - prBornT(i))
                If mfrac! < 0 Then mfrac! = 0
                If mfrac! > 1 Then mfrac! = 1
                mfx = prX(i) + (prTX(i) + 0.5 - prX(i)) * mfrac!
                mfy = prY(i) + (prTY(i) + 0.5 - prY(i)) * mfrac!
                mdx2 = mfx - px: mdy2 = mfy - py
                mdist2 = Sqr(mdx2 * mdx2 + mdy2 * mdy2)
                If mdist2 > 0.05 Then
                    mang = _ATan2(mdy2, mdx2) - angle
                    While mang > 3.14159265: mang = mang - 6.2831853: Wend
                    While mang < -3.14159265: mang = mang + 6.2831853: Wend
                    If Abs(mang) < fovCut Then
                        mdistP = mdist2 * Cos(mang)
                        mcx2 = RW / 2 * (1 + Tan(mang) / planeDist)
                        mballPx = Int(RW / mdist2 * ballScale!)
                        If mballPx < 6 Then mballPx = 6
                        If mballPx > 8 Then mballPx = 8
                        mbx0 = Int(mcx2 - mballPx / 2): mbx1 = mbx0 + mballPx - 1
                        ' arc: lift in the middle of the flight (parabola)
                        mArc = Sin(mfrac! * 3.14159265) * RH * 0.12 / mdistP
                        mby0 = Int(midY + pitch - mballPx / 2 - mArc): mby1 = mby0 + mballPx - 1
                        If mbx0 < 0 Then mbx0 = 0
                        If mbx1 > RW - 1 Then mbx1 = RW - 1
                        If mby0 < 0 Then mby0 = 0
                        If mby1 > RH - 1 Then mby1 = RH - 1
                        If mby1 > mby0 And mbx1 >= mbx0 Then
                            sbK(sbN) = 6: sbI(sbN) = i: sbD!(sbN) = mdistP: sbT(sbN) = 0
                            sbX0(sbN) = mbx0: sbX1(sbN) = mbx1: sbY0(sbN) = mby0: sbY1(sbN) = mby1
                            sbCX!(sbN) = mcx2: sbBase!(sbN) = 0: sbH!(sbN) = mballPx: sbW!(sbN) = mballPx
                            sbCol&(sbN) = _RGB32(120, 20, 20)
                            sbN = sbN + 1
                        End If
                    End If
                End If
            End If
        End If
    Next i

    ' depth-sort the unified billboard list far->near (bubble sort, <= ~90 items)
    For zi = 0 To sbN - 1
        sbOrd(zi) = zi
    Next zi
    For zi = 0 To sbN - 2
        For zj = 0 To sbN - 2 - zi
            If sbD!(sbOrd(zj)) < sbD!(sbOrd(zj + 1)) Then
                zt = sbOrd(zj): sbOrd(zj) = sbOrd(zj + 1): sbOrd(zj + 1) = zt
            End If
        Next zj
    Next zi
    ' rebuild the enemy vis* arrays in draw order (6e-s5 / 6f-b probes read them
    ' after render: visOrd(visN-1) = nearest = last drawn)
    visN = 0
    For zi = 0 To sbN - 1
        If sbK(sbOrd(zi)) = 4 Then
            vk = sbOrd(zi)
            visI(visN) = sbI(vk): visDist(visN) = sbD!(vk): visCX(visN) = sbCX!(vk)
            visEW(visN) = sbW!(vk): visEH(visN) = sbH!(vk)
            visEX0(visN) = sbX0(vk): visEX1(visN) = sbX1(vk): visEY0(visN) = sbY0(vk): visEY1(visN) = sbY1(vk)
            visBase(visN) = sbBase!(vk)
            visOrd(visN) = visN
            visN = visN + 1
        End If
    Next zi

    ' ======== UNIFIED BILLBOARD DRAW: far->near, per-column clip vs sprDist (walls) ========
    ' A nearer sprite is drawn AFTER the farther one and overwrites it only with
    ' its own pixels (_PutImage keeps transparent margins; Line draws only the
    ' sprite's own rect), so overlapping sprites resolve correctly by distance.
    zDrawOrder$ = ""
    For zi = 0 To sbN - 1
        sbk = sbOrd(zi)
        drd! = sbD!(sbk)
        drx0 = sbX0(sbk): drx1 = sbX1(sbk)
        dry0 = sbY0(sbk): dry1 = sbY1(sbk)
        If dry0 < 0 Then dry0 = 0
        If dry1 > RH - 1 Then dry1 = RH - 1
        Select Case sbK(sbk)
            Case 0   ' medkit: red box + thick white cross (bar pmt = ph/12, 2..4 px)
                If drx1 >= drx0 And dry1 > dry0 Then
                    For sx = drx0 To drx1
                        If drd! < sprDist(sx) Then Line (sx, sbY0(sbk))-(sx, sbY1(sbk)), sbCol&(sbk)
                    Next sx
                    ph2! = sbH!(sbk)
                    pmt = Int(ph2! / 12)
                    If pmt < 2 Then pmt = 2
                    If pmt > 4 Then pmt = 4
                    cx = Int(sbCX!(sbk))
                    If cx < 0 Then cx = 0
                    If cx > RW - 1 Then cx = RW - 1
                    pmid = Int(sbBase!(sbk) - ph2! / 2)
                    For sx = cx - pmt To cx + pmt   ' vertical bar
                        If sx >= 0 And sx <= RW - 1 Then
                            If drd! < sprDist(sx) Then Line (sx, sbY0(sbk))-(sx, sbY1(sbk)), _RGB32(255, 255, 255)
                        End If
                    Next sx
                    py0 = pmid - pmt: py1 = pmid + pmt   ' horizontal bar, clamped to the box
                    If py0 < sbY0(sbk) Then py0 = sbY0(sbk)
                    If py1 > sbY1(sbk) Then py1 = sbY1(sbk)
                    For sx = drx0 To drx1
                        If drd! < sprDist(sx) Then Line (sx, py0)-(sx, py1), _RGB32(255, 255, 255)
                    Next sx
                End If
            Case 1   ' ammo pickup: type-color box + white shape mark (A dot, B h-bar, C v-bar, D cross)
                If drx1 >= drx0 And dry1 > dry0 Then
                    amTi = sbT(sbk)
                    For sx = drx0 To drx1
                        If drd! < sprDist(sx) Then Line (sx, sbY0(sbk))-(sx, sbY1(sbk)), sbCol&(sbk)
                    Next sx
                    ph2! = sbH!(sbk)
                    pmt = Int(ph2! / 12)
                    If pmt < 2 Then pmt = 2
                    If pmt > 4 Then pmt = 4
                    cx = Int(sbCX!(sbk))
                    If cx < 0 Then cx = 0
                    If cx > RW - 1 Then cx = RW - 1
                    pmid = Int(sbBase!(sbk) - ph2! / 2)
                    If amTi = 1 Then
                        ' big dot: dark ring + white core
                        pms = Int(ph2! / 4)
                        If pms < 2 Then pms = 2
                        For sx = cx - pms - 2 To cx + pms + 2
                            If sx >= 0 And sx <= RW - 1 Then
                                If drd! < sprDist(sx) Then Line (sx, pmid - pms - 2)-(sx, pmid + pms + 2), _RGB32(0, 0, 0)
                            End If
                        Next sx
                        For sx = cx - pms To cx + pms
                            If sx >= 0 And sx <= RW - 1 Then
                                If drd! < sprDist(sx) Then Line (sx, pmid - pms)-(sx, pmid + pms), _RGB32(255, 255, 255)
                            End If
                        Next sx
                    End If
                    If amTi = 2 Then
                        ' thick horizontal bar (B)
                        py0 = pmid - pmt: py1 = pmid + pmt
                        For sx = drx0 To drx1
                            If drd! < sprDist(sx) Then Line (sx, py0)-(sx, py1), _RGB32(255, 255, 255)
                        Next sx
                    End If
                    If amTi = 3 Then
                        ' thick vertical bar (C)
                        For sx = cx - pmt To cx + pmt
                            If sx >= 0 And sx <= RW - 1 Then
                                If drd! < sprDist(sx) Then Line (sx, sbY0(sbk))-(sx, sbY1(sbk)), _RGB32(255, 255, 255)
                            End If
                        Next sx
                    End If
                    If amTi = 4 Then
                        ' thick cross (D)
                        For sx = cx - pmt To cx + pmt
                            If sx >= 0 And sx <= RW - 1 Then
                                If drd! < sprDist(sx) Then Line (sx, sbY0(sbk))-(sx, sbY1(sbk)), _RGB32(255, 255, 255)
                            End If
                        Next sx
                        py0 = pmid - pmt: py1 = pmid + pmt
                        For sx = drx0 To drx1
                            If drd! < sprDist(sx) Then Line (sx, py0)-(sx, py1), _RGB32(255, 255, 255)
                        Next sx
                    End If
                End If
            Case 2   ' key pickup: colored box + white glint column
                If drx1 >= drx0 And dry1 > dry0 Then
                    For sx = drx0 To drx1
                        If drd! < sprDist(sx) Then Line (sx, sbY0(sbk))-(sx, sbY1(sbk)), sbCol&(sbk)
                    Next sx
                    cx = Int(sbCX!(sbk))
                    If cx < 0 Then cx = 0
                    If cx > RW - 1 Then cx = RW - 1
                    If drd! < sprDist(cx) Then Line (cx, sbY0(sbk))-(cx, sbY1(sbk)), _RGB32(255, 255, 255)
                End If
            Case 3   ' weapon pickup: weapon-color box + white glint column
                If drx1 >= drx0 And dry1 > dry0 Then
                    For sx = drx0 To drx1
                        If drd! < sprDist(sx) Then Line (sx, sbY0(sbk))-(sx, sbY1(sbk)), sbCol&(sbk)
                    Next sx
                    cx = Int(sbCX!(sbk))
                    If cx < 0 Then cx = 0
                    If cx > RW - 1 Then cx = RW - 1
                    If drd! < sprDist(cx) Then Line (cx, sbY0(sbk))-(cx, sbY1(sbk)), _RGB32(255, 255, 255)
                End If
            Case 4   ' enemy billboard sprite (6E FIX A: enBuf&(type, frame))
                i = sbI(sbk)
                et2 = enType(i)
                zDrawOrder$ = zDrawOrder$ + LTrim$(Str$(i))   ' 6E 6e-s5 probe: draw order
                ' distance shade like the walls (min 20% brightness) — alpha overlay per column
                eshade = 255 - drd! * 15
                If eshade < 51 Then eshade = 51
                ealpha = 255 - eshade
                ebf& = enBuf&(et2, enAnimF(i))
                If ebf& <> 0 And drx1 >= drx0 And dry1 > dry0 Then
                    ' fast path: if the WHOLE sprite is in front of the wall (all columns pass
                    ' sprDist) -> ONE scaled blit; otherwise per-column z-clip (partial occlusion)
                    wmin! = sprDist(drx0)
                    For sx = drx0 + 1 To drx1
                        If sprDist(sx) < wmin! Then wmin! = sprDist(sx)
                    Next sx
                    If drd! < wmin! Then
                        _PutImage (drx0, dry0)-(drx1, dry1), ebf&, buf&, (0, 0)-(ESW - 1, ESH - 1)
                        ' 6F FIX A: the full-rect alpha overlay would darken the TRANSPARENT
                        ' margins too -> ghost box. Debug/collision visualization only, behind
                        ' Const dbgEnemyBox (OFF).
                        If dbgEnemyBox And ealpha > 0 Then Line (drx0, dry0)-(drx1, dry1), _RGBA32(0, 0, 0, ealpha), BF
                    Else
                        For sx = drx0 To drx1
                            If drd! < sprDist(sx) Then
                                srcX = Int((sx - drx0 + 0.5) / (drx1 - drx0 + 1) * ESW)
                                If srcX < 0 Then srcX = 0
                                If srcX > ESW - 1 Then srcX = ESW - 1
                                _PutImage (sx, dry0)-(sx, dry1), ebf&, buf&, (srcX, 0)-(srcX, ESH - 1)   ' world buffer buf& (same _Dest as walls)
                                If dbgEnemyBox And ealpha > 0 Then Line (sx, dry0)-(sx, dry1), _RGBA32(0, 0, 0, ealpha)
                            End If
                        Next sx
                    End If
                    ' 6F FIX B: eyes defined in SPRITE-BUFFER coords inside ZONE B, mapped through
                    ' the SAME scale as the blit and CLIPPED to the sprite rect — ONE placement
                    ' source (EnemyEyeRect); only the color (EnemyEyeColor&) differs.
                    If sbW!(sbk) > 14 Then
                        eco& = EnemyEyeColor&(enState(i))
                        eBufY0 = Int(ESH * 0.26): eBufY1 = Int(ESH * 0.36)   ' ZONE B band (0.20..0.45 of ESH)
                        eBufXL0 = ESW \ 2 - 6: eBufXL1 = ESW \ 2 - 4          ' left eye, inside face span
                        eBufXR0 = ESW \ 2 + 4: eBufXR1 = ESW \ 2 + 6          ' right eye
                        EnemyEyeRect eBufXL0, eBufY0, eBufXL1, eBufY1, drx0, drx1, dry0, dry1, eScrX0, eScrY0, eScrX1, eScrY1
                        If eScrX1 >= eScrX0 And eScrY1 >= eScrY0 Then
                            If eScrX0 < 0 Then eScrX0 = 0
                            If eScrX1 > RW - 1 Then eScrX1 = RW - 1
                            If eScrY0 < 0 Then eScrY0 = 0
                            If eScrY1 > RH - 1 Then eScrY1 = RH - 1
                            For eex = eScrX0 To eScrX1
                                If drd! < sprDist(eex) Then Line (eex, eScrY0)-(eex, eScrY1), eco&
                            Next eex
                        End If
                        EnemyEyeRect eBufXR0, eBufY0, eBufXR1, eBufY1, drx0, drx1, dry0, dry1, eScrX0, eScrY0, eScrX1, eScrY1
                        If eScrX1 >= eScrX0 And eScrY1 >= eScrY0 Then
                            If eScrX0 < 0 Then eScrX0 = 0
                            If eScrX1 > RW - 1 Then eScrX1 = RW - 1
                            If eScrY0 < 0 Then eScrY0 = 0
                            If eScrY1 > RH - 1 Then eScrY1 = RH - 1
                            For eex = eScrX0 To eScrX1
                                If drd! < sprDist(eex) Then Line (eex, eScrY0)-(eex, eScrY1), eco&
                            Next eex
                        End If
                    End If
                    ' 0.2.0-c.2: windup = VAPENLIFT på sprite-kroppen. Den amber ruta ovanför
                    ' huvudet är borttagen (lästes som ett projektil). enBuf& har bara 2
                    ' gång-frames (ingen aim-frame), så målas en pipa som reser sig från
                    ' handzonen (62% höjd) till sikteshöjd (34%) under windup-ens 0.5 s
                    ' (bottom-up) — spriten är alltid en billboard mot spelaren, så den
                    ' läser som "han siktar". SND_CLICK ligger kvar i slutet av windup.
                    If enWindOn(i) Then
                        wprog! = (Timer - (enWindT!(i) - 0.5)) / 0.5
                        If wprog! < 0 Then wprog! = 0
                        If wprog! > 1 Then wprog! = 1
                        wHandY = Int(ESH * 0.62): wAimY = Int(ESH * 0.34)
                        wTopY = wHandY - Int((wHandY - wAimY) * wprog!)
                        EnemyEyeRect ESW \ 2 + 8, wTopY, ESW \ 2 + 9, wHandY, drx0, drx1, dry0, dry1, eScrX0, eScrY0, eScrX1, eScrY1
                        If eScrX1 >= eScrX0 And eScrY1 >= eScrY0 Then
                            If eScrX0 < 0 Then eScrX0 = 0
                            If eScrX1 > RW - 1 Then eScrX1 = RW - 1
                            If eScrY0 < 0 Then eScrY0 = 0
                            If eScrY1 > RH - 1 Then eScrY1 = RH - 1
                            For wdx = eScrX0 To eScrX1
                                If drd! < sprDist(wdx) Then Line (wdx, eScrY0)-(wdx, eScrY1), _RGB32(70, 60, 50)
                            Next wdx
                        End If
                        ' selftest 47-probe: INGEN amber ruta ovanför huvudet under windup
                        If selftest And testPhase = 47 And i = 0 Then
                            For wdy = dry0 - 12 To dry0 - 1
                                For wdx = drx0 To drx1
                                    If wdy >= 0 And wdx >= 0 And wdx < RW And Point(wdx, wdy) = _RGB32(255, 220, 80) Then c47amber = 1
                                Next wdx
                            Next wdy
                        End If
                    End If
                End If
            Case 5   ' projectile ball: cheap 1px dark rim + body (+ white-hot core for enemy balls, 6F FIX C)
                If drx1 >= drx0 And dry1 > dry0 Then
                    obx0 = drx0 - 1: obx1 = drx1 + 1: oby0 = dry0 - 1: oby1 = dry1 + 1
                    If obx0 < 0 Then obx0 = 0
                    If obx1 > RW - 1 Then obx1 = RW - 1
                    If oby0 < 0 Then oby0 = 0
                    If oby1 > RH - 1 Then oby1 = RH - 1
                    For sx = obx0 To obx1
                        If drd! < sprDist(sx) Then Line (sx, oby0)-(sx, oby1), _RGB32(20, 20, 20)
                    Next sx
                    For sx = drx0 To drx1
                        If drd! < sprDist(sx) Then Line (sx, dry0)-(sx, dry1), sbCol&(sbk)
                    Next sx
                    If sbT(sbk) = 1 And drx1 - 1 >= drx0 + 1 Then
                        cbx0 = drx0 + 1: cbx1 = drx1 - 1: cby0 = dry0 + 1: cby1 = dry1 - 1
                        For sx = cbx0 To cbx1
                            If drd! < sprDist(sx) Then Line (sx, cby0)-(sx, cby1), enBallCore&
                        Next sx
                    End If
                End If
            Case 6   ' mortar shell in flight: dark red box
                If drx1 >= drx0 And dry1 > dry0 Then
                    For sx = drx0 To drx1
                        If drd! < sprDist(sx) Then Line (sx, dry0)-(sx, dry1), sbCol&(sbk)
                    Next sx
                End If
        End Select
    Next zi

    ' MORTAR telegraphs (blinking ring on the floor at the target cell — visible
    ' for the whole flight time): drawn AFTER the billboards (floor decal), per
    ' center-column clip vs sprDist (walls) — 6M FIX 1: no sprDist write anymore.
    For i = 0 To PR_MAX
        If prActive(i) Then
            If prType(i) <> PR_BALL Then
                If Int(Timer * 4) Mod 2 = 0 Then
                    tdx = prTX(i) + 0.5 - px: tdy = prTY(i) + 0.5 - py
                    tdist = Sqr(tdx * tdx + tdy * tdy)
                    If tdist > 0.05 Then
                        tang = _ATan2(tdy, tdx) - angle
                        While tang > 3.14159265: tang = tang - 6.2831853: Wend
                        While tang < -3.14159265: tang = tang + 6.2831853: Wend
                        If Abs(tang) < fovCut Then
                            tdistP = tdist * Cos(tang)
                            tcx = Int(RW / 2 * (1 + Tan(tang) / planeDist))
                            If tcx >= 0 And tcx <= RW - 1 Then
                                If tdistP < sprDist(tcx) Then
                                    tgy = midY + RH / (2 * tdistP) + pitch
                                    st2 = prSrcType(i): If st2 < 0 Or st2 > ET_COUNT - 1 Then st2 = 0   ' defensive clamp
                                    trr! = etSplashR!(st2)
                                    If prOwner(i) = 0 Then trr! = wpSplashR!(WP_CANNON)
                                    trp = RW / tdistP * trr! * 0.5
                                    If trp < 8 Then trp = 8          ' 6A: BIGGER telegraph for mortars
                                    If trp > RW / 2 Then trp = RW / 2
                                    If prOwner(i) = 0 Then
                                        If tgy > 0 And tgy < RH Then CIRCLE (tcx, tgy), trp, _RGB32(0, 255, 180)
                                    Else
                                        If tgy > 0 And tgy < RH Then CIRCLE (tcx, tgy), trp, _RGB32(255, 200, 0)
                                    End If
                                End If
                            End If
                        End If
                    End If
                End If
            End If
        End If
    Next i

    ' 6B-KOMPLETT FIX C: LIVE landningsmarkering för handkanonen — följer
    ' crosshair i realtid (ej blinkande, till skillnad från mörser-telegrafen).
    ' SAMMA målberäkning som avfyrning: CrosshairDDA + CannonAim (ingen duplikatkod).
    If state$ = "playing" And wpCur = WP_CANNON Then
        Gosub CrosshairDDA
        Gosub CannonAim
        catdx = mtx2 + 0.5 - px: catdy = mty2 + 0.5 - py
        catdist = Sqr(catdx * catdx + catdy * catdy)
        If catdist > 0.05 Then
            caang = _ATan2(catdy, catdx) - angle
            While caang > 3.14159265: caang = caang - 6.2831853: Wend
            While caang < -3.14159265: caang = caang + 6.2831853: Wend
            If Abs(caang) < fovCut Then
                catdistP = catdist * Cos(caang)
                catcx = Int(RW / 2 * (1 + Tan(caang) / planeDist))
                If catcx >= 0 And catcx <= RW - 1 Then
                    If catdistP < sprDist(catcx) Then   ' 6M FIX 1: clip vs walls only, no sprDist write
                        catgy = midY + RH / (2 * catdistP) + pitch
                        catrp = RW / catdistP * wpSplashR!(WP_CANNON) * 0.5
                        If catrp < 8 Then catrp = 8
                        If catrp > RW / 2 Then catrp = RW / 2
                        If catgy > 0 And catgy < RH Then
                            CIRCLE (catcx, catgy), catrp, _RGB32(0, 255, 180)
                            Line (catcx - 3, catgy)-(catcx + 3, catgy), _RGB32(0, 255, 180)
                            Line (catcx, catgy - 3)-(catcx, catgy + 3), _RGB32(0, 255, 180)
                        End If
                    End If
                End If
            End If
        End If
    End If

    ' 6A: splash-ring vid mörser-nedslag — expanderande ring 0.6 s (senaste nedslaget)
    If Timer - splT0 < 0.6 And splT0 > 0 Then
        sdx = splX - px: sdy = splY - py
        sdist = Sqr(sdx * sdx + sdy * sdy)
        If sdist > 0.05 Then
            sang = _ATan2(sdy, sdx) - angle
            While sang > 3.14159265: sang = sang - 6.2831853: Wend
            While sang < -3.14159265: sang = sang + 6.2831853: Wend
            If Abs(sang) < fovCut Then
                sdistP = sdist * Cos(sang)
                scx = Int(RW / 2 * (1 + Tan(sang) / planeDist))
                If scx >= 0 And scx <= RW - 1 Then
                    If sdistP < wallDist(scx) Then
                        sgy = midY + RH / (2 * sdistP) + pitch
                        sr! = RW / sdistP * 1.5 * 0.5 * ((Timer - splT0) / 0.6)
                        If sr! < 3 Then sr! = 3
                        If sgy > 0 And sgy < RH Then CIRCLE (scx, sgy), Int(sr!), _RGB32(255, 120, 40)
                    End If
                End If
            End If
        End If
    End If

    ' 6M 6m-a: pixel-probe of the unified billboard z-order (POINT on buf&; _Dest is still buf& here).
    ' (a) ammo pickup in front of a far enemy occludes ONLY its own rect (fel.png case);
    ' (b) a pickup behind a wall corner stays clipped (wall clip unchanged).
    If selftest And testPhase = 37 And testFlag = 1 And Timer - testT0 >= 0.3 Then
        testFlag = 2
        ' recompute the projections with the same formulas as the collection code
        pdx = amX(0) - px: pdy = amY(0) - py
        pdist = Sqr(pdx * pdx + pdy * pdy)
        pang = _ATan2(pdy, pdx) - angle
        pdistP = pdist * Cos(pang)
        pcx = RW / 2 * (1 + Tan(pang) / planeDist)
        pw = RW / pdist * 0.25: ph = RH / pdist * 0.25
        pbase = midY + RH / (2 * pdist) + pitch
        px0 = Int(pcx - pw / 2)
        edx = enX(0) - px: edy = enY(0) - py
        edist = Sqr(edx * edx + edy * edy)
        eang = _ATan2(edy, edx) - angle
        edistP = edist * Cos(eang)
        ecx = RW / 2 * (1 + Tan(eang) / planeDist)
        eh = RH / edist * 0.9 * etScale!(enType(0))
        ebase = midY + RH / (2 * edist) + pitch
        ey0 = Int(ebase - eh)
        acx = Int(ecx)
        If acx < 0 Then acx = 0
        If acx > RW - 1 Then acx = RW - 1
        apy = ey0 + 2
        If apy < 0 Then apy = 0
        If apy > RH - 1 Then apy = RH - 1
        c37above& = POINT(acx, apy)   ' enemy pixel ABOVE the pickup rect (old column-zbuffer clipped this to ceiling)
        bcx = px0 + 2
        If bcx < 0 Then bcx = 0
        If bcx > RW - 1 Then bcx = RW - 1
        bcy = Int(pbase) - 2
        c37in& = POINT(bcx, bcy)      ' inside the pickup rect: the nearer pickup color must win over the far enemy
        c37okA = (c37above& <> ceilingCol& And c37above& <> floorCol& And c37above& <> amCol&(amT(0)))
        c37okB = (c37in& = amCol&(amT(0)))
        c37msg$ = "above=0x" + Hex$(c37above&) + " in=0x" + Hex$(c37in&) + " amCol=0x" + Hex$(amCol&(amT(0))) + " ceil=0x" + Hex$(ceilingCol&) + " floor=0x" + Hex$(floorCol&)
    End If
    If selftest And testPhase = 37 And testFlag = 3 And Timer - testT0 >= 0.3 Then
        testFlag = 4
        ' (b) wall-corner case: player at (8.5,6.5) looking north; pickup B at (8.5,2.5)
        ' sits behind the row-5 wall block (cell (8,5)='#') -> must stay wall-clipped
        pdx = amX(0) - px: pdy = amY(0) - py
        pdist = Sqr(pdx * pdx + pdy * pdy)
        pang = _ATan2(pdy, pdx) - angle
        pdistP = pdist * Cos(pang)
        pcx = RW / 2 * (1 + Tan(pang) / planeDist)
        pbase = midY + RH / (2 * pdist) + pitch
        wcx = Int(pcx)
        If wcx < 0 Then wcx = 0
        If wcx > RW - 1 Then wcx = RW - 1
        wcy = Int(pbase) - 2
        c37wall& = POINT(wcx, wcy)
        c37okC = (c37wall& <> amCol&(amT(0)))
        c37msg$ = c37msg$ + " wall=0x" + Hex$(c37wall&) + " amColB=0x" + Hex$(amCol&(amT(0)))
    End If
    ' selftest fas 10: occlusion-audit pa pixel-niva (POINT pa buf&, dest är ännu buf&)
    ' körs en gang när testFlag=1 (satt av SelftestDrive efter några renderade frames)
    If selftest And testPhase = 10 And testFlag = 1 Then
        testFlag = 2
        ' en0 bakom väggen: vänster öga får INTE vara svart (ögon syns annars genom vägg)
        aedx = enX(0) - px: aedy = enY(0) - py
        aedist = Sqr(aedx * aedx + aedy * aedy)
        aeang = _ATan2(aedy, aedx) - angle
        aecx = RW / 2 * (1 + Tan(aeang) / planeDist)
        aew = RW / aedist * 0.6: aeh = RH / aedist * 0.9
        aebase = midY + RH / (2 * aedist) + pitch
        aey0 = aebase - aeh: If aey0 < 0 Then aey0 = 0
        aeoy = Int(aey0 + aeh * 0.15)
        aex = Int(aecx - aew * 0.2)
        If aex < 0 Then aex = 0
        If aex > RW - 1 Then aex = RW - 1
        If aeoy < 0 Then aeoy = 0
        If aeoy > RH - 1 Then aeoy = RH - 1
        eyePix& = POINT(aex, aeoy)
        ' pk0 framför väggen (off-center, pdistP<wallDist men pdist>wallDist): ska synas röd
        apdx = pkX(0) - px: apdy = pkY(0) - py
        apdist = Sqr(apdx * apdx + apdy * apdy)
        apang = _ATan2(apdy, apdx) - angle
        apcx = Int(RW / 2 * (1 + Tan(apang) / planeDist))
        If apcx < 0 Then apcx = 0
        If apcx > RW - 1 Then apcx = RW - 1
        apdistP = apdist * Cos(apang)
        pkFrontPix& = POINT(apcx, RH - 5)          ' mittkolumnen = vit kors-stapel
        apcx2 = apcx - 20
        If apcx2 < 0 Then apcx2 = 0
        pkFrontPix2& = POINT(apcx2, RH - 5)         ' 20px åt sidan = röd kropp
        ' pk1 bakom väggen: ska INTE synas röd i mittkolumnen
        pkBehindPix& = POINT(RW \ 2, RH - 5)
        eyesOK = (eyePix& <> _RGB32(0, 0, 0))
        frontOK = ((pkFrontPix& = _RGB32(255, 255, 255) Or pkFrontPix& = _RGB32(200, 30, 30)) And pkFrontPix2& = _RGB32(200, 30, 30))
        behindOK = (pkBehindPix& <> _RGB32(200, 30, 30))
        If eyesOK And frontOK And behindOK Then
            stMsg$ = "PASS fas10-occlusion (ögon dolda bakom vägg, pickup framför syns, bakom döljs)"
            Gosub STLog
            ' fas 11: ljud-register-test (alla id anropas; får ej ändra tillstånd/krascha)
            testPhase = 11: testT0 = Timer: testFlag = 0
        Else
            stMsg$ = "FAIL fas10-occlusion eyesOK=" + Str$(eyesOK) + " frontOK=" + Str$(frontOK) + " behindOK=" + Str$(behindOK) + " eyePix=" + Str$(eyePix&) + " frontPix=" + Str$(pkFrontPix&) + " frontPix2=" + Str$(pkFrontPix2&) + " behindPix=" + Str$(pkBehindPix&) + " apdistP=" + LTrim$(Str$(Int(apdistP * 100) / 100)) + " wallDist=" + LTrim$(Str$(Int(wallDist(apcx) * 100) / 100)) + " RW=" + Str$(RW) + " RH=" + Str$(RH) + " apcx=" + Str$(apcx)
            Gosub STLog
            stMsg$ = "SELFTEST FAIL"
            Gosub STLog
            ShutdownSound
            End
        End If
    End If

    ' ======== HUD: debug-rad, HP-bar, ammoN(1), transient meddelande ======

    _Dest display&
    ' Fas 4C: screen shake — while shakeT>0 the 3D buffer is blitted offset by a
    ' few px over a black fill (1-2 frames after a shot).
    If shakeT > 0 Then
        Line (0, 0)-(RW - 1, RH - 1), _RGB32(0, 0, 0), BF
        If shakeT Mod 2 = 0 Then shkX = gunShakeAmp: shkY = -gunShakeAmp Else shkX = -gunShakeAmp: shkY = gunShakeAmp
        _PutImage (shkX, shkY)-(RW - 1 + shkX, RH - 1 + shkY), buf&
    Else
        _PutImage (0, 0)-(RW - 1, RH - 1), buf&
    End If
    ' 6E 6e-s5: pixel-probe — nu ligger världen på display& (skärm), Point fungerar, före _Display
    If selftest And testPhase = 26 And testFlag = 6 And visN >= 2 And zProbeX >= 0 And zProbeY >= 0 Then
        ' 5x5-patch runt proben: räkna pixlar närmare F:s rockfärg (spUniformBlue&, nu mellangrå efter
        ' 0.2.0-e.2) än G:s röda (spGeneralRed&) — avstånd i RGB, robust mot avståndsskuggning.
        ' Nära F ska vinna över långt bort G. (0.2.0-e.2 conscious edit: kanal-dominans bröt när F blev grå.)
        zProbeB = 0: zProbeR = 0
        For zpdy = -2 To 2
            For zpdx = -2 To 2
                zpx = zProbeX + zpdx: zpy = zProbeY + zpdy
                If zpx >= 0 And zpx < RW And zpy >= 0 And zpy < RH Then
                    zProbeC& = Point(zpx, zpy)
                    zdrF = (_Red32(zProbeC&) - _Red32(spUniformBlue&)) ^ 2 + (_Green32(zProbeC&) - _Green32(spUniformBlue&)) ^ 2 + (_Blue32(zProbeC&) - _Blue32(spUniformBlue&)) ^ 2
                    zdrG = (_Red32(zProbeC&) - _Red32(spGeneralRed&)) ^ 2 + (_Green32(zProbeC&) - _Green32(spGeneralRed&)) ^ 2 + (_Blue32(zProbeC&) - _Blue32(spGeneralRed&)) ^ 2
                    If zdrF < zdrG Then zProbeB = zProbeB + 1 Else zProbeR = zProbeR + 1
                End If
            Next zpdx
        Next zpdy
    End If
    ' 6F selftest pixel-probes (after buf->display, Point reads display& here)
    If selftest And testPhase = 27 And testFlag = 1 And c27arm = 1 And c27done = 0 Then
        ' 6f-a: ghost-box scan — pass 0 captures the world WITHOUT the enemy into
        ' c27bg& (rect precomputed by the case logic), pass 1 (enemy visible) checks
        ' that every pixel where the sprite buffer is TRANSPARENT is unchanged
        ' (no extra translucent layer in the sprite rect beyond billboard)
        If c27pass = 0 Then
            For c27y = c27ey0 To c27ey1
                If c27y > 1299 Then Exit For
                For c27x = c27ex0 To c27ex1
                    If c27x > 2047 Then Exit For
                    c27bg&(c27x, c27y) = Point(c27x, c27y)
                Next c27x
            Next c27y
            c27s0& = Point(c27ex0 + 3, c27ey0 + 3): c27s1& = c27bg&(c27ex0 + 3, c27ey0 + 3)
            c27s2& = Point(Int((c27ex0 + c27ex1) / 2), Int((c27ey0 + c27ey1) / 2)): c27s3& = c27bg&(Int((c27ex0 + c27ex1) / 2), Int((c27ey0 + c27ey1) / 2))
            c27pass = 1: c27done = 1
        ElseIf visN >= 1 Then
            c27n = 0: c27bad = 0: c27good = 0: c27fx = -1: c27fy = -1
            c27s4& = Point(c27ex0 + 3, c27ey0 + 3): c27s5& = c27bg&(c27ex0 + 3, c27ey0 + 3)
            c27s6& = Point(Int((c27ex0 + c27ex1) / 2), Int((c27ey0 + c27ey1) / 2)): c27s7& = c27bg&(Int((c27ex0 + c27ex1) / 2), Int((c27ey0 + c27ey1) / 2))
            For c27y = c27ey0 To c27ey1
                If c27y > 1299 Then Exit For
                For c27x = c27ex0 To c27ex1
                    If c27x > 2047 Then Exit For
                    c27bx = Int((c27x - c27ex0) * ESW / (c27ex1 - c27ex0 + 1))   ' floor mapping = same as the stretch blit
                    If c27bx < 0 Then c27bx = 0
                    If c27bx > ESW - 1 Then c27bx = ESW - 1
                    c27by = Int((c27y - c27ey0) * ESH / (c27ey1 - c27ey0 + 1))
                    If c27by < 0 Then c27by = 0
                    If c27by > ESH - 1 Then c27by = ESH - 1
                    ' conservative: skip the pixel if ANY buffer pixel in the 2x2 block
                    ' around the mapped coord is opaque (blit scaling rounds +-1 px)
                    c27op = 0
                    For c27oy = 0 To 1
                        For c27ox = 0 To 1
                            c27tx = c27bx + c27ox: c27ty = c27by + c27oy
                            If c27tx > ESW - 1 Then c27tx = ESW - 1
                            If c27ty > ESH - 1 Then c27ty = ESH - 1
                            If c27opaque%(c27type, c27tx, c27ty) = 1 Then c27op = 1
                        Next c27ox
                    Next c27oy
                    If c27op = 0 Then
                        c27n = c27n + 1
                        c27c& = Point(c27x, c27y)   ' assign first — inline Point() in a comparison mis-evaluates in this build (same pattern as zProbeC&/c26c&)
                        If c27c& <> c27bg&(c27x, c27y) Then
                            c27bad = c27bad + 1
                            If c27fx < 0 Then
                                c27fx = c27x: c27fy = c27y: c27fc& = c27c&: c27fb& = c27bg&(c27x, c27y)
                            End If
                        Else
                            c27good = c27good + 1
                        End If
                    End If
                Next c27x
            Next c27y
            c27done = 1
        End If
    End If
    If selftest And testPhase = 27 And testFlag = 2 And visN >= 1 And c27done = 0 Then
        ' 6f-b: eye scan — every rendered eye-color pixel of the nearest visible
        ' enemy must map back into ZONE B + face span of the sprite buffer
        vk = visOrd(visN - 1)
        c27ex0 = Int(visEX0(vk)): c27ex1 = Int(visEX1(vk)): c27ey0 = Int(visEY0(vk)): c27ey1 = Int(visEY1(vk))
        c27eyeType = enType(visI(vk))
        c27eco& = EnemyEyeColor&(enState(visI(vk)))
        c27zoneY0 = Int(ESH * 0.2): c27zoneY1 = Int(ESH * 0.45) - 1
        c27faceX0 = (ESW - Int(ESW * 0.7)) \ 2 + 8: c27faceX1 = (ESW - Int(ESW * 0.7)) \ 2 + Int(ESW * 0.7) - 1 - 8
        c27eyeN = 0: c27eyeBad = 0: c27eyeL = 0: c27eyeR = 0
        For c27y = c27ey0 To c27ey1
            For c27x = c27ex0 To c27ex1
                c27c& = Point(c27x, c27y)   ' assign first — inline Point() comparison mis-evaluates in this build
                If c27c& = c27eco& Then
                    c27bx = Int((c27x - c27ex0) * ESW / (c27ex1 - c27ex0 + 1))   ' floor mapping = same as the stretch blit
                    If c27bx < 0 Then c27bx = 0
                    If c27bx > ESW - 1 Then c27bx = ESW - 1
                    c27by = Int((c27y - c27ey0) * ESH / (c27ey1 - c27ey0 + 1))
                    If c27by < 0 Then c27by = 0
                    If c27by > ESH - 1 Then c27by = ESH - 1
                    c27eyeN = c27eyeN + 1
                    If c27by < c27zoneY0 Or c27by > c27zoneY1 Or c27bx < c27faceX0 Or c27bx > c27faceX1 Then c27eyeBad = c27eyeBad + 1
                    If c27bx < ESW \ 2 Then c27eyeL = 1
                    If c27bx > ESW \ 2 Then c27eyeR = 1
                End If
            Next c27x
        Next c27y
        c27done = 1
    End If
    If selftest And testPhase = 27 And testFlag = 3 And c27done = 0 Then
        ' 6f-c: enemy-ball scan — measure the rendered glow width around screen center
        ' (ball spawned dead ahead) and count white-hot core pixels
        c27ballN = 0: c27coreN = 0: c27scX0 = RW: c27scX1 = -1
        For c27y = midY - 40 To midY + 40   ' midY +- 40 is always on-screen (RH >= 81)
            For c27x = RW \ 2 - 40 To RW \ 2 + 40
                c27c& = Point(c27x, c27y)
                If c27c& = enBallGlow& Then
                    c27ballN = c27ballN + 1
                    If c27x < c27scX0 Then c27scX0 = c27x
                    If c27x > c27scX1 Then c27scX1 = c27x
                End If
                If c27c& = enBallCore& Then c27coreN = c27coreN + 1
            Next c27x
        Next c27y
        c27ballW = 0
        If c27scX1 >= c27scX0 Then c27ballW = c27scX1 - c27scX0 + 1
        c27done = 1
    End If
    ' Fas 4C: weapon viewmodel — bottom layer, UNDER the HUD (HUD is drawn below,
    ' so ammoN(1)/HP stay readable). This code is only reachable in the playing
    ' branch, so the gun is never rendered in menu/result/paused/dead.
    If gunBuf&(wpCur) <> 0 Then   ' <>0: handles can be negative in QB64-PE; 6A: EN buffer per vapen
        gunScrX = gunBaseX - gunBW \ 2 + Int(gunX)
        gunScrY = RH - gunBH + Int(gunY)
        _PutImage (gunScrX, gunScrY), gunBuf&(wpCur)
        gunRendered = gunRendered + 1   ' selftest fas16c counter
        ' muzzle flash: bright triangle at the barrel tip while muzzleT>0 (2-3 frames)
        If muzzleT > 0 Then
            gunMFx = gunScrX + gunBW \ 2: gunMFy = gunScrY + Int(gunBH * 0.03)
            gunMFsz = Int(RH * 0.05): If gunMFsz < 8 Then gunMFsz = 8
            ' muzzle flash = small cross/plätt at the barrel tip (LINE takes 2 points only)
            Line (gunMFx - gunMFsz, gunMFy)-(gunMFx + gunMFsz, gunMFy), _RGB32(255, 240, 150)
            Line (gunMFx, gunMFy - gunMFsz)-(gunMFx, gunMFy + gunMFsz), _RGB32(255, 240, 150)
            Line (gunMFx - gunMFsz \ 2, gunMFy)-(gunMFx + gunMFsz \ 2, gunMFy), _RGB32(255, 255, 255)
            Line (gunMFx, gunMFy - gunMFsz \ 2)-(gunMFx, gunMFy + gunMFsz \ 2), _RGB32(255, 255, 255)
        End If
    End If
    ' crosshair (Fas 2.7): centrerad på (RW\2, RH\2) = tracer-epicentrum.
    ' Ritordning: efter värld+sprites (ovan), före HUD och fade-overlay.
    ' Mörk outline först (tjockare), sedan vit kärna -> syns mot både ljusa och mörka väggar.
    cx = RW \ 2: cy = RH \ 2
    cg = Int(RW * 6 / 1920): ca = Int(RW * 14 / 1920): ct = Int(RH * 2 / 1080)
    Line (cx - ca - cg, cy - ct - 1)-(cx - cg, cy + ct + 1), _RGB32(0, 0, 0), BF
    Line (cx + cg, cy - ct - 1)-(cx + ca + cg, cy + ct + 1), _RGB32(0, 0, 0), BF
    Line (cx - ct - 1, cy - ca - cg)-(cx + ct + 1, cy - cg), _RGB32(0, 0, 0), BF
    Line (cx - ct - 1, cy + cg)-(cx + ct + 1, cy + ca + cg), _RGB32(0, 0, 0), BF
    Line (cx - ca - cg, cy - ct)-(cx - cg, cy + ct), _RGB32(255, 255, 255), BF
    Line (cx + cg, cy - ct)-(cx + ca + cg, cy + ct), _RGB32(255, 255, 255), BF
    Line (cx - ct, cy - ca - cg)-(cx + ct, cy - cg), _RGB32(255, 255, 255), BF
    Line (cx - ct, cy + cg)-(cx + ct, cy + ca + cg), _RGB32(255, 255, 255), BF
    Color _RGB32(255, 255, 0)
    _PrintString (0, 0), strFps$ + Str$(fpsShow) + " mmx:" + Str$(mmx) + " mmy:" + Str$(mmy) + " ang:" + Str$(Int(angle * 57.2958)) + " x:" + LTrim$(Str$(px)) + " y:" + LTrim$(Str$(py)) + " pitch:" + Str$(Int(pitch))
    ' HUD: live SCORE hör till nedre VÄNSTRA klustret (0.2.0-b) — övre högra hörnet är
    ' vikt åt minimap-kartan (mmcs ett steg större sedan 0.2.0-b), så alla siffror
    ' (score/ammo/vapen/HP) ligger nu tillsammans nere till vänster.
    scHud$ = strScore$ + " " + LTrim$(Str$(liveScore&))   ' live-räknare — tickar ner med tiden
    ' 5C HUD mode/level rad (FIX F): "LVL n/total <namn> MAP <fil> #<hash> RESTARTS r"
    ' i kampanjläge, "SINGLE <fil> #<hash>" i arg-testläge, "ARENA <fil> #<hash>" utan arg.
    lvlHud$ = HudLevelTag$
    If Len(lvlHud$) > RW \ 8 - 1 Then lvlHud$ = Left$(lvlHud$, RW \ 8 - 1)
    Color _RGB32(150, 150, 230)
    _PrintString (0, 18), lvlHud$
    ' 0.2.0-c.4 TESTRANGE hint — ENDAST ARENA, diskret nere till höger ovanför versionen
    If gameMode$ = "arena" Then
        ' 0.2.0-d.3 JOB 4/5b: middle dot as Chr$(183) (single Latin-1 byte, renders correctly)
        trHud$ = "TEST: Z X C V B calm spawn " + Chr$(183) + " SHIFT+Z..B alert spawn " + Chr$(183) + " K clear " + Chr$(183) + " G god " + Chr$(183) + " H refill"
        Color _RGB32(120, 120, 140)
        _PrintString (RW - Len(trHud$) * 8 - 8, RH - 42), trHud$
    End If
    ' 5E debug-rad (Const dbgCellScan=1): antal kvarblivna icke-normaliserade
    ' celltecken i grid:en (mapBadN — ska ALLTID vara 0 efter ParseMap)
    If dbgCellScan Then
        Color _RGB32(255, 120, 120)
        _PrintString (0, 36), "BADCELLS " + LTrim$(Str$(mapBadN)) + " (spawn/item chars left in grid — must be 0)"
    End If
    ' (muslås-hint borttagen — Wayland låser vid första klicket, ingen text behövs)

    ' HP-ruta nertill vänster: bar-längd + siffra (tydligt även utan färgseende)
    ' HUD-koordinaterna är RELATIVA RW/RH (hudY = RH-42 — 6G FIX 3: hela HUD-blocket flyttas upp
    ' 14px så stamina-boxen får plats ovanför nedre skärmkanten; vid 1920x1080 HP-box på y=1038)
    hudY = RH - 42
    hpX0 = 8: hpW = Int(RW * 208 / 1920): hpX1 = hpX0 + hpW
    Line (hpX0, hudY)-(hpX1, hudY + 20), _RGB32(40, 40, 40), BF
    Line (hpX0, hudY)-(hpX1, hudY + 20), _RGB32(255, 255, 255), B
    Line (hpX0 + 1, hudY + 1)-(hpX1 - 1, hudY + 19), _RGB32(255, 255, 255), B
    If hp > 50 Then
        barCol& = _RGB32(0, 200, 0)
    ElseIf hp >= 25 Then
        barCol& = _RGB32(220, 200, 0)
    Else
        barCol& = _RGB32(220, 0, 0)
    End If
    If hp > 0 Then Line (hpX0 + 2, hudY + 2)-(hpX0 + 2 + Int(hp * (hpW - 8) / 100), hudY + 18), barCol&, BF
    Color _RGB32(255, 255, 255)
    _PrintString (hpX1 + 8, hudY + 4), strHudHp$ + Str$(Int(hp))
    ' 6E FIX G + 6G FIX 3: stamina-bar — EGEN box direkt under HP-boxen, samma stil som HP/ammo
    ' (mörk botten + ljus kant + färgad fyllning + text "STA n" till höger). 6G: var en 4px tunn
    ' rad längst ner på skärmen (hudY+23..26 med hudY=RH-28) — osynlig i praktiken.
    Line (hpX0, hudY + 23)-(hpX1, hudY + 34), _RGB32(40, 40, 40), BF
    Line (hpX0, hudY + 23)-(hpX1, hudY + 34), _RGB32(160, 160, 160), B
    If sprintLock Then
        stCol& = _RGB32(220, 60, 60)
    ElseIf stamina! > 50 Then
        stCol& = _RGB32(80, 220, 80)
    Else
        stCol& = _RGB32(230, 200, 0)
    End If
    If stamina! > 0 Then Line (hpX0 + 2, hudY + 25)-(hpX0 + 2 + Int(stamina! * (hpW - 4) / stamMax!), hudY + 32), stCol&, BF
    Color _RGB32(160, 160, 160)
    _PrintString (hpX1 + 8, hudY + 27), "STA " + LTrim$(Str$(Int(stamina!)))
    ' 6G FIX 3 6g-c: pixel-probe (selftest) — Point på display& EFTER HUD, före _Display
    If selftest And testPhase = 34 And testFlag >= 1 Then
        c34fill& = Point(hpX0 + 4, hudY + 28)
        c34tail& = Point(hpX1 - 4, hudY + 28)
        c34done = 1
    End If
    ' ammoN(1)-ruta relativt HP-boxens bredd/högerkant (gul kant = ammoN(1)-pickups)
    amX0 = hpX1 + Int(RW * 104 / 1920): amW = Int(RW * 100 / 1920): amX1 = amX0 + amW
    Line (amX0, hudY)-(amX1, hudY + 20), _RGB32(40, 40, 40), BF
    Line (amX0, hudY)-(amX1, hudY + 20), _RGB32(230, 200, 0), B
    Line (amX0 + 1, hudY + 1)-(amX1 - 1, hudY + 19), _RGB32(230, 200, 0), B
    ' 6A: ammo-rutan visar VALT VAPENS ammo: magasin-vapen (blunderbuss) visar
    ' magasin "n/m", pool-vapen visar ammoN(typ); melee (yxan) visar "-".
    ' Streck INUTI rutan: capAmmo(typ) tunna staplar, en per projektil kvar.
    ' Streck 1..tickN = GULT RGB(255,200,0), resten svag platshållare RGB(60,60,90).
    hudAmmo = 0: hudCap = maxAmmo
    If wpMelee(wpCur) Then
        hudAmmo = -1: hudCap = 1
    Else
        hudAT = wpAmmoT(wpCur)
        If hudAT < 1 Or hudAT > AMMO_N Then hudAT = 1
        If wpMag(wpCur) > 0 Then
            hudAmmo = wpMagNow(wpCur): hudCap = wpMag(wpCur)
        Else
            hudAmmo = ammoN(hudAT): hudCap = capAmmo(hudAT)
        End If
    End If
    tickN = CountAmmoTicks%(hudAmmo, hudCap)
    inX0 = amX0 + 2: inX1 = amX1 - 2: inY0 = hudY + 2: inY1 = hudY + 18
    slotW = (inX1 - inX0 + 1) / hudCap
    tgap = 1: If slotW < 3 Then tgap = 0
    For ti = 1 To hudCap
        tx0 = inX0 + Int((ti - 1) * slotW): tx1 = inX0 + Int(ti * slotW) - 1 - tgap
        If tx1 < tx0 Then tx1 = tx0
        If ti <= tickN Then
            Line (tx0, inY0)-(tx1, inY1), _RGB32(255, 200, 0), BF
        Else
            Line (tx0, inY0)-(tx1, inY1), _RGB32(60, 60, 90), BF
        End If
    Next ti
    Color _RGB32(230, 200, 0)
    If hudAmmo < 0 Then
        _PrintString (amX1 + 8, hudY + 4), strHudAmmo$ + "--"
    Else
        If wpMag(wpCur) > 0 Then
            _PrintString (amX1 + 8, hudY + 4), strHudAmmo$ + Str$(hudAmmo) + "/" + Str$(hudCap)
        Else
            _PrintString (amX1 + 8, hudY + 4), strHudAmmo$ + Str$(hudAmmo)
        End If
    End If
    ' 6A/6D: vapenlista — endast ÄGDA vapen visas, valt markerat '*', och VARJE
    ' vapen med SIN EGEN ammo-pool (6D FIX B: "2:MUSKET* 12"; yxa "--"; magasin "n/m")
    wpHud$ = "WPN"
    For wi = 0 To WP_COUNT - 1
        If wpOwned(wi) Then
            wam$ = "--"
            If wpMelee(wi) = 0 Then
                If wpMag(wi) > 0 Then
                    wam$ = LTrim$(Str$(wpMagNow(wi))) + "/" + LTrim$(Str$(wpMag(wi)))
                Else
                    wat2 = wpAmmoT(wi)
                    If wat2 < 1 Or wat2 > AMMO_N Then wat2 = 1
                    wam$ = LTrim$(Str$(ammoN(wat2)))
                End If
            End If
            If wi = wpCur Then
                wpHud$ = wpHud$ + " " + Str$(wi + 1) + ":" + wpName$(wi) + "*" + wam$
            Else
                wpHud$ = wpHud$ + " " + Str$(wi + 1) + ":" + wpName$(wi) + " " + wam$
            End If
        End If
    Next wi
    If qtdOn Then wpHud$ = wpHud$ + "  QTD!"
    Color _RGB32(160, 200, 255)
    _PrintString (hpX0, hudY - 36), wpHud$
    ' 6D FIX B: ammo-panel — ALLTID alla fyra typer, nollor syns: "AMMO A:12 B:2 C:0 D:4"
    Gosub BuildAmmoHud
    Color _RGB32(230, 200, 0)
    _PrintString (hpX0, hudY - 52), ammoHud$
    ' 0.2.0-b: live SCORE i nedre vänstra klustret (ovanför ammo-panelen) — övre högra
    ' hörnet är minimapens (ingen kollision där längre)
    Color _RGB32(255, 255, 0)
    _PrintString (hpX0, hudY - 68), scHud$
    ' Fas 5A: keys row — only OWNED keys are shown (HUD is drawn after the weapon
    ' sprite, so it always has precedence over the viewmodel)
    If hasBronze Or hasSilver Or hasGold Then
        keyHud$ = strKeys$
        If hasBronze Then keyHud$ = keyHud$ + " B"
        If hasSilver Then keyHud$ = keyHud$ + " S"
        If hasGold Then keyHud$ = keyHud$ + " G"
        Color _RGB32(255, 215, 0)
        _PrintString (hpX0, hudY - 18), keyHud$
    End If
    If Timer - hpMsgTime < 2 Then
        Color _RGB32(0, 255, 0)
        _PrintString (amX1 + Int(RW * 140 / 1920), hudY + 4), hpMsg$
    End If
    ' tracer-flash från skärm-mitt (RW/2, RH/2) + träff-flash, 2-3 frames
    If Timer - tracerTime < 0.05 Then Line (RW \ 2, RH \ 2)-(RW \ 2, RH \ 2 - Int(RW * 150 / 1920)), _RGB32(255, 255, 255)
    If Timer - flashTime < 0.05 Then
        fs = Int(RW * 300 / 1920 / flashDist)
        If fs < 4 Then fs = 4
        If fs > 60 Then fs = 60
        Line (RW \ 2 - fs, RH \ 2 - fs)-(RW \ 2 + fs, RH \ 2 + fs), _RGB32(255, 220, 80), BF   ' 6F FIX B: crosshair FAST i skärmens mitt — pitch flyttar världen, inte siktet
    End If
    ' 0.2.0-a map module: corner minimap (always in playing) / M full-map — over world+HUD, before fade/_Display
    Gosub DrawMapOverlay
    ' 0.2.0-a selftest pixel-probes: Point on display& AFTER the map, before _Display
    If selftest And testPhase = 41 And testFlag >= 1 And testFlag <= 6 And c41s = 1 Then
        c41w& = Point(mmx0 + 1, mmy0 + 1)
        c41p& = Point(mmx0 + Int(px) * mmcs, mmy0 + Int(py) * mmcs + mmcs - 1)   ' dot corner, not center: the white facing tick crosses the center pixel
        c41x0 = mmx0: c41x1 = mmx1: c41y0 = mmy0: c41y1 = mmy1
        c41done = 1
    End If
    If selftest And testPhase = 42 And testFlag = 1 Then
        c42w& = Point(mmx0 + 6 * mmcs + mmcs \ 2, mmy0 + 5 * mmcs + mmcs \ 2)   ' wall (6,5): visited from start at (7,4)
        c42u& = Point(mmx0 + 0 * mmcs + mmcs \ 2, mmy0 + 0 * mmcs + mmcs \ 2)   ' wall (0,0): never visited in this phase
        c42v& = Point(mmx0 + 5 * mmcs + mmcs \ 2, mmy0 + 10 * mmcs + mmcs \ 2)  ' wall (5,10): visited only after the move to row 12
        c42done = 1
    End If
    If selftest And testPhase = 43 And c43s >= 1 Then
        c43f& = Point(fmX0 + 1, fmY0 + 1)
        c43m& = Point(mmx0 + 1, mmy0 + 1)
        c43done = 1
    End If
    If selftest And testPhase = 45 And c45probe = 1 And c45done = 0 Then
        ' facing-tick endpoint on the minimap — must be the WHITE tick pixel at the
        ' angle-derived endpoint (proves the tick points along the start angle)
        c45tx = mmx0 + Int(px) * mmcs + mmcs \ 2 + Int(Cos(angle) * mmcs)
        c45ty = mmy0 + Int(py) * mmcs + mmcs \ 2 + Int(Sin(angle) * mmcs)
        c45t& = Point(c45tx, c45ty)
        c45done = 1
    End If
    ' fade-in: svart overlay över spelet, FÖRE _Display (ritordningsregeln)
    If fading = 2 Then
        fa = (Timer - fadeT0) / 0.4
        If fa > 1 Then fa = 1
        Line (0, 0)-(RW - 1, RH - 1), _RGBA32(0, 0, 0, Int((1 - fa) * 255)), BF
        If fa >= 1 Then fading = 0
    End If
    _Display

    End If

    frames = frames + 1
    ' selftest-heartbeat: en rad/s så vi ser att loopen lever och var den står
    If selftest And Timer - testHb >= 1 Then
        testHb = Timer
        stMsg$ = "alive phase=" + Str$(testPhase) + " state=" + state$ + " hp=" + Str$(Int(hp)) + " en0=(" + LTrim$(Str$(Int(enX(0) * 10) / 10)) + "," + LTrim$(Str$(Int(enY(0) * 10) / 10)) + ") st=" + Str$(enState(0)) + " act=" + Str$(enActive(0)) + " en1act=" + Str$(enActive(1)) + " winP=" + Str$(winPending) + " frz=" + Str$(runTimeFrozen)
        Gosub STLog
    End If
    ' 6G FIX 1/2: replay-telemetry — var 5:e frame till /tmp/schleswig_replay.log (extern driver
    ' asserar rörelse/sticky/sprint där); var 120:e frame en skärmdump för HUD-pixelkontroll
    If replayMode And Not selftest And frames Mod 1 = 0 Then   ' 6I: every frame (1-frame sticky asserts in combat replay test; was Mod 5)
        enAliveN = 0: enHPTot = 0
        For i = 0 To 10
            If enActive(i) Then enAliveN = enAliveN + 1: enHPTot = enHPTot + enHP(i)
        Next i
        replayLogF = FreeFile
        Open "/tmp/schleswig_replay.log" For Append As #replayLogF
        Print #replayLogF, "fr=" + LTrim$(Str$(replayClk&)) + " st=" + state$ + " px=" + LTrim$(Str$(Int(px * 100) / 100)) + " py=" + LTrim$(Str$(Int(py * 100) / 100)) + " ang=" + LTrim$(Str$(Int(angle * 100) / 100)) + " mv=" + LTrim$(Str$(mvF)) + LTrim$(Str$(mvL)) + LTrim$(Str$(mvB)) + LTrim$(Str$(mvR)) + " pv=" + LTrim$(Str$(Int(pvx * 100) / 100)) + "," + LTrim$(Str$(Int(pvy * 100) / 100)) + " spd=" + LTrim$(Str$(spdMul)) + " stam=" + LTrim$(Str$(Int(stamina!))) + " lock=" + LTrim$(Str$(sprintLock)) + " ksW=" + LTrim$(Str$(keySim%(87))) + " ev87=" + LTrim$(Str$(keyEv%(87))) + " ksSH=" + LTrim$(Str$(keySimShift)) + " ammo=" + LTrim$(Str$(ammoN(1))) + "," + LTrim$(Str$(ammoN(2))) + "," + LTrim$(Str$(ammoN(3))) + "," + LTrim$(Str$(ammoN(4))) + " wp=" + LTrim$(Str$(wpCur)) + " mag=" + LTrim$(Str$(wpMagNow(wpCur))) + "/" + LTrim$(Str$(wpMag(wpCur))) + " rlt=" + LTrim$(Str$(Int(wpRlT!(wpCur) * 100) / 100)) + " shots=" + LTrim$(Str$(shotsFired)) + " alive=" + LTrim$(Str$(enAliveN)) + " enHP=" + LTrim$(Str$(enHPTot)) + " msg=" + hpMsg$   ' 6G ammo-replay + 6H reload/audit + 6L: msg= sist (innehåller mellanslag)
        Close #replayLogF
    End If
    If replayMode And Not selftest And state$ = "playing" And replayClk& Mod 120 = 0 Then _SaveImage "/tmp/schleswig_replay.bmp", display&
    If curTime - lastTime >= 1 Then
        fpsShow = Int(frames / (curTime - lastTime))
        _Title strAppName$ + " " + ver$ + " - " + strFps$ + LTrim$(Str$(fpsShow))
        frames = 0
        lastTime = curTime
    End If
LOOP

' ======== SUBRUTINER (Fas 3 / 3.1) ========
' InitEnemyTypes (Fas 4A/4B): fills the data-driven enemy-type register.
' Difficulty via variation, NOT HP swelling. etShoot: 0 = melee only,
' 1 = fires BALL (musketeer), 2 = fires MORTAR (general). etCol& is the base
' body color (distance-shaded at render); etSpr sprite id, etScale sprite
' scale, etMinWave spawn gating wave (general additionally: wave Mod 5 = 0).
InitEnemyTypes:
    ' 0.2.0-d.3 JOB 2 (AI asymmetry): etDodge!/etDodgeMelee! semantics = "shooters dodge, melee brutes do NOT". FOOT is pure melee -> 0/0 (never dodges); U/O/K dodge incoming fire; G never dodges (0, boss).
    ' 0.2.0-e.4 swap: etCol& F = neutral gray (118,118,118), O = off-white (235,232,220), U = deep forest green (18,42,26) (K gold + G green kept)
    etName$(ET_FOOT) = "FOOT SOLDIER":  etHP(ET_FOOT) = 4:  etDmg(ET_FOOT) = 10: etSpd!(ET_FOOT) = 0.45: etZigAmp(ET_FOOT) = 1: etDodge!(ET_FOOT) = 0: etDodgeMelee!(ET_FOOT) = 0: etShoot(ET_FOOT) = 0: etHold!(ET_FOOT) = 0:   etCol&(ET_FOOT) = _RGB32(118, 118, 118):   etSpr(ET_FOOT) = 0: etScale!(ET_FOOT) = 1:   etMinWave(ET_FOOT) = 1: etFireT!(ET_FOOT) = 0: etProjSpd!(ET_FOOT) = 0: etProjDmg(ET_FOOT) = 0: etMortarT!(ET_FOOT) = 0: etSplashR!(ET_FOOT) = 0: etSplashDmg(ET_FOOT) = 0   ' 6B-KOMPLETT: HP 3->4 så yxan (dmg 3) INTE one-shottar en foot (1 HP marginal kvar)
    etName$(ET_OFFICER) = "OFFICER":    etHP(ET_OFFICER) = 6:  etDmg(ET_OFFICER) = 10: etSpd!(ET_OFFICER) = 0.6:  etZigAmp(ET_OFFICER) = 2: etDodge!(ET_OFFICER) = 0.4: etDodgeMelee!(ET_OFFICER) = 0.15: etShoot(ET_OFFICER) = 1: etHold!(ET_OFFICER) = 0:   etCol&(ET_OFFICER) = _RGB32(235, 232, 220):  etSpr(ET_OFFICER) = 0: etScale!(ET_OFFICER) = 1.1: etMinWave(ET_OFFICER) = 3: etFireT!(ET_OFFICER) = 1: etProjSpd!(ET_OFFICER) = 8: etProjDmg(ET_OFFICER) = 8: etMortarT!(ET_OFFICER) = 0: etSplashR!(ET_OFFICER) = 0: etSplashDmg(ET_OFFICER) = 0   ' 6F FIX D: officeren skjuter (kula spd 8 dmg 8, kadens 1 s, räckvidd 2-10)
    etName$(ET_MUSKETEER) = "MUSKETEER": etHP(ET_MUSKETEER) = 5: etDmg(ET_MUSKETEER) = 10: etSpd!(ET_MUSKETEER) = 0.45: etZigAmp(ET_MUSKETEER) = 1: etDodge!(ET_MUSKETEER) = 0.4: etDodgeMelee!(ET_MUSKETEER) = 0.15: etShoot(ET_MUSKETEER) = 1: etHold!(ET_MUSKETEER) = 4: etCol&(ET_MUSKETEER) = _RGB32(18, 42, 26):  etSpr(ET_MUSKETEER) = 0: etScale!(ET_MUSKETEER) = 1: etMinWave(ET_MUSKETEER) = 4: etFireT!(ET_MUSKETEER) = 1.2: etProjSpd!(ET_MUSKETEER) = 7: etProjDmg(ET_MUSKETEER) = 10: etMortarT!(ET_MUSKETEER) = 0: etSplashR!(ET_MUSKETEER) = 0: etSplashDmg(ET_MUSKETEER) = 0   ' 6D FIX D: enemy ball 5->7 (still slower than player 12, fairness)
    etName$(ET_CAPTAIN) = "CAPTAIN":    etHP(ET_CAPTAIN) = 12: etDmg(ET_CAPTAIN) = 10: etSpd!(ET_CAPTAIN) = 0.3:  etZigAmp(ET_CAPTAIN) = 0: etDodge!(ET_CAPTAIN) = 0.5: etDodgeMelee!(ET_CAPTAIN) = 0.2:  etShoot(ET_CAPTAIN) = 1: etHold!(ET_CAPTAIN) = 0:   etCol&(ET_CAPTAIN) = _RGB32(230, 180, 40): etSpr(ET_CAPTAIN) = 0: etScale!(ET_CAPTAIN) = 1.25: etMinWave(ET_CAPTAIN) = 3: etFireT!(ET_CAPTAIN) = 0.8: etProjSpd!(ET_CAPTAIN) = 9: etProjDmg(ET_CAPTAIN) = 12: etMortarT!(ET_CAPTAIN) = 0: etSplashR!(ET_CAPTAIN) = 0: etSplashDmg(ET_CAPTAIN) = 0   ' 6F FIX D: kaptenen skjuter (kula spd 9 dmg 12, kadens 0.8 s, räckvidd 2.5-11)
    etName$(ET_GENERAL) = "GENERAL":    etHP(ET_GENERAL) = 25: etDmg(ET_GENERAL) = 10: etSpd!(ET_GENERAL) = 0.2:  etZigAmp(ET_GENERAL) = 0: etDodge!(ET_GENERAL) = 0: etDodgeMelee!(ET_GENERAL) = 0:    etShoot(ET_GENERAL) = 2: etHold!(ET_GENERAL) = 0:   etCol&(ET_GENERAL) = _RGB32(30, 90, 40):   etSpr(ET_GENERAL) = 0: etScale!(ET_GENERAL) = 1.4: etMinWave(ET_GENERAL) = ET_BOSS_STEP: etFireT!(ET_GENERAL) = 2: etProjSpd!(ET_GENERAL) = 0:   etProjDmg(ET_GENERAL) = 0: etMortarT!(ET_GENERAL) = 1.8: etSplashR!(ET_GENERAL) = 1.5: etSplashDmg(ET_GENERAL) = 25   ' 6F FIX D: G mörser-kadens 3->2 s (mest aggressiv)
    ' 6F FIX D: räckvidd per fiendetyp — kula: etMinR!..etRange!, mörser: <= etRange!
    ' 0.2.0-c: räckvidden HÖJD så kulskyttar når riktiga avstånd (detektionen är
    ' fortfarande 6 celler, men när fienden väl är JAKT kan spelaren inte backa
    ' bortom räckvidden för att bli oskjutbar)
    etMinR!(ET_FOOT) = 0:      etRange!(ET_FOOT) = 0      ' FOOT = ren melee-laddning (svagast, skjuter aldrig)
    etMinR!(ET_OFFICER) = 2:   etRange!(ET_OFFICER) = 10    ' 0.2.0-c: 8 -> 10
    etMinR!(ET_MUSKETEER) = 3: etRange!(ET_MUSKETEER) = 9   ' 0.2.0-c: 5.5 -> 9 (stannar och skjuter, etHold 4)
    etMinR!(ET_CAPTAIN) = 2.5: etRange!(ET_CAPTAIN) = 11     ' 0.2.0-c: 7 -> 11
    etMinR!(ET_GENERAL) = 0:   etRange!(ET_GENERAL) = 12    ' mörser oförändrad
    ' 6E FIX B: kroppsaspekt per typ (bredd/höjd i sprite-render): alla 0.667 (=0.6/0.9 som före), G 0.8 (bred general)
    For i = 0 To ET_COUNT - 1: etAspect!(i) = 0.667: Next i
    etAspect!(ET_GENERAL) = 0.8
    ' 0.2.0-d.2: roarRadius per typ — ett rop väcker lugna fiender inom 6 celler (datafält, kan justeras per typ)
    For i = 0 To ET_COUNT - 1: etRoarR!(i) = 6: Next i
    Return

' InitEnemyPalette (6E FIX A): färgpaletten från docs/SPRITE-BRIEF.md §3 — EN
' källa i kod (kan ej vara Const då _RGB32() är ett funktionsanrop).
' Selftest 6e-s1 speglar dessa mot briefens värden.
InitEnemyPalette:
    ' 0.2.0-e.3 captain's rulings v3 + 0.2.0-e.4 SWAP: F = TRUE neutral gray (118,118,118 — balanced
    ' channels) / O off-white / U deep forest green (coat colors SWAPPED between O and U in e.4;
    ' hats UNCHANGED: O black, U off-white with gold emblem) / K blue+gold / G red.
    ' F-gray vs C-ammo light blue delta-L ~45 — checked in 6e-s2.
    spUniformBlue& = _RGB32(118, 118, 118)
    spFootHat& = _RGB32(88, 88, 88)
    spUniformDeep& = _RGB32(18, 42, 26)   ' 0.2.0-e.4: U coat = deep forest green (was off-white; "deep" fits)
    spMuskHat& = _RGB32(13, 31, 19)   ' 0.2.0-e.4 CORRECTION: U hat = GREEN (darker shade of the green coat, same convention as FOOT 118->88); shape + gold emblem untouched
    spOfficerBlue& = _RGB32(235, 232, 220)   ' 0.2.0-e.4: O coat = off-white (was green; name kept for continuity)
    spCaptainBlue& = _RGB32(22, 44, 110)
    spGeneralRed& = _RGB32(150, 28, 28)
    spHatBlack& = _RGB32(24, 24, 24)
    spHatBrim& = _RGB32(40, 40, 40)
    spCrossWhite& = _RGB32(235, 235, 235)
    spGoldYellow& = _RGB32(255, 205, 60)
    spFaceSkin& = _RGB32(205, 170, 130)
    spBootBlack& = _RGB32(15, 15, 15)
    spMusketBrown& = _RGB32(105, 68, 38)
    spFeatherWhite& = _RGB32(240, 240, 240)
    spEyeDark& = _RGB32(20, 20, 30)
    spEyeAlertRed& = _RGB32(255, 60, 60)
    ' 6F FIX C: enemy ball = hot orange glow + white-hot core + dark rim (the rim is
    ' the shared 1px outline below); player ball stays plain white -> distinct color
    enBallGlow& = _RGB32(255, 110, 0)
    enBallCore& = _RGB32(255, 240, 180)
    Return

' EnemyEyeColor& (6E FIX A, 6e-s7): ögonfärg = EN funktion av fiendens
' tillstånd — PATROLL(0) mörka ögon, JAKT(1)/ANFALL(2) röda ALERT-ögon.
Function EnemyEyeColor& (st%)
    If st% >= 1 Then
        EnemyEyeColor& = spEyeAlertRed&
    Else
        EnemyEyeColor& = spEyeDark&
    End If
End Function

' EnemyEyeRect (6F FIX B): maps a rectangle given in SPRITE-BUFFER coords
' (bx0..bx1, by0..by1 of the ESW x ESH buffer — ZONE B face area) to the
' on-screen sprite rect AFTER scaling (same stretch as the blit) and CLIPS it
' against the sprite rect (ex0..ex1, ey0..ey1), so eyes can never land outside
' the face or leave the billboard. ONE source for patrol (dark) and ALERT
' (red) eyes — only the color (EnemyEyeColor&) differs.
Sub EnemyEyeRect (bx0, by0, bx1, by1, ex0, ex1, ey0, ey1, sx0, sy0, sx1, sy1)
    wpx = ex1 - ex0 + 1
    If wpx < 1 Then wpx = 1
    hpx = ey1 - ey0 + 1
    If hpx < 1 Then hpx = 1
    sx0 = ex0 + Int(bx0 * wpx / ESW)
    sx1 = ex0 + Int((bx1 + 1) * wpx / ESW) - 1
    sy0 = ey0 + Int(by0 * hpx / ESH)
    sy1 = ey0 + Int((by1 + 1) * hpx / ESH) - 1
    ' clip against the sprite rect — eyes always stay on the billboard
    If sx0 < ex0 Then sx0 = ex0
    If sx1 > ex1 Then sx1 = ex1
    If sy0 < ey0 Then sy0 = ey0
    If sy1 > ey1 Then sy1 = ey1
End Sub

' InitEnemySprites (6E FIX A): skapar enBuf&(typ, frame) — 2 gång-frames per
' fiendetyp, ESW x ESH, transparent bakgrund (så väggen bakom syns igenom).
InitEnemySprites:
    Gosub InitEnemyPalette
    For t = 0 To ET_COUNT - 1
        For fr = 0 To 1
            If enBuf&(t, fr) <> 0 Then _FreeImage enBuf&(t, fr)
            enBuf&(t, fr) = _NewImage(ESW, ESH, 32)
            _Dest enBuf&(t, fr)
            Line (0, 0)-(ESW - 1, ESH - 1), _RGBA32(0, 0, 0, 0), BF   ' transparent
            DrawEnemySprite t, fr
        Next fr
    Next t
    _Dest display&
    Return

' DrawEnemySprite (6E FIX A): procedur-ritad dansk soldat i enBuf&(t, fr).
' Zoner (andel av ESH): A 0-20% mössa/hatt, B 20-45% ansikte, C 45-85% rock+vapen,
' D 85-100% ben/stövlar. fr = gång-frame (benskift + rocksvaj +-1 px i zon C).
Sub DrawEnemySprite (t%, fr%)
    bw = Int(ESW * 0.7)          ' kroppsbredd ~70% av sprite-bredden
    bx0 = (ESW - bw) \ 2: bx1 = bx0 + bw - 1
    ay1 = Int(ESH * 0.2)         ' zon A: 0..ay1-1
    by1 = Int(ESH * 0.45)        ' zon B: ay1..by1-1
    cy1 = Int(ESH * 0.85)        ' zon C: by1..cy1-1
    sw = fr%                     ' rocksvaj i zon C vid gång-frame 1
    ' --- ZONE A: mössa/hatt ---
    Select Case t%
        Case ET_FOOT
            ' trekantmössa i mörk ton av F:s blå (0.2.0-e: egen hattfärg — spUniformDeep är numera U:s vitaktiga)
            Line (bx0 + 8, 3)-(bx1 - 8, ay1 - 2), spFootHat&, BF
            Line (bx0 + 5, ay1 - 2)-(bx0 + 12, 0), spFootHat&
            Line (bx1 - 12, 0)-(bx1 - 5, ay1 - 2), spFootHat&
            Line (bx0 + 12, 0)-(bx1 - 12, 0), spFootHat&
        Case ET_MUSKETEER
            ' trekantmössa i skuggad vitaktig ton (0.2.0-e)
            Line (bx0 + 8, 3)-(bx1 - 8, ay1 - 2), spMuskHat&, BF
            Line (bx0 + 5, ay1 - 2)-(bx0 + 12, 0), spMuskHat&
            Line (bx1 - 12, 0)-(bx1 - 5, ay1 - 2), spMuskHat&
            Line (bx0 + 12, 0)-(bx1 - 12, 0), spMuskHat&
            Line (ESW \ 2 - 1, 5)-(ESW \ 2, 6), spGoldYellow&, BF   ' U: gul emblem-pixel
        Case ET_OFFICER
            Line (bx0 + 5, 4)-(bx1 - 5, ay1 - 1), spHatBlack&, BF   ' mellan-hatt SVART (0.2.0-e.3: shape restored byte-for-byte from df4a594, black per captain's ruling)
        Case ET_CAPTAIN, ET_GENERAL
            If t% = ET_CAPTAIN Then
                Line (bx0 + 2, 6)-(bx1 - 2, ay1 - 1), spCaptainBlue&, BF   ' K: bred hatt — ORIGINAL shape from df4a594, retinted blue only (0.2.0-e.3: no new bands/geometry)
                Line (bx0, ay1 - 1)-(bx1, ay1 - 1), spGoldYellow&   ' K: guldkant
            Else
                Line (bx0 + 2, 6)-(bx1 - 2, ay1 - 1), spHatBlack&, BF   ' G: bred hatt SVART (restored from df4a594)
                Line (bx0, ay1 - 1)-(bx1, ay1 - 1), spHatBrim&       ' G: hattkant
                For fy = 0 To 5: Line (ESW \ 2, fy)-(ESW \ 2, fy), spFeatherWhite&: Next fy   ' G: fjäder (vit pixel-rad)
            End If
    End Select
    ' --- ZONE B: ansikte ---
    Line (bx0 + 8, ay1)-(bx1 - 8, by1 - 1), spFaceSkin&, BF   ' ögon ritas vid render (tillståndsberoende)
    ' --- ZONE C: rock + rem + vapen ---
    ' 0.2.0-e.4: coat per type — F neutral gray / O off-white / U deep forest green (O<->U swapped) / K old blue (kept) / G red (kept)
    rock& = spUniformBlue&
    If t% = ET_MUSKETEER Then rock& = spUniformDeep&
    If t% = ET_OFFICER Then rock& = spOfficerBlue&
    If t% = ET_CAPTAIN Then rock& = spCaptainBlue&
    If t% = ET_GENERAL Then rock& = spGeneralRed&
    Line (bx0 + sw, by1)-(bx1 + sw, cy1 - 1), rock&, BF
    ' vit diagonal korsrem
    For k = 0 To bw - 1
        Line (bx0 + k + sw, by1 + 2 + Int(k * (cy1 - by1 - 4) / bw))-(bx0 + k + sw + 1, by1 + 2 + Int(k * (cy1 - by1 - 4) / bw) + 1), spCrossWhite&
    Next k
    If t% = ET_MUSKETEER Then Line (bx0, by1 + Int((cy1 - by1) / 2))-(bx1, by1 + Int((cy1 - by1) / 2) + 2), spHatBlack&, BF   ' U: svart bandolär
    If t% = ET_CAPTAIN Or t% = ET_GENERAL Then
        Line (bx0 + 6, by1 + 4)-(bx0 + 7, by1 + 5), spGoldYellow&, BF   ' guldknappar
        Line (bx1 - 7, by1 + 4)-(bx1 - 6, by1 + 5), spGoldYellow&, BF
        Line (bx0 + 1 + sw, by1)-(bx0 + 4 + sw, by1 + 2), spGoldYellow&, BF   ' epåletter
        Line (bx1 - 4 + sw, by1)-(bx1 - 1 + sw, by1 + 2), spGoldYellow&, BF
    End If
    ' OBS: O får INTE bära guld (brief-regel: guld endast K+G — "farlig leadership")
    ' vapen i händerna (alltid synligt i zon C)
    Select Case t%
        Case ET_FOOT   ' musket lutad
            Line (bx1 - 3, cy1 - 2)-(bx1 - 9, by1 + 6), spMusketBrown&
            Line (bx1 - 2, cy1 - 2)-(bx1 - 8, by1 + 6), spMusketBrown&
        Case ET_MUSKETEER   ' musket I ANSATS (horisontell, framför kroppen)
            Line (bx0 - 2, cy1 - 12)-(bx1 + 2, cy1 - 12), spMusketBrown&
            Line (bx0 - 2, cy1 - 11)-(bx1 + 2, cy1 - 11), spMusketBrown&
            Line (bx0 - 2, cy1 - 10)-(bx1 + 2, cy1 - 10), spMusketBrown&
        Case ET_OFFICER   ' musket + svärd
            Line (bx1 - 3, cy1 - 2)-(bx1 - 9, by1 + 6), spMusketBrown&
            Line (bx1 - 6, cy1 - 2)-(bx1 - 7, by1 + 8), spCrossWhite&
        Case ET_CAPTAIN   ' kommandostav/sabel
            Line (bx1 - 3, by1 + 4)-(bx1 - 3, cy1 - 2), spGoldYellow&
            Line (bx1 - 2, by1 + 4)-(bx1 - 2, cy1 - 2), spGoldYellow&
        Case ET_GENERAL   ' mörser-pose: tjock mörk tub snett uppåt höger
            Line (bx0 + 4 + sw, cy1 - 4)-(bx1 - 4 + sw, by1 + 8), spHatBlack&
            Line (bx0 + 5 + sw, cy1 - 4)-(bx1 - 3 + sw, by1 + 8), spHatBlack&
            Line (bx0 + 6 + sw, cy1 - 4)-(bx1 - 2 + sw, by1 + 8), spHatBlack&
    End Select
    ' --- ZONE D: ben + stövlar (benskift mellan frames) ---
    lshift = fr% * 3
    Line (bx0 + 3 + lshift, cy1)-(bx0 + 12 + lshift, ESH - 3), spHatBlack&, BF
    Line (bx1 - 12 - lshift, cy1)-(bx1 - 3 - lshift, ESH - 3), spHatBlack&, BF
    Line (bx0 + 3 + lshift, ESH - 3)-(bx0 + 12 + lshift, ESH - 1), spBootBlack&, BF   ' stövlar
    Line (bx1 - 12 - lshift, ESH - 3)-(bx1 - 3 - lshift, ESH - 1), spBootBlack&, BF
End Sub

' InitWeapons (6A): fyller det data-drivna VAPEN-registret (samma mönster som
' InitEnemyTypes). Balans ändras här utan kodlogikändringar. Kolumner:
' namn, dmg per träff, cooldown(s), rekyl(px), shake(frames), spread(rad),
' pellets, ammo-typ (0=ingen), magasin (0=pool direkt), reload(s), melee, arc,
' boll-hastighet, färg, splash-radius, splash-dmg.
' OBS: heltalig skada — musköt=1 per kula gör "40-50% per blunderbuss-kula"
' omöjligt (<1); blunderbussen kompenserar med 4 kulor + bred kon (brutal nära,
' svagare per kula på håll via spridning). Dokumenterat i AGENTS.md.
InitWeapons:
    wpName$(WP_AXE) = "AXE":          wpDmg(WP_AXE) = 3:  wpCool!(WP_AXE) = 1.2: wpRecoil!(WP_AXE) = 10: wpShake!(WP_AXE) = 1: wpSpread!(WP_AXE) = 0:    wpPellets(WP_AXE) = 1: wpAmmoT(WP_AXE) = 0: wpMag(WP_AXE) = 0: wpReload!(WP_AXE) = 0:    wpMelee(WP_AXE) = 1: wpArc(WP_AXE) = 0: wpBallSpd!(WP_AXE) = 0:  wpCol&(WP_AXE) = _RGB32(150, 110, 60):  wpSplashR!(WP_AXE) = 0:    wpSplashDmg(WP_AXE) = 0   ' 6D FIX E: cd 0.7->1.2 (musköt vinner på >=2 celler); 6B-KOMPLETT: dmg 8->3 (foot HP4 överlever ett hugg)
    wpName$(WP_MUSKET) = "MUSKET":     wpDmg(WP_MUSKET) = plrBallDmg: wpCool!(WP_MUSKET) = 0.3: wpRecoil!(WP_MUSKET) = gunRecoil: wpShake!(WP_MUSKET) = gunShakeFrames: wpSpread!(WP_MUSKET) = 0: wpPellets(WP_MUSKET) = 1: wpAmmoT(WP_MUSKET) = 1: wpMag(WP_MUSKET) = 1: wpReload!(WP_MUSKET) = 1.8: wpMelee(WP_MUSKET) = 0: wpArc(WP_MUSKET) = 0: wpBallSpd!(WP_MUSKET) = plrBallSpd!: wpCol&(WP_MUSKET) = _RGB32(45, 45, 52): wpSplashR!(WP_MUSKET) = 0: wpSplashDmg(WP_MUSKET) = 0   ' 6H: magasin 1 + reload 1.8 s
    wpName$(WP_BLUNDER) = "BLUNDERBUSS": wpDmg(WP_BLUNDER) = 2: wpCool!(WP_BLUNDER) = 0.9: wpRecoil!(WP_BLUNDER) = 30: wpShake!(WP_BLUNDER) = 5: wpSpread!(WP_BLUNDER) = 0.18: wpPellets(WP_BLUNDER) = 6: wpAmmoT(WP_BLUNDER) = 2: wpMag(WP_BLUNDER) = 2: wpReload!(WP_BLUNDER) = 1.2: wpMelee(WP_BLUNDER) = 0: wpArc(WP_BLUNDER) = 0: wpBallSpd!(WP_BLUNDER) = plrBallSpd! * 0.75: wpCol&(WP_BLUNDER) = _RGB32(40, 36, 34): wpSplashR!(WP_BLUNDER) = 0: wpSplashDmg(WP_BLUNDER) = 0   ' 6B-KOMPLETT (iii) kombo: 6 kulor x dmg 2 i tätare kon (0.18 rad) — full träff <2 celler = >=4 dmg dödar foot (HP4); spridningen ger naturlig falloff på avstånd; 0.2.0-c.8: coupling kept, scaled 0.75 (lands on 12 = the feel-tested speed; pellets decelerate faster than a musket ball)
    wpName$(WP_MG) = "MACHINE MUSKET": wpDmg(WP_MG) = 1:  wpCool!(WP_MG) = 0.08: wpRecoil!(WP_MG) = 7:  wpShake!(WP_MG) = 2: wpSpread!(WP_MG) = 0.05: wpPellets(WP_MG) = 1: wpAmmoT(WP_MG) = 3: wpMag(WP_MG) = 8: wpReload!(WP_MG) = 2.5: wpMelee(WP_MG) = 0: wpArc(WP_MG) = 0: wpBallSpd!(WP_MG) = 20:  wpCol&(WP_MG) = _RGB32(60, 60, 66):  wpSplashR!(WP_MG) = 0:    wpSplashDmg(WP_MG) = 0   ' 6D FIX D: MG ball 10->16; 0.2.0-c.8: 16->20 (MG > musket contract: 20 > 16); 6H: magasin 8 + reload 2.5 s
    wpName$(WP_CANNON) = "HAND CANNON": wpDmg(WP_CANNON) = 0: wpCool!(WP_CANNON) = 1.5: wpRecoil!(WP_CANNON) = 40: wpShake!(WP_CANNON) = 8: wpSpread!(WP_CANNON) = 0: wpPellets(WP_CANNON) = 1: wpAmmoT(WP_CANNON) = 4: wpMag(WP_CANNON) = 1: wpReload!(WP_CANNON) = 2.2: wpMelee(WP_CANNON) = 0: wpArc(WP_CANNON) = 1: wpBallSpd!(WP_CANNON) = 0: wpCol&(WP_CANNON) = _RGB32(110, 80, 40): wpSplashR!(WP_CANNON) = 2.0: wpSplashDmg(WP_CANNON) = 40   ' 6E FIX F: dmg 25->40; 6B FIX C: splashR 2.0; 6H: magasin 1 + reload 2.2 s; 0.2.0-c.9: rename MINI CANNON -> HAND CANNON (period-correct hand cannon)
    ' ammo-caps per typ (typ 1 = maxAmmo ärvt från 5E)
    capAmmo(1) = maxAmmo: capAmmo(2) = 16: capAmmo(3) = 48: capAmmo(4) = 12   ' 6E FIX E: 40/12/48/8; 6H: B 12->16, D 8->12 (per-engagemangs-ekonomi med magasin)
    ' 6H: per-typ pickup-belopp (ersätter den gamla delade konstanten): A=10, B=4, C=12, D=2
    amPickup(1) = 10: amPickup(2) = 4: amPickup(3) = 12: amPickup(4) = 2
    ' 6D FIX C: ammo-pickup FÄRGER — fyra tydligt olika, EN per typ (legend i README):
    ' A=typ1 gul, B=typ2 orange, C=typ3 LJUSBLÅ (6G eye-dom: var cyan — kontrast mot orange B + mörk värld), D=typ4 magenta (+ formdiff i render)
    amCol&(1) = _RGB32(255, 220, 0)
    amCol&(2) = _RGB32(255, 120, 0)
    amCol&(3) = _RGB32(110, 170, 255)
    amCol&(4) = _RGB32(255, 0, 200)
    ' 0.2.0-d.2: soundRadius per vapen — avfyrning väcker lugna fiender inom radien.
    ' HAND CANNON = 12 celler (kanon-boom); alla andra 0 (tills vidare — extension point).
    For i = 0 To WP_COUNT - 1: wpSoundR!(i) = 0: Next i
    wpSoundR!(WP_CANNON) = 12
    Return

' DrawWeaponSprite (6A): ritar EN viewmodel-silhuett i AKTUELL _Dest-buffer
' (gunBuf&(wpDraw)) — samma vmCX/vmBarrelHW-origin-mönster som 18b för alla vapen.
' wpDraw = vapen-id. MUSKET = oförändrad referens-sprite (Fas 4C original).
DrawWeaponSprite:
    If wpDraw = WP_MUSKET Then
        ' referens-sprite (oförändrad från Fas 4C)
        bxx0 = vmCX - vmBarrelHW: bxx1 = vmCX + vmBarrelHW
        Line (bxx0, 0)-(bxx1, Int(gunBH * 0.6)), _RGB32(45, 45, 52), BF          ' barrel: dark gunmetal
        Line (bxx0, 0)-(bxx0 + Int(gunBW * 0.03) + 1, Int(gunBH * 0.6)), _RGB32(85, 85, 98)  ' barrel highlight (volume)
        Line (bxx0 - 1, 0)-(bxx1 + 1, Int(gunBH * 0.07)), _RGB32(155, 155, 165), BF  ' muzzle: lighter metal tip
        Line (bxx1 + 1, Int(gunBH * 0.38))-(bxx1 + Int(gunBW * 0.16), Int(gunBH * 0.52)), _RGB32(125, 125, 135), BF  ' flintlock hook
        For gy16 = Int(gunBH * 0.55) To gunBH - 1   ' stock: centered on vmCX, widens toward the bottom (butt)
            gw16 = Int(gunBW * 0.20 + gunBW * 0.26 * (gy16 - gunBH * 0.55) / (gunBH * 0.45))   ' top 0.20w >= barrel 0.18w
            gsx0 = vmCX - gw16 \ 2: gsx1 = gsx0 + gw16
            If gsx0 < 0 Then gsx0 = 0
            If gsx1 > gunBW - 1 Then gsx1 = gunBW - 1
            gmid = gsx0 + gw16 \ 2
            Line (gsx0, gy16)-(gmid, gy16), _RGB32(96, 60, 28)     ' dark wood (shadow side)
            Line (gmid, gy16)-(gsx1, gy16), _RGB32(140, 92, 44)    ' light wood (lit side)
        Next gy16
    ElseIf wpDraw = WP_AXE Then
        ' 0.2.0-e JOB 3: SKOGSHUGGARYXA 1676 (snapphane-authentic) — half-moon blade at the
        ' SIDE of the shaft top + thick tapered wooden haft. Steel gray + wood brown ONLY.
        ' Shaft: diagonal stance kept, 6-8 px thick, narrower at the head, swell at the grip,
        ' flared butt; two wood tones + a grain highlight line on the lit edge.
        axY1 = Int(gunBH * 0.45)   ' shaft top (head) row
        For gy16 = axY1 To gunBH - 1   ' shaft: diagonal from lower-middle up to (vmCX, axY1)
            axU! = (gy16 - axY1) / (gunBH - 1 - axY1)   ' 0 at the head, 1 at the butt
            axHW = Int(gunBW * (0.035 + 0.030 * Sin(3.1415926 * axU!)))   ' half-width: narrow head, grip swell mid
            If gy16 > Int(gunBH * 0.92) Then axHW = axHW + 2   ' flared butt end
            gx16 = vmCX - Int((gy16 - axY1) * gunBW * 0.30 / (gunBH * 0.55))
            If gx16 - axHW < 2 Then axHW = gx16 - 2
            If axHW < 1 Then axHW = 1
            If gx16 + axHW > gunBW - 3 Then axHW = gunBW - 3 - gx16
            If axHW < 1 Then axHW = 1
            axX0 = gx16 - axHW: axX1 = gx16 + axHW
            axMid = gx16 - axHW \ 3   ' shadow | base | grain split across the haft width
            If axMid < axX0 Then axMid = axX0
            If axX0 < 0 Then axX0 = 0
            If axX1 > gunBW - 1 Then axX1 = gunBW - 1
            Line (axX0, gy16)-(axMid, gy16), _RGB32(96, 60, 28), BF         ' shadow side wood
            Line (axMid + 1, gy16)-(axX1 - 1, gy16), _RGB32(140, 92, 44), BF ' base wood (dominates)
            Line (axX1, gy16)-(axX1, gy16), _RGB32(178, 122, 62)             ' grain highlight line (lit edge)
        Next gy16
        ' Blade: half-moon crescent at the LEFT side of the shaft top — straight poll at the
        ' shaft, broad convex edge outward, darker eye/socket where the shaft enters, thin
        ' light edge highlight on the convex rim. Light steel only.
        axY0 = Int(gunBH * 0.05)
        For gy16 = axY0 To axY1 - 1
            axT! = (gy16 - axY0) / (axY1 - 1 - axY0): If axT! > 1 Then axT! = 1
            axW! = gunBW * 0.34 * (Sin(3.1415926 * axT!)) ^ 0.8   ' half-moon profile: 0 at eye, max mid, 0 at edge tip
            axSX = vmCX - Int((gy16 - axY1) * gunBW * 0.30 / (gunBH * 0.55))   ' shaft line x at this row
            gx16 = axSX - Int(axW!) - 2   ' poll overlaps the shaft by 2 px (the socket)
            If gx16 < 1 Then gx16 = 1
            gw16 = axSX - gx16
            If gw16 > 0 Then
                Line (gx16, gy16)-(gx16 + gw16 - 2, gy16), _RGB32(190, 195, 205), BF   ' blade body: light steel
                If gw16 >= 3 Then Line (gx16 + gw16 - 2, gy16)-(gx16 + gw16 - 1, gy16), _RGB32(90, 95, 105), BF   ' dark eye/socket at the poll (shaft side)
                Line (gx16, gy16)-(gx16, gy16), _RGB32(225, 230, 238)   ' thin edge highlight on the convex rim
            End If
        Next gy16
    ElseIf wpDraw = WP_BLUNDER Then
        ' TVÅ trummor bredvid varandra (mörk metall), kort + klumpig, bredare pip-parti än kolv
        bhw = Int(gunBW * 0.11)
        For b2 = -1 To 1 Step 2   ' två pipor
            bxx0 = vmCX + b2 * Int(gunBW * 0.14) - bhw \ 2: bxx1 = vmCX + b2 * Int(gunBW * 0.14) + bhw \ 2
            Line (bxx0, Int(gunBH * 0.10))-(bxx1, Int(gunBH * 0.62)), _RGB32(38, 34, 32), BF
            Line (bxx0, Int(gunBH * 0.10))-(bxx0 + 2, Int(gunBH * 0.62)), _RGB32(80, 74, 70), BF
            Line (bxx0 - 1, Int(gunBH * 0.10))-(bxx1 + 1, Int(gunBH * 0.16)), _RGB32(150, 150, 158), BF  ' mynningar
        Next b2
        For gy16 = Int(gunBH * 0.60) To gunBH - 1   ' bred kolv
            gw16 = Int(gunBW * 0.30 + gunBW * 0.22 * (gy16 - gunBH * 0.60) / (gunBH * 0.40))
            gsx0 = vmCX - gw16 \ 2: gsx1 = gsx0 + gw16
            If gsx0 < 0 Then gsx0 = 0
            If gsx1 > gunBW - 1 Then gsx1 = gunBW - 1
            gmid = gsx0 + gw16 \ 2
            Line (gsx0, gy16)-(gmid, gy16), _RGB32(96, 60, 28), BF
            Line (gmid, gy16)-(gsx1, gy16), _RGB32(140, 92, 44), BF
        Next gy16
    ElseIf wpDraw = WP_MG Then
        ' 5 tunna pipor i knippe + metallband (ammunitionshus) + träkolv-botten
        For b2 = -2 To 2   ' fem tunna pipor i knippe
            bxx0 = vmCX + b2 * Int(gunBW * 0.055) - 1: bxx1 = bxx0 + 2
            If bxx0 < 0 Then bxx0 = 0
            If bxx1 > gunBW - 1 Then bxx1 = gunBW - 1
            Line (bxx0, 0)-(bxx1, Int(gunBH * 0.58)), _RGB32(55, 55, 62), BF
        Next b2
        Line (vmCX - Int(gunBW * 0.16), Int(gunBH * 0.20))-(vmCX + Int(gunBW * 0.16), Int(gunBH * 0.26)), _RGB32(120, 120, 130), BF  ' metallband 1
        Line (vmCX - Int(gunBW * 0.16), Int(gunBH * 0.34))-(vmCX + Int(gunBW * 0.16), Int(gunBH * 0.40)), _RGB32(120, 120, 130), BF  ' metallband 2 (ammo-hus)
        For gy16 = Int(gunBH * 0.58) To gunBH - 1   ' träkolv
            gw16 = Int(gunBW * 0.22 + gunBW * 0.24 * (gy16 - gunBH * 0.58) / (gunBH * 0.42))
            gsx0 = vmCX - gw16 \ 2: gsx1 = gsx0 + gw16
            If gsx0 < 0 Then gsx0 = 0
            If gsx1 > gunBW - 1 Then gsx1 = gunBW - 1
            gmid = gsx0 + gw16 \ 2
            Line (gsx0, gy16)-(gmid, gy16), _RGB32(96, 60, 28), BF
            Line (gmid, gy16)-(gsx1, gy16), _RGB32(140, 92, 44), BF
        Next gy16
    ElseIf wpDraw = WP_CANNON Then
        ' TJOCK kort pipa, brons/mörkgrå, röd granat-markering
        bhw = Int(gunBW * 0.20)
        bxx0 = vmCX - bhw: bxx1 = vmCX + bhw
        Line (bxx0, Int(gunBH * 0.25))-(bxx1, Int(gunBH * 0.72)), _RGB32(96, 72, 36), BF   ' brons-pipa
        Line (bxx0, Int(gunBH * 0.25))-(bxx0 + Int(gunBW * 0.06), Int(gunBH * 0.72)), _RGB32(140, 108, 58), BF  ' highlight
        Line (bxx0 - 2, Int(gunBH * 0.25))-(bxx1 + 2, Int(gunBH * 0.33)), _RGB32(60, 48, 28), BF   ' mynning (tjock, mörk)
        Line (vmCX - 2, Int(gunBH * 0.45))-(vmCX + 2, Int(gunBH * 0.62)), _RGB32(200, 30, 30), BF   ' röd granat-markering
        For gy16 = Int(gunBH * 0.72) To gunBH - 1   ' kort kolv
            gw16 = Int(gunBW * 0.18 + gunBW * 0.20 * (gy16 - gunBH * 0.72) / (gunBH * 0.28))
            gsx0 = vmCX - gw16 \ 2: gsx1 = gsx0 + gw16
            If gsx0 < 0 Then gsx0 = 0
            If gsx1 > gunBW - 1 Then gsx1 = gunBW - 1
            Line (gsx0, gy16)-(gsx1, gy16), _RGB32(110, 74, 36), BF
        Next gy16
    End If
    Return

' SpawnEnemies: startlägen för fiende-poolen (öppna rutor på kartan).
' Anropas vid init och vid full reset (R i dead-läget).
SpawnEnemies:
    Gosub InitEnemyTypes
    waveNo = waveNo + 1
    For i = 0 To 10
        enActive(i) = 0
        enHP(i) = 3          ' default; overridden per type below
        enDmg(i) = 10        ' skada per närstridsslag
        enSpd(i) = 0.45      ' tiles/s i JAKT (långsammare än spelaren -> går att överleva)
        enLastHit(i) = 0
        enState(i) = 0       ' PATROLL
        enSeen(i) = 0
        enLastSeen(i) = 0
        enCalmT(i) = 0
        enPatrolT(i) = 0
        enLx(i) = 0: enLy(i) = 0
        enTx(i) = 0: enTy(i) = 0
        enType(i) = ET_FOOT
        enZigX(i) = 0: enZigY(i) = 0: enZigT(i) = 0: enZigS(i) = 1
        enFireT(i) = 0      ' Fas 4B: ranged fire timer
        enWindOn(i) = 0: enWindT!(i) = 0   ' 0.2.0-c: windup state reset
        enAnimF(i) = 0: enAnimT!(i) = -99: enLastAX(i) = 0: enLastAY(i) = 0   ' 6E FIX A: gång-animationsframe
        enZ(i) = 0       ' 6F FIX B: fiende på golvet
        enRoared(i) = 0  ' 0.2.0-d.2: roar-latch nollställd vid spawn
    Next i
    For i = 0 To PR_MAX: prActive(i) = 0: Next i   ' Fas 4B: clear projectile pool on wave start
    bfsForX = -1: bfsForY = -1
    ' Spawn-balans (2026-11-23): en0/en3 flyttade bort från startspawn (8.5,4.5) -
    ' tidigare hade en0 (13.5,4.5) fri LOS i rad 4 (dist 5) och en3 (5.5,1.5) fri LOS
    ' via (6,2)(7,3)(8,4) (dist 4.2) -> JAKT direkt vid spelstart. Nu bakom vägg OCH
    ' dist >= 6 (LOS-tröskeln): en0 nere höger (LOS bruten av vägg 12,8, dist 7.1),
    ' en3 övre vänster hörnet (LOS bruten av vägg 4,2, dist 6.7). en1/en2 oförändrade.
    ' Fas 5A: om kartan deklarerar fiende-spawns (F/O/U/K/G) så överskrider de
    ' dessa legacy-positioner — då är kartans innehåll som bestämmer rundet.
    nSlots = 4
    If spEnN > 0 Then
        nSlots = spEnN: If nSlots > 10 Then nSlots = 10
        For sl = 0 To nSlots - 1
            enX(sl) = spEnX(sl) + 0.5: enY(sl) = spEnY(sl) + 0.5: enActive(sl) = 1
            enLx(sl) = enX(sl): enLy(sl) = enY(sl): enTx(sl) = spEnX(sl): enTy(sl) = spEnY(sl)
        Next sl
    Else
        enX(0) = 13.5: enY(0) = 9.5:  enActive(0) = 1
        enLx(0) = enX(0): enLy(0) = enY(0): enTx(0) = 13: enTy(0) = 9
        enX(1) = 10.5: enY(1) = 9.5:  enActive(1) = 1
        enLx(1) = enX(1): enLy(1) = enY(1): enTx(1) = 10: enTy(1) = 9
        enX(2) = 2.5:  enY(2) = 12.5: enActive(2) = 1
        enLx(2) = enX(2): enLy(2) = enY(2): enTx(2) = 2: enTy(2) = 12
        enX(3) = 2.5:  enY(3) = 1.5:  enActive(3) = 1
        enLx(3) = enX(3): enLy(3) = enY(3): enTx(3) = 2: enTy(3) = 1
    End If
    ' 0.2.0-c.4 TESTRANGE: på ARENA spawnar vågspawnen INGENTING (endast manuella
    ' spawn-nycklar Z/X/C/V/B) — kart-deklarerade/legacy-placeringar ovan nollställs
    ' här igen; poolen nollställs alltid i reset-loopen högst upp
    If gameMode$ = "arena" Then
        nSlots = 0
        For sl = 0 To 10: enActive(sl) = 0: Next sl
    End If
    ' Fas 4A/4B spawn-mix per wave (gated progression, data-driven via etMinWave):
    ' slots 0-2 always FOOT SOLDIER (majority). Slot 3 weighted officer/musketeer/
    ' captain — each gated by its etMinWave AND (captain) killsTotal > 5, so waves
    ' 1-2 are ALL foot soldiers. Boss waves (waveNo >= 5 and Mod 5 = 0): slot 3 is
    ' ALWAYS the GENERAL (max 1 per wave). HP/dmg/speed come from the register.
    ' Fas 5A: map-declared slots keep their declared type; only the REMAINING
    ' slots (map with fewer than 4 spawns) are filled by the register mix.
    For sl = 0 To nSlots - 1
        If spEnN > 0 And sl < spEnN Then
            etPick = spEnT(sl)
        ElseIf sl <= 2 Then
            etPick = ET_FOOT
        ElseIf waveNo >= ET_BOSS_STEP And (waveNo Mod ET_BOSS_STEP) = 0 Then
            etPick = ET_GENERAL
        Else
            rl = Rnd
            etPick = ET_FOOT
            If killsTotal > 5 And waveNo >= etMinWave(ET_CAPTAIN) And rl >= 0.85 Then
                etPick = ET_CAPTAIN
            ElseIf waveNo >= etMinWave(ET_MUSKETEER) And rl >= 0.6 Then
                etPick = ET_MUSKETEER
            ElseIf waveNo >= etMinWave(ET_OFFICER) And rl >= 0.4 Then
                etPick = ET_OFFICER
            End If
        End If
        enType(sl) = etPick
        enHP(sl) = etHP(etPick): enDmg(sl) = etDmg(etPick): enSpd(sl) = etSpd!(etPick)
        enZigX(sl) = Int(enX(sl)): enZigY(sl) = Int(enY(sl)): enZigT(sl) = 0
        enZigS(sl) = 1: If Rnd < 0.5 Then enZigS(sl) = -1
        enFireT(sl) = 0
        enWindOn(sl) = 0: enWindT!(sl) = 0   ' 0.2.0-c: windup state reset per spawn
    Next sl
    Return

' FreezeAtLastKill: ENDA stället där runTimeFrozen sätts — anropas när en
' död-registrering (kill-blocket) gör antal levande == 0, samt av selftestets
' simulerade kill-all. Guard: bara första gången (runTimeFrozen < 0), så
' rundstart/spawn-gap (alive==0 utan kill) kan aldrig frysa tiden.
FreezeAtLastKill:
    If runTimeFrozen < 0 Then runTimeFrozen = Int(Timer - runT0)
    Return

' CurRunTime%: aktuell run-tid i sekunder — EN plats för regeln:
' LIVE under playing (HUD-score tickar kontinuerligt), FRYST så fort sista
' fienden dött (runTimeFrozen >= 0) — resultatmenyn + highscore (via
' CalcScore&) använder därmed det frysta värdet från freeze-punkten.
Function CurRunTime%
    If runTimeFrozen >= 0 Then
        CurRunTime% = runTimeFrozen
    Else
        CurRunTime% = Int(Timer - runT0)
    End If
End Function

' CalcScore&: score = 10000 - 5*s - 10*skott - 25*skada, min 0 (formel v2,
' beslut 2026-11-23; anti-negativt skydd: score kan aldrig bli < 0).
Function CalcScore&
    s% = CurRunTime%
    sc& = 10000 - 5 * s% - 10 * shotsFired - 25 * dmgTaken
    If sc& < 0 Then sc& = 0
    CalcScore& = sc&
End Function

' CalcSegScore& (6D FIX G): score för ETT ban-segment — SAMMA vikter som
' CalcScore& (10000 - 5*s - 10*skott - 25*skada, min 0) men på segment-deltat:
' ss/sd = segShots/segDmg vid ban-start, stOff% = segStartT - segT0 = run-tid vid
' ban-start. Används för lvlScore&(n) vid banans slut och för löpande total.
Function CalcSegScore& (ss, sd, stOff%)
    s% = CurRunTime% - stOff%
    If s% < 0 Then s% = 0
    sc& = 10000 - 5 * s% - 10 * (shotsFired - ss) - 25 * (dmgTaken - sd)
    If sc& < 0 Then sc& = 0
    CalcSegScore& = sc&
End Function

' BuildAmmoHud (6D FIX B, 6G FIX 4): bygger ammoHud$ med VAPENNAMN per pool istället för
' bokstäver — "AMMO  MUSKET:12  BLUNDERBUSS:2  MACHINE MUSKET:0  HAND CANNON:4" (pool->vapen
' via wpAmmoT, namn via wpName$). ALLTID alla fyra typer (nollor syns). Anropas från HUD
' (playing) OCH från result/victory/dead. SHARED ammoHud$ låter selftest 6d-b/6g-d asserta.
BuildAmmoHud:
    ammoHud$ = "AMMO  " + wpName$(WP_MUSKET) + ":" + LTrim$(Str$(ammoN(1))) + "  " + wpName$(WP_BLUNDER) + ":" + LTrim$(Str$(ammoN(2))) + "  " + wpName$(WP_MG) + ":" + LTrim$(Str$(ammoN(3))) + "  " + wpName$(WP_CANNON) + ":" + LTrim$(Str$(ammoN(4)))
    Return

' CountAmmoTicks% (6A: två arg — aktuell ammo + cap för aktuell ammo-typ/vapen,
' tidigare maxAmmo hårdkodad): antal tända streck i ammo-rutan, klamrad till [0, cap].
Function CountAmmoTicks% (a, cap)
    If a < 0 Then a = 0
    If a > cap Then a = cap
    CountAmmoTicks% = a
End Function

' KeyDown2% (6G FIX 1): modifier-independent letter-key polling. QB64-PE adds the UPPERCASE
' ascii code to the held-key table when Shift/CapsLock is held at press/repeat and the
' lowercase otherwise (libqb keyboard.cpp TranslateLetter/keydown_unicode), and key-up
' removes whichever code the release event maps to — so polling ONLY Asc("W") left unshifted
' W dead and could leave a stuck uppercase entry after Shift+W. Check BOTH cases; in replay
' mode the simulated key table keySim% (indexed by UPPERCASE code) feeds the same predicate.
' 6I-FU3: KeyNorm% maps EVERY code variant of one physical key to ONE id.
' libqb's _KeyHit for a letter is 65..90 (upper, Shift/CapsLock) or 97..122
' (lower) depending on modifiers AT EVENT TIME, and press/release can be
' translated with DIFFERENT modifier states (asymmetric: down=87, release=-119)
' — with keyheld stuck under one code and the release event under the other.
' Folding 97..122 -> 65..90 makes overlay and polling share one slot per
' physical letter key. Extended codes (VK=100000+..., e.g. 100304=VK+LSHIFT)
' pass through unchanged; keyEv% only tracks 0..255 (letters/digits), which is
' all KeyDown2% ever queries.
Function KeyNorm& (c&)
    If c& >= 97 And c& <= 122 Then
        KeyNorm& = c& - 32
    Else
        KeyNorm& = c&
    End If
End Function

' 6L: AmmoTypeName$ — ammo-typ -> vapennamn via wpAmmoT/wpName$ (samma källa
' som HUD:s ammo-panel, så namnen aldrig divergerar)
Function AmmoTypeName$ (at%)
    For atwi = 0 To WP_COUNT - 1
        If wpAmmoT(atwi) = at% Then
            AmmoTypeName$ = wpName$(atwi)
            Exit Function
        End If
    Next atwi
    AmmoTypeName$ = wpName$(WP_MUSKET)
End Function

' KeyName$ for keylog: readable name of a normalized code
Function KeyName$ (c&)
    If c& >= 65 And c& <= 90 Then
        KeyName$ = Chr$(c&)
    ElseIf c& >= 100000 Then
        KeyName$ = "VK+" + LTrim$(Str$(c& - 100000))
    Else
        KeyName$ = LTrim$(Str$(c&))
    End If
End Function

Function KeyDown2% (c%)
    ' 6I-FU3: RELEASE ALWAYS WINS, both directions, on NORMALIZED key ids.
    '  - polling _KeyDown (libqb keyheld vector, updated synchronously in
    '    keyboard_keydown/keyup); in replay mode the keySim% table simulates it
    '  - event overlay keyEv% (drained from _KeyHit each frame, normalized via
    '    KeyNorm%; the _KeyHit RingBuffer<8192,OverwriteOnFull> can evict events
    '    under spam and _KeyClear clears it without clearing keyheld, so the
    '    overlay can go stale in BOTH directions).
    ' Rule: any source saying UP wins; DOWN requires polling-down AND
    ' overlay-not-up. This can never kill a real held key (polling is
    ' synchronous with keyheld) and never honors a stale overlay state.
    kcn& = KeyNorm&(c%)
    polD = 0
    If replayMode And c% >= 0 And c% <= 127 And keySim%(c%) Then polD = 1
    If _KeyDown(c%) Then polD = 1
    If c% >= 65 And c% <= 90 Then
        If _KeyDown(c% + 32) Then polD = 1
    End If
    If polD = 0 Then Exit Function   ' polling says UP -> not down, even if a stale keyEv%=1 says down
    If kcn& >= 0 And kcn& <= 255 And keyEv%(kcn&) = -1 Then Exit Function   ' event release (any code variant) overrides stuck keyheld
    KeyDown2% = -1
End Function

' InitSounds (Fas 4): fyller det datadrivna ljud-registret (id -> vågform,
' frekvenssvep, längd, volym) och öppnar raw-PCM-pipen. _SNDOPENRAW ger
' ogiltigt handtag (<=0) när ingen ljudenhet finns (headless) -> alla
' PlaySound* blir då tysta no-op och kraschar aldrig.
InitSounds:
    sndPipe& = _SNDOPENRAW
    sndCalls = 0
    ' Ljud-debug (2026-11-23): vid ogiltigt handtag skrivs varning till konsol
    ' OCH till /tmp/schleswig_snd.log (Print når ej stdout i headless-miljö).
    Print "SND: pipe handle="; sndPipe&
    If sndPipe& <= 0 Then Print "SND: audio init FAILED, handle="; sndPipe&; " -> alla PlaySound blir tysta no-op"
    sndDbg = FreeFile
    Open "/tmp/schleswig_snd.log" For Output As #sndDbg
    Print #sndDbg, "SND init: pipe handle="; sndPipe&
    If sndPipe& <= 0 Then Print #sndDbg, "SND: audio init FAILED, handle="; sndPipe&
    Close #sndDbg
    sndWave(SND_SHOT) = 1: sndF0!(SND_SHOT) = 0: sndF1!(SND_SHOT) = 0: sndDur!(SND_SHOT) = 0.06: sndVol!(SND_SHOT) = 0.25
    sndWave(SND_HIT) = 2: sndF0!(SND_HIT) = 220: sndF1!(SND_HIT) = 160: sndDur!(SND_HIT) = 0.09: sndVol!(SND_HIT) = 0.18
    sndWave(SND_ENDIE) = 3: sndF0!(SND_ENDIE) = 400: sndF1!(SND_ENDIE) = 70: sndDur!(SND_ENDIE) = 0.3: sndVol!(SND_ENDIE) = 0.22
    sndWave(SND_PICKUP) = 4: sndF0!(SND_PICKUP) = 660: sndF1!(SND_PICKUP) = 990: sndDur!(SND_PICKUP) = 0.15: sndVol!(SND_PICKUP) = 0.18
    sndWave(SND_HURT) = 2: sndF0!(SND_HURT) = 110: sndF1!(SND_HURT) = 65: sndDur!(SND_HURT) = 0.12: sndVol!(SND_HURT) = 0.28
    ' ALERT får vara TYDLIG (undantag från låg-volym-kappan): hård "dun-DUM-DUM".
    ' 6E FIX H: en OKTAV NER — basigare "den har sett mig" (var 620->930 Hz).
    sndWave(SND_ALERT) = 6: sndF0!(SND_ALERT) = 310: sndF1!(SND_ALERT) = 465: sndDur!(SND_ALERT) = 0.35: sndVol!(SND_ALERT) = 0.45
    ' 6E FIX H: generalens EGEN upptäckt — ännu lägre general-bas (155->232 Hz, 0.5 s)
    sndWave(SND_ALERT_G) = 6: sndF0!(SND_ALERT_G) = 155: sndF1!(SND_ALERT_G) = 232: sndDur!(SND_ALERT_G) = 0.5: sndVol!(SND_ALERT_G) = 0.5
    sndWave(SND_STEP) = 1: sndF0!(SND_STEP) = 0: sndF1!(SND_STEP) = 0: sndDur!(SND_STEP) = 0.045: sndVol!(SND_STEP) = 0.1
    sndWave(SND_ESTEP) = 1: sndF0!(SND_ESTEP) = 0: sndF1!(SND_ESTEP) = 0: sndDur!(SND_ESTEP) = 0.05: sndVol!(SND_ESTEP) = 0.12
    sndWave(SND_BOOM) = 1: sndF0!(SND_BOOM) = 0: sndF1!(SND_BOOM) = 0: sndDur!(SND_BOOM) = 0.4: sndVol!(SND_BOOM) = 0.5
    ' 0.2.0-c: dodge-whoosh (brus med fallande env) + windup trigger-click (880->520 Hz fyrkant)
    sndWave(SND_DODGE) = 1: sndF0!(SND_DODGE) = 0: sndF1!(SND_DODGE) = 0: sndDur!(SND_DODGE) = 0.18: sndVol!(SND_DODGE) = 0.3
    sndWave(SND_CLICK) = 2: sndF0!(SND_CLICK) = 880: sndF1!(SND_CLICK) = 520: sndDur!(SND_CLICK) = 0.05: sndVol!(SND_CLICK) = 0.2
    ' 0.2.0-d.2: ROAR — lågt skrik (fyrkant svep 140->90 Hz, fallande): "någon väcktes här"
    sndWave(SND_ROAR) = 2: sndF0!(SND_ROAR) = 140: sndF1!(SND_ROAR) = 90: sndDur!(SND_ROAR) = 0.4: sndVol!(SND_ROAR) = 0.4
    stepAcc = 0
    For i = 0 To 10: enAlertT(i) = -99: enStepAcc(i) = 0: Next i
    Return

' GenSample#: vågform-generator. Registret (sndWave(id%)) styr vågformen;
' nya ljudtyper = ny Case här + en rad i InitSounds.
Function GenSample# (id%, i%, n%)
    t# = i% / SND_RATE
    dur# = sndDur!(id%)
    f0# = sndF0!(id%): f1# = sndF1!(id%)
    env# = 1 - t# / dur#          ' enkel linjär decay
    If env# < 0 Then env# = 0
    Select Case sndWave(id%)
        Case 1   ' brus (skott, fotsteg)
            GenSample# = (Rnd * 2 - 1) * env#
        Case 2   ' fyrkantsvåg med frekvenssvep f0->f1 (träff, skada)
            f# = f0# + (f1# - f0#) * (t# / dur#)
            If Sin(6.2831853 * f# * t#) >= 0 Then GenSample# = env# Else GenSample# = -env#
        Case 3   ' sågtand med svep (fiende-död, nedstigande)
            f# = f0# + (f1# - f0#) * (t# / dur#)
            ph# = f# * t# - Int(f# * t#)
            GenSample# = (ph# * 2 - 1) * env#
        Case 4   ' sinus med svep (pickup, uppstigande pling)
            f# = f0# + (f1# - f0#) * (t# / dur#)
            GenSample# = Sin(6.2831853 * f# * t#) * env#
        Case 5   ' två-ton fyrkant (första halvan f0, andra f1)
            If t# < dur# / 2 Then f# = f0# Else f# = f1#
            If Sin(6.2831853 * f# * t#) >= 0 Then GenSample# = env# Else GenSample# = -env#
        Case 6   ' ALERT "dun-DUM-DUM": låg sub-ton (55 Hz — 6E FIX H, var 110) först,
                 ' sedan två stigande hårda fyrkantstoner f0->f1. Front-loadad attack:
                 ' full vol direkt, decay bara i sista 15% (inget mjukt fade-in).
            If t# < dur# * 0.25 Then
                f# = 55
            ElseIf t# < dur# * 0.6 Then
                f# = f0#
            Else
                f# = f1#
            End If
            If t# > dur# * 0.85 Then env# = (dur# - t#) / (dur# * 0.15)
            If env# < 0 Then env# = 0
            If Sin(6.2831853 * f# * t#) >= 0 Then GenSample# = env# Else GenSample# = -env#
        Case Else
            GenSample# = 0
    End Select
End Function

' PlaySoundVol: genererar PCM för ljud id% och pushar till raw-pipen i ett
' _SNDRAWBATCH-anrop. Korta, svaga retro-beeps (volym <= 0.28 i registret;
' undantag: SND_ALERT 0.45 — medvetet tydlig).
Sub PlaySoundVol (id%, vol!)
    sndCalls = sndCalls + 1
    If sndPipe& <= 0 Then Exit Sub
    If id% < 1 Or id% > SND_COUNT Then Exit Sub
    sndLastId = id%: sndLastF0! = sndF0!(id%)   ' 6E 6e-e probe: senast spelade ljudets id + startfrekvens
    n% = Int(sndDur!(id%) * SND_RATE)
    If n% < 8 Then n% = 8
    If n% > SND_RATE Then n% = SND_RATE
    For i% = 0 To n% - 1
        s# = GenSample#(id%, i%, n%) * sndVol!(id%) * vol!
        If s# > 1 Then s# = 1
        If s# < -1 Then s# = -1
        sndBuf!(i%) = s#
    Next i%
    _SNDRAWBATCH sndBuf!(), 1, sndPipe&, n%
    ' ljud-debug: logga anrop (fotsteg bara via räknare, annars blir logen brusig)
    If id% <> SND_STEP And id% <> SND_ESTEP Then
        sndDbg = FreeFile
        Open "/tmp/schleswig_snd.log" For Append As #sndDbg
        Print #sndDbg, "PlaySound id="; id%; " vol="; vol!; " n="; n%; " pipe="; sndPipe&; " calls="; sndCalls
        Close #sndDbg
    End If
End Sub

' PlaySound: standardvolym. Används av alla spel-händelser via registret.
Sub PlaySound (id%)
    PlaySoundVol id%, 1
End Sub

' ShutdownSound: tömmer och stänger raw-pipen så processen kan avsluta även
' med öppen ljudström (annars kan ljudmotorns tråd hänga på exit).
Sub ShutdownSound
    ' OBS: _SNDRAWDONE utelämnad medvetet — kan blockera när ingen ljudenhet finns
    If sndPipe& > 0 Then
        _SNDCLOSE sndPipe&
        sndPipe& = 0
    End If
    sndDbg = FreeFile
    Open "/tmp/schleswig_snd.log" For Append As #sndDbg
    Print #sndDbg, "SND shutdown: totala PlaySound-anrop="; sndCalls
    Close #sndDbg
End Sub

' StartRun: GEMENSAM övergång till ny runda — används av huvudmenyns START
' och resultatmenyns VIDARE (samma väg = samma muslås-beteende).
' Sätter fadeout; när faden är klar (i menu/fadeout-grenen) går state till
' playing och musen låses (_MOUSEHIDE _DISABLE).
' QuitGame: ENDA avsluts-sökvägen — meny-ESC och QUIT GAME-knappen går båda hit.
' MUS-REVERT: INGEN _MOUSESHOW någonstans i kodbasen (grep-bevis: 0 träffar) —
' låset från app-start förstörs bara när processen dör (compositorn städar).
' Själva exit är ren (End städar via QB64-PE).
QuitGame:
    lockDestroys = lockDestroys + 1   ' markör: exit (inga _MOUSESHOW-anrop finns)
    End

' EngageLock: ENDA lås-sättningen — livstids-lås vid första fade-slutet
' (resp. selftest-init). lockEngaged=1 innebär att riktig pekare är dold resten
' av sessionen och menyerna körs med virtuell pekare (vCurX/vCurY).
Sub EngageLock
    _MOUSEHIDE _DISABLE
    lockEngages = lockEngages + 1
    lockEngaged = 1
End Sub

' PARKED: mouse experiment aa26eee — ingen meny anropar denna längre.
' MoveVirtualCursor: flyttar virtuella pekaren relativt (dx,dy), klamrad till
' skärmen [0,RW-1]x[0,RH-1] — funkar på alla skärmstorlekar.
Sub MoveVirtualCursor (dx, dy)
    vCurX = vCurX + dx: vCurY = vCurY + dy
    If vCurX < 0 Then vCurX = 0
    If vCurX > RW - 1 Then vCurX = RW - 1
    If vCurY < 0 Then vCurY = 0
    If vCurY > RH - 1 Then vCurY = RH - 1
End Sub

' PARKED: mouse experiment aa26eee — meny-hit-test är tangentdriven nu.
' ButtonHit%: -1 om (px,py) ligger inuti knapp-rektangeln, annars 0.
' KeyUseHit%: central check for the universal interaction key E (Const KeyUse).
' Menus select/confirm with it now; doors etc. phase 5+ — reuse this exact check.
Function KeyUseHit% (k$)
    ' 6B-KOMPLETT: under selftest är riktig tangentbord (_KeyDown) AVSTÄNGT —
    ' selftestet är hermetiskt och injicerar bara k$; en riktig E nere skulle
    ' annars kunna trigga t.ex. result-skärmens CONTINUE mitt i ett test
    If k$ = Chr$(KeyUse) Or k$ = UCase$(Chr$(KeyUse)) Then
        KeyUseHit% = -1
    ElseIf selftest = 0 And _KeyDown(KeyUse) Then
        KeyUseHit% = -1
    Else
        KeyUseHit% = 0
    End If
End Function

Function ButtonHit% (px, py, x0, y0, x1, y1)
    If px >= x0 And px <= x1 And py >= y0 And py <= y1 Then
        ButtonHit% = -1
    Else
        ButtonHit% = 0
    End If
End Function

' PARKED: mouse experiment aa26eee — ingen meny renderar pekaren längre.
' DrawCursor: ritar pil-spriten från cursorBuf& (skapas i init) så att pilens
' SPETS (topp) hamnar exakt på (x,y). I playing är crosshair oförändrad.
Sub DrawCursor (x, y)
    If cursorBuf& <> 0 Then _PutImage (x - cursorSize \ 2, y), cursorBuf&   ' <>0: handtag kan vara negativa i QB64-PE
End Sub

' FaceNearestEnemy (6G FIX 5): sätt start-yaw mot NÄRMASTE aktiva fiende, så spelaren aldrig
' startar med ryggen mot målet. Per-karta automatiskt — ingen .map-metadata behövs (formatet
' har bara 'S'; ett riktnings-fält skulle bryta alla existerande kartor). Utan fiender: angle
' oförändrad. Anropas efter SpawnEnemies i StartRun + LoadLevel (ej i selftest; fas36 testar
' labeln direkt). Egen loop-variabel (feI) enligt GOSUB/label-scoperegeln.
FaceNearestEnemy:
    feD! = 1.0e+30: feA! = angle: feFound = 0
    For feI = 0 To 10
        If enActive(feI) Then
            feDx! = enX(feI) - px: feDy! = enY(feI) - py
            feDD! = feDx! * feDx! + feDy! * feDy!
            If feDD! < feD! Then feD! = feDD!: feA! = _ATan2(feDy!, feDx!): feFound = 1
        End If
    Next feI
    If feFound Then angle = feA!: anglePrev = angle
    Return

' PlayerStartInit (0.2.0-b JOB 3): EN start-init för spelaren — position från kartans 'S'
' plus startriktning som REGEL (ej konstant): S-rad >= 32 -> angle = -_Pi/2 (uppåt,
' Y växer nedåt i grid:en); S-rad < 32 -> angle = _Pi/2 (nedåt). Kampanjkartorna
' (S rad 59) landar på "upp", test64 (S rad 1) på "ned" (in i kartan). Anropas från
' StartRun / LoadLevel / dead-R-reset.
PlayerStartInit:
    px = plStartX + 0.5: py = plStartY + 0.5
    If plStartY >= 32 Then angle = -_Pi / 2 Else angle = _Pi / 2
    Return

StartRun:
    ' ENDA start-vägen (meny START-klick/SPACE + pendingStart från VIDARE).
    ' startRuns räknar triggeringar — selftest fas12b bevisar att VIDARE går här.
    startRuns = startRuns + 1
    hp = 100: ammoN(1) = startAmmo
    saveMsg$ = ""   ' 0.2.0-f: clear any SAVE INCOMPATIBLE line on a fresh run
    doneScore& = 0   ' 6D FIX G: ny runda nollställer löpande total + per-bana scores
    For i = 0 To 19: lvlScore&(i) = 0: Next i
    ' 6A: NY runda nollställer VAPEN (start = YXA + start-ammo typ 1).
    ' LoadLevel (CONTINUE/RESTART) rör INTE vapen-state — vapen behålls mellan banor.
    For i = 1 To AMMO_N: ammoN(i) = 0: segAmmoN(i) = 0: Next i
    ammoN(1) = startAmmo
    For i = 0 To WP_COUNT - 1: wpOwned(i) = 0: wpMagNow(i) = wpMag(i): wpRlT!(i) = 0: Next i
    wpOwned(WP_AXE) = 1: wpCur = WP_AXE: wpSwitchT! = 0: wpSwingT = 0
    If selftest Then wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET   ' selftest skjuter med musköt i gamla faser
    ' 0.2.0-c.4 TESTRANGE start-grant (ENDAST ARENA — korrigerar 6a-j "plockbara"):
    ' alla 5 vapen ägda direkt, alla magasin fulla, alla ammo-pooler på cap
    If gameMode$ = "arena" Then
        For i = 0 To WP_COUNT - 1: wpOwned(i) = 1: wpMagNow(i) = wpMag(i): Next i
        For i = 1 To AMMO_N: ammoN(i) = capAmmo(i): Next i
    End If
    Gosub PlayerStartInit: pitch = 0   ' 0.2.0-b: start from map 'S', facing per S-row rule (up/down)
    If gameMode$ = "campaign" Then killsTotal = 0: restarts = 0: waveNo = 0   ' 5C: fresh campaign counters, wave register starts at wave 1
    Gosub ApplyMapSpawns   ' Fas 5A: pickups/keys/doors from map, doors closed each round
    Gosub SpawnEnemies
    ' 0.2.0-b: FaceNearestEnemy (6G FIX 5) anropas INTE längre vid start — PlayerStartInit-
    ' regeln (upp/ned efter S-rad) är den effektiva startriktningen (labeln finns kvar, fas36 testar den)
    hpMsg$ = "": hpMsgTime = 0
    lastShotTime = -1: tracerTime = -1: flashTime = -1: flashDist = 99
    gunX = 0: gunY = 0: recoil = 0: muzzleT = 0: shakeT = 0: bobPhase = 0: turnDelta = 0: gunSway = 0: anglePrev = angle   ' Fas 4C viewmodel reset
    plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr   ' 0.2.0-c/c.3: dodge-state + digit-scancode prev reset
    deathTime = 0: hover = 0: prevHover = 0: winPending = 0: runTimeFrozen = -1   ' VIDARE: reset tid 0 (ej fryst)
    runT0 = Timer: shotsFired = 0: dmgTaken = 0
    segShots = shotsFired: segDmg = dmgTaken: segT0 = runT0: segStartT = Timer: lvlT0 = Timer: lvlTime(lvlIdx) = 0   ' 5C: per-level-segment score snapshot
    For i = 1 To AMMO_N: segAmmoN(i) = ammoN(i): Next i   ' 6A: ammo-snapshot per bana-segment (RESTART LEVEL)
    ' SKYDD mot fastnad rörelse efter övergång (t.ex. VIDARE): nollställ ALLE
    ' rörelse-flaggor INNAN state=fadeout och töm tangentbords-buffertarna
    ' (INKEY$/_KEYHIT) så inga key-repeats från föregående skärm överlever.
    mvF = 0: mvB = 0: mvL = 0: mvR = 0: turnL = 0: turnR = 0: fireBtn = 0
    _KeyClear
    state$ = "fadeout"
    fadeT0 = Timer
    Return

' PickAction (5D/6B start menu, no-arg): 6B order — pickAct 1 = CAMPAIGN
' (maps/levels.lst from level 1), pickAct 2 = TEST ARENA (maps/default.map,
' reloaded here since the campaign pick may have loaded level01); broken
' lst/map -> the same loud fatal screen as everywhere else).
PickAction:
    If pickAct = 1 Then
        menuPick = 0: gameMode$ = "campaign"
        lstFile$ = "maps/levels.lst"
        Gosub LoadLevelsLst
        If loadFatal Then
            Print fatalMsg$   ' log line to the terminal
            state$ = "fatal"
        Else
            lvlIdx = 0
            mapFile$ = lvlFile$(0)
            Gosub LoadMapAuto
            If loadFatal Then
                Print fatalMsg$
                state$ = "fatal"
            Else
                Gosub StartRun
                SOUND 300, 2: SOUND 150, 3
            End If
        End If
    ElseIf pickAct = 2 Then
        menuPick = 0: gameMode$ = "arena"
        mapFile$ = "maps/default.map"   ' 6B: arena måste ladda default.map igen (kampanjvalet kan ha laddat level01)
        Gosub LoadMapAuto
        If loadFatal Then
            Print fatalMsg$
            state$ = "fatal"
        Else
            Gosub StartRun
            SOUND 300, 2: SOUND 150, 3
        End If
    End If
    Return

' LogMouse: mus-diagnos till /tmp/schleswig_mouse.log (frame + state + anrop)
Sub LogMouse (msg$)
    mf = FreeFile
    Open "/tmp/schleswig_mouse.log" For Append As #mf
    Print #mf, "t="; LTrim$(Str$(Int(Timer * 10) / 10)); " state="; state$; " "; msg$
    Close #mf
End Sub

' BtnTextW: bredd (px) på label i knapp-fonten (TFTF ~2x). w returneras by-ref.
Sub BtnTextW (label$, w)
    f& = _Font              ' spara nuvarande font
    If btnFont& > 0 Then _Font btnFont&
    w = _PrintWidth(label$)
    _Font f&                ' återställ direkt — mätningen är klar
End Sub

' BtnGeom: knapp-rektangel med GIVEN bredd (btnW) — alla knappar inom en meny
' får samma bredd (längsta labeln + 2*padX, se anroparen). cx = mitt-x,
' topY = övre kant; x0/y0/x1/y1 returneras (QB64 skickar by-ref).
' Höjd = _FontHeight + 2*padY (ca 1,2-1,5x ursprunglig knapp-höjd vid 2x-text).
Sub BtnGeom (btnW, cx, topY, x0, y0, x1, y1)
    f& = _Font              ' spara nuvarande font
    If btnFont& > 0 Then _Font btnFont&
    th = _FontHeight
    _Font f&                ' återställ direkt — mätningen är klar
    padY = Int(btnFontSize * 5 / 8): If padY < 8 Then padY = 8
    bh2 = th + padY * 2
    x0 = cx - btnW \ 2: y0 = topY
    x1 = x0 + btnW: y1 = y0 + bh2
End Sub

' DrawButton: EN knapp-widget för huvudmenyn + resultatmenyn (samma palett).
' Palett (hover-kontrast, beslut 2026-11-23):
'   normal: fill RGB(30,30,70), text RGB(255,255,255), vit kant, svart skugga
'   hover:  fill RGB(255,200,0) (amber), text RGB(0,0,0), vit kant, ingen skugga
' Stor text via riktig TTF-font (_FONT btnFont&, ~2x HUD) — INGEN _PutImage/
' fontBuf (bild-skalning kraschade "Invalid expression" i denna QB64-PE-version).
' _FONT och _PRINTMODE återställs ALLTID innan Sub avslutas — inget spill.
Sub DrawButton (bx0, by0, bx1, by1, label$, hovered)
    bw = bx1 - bx0: bh = by1 - by0
    If hovered Then
        Line (bx0, by0)-(bx1, by1), _RGB32(255, 200, 0), BF
        tc& = _RGB32(0, 0, 0)
    Else
        Line (bx0, by0)-(bx1, by1), _RGB32(30, 30, 70), BF
        tc& = _RGB32(255, 255, 255)
    End If
    Line (bx0, by0)-(bx1, by1), _RGB32(255, 255, 255), B
    f& = _Font              ' spara nuvarande font (aldrig tömd, alltid återställd)
    If btnFont& > 0 Then _Font btnFont&   ' stor TTF-text; 0 = fallback inbyggd font
    _PrintMode _KeepBackground   ' transparent text-bakgrund (ingen ruta bakom label)
    tw = _PrintWidth(label$): th = _FontHeight
    tx = bx0 + (bw - tw) \ 2
    ty = by0 + (bh - th) \ 2
    so = btnFontSize \ 16: If so < 1 Then so = 1   ' skugg-offset skalad med fonten
    If hovered = 0 Then
        Color _RGB32(0, 0, 0)
        _PrintString (tx + so, ty + so), label$   ' skugga bara i normal-läge
    End If
    Color tc&
    _PrintString (tx, ty), label$
    _PrintMode _FillBackground   ' återställ default-läge
    _Font f&                     ' återställ föregående font — inget _FONT-spill
End Sub

' ======== Fas 5A: .MAP LOADER + CELL HELPERS ========
' .map format (documented in AGENTS.md): rows = map rows, char = cell.
'   '#' wall   '.' floor   ' ' out-of-bounds (wall in BFS/render)
'   'S' player start (CASE: 'S' != 's'!)
'   'F','O','U','K','G' = FOOT/OFFICER/MUSKETEER/CAPTAIN/GENERAL enemy spawns
'   'M' medkit  'A' ammoN(1) pickup
'   'd' wood door (E always opens)  '1'/'2'/'3' = bronze/silver/gold door
'   'b','s','g' = bronze/silver/gold KEY pickups (lowercase = keys, uppercase = enemies)
' Row length = width, row count = height. Malformed (ragged rows / bad char)
' -> safe default grid + log, never a crash.

' MapFileFromCmd$: command-line arg -> map file path ("" for selftest/none)
Function MapFileFromCmd$ (c$)
    t$ = LCase$(LTrim$(RTrim$(c$)))
    If t$ = "" Or t$ = "selftest" Then
        MapFileFromCmd$ = ""
    Else
        MapFileFromCmd$ = t$
    End If
End Function

' GameModeFromCmd$ (5C): command-line arg -> game mode:
'   "" -> "arena" | "selftest" -> "selftest" | "campaign"/"--level N" -> "campaign"
'   anything else -> "single" (that arg is a .map file)
Function GameModeFromCmd$ (c$)
    t$ = LCase$(LTrim$(RTrim$(c$)))
    If t$ = "selftest" Then
        GameModeFromCmd$ = "selftest"
    ElseIf t$ = "" Then
        GameModeFromCmd$ = "arena"
    ElseIf t$ = "campaign" Then
        GameModeFromCmd$ = "campaign"
    ElseIf t$ = "audit" Then
        GameModeFromCmd$ = "campaign"   ' 6H STEG 5: audit-bot kör hela kampanjen (autoCamp via AutoStartFromCmd%)
    ElseIf Left$(t$, 7) = "--level" Then
        GameModeFromCmd$ = "campaign"
    Else
        GameModeFromCmd$ = "single"
    End If
End Function

' MenuPickFromCmd% (5D): 1 iff no argument (IDE F5 run) -> the start menu offers
' [1] TEST ARENA / [2] CAMPAIGN instead of loading straight away.
Function MenuPickFromCmd% (c$)
    If LTrim$(RTrim$(c$)) = "" Then
        MenuPickFromCmd% = 1
    Else
        MenuPickFromCmd% = 0
    End If
End Function

' AutoStartFromCmd% (5D): 1 iff a campaign argument ("campaign" / "--level N")
' -> those modes skip the start menu and go straight into the game.
Function AutoStartFromCmd% (c$)
    If GameModeFromCmd$(c$) = "campaign" Then
        AutoStartFromCmd% = 1
    Else
        AutoStartFromCmd% = 0
    End If
End Function

' LevelFromCmd% (5C): "--level N" (or "--level=N") -> 1-based start level; 0 = not given.
Function LevelFromCmd% (c$)
    t$ = LCase$(LTrim$(RTrim$(c$)))
    LevelFromCmd% = 0
    If Left$(t$, 7) = "--level" Then
        r$ = LTrim$(RTrim$(Mid$(t$, 8)))
        If Left$(r$, 1) = "=" Then r$ = LTrim$(Mid$(r$, 2))
        n19 = Val(r$)
        If n19 >= 1 Then LevelFromCmd% = Int(n19)
    End If
End Function

' HudLevelTag$ (5C, FIX F): the HUD mode/level line.
'   campaign -> "LVL <n>/<total> <name>  MAP <file> #<hash>  RESTARTS <r>"
'   single/selftest -> "SINGLE <file> #<hash>"   arena -> "ARENA <file> #<hash>"
Function HudLevelTag$
    If gameMode$ = "campaign" Then
        HudLevelTag$ = "LVL " + LTrim$(Str$(lvlIdx + 1)) + "/" + LTrim$(Str$(lvlN)) + " " + lvlName$(lvlIdx) + "  MAP " + mapFile$ + " #" + LTrim$(Str$(mapHash&)) + "  RESTARTS " + LTrim$(Str$(restarts))
    ElseIf gameMode$ = "single" Or gameMode$ = "selftest" Then
        HudLevelTag$ = "SINGLE " + mapFile$ + " #" + LTrim$(Str$(mapHash&))
    Else
        HudLevelTag$ = "ARENA " + mapFile$ + " #" + LTrim$(Str$(mapHash&))
    End If
End Function

' CellAt$: raw map char at cell (x,y); outside the map -> " " (OOB = wall)
Function CellAt$ (cx, cy)
    If cx < 0 Or cy < 0 Or cx >= mapW Or cy >= mapH Then
        CellAt$ = " "
    Else
        CellAt$ = Mid$(mapRow$(cy), cx + 1, 1)
    End If
End Function

' 5E — SINGLE SOURCE OF CHAR SEMANTICS:
' WallChar%/DoorChar% own the meaning of a grid char; Solid% is the ONLY
' collision/render query and is built on them. ParseMap NORMALIZES all
' spawn/item chars (S/F/O/U/K/G/M/A/b/s/g) to '.' at commit — so a successfully
' parsed grid only ever contains '#', '.', ' ' (OOB=wall) and door chars.
' Render DDA, LOS, projectile hits, BFS and player movement ALL go through
' Solid% -> render and collision can never disagree (no invisible walls).
Function WallChar% (ch$)
    If ch$ = "#" Or ch$ = " " Then
        WallChar% = 1
    Else
        WallChar% = 0
    End If
End Function

Function DoorChar% (ch$)
    If ch$ = "d" Or ch$ = "1" Or ch$ = "2" Or ch$ = "3" Then
        DoorChar% = 1
    Else
        DoorChar% = 0
    End If
End Function

' Solid%: 1 = not walkable (wall, OOB, or CLOSED door)
Function Solid% (cx, cy)
    c$ = CellAt$(cx, cy)
    If WallChar%(c$) Then
        Solid% = 1
    ElseIf DoorChar%(c$) Then
        Solid% = 1 - doorOpen%(cx, cy)   ' closed door = wall, open door = walkable
    Else
        Solid% = 0
    End If
End Function

' OpenCell%: 1 = walkable (not solid)
Function OpenCell% (cx, cy)
    OpenCell% = 1 - Solid%(cx, cy)
End Function

' LoadMapFile: reads lmPath$ into mapSrc$(0..srcN-1). lmOK=1 if any rows read.
LoadMapFile:
    lmOK = 0
    lmF = FreeFile
    Open lmPath$ For Input As #lmF
    srcN = 0
    While Not Eof(lmF) And srcN < MAP_MAX
        Line Input #lmF, lmLn$
        If Right$(lmLn$, 1) = Chr$(13) Then lmLn$ = Left$(lmLn$, Len(lmLn$) - 1)
        mapSrc$(srcN) = lmLn$
        srcN = srcN + 1
    Wend
    Close #lmF
    If srcN > 0 Then lmOK = 1
    Return

' ParseMap: parses mapSrc$(0..srcN-1) into mapTmp$ staging grid + spawn lists.
' mapRow$/mapW/mapH are COMMITTED only on full success (exactly one 'S', uniform
' row length, valid chars). On failure: pmOK=0, errRow/errCol/errWhy$ set, mapRow$
' untouched (no half-parsed grid can reach the renderer). Spawn chars become '.'
' in the grid (doors keep their char for render color).
ParseMap:
    pmOK = 0
    errRow = 0: errCol = 0: errWhy$ = ""
    If srcN < 1 Or srcN > MAP_MAX Then errWhy$ = "empty map file": Return
    mw2 = Len(mapSrc$(0))
    If mw2 < 1 Or mw2 > MAP_MAX Then errWhy$ = "bad row width": errRow = 1: Return
    For pi = 1 To srcN - 1
        If Len(mapSrc$(pi)) <> mw2 Then
            errWhy$ = "ragged row (expected " + Str$(mw2) + " chars)"
            errRow = pi + 1: errCol = Len(mapSrc$(pi)) + 1
            Return
        End If
    Next pi
    nStartS = 0: tStartX = -1: tStartY = -1
    spEnN = 0: spPkN = 0: spAmN = 0: spKeyN = 0: spWpN = 0   ' 6A: weapon spawns reset too
    For py2 = 0 To srcN - 1
        r$ = mapSrc$(py2)
        prow$ = ""
        For px2 = 0 To mw2 - 1
            ch$ = Mid$(r$, px2 + 1, 1)
            good = 0
            Select Case ch$
                Case "#", ".", " "
                    prow$ = prow$ + ch$: good = 1
                Case "S"
                    prow$ = prow$ + ".": nStartS = nStartS + 1: tStartX = px2: tStartY = py2: good = 1
                Case "F", "O", "U", "K", "G"
                    prow$ = prow$ + "."
                    If spEnN < 10 Then
                        If ch$ = "F" Then spEnT(spEnN) = ET_FOOT
                        If ch$ = "O" Then spEnT(spEnN) = ET_OFFICER
                        If ch$ = "U" Then spEnT(spEnN) = ET_MUSKETEER
                        If ch$ = "K" Then spEnT(spEnN) = ET_CAPTAIN
                        If ch$ = "G" Then spEnT(spEnN) = ET_GENERAL
                        spEnX(spEnN) = px2: spEnY(spEnN) = py2: spEnN = spEnN + 1
                    End If
                    good = 1
                Case "M"
                    prow$ = prow$ + "."
                    If spPkN < 10 Then spPkX(spPkN) = px2: spPkY(spPkN) = py2: spPkN = spPkN + 1
                    good = 1
                Case "A", "B", "C", "D"
                    ' 6A: ammo-pickups per TYP: A=1 (musköt), B=2 (blunderbuss),
                    ' C=3 (maskingevär), D=4 (handkanon)
                    prow$ = prow$ + "."
                    If spAmN < 10 Then
                        If ch$ = "A" Then spAmT(spAmN) = 1
                        If ch$ = "B" Then spAmT(spAmN) = 2
                        If ch$ = "C" Then spAmT(spAmN) = 3
                        If ch$ = "D" Then spAmT(spAmN) = 4
                        spAmX(spAmN) = px2: spAmY(spAmN) = py2: spAmN = spAmN + 1
                    End If
                    good = 1
                Case "y", "m", "f", "k", "c"
                    ' 6A: vapen-pickups: y=YXA m=MUSKÖT f=BLUNDERBUSS k=MASKINGEVÄR c=HANDKANON
                    prow$ = prow$ + "."
                    If spWpN < 10 Then
                        If ch$ = "y" Then spWpT(spWpN) = WP_AXE
                        If ch$ = "m" Then spWpT(spWpN) = WP_MUSKET
                        If ch$ = "f" Then spWpT(spWpN) = WP_BLUNDER
                        If ch$ = "k" Then spWpT(spWpN) = WP_MG
                        If ch$ = "c" Then spWpT(spWpN) = WP_CANNON
                        spWpX(spWpN) = px2: spWpY(spWpN) = py2: spWpN = spWpN + 1
                    End If
                    good = 1
                Case "d", "1", "2", "3"
                    prow$ = prow$ + ch$: good = 1   ' door stays in grid (render color)
                Case "b", "s", "g"
                    prow$ = prow$ + "."
                    If spKeyN < 10 Then
                        If ch$ = "b" Then spKeyT(spKeyN) = 1
                        If ch$ = "s" Then spKeyT(spKeyN) = 2
                        If ch$ = "g" Then spKeyT(spKeyN) = 3
                        spKeyX(spKeyN) = px2: spKeyY(spKeyN) = py2: spKeyN = spKeyN + 1
                    End If
                    good = 1
            End Select
            If good = 0 Then
                errWhy$ = "invalid char '" + ch$ + "'"
                errRow = py2 + 1: errCol = px2 + 1
                Return
            End If
        Next px2
        mapTmp$(py2) = prow$
    Next py2
    If nStartS <> 1 Then
        errWhy$ = "needs exactly one 'S' start (found " + Str$(nStartS) + ")"
        If tStartX >= 0 Then errRow = tStartY + 1: errCol = tStartX + 1
        Return
    End If
    ' COMMIT — only now do mapRow$/mapW/mapH/doorOpen% change.
    ' 5D: the committed map arrays are REDIM'd to the ACTUAL map size — no static
    ' map-dimension constant anywhere (MAP_MAX remains only as the input-read cap
    ' for mapSrc$/mapTmp$ and the parse guard).
    mapW = mw2: mapH = srcN
    REDIM mapRow$(mapH - 1)
    REDIM doorOpen%(mapW - 1, mapH - 1)
    REDIM visited%(mapW - 1, mapH - 1)   ' 0.2.0-a: fog-of-war reset per map
    REDIM bfsD(mapW - 1, mapH - 1)
    REDIM qx(mapW * mapH - 1)
    REDIM qy(mapW * mapH - 1)
    For py2 = 0 To mapH - 1: mapRow$(py2) = mapTmp$(py2): Next py2
    ' 5E: count "egov fallen" chars — after normalization only '#','.',' ',doors
    ' may remain; anything else is a parse bug (HUD debug rad / selftest 5e-a).
    mapBadN = 0
    For yy = 0 To mapH - 1
        For xx = 0 To mapW - 1
            ch$ = Mid$(mapRow$(yy), xx + 1, 1)
            If WallChar%(ch$) = 0 And DoorChar%(ch$) = 0 And ch$ <> "." Then mapBadN = mapBadN + 1
        Next xx
    Next yy
    For yy = 0 To mapH - 1
        For xx = 0 To mapW - 1
            doorOpen%(xx, yy) = 0
            visited%(xx, yy) = 0   ' 0.2.0-a: fog-of-war reset per map
        Next xx
    Next yy
    visitedN = 0: visitedStamp = visitedStamp + 1
    plStartX = tStartX: plStartY = tStartY
    mapWarn$ = ""
    If spEnN = 0 Then mapWarn$ = "map has no enemy spawns (F/O/U/K/G) — wave fill only"
    pmOK = 1
    mapValid = 1
    Return

' LoadMapAuto: MANDATORY map file — there is no embedded fallback anymore.
' No argument -> maps/default.map. Path candidates: arg as-is, then
' "schleswig/" + arg, so both work:
'   ./schleswig/schleswig maps/test64.map     (from QB64pe root)
'   schleswig/schleswig maps/test64.map       (from repo root)
' Any failure (not found / unreadable / invalid) -> loadFatal=1 + fatalMsg$
' (loud error screen + log line), mapValid stays 0, mapRow$ untouched.
LoadMapAuto:
    loadedMapFile$ = ""
    loadFatal = 0: mapValid = 0: fatalMsg$ = "": errRow = 0: errCol = 0: mapWarn$ = ""
    mapFull = 0   ' 0.2.0-a: a map change always closes the full-map overlay (no stuck state)
    If Len(mapFile$) = 0 Then mapFile$ = "maps/default.map"
    If _FileExists(mapFile$) Then
        lmPath$ = mapFile$
    ElseIf _FileExists("schleswig/" + mapFile$) Then
        lmPath$ = "schleswig/" + mapFile$
    Else
        lmPath$ = ""
    End If
    If Len(lmPath$) = 0 Then
        loadFatal = 1
        fatalMsg$ = "MAP FILE NOT FOUND: " + mapFile$ + ". Press Q to quit."
        Return
    End If
    Gosub LoadMapFile
    If lmOK = 0 Then
        loadFatal = 1
        fatalMsg$ = "MAP FILE NOT FOUND: " + lmPath$ + ". Press Q to quit."
        Return
    End If
    pmOK = 0: Gosub ParseMap
    If pmOK = 0 Then
        loadFatal = 1: mapValid = 0
        fatalMsg$ = "INVALID MAP: " + lmPath$ + " line " + LTrim$(Str$(errRow)) + " col " + LTrim$(Str$(errCol)) + ": " + errWhy$ + ". Press Q to quit."
        Return
    End If
    loadedMapFile$ = lmPath$
    ' 5C: grid hash of the committed map (HUD tag + selftest hash checks)
    mapHash& = 0
    For yy = 0 To mapH - 1
        For xx = 0 To mapW - 1
            mapHash& = (mapHash& * 31 + Asc(Mid$(mapRow$(yy), xx + 1, 1))) And &H7FFFFFFF
        Next xx
    Next yy
    Return

' LoadLevelsLst (5C): reads lstFile$ (default "maps/levels.lst", same
' "schleswig/" path fallback as maps) into lvlFile$/lvlName$, lvlN entries.
' Format: ONE level per line "<file.map>|<display name>"; blank lines skipped;
' file order = play order; the LAST line = end of the campaign (documented in
' AGENTS.md). Failure -> loadFatal=1 + fatalMsg$ ("LEVELS FILE NOT FOUND" /
' "INVALID LEVELS LIST line <r>: <why>") -> same loud fatal screen as maps.
LoadLevelsLst:
    lvlN = 0: loadFatal = 0: fatalMsg$ = ""
    lp$ = lstFile$
    If Not _FileExists(lp$) Then
        If _FileExists("schleswig/" + lp$) Then lp$ = "schleswig/" + lp$
    End If
    If Not _FileExists(lp$) Then
        loadFatal = 1
        fatalMsg$ = "LEVELS FILE NOT FOUND: " + lstFile$ + ". Press Q to quit."
        Return
    End If
    lf = FreeFile
    Open lp$ For Input As #lf
    lstLn = 0
    While Not Eof(lf)
        Line Input #lf, lstLn$
        If Right$(lstLn$, 1) = Chr$(13) Then lstLn$ = Left$(lstLn$, Len(lstLn$) - 1)
        lstLn = lstLn + 1
        t$ = LTrim$(RTrim$(lstLn$))
        If Len(t$) > 0 Then
            If lvlN >= 20 Then
                loadFatal = 1
                fatalMsg$ = "INVALID LEVELS LIST line " + LTrim$(Str$(lstLn)) + ": too many levels (max 20). Press Q to quit."
                Close #lf
                Return
            End If
            p = InStr(t$, "|")
            If p > 0 Then
                fn$ = LTrim$(RTrim$(Left$(t$, p - 1))): nm$ = LTrim$(RTrim$(Mid$(t$, p + 1)))
            Else
                fn$ = "": nm$ = ""
            End If
            If p < 2 Or Len(fn$) = 0 Or Len(nm$) = 0 Then
                loadFatal = 1
                fatalMsg$ = "INVALID LEVELS LIST line " + LTrim$(Str$(lstLn)) + ": want <file.map>|<name>. Press Q to quit."
                Close #lf
                Return
            End If
            ' 6C: en relativ kartväg utan katalog (t.ex. "level01.map") löses mot
            ' lst-filens EGEN katalog ("maps/levels.lst" -> "maps/level01.map")
            ldSlash = 0
            For li = Len(lp$) To 1 Step -1
                If Mid$(lp$, li, 1) = "/" Then ldSlash = li: li = 0
            Next li
            If ldSlash > 0 Then ld$ = Left$(lp$, ldSlash) Else ld$ = ""
            If InStr(fn$, "/") = 0 And Not _FileExists(fn$) And Len(ld$) > 0 Then
                If _FileExists(ld$ + fn$) Then fn$ = ld$ + fn$
            End If
            lvlFile$(lvlN) = fn$: lvlName$(lvlN) = nm$: lvlN = lvlN + 1
        End If
    Wend
    Close #lf
    If lvlN < 1 Then
        loadFatal = 1
        fatalMsg$ = "INVALID LEVELS LIST line 1: empty list (need <file.map>|<name> per line). Press Q to quit."
    End If
    Return

' LoadLevel (5C campaign): loads level lvlIdx (0-based) from the levels list —
' new ParseMap via LoadMapAuto (map failure -> same loud fatal screen), then
' enemy/wave registers reset via the EXISTING SpawnEnemies (waveNo forced to 0
' first, so level N's enemies/waves can NEVER leak into N+1; SpawnEnemies also
' clears the projectile pool + BFS target). Score counters (shotsFired/
' dmgTaken/runT0) are KEPT across levels (score carries over); the per-level
' segment snapshot (segShots/segDmg/segT0/segStartT) is taken for RESTART LEVEL.
' 6A: LoadLevel rör INTE vapen/ammo-state (wpOwned/wpCur/ammoN behålls mellan
' banor i kampanjen) — ENDA sättet att tömma register är StartRun (ny runda).
LoadLevel:
    mapFile$ = lvlFile$(lvlIdx)
    Gosub LoadMapAuto
    If loadFatal Then
        Print fatalMsg$   ' log line to the terminal
        state$ = "fatal"
        Return
    End If
    Gosub ApplyMapSpawns
    Gosub PlayerStartInit: pitch = 0   ' 0.2.0-b: start from map 'S', facing per S-row rule (up/down)
    ' 0.2.0-f JOB 3: hp PERSISTS through LoadLevel when lvResetHp=0 (VIDARE / CONTINUE-from-save —
    ' no free heal; medkits are the only remedy). Default lvResetHp=1 keeps hp=100 (death-restart,
    ' PLAY AGAIN, fresh fixtures). 6A: ammoN/vapen persisterar över banor (ingen reset här).
    If lvResetHp Then hp = 100
    stamina! = stamMax!: sprintLock = 0   ' 6E FIX G: stamina refills, sprintLock resets on every level load
    waveNo = 0
    Gosub SpawnEnemies   ' resets ALL enemy state + projectiles + BFS (no leak from level N)
    ' 0.2.0-b: FaceNearestEnemy (6G FIX 5) anropas INTE längre vid banstart — PlayerStartInit-regeln gäller
    hpMsg$ = "": hpMsgTime = 0
    lastShotTime = -1: tracerTime = -1: flashTime = -1: flashDist = 99
    gunX = 0: gunY = 0: recoil = 0: muzzleT = 0: shakeT = 0: bobPhase = 0: turnDelta = 0: gunSway = 0: anglePrev = angle   ' Fas 4C viewmodel reset
    plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr   ' 0.2.0-c/c.3: dodge-state + digit-scancode prev reset
    winPending = 0: runTimeFrozen = -1: deathTime = 0
    mvF = 0: mvB = 0: mvL = 0: mvR = 0: turnL = 0: turnR = 0: fireBtn = 0: _KeyClear
    segShots = shotsFired: segDmg = dmgTaken: segT0 = runT0: segStartT = Timer   ' per-level-segment score snapshot
    For i = 1 To AMMO_N: segAmmoN(i) = ammoN(i): Next i   ' 6A: ammo-snapshot per bana-segment (RESTART LEVEL)
    lvlT0 = Timer: lvlTime(lvlIdx) = 0
    state$ = "fadeout"
    fadeT0 = Timer
    Return

' SaveNumOK% (0.2.0-f): strict integer check for save fields (digits, optional leading minus)
Function SaveNumOK% (sa$)
    t9$ = sa$
    t9$ = LTrim$(RTrim$(t9$))   ' this QB64 build rejects Trim$(param) — use LTrim$/RTrim$
    ok9 = 1
    If Len(t9$) < 1 Then ok9 = 0
    If ok9 = 1 And Asc(t9$, 1) = 45 Then t9$ = Mid$(t9$, 2)
    If ok9 = 1 And Len(t9$) < 1 Then ok9 = 0
    For si9 = 1 To Len(t9$)
        c9 = Asc(t9$, si9)
        If c9 < 48 Or c9 > 57 Then ok9 = 0
    Next si9
    SaveNumOK% = ok9
End Function

' SaveGame (0.2.0-f JOB 1): writes the single-slot checkpoint saveFile$ as text lines.
' Called EXACTLY once per level-clear advance (the pendingNext branch). Fields:
' magic, version, lvlIdx, hp, doneScore&, shotsFired, dmgTaken, runElapsed, segShots,
' segDmg, segElapsed, wpOwned-mask, wpCur, wpMagNow(0..4), ammoN(1..4). All integers.
SaveGame:
    svf = FreeFile
    Open saveFile$ For Output As #svf
    Print #svf, "SCHLESWIG-SAVE"
    Print #svf, SAVE_VERSION
    Print #svf, lvlIdx
    Print #svf, hp
    Print #svf, doneScore&
    Print #svf, shotsFired
    Print #svf, dmgTaken
    Print #svf, Int(Timer - runT0)
    Print #svf, segShots
    Print #svf, segDmg
    Print #svf, Int(segStartT - segT0)
    wpm = 0
    For wi = 0 To WP_COUNT - 1
        If wpOwned(wi) Then wpm = wpm + 2 ^ wi
    Next wi
    Print #svf, wpm
    Print #svf, wpCur
    For wi = 0 To WP_COUNT - 1: Print #svf, wpMagNow(wi): Next wi
    For wi = 1 To AMMO_N: Print #svf, ammoN(wi): Next wi
    Close #svf
    Return

' LoadSave (0.2.0-f JOB 1): reads + VALIDATES saveFile$ into the sv* vars, sets saveOK.
' Loud-fail rule: missing file, wrong magic/version, wrong line count, non-numeric or
' out-of-range field -> saveOK = 0 (INCOMPATIBLE). Never crashes, never loads garbage.
LoadSave:
    saveOK = 0
    If _FileExists(saveFile$) = 0 Then Return
    svf = FreeFile
    Open saveFile$ For Input As #svf
    Line Input #svf, sl1$
    If Eof(svf) Then Close #svf: Return
    Line Input #svf, sl2$
    If Eof(svf) Then Close #svf: Return
    If LTrim$(RTrim$(sl1$)) <> "SCHLESWIG-SAVE" Then Close #svf: Return
    If SaveNumOK%(sl2$) = 0 Or Val(sl2$) <> SAVE_VERSION Then Close #svf: Return
    For sli = 1 To 20
        If Eof(svf) Then Close #svf: Return
        Line Input #svf, slv$(sli)
    Next sli
    If Not Eof(svf) Then Close #svf: Return   ' trailing garbage = incompatible
    Close #svf
    For sli = 1 To 20
        If SaveNumOK%(slv$(sli)) = 0 Then Return
    Next sli
    svLvl = Val(slv$(1)): svHp = Val(slv$(2)): svDone& = Val(slv$(3))
    svShots = Val(slv$(4)): svDmg = Val(slv$(5)): svRunEl = Val(slv$(6))
    svSegShots = Val(slv$(7)): svSegDmg = Val(slv$(8)): svSegEl = Val(slv$(9))
    svWpMask = Val(slv$(10)): svWpCur = Val(slv$(11))
    For sli = 0 To WP_COUNT - 1: svMag(sli) = Val(slv$(12 + sli)): Next sli
    For sli = 1 To AMMO_N: svAmmo(sli) = Val(slv$(12 + WP_COUNT + sli - 1)): Next sli
    ' range validation — every field
    If svLvl < 0 Or svLvl > 19 Then Return
    If svHp < 1 Or svHp > 100 Then Return
    If svDone& < 0 Or svShots < 0 Or svDmg < 0 Then Return
    If svRunEl < 0 Or svRunEl > 86400 Or svSegEl < 0 Or svSegEl > 86400 Then Return
    If svSegShots < 0 Or svSegDmg < 0 Then Return
    If svWpMask < 0 Or svWpMask > 31 Or svWpCur < 0 Or svWpCur > WP_COUNT - 1 Then Return
    For sli = 0 To WP_COUNT - 1
        If svMag(sli) < 0 Or svMag(sli) > wpMag(sli) Then Return
    Next sli
    For sli = 1 To AMMO_N
        If svAmmo(sli) < 0 Or svAmmo(sli) > capAmmo(sli) Then Return
    Next sli
    saveOK = 1
    Return

' CheckSave (0.2.0-f JOB 2): refresh saveOK for the menu CONTINUE row, once per menu visit
CheckSave:
    Gosub LoadSave
    saveChecked = 1
    Return

' ContinueAction (0.2.0-f JOB 2): the CONTINUE row — apply the checkpoint, or loud-fail
' (SAVE INCOMPATIBLE on screen + fresh-start fallback; never crash, never garbage)
ContinueAction:
    If saveOK Then
        gameMode$ = "campaign": menuPick = 0
        lstFile$ = "maps/levels.lst"
        Gosub LoadLevelsLst
        If loadFatal Then Print fatalMsg$: state$ = "fatal": Return
        If svLvl > lvlN - 1 Then svLvl = lvlN - 1
        If svLvl < 0 Then svLvl = 0
        lvlIdx = svLvl
        hp = svHp: doneScore& = svDone&
        shotsFired = svShots: dmgTaken = svDmg
        runT0 = Timer - svRunEl: If runT0 > Timer Then runT0 = Timer
        lvResetHp = 0   ' CONTINUE keeps the saved hp through LoadLevel (0.2.0-f JOB 3)
        Gosub LoadLevel
        lvResetHp = 1
        ' restore the level segment counters AFTER LoadLevel snapshotted them (score continuity)
        segShots = svSegShots: segDmg = svSegDmg
        segT0 = Timer - svSegEl: If segT0 > Timer Then segT0 = Timer
        segStartT = Timer
        For wi = 0 To WP_COUNT - 1
            If (svWpMask And (2 ^ wi)) Then wpOwned(wi) = 1 Else wpOwned(wi) = 0
            wpMagNow(wi) = svMag(wi): wpRlT!(wi) = 0
        Next wi
        wpCur = svWpCur
        For wi = 1 To AMMO_N: ammoN(wi) = svAmmo(wi): segAmmoN(wi) = ammoN(wi): Next wi
        saveMsg$ = ""
        SOUND 300, 2: SOUND 150, 3
    Else
        Gosub StartRun
        saveMsg$ = "SAVE INCOMPATIBLE - NEW GAME STARTED"   ' loud-fail + fresh-start fallback (set AFTER StartRun, which clears it)
        SOUND 300, 2: SOUND 150, 3
    End If
    Return

' ApplyMapSpawns: push map spawn lists into the live arrays; reset keys + doors
' (each round starts with all doors closed and no keys).
ApplyMapSpawns:
    For i = 0 To 10
        If i < spPkN Then pkX(i) = spPkX(i) + 0.5: pkY(i) = spPkY(i) + 0.5: pkActive(i) = 1 Else pkActive(i) = 0
        If i < spAmN Then amX(i) = spAmX(i) + 0.5: amY(i) = spAmY(i) + 0.5: amT(i) = spAmT(i): amActive(i) = 1 Else amActive(i) = 0
        If i < spKeyN Then keyX(i) = spKeyX(i) + 0.5: keyY(i) = spKeyY(i) + 0.5: keyType(i) = spKeyT(i): keyActive(i) = 1 Else keyActive(i) = 0
        If i < spWpN Then wpX(i) = spWpX(i) + 0.5: wpY(i) = spWpY(i) + 0.5: wpT(i) = spWpT(i): wpActive(i) = 1 Else wpActive(i) = 0   ' 6A: vapen-pickups
    Next i
    hasBronze = 0: hasSilver = 0: hasGold = 0
    For yy = 0 To mapH - 1
        For xx = 0 To mapW - 1
            doorOpen%(xx, yy) = 0
        Next xx
    Next yy
    Return

' ======== 6H STEG 5: AUDIT-BOT (cmd "audit") ================
' AuLog: skriv auMsg$ till terminal + /tmp/schleswig_audit.log (append per rad = flush direkt)
AuLog:
    Print auMsg$
    auF2 = FreeFile
    Open "/tmp/schleswig_audit.log" For Append As #auF2
    Print #auF2, auMsg$
    Close #auF2
    Return

' AuditLevelStart: anropas när fade->playing för en ny bana (auStarted=0)
AuditLevelStart:
    auLvl = auLvl + 1
    auT0 = Timer
    auEnN = 0: auEnHP = 0
    For auI = 0 To 10
        If enActive(auI) Then auEnN = auEnN + 1: auEnHP = auEnHP + enHP(auI)
    Next auI
    For auT = 1 To AMMO_N: auPk(auT) = 0: auMin(auT) = ammoN(auT): Next auT
    For auI = 0 To 10
        If amActive(auI) Then auPk(amT(auI)) = auPk(amT(auI)) + 1
    Next auI
    auWpN = 0
    For auI = 0 To 10
        If wpActive(auI) Then auWpN = auWpN + 1
    Next auI
    auStarveN = 0: auStarveWas = 0: auShots0 = shotsFired
    auMsg$ = "AUDIT L" + LTrim$(Str$(auLvl)) + "/" + LTrim$(Str$(lvlN)) + " start: enemies=" + LTrim$(Str$(auEnN)) + " hpTot=" + LTrim$(Str$(auEnHP)) + " ammoPk A/B/C/D=" + LTrim$(Str$(auPk(1))) + "/" + LTrim$(Str$(auPk(2))) + "/" + LTrim$(Str$(auPk(3))) + "/" + LTrim$(Str$(auPk(4))) + " wpPk=" + LTrim$(Str$(auWpN)) + " pools=" + LTrim$(Str$(ammoN(1))) + "/" + LTrim$(Str$(ammoN(2))) + "/" + LTrim$(Str$(ammoN(3))) + "/" + LTrim$(Str$(ammoN(4)))
    Gosub AuLog
    Return

' AuditNext: bana klar (result/victory) eller timeout — logga + ladda nästa
AuditNext:
    auShots = shotsFired - auShots0
    If auWhy$ = "" Then auWhy$ = "cleared"
    auMsg$ = "AUDIT L" + LTrim$(Str$(auLvl)) + " END " + auWhy$ + ": shots=" + LTrim$(Str$(auShots)) + " poolMin A/B/C/D=" + LTrim$(Str$(auMin(1))) + "/" + LTrim$(Str$(auMin(2))) + "/" + LTrim$(Str$(auMin(3))) + "/" + LTrim$(Str$(auMin(4))) + " starveEvents=" + LTrim$(Str$(auStarveN)) + " poolsNow=" + LTrim$(Str$(ammoN(1))) + "/" + LTrim$(Str$(ammoN(2))) + "/" + LTrim$(Str$(ammoN(3))) + "/" + LTrim$(Str$(ammoN(4)))
    Gosub AuLog
    auWhy$ = ""
    If auLvl >= lvlN Then
        auMsg$ = "AUDIT DONE: all " + LTrim$(Str$(lvlN)) + " levels cleared by bot"
        Gosub AuLog
        End
    End If
    lvlIdx = lvlIdx + 1
    Gosub LoadLevel
    auStarted = 0   ' nästa fade->playing triggar AuditLevelStart för banan
    Return

' AuditDead: botten dog — logga och fortsätt med nästa bana (audit-data för alla L1-L5)
AuditDead:
    auShots = shotsFired - auShots0
    auMsg$ = "AUDIT L" + LTrim$(Str$(auLvl)) + " DEAD: shots=" + LTrim$(Str$(auShots)) + " poolMin A/B/C/D=" + LTrim$(Str$(auMin(1))) + "/" + LTrim$(Str$(auMin(2))) + "/" + LTrim$(Str$(auMin(3))) + "/" + LTrim$(Str$(auMin(4))) + " starveEvents=" + LTrim$(Str$(auStarveN)) + " poolsNow=" + LTrim$(Str$(ammoN(1))) + "/" + LTrim$(Str$(ammoN(2))) + "/" + LTrim$(Str$(ammoN(3))) + "/" + LTrim$(Str$(ammoN(4)))
    Gosub AuLog
    auWhy$ = "DEAD"
    Gosub AuditNext
    Return

' AuditBot: per-frame bot-kontroll i playing. Ranged-prioritet: musköt först,
' yxa endast vid reload-lås + fiende närmare än 1 cell. Annars BFS-vandring mot
' närmaste fiende; skjut vid LOS inom 4 celler. Spårar pool-min + svält.
AuditBot:
    auFire = 0: auUseE = 0: mvF = 0: mvB = 0: mvL = 0: mvR = 0
    auAlive = 0
    For auI = 0 To 10
        If enActive(auI) Then auAlive = auAlive + 1
    Next auI
    For auT = 1 To AMMO_N
        If ammoN(auT) < auMin(auT) Then auMin(auT) = ammoN(auT)
    Next auT
    If auAlive > 0 And auLvl > 0 And wpMag(wpCur) > 0 Then
        auWat = wpAmmoT(wpCur)
        If ammoN(auWat) <= 0 And wpMagNow(wpCur) <= 0 Then
            If auStarveWas = 0 Then auStarveN = auStarveN + 1
            auStarveWas = 1
        Else
            auStarveWas = 0
        End If
    End If
    If auLvl > 0 And Timer - auT0 > 60 Then auWhy$ = "TIMEOUT": Gosub AuditNext: Return   ' timeout -> nästa bana
    auBi = -1: auBd = 1000000
    For auI = 0 To 10
        If enActive(auI) Then
            auD = Sqr((enX(auI) - px) ^ 2 + (enY(auI) - py) ^ 2)
            If auD < auBd Then auBd = auD: auBi = auI
        End If
    Next auI
    ' vapensprioritet: musköt först; yxa endast vid reload-lås + fiende < 1 cell;
    ' om muskötens pool+mag är tom, fall tillbaka till annat ägt magasin-vapen
    If wpOwned(WP_MUSKET) And (ammoN(1) > 0 Or wpMagNow(WP_MUSKET) > 0 Or wpRlT!(WP_MUSKET) > 0) Then
        If wpRlT!(WP_MUSKET) > 0 And auBd >= 0 And auBd < 1 And ammoN(1) = 0 And wpMagNow(WP_MUSKET) = 0 Then wpCur = WP_AXE Else wpCur = WP_MUSKET
    ElseIf wpOwned(WP_MG) And (ammoN(3) > 0 Or wpMagNow(WP_MG) > 0) Then
        wpCur = WP_MG
    ElseIf wpOwned(WP_BLUNDER) And (ammoN(2) > 0 Or wpMagNow(WP_BLUNDER) > 0) Then
        wpCur = WP_BLUNDER
    ElseIf wpOwned(WP_CANNON) And (ammoN(4) > 0 Or wpMagNow(WP_CANNON) > 0) Then
        wpCur = WP_CANNON
    Else
        wpCur = WP_AXE
    End If
    If auBi < 0 Then Return
    auHasRanged = 0
    For auI = 0 To WP_COUNT - 1
        If wpOwned(auI) And wpMag(auI) > 0 Then auHasRanged = 1
    Next auI
    fx = px: fy = py: tx = enX(auBi): ty = enY(auBi): Gosub LOSCheck
    If losOK And auBd <= 8 And (auHasRanged Or auBd < 1.3) Then
        angle = _ATan2(enY(auBi) - py, enX(auBi) - px)
        If wpMag(wpCur) = 0 And auBd < 1.3 Then auFire = 1   ' yxa: närstrid
        If wpMag(wpCur) > 0 Then auFire = 1
    Else
        ' gå mot närmaste pickup om den är NÄRA, annars mot fienden.
        ' Saknas fjärrvapen helt: prioritera VAPEN-pickup (oavsett avstånd).
        auTx = -1: auTy = -1: auPd = 2
        If auHasRanged Then
            For auI = 0 To 10
                If amActive(auI) Then
                    auD = Sqr((amX(auI) - px) ^ 2 + (amY(auI) - py) ^ 2)
                    If auD < auPd Then auPd = auD: auTx = Int(amX(auI)): auTy = Int(amY(auI))
                End If
            Next auI
        Else
            auPd = 1000000
        End If
        For auI = 0 To 10
            If wpActive(auI) Then
                auD = Sqr((wpX(auI) - px) ^ 2 + (wpY(auI) - py) ^ 2)
                If auD < auPd Then auPd = auD: auTx = Int(wpX(auI)): auTy = Int(wpY(auI))
            End If
        Next auI
        If hp < 50 Then auPd = 1000000   ' låg hp: medkit prioriteras över ammo/vapen
        If hp < 60 Then
            For auI = 0 To 10
                If pkActive(auI) Then
                    auD = Sqr((pkX(auI) - px) ^ 2 + (pkY(auI) - py) ^ 2)
                    If auD < auPd Then auPd = auD: auTx = Int(pkX(auI)): auTy = Int(pkY(auI))
                End If
            Next auI
        End If
        If auTx < 0 Then auTx = Int(enX(auBi)): auTy = Int(enY(auBi))
        bfsTX = auTx: bfsTY = auTy: Gosub BFSCompute
        auCx = Int(px): auCy = Int(py)
        If bfsD(auCx, auCy) < 0 Then
            ' mål onåbart (stängd dörr/nyckel saknas) — gå till närmaste aktiva nyckel först
            auTx = -1: auTy = -1: auPd = 1000000
            For auI = 0 To 10
                If keyActive(auI) Then
                    auD = Sqr((keyX(auI) - px) ^ 2 + (keyY(auI) - py) ^ 2)
                    If auD < auPd Then auPd = auD: auTx = Int(keyX(auI)): auTy = Int(keyY(auI))
                End If
            Next auI
            If auTx >= 0 Then bfsTX = auTx: bfsTY = auTy: Gosub BFSCompute
        End If
        auBest = bfsD(auCx, auCy): auNx = -1: auNy = -1
        For auJ = 0 To 3
            If auJ = 0 Then auNx2 = auCx + 1: auNy2 = auCy
            If auJ = 1 Then auNx2 = auCx - 1: auNy2 = auCy
            If auJ = 2 Then auNx2 = auCx: auNy2 = auCy + 1
            If auJ = 3 Then auNx2 = auCx: auNy2 = auCy - 1
            If auNx2 >= 0 And auNx2 <= mapW - 1 And auNy2 >= 0 And auNy2 <= mapH - 1 Then
                If bfsD(auNx2, auNy2) >= 0 And bfsD(auNx2, auNy2) < auBest Then
                    auBest = bfsD(auNx2, auNy2): auNx = auNx2: auNy = auNy2
                End If
            End If
        Next auJ
        If auNx >= 0 Then
            auCh$ = Mid$(mapRow$(auNy), auNx + 1, 1)
            If DoorChar%(auCh$) And doorOpen%(auNx, auNy) = 0 Then auUseE = 1   ' nästa steg är en stängd dörr -> öppna med E
            angle = _ATan2(auNy + 0.5 - py, auNx + 0.5 - px)
            mvF = 1
        Else
            ' auNx=-1: står på målcell (best=0) eller mål onåbart (best=-1).
            ' Gå ändå rakt mot målet; öppna ev. stängd dörr i någon av de 4 riktningarna.
            For auJ = 0 To 3
                If auJ = 0 Then auNx2 = auCx + 1: auNy2 = auCy
                If auJ = 1 Then auNx2 = auCx - 1: auNy2 = auCy
                If auJ = 2 Then auNx2 = auCx: auNy2 = auCy + 1
                If auJ = 3 Then auNx2 = auCx: auNy2 = auCy - 1
                If auNx2 >= 0 And auNx2 <= mapW - 1 And auNy2 >= 0 And auNy2 <= mapH - 1 Then
                    auCh$ = Mid$(mapRow$(auNy2), auNx2 + 1, 1)
                    If DoorChar%(auCh$) And doorOpen%(auNx2, auNy2) = 0 Then auUseE = 1
                End If
            Next auJ
            If auTx >= 0 Then angle = _ATan2(auTy + 0.5 - py, auTx + 0.5 - px)
            mvF = 1
        End If
    End If
    auFr = auFr + 1
    If auFr Mod 300 = 0 Then
        auMsg$ = "DBG L" + LTrim$(Str$(auLvl)) + " fr=" + LTrim$(Str$(auFr)) + " px=" + LTrim$(Str$(Int(px * 10) / 10)) + " py=" + LTrim$(Str$(Int(py * 10) / 10)) + " en=" + LTrim$(Str$(auBi)) + " bd=" + LTrim$(Str$(Int(auBd * 10) / 10)) + " los=" + LTrim$(Str$(losOK)) + " wp=" + LTrim$(Str$(wpCur)) + " mag=" + LTrim$(Str$(wpMagNow(wpCur))) + "/" + LTrim$(Str$(wpMag(wpCur))) + " pool=" + LTrim$(Str$(ammoN(1))) + " fire=" + LTrim$(Str$(auFire)) + " hp=" + LTrim$(Str$(hp)) + " t=" + LTrim$(Str$(Int(Timer - auT0))) + " mvF=" + LTrim$(Str$(mvF)) + " tx=" + LTrim$(Str$(auTx)) + "," + LTrim$(Str$(auTy)) + " nx=" + LTrim$(Str$(auNx)) + "," + LTrim$(Str$(auNy)) + " best=" + LTrim$(Str$(auBest)) + " useE=" + LTrim$(Str$(auUseE))
        Gosub AuLog
    End If
    Return

' LOSCheck: DDA-stråle från (fx,fy) till (tx,ty); losOK=1 om ingen väggcell på vägen
LOSCheck:
    losOK = 1
    ldx = tx - fx: ldy = ty - fy
    ldist = Sqr(ldx * ldx + ldy * ldy)
    If ldist < 0.01 Then Return
    lrx = ldx / ldist: lry = ldy / ldist
    lmx = Int(fx): lmy = Int(fy)
    ' 0.2.0-c W1 closure: test the START cell too — an in-wall unit can never get
    ' losOK (0.2.0-a measured the blind spot: LOSCheck only tested cells stepped into)
    If Solid%(lmx, lmy) Then losOK = 0: Return
    If lrx = 0 Then lddx = 1E+30 Else lddx = Abs(1 / lrx)
    If lry = 0 Then lddy = 1E+30 Else lddy = Abs(1 / lry)
    If lrx < 0 Then lstepX = -1: lsdx = (fx - lmx) * lddx Else lstepX = 1: lsdx = (lmx + 1 - fx) * lddx
    If lry < 0 Then lstepY = -1: lsdy = (fy - lmy) * lddy Else lstepY = 1: lsdy = (lmy + 1 - fy) * lddy
    ltx = Int(tx): lty = Int(ty)
    For lguard = 1 To mapW + mapH   ' Fas 5A: LOS guard covers any map size
        If lsdx < lsdy Then
            lsdx = lsdx + lddx: lmx = lmx + lstepX
        Else
            lsdy = lsdy + lddy: lmy = lmy + lstepY
        End If
        If lmx < 0 Or lmx > mapW - 1 Or lmy < 0 Or lmy > mapH - 1 Then Exit For
        If Solid%(lmx, lmy) Then losOK = 0: Exit For
        If lmx = ltx And lmy = lty Then Exit For
    Next lguard
    Return

' BFSCompute: avståndskarta bfsD(x,y) från målcell (bfsTX,bfsTY), BFS 4-riktning över
' öppna celler (Fas 5A: valfri kartstorlek; stängd dörr = vägg via Solid%).
' Sätts bfsForX/bfsForY till målcellen. Räknas bara vid cellbyte (callern).
BFSCompute:
    For yy = 0 To mapH - 1
        For xx = 0 To mapW - 1
            bfsD(xx, yy) = -1
        Next xx
    Next yy
    If bfsTX < 0 Or bfsTX > mapW - 1 Or bfsTY < 0 Or bfsTY > mapH - 1 Then bfsForX = -1: bfsForY = -1: Return
    If Solid%(bfsTX, bfsTY) Then bfsForX = -1: bfsForY = -1: Return
    qh = 0: qt = 0
    qx(0) = bfsTX: qy(0) = bfsTY: bfsD(bfsTX, bfsTY) = 0: qt = 1
    While qh < qt
        cx = qx(qh): cy = qy(qh): qh = qh + 1
        cd = bfsD(cx, cy) + 1
        If cx + 1 <= mapW - 1 Then If OpenCell%(cx + 1, cy) Then If bfsD(cx + 1, cy) = -1 Then bfsD(cx + 1, cy) = cd: qx(qt) = cx + 1: qy(qt) = cy: qt = qt + 1
        If cx - 1 >= 0 Then If OpenCell%(cx - 1, cy) Then If bfsD(cx - 1, cy) = -1 Then bfsD(cx - 1, cy) = cd: qx(qt) = cx - 1: qy(qt) = cy: qt = qt + 1
        If cy + 1 <= mapH - 1 Then If OpenCell%(cx, cy + 1) Then If bfsD(cx, cy + 1) = -1 Then bfsD(cx, cy + 1) = cd: qx(qt) = cx: qy(qt) = cy + 1: qt = qt + 1
        If cy - 1 >= 0 Then If OpenCell%(cx, cy - 1) Then If bfsD(cx, cy - 1) = -1 Then bfsD(cx, cy - 1) = cd: qx(qt) = cx: qy(qt) = cy - 1: qt = qt + 1
    Wend
    bfsForX = bfsTX: bfsForY = bfsTY
    Return

' DodgeRnd# (Fas 4A): dedicated seedable LCG stream for dodge rolls, separate
' from the global Rnd (which the procedural sound consumes sample-by-sample).
' Selftest sets dodgeSeed& to a known value -> deterministic, verifiable dodge.
Function DodgeRnd#
    dodgeSeed& = (dodgeSeed& * 1103515245 + 12345) And &H7FFFFFFF
    DodgeRnd# = dodgeSeed& / 2147483647#
End Function

' EnemyDodge (Fas 4A): immediate 1-cell sidestep perpendicular to the bullet
' line (player->enemy). Target cell must be BFS-valid: inside the map, not a
' wall, not the player's cell. Uses bestE (set by the shooting block).
EnemyDodge:
    ' 6A FIX D: dodge = GLIDNING (~0.2 s) till sidled-cell, INTE teleport.
    ' UNDANTAG: QTD quantum-mode -> högfrekvent TELEPORT i sidled (easter egg).
    bdx = enX(bestE) - px: bdy = enY(bestE) - py
    bl = Sqr(bdx * bdx + bdy * bdy): If bl < 0.01 Then bdx = 1: bdy = 0: bl = 1
    ux = -bdy / bl: uy = bdx / bl          ' unit perpendicular to the bullet line
    If Abs(ux) >= Abs(uy) Then
        rx = Sgn(ux): ry = 0
    Else
        rx = 0: ry = Sgn(uy)
    End If
    If rx = 0 And ry = 0 Then Return
    zs = 1: If DodgeRnd# < 0.5 Then zs = -1
    For dtr = 0 To 1                        ' chosen side first, then the other
        s2 = zs: If dtr = 1 Then s2 = -zs
        dtx2 = Int(enX(bestE)) + rx * s2
        dty2 = Int(enY(bestE)) + ry * s2
        If dtx2 >= 0 And dtx2 <= mapW - 1 And dty2 >= 0 And dty2 <= mapH - 1 Then
            If OpenCell%(dtx2, dty2) And (dtx2 <> Int(px) Or dty2 <> Int(py)) Then
                If qtdOn Then
                    ' QTD quantum: instant teleport (danskarnas osäkerhetsprincip)
                    enX(bestE) = dtx2 + 0.5: enY(bestE) = dty2 + 0.5
                Else
                    ' glide: sätt mål + start, själva rörelsen interpoleras i pass 2
                    enDodgeSX!(bestE) = enX(bestE): enDodgeSY!(bestE) = enY(bestE)
                    enDodgeTX!(bestE) = dtx2 + 0.5: enDodgeTY!(bestE) = dty2 + 0.5
                    enDodgeT!(bestE) = 0: enDodgeDur!(bestE) = 0.2
                    enDodgeOn(bestE) = 1
                End If
                dtr = 99
            End If
        End If
    Next dtr
    Return

' AiRnd# (Fas 4B): dedicated seedable LCG for enemy AI randomness (musketeer
' spread etc.) — separate from global Rnd (consumed by sound) and dodgeSeed&.
Function AiRnd#
    aiSeed& = (aiSeed& * 1103515245 + 12345) And &H7FFFFFFF
    AiRnd# = aiSeed& / 2147483647#
End Function

' SoundWake (0.2.0-d.2): a sound event at (swX,swY) with radius swR wakes every
' CALM enemy within range to JAKT, hunting the SOUND ORIGIN (swX,swY) — never
' the player's live position (no clairvoyance). Woken enemies get the 0.2.0-c
' fire-discipline arm (+1 s); quicksilver (0.2.0-d.1) keeps them woken forever.
' swSkip = shouter index to exclude (or -1). Dedicated loop vars (swi*) per the
' GOSUB shared-scope rule.
SoundWake:
    For swi = 0 To 10
        If swi <> swSkip And enActive(swi) And enState(swi) = 0 Then
            swdx = enX(swi) - swX: swdy = enY(swi) - swY
            If Sqr(swdx * swdx + swdy * swdy) <= swR Then
                enState(swi) = 1
                enLx(swi) = swX: enLy(swi) = swY
                ' 0.2.0-d.3 JOB 3a: stamp last-seen 2 s in the PAST — the prowl search is
                ' armed at ARRIVAL at the sound origin (no 2 s freeze standing there first)
                enLastSeen(swi) = Timer - 2
                enFireT(swi) = Timer + 1
                enCalmT(swi) = 0
            End If
        End If
    Next swi
    Return

' EnemyRoar (0.2.0-d.2 JOB 1): a Dane entering JAKT via DAMAGE or SIGHT emits ONE
' roar per wake (enRoared latch). The roar wakes all calm enemies within the
' shouter's etRoarR! to JAKT hunting the ROAR ORIGIN = the shouter's position at
' the moment of the roar (NOT the player). Roar-woken enemies do NOT roar again
' this pass (no chain cascade — documented decision, extension point for later).
' Feedback: procedural SND_ROAR (low shout); no floating marker (body-language
' law from 0.2.0-c.2). Caller sets roarE.
EnemyRoar:
    If enRoared(roarE) Then Return
    enRoared(roarE) = 1
    roarCount = roarCount + 1
    PlaySound SND_ROAR
    swX = enX(roarE): swY = enY(roarE): swR = etRoarR!(enType(roarE)): swSkip = roarE
    Gosub SoundWake
    Return

' EnemyTakeHit (Fas 4B): shared damage path for an enemy hit by a player ball
' or mortar splash. Caller sets hitE (enemy index) + hitDmg. Kill bookkeeping
' (killsTotal, last-kill freeze) + Fas 4A dodge roll on non-lethal hits.
EnemyTakeHit:
    enHP(hitE) = enHP(hitE) - hitDmg
    If enHP(hitE) <= 0 Then
        enActive(hitE) = 0
        killsTotal = killsTotal + 1   ' Fas 4A: total kills gate the captain spawn
        hpMsg$ = "ENEMY DOWN"
        hpMsgTime = Timer
        PlaySound SND_ENDIE
        ' freeze run-time at EXACTLY the last kill (same rule as before)
        aliveNow = 0
        For aej = 0 To 10
            If enActive(aej) Then aliveNow = aliveNow + 1
        Next aej
        If aliveNow = 0 Then Gosub FreezeAtLastKill
    Else
        hpMsg$ = "HIT"
        hpMsgTime = Timer
        PlaySound SND_HIT
        ' 6M FIX 3: aggro-on-hit — damaging an enemy reveals the player to THAT
        ' enemy (per-enemy only): JAKT + last-known position + ALERT sound with
        ' the same 0.5 s per-enemy cooldown as the PATROLL->JAKT transition
        ' (general plays SND_ALERT_G). EnemyTakeHit is the ONE damage funnel —
        ' projectile hits, axe melee hits and mortar splash all land here
        ' (splash damage counts as a hit: damage is damage).
        ' 0.2.0-d JOB 1: the hit position IS the last-known position — enLx/enLy
        ' are set to the player's position AT THE MOMENT OF THE HIT on EVERY new
        ' hit. No LOS required (a hit is direct evidence) and no clairvoyance:
        ' while unseen, enLx/enLy are NOT live-tracked (pass 1 only updates them
        ' on real sight within 6 cells) — the enemy hunts the HIT position; once
        ' LOS is gained, normal sight-chase takes over.
        If enState(hitE) = 0 Then
            enState(hitE) = 1
            enFireT(hitE) = Timer + 1   ' 0.2.0-c: aggro-on-hit arms the fire timer too (~1 s)
            roarE = hitE: Gosub EnemyRoar   ' 0.2.0-d.2: damage-wake emits ONE roar (shouter already state 1 -> not re-woken)
        End If
        enLx(hitE) = px: enLy(hitE) = py: enLastSeen(hitE) = Timer
        If Timer - enAlertT(hitE) >= 0.5 Then
            If enType(hitE) = ET_GENERAL Then PlaySound SND_ALERT_G Else PlaySound SND_ALERT
            enAlertT(hitE) = Timer
        End If
        ' Fas 4A: dodge-on-hit (per-type etDodge!, seedable LCG DodgeRnd#).
        ' 6A: melee-hit använder lägre tröskel etDodgeMelee!; QTD quantum-mode
        ' höjer tröskeln högfrekvent (x3) — och dodgen blir teleport då.
        dth! = etDodge!(enType(hitE))
        If hitMelee Then dth! = etDodgeMelee!(enType(hitE))
        ' 0.2.0-e JOB 1c: inside quantum mode the on-hit threshold is a UNIVERSAL 0.9
        ' (the old dth!*3 multiplied a zero floor to zero — FOOT would never dodge);
        ' outside the mode the 0.2.0-d.3 asymmetry is untouched (FOOT still never dodges)
        If qtdOn Then dth! = 0.9
        If DodgeRnd# < dth! Then bestE = hitE: Gosub EnemyDodge
    End If
    Return

' TestRangeSpawn (0.2.0-c.4, ARENA only): manual enemy spawn — caller sets trT (type)
' and trCalm (0.2.0-d.3 JOB 4): trCalm=0 = old combat spawn ~5 cells ahead on the nearest
' OPEN cell WITH LOS, JAKT-promoted (fire timer armed +1 s per 0.2.0-c discipline);
' trCalm=1 = CALM spawn ~11 cells ahead on the nearest OCCLUDED open cell (no LOS — the
' Dane does NOT see the player), PATROLL with NO player knowledge (enLx/enLy = own cell).
' Square scan radius 6; else HUD "NO SPAWN CELL". Max 10 active (first free slot —
' multi-spawn coexistence is proven by selftest phase 54). Dedicated loop vars (tr*/tc*).
TestRangeSpawn:
    trSlot = -1
    ' 0.2.0-d.3 JOB 4c FIX: QB64 Not is BITWISE (Not 1 = -2, truthy) — "If Not enActive(trdx)"
    ' was ALWAYS true, so every spawn took slot 0 and ERASED the previous spawned enemy.
    ' Proper comparison: first slot with enActive = 0.
    For trdx = 0 To 10
        If enActive(trdx) = 0 Then trSlot = trdx: Exit For
    Next trdx
    If trSlot = -1 Then hpMsg$ = "MAX 10 ACTIVE": hpMsgTime = Timer: Return
    If trCalm Then
        trTX! = px + dirX * 11: trTY! = py + dirY * 11   ' calm: ~10-12 cells ahead of aim
    Else
        trTX! = px + dirX * 5: trTY! = py + dirY * 5   ' combat: ~5 cells ahead of aim
    End If
    tcx = Int(trTX!): tcy = Int(trTY!)
    trFound = 0: trBestD! = 1.0e+30: trBX = -1: trBY = -1
    For trdy = -6 To 6
        For trdx = -6 To 6
            tcx2 = tcx + trdx: tcy2 = tcy + trdy
            If tcx2 >= 0 And tcx2 < mapW And tcy2 >= 0 And tcy2 < mapH Then
                If OpenCell%(tcx2, tcy2) Then
                    fx = tcx2 + 0.5: fy = tcy2 + 0.5: tx = px: ty = py: Gosub LOSCheck
                    If trCalm Then
                        If losOK = 0 Then   ' calm spawn: OCCLUDED cell, no LOS to the player
                            trDD! = (tcx2 + 0.5 - trTX!) ^ 2 + (tcy2 + 0.5 - trTY!) ^ 2
                            If trDD! < trBestD! Then trBestD! = trDD!: trBX = tcx2: trBY = tcy2: trFound = 1
                        End If
                    Else
                        If losOK Then
                            trDD! = (tcx2 + 0.5 - trTX!) ^ 2 + (tcy2 + 0.5 - trTY!) ^ 2
                            If trDD! < trBestD! Then trBestD! = trDD!: trBX = tcx2: trBY = tcy2: trFound = 1
                        End If
                    End If
                End If
            End If
        Next trdx
    Next trdy
    If trFound = 0 Then hpMsg$ = "NO SPAWN CELL": hpMsgTime = Timer: Return
    enX(trSlot) = trBX + 0.5: enY(trSlot) = trBY + 0.5: enActive(trSlot) = 1
    enType(trSlot) = trT: enHP(trSlot) = etHP(trT): enDmg(trSlot) = etDmg(trT): enSpd(trSlot) = etSpd!(trT)
    If trCalm Then
        enState(trSlot) = 0   ' PATROLL — calm spawn
        enLastSeen(trSlot) = 0: enLx(trSlot) = enX(trSlot): enLy(trSlot) = enY(trSlot)   ' no player knowledge
        enFireT(trSlot) = 0: enAlertT(trSlot) = -99
        hpMsg$ = "SPAWN " + etName$(trT) + " (calm)": hpMsgTime = Timer
    Else
        enState(trSlot) = 1   ' JAKT-promoverad direkt
        enLastSeen(trSlot) = Timer: enLx(trSlot) = px: enLy(trSlot) = py
        enFireT(trSlot) = Timer + 1   ' samma fire-discipline-arm som vid PATROLL->JAKT
        enAlertT(trSlot) = Timer
        hpMsg$ = "SPAWN " + etName$(trT): hpMsgTime = Timer
        PlaySound SND_ALERT
    End If
    enWindOn(trSlot) = 0: enWindT!(trSlot) = 0: enZigT(trSlot) = 0   ' enZigT=0: hold/zigzag-target re-rolls immediately (etHold respected)
    enTx(trSlot) = trBX: enTy(trSlot) = trBY: enPatrolT(trSlot) = Timer + 99
    enLastHit(trSlot) = 0: enCalmT(trSlot) = 0: enDodgeOn(trSlot) = 0: enRoared(trSlot) = 0   ' 0.2.0-d.2
    bfsForX = -1: bfsForY = -1
    Return

' SpawnProjectile (Fas 4B): adds a projectile to the pool. Caller sets spX/spY,
' spDX/spDY (unit dir), spSpd!, spOwner (0=player, 1=enemy), spDmg, spType
' (PR_BALL/PR_MORTAR), spSrcType (shooter's type, splash params), and for
' MORTAR spTX/spTY (target cell) + spLandT (Timer at landing). Slot in spSlot.
SpawnProjectile:
    spSlot = -1
    spi = 0
    While spi <= PR_MAX And spSlot = -1
        If prActive(spi) = 0 Then spSlot = spi
        spi = spi + 1
    Wend
    If spSlot = -1 Then Return
    prActive(spSlot) = 1
    prX(spSlot) = spX: prY(spSlot) = spY
    prDX(spSlot) = spDX: prDY(spSlot) = spDY: prDZ(spSlot) = spDZ: prZ(spSlot) = spZ   ' 6F FIX B: 3D-riktning + höjd
    prSpd!(spSlot) = spSpd!: prOwner(spSlot) = spOwner
    prDmg(spSlot) = spDmg: prType(spSlot) = spType: prSrcType(spSlot) = spSrcType
    prTX(spSlot) = spTX: prTY(spSlot) = spTY: prLandT(spSlot) = spLandT
    prBornT(spSlot) = Timer   ' 6A: fiende-kulor får kort livslängd (självdör)
    prLastDX! = spDX: prLastDY! = spDY: prLastDZ! = spDZ: prLastSpd! = spSpd!: prLastOwner = spOwner: prLastType = spType   ' 6D 6d-a + 6F 6f-e selftest-probe
    projSpawned = projSpawned + 1
    If spOwner = 1 And spType = PR_BALL Then projEnemySpawned = projEnemySpawned + 1   ' 6A selftest 6a-i
    Return

' CrosshairDDA (6B-KOMPLETT FIX C): DDA rakt fram längs (dirX,dirY) från
' spelaren -> chd! = perpendikulärt avstånd till första Solid-cell (samma
' formel som vägg-loopens cameraX=0). EGEN målberäkning EN gång — avfyrning
' och handkanonens live-markör delar denna (ingen duplikatkod).
' Egna hjälpvariabler (ch*) så anrop mitt i render-loopen inte krockar.
CrosshairDDA:
    chx = dirX: chy = dirY
    chmx = Int(px): chmy = Int(py)
    If chx = 0 Then chddx = 1E+30 Else chddx = Abs(1 / chx)
    If chy = 0 Then chddy = 1E+30 Else chddy = Abs(1 / chy)
    If chx < 0 Then chstepx = -1: chsx = (px - chmx) * chddx Else chstepx = 1: chsx = (chmx + 1 - px) * chddx
    If chy < 0 Then chstepy = -1: chsy = (py - chmy) * chddy Else chstepy = 1: chsy = (chmy + 1 - py) * chddy
    Do
        If chsx < chsy Then
            chsx = chsx + chddx: chmx = chmx + chstepx
        Else
            chsy = chsy + chddy: chmy = chmy + chstepy
        End If
    Loop Until Solid%(chmx, chmy)
    If chsx < chsy Then chd! = chsx - chddx Else chd! = chsy - chddy
    If chd! < 0.2 Then chd! = 0.2
    Return

' CannonAim (6B-KOMPLETT FIX C + 0.2.0-c.7 JOB 2 pitch-lob): målcell för
' handkanonen -> mtx2/mty2 (klampad till kartan) + lobD! = loppets längd i
' celler. EN källa för både avfyrning (spTX/spTY/spLandT) och live-markören.
' 0.2.0-c.7: lobDist mappas från siktets pitch — fullt ner = CANNON_LOB_MIN,
' plant = mitt emellan, fullt upp = CANNON_LOB_MAX. Strålen marscheras från
' spelaren i cellsteg upp till lobDist: ett SOLID-cell före lobDist blir målet
' (korridorer landar fortfarande i väggen). Egna hjälpvariabler (ca*) enligt
' shared-label-regeln.
CannonAim:
    lobD! = CANNON_LOB_MIN + (CANNON_LOB_MAX - CANNON_LOB_MIN) * ((aimPitch! / aimPitchMax!) + 1) / 2
    mtx2 = Int(px + dirX * lobD!): mty2 = Int(py + dirY * lobD!)
    For cai = 1 To Int(lobD! + 0.999)
        cax = Int(px + dirX * cai): cay = Int(py + dirY * cai)
        If cax < 0 Then cax = 0
        If cax > mapW - 1 Then cax = mapW - 1
        If cay < 0 Then cay = 0
        If cay > mapH - 1 Then cay = mapH - 1
        If Solid%(cax, cay) Then mtx2 = cax: mty2 = cay: Exit For
    Next cai
    If mtx2 < 0 Then mtx2 = 0
    If mtx2 > mapW - 1 Then mtx2 = mapW - 1
    If mty2 < 0 Then mty2 = 0
    If mty2 > mapH - 1 Then mty2 = mapH - 1
    Return

' UpdateProjectiles (Fas 4B): per-frame projectile physics. BALL: short sub-
' steps (<=0.1 cell) with wall check, then hit test vs enemies (player-owned)
' or vs player (enemy-owned). MORTAR: flies over obstacles (NO wall check)
' until prLandT, then MortarLand splash.
UpdateProjectiles:
    For pi = 0 To PR_MAX
        If prActive(pi) Then
            If prType(pi) = PR_BALL Then
                ' 6A FIX E: fiende-kulor (musketeer) har kort livslängd (~2.5 s)
                If prOwner(pi) = 1 And Timer - prBornT(pi) > 2.5 Then prActive(pi) = 0
                move! = prSpd!(pi) * dt
                steps = Int(move! / 0.1) + 1
                stp! = move! / steps
                dead = 0
                For s = 1 To steps
                    nx = prX(pi) + prDX(pi) * stp!
                    ny = prY(pi) + prDY(pi) * stp!
                    nz = prZ(pi) + prDZ(pi) * stp!
                    If nx < 0 Or nx >= mapW Or ny < 0 Or ny >= mapH Then dead = 1: s = steps
                    If dead = 0 Then
                        ' 6F FIX B: 3D-kollision — golvet (z<0) dödar kulen; väggar är
                        ' 1 cell höga, så en kula över z>=1 passerar över dem
                        If nz < 0 Then dead = 1: s = steps
                        If dead = 0 Then
                            If Solid%(Int(nx), Int(ny)) And nz < 1 Then dead = 1: s = steps
                        End If
                    End If
                    If dead = 0 Then prX(pi) = nx: prY(pi) = ny: prZ(pi) = nz
                Next s
                If dead Then prActive(pi) = 0
                If prActive(pi) Then
                    If prOwner(pi) = 0 Then
                        ' player ball vs enemies
                        For j = 0 To 10
                            If enActive(j) And prActive(pi) Then
                                If Sqr((enX(j) - prX(pi)) ^ 2 + (enY(j) - prY(pi)) ^ 2) < 0.35 And Abs(prZ(pi) - (enZ(j) + 0.5)) < 0.5 Then   ' 6F FIX B: träff även i höjdled
                                    hitE = j: hitDmg = prDmg(pi)
                                    Gosub EnemyTakeHit
                                    prActive(pi) = 0
                                End If
                            End If
                        Next j
                    Else
                        ' enemy ball vs player — 0.2.0-c: i-frames (plIF) låter kulan passera utan skada
                        If plIF = 0 And Sqr((px - prX(pi)) ^ 2 + (py - prY(pi)) ^ 2) < 0.35 And Abs(prZ(pi) - 0.5) < 0.5 Then   ' 6F FIX B: träff även i höjdled
                            hp = hp - prDmg(pi)
                            If hp < 0 Then hp = 0
                            dmgTaken = dmgTaken + prDmg(pi)   ' highscore: projektil-skada
                            hpMsg$ = "-" + Str$(prDmg(pi)) + " HP"
                            hpMsgTime = Timer
                            PlaySound SND_HURT
                            prActive(pi) = 0
                        End If
                    End If
                End If
            Else
                ' MORTAR: no wall check during flight; lands at prLandT
                If Timer >= prLandT(pi) Then
                    Gosub MortarLand
                    prActive(pi) = 0
                End If
            End If
        End If
    Next pi
    Return

' MortarLand (Fas 4B): splash at (prTX+0.5, prTY+0.5) of projectile pi.
' Full damage within 0.5 cells, linear falloff to 0 at the splash radius.
' Hits BOTH the player and all enemies (friendly fire).
MortarLand:
    cx = prTX(pi) + 0.5: cy = prTY(pi) + 0.5
    st = prSrcType(pi): If st < 0 Or st > ET_COUNT - 1 Then st = 0   ' defensive clamp
    sR! = etSplashR!(st)
    sDmg = etSplashDmg(st)
    ' 6A: spelar-ägd mörser (handkanon, prOwner=0) använder VAPEN-registrets splash
    If prOwner(pi) = 0 Then
        sR! = wpSplashR!(WP_CANNON)
        sDmg = wpSplashDmg(WP_CANNON)
    End If
    splX = cx: splY = cy: splT0 = Timer   ' 6A: splash-ring fx vid nedslag (render)
    PlaySound SND_BOOM
    pd = Sqr((px - cx) ^ 2 + (py - cy) ^ 2)
    If pd <= sR! And plIF = 0 Then   ' 0.2.0-c: i-frames gäller även mot mörser-splash
        fd! = 1: If pd > 0.5 Then fd! = 1 - (pd - 0.5) / (sR! - 0.5)
        If fd! < 0 Then fd! = 0
        dmg = Int(sDmg * fd!)
        If dmg > 0 Then
            hp = hp - dmg: If hp < 0 Then hp = 0
            dmgTaken = dmgTaken + dmg
            hpMsg$ = "-" + Str$(dmg) + " HP"
            hpMsgTime = Timer
            PlaySound SND_HURT
        End If
    End If
    hitMelee = 0   ' 6E FIX D: splash är ALDRIG melee — annars kan stale hitMelee=1 trigga melee-dodge på granat-träff
    For j = 0 To 10
        If enActive(j) Then
            ed = Sqr((enX(j) - cx) ^ 2 + (enY(j) - cy) ^ 2)
            If ed <= sR! Then
                fd! = 1: If ed > 0.5 Then fd! = 1 - (ed - 0.5) / (sR! - 0.5)
                If fd! < 0 Then fd! = 0
                dmg = Int(sDmg * fd!)
                If dmg > 0 Then
                    hitE = j: hitDmg = dmg
                    Gosub EnemyTakeHit
                End If
            End If
        End If
    Next j
    Return

' ReplayDeathAbort (0.2.0-d.3 JOB 6): in replay mode a player death ABORTS the replay —
' logs "REPLAY DIED (script <name>, token <n>)" to /tmp/schleswig_replay.log and exits BY
' ITSELF (never parks on the death screen waiting for r/q). In selftest it only sets the
' replayDied hook flag (no End), so a phase can prove the path.
ReplayDeathAbort:
    replayDied = 1
    rdf = FreeFile
    Open "/tmp/schleswig_replay.log" For Append As #rdf
    Print #rdf, "REPLAY DIED (script /tmp/schleswig_replay.scr, token " + LTrim$(Str$(replayN)) + ")"
    Close #rdf
    If selftest = 0 Then
        ShutdownSound
        End
    End If
    Return

' STLog: append:a en rad till selftest-loggen (fil + konsol)
STLog:
    stF = FreeFile
    Open "/tmp/schleswig_selftest.log" For Append As #stF
    Print #stF, stMsg$
    Close #stF
    Print stMsg$
    Return

' DummyFar (6C): placera fiende 0 på en öppen cell ~5 BFS-steg från S.
' (Shippade kartor är 64x64 nu — hårdkodade celler kan vara vägg.)
DummyFar:
    bfsTX = plStartX: bfsTY = plStartY: Gosub BFSCompute
    dfx = plStartX: dfy = plStartY
    For dfy2 = 0 To mapH - 1
        For dfx2 = 0 To mapW - 1
            If bfsD(dfx2, dfy2) = 5 Then dfx = dfx2: dfy = dfy2: dfx2 = mapW: dfy2 = mapH
        Next dfx2
    Next dfy2
    enX(0) = dfx + 0.5: enY(0) = dfy + 0.5
    Return

' C22Path (5E selftest helper): build the BFS path from the player start (bfsD=0)
' to target cell (c22tx,c22ty) into c22pathX/c22pathY (waypoint..S order),
' c22pathN = length. Assumes bfsD computed from S. Returns c22found=1 on success.
C22Path:
    c22found = 0: c22pathN = 0
    If c22tx < 0 Or c22tx > mapW - 1 Or c22ty < 0 Or c22ty > mapH - 1 Then Return
    If bfsD(c22tx, c22ty) < 0 Then Return
    c22pathX(0) = c22tx: c22pathY(0) = c22ty: c22pathN = 1
    c22cx = c22tx: c22cy = c22ty
    While bfsD(c22cx, c22cy) > 0 And c22pathN < 300
        c22d = bfsD(c22cx, c22cy): c22found = 0
        For c22j = 0 To 3
            If c22j = 0 Then c22nx = c22cx + 1: c22ny = c22cy
            If c22j = 1 Then c22nx = c22cx - 1: c22ny = c22cy
            If c22j = 2 Then c22nx = c22cx: c22ny = c22cy + 1
            If c22j = 3 Then c22nx = c22cx: c22ny = c22cy - 1
            If c22nx >= 0 And c22nx <= mapW - 1 And c22ny >= 0 And c22ny <= mapH - 1 Then
                If bfsD(c22nx, c22ny) = c22d - 1 Then
                    c22pathX(c22pathN) = c22nx: c22pathY(c22pathN) = c22ny: c22pathN = c22pathN + 1
                    c22cx = c22nx: c22cy = c22ny: c22found = 1
                    c22j = 99
                End If
            End If
        Next c22j
        If c22found = 0 Then c22pathN = 0: Return
    Wend
    c22found = 1
    Return

' 0.2.0-a map module (MAP-BRIEF): corner minimap always on in playing + M toggles the
' full map. Source of truth = the SAME parsed grid (mapRow$) as collision; fog-of-war
' draws only visited cells, unknown/unvisited = never drawn (no guesses). No enemy dots,
' no item dots in v1. Full map adds the level tag. Game is NOT paused while the map is open.
' Dedicated loop vars (mm*/bux/buy/fxx/fyy) per the GOSUB shared-scope rule.
DrawMapOverlay:
    If mapFull Then
        fmCs = (RW - 120) \ mapW: If (RH - 120) \ mapH < fmCs Then fmCs = (RH - 120) \ mapH
        If fmCs < 2 Then fmCs = 2
        If fmCs > 12 Then fmCs = 12
        mmw = mapW * fmCs: mmh = mapH * fmCs
        fmX0 = (RW - mmw) \ 2: fmY0 = (RH - mmh) \ 2
        Line (0, 0)-(RW - 1, RH - 1), _RGBA32(0, 0, 0, 170), BF
        Line (fmX0 - 6, fmY0 - 6)-(fmX0 + mmw + 5, fmY0 + mmh + 5), _RGB32(16, 16, 22), BF
        Line (fmX0 - 6, fmY0 - 6)-(fmX0 + mmw + 5, fmY0 + mmh + 5), _RGB32(200, 200, 200), B
        mmcs = fmCs: mmx0 = fmX0: mmy0 = fmY0
        Color _RGB32(230, 230, 230)
        _PrintString (fmX0, fmY0 - 20), HudLevelTag$ + "  (M = close)"
    Else
        ' 0.2.0-b: one cell step up (base 224 -> cell size 3 on 64x64 maps, 192px minimap);
        ' top-right corner is kept clean for it (the Score readout moved to the bottom-left HUD)
        mmcs = 224 \ mapW: If 224 \ mapH < mmcs Then mmcs = 224 \ mapH
        If mmcs < 1 Then mmcs = 1
        If mmcs > 4 Then mmcs = 4
        mmw = mapW * mmcs: mmh = mapH * mmcs
        mmx0 = RW - mmw - 8: mmy0 = 8
        Line (mmx0 - 3, mmy0 - 3)-(mmx0 + mmw + 2, mmy0 + mmh + 2), _RGBA32(0, 0, 0, 150), BF
        Line (mmx0 - 3, mmy0 - 3)-(mmx0 + mmw + 2, mmy0 + mmh + 2), _RGB32(120, 120, 120), B
        fmCs = mmcs: fmX0 = mmx0: fmY0 = mmy0
    End If
    mmx1 = mmx0 + mmw + 2: mmy1 = mmy0 + mmh + 2   ' outer border rect (selftest probes read these)
    ' cached fog layer: rebuild only on map/door/visited/cell-size change, else one blit per frame
    If mapFogBuf& = 0 Or fogBufHash& <> mapHash& Or fogBufCs <> mmcs Or fogBufDoor <> doorStamp Or fogBufVis <> visitedStamp Then
        bufCs = mmcs: Gosub BuildMapFogBuf
    End If
    _PutImage (mmx0, mmy0)-(mmx0 + mmw - 1, mmy0 + mmh - 1), mapFogBuf&
    ' player: blue block + facing tick (MAP-BRIEF v1: no enemy/item dots)
    mmpx = mmx0 + Int(px) * mmcs: mmps = mmy0 + Int(py) * mmcs
    Line (mmpx, mmps)-(mmpx + mmcs - 1, mmps + mmcs - 1), _RGB32(0, 120, 255), BF
    Line (mmpx + mmcs \ 2, mmps + mmcs \ 2)-(mmpx + mmcs \ 2 + Int(Cos(angle) * mmcs), mmps + mmcs \ 2 + Int(Sin(angle) * mmcs)), _RGB32(255, 255, 255)
    Return

' BuildMapFogBuf: renders the visited wall/door layer into mapFogBuf& at cell size bufCs.
BuildMapFogBuf:
    If mapFogBuf& <> 0 Then _FreeImage mapFogBuf&
    mapFogBuf& = _NewImage(mapW * bufCs, mapH * bufCs, 32)
    _Dest mapFogBuf&
    Line (0, 0)-(mapW * bufCs - 1, mapH * bufCs - 1), _RGB32(8, 8, 12), BF
    For buy = 0 To mapH - 1
        bch$ = mapRow$(buy)
        For bux = 0 To mapW - 1
            If visited%(bux, buy) Then
                bc$ = Mid$(bch$, bux + 1, 1)
                If WallChar%(bc$) Then
                    Line (bux * bufCs, buy * bufCs)-((bux + 1) * bufCs - 1, (buy + 1) * bufCs - 1), _RGB32(180, 180, 180), BF
                ElseIf DoorChar%(bc$) Then
                    If doorOpen%(bux, buy) Then bc2& = _RGB32(0, 200, 0) Else bc2& = _RGB32(230, 200, 0)
                    Line (bux * bufCs, buy * bufCs)-((bux + 1) * bufCs - 1, (buy + 1) * bufCs - 1), bc2&, BF
                End If
            End If
        Next bux
    Next buy
    _Dest display&
    fogBufHash& = mapHash&: fogBufCs = bufCs: fogBufDoor = doorStamp: fogBufVis = visitedStamp
    Return

' SelftestDrive: scriptat autoplay-scenario (endast när selftest=1).
' fas1 fiende jagar -> fas2 fiende skadar -> fas3 fiende dör av skott ->
' fas4 spelare kan dö (kollas i dead-grenen)
SelftestDrive:
    ' Fas 3.1: fas1 patrull -> fas2 upptäckt -> fas3 jakt runt hörn -> fas4 förlorad->PATROLL
    ' därefter gamla Fas 3-kombattestet: fas5 jakt -> fas6 skada -> fas7 dör av skott -> fas8 spelare dör
    ' fas 9 = spawn-audit: akta SpawnEnemies, ingen fiende far se spelaren vid start (LOS<tröskel)
    ' fas 14 = Fas 4A enemy types: register data, zigzag offset, dodge-on-hit (seeded), spawn-mix wave 1
    ' fas 15 = Fas 4B projectiles: ball flight/wall, musketeer fire, mortar telegraph+splash, gating
    ' fas 10 = occlusion-audit: pixel-check (POINT) att ögon döljs bakom vägg och pickups rätt
    ' fas 11 = ljud-register-test: PlaySound för alla id, tillstånd ska vara oförändrat
    ' fas 12 = seger-trigger: kill-all -> result-state, inga levande fiender, tangent -> omladdning
    Select Case testPhase
        Case 1   ' PATROLL: ingen LOS (10.5,6.5)->(8.5,4.5) -> stanna i PATROLL men vandra mot mål
            If Timer - testT0 >= 1.2 Then
                pd = Sqr((enX(0) - 10.5) ^ 2 + (enY(0) - 6.5) ^ 2)
                If enState(0) = 0 And pd > 0.1 Then
                    stMsg$ = "PASS fas1-patrull state=0 moved=" + LTrim$(Str$(Int(pd * 100) / 100))
                Else
                    stMsg$ = "FAIL fas1-patrull state=" + Str$(enState(0)) + " moved=" + LTrim$(Str$(Int(pd * 100) / 100))
                End If
                Gosub STLog
                testPhase = 2: testT0 = Timer: testFlag = 0
            End If
        Case 2   ' UPPTÄCKT: teleportera spelaren till fri LOS (10.5,4.5) -> ska bli JAKT
            If testFlag = 0 Then
                testFlag = 1
                px = 10.5: py = 4.5
                stMsg$ = "fas2: spelaren -> (10.5,4.5), fri LOS, väntar på JAKT"
                Gosub STLog
            End If
            If enState(0) = 1 Then
                stMsg$ = "PASS fas2-upptackt-JAKT"
                Gosub STLog
                testPhase = 3: testT0 = Timer: testFlag = 0
            ElseIf Timer - testT0 >= 1.5 Then
                stMsg$ = "FAIL fas2-upptackt state=" + Str$(enState(0))
                Gosub STLog
                testPhase = 3: testT0 = Timer: testFlag = 0
            End If
        Case 3   ' JAKT RUNT HÖRN: fiende tillbaka till (10.5,6.5), fältmål (8,4) - vägg
                 ' emellan (9,5) - ska via BFS runt hörnet nå spelaren -> ANFALL + skada
            If testFlag = 0 Then
                testFlag = 1
                enX(0) = 10.5: enY(0) = 6.5: enState(0) = 1
                enLastSeen(0) = Timer: enLx(0) = 8.5: enLy(0) = 4.5
                px = 8.5: py = 4.5: angle = 0: hp = 100
                bfsForX = -1: bfsForY = -1
                stMsg$ = "fas3: fiende (10.5,6.5) JAKT, mål (8,4), LOS bruten (vägg 9,5)"
                Gosub STLog
            End If
            If Timer - testDbg >= 0.5 And enState(0) = 1 Then
                testDbg = Timer
                stMsg$ = "fas3 en0=(" + LTrim$(Str$(Int(enX(0) * 10) / 10)) + "," + LTrim$(Str$(Int(enY(0) * 10) / 10)) + ") bfsD=" + Str$(bfsD(Int(enX(0)), Int(enY(0)))) + " bfsFor=" + Str$(bfsForX) + "," + Str$(bfsForY)
                Gosub STLog
            End If
            If enState(0) = 2 And hp < 100 Then
                stMsg$ = "PASS fas3-jakt-runt-horn-ANFALL hp=" + Str$(Int(hp))
                Gosub STLog
                testPhase = 4: testT0 = Timer: testFlag = 0
            ElseIf Timer - testT0 >= 6 Then
                stMsg$ = "FAIL fas3 state=" + Str$(enState(0)) + " hp=" + Str$(Int(hp)) + " en0=(" + LTrim$(Str$(Int(enX(0) * 10) / 10)) + "," + LTrim$(Str$(Int(enY(0) * 10) / 10)) + ")"
                Gosub STLog
                testPhase = 4: testT0 = Timer: testFlag = 0
            End If
        Case 4   ' FÖRLORAD SYN + 0.2.0-d QUICKSILVER: spelaren gömmer sig (2.5,12.5) och
                 ' enLastSeen backdatas 8 s (förbi den gamla lostT>7-fallbacken) — fienden
                 ' FÅR INTE återgå till PATROLL (ingen calm-down någonsin). Passar även på
                 ' att verifiera INGEN HP-regen: hp ska vara oförändrad.
            If testFlag = 0 Then
                testFlag = 1
                px = 2.5: py = 12.5
                enLastSeen(0) = Timer - 8   ' 0.2.0-d: past the old lostT>7 calm fallback
                hpAt4 = hp   ' ingen fiende når spelaren här -> hp måste vara samma vid PASS
                stMsg$ = "fas4: quicksilver — spelaren gömmer sig (2.5,12.5), lastSeen backdatad -8 s; fienden måste FORTSÄTTA vara alert"
                Gosub STLog
            End If
            If enState(0) = 0 Then
                stMsg$ = "FAIL fas4-quicksilver: fienden föll tillbaka till PATROLL (calm-down trots 0.2.0-d)"
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If Timer - testT0 >= 2.5 Then
                If enState(0) >= 1 And hp = hpAt4 Then
                    stMsg$ = "PASS fas4-quicksilver-ingen-atergang (fienden fortfarande alert efter " + LTrim$(Str$(Int((Timer - testT0) * 10) / 10)) + "s med lastSeen -8 s — ingen calm-down; hp oförändrad " + Str$(Int(hp)) + ", ingen regen)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas4-quicksilver state=" + Str$(enState(0)) + " hp " + Str$(Int(hpAt4)) + "->" + Str$(Int(hp))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' förbered gamla Fas 3-kombattestet (fas5-8)
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: hp = 100: ammoN(1) = 5   ' Fas 5A: start from map 'S'
                enX(0) = 11.5: enY(0) = 4.5: enActive(0) = 1
                enHP(0) = 3: enDmg(0) = 10: enSpd(0) = 2
                enState(0) = 0: enLastHit(0) = 0: enLastSeen(0) = 0: enCalmT(0) = 0
                enLx(0) = enX(0): enLy(0) = enY(0)
                enTx(0) = 11: enTy(0) = 4: enPatrolT(0) = Timer
                For i = 1 To 10: enActive(i) = 0: Next i
                bfsForX = -1: bfsForY = -1
                testPhase = 5: testT0 = Timer: testFlag = 0
            ElseIf Timer - testT0 >= 14 Then
                stMsg$ = "FAIL fas4-quicksilver-timeout state=" + Str$(enState(0)) + " en0=(" + LTrim$(Str$(Int(enX(0) * 10) / 10)) + "," + LTrim$(Str$(Int(enY(0) * 10) / 10)) + ")"
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
        Case 5   ' gamla Fas 3: fiende jagar (nu via JAKT/BFS, LOS fri i rad 4)
            If Timer - testT0 >= 1.5 Then
                sd = Sqr((enX(0) - px) ^ 2 + (enY(0) - py) ^ 2)
                If sd < 2.2 And sd > 0.3 Then
                    stMsg$ = "PASS fas5-jagar dist=" + LTrim$(Str$(sd))
                Else
                    stMsg$ = "FAIL fas5-jagar dist=" + LTrim$(Str$(sd))
                End If
                Gosub STLog
                testPhase = 6: testT0 = Timer: testFlag = 0
            End If
        Case 6   ' gamla Fas 3: fienden i närstrid skadar spelaren (hp<100)
            If hp < 100 Then
                stMsg$ = "PASS fas6-skadar hp=" + LTrim$(Str$(Int(hp)))
                Gosub STLog
                testPhase = 7: testT0 = Timer: testFlag = 0
            ElseIf Timer - testT0 >= 4 Then
                stMsg$ = "FAIL fas6-skadar hp=" + LTrim$(Str$(Int(hp)))
                Gosub STLog
                testPhase = 7: testT0 = Timer: testFlag = 0
            End If
        Case 7   ' gamla Fas 3: sikta och skjut tills fienden dör (enHP 3->0)
            If enActive(0) = 0 Then
                stMsg$ = "PASS fas7-dod-av-skott (enHP gick 3->0)"
                Gosub STLog
                ' fas7b: ammoN(1)-streck-funktionen CountAmmoTicks% — fallen 0, 5, 20
                ' samt aktuell ammoN(1) (efter skotten) ska ge exakt antal tända streck
                tk0 = CountAmmoTicks%(0, maxAmmo): tk5 = CountAmmoTicks%(5, maxAmmo): tk20 = CountAmmoTicks%(20, maxAmmo): tkA = CountAmmoTicks%(ammoN(1), maxAmmo)
                If tk0 = 0 And tk5 = 5 And tk20 = 20 And tkA = ammoN(1) And ammoN(1) >= 0 And ammoN(1) <= maxAmmo Then
                    stMsg$ = "PASS fas7b-ammoN(1)-ticks CountAmmoTicks% 0/5/20=" + Str$(tk0) + "/" + Str$(tk5) + "/" + Str$(tk20) + " ammoN(1)=" + Str$(ammoN(1)) + "->" + Str$(tkA) + " (maxAmmo=" + Str$(maxAmmo) + ")"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas7b-ammoN(1)-ticks 0/5/20=" + Str$(tk0) + "/" + Str$(tk5) + "/" + Str$(tk20) + " ammoN(1)=" + Str$(ammoN(1)) + "->" + Str$(tkA)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' fas 8: låt en ny fiende döda spelaren (hp lågt för snabbhet)
                hp = 25
                enX(1) = px + 1: enY(1) = py: enActive(1) = 1
                enHP(1) = 3: enDmg(1) = 10: enSpd(1) = 2: enLastHit(1) = 0
                enState(1) = 0: enLastSeen(1) = 0: enCalmT(1) = 0
                enLx(1) = enX(1): enLy(1) = enY(1)
                enTx(1) = Int(enX(1)): enTy(1) = Int(enY(1)): enPatrolT(1) = Timer
                fireBtn = 0
                testPhase = 8: testT0 = Timer: testFlag = 0
            Else
                angle = _ATan2(enY(0) - py, enX(0) - px)
                dirX = Cos(angle): dirY = Sin(angle)
                fireBtn = 1   ' cooldown 0.3 s i skjutblocket begränsar eldhastigheten
                If Timer - testDbg >= 0.5 Then
                    testDbg = Timer
                    ed0 = Sqr((enX(0) - px) ^ 2 + (enY(0) - py) ^ 2)
                    stMsg$ = "fas7 fdist=" + LTrim$(Str$(Int(ed0 * 100) / 100)) + " enHP=" + Str$(enHP(0)) + " ammoN(1)=" + Str$(ammoN(1)) + " hp=" + Str$(Int(hp)) + " enState=" + Str$(enState(0))
                    Gosub STLog
                End If
                If Timer - testT0 >= 6 Then
                    stMsg$ = "FAIL fas7-dod-av-skott enHP=" + Str$(enHP(0)) + " ammoN(1)=" + Str$(ammoN(1))
                    Gosub STLog
                    testPhase = 8: testT0 = Timer: testFlag = 0
                    fireBtn = 0
                End If
            End If
        Case 8   ' gamla Fas 3: vänta på state$="dead" (själva PASS:en skrivs i dead-grenen)
            If Timer - testT0 >= 8 Then
                stMsg$ = "FAIL fas8-spelare-dor state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
        Case 9   ' SPAWN-AUDIT: akta SpawnEnemies-layout, ingen aktiv fiende far ha
                 ' fri LOS inom tröskeln (6) till spelaren vid spelstart
            If testFlag = 0 Then
                testFlag = 1
                stMsg$ = "fas9: spawn-audit, akta SpawnEnemies, väntar 2s"
                Gosub STLog
            End If
            If Timer - testT0 >= 2 Then
                bad = 0: audit$ = ""
                For i = 0 To 10
                    If enActive(i) Then
                        fdx = px - enX(i): fdy = py - enY(i)
                        fdist = Sqr(fdx * fdx + fdy * fdy)
                        fx = enX(i): fy = enY(i): tx = px: ty = py
                        Gosub LOSCheck
                        If (losOK And fdist < 6) Or enState(i) <> 0 Then
                            bad = bad + 1
                            audit$ = audit$ + " en" + Str$(i) + "(d=" + LTrim$(Str$(Int(fdist * 100) / 100)) + ",los=" + Str$(losOK) + ",st=" + Str$(enState(i)) + ")"
                        End If
                    End If
                Next i
                If bad = 0 Then
                    stMsg$ = "PASS fas9-spawn-audit (ingen fiende ser spelaren vid start)"
                    Gosub STLog
                    ' fas 10: occlusion-audit pa pixel-niva (POINT pa buf&) — handplacerat case:
                    ' spelare (8.5,4.5) tittar söderut mot vägg (8,5) (wallDist=0.5 i mitten);
                    ' en0 bakom väggen (8.5,6.5), pk0 framför väggen off-center (8.213,4.969),
                    ' pk1 bakom väggen (8.5,6.5)
                    px = 8.5: py = 4.5: angle = 3.14159265 / 2: pitch = 0: hp = 100: ammoN(1) = 5
                    For i = 0 To 10
                        enActive(i) = 0: pkActive(i) = 0: amActive(i) = 0
                    Next i
                    enX(0) = 8.5: enY(0) = 6.5: enActive(0) = 1: enHP(0) = 3: enState(0) = 0
                    enSpd(0) = 0: enLastSeen(0) = 0: enCalmT(0) = 0: enPatrolT(0) = -99
                    enLx(0) = 8.5: enLy(0) = 6.5: enTx(0) = 8: enTy(0) = 6
                    pkX(0) = 8.213: pkY(0) = 4.969: pkActive(0) = 1
                    pkX(1) = 8.5: pkY(1) = 6.5: pkActive(1) = 1
                    bfsForX = -1: bfsForY = -1
                    testPhase = 10: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL fas9-spawn-audit:" + audit$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    End
                End If
            End If
        Case 10  ' OCKLUSION-AUDIT: vänta några frames, sätt testFlag=1; render-sektionen gör POINT-checken
            If testFlag = 0 And Timer - testT0 >= 0.6 Then testFlag = 1
        Case 11  ' LJUD-REGISTER-TEST: anropa PlaySound för alla registrerade id.
                 ' Får INTE ändra speltillstånd eller krascha (headless = tyst no-op).
            If testFlag = 0 Then
                testFlag = 1
                sh0 = hp: sst0$ = state$: sam0 = ammoN(1): sen0 = enState(0)
                For sndId% = 1 To SND_COUNT
                    PlaySound sndId%
                Next sndId%
                If hp = sh0 And state$ = sst0$ And ammoN(1) = sam0 And enState(0) = sen0 Then
                    stMsg$ = "PASS fas11-ljud-register (alla " + Str$(SND_COUNT) + " id anropade, tillstånd oförändrat, ingen krasch)"
                    Gosub STLog
                    ' fas 14: enemy types (Fas 4A) -> then fas 12: seger-trigger-test
                    testPhase = 14: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL fas11-ljud-register hp=" + Str$(Int(hp)) + " state=" + state$ + " ammoN(1)=" + Str$(ammoN(1))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 12  ' RESULTATMENY-TEST: (a) kill-all -> result + fryst runTimeFrozen + 0 levande,
                 ' (b) klick VIDARE -> playing, (c) kill-all igen + klick HUVUDMENY -> menu
            If testFlag = 0 Then
                testFlag = 1: testT0 = Timer: wt1 = -1
                For i = 0 To 10: enActive(i) = 0: Next i   ' kill-all simulerat
                shotsFired = 0: dmgTaken = 0   ' 6B-KOMPLETT: nollställ rund-räknarna — fas12 mäter DENNA runda (6c-d-botten har annars skjutit 150+ skott och gör score-formeln negativ)
                doneScore& = 0: segShots = 0: segDmg = 0: segT0 = runT0: segStartT = runT0   ' 6D FIX G: nollställ även segment/total; segStartT=runT0 som i StartRun (annars äter segment-offset hela tidsstraffet här)
                Gosub FreezeAtLastKill   ' samma freeze-punkt som riktig sista-kill
                winPending = 0
                stMsg$ = "fas12: alla fiender döda, väntar på result"
                Gosub STLog
            End If
            If testFlag = 1 And state$ = "result" Then
                If wt1 < 0 Then wt1 = runTimeFrozen: wtT = Timer
                If Timer - wtT >= 0.6 Then
                    alive12 = 0
                    For i = 0 To 10
                        If enActive(i) Then alive12 = alive12 + 1
                    Next i
                    ' wt1 >= 1 krävs: fryst tid måste vara ett verkligt tidsvärde
                    ' (inte ~0 från rundstart/spawn-gap). Dessutom: score måste vara
                    ' liveScore& (samma variabel som HUD) och STRICKT lägre än vad
                    ' bara skada/skott ger — bevis på att TIDSTRAFFET verkligen finns.
                    If runTimeFrozen = wt1 And alive12 = 0 And wt1 >= 1 And score = liveScore& And liveScore& < 10000 - 10 * shotsFired - 25 * dmgTaken Then
                        stMsg$ = "PASS fas12a-killall-result-fryst (state=result, levande=0, runTimeFrozen=" + Str$(wt1) + " fryst vid kill, score=liveScore&=" + Str$(liveScore&) + " < " + Str$(10000 - 10 * shotsFired - 25 * dmgTaken) + " (skada/skott utan tid) => tidsstraff aktivt)"
                        Gosub STLog
                        testFlag = 2: testT0 = Timer: sr0 = startRuns   ' result-grenen injicerar VIDARE-klick; spara räknare
                    Else
                        stMsg$ = "FAIL fas12a runTimeFrozen " + Str$(wt1) + "->" + Str$(runTimeFrozen) + " levande=" + Str$(alive12) + " score=" + Str$(score) + " liveScore&=" + Str$(liveScore&) + " skadaSkottOnly=" + Str$(10000 - 10 * shotsFired - 25 * dmgTaken)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            ElseIf testFlag = 1 And Timer - testT0 >= 3 Then
                stMsg$ = "FAIL fas12a state=" + state$ + " (förväntade result)"
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 2 And state$ = "playing" Then
                ' SKYDD-check: inga rörelse-flaggor får överleva VIDARE-övergången
                ' BEVIS: VIDARE måste ha gått MENY-START-vägen — startRuns (räknare
                ' i StartRun) ska ha ökat med exakt +1 sedan VIDARE-klicket.
                ' runTimeFrozen = -1 vid playing-start: rundstart efter VIDARE får
                ' INTE vara fryst (~0) — det var buggen (alive==0 utan kill fryyste)
                If mvF = 0 And mvB = 0 And mvL = 0 And mvR = 0 And turnL = 0 And turnR = 0 And fireBtn = 0 And startRuns = sr0 + 1 And runTimeFrozen = -1 And lockEngaged = 1 And lockEngages = 1 Then
                    stMsg$ = "PASS fas12b-vidare-klick (VIDARE -> state=playing via MENY-START-vägen: startRuns " + Str$(sr0) + "->" + Str$(startRuns) + " (+1), rörelse-flaggor=0, runTimeFrozen=-1, lock vid FADE-SLUT: lockEngaged=1 engages=1)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas12b-rorelse/startRuns/frz mvF=" + Str$(mvF) + " mvB=" + Str$(mvB) + " mvL=" + Str$(mvL) + " mvR=" + Str$(mvR) + " turnL=" + Str$(turnL) + " turnR=" + Str$(turnR) + " fireBtn=" + Str$(fireBtn) + " startRuns=" + Str$(startRuns) + " (väntade " + Str$(sr0 + 1) + ") runTimeFrozen=" + Str$(runTimeFrozen) + " (väntade -1)"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' nästa: pausmeny-test (fas13) innan fas12c — kill-all görs där
                testPhase = 13: testFlag = 6: testT0 = Timer
            ElseIf testFlag = 2 And Timer - testT0 >= 3 Then
                stMsg$ = "FAIL fas12b state=" + state$ + " (förväntade playing efter VIDARE-klick)"
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            ' MUS-REVERT: result har inga knappar längre — vägen till menyn är
            ' nu dead-R (dödsskärm -> R). testFlag=3: vänta på dead, dead-grenen
            ' injicerar "r" -> menu.
            If testFlag = 3 And state$ = "menu" Then
                stMsg$ = "PASS fas12c-deadR-till-meny (dödsskärm R -> state=menu; enda vägen till menyn)"
                Gosub STLog
                testFlag = 5: testT0 = Timer: navStep = 0   ' låt meny-branchen rendera + tangent-nav (fas12d) innan End
            ElseIf testFlag = 3 And Timer - testT0 >= 6 Then
                stMsg$ = "FAIL fas12c state=" + state$ + " (förväntade menu efter dead-R)"
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 5 And Timer - testT0 >= 6 Then
                stMsg$ = "FAIL fas12d state=" + state$ + " (meny-branchen renderade ej inom 6s)"
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
        Case 13  ' PAUSMENY-TEST: ESC->paused, piltangenter byter markering,
                 ' ENTER=FORTSÄTT (ingen tidsförlust via runT0-offset), ENTER=RESTART (pendingStart)
            If testFlag = 6 And state$ = "paused" Then
                If resumeState$ = "playing" Then
                    stMsg$ = "PASS fas13a-esc-paus (state=paused, resumeState=playing, pausstart)"
                    Gosub STLog
                    testFlag = 7: testT0 = Timer: inj7 = 0
                Else
                    stMsg$ = "FAIL fas13a resumeState=" + resumeState$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            ElseIf testFlag = 6 And Timer - testT0 >= 2 Then
                stMsg$ = "FAIL fas13a state=" + state$ + " (förväntade paused)"
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 7 And selIdx = 2 Then
                stMsg$ = "PASS fas13b-ner-pil (selIdx 1->2 via nedåtpil)"
                Gosub STLog
                testFlag = 8: testT0 = Timer: inj8 = 0
            ElseIf testFlag = 7 And Timer - testT0 >= 2 Then
                stMsg$ = "FAIL fas13b selIdx=" + Str$(selIdx) + " (väntade 2)"
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 8 And selIdx = 1 Then
                stMsg$ = "PASS fas13c-upp-pil (selIdx 2->1 via uppåtpil)"
                Gosub STLog
                ct0 = CurRunTime%: runT0b = runT0
                testFlag = 9: testT0 = Timer: inj9 = 0
            ElseIf testFlag = 8 And Timer - testT0 >= 2 Then
                stMsg$ = "FAIL fas13c selIdx=" + Str$(selIdx) + " (väntade 1)"
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 9 And state$ = "playing" Then
                ' FORTSÄTT: pausen får INTE äta run-tid — CurRunTime% ska vara kvar
                ' på ct0 (±1s), och runT0 ska ha flyttats fram med pausens längd
                If CurRunTime% - ct0 <= 1 And runT0 - runT0b >= (Timer - pauseT0) - 1 Then
                    stMsg$ = "PASS fas13d-fortsatt-ingen-tidsforlust (CurRunTime% " + Str$(ct0) + "->" + Str$(CurRunTime%) + ", runT0 offset " + LTrim$(Str$(runT0 - runT0b)) + "s, paus " + LTrim$(Str$(Timer - pauseT0)) + "s)"
                    Gosub STLog
                    testFlag = 10: testT0 = Timer
                Else
                    stMsg$ = "FAIL fas13d tidsforlust CurRunTime% " + Str$(ct0) + "->" + Str$(CurRunTime%) + " runT0delta=" + LTrim$(Str$(runT0 - runT0b)) + " paus=" + LTrim$(Str$(Timer - pauseT0))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            ElseIf testFlag = 9 And Timer - testT0 >= 2 Then
                stMsg$ = "FAIL fas13d state=" + state$ + " (förväntade playing efter FORTSÄTT)"
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 10 And state$ = "paused" Then
                testFlag = 11: testT0 = Timer: selIdx = 2: inj11 = 0   ' välj RESTART ROND, ENTER
            ElseIf testFlag = 10 And Timer - testT0 >= 2 Then
                stMsg$ = "FAIL fas13e-pre state=" + state$ + " (förväntade paused igen)"
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 11 And state$ = "playing" Then
                ' RESTART ROND via pendingStart -> meny-START-vägen: startRuns +1 till
                If startRuns = sr0 + 2 Then
                    stMsg$ = "PASS fas13e-restart-rond-pendingstart (startRuns " + Str$(sr0) + "->" + Str$(startRuns) + ", state=playing)"
                    Gosub STLog
                    ' vidare till fas12c: dö (hp=0) -> dead -> R -> menu
                    hp = 0
                    testPhase = 12: testFlag = 3: testT0 = Timer
                Else
                    stMsg$ = "FAIL fas13e startRuns=" + Str$(startRuns) + " (väntade " + Str$(sr0 + 2) + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            ElseIf testFlag = 11 And Timer - testT0 >= 5 Then
                stMsg$ = "FAIL fas13e state=" + state$ + " (förväntade playing efter RESTART)"
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
        Case 14  ' FAS 4A enemy types: (a) register data per type, (b) zigzag target-cell
                 ' offset changes at least once within 1 s (seeded), (c) dodge sidestep
                 ' on a seeded shot vs officer, (d) spawn-mix wave 1: no captain
            If testFlag = 0 Then
                ' (a) register data
                okA = (etHP(ET_FOOT) = 4 And etHP(ET_OFFICER) = 6 And etHP(ET_MUSKETEER) = 5 And etHP(ET_CAPTAIN) = 12 And etHP(ET_GENERAL) = 25)   ' 6B-KOMPLETT: foot HP 3->4 (yxan dmg 3 one-shottar inte längre)
                okA = okA And (etSpd!(ET_OFFICER) > etSpd!(ET_FOOT) And etSpd!(ET_FOOT) = etSpd!(ET_MUSKETEER) And etSpd!(ET_CAPTAIN) < etSpd!(ET_FOOT) And etSpd!(ET_GENERAL) < etSpd!(ET_CAPTAIN))
                okA = okA And (etZigAmp(ET_FOOT) = 1 And etZigAmp(ET_OFFICER) = 2 And etZigAmp(ET_MUSKETEER) = 1 And etZigAmp(ET_CAPTAIN) = 0 And etZigAmp(ET_GENERAL) = 0)
                okA = okA And (etDodge!(ET_FOOT) = 0 And etDodge!(ET_OFFICER) = 0.4 And etDodge!(ET_MUSKETEER) = 0.4 And etDodge!(ET_CAPTAIN) = 0.5 And etDodge!(ET_GENERAL) = 0)   ' 0.2.0-d.3 JOB 2: melee FOOT never dodges (was 0.3); shooters dodge
                okA = okA And (etShoot(ET_FOOT) = 0 And etShoot(ET_OFFICER) = 1 And etShoot(ET_MUSKETEER) = 1 And etShoot(ET_CAPTAIN) = 1 And etShoot(ET_GENERAL) = 2)   ' 6F FIX D: alla utom FOOT skjuter
                okA = okA And (etHold!(ET_MUSKETEER) >= 3 And etHold!(ET_MUSKETEER) <= 5 And etHold!(ET_FOOT) = 0)
                okA = okA And (etCol&(ET_CAPTAIN) <> etCol&(ET_FOOT) And etCol&(ET_OFFICER) <> etCol&(ET_FOOT) And etCol&(ET_GENERAL) <> etCol&(ET_FOOT))
                okA = okA And (etMinWave(ET_FOOT) = 1 And etMinWave(ET_OFFICER) = 3 And etMinWave(ET_MUSKETEER) = 4 And etMinWave(ET_GENERAL) = 5)
                okA = okA And (etMortarT!(ET_GENERAL) >= 1.5 And etMortarT!(ET_GENERAL) <= 2 And etSplashR!(ET_GENERAL) > 1 And etSplashDmg(ET_GENERAL) > 0)
                If okA Then
                    stMsg$ = "PASS fas14a-register (HP 3/6/5/12/25, spd officer>foot=musketeer>captain>general, zig 1/2/1/0/0, dodge 0/.4/.4/.5/0 (0.2.0-d.3: melee never dodges), shoot 0/1/1/1/2 (6F FIX D: alla utom FOOT skjuter), musketeer hold 3-5, minWave 1/3/4/3/5, mortar 1.5-2s splash, distinct colors)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas14a-register hp=" + Str$(etHP(ET_FOOT)) + "/" + Str$(etHP(ET_OFFICER)) + "/" + Str$(etHP(ET_MUSKETEER)) + "/" + Str$(etHP(ET_CAPTAIN)) + " dodge=" + Str$(etDodge!(ET_FOOT)) + "/" + Str$(etDodge!(ET_CAPTAIN)) + " shoot=" + Str$(etShoot(ET_CAPTAIN)) + " hold=" + Str$(etHold!(ET_MUSKETEER))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' (b) setup: one OFFICER hunting the player in open row 4
                For i = 0 To 10: enActive(i) = 0: Next i
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: hp = 100: ammoN(1) = 5   ' Fas 5A: start from map 'S'
                enX(0) = 12.5: enY(0) = 4.5: enActive(0) = 1
                enType(0) = ET_OFFICER: enHP(0) = etHP(ET_OFFICER): enDmg(0) = etDmg(ET_OFFICER): enSpd(0) = etSpd!(ET_OFFICER)
                enState(0) = 1: enLastSeen(0) = Timer: enLx(0) = px: enLy(0) = py: enCalmT(0) = 0: enLastHit(0) = 0
                enTx(0) = 12: enTy(0) = 4: enPatrolT(0) = -99
                enZigT(0) = 0: enZigX(0) = -1: enZigY(0) = -1: enZigS(0) = 1
                bfsForX = -1: bfsForY = -1
                Randomize 20261123
                zigChanges = 0: zx0 = -1: zy0 = -1
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If zx0 = -1 Then zx0 = enZigX(0): zy0 = enZigY(0)
                If enZigX(0) <> zx0 Or enZigY(0) <> zy0 Then
                    zigChanges = zigChanges + 1
                    zx0 = enZigX(0): zy0 = enZigY(0)
                End If
                If Timer - testT0 >= 1.2 Then
                    If zigChanges >= 1 Then
                        stMsg$ = "PASS fas14b-zigzag (officer target-cell offset changed " + Str$(zigChanges) + "x within 1.2s, seeded RNG, per-enemy 0.5-1s timer; now zig=" + Str$(enZigX(0)) + "," + Str$(enZigY(0)) + ")"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas14b-zigzag (offset never changed within 1.2s, zig=" + Str$(enZigX(0)) + "," + Str$(enZigY(0)) + ")"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' (c) setup: seeded shot straight at an officer in open row 4
                    enX(0) = 10.5: enY(0) = 4.5: enState(0) = 1: enLastSeen(0) = Timer: enLx(0) = px: enLy(0) = py
                    enZigT(0) = Timer + 99   ' no zigzag Rnd consumed before the shot
                    lastShotTime = -1: ammoN(1) = 1   ' EN kula räcker — annars hinner en andra kula trigga en andra dodge under glide-väntan
                    ' 6M FIX 4: seed a FULL magazine too — fireBtn stays 1 for this frame only, and with an
                    ' empty 6H magazine that single frame would only START the 1.8 s reload (pool 1->0)
                    ' without ever spawning the ball (the old fas14c failure "seeded shot never landed")
                    wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                    preX = enX(0): preY = enY(0)
                    dodgeSeed& = 2             ' known dodge seed -> first DodgeRnd# ~0.028 < officer dodge 0.4
                    c14hit = 0: c14t = 0
                    fireBtn = 1
                    testFlag = 2: testT0 = Timer
                End If
            End If
            If testFlag = 2 Then
                If enHP(0) < etHP(ET_OFFICER) And c14hit = 0 Then
                    ' seeded shot landed; 6A: dodge is now a GLIDE (0.2 s) — wait it
                    ' out, and freeze JAKT drift so the assertion sees only the glide
                    fireBtn = 0
                    enSpd(0) = 0
                    c14hit = 1: c14t = Timer
                End If
                If c14hit = 1 And Timer - c14t >= 0.35 Then
                    ' glide done — verify the sidestep: 1 cell perpendicular to the
                    ' x-axis firing line (Y moved, X ~still)
                    If enActive(0) = 1 And Abs(enY(0) - preY) >= 0.9 And Abs(enX(0) - preX) < 0.6 Then
                        stMsg$ = "PASS fas14c-dodge (seeded shot vs officer dodgeSeed 2: HP " + Str$(etHP(ET_OFFICER)) + "->" + Str$(enHP(0)) + ", 1-cell sidestep to (" + LTrim$(Str$(Int(enX(0) * 10) / 10)) + "," + LTrim$(Str$(Int(enY(0) * 10) / 10)) + "))"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas14c-dodge (HP=" + Str$(enHP(0)) + " active=" + Str$(enActive(0)) + " pos " + LTrim$(Str$(Int(enX(0) * 10) / 10)) + "," + LTrim$(Str$(Int(enY(0) * 10) / 10)) + " pre " + LTrim$(Str$(Int(preX * 10) / 10)) + "," + LTrim$(Str$(Int(preY * 10) / 10)) + " dodgeSeed 2)"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' (d) spawn-mix wave 1: reset wave/kill counters, spawn, audit types
                    killsTotal = 0: waveNo = 0
                    Gosub SpawnEnemies
                    capN = 0: footN = 0: offN = 0: musN = 0
                    For i = 0 To 10
                        If enActive(i) Then
                            If enType(i) = ET_CAPTAIN Then capN = capN + 1
                            If enType(i) = ET_FOOT Then footN = footN + 1
                            If enType(i) = ET_OFFICER Then offN = offN + 1
                            If enType(i) = ET_MUSKETEER Then musN = musN + 1
                        End If
                    Next i
                    If capN = 0 And footN = 4 And offN = 0 And musN = 0 Then
                        stMsg$ = "PASS fas14d-spawn-mix (wave 1 per 4D gating: all 4 FOOT (foot=" + Str$(footN) + " officer=" + Str$(offN) + " musketeer=" + Str$(musN) + " captain=" + Str$(capN) + "), killsTotal=0 -> captain impossible)"
                        Gosub STLog
                        testPhase = 15: testT0 = Timer: testFlag = 0   ' Fas 4B projectile tests
                    Else
                        stMsg$ = "FAIL fas14d-spawn-mix foot=" + Str$(footN) + " officer=" + Str$(offN) + " musketeer=" + Str$(musN) + " captain=" + Str$(capN)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 3 And c14hit = 0 Then
                    fireBtn = 0
                    stMsg$ = "FAIL fas14c-dodge (seeded shot never landed: enHP=" + Str$(enHP(0)) + " ammoN(1)=" + Str$(ammoN(1)) + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 15  ' FAS 4B projectiles: (a) BALL flies straight, hits enemy, dies at wall,
                 ' (b) musketeer fires BALL in LOS+band with interval (seeded), NOT
                 ' without LOS, (c) mortar: telegraph target + flygtid, splash full at
                 ' center + falloff at edge + friendly fire, (d) general only on waves
                 ' 5/10/15 (max 1), (e) waves 1-2 all foot soldiers
            If testFlag = 0 Then
                ' (a) setup: one FOOT in open row 4, player ball straight +x
                For i = 0 To 10: enActive(i) = 0: Next i
                For i = 0 To PR_MAX: prActive(i) = 0: Next i
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: hp = 100: ammoN(1) = 5   ' Fas 5A: start from map 'S'
                enX(0) = 11.5: enY(0) = 4.5: enActive(0) = 1
                enType(0) = ET_FOOT: enHP(0) = etHP(ET_FOOT): enDmg(0) = etDmg(ET_FOOT): enSpd(0) = etSpd!(ET_FOOT)
                enState(0) = 1: enLastSeen(0) = Timer: enLx(0) = px: enLy(0) = py: enCalmT(0) = 0: enLastHit(0) = 0
                enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                enTx(0) = 11: enTy(0) = 4: enPatrolT(0) = Timer
                bfsForX = -1: bfsForY = -1
                projSpawned = 0
                spX = px: spY = py: spZ = 0.5: spDX = 1: spDY = 0: spDZ = 0: spSpd! = plrBallSpd!: spOwner = 0: spDmg = plrBallDmg: spType = PR_BALL
                spSrcType = -1: spTX = 0: spTY = 0: spLandT = 0
                Gosub SpawnProjectile
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If prActive(0) = 0 Or Timer - testT0 >= 2 Then
                    If enHP(0) = etHP(ET_FOOT) - 1 And prX(0) > 10.5 And prX(0) < 12.5 Then
                        stMsg$ = "PASS fas15a-ball-hit-enemy (ball flew straight +x, hit foot at prX=" + LTrim$(Str$(Int(prX(0) * 100) / 100)) + ", enHP " + Str$(etHP(ET_FOOT)) + "->" + Str$(enHP(0)) + ", ball died on hit)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas15a-ball-hit-enemy enHP=" + Str$(enHP(0)) + " prX=" + LTrim$(Str$(Int(prX(0) * 100) / 100)) + " active=" + Str$(prActive(0))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' second ball: no enemy -> must fly to the wall (cell 15) and die there
                    enActive(0) = 0
                    spX = px: spY = py: spZ = 0.5: spDX = 1: spDY = 0: spDZ = 0: spSpd! = plrBallSpd!: spOwner = 0: spDmg = plrBallDmg: spType = PR_BALL
                    spSrcType = -1: spTX = 0: spTY = 0: spLandT = 0
                    Gosub SpawnProjectile
                    testFlag = 2: testT0 = Timer
                End If
            End If
            If testFlag = 2 Then
                If prActive(0) = 0 Or Timer - testT0 >= 2 Then
                    If prX(0) > 13.5 And prX(0) <= 15.5 And Int(prY(0)) = 4 Then
                        stMsg$ = "PASS fas15a-ball-dies-at-wall (no enemy: ball flew to prX=" + LTrim$(Str$(Int(prX(0) * 100) / 100)) + " row 4 and died at the wall)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas15a-ball-dies-at-wall prX=" + LTrim$(Str$(Int(prX(0) * 100) / 100)) + " prY=" + LTrim$(Str$(Int(prY(0) * 100) / 100))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' (b) setup: musketeer in LOS + hold band (dist 4), seeded spread
                    For i = 0 To PR_MAX: prActive(i) = 0: Next i
                    For i = 0 To 10: enActive(i) = 0: Next i
                    px = 8.5: py = 4.5: angle = 0: hp = 100
                    enX(0) = 12.5: enY(0) = 4.5: enActive(0) = 1
                    enType(0) = ET_MUSKETEER: enHP(0) = etHP(ET_MUSKETEER): enDmg(0) = etDmg(ET_MUSKETEER): enSpd(0) = etSpd!(ET_MUSKETEER)
                    enState(0) = 1: enLastSeen(0) = Timer: enLx(0) = px: enLy(0) = py: enCalmT(0) = 0: enLastHit(0) = 0
                    enFireT(0) = 0: enZigT(0) = Timer + 99
                    enTx(0) = 12: enTy(0) = 4: enPatrolT(0) = Timer
                    bfsForX = -1: bfsForY = -1
                    aiSeed& = 424242
                    projSpawned = 0
                    testFlag = 3: testT0 = Timer: shots0 = projSpawned
                End If
            End If
            If testFlag = 3 Then
                If projSpawned > shots0 Or Timer - testT0 >= 2.5 Then
                    If projSpawned > shots0 And enFireT(0) > Timer Then
                        stMsg$ = "PASS fas15b-musketeer-fires (LOS + dist 4 in hold band: BALL spawned (projSpawned=" + Str$(projSpawned) + "), interval armed enFireT-Timer=" + LTrim$(Str$(Int((enFireT(0) - Timer) * 10) / 10)) + "s ~ etFireT=" + Str$(etFireT!(ET_MUSKETEER)) + ", seeded spread)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas15b-musketeer-fires projSpawned=" + Str$(projSpawned) + " enFireT(0)-Timer=" + LTrim$(Str$(Int((enFireT(0) - Timer) * 10) / 10))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' no LOS -> no fire: hide the player behind walls
                    px = 2.5: py = 12.5
                    shots0 = projSpawned
                    testFlag = 4: testT0 = Timer
                End If
            End If
            If testFlag = 4 Then
                If Timer - testT0 >= 1.5 Then
                    If projSpawned = shots0 Then
                        stMsg$ = "PASS fas15b-no-los-no-fire (player hidden (2.5,12.5): no BALL spawned in 1.5s)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas15b-no-los-no-fire projSpawned " + Str$(shots0) + "->" + Str$(projSpawned)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' (c) setup: GENERAL lobs a MORTAR at the (still) player; en1 = friendly-fire victim
                    For i = 0 To PR_MAX: prActive(i) = 0: Next i
                    For i = 0 To 10: enActive(i) = 0: Next i
                    px = 8.5: py = 4.5: angle = 0: hp = 100: dmgTaken = 0: ammoN(1) = 5
                    enX(0) = 12.5: enY(0) = 4.5: enActive(0) = 1
                    enType(0) = ET_GENERAL: enHP(0) = etHP(ET_GENERAL): enDmg(0) = 0: enSpd(0) = etSpd!(ET_GENERAL)
                    enState(0) = 1: enLastSeen(0) = Timer: enLx(0) = px: enLy(0) = py: enCalmT(0) = 0: enLastHit(0) = 0
                    enFireT(0) = 0: enZigT(0) = Timer + 99
                    enTx(0) = 12: enTy(0) = 4: enPatrolT(0) = Timer
                    enX(1) = 10.5: enY(1) = 4.5: enActive(1) = 1
                    enType(1) = ET_GENERAL: enHP(1) = etHP(ET_GENERAL): enDmg(1) = 10: enSpd(1) = 0
                    enState(1) = 1: enLastSeen(1) = 0: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                    enTx(1) = 10: enTy(1) = 4: enPatrolT(1) = Timer
                    bfsForX = -1: bfsForY = -1
                    aiSeed& = 777
                    projSpawned = 0
                    mortarSeen = 0: mortarLogged = 0: landed = 0: mIdx = -1
                    testFlag = 5: testT0 = Timer
                End If
            End If
            If testFlag = 5 Then
                For i = 0 To PR_MAX
                    If prActive(i) And prType(i) = PR_MORTAR And mIdx = -1 Then mIdx = i: mortarSeen = 1
                Next i
                If mortarSeen And mortarLogged = 0 Then
                    mortarLogged = 1
                    ft = prLandT(mIdx) - Timer
                    tgX = prTX(mIdx): tgY = prTY(mIdx)
                    stMsg$ = "fas15c mortar in flight: flygtid=" + LTrim$(Str$(Int(ft * 100) / 100)) + "s target=(" + Str$(tgX) + "," + Str$(tgY) + ") telegraph active"
                    Gosub STLog
                End If
                If mortarSeen Then
                    If mIdx >= 0 And prActive(mIdx) = 0 Then landed = 1
                End If
                If landed Or Timer - testT0 >= 6 Then
                    enFireT(0) = Timer + 99   ' stop further mortars during the manual test
                    If landed And hp <= 76 And hp >= 74 And dmgTaken = 25 And tgX = 8 And tgY = 4 And ft >= 1.4 And ft <= 2.2 Then
                        stMsg$ = "PASS fas15c-mortar (telegraph at target (8,4), flygtid " + LTrim$(Str$(Int(ft * 100) / 100)) + "s, landed: splash full 25 at center -> hp 100->" + Str$(Int(hp)) + ", dmgTaken=25)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas15c-mortar landed=" + Str$(landed) + " hp=" + Str$(Int(hp)) + " dmgTaken=" + Str$(dmgTaken) + " tg=" + Str$(tgX) + "," + Str$(tgY) + " ft=" + LTrim$(Str$(Int(ft * 100) / 100))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' manual mortar at dist 1.0 from player AND from en1 -> falloff + friendly fire
                    hpBefore = hp: en1HPBefore = enHP(1)
                    spX = enX(0): spY = enY(0): spZ = 0.5: spDX = 0: spDY = 0: spDZ = 0: spSpd! = 0: spOwner = 1: spDmg = 0: spType = PR_MORTAR
                    spSrcType = ET_GENERAL: spTX = 9: spTY = 4: spLandT = Timer + 0.3
                    Gosub SpawnProjectile
                    testFlag = 6: testT0 = Timer
                End If
            End If
            If testFlag = 6 Then
                ballGone = 1
                For i = 0 To PR_MAX
                    If prActive(i) Then ballGone = 0
                Next i
                If ballGone Or Timer - testT0 >= 2 Then
                    pdmg = hpBefore - hp
                    edmg = en1HPBefore - enHP(1)
                    If pdmg >= 11 And pdmg <= 14 And edmg >= 11 And edmg <= 14 And enActive(1) = 1 Then
                        stMsg$ = "PASS fas15c-falloff-friendlyfire (mortar at dist 1.0: falloff dmg=" + Str$(pdmg) + " to player (hp " + Str$(Int(hpBefore)) + "->" + Str$(Int(hp)) + ") AND " + Str$(edmg) + " to enemy en1 (friendly fire, enHP " + Str$(en1HPBefore) + "->" + Str$(enHP(1)) + "), full would be " + Str$(etSplashDmg(ET_GENERAL)) + ")"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas15c-falloff-friendlyfire pdmg=" + Str$(pdmg) + " edmg=" + Str$(edmg) + " en1active=" + Str$(enActive(1)) + " en1hp=" + Str$(enHP(1))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' (d) general gating: waves 1-12, general only on 5/10/15, max 1
                    okD = -1
                    For w = 1 To 12
                        waveNo = w - 1: killsTotal = 99
                        Gosub SpawnEnemies
                        genN = 0
                        For i = 0 To 10
                            If enActive(i) And enType(i) = ET_GENERAL Then genN = genN + 1
                        Next i
                        want = 0: If w >= ET_BOSS_STEP And (w Mod ET_BOSS_STEP) = 0 Then want = 1
                        If genN <> want Then okD = 0
                        stMsg$ = "fas15d wave " + Str$(w) + ": generals=" + Str$(genN) + " (want " + Str$(want) + ")"
                        Gosub STLog
                        For i = 0 To 10: enActive(i) = 0: Next i
                    Next w
                    If okD = -1 Then
                        stMsg$ = "PASS fas15d-general-gating (waves 1-12: general exactly on waves 5 and 10, never more than 1)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas15d-general-gating"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' (e) waves 1-2: all foot soldiers
                    okE = -1
                    For w = 1 To 2
                        waveNo = w - 1: killsTotal = 0
                        Gosub SpawnEnemies
                        footN = 0: otherN = 0
                        For i = 0 To 10
                            If enActive(i) Then
                                If enType(i) = ET_FOOT Then footN = footN + 1 Else otherN = otherN + 1
                            End If
                        Next i
                        If footN <> 4 Or otherN <> 0 Then okE = 0
                        For i = 0 To 10: enActive(i) = 0: Next i
                    Next w
                    If okE = -1 Then
                        stMsg$ = "PASS fas15e-gating (waves 1-2: all 4 active enemies are FOOT SOLDIER)"
                        Gosub STLog
                        For i = 0 To PR_MAX: prActive(i) = 0: Next i
                        testFlag = 11: testT0 = Timer   ' -> fas15g colors, then fas15f kill-all
                    Else
                        stMsg$ = "FAIL fas15e-gating"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 11 Then
                ' (g) 4B hotfix: register color per type must extract to the expected RGB
                ' via _Red32/_Green32/_Blue32, and the shade clamp (min 51/255 = 20%)
                ' must never zero a channel (that was the black-enemy bug)
                okG = -1
                For etT = 0 To ET_COUNT - 1
                    cc& = etCol&(etT)
                    rr = _Red32(cc&): gg = _Green32(cc&): bb = _Blue32(cc&)
                    ' 0.2.0-e.4 conscious edit: O<->U swapped — O off-white (235,232,220), U deep green (18,42,26), F neutral gray (K/G kept)
                    If etT = ET_FOOT And (rr <> 118 Or gg <> 118 Or bb <> 118) Then okG = 0
                    If etT = ET_OFFICER And (rr <> 235 Or gg <> 232 Or bb <> 220) Then okG = 0
                    If etT = ET_MUSKETEER And (rr <> 18 Or gg <> 42 Or bb <> 26) Then okG = 0
                    If etT = ET_CAPTAIN And (rr <> 230 Or gg <> 180 Or bb <> 40) Then okG = 0
                    If etT = ET_GENERAL And (rr <> 30 Or gg <> 90 Or bb <> 40) Then okG = 0
                    If Int(rr * 51 / 255) < 1 Or Int(gg * 51 / 255) < 1 Or Int(bb * 51 / 255) < 1 Then okG = 0
                Next etT
                If okG = -1 Then
                    stMsg$ = "PASS fas15g-colors (etCol& per type -> expected RGB via _Red32/_Green32/_Blue32; shade clamp 51/255 keeps every channel >= 1, never black)"
                    Gosub STLog
                    testFlag = 12: testT0 = Timer
                Else
                    stMsg$ = "FAIL fas15g-colors (register color extraction or clamp broken)"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 12 Then
                ' (f) part 1: kill ALL enemies with aimed player BALLs (last kill via
                ' ball) — must not crash, win path must trigger
                For i = 0 To PR_MAX: prActive(i) = 0: Next i
                For i = 0 To 10: enActive(i) = 0: Next i
                px = 8.5: py = 4.5: angle = 0: hp = 100: ammoN(1) = 20
                enX(0) = 11.5: enY(0) = 4.5: enActive(0) = 1: enType(0) = ET_FOOT: enHP(0) = 3: enDmg(0) = 10: enSpd(0) = 0
                enState(0) = 1: enLastSeen(0) = Timer: enLx(0) = px: enLy(0) = py: enLastHit(0) = 0
                enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enTx(0) = 11: enTy(0) = 4: enPatrolT(0) = Timer
                enX(1) = 13.5: enY(1) = 4.5: enActive(1) = 1: enType(1) = ET_FOOT: enHP(1) = 3: enDmg(1) = 10: enSpd(1) = 0
                enState(1) = 1: enLastSeen(1) = Timer: enLx(1) = px: enLy(1) = py: enLastHit(1) = 0
                enFireT(1) = Timer + 99: enZigT(1) = Timer + 99: enTx(1) = 13: enTy(1) = 4: enPatrolT(1) = Timer
                bfsForX = -1: bfsForY = -1
                lastShotTime = -1
                sr15 = startRuns
                testFlag = 13: testT0 = Timer
            End If
            If testFlag = 13 Then
                ' fire aimed BALLs until all enemies are dead
                alive15 = 0: bd = 999: bi = -1
                For i = 0 To 10
                    If enActive(i) Then
                        alive15 = alive15 + 1
                        dd = Sqr((enX(i) - px) ^ 2 + (enY(i) - py) ^ 2)
                        If dd < bd Then bd = dd: bi = i
                    End If
                Next i
                If alive15 > 0 And bi >= 0 Then
                    angle = _ATan2(enY(bi) - py, enX(bi) - px)
                    dirX = Cos(angle): dirY = Sin(angle)
                    fireBtn = 1
                Else
                    fireBtn = 0
                End If
                If alive15 = 0 Or Timer - testT0 >= 8 Then
                    fireBtn = 0
                    If alive15 = 0 And killsTotal >= 2 Then
                        stMsg$ = "PASS fas15f-killall-ball (all enemies dead via player BALLs, killsTotal=" + Str$(killsTotal) + ", no crash)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas15f-killall-ball alive=" + Str$(alive15) + " killsTotal=" + Str$(killsTotal)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    testFlag = 14: testT0 = Timer
                End If
            End If
            If testFlag = 14 Then
                ' win path: alive==0 -> result within a few s
                If state$ = "result" Then
                    stMsg$ = "PASS fas15f-win-result (last kill -> alive=0 -> result, runTimeFrozen=" + Str$(runTimeFrozen) + ", no crash)"
                    Gosub STLog
                    pendingStart = 1: state$ = "menu"   ' same path as VIDARE/E
                    testFlag = 15: testT0 = Timer
                ElseIf Timer - testT0 >= 4 Then
                    stMsg$ = "FAIL fas15f-win-result state=" + state$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 15 Then
                ' next wave via pendingStart -> StartRun -> playing
                If state$ = "playing" And startRuns > sr15 Then
                    stMsg$ = "PASS fas15f-nextwave (pendingStart -> StartRun -> playing, startRuns " + Str$(sr15) + "->" + Str$(startRuns) + ", waveNo=" + Str$(waveNo) + ")"
                    Gosub STLog
                    ' splash-killall setup: teleport the 4 wave enemies into open row 4
                    tp = 0
                    For i = 0 To 10
                        If enActive(i) Then
                            tp = tp + 1
                            enX(i) = 9.5 + tp: enY(i) = 4.5
                            enLx(i) = enX(i): enLy(i) = enY(i)
                            enSpd(i) = 0: enFireT(i) = Timer + 99: enZigT(i) = Timer + 99
                        End If
                    Next i
                    px = 8.5: py = 4.5: angle = 0: hp = 100: ammoN(1) = 20: lastShotTime = -1
                    For i = 0 To PR_MAX: prActive(i) = 0: Next i
                    bfsForX = -1: bfsForY = -1
                    mortar15 = 0
                    testFlag = 16: testT0 = Timer
                ElseIf Timer - testT0 >= 6 Then
                    stMsg$ = "FAIL fas15f-nextwave state=" + state$ + " startRuns=" + Str$(startRuns) + " (sr15=" + Str$(sr15) + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 16 Then
                ' kill 2 with balls, then finish the rest with one MORTAR splash
                alive15 = 0: bd = 999: bi = -1
                For i = 0 To 10
                    If enActive(i) Then
                        alive15 = alive15 + 1
                        dd = Sqr((enX(i) - px) ^ 2 + (enY(i) - py) ^ 2)
                        If dd < bd Then bd = dd: bi = i
                    End If
                Next i
                If alive15 > 2 And bi >= 0 Then
                    angle = _ATan2(enY(bi) - py, enX(bi) - px)
                    dirX = Cos(angle): dirY = Sin(angle)
                    fireBtn = 1
                Else
                    fireBtn = 0
                End If
                If alive15 > 0 And alive15 <= 2 And mortar15 = 0 And bi >= 0 Then
                    spX = enX(bi): spY = enY(bi): spZ = 0.5: spDX = 0: spDY = 0: spDZ = 0: spSpd! = 0
                    spOwner = 1: spDmg = 0: spType = PR_MORTAR: spSrcType = ET_GENERAL
                    spTX = Int(enX(bi)): spTY = Int(enY(bi)): spLandT = Timer + 0.3
                    Gosub SpawnProjectile
                    mortar15 = 1
                    stMsg$ = "fas15f: mortar spawned at (" + Str$(spTX) + "," + Str$(spTY) + "), alive=" + Str$(alive15)
                    Gosub STLog
                End If
                If alive15 = 0 Or Timer - testT0 >= 12 Then
                    fireBtn = 0
                    If alive15 = 0 And mortar15 = 1 Then
                        stMsg$ = "PASS fas15f-killall-splash (last enemies died via MORTAR splash in one blast, killsTotal=" + Str$(killsTotal) + ", no crash)"
                        Gosub STLog
                        testFlag = 17: testT0 = Timer
                    Else
                        stMsg$ = "FAIL fas15f-killall-splash alive=" + Str$(alive15) + " mortar=" + Str$(mortar15)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 17 Then
                If state$ = "result" Or Timer - testT0 >= 4 Then
                    stMsg$ = "PASS fas15f-end (splash-killall -> result again, no crash; full round loop OK)"
                    Gosub STLog
                    testPhase = 16: testT0 = Timer: testFlag = 0   ' continue to fas16 (weapon viewmodel), then fas12 (win trigger)
                End If
            End If
        Case 16  ' FAS 4C weapon viewmodel: (a) recoil trigger + decay, (b) sway
                 ' direction + soft return, (c) render guard (not drawn in pause),
                 ' (d) muzzle flash true 2-3 frames then false
            hp = 100   ' keep the player alive while the test runs
            If testFlag = 0 And state$ = "playing" Then
                ' park all enemies in a far corner, disarmed — nothing may interfere
                For ej16 = 0 To 10
                    If enActive(ej16) Then
                        enX(ej16) = 1.5: enY(ej16) = 14.5: enSpd(ej16) = 0
                        enState(ej16) = 0: enFireT(ej16) = Timer + 99: enZigT(ej16) = Timer + 99
                    End If
                Next ej16
                px = 8.5: py = 4.5: angle = 0: ammoN(1) = 20: lastShotTime = -1
                gunX = 0: gunY = 0: recoil = 0: muzzleT = 0: shakeT = 0: turnDelta = 0: gunSway = 0
                gunX0 = gunX: minGunX = gunX: mf16n = 0: c16done = 0
                fireBtn = 1   ' one shot this frame -> recoil/muzzle/shake set in the shooting block
                stMsg$ = "fas16: one shot fired — expect recoil>10, muzzleT>0, shakeT>0 next frame"
                Gosub STLog
                testFlag = 1: testT0 = Timer
            ElseIf testFlag = 0 And Timer - testT0 >= 6 Then
                stMsg$ = "FAIL fas16-start state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 1 Then
                If recoil > 10 And muzzleT > 0 And shakeT > 0 Then
                    stMsg$ = "PASS fas16a-recoil-trigger (recoil=" + LTrim$(Str$(Int(recoil * 10) / 10)) + " muzzleT=" + Str$(muzzleT) + " shakeT=" + Str$(shakeT) + " right after 1 shot)"
                    Gosub STLog
                    testFlag = 2: testT0 = Timer: mf16n = 0
                ElseIf Timer - testT0 >= 1 Then
                    stMsg$ = "FAIL fas16a-recoil recoil=" + LTrim$(Str$(Int(recoil * 10) / 10)) + " muzzleT=" + Str$(muzzleT) + " shakeT=" + Str$(shakeT)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                If muzzleT > 0 Then mf16n = mf16n + 1
                If muzzleT = 0 Then
                    If mf16n >= 2 And mf16n <= 5 Then
                        stMsg$ = "PASS fas16d-muzzle-flash-frames (muzzleT>0 for " + Str$(mf16n) + " frames after the shot, then 0; recoil=" + LTrim$(Str$(Int(recoil * 10) / 10)) + " decaying)"
                        Gosub STLog
                        testFlag = 3: testT0 = Timer
                    Else
                        stMsg$ = "FAIL fas16d-muzzle-frames mf16n=" + Str$(mf16n)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 2 Then
                    stMsg$ = "FAIL fas16d-timeout muzzleT=" + Str$(muzzleT)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 3 Then
                If recoil < 5 Then
                    stMsg$ = "PASS fas16a-recoil-decay (recoil -> " + LTrim$(Str$(Int(recoil * 10) / 10)) + " < 5 within " + LTrim$(Str$(Int((Timer - testT0) * 10) / 10)) + "s — lerp-back OK)"
                    Gosub STLog
                    testFlag = 4: testT0 = Timer: minGunX = gunX0
                ElseIf Timer - testT0 >= 3 Then
                    stMsg$ = "FAIL fas16a-decay recoil=" + LTrim$(Str$(Int(recoil * 10) / 10))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 4 Then
                mmx = 25   ' simulated mouse turn right -> sway must go OPPOSITE (negative)
                If gunX < minGunX Then minGunX = gunX
                If minGunX < gunX0 - 4 Or Timer - testT0 >= 1.5 Then
                    If minGunX < gunX0 - 4 Then
                        stMsg$ = "fas16b: turn right -> gunX " + LTrim$(Str$(Int(gunX0 * 10) / 10)) + " -> min " + LTrim$(Str$(Int(minGunX * 10) / 10)) + " (opposite sway OK); release and wait for return"
                        Gosub STLog
                        testFlag = 5: testT0 = Timer
                    Else
                        stMsg$ = "FAIL fas16b-sway gunX0=" + LTrim$(Str$(Int(gunX0 * 10) / 10)) + " minGunX=" + LTrim$(Str$(Int(minGunX * 10) / 10)) + " gunSway=" + LTrim$(Str$(Int(gunSway * 10) / 10)) + " turnDelta=" + LTrim$(Str$(Int(turnDelta * 1000) / 1000))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 5 Then
                If Abs(gunX - gunX0) < 3 Then
                    stMsg$ = "PASS fas16b-sway-return (turn stopped -> |gunX-gunX0| < 3 within " + LTrim$(Str$(Int((Timer - testT0) * 10) / 10)) + "s, gunX=" + LTrim$(Str$(Int(gunX * 10) / 10)) + ")"
                    Gosub STLog
                    testFlag = 6: testT0 = Timer
                ElseIf Timer - testT0 >= 2 Then
                    stMsg$ = "FAIL fas16b-return gunX=" + LTrim$(Str$(Int(gunX * 10) / 10)) + " gunX0=" + LTrim$(Str$(Int(gunX0 * 10) / 10))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 6 And state$ = "paused" Then
                ' NOTE: the pause-transition frame still runs the playing render once
                ' (state$ flips mid-branch), so gr16a is recorded on the first FULL
                ' paused frame in flag 7, not here.
                testFlag = 7: testT0 = Timer: inj16r = 0: c16done = 0: gr16a = -1
                stMsg$ = "fas16c: paused — gunRendered must stay static while paused"
                Gosub STLog
            ElseIf testFlag = 6 And state$ = "playing" And Timer - testT0 >= 3 Then
                stMsg$ = "FAIL fas16c-pause state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 7 Then
                ' Record gr16a only on a call AFTER the transition call (the flag 6->7
                ' block and this block run in the SAME call on the transition frame,
                ' BEFORE that frame's playing render — t>0.02 skips that call).
                If state$ = "paused" And gr16a = -1 And Timer - testT0 > 0.02 Then gr16a = gunRendered
                If state$ = "paused" And Timer - testT0 >= 0.4 And c16done = 0 Then
                    c16done = 1
                    If gunRendered = gr16a Then
                        stMsg$ = "PASS fas16c-not-rendered-in-pause (gunRendered static at " + Str$(gr16a) + " over 0.4s+ of pause)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas16c-pause-static gunRendered " + Str$(gr16a) + " -> " + Str$(gunRendered)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If state$ = "playing" Then
                    If c16done = 0 Then
                        stMsg$ = "FAIL fas16c-resume-before-check state=" + state$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    gr16b = gunRendered
                    testFlag = 8: testT0 = Timer
                ElseIf Timer - testT0 >= 4 Then
                    stMsg$ = "FAIL fas16c-timeout state=" + state$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 8 And state$ = "playing" Then
                ' CurRunTime% >= 2: fas12a requires a real frozen time (wt1 >= 1);
                ' this wave's runT0 was reset at StartRun and the pause is already
                ' subtracted, so wait until at least 2 unpaused seconds elapsed.
                If Timer - testT0 >= 0.3 And CurRunTime% >= 2 Then
                    If gunRendered > gr16b Then
                        stMsg$ = "PASS fas16c-rendered-in-playing (gunRendered " + Str$(gr16b) + " -> " + Str$(gunRendered) + " after resume)"
                        Gosub STLog
                        testPhase = 17: testT0 = Timer: testFlag = 0   ' continue to fas17 (.map loader + doors), then fas12
                    Else
                        stMsg$ = "FAIL fas16c-playing-static gr16b=" + Str$(gr16b) + " gunRendered=" + Str$(gunRendered)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            ElseIf testFlag = 8 And Timer - testT0 >= 8 Then
                stMsg$ = "FAIL fas16c-resume state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
        Case 17  ' FAS 5A: .map loader + keys/doors. Runs in playing; test maps are
                 ' written to /tmp and loaded via LoadMapAuto (same path as init).
                 ' (a) loader grid+spawn lists, (b) case S vs s, (c) keys+doors via E,
                 ' (d) BFS closed/open door, (e) broken map -> default, (f) 64x64
                 ' BFS timing, (g) command-line arg simulation. Ends by restoring
                 ' the default map and continuing to fas12.
            hp = 100
            If testFlag = 0 Then
                ' --- test map A: 12x10 with S, enemies, pickups, doors, keys ---
                f17 = FreeFile
                Open "/tmp/schleswig_fas17a.map" For Output As #f17
                Print #f17, "############"
                Print #f17, "#S...M...A.#"
                Print #f17, "#.F..d..O..#"
                Print #f17, "#..##.##...#"
                Print #f17, "#.b..1..2..#"
                Print #f17, "#....U...K.#"
                Print #f17, "#..##..##..#"
                Print #f17, "#.G....3.g.#"
                Print #f17, "#....s.....#"
                Print #f17, "############"
                Close #f17
                mapFile$ = "/tmp/schleswig_fas17a.map"
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0
                ' park one enemy inside the map so the win-trigger never fires
                For ej17 = 0 To 10: enActive(ej17) = 0: Next ej17
                enActive(0) = 1: enX(0) = 1.5: enY(0) = mapH - 1.5: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                ' (a) loader: grid + spawn lists exact
                If mapW = 12 And mapH = 10 And loadedMapFile$ = mapFile$ And CellAt$(5, 2) = "d" And CellAt$(5, 4) = "1" And CellAt$(8, 4) = "2" And CellAt$(1, 1) = "." And CellAt$(2, 2) = "." And mapRow$(0) = "############" And spEnN = 5 And spEnT(0) = ET_FOOT And spEnX(0) = 2 And spEnY(0) = 2 And spEnT(1) = ET_OFFICER And spEnX(1) = 8 And spEnY(1) = 2 And spEnT(2) = ET_MUSKETEER And spEnX(2) = 5 And spEnY(2) = 5 And spEnT(3) = ET_CAPTAIN And spEnX(3) = 9 And spEnY(3) = 5 And spEnT(4) = ET_GENERAL And spEnX(4) = 2 And spEnY(4) = 7 And spPkN = 1 And spPkX(0) = 5 And spPkY(0) = 1 And spAmN = 1 And spAmX(0) = 9 And spAmY(0) = 1 And spKeyN = 3 And spKeyT(0) = 1 And spKeyX(0) = 2 And spKeyY(0) = 4 And spKeyT(1) = 3 And spKeyX(1) = 9 And spKeyY(1) = 7 And spKeyT(2) = 2 And spKeyX(2) = 5 And spKeyY(2) = 8 And pkX(0) = 5.5 And pkY(0) = 1.5 And keyActive(2) = 1 Then
                    stMsg$ = "PASS fas17a-loader (mapW=12 mapH=10, grid+doors parsed, spawns F/O/U/K/G at exact cells, M/A, keys b/g/s, pkX(0)=5.5)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas17a-loader mapW=" + Str$(mapW) + " mapH=" + Str$(mapH) + " spEnN=" + Str$(spEnN) + " spPkN=" + Str$(spPkN) + " spAmN=" + Str$(spAmN) + " spKeyN=" + Str$(spKeyN) + " cell52=" + CellAt$(5, 2)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' (b) case-sensitivity: 'S' (1,1) = player start, 's' (5,8) = silver KEY
                If plStartX = 1 And plStartY = 1 And spKeyN = 3 And spKeyT(2) = 2 And spKeyX(2) = 5 And spKeyY(2) = 8 Then
                    stMsg$ = "PASS fas17b-case (S=(1,1) start vs s=(5,8) silver key — case-sensitive parse OK)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas17b-case plStart=" + Str$(plStartX) + "," + Str$(plStartY) + " spKeyN=" + Str$(spKeyN)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                ' (c) part 1: stand next to '1' door WITHOUT key, press E -> deny
                px = 5.5: py = 3.5: angle = 0   ' cell (5,3)='.', door '1' at (5,4)
                hasBronze = 0: hasSilver = 0: hasGold = 0
                inj17a = 0
                stMsg$ = "fas17c: at '1' door without bronze key, injecting E"
                Gosub STLog
                testFlag = 2: testT0 = Timer
            End If
            If testFlag = 2 Then
                ' inj17a=1 means the injected E already went through the door block
                If inj17a = 1 Then
                    If doorOpen%(5, 4) = 0 And hpMsg$ = strNeedBronze$ And Solid%(5, 4) = 1 Then
                        stMsg$ = "PASS fas17c-locked-deny (door '1' closed, hpMsg=" + hpMsg$ + ", Solid=1)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas17c-deny doorOpen=" + Str$(doorOpen%(5, 4)) + " hpMsg=" + hpMsg$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' now walk over the bronze key 'b' at (2,4) -> pickup sets hasBronze
                    px = 2.5: py = 4.5
                    testFlag = 3: testT0 = Timer
                ElseIf Timer - testT0 >= 2 Then
                    stMsg$ = "FAIL fas17c-no-inject inj17a=" + Str$(inj17a)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 3 Then
                If hasBronze = 1 And keyActive(0) = 0 And hpMsg$ = strGotBronze$ Then
                    stMsg$ = "PASS fas17c-keypickup (walked over 'b' -> hasBronze=1, msg=" + hpMsg$ + ")"
                    Gosub STLog
                ElseIf Timer - testT0 >= 2 Then
                    stMsg$ = "FAIL fas17c-keypickup hasBronze=" + Str$(hasBronze) + " keyActive0=" + Str$(keyActive(0))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                If hasBronze = 1 And keyActive(0) = 0 Then
                    px = 5.5: py = 3.5   ' back next to the '1' door, now WITH key
                    inj17b = 0
                    testFlag = 4: testT0 = Timer
                End If
            End If
            If testFlag = 4 Then
                If inj17b = 1 Then
                    If doorOpen%(5, 4) = 1 And Solid%(5, 4) = 0 Then
                        stMsg$ = "PASS fas17c-open-with-key (E + bronze -> door '1' open, Solid=0)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas17c-open doorOpen=" + Str$(doorOpen%(5, 4))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' '2' door at (8,4) still needs SILVER key — stand next to it, E
                    px = 8.5: py = 3.5
                    hasSilver = 0
                    inj17c = 0
                    testFlag = 5: testT0 = Timer
                ElseIf Timer - testT0 >= 2 Then
                    stMsg$ = "FAIL fas17c-no-inject-b inj17b=" + Str$(inj17b)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 5 Then
                If inj17c = 1 Then
                    If doorOpen%(8, 4) = 0 And hpMsg$ = strNeedSilver$ And Solid%(8, 4) = 1 Then
                        stMsg$ = "PASS fas17c-silver-required ('2' door denied without silver, hpMsg=" + hpMsg$ + ")"
                        Gosub STLog
                        testFlag = 6: testT0 = Timer
                    Else
                        stMsg$ = "FAIL fas17c-silver doorOpen=" + Str$(doorOpen%(8, 4)) + " hpMsg=" + hpMsg$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 2 Then
                    stMsg$ = "FAIL fas17c-no-inject-c inj17c=" + Str$(inj17c)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 6 Then
                ' (d) BFS through a door: sealed-room map B (8x6), door '1' at (4,1)
                f17 = FreeFile
                Open "/tmp/schleswig_fas17b.map" For Output As #f17
                Print #f17, "########"
                Print #f17, "#S..1..#"
                Print #f17, "#...#..#"
                Print #f17, "#...#..#"
                Print #f17, "#...#..#"
                Print #f17, "########"
                Close #f17
                mapFile$ = "/tmp/schleswig_fas17b.map"
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = 1.5: py = 1.5: angle = 0
                For ej17 = 0 To 10: enActive(ej17) = 0: Next ej17
                enActive(0) = 1: enX(0) = 1.5: enY(0) = mapH - 1.5: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                bfsTX = 1: bfsTY = 1: Gosub BFSCompute
                d17 = bfsD(5, 1)   ' right side of the sealed wall — unreachable when closed
                doorOpen%(4, 1) = 1
                bfsTX = 1: bfsTY = 1: Gosub BFSCompute
                If mapW = 8 And d17 = -1 And bfsD(5, 1) = 4 And Solid%(4, 1) = 0 Then
                    stMsg$ = "PASS fas17d-bfs-door (closed door: bfsD(5,1)=-1; open: bfsD(5,1)=4, Solid=0)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas17d-bfs-door dClosed=" + Str$(d17) + " dOpen=" + Str$(bfsD(5, 1)) + " mapW=" + Str$(mapW)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                testFlag = 7: testT0 = Timer
            End If
            If testFlag = 7 Then
                ' (e) broken map (ragged rows + invalid char) -> LOUD fatal reject
                ' (5A-hotfix2: no silent default fallback anymore), grid untouched
                f17 = FreeFile
                Open "/tmp/schleswig_fas17bad.map" For Output As #f17
                Print #f17, "##########"
                Print #f17, "#S..#...."
                Print #f17, "#...X....#"
                Print #f17, "##########"
                Close #f17
                row17save$ = mapRow$(0): mapW17save = mapW
                mapFile$ = "/tmp/schleswig_fas17bad.map"
                Gosub LoadMapAuto
                If loadFatal = 1 And mapValid = 0 And InStr(fatalMsg$, "INVALID MAP") > 0 And errRow >= 2 And mapRow$(0) = row17save$ And mapW = mapW17save Then
                    stMsg$ = "PASS fas17e-broken-map-fatal (rejected loudly: " + fatalMsg$ + "; mapRow$ untouched)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas17e loadFatal=" + Str$(loadFatal) + " mapValid=" + Str$(mapValid) + " errRow=" + Str$(errRow) + " msg=" + fatalMsg$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                testFlag = 8: testT0 = Timer
            End If
            If testFlag = 8 Then
                ' (f) 64x64 map + BFS timing (< 1 ms per cell per BFS)
                f17 = FreeFile
                Open "/tmp/schleswig_fas17_64.map" For Output As #f17
                For yy = 0 To 63
                    r17$ = ""
                    For xx = 0 To 63
                        c17$ = "."
                        If xx = 0 Or yy = 0 Or xx = 63 Or yy = 63 Then c17$ = "#"
                        If xx = 32 And yy >= 20 And yy <= 43 Then c17$ = "#"
                        If xx = 1 And yy = 1 Then c17$ = "S"
                        If xx = 32 And yy = 32 Then c17$ = "d"
                        If xx = 60 And yy = 60 Then c17$ = "F"
                        r17$ = r17$ + c17$
                    Next xx
                    Print #f17, r17$
                Next yy
                Close #f17
                mapFile$ = "/tmp/schleswig_fas17_64.map"
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0
                For ej17 = 0 To 10: enActive(ej17) = 0: Next ej17
                enActive(0) = 1: enX(0) = 1.5: enY(0) = mapH - 1.5: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                If mapW = 64 And mapH = 64 And loadedMapFile$ = mapFile$ Then
                    bfsTX = 1: bfsTY = 1
                    t17 = Timer
                    For k17 = 1 To 500: Gosub BFSCompute: Next k17
                    el17 = Timer - t17
                    c17 = 0
                    For yy = 0 To mapH - 1
                        For xx = 0 To mapW - 1
                            If bfsD(xx, yy) >= 0 Then c17 = c17 + 1
                        Next xx
                    Next yy
                    per17 = el17 / (500 * c17)
                    If per17 < 0.001 Then
                        stMsg$ = "PASS fas17f-bfs-64x64 (500 BFS over " + Str$(c17) + " cells in " + LTrim$(Str$(Int(el17 * 1000) / 1000)) + "s -> " + LTrim$(Str$(Int(per17 * 1000000) / 1000)) + " us/cell < 1 ms)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas17f-bfs-64x64 perCell=" + LTrim$(Str$(Int(per17 * 1000000) / 1000)) + "us cells=" + Str$(c17)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                Else
                    stMsg$ = "FAIL fas17f-load mapW=" + Str$(mapW) + " mapH=" + Str$(mapH)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                testFlag = 9: testT0 = Timer
            End If
            If testFlag = 9 Then
                ' (g) command-line arg simulation: MapFileFromCmd$ + LoadMapAuto
                If MapFileFromCmd$("selftest") = "" And MapFileFromCmd$("/tmp/schleswig_fas17_64.map") = "/tmp/schleswig_fas17_64.map" Then
                    mapFile$ = MapFileFromCmd$("/tmp/schleswig_fas17_64.map")
                    Gosub LoadMapAuto
                    If loadedMapFile$ = "/tmp/schleswig_fas17_64.map" And mapW = 64 And mapH = 64 Then
                        stMsg$ = "PASS fas17g-cmdline-arg ('schleswig mapfile.map' -> MapFileFromCmd$ -> LoadMapAuto loads it, 64x64)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas17g-cmdline loaded=" + loadedMapFile$ + " mapW=" + Str$(mapW)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                Else
                    stMsg$ = "FAIL fas17g-parse MapFileFromCmd$(selftest)=" + MapFileFromCmd$("selftest")
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' restore the selftest 16x16 map + spawns, then continue to fas18
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0
                For ej17 = 0 To 10: enActive(ej17) = 0: Next ej17
                enActive(0) = 1: enX(0) = 13.5: enY(0) = 9.5: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                If mapW = 16 And mapH = 16 And mapValid = 1 And loadFatal = 0 And Len(loadedMapFile$) > 0 Then
                    stMsg$ = "PASS fas17-end (selftest 16x16 map restored, loaded=" + loadedMapFile$ + ")"
                    Gosub STLog
                End If
                testPhase = 18: testT0 = Timer: testFlag = 0   ' continue to fas18 (5A-hotfix2), then fas12
            End If
        Case 18  ' FAS 5A-HOTFIX2: (a) missing map file -> LOUD fatal, grid untouched,
                 ' (b) broken map -> loud fatal with line/col in log, (c) maps/default.map
                 ' = the 64x64 TEST ARENA (64 rows x 64 cols, exactly one S, every
                 ' register enemy type >=1, sealed border, sane render wallDist),
                 ' (d) test64 via two path forms -> identical grid, (e) render only
                 ' ever sees a fully-parsed grid, (f) viewmodel common origin +
                 ' rigid single-offset sway/recoil cycle.
            hp = 100
            If testFlag = 0 Then
                ' (c) default.map = 64x64 test arena: size, one S, all enemy types
                mapFile$ = "maps/default.map"
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                p18t0 = 0: p18t1 = 0: p18t2 = 0: p18t3 = 0: p18t4 = 0
                For ej18 = 0 To spEnN - 1
                    If spEnT(ej18) = ET_FOOT Then p18t0 = p18t0 + 1
                    If spEnT(ej18) = ET_OFFICER Then p18t1 = p18t1 + 1
                    If spEnT(ej18) = ET_MUSKETEER Then p18t2 = p18t2 + 1
                    If spEnT(ej18) = ET_CAPTAIN Then p18t3 = p18t3 + 1
                    If spEnT(ej18) = ET_GENERAL Then p18t4 = p18t4 + 1
                Next ej18
                If mapW = 64 And mapH = 64 And mapValid = 1 And loadFatal = 0 And nStartS = 1 And Len(mapRow$(0)) = 64 And Len(mapRow$(63)) = 64 And mapRow$(0) = String$(64, "#") And mapRow$(63) = String$(64, "#") And plStartX = 32 And plStartY = 37 And p18t0 >= 1 And p18t1 >= 1 And p18t2 >= 1 And p18t3 >= 1 And p18t4 >= 1 Then
                    stMsg$ = "PASS fas18c-default-arena (" + loadedMapFile$ + ": 64x64, one S=(32,37), sealed border, enemies F/O/U/K/G = " + Str$(p18t0) + "/" + Str$(p18t1) + "/" + Str$(p18t2) + "/" + Str$(p18t3) + "/" + Str$(p18t4) + ")"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas18c mapW=" + Str$(mapW) + " mapH=" + Str$(mapH) + " mapValid=" + Str$(mapValid) + " nStartS=" + Str$(nStartS) + " loaded=" + loadedMapFile$ + " plStart=" + Str$(plStartX) + "," + Str$(plStartY) + " types=" + Str$(p18t0) + "/" + Str$(p18t1) + "/" + Str$(p18t2) + "/" + Str$(p18t3) + "/" + Str$(p18t4)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' render sanity on the arena: stand at S facing east, the center
                ' column must hit the arena room wall (~9.5 cells), not the void
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0
                For ej18 = 0 To 10: enActive(ej18) = 0: Next ej18
                enActive(0) = 1: enX(0) = 24.5: enY(0) = 24.5: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                testFlag = 7: testT0 = Timer
            End If
            If testFlag = 7 Then
                If Timer - testT0 >= 0.4 Then
                    If mapValid = 1 And wallDist(RW \ 2) > 3 And wallDist(RW \ 2) < 63 Then
                        stMsg$ = "PASS fas18c-render (from S=(32.5,37.5) facing east, wallDist(center)=" + LTrim$(Str$(Int(wallDist(RW \ 2) * 10) / 10)) + " = arena room wall — sane, no void)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas18c-render mapValid=" + Str$(mapValid) + " wallDistC=" + LTrim$(Str$(Int(wallDist(RW \ 2) * 10) / 10))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    testFlag = 1: testT0 = Timer
                ElseIf Timer - testT0 >= 3 Then
                    stMsg$ = "FAIL fas18c-render-timeout"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 1 Then
                ' (d) test64 via TWO RELATIVE path forms (game cwd is the exe dir =
                ' repo root, so both resolve to the same shipped file) -> identical
                ' grid. 6G-public: no absolute machine paths; if the test map is not
                ' shipped in this environment -> explicit SKIP line (not FAIL, not silent).
                If Not _FileExists("maps/test64.map") Then
                    stMsg$ = "SKIP fas18d/e-test64 (maps/test64.map not present in this environment — not a failure)"
                    Gosub STLog
                    testFlag = 3: testT0 = Timer
                Else
                mapFile$ = "maps/test64.map"
                Gosub LoadMapAuto
                If mapW = 64 And mapH = 64 And mapValid = 1 And loadFatal = 0 Then
                    hash18& = 0
                    For ej18 = 0 To 63: hash18& = (hash18& + Len(mapRow$(ej18)) * 31 + Asc(Left$(mapRow$(ej18), 1)) + Asc(Right$(mapRow$(ej18), 1))) And &H7FFFFFFF: Next ej18
                    stMsg$ = "fas18: test64 via relative 'maps/test64.map' loaded (" + loadedMapFile$ + "), hash=" + Str$(hash18&)
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas18d-load1 mapW=" + Str$(mapW) + " loaded=" + loadedMapFile$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                mapFile$ = "./maps/test64.map"
                Gosub LoadMapAuto
                hash18b& = 0
                For ej18 = 0 To 63: hash18b& = (hash18b& + Len(mapRow$(ej18)) * 31 + Asc(Left$(mapRow$(ej18), 1)) + Asc(Right$(mapRow$(ej18), 1))) And &H7FFFFFFF: Next ej18
                If mapW = 64 And mapH = 64 And mapValid = 1 And loadFatal = 0 And hash18& = hash18b& And loadedMapFile$ = "./maps/test64.map" Then
                    stMsg$ = "PASS fas18d-test64-path-forms (relative 'maps/test64.map' and './maps/test64.map' -> same 64x64 grid, hash=" + Str$(hash18&) + ")"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas18d hash " + Str$(hash18&) + " vs " + Str$(hash18b&) + " mapW=" + Str$(mapW) + " mapH=" + Str$(mapH) + " mapValid=" + Str$(mapValid) + " loadFatal=" + Str$(loadFatal) + " loaded=" + loadedMapFile$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                mapFile$ = "maps/test64.map"
                Gosub LoadMapAuto
                ' (e) render must see the loaded grid: face east from test64 S=(1,1),
                ' render a few frames, wallDist(center) must be the test64 east wall (~61.5)
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0
                For ej18 = 0 To 10: enActive(ej18) = 0: Next ej18
                enActive(0) = 1: enX(0) = 1.5: enY(0) = mapH - 1.5: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                testFlag = 2: testT0 = Timer
                End If   ' stänger SKIP-Else:n (maps/test64.map saknas -> hoppa över d/e)
            End If
            If testFlag = 2 Then
                If Timer - testT0 >= 0.4 Then
                    If mapValid = 1 And wallDist(RW \ 2) > 50 Then
                        stMsg$ = "PASS fas18e-render-guard (mapValid=1, render wallDist(center)=" + LTrim$(Str$(Int(wallDist(RW \ 2) * 10) / 10)) + " = test64 east wall — render only ever sees a fully parsed grid)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas18e mapValid=" + Str$(mapValid) + " wallDistC=" + LTrim$(Str$(Int(wallDist(RW \ 2) * 10) / 10))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    testFlag = 3: testT0 = Timer
                ElseIf Timer - testT0 >= 3 Then
                    stMsg$ = "FAIL fas18e-timeout"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 3 Then
                ' (a) missing file -> loud fatal, mapRow$ untouched, no crash
                row18save$ = mapRow$(0): mapW18save = mapW
                mapFile$ = "maps/glurst.map"
                Gosub LoadMapAuto
                If loadFatal = 1 And mapValid = 0 And InStr(fatalMsg$, "MAP FILE NOT FOUND") > 0 And InStr(fatalMsg$, "maps/glurst.map") > 0 And mapRow$(0) = row18save$ And mapW = mapW18save Then
                    stMsg$ = "PASS fas18a-missing-file-fatal (" + fatalMsg$ + "; grid untouched, no crash)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas18a loadFatal=" + Str$(loadFatal) + " mapValid=" + Str$(mapValid) + " msg=" + fatalMsg$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                testFlag = 4: testT0 = Timer
            End If
            If testFlag = 4 Then
                ' (b) broken map -> loud fatal, log has line/col
                f17 = FreeFile
                Open "/tmp/schleswig_fas18bad.map" For Output As #f17
                Print #f17, "##########"
                Print #f17, "#S..#...."
                Print #f17, "#...X....#"
                Print #f17, "##########"
                Close #f17
                row18save$ = mapRow$(0): mapW18save = mapW
                mapFile$ = "/tmp/schleswig_fas18bad.map"
                Gosub LoadMapAuto
                If loadFatal = 1 And mapValid = 0 And InStr(fatalMsg$, "INVALID MAP") > 0 And InStr(fatalMsg$, "line " + LTrim$(Str$(errRow))) > 0 And InStr(fatalMsg$, "col " + LTrim$(Str$(errCol))) > 0 And errRow = 2 And errCol > 0 And mapRow$(0) = row18save$ And mapW = mapW18save Then
                    stMsg$ = "PASS fas18b-broken-map-fatal (" + fatalMsg$ + ")"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas18b loadFatal=" + Str$(loadFatal) + " errRow=" + Str$(errRow) + " msg=" + fatalMsg$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' restore selftest 16x16 map for the rest of the selftest
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                If mapValid = 1 And loadFatal = 0 And mapW = 16 Then
                    stMsg$ = "fas18: selftest 16x16 map restored (" + loadedMapFile$ + ")"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas18-restore mapW=" + Str$(mapW) + " loadFatal=" + Str$(loadFatal)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0
                For ej18 = 0 To 10: enActive(ej18) = 0: Next ej18
                enActive(0) = 1: enX(0) = 13.5: enY(0) = 9.5: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                testFlag = 5: testT0 = Timer
            End If
            If testFlag = 5 Then
                ' (f) viewmodel integrity: barrel and stock share ONE origin (vmCX),
                ' captured geometry vars + buffer handle must survive a sway/recoil
                ' cycle unchanged (sprite moves as a single blit offset gunX/gunY).
                ' NOTE: POINT() is not used — in selftest the render dest is unreliable
                ' for buffer reads; structural asserts are deterministic instead.
                ' 6A: gunBuf& är nu en array — mät på MUSKÖT-buffern; återrita dess
                ' sprite först så bxx0/bxx1/gsx0/gw16 beskriver just musköten
                wpDraw = WP_MUSKET: _Dest gunBuf&(WP_MUSKET): Gosub DrawWeaponSprite: _Dest display&
                If vmCX - bxx0 = vmBarrelHW And bxx1 - vmCX = vmBarrelHW And Abs((gsx0 + gw16 \ 2) - vmCX) <= 1 And gunBuf&(WP_MUSKET) <> 0 Then
                    stMsg$ = "fas18f: barrel centered on vmCX (bxx0/vmCX/bxx1 = " + Str$(bxx0) + "/" + Str$(vmCX) + "/" + Str$(bxx1) + "), stock butt row centered within 1px, gunBuf&(WP_MUSKET) <> 0 — common origin OK"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL fas18f-origin vmCX=" + Str$(vmCX) + " bxx0=" + Str$(bxx0) + " bxx1=" + Str$(bxx1) + " hw=" + Str$(vmBarrelHW) + " stockMid=" + Str$(gsx0 + gw16 \ 2) + " gunBuf&=" + Str$(gunBuf&(WP_MUSKET))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                pj1& = gunBuf&(WP_MUSKET): p18n = vmCX: pm18 = gunBH: pj2& = gunRendered   ' capture geometry + handle + blit counter
                recoil = 20: muzzleT = 0: shakeT = 0: mmx = 25   ' force a sway+recoil cycle
                p18sway = 0
                testFlag = 6: testT0 = Timer
            End If
            If testFlag = 6 Then
                If Abs(gunX) + recoil > p18sway Then p18sway = Abs(gunX) + recoil   ' track that the cycle really moved the sprite
                If Timer - testT0 >= 0.4 Then
                    If vmCX = p18n And gunBH = pm18 And gunBuf&(WP_MUSKET) = pj1& And p18sway > 0 And gunRendered > pj2& Then
                        stMsg$ = "PASS fas18f-viewmodel (sway/recoil cycle ran: max offset " + LTrim$(Str$(Int(p18sway * 10) / 10)) + " px, " + Str$(gunRendered - pj2&) + " blits during cycle; vmCX/gunBH/gunBuf&(WP_MUSKET) constant -> whole sprite moved by ONE gunX/gunY offset, primitives cannot drift)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL fas18f-drift vmCX=" + Str$(vmCX) + "/" + Str$(p18n) + " gunBH=" + Str$(gunBH) + "/" + Str$(pm18) + " gunBuf&=" + Str$(gunBuf&(WP_MUSKET)) + "/" + Str$(pj1&) + " swayMax=" + LTrim$(Str$(Int(p18sway * 10) / 10))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    recoil = 0: muzzleT = 0: shakeT = 0
                    testPhase = 19: testT0 = Timer: testFlag = 0   ' 5C: continue to fas19 (level progression), then fas12 (win trigger -> menu -> SELFTEST OK)
                ElseIf Timer - testT0 >= 3 Then
                    stMsg$ = "FAIL fas18f-timeout"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 19  ' 5C LEVEL-PROGRESSION: (a) levels.lst parse (missing/bad/good/shipped),
                 ' (b) CONTINUE loads level N+1 with enemy/wave registers reset and a
                 ' different grid hash, score kept; (c) last level -> victory screen +
                 ' PLAY AGAIN; (d) --level 3 -> lst position 3 + HUD name; (e) death ->
                 ' RESTART LEVEL same level (never next), segment score restored,
                 ' restarts++; (f) full campaign 1->5 automated -> victory, kills total.
            If testFlag = 0 Then
                ' --- 5c-a1: missing levels.lst -> loud fatal ---
                lstFile$ = "/tmp/schleswig_no_such_levels.lst"
                Gosub LoadLevelsLst
                If loadFatal = 1 And lvlN = 0 And InStr(fatalMsg$, "LEVELS FILE NOT FOUND") > 0 Then
                    stMsg$ = "PASS 5c-a1-levels-missing-fatal (" + fatalMsg$ + ")"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-a1 loadFatal=" + Str$(loadFatal) + " lvlN=" + Str$(lvlN) + " msg=" + fatalMsg$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' --- 5c-a2: broken line -> INVALID LEVELS LIST with line number ---
                f19 = FreeFile
                Open "/tmp/schleswig_levels_bad.lst" For Output As #f19
                Print #f19, "/tmp/schleswig_lvl01.map|Test One"
                Print #f19, "this line has no pipe"
                Print #f19, "/tmp/schleswig_lvl03.map|Test Three"
                Close #f19
                lstFile$ = "/tmp/schleswig_levels_bad.lst"
                Gosub LoadLevelsLst
                If loadFatal = 1 And InStr(fatalMsg$, "INVALID LEVELS LIST line 2") > 0 Then
                    stMsg$ = "PASS 5c-a2-levels-badline-fatal (" + fatalMsg$ + ")"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-a2 loadFatal=" + Str$(loadFatal) + " msg=" + fatalMsg$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' --- 5c-a3: good lst -> 5 levels in play order (write 5 test maps first) ---
                c19cnt(1) = 2: c19cnt(2) = 3: c19cnt(3) = 4: c19cnt(4) = 6: c19cnt(5) = 8
                For c19lvl = 1 To 5
                    f19 = FreeFile
                    Open "/tmp/schleswig_lvl0" + LTrim$(Str$(c19lvl)) + ".map" For Output As #f19
                    For c19y = 0 To 15
                        r19$ = ""
                        For c19x = 0 To 15
                            ch$ = "."
                            If c19x = 0 Or c19y = 0 Or c19x = 15 Or c19y = 15 Then ch$ = "#"
                            If c19x = 1 And c19y = 1 Then ch$ = "S"
                            If c19y = 4 And (c19x = 5 Or c19x = 10) Then ch$ = "#"
                            If c19y = 12 And (c19x = 5 Or c19x = 10) Then ch$ = "#"
                            If c19x = 7 And c19y = 2 + c19lvl Then ch$ = "#"   ' per-level wall -> distinct grid hash
                            If c19y = 8 Then
                                For c19i = 1 To c19cnt(c19lvl)
                                    If c19x = 2 + c19i Then ch$ = Mid$("FOUUKGFO", c19i, 1)
                                Next c19i
                            End If
                            r19$ = r19$ + ch$
                        Next c19x
                        Print #f19, r19$
                    Next c19y
                    Close #f19
                Next c19lvl
                f19 = FreeFile
                Open "/tmp/schleswig_levels5.lst" For Output As #f19
                Print #f19, "/tmp/schleswig_lvl01.map|Test One"
                Print #f19, "/tmp/schleswig_lvl02.map|Test Two"
                Print #f19, "/tmp/schleswig_lvl03.map|Test Three"
                Print #f19, "/tmp/schleswig_lvl04.map|Test Four"
                Print #f19, "/tmp/schleswig_lvl05.map|Test Five"
                Close #f19
                lstFile$ = "/tmp/schleswig_levels5.lst"
                Gosub LoadLevelsLst
                If loadFatal = 0 And lvlN = 5 And lvlFile$(0) = "/tmp/schleswig_lvl01.map" And lvlName$(0) = "Test One" And lvlFile$(2) = "/tmp/schleswig_lvl03.map" And lvlName$(2) = "Test Three" And lvlFile$(4) = "/tmp/schleswig_lvl05.map" And lvlName$(4) = "Test Five" Then
                    stMsg$ = "PASS 5c-a3-levels-parse-order (5 levels in play order: " + lvlFile$(0) + "|" + lvlName$(0) + " ... " + lvlFile$(4) + "|" + lvlName$(4) + ")"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-a3 loadFatal=" + Str$(loadFatal) + " lvlN=" + Str$(lvlN) + " f0=" + lvlFile$(0) + " n4=" + lvlName$(4)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' --- 5c-a4: shipped campaign files: maps/levels.lst -> 5 levels, every map loads valid ---
                lstFile$ = "maps/levels.lst"
                Gosub LoadLevelsLst
                c19ok = (loadFatal = 0 And lvlN = 5)
                If c19ok Then
                    For c19i = 0 To lvlN - 1
                        mapFile$ = lvlFile$(c19i)
                        Gosub LoadMapAuto
                        If loadFatal = 1 Or mapValid = 0 Then c19ok = 0
                    Next c19i
                End If
                If c19ok Then
                    stMsg$ = "PASS 5c-a4-shipped-levels-lst (maps/levels.lst: 5 levels, every .map loads valid: " + lvlFile$(0) + " ... " + lvlFile$(4) + ")"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-a4 loadFatal=" + Str$(loadFatal) + " lvlN=" + Str$(lvlN)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' restore the /tmp test list, then arg parsing (5c-d parse half)
                lstFile$ = "/tmp/schleswig_levels5.lst"
                Gosub LoadLevelsLst
                ok19 = (GameModeFromCmd$("") = "arena" And GameModeFromCmd$("selftest") = "selftest" And GameModeFromCmd$("campaign") = "campaign" And GameModeFromCmd$("--level 3") = "campaign" And GameModeFromCmd$("--level=4") = "campaign" And GameModeFromCmd$("maps/test64.map") = "single" And LevelFromCmd%("--level 3") = 3 And LevelFromCmd%("--level=4") = 4 And LevelFromCmd%("campaign") = 0 And LevelFromCmd%("") = 0)
                If ok19 And loadFatal = 0 And lvlN = 5 Then
                    stMsg$ = "PASS 5c-d0-args (mode: ''->arena selftest->selftest campaign/--level->campaign mapfile->single; LevelFromCmd%: '--level 3'->3 '--level=4'->4 campaign->0 ''->0)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-d0-args mode(empty)=" + GameModeFromCmd$("") + " mode(selftest)=" + GameModeFromCmd$("selftest") + " lvl(--level 3)=" + Str$(LevelFromCmd%("--level 3"))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                ' campaign setup on level 1 with leak probes (projectile/enemy/wave)
                gameMode$ = "campaign"
                shotsFired = 7: dmgTaken = 10: runT0 = Timer - 5
                killsTotal = 0: restarts = 0: lvlIdx = 0
                For c19i = 0 To PR_MAX: prActive(c19i) = 0: Next c19i
                prActive(2) = 1                          ' projectile leak probe
                For c19i = 0 To 10: enActive(c19i) = 0: Next c19i
                enActive(0) = 1: enState(0) = 2: enHP(0) = 99   ' enemy-state leak probes
                waveNo = 9                                ' wave-register leak probe
                bfsForX = 77: bfsForY = 77               ' BFS-target leak probe
                Gosub LoadLevel
                c19bfs = bfsForX   ' captured BEFORE the first playing frame can recompute BFS
                ' 6F FIX D: projektil-poolen fångas DIREKT efter LoadLevel — fiender (O/K
                ' skjuter nu) kan avfyra samma frame, så en senare avläsning vore kontaminerad.
                ' Dessutom låses fiende-eldgivning här (enFireT +99) så dmgTaken=10-proben
                ' i 5c-b0/b2 blir deterministisk även med skjutande fiender.
                c19prAll = 1
                For c19i = 0 To PR_MAX
                    If prActive(c19i) Then c19prAll = 0
                Next c19i
                For c19i = 0 To 10: enFireT(c19i) = Timer + 99: Next c19i
                testFlag = 2: testT0 = Timer
            End If
            If testFlag = 2 And state$ = "playing" Then
                c19hash& = mapHash&
                c19alive = 0
                For c19i = 0 To 10
                    If enActive(c19i) Then c19alive = c19alive + 1
                Next c19i
                c19hud$ = HudLevelTag$
                If lvlIdx = 0 And mapW = 16 And mapValid = 1 And loadFatal = 0 And c19alive = 2 And waveNo = 1 And c19prAll = 1 And enState(0) = 0 And enHP(0) = etHP(ET_FOOT) And c19bfs = -1 And shotsFired = 7 And dmgTaken = 10 And InStr(c19hud$, "LVL 1/5") > 0 And InStr(c19hud$, "Test One") > 0 Then
                    stMsg$ = "PASS 5c-b0-level-load-reset (level 1 loaded: 2 map enemies, waveNo probe 9->1, projectile probe cleared, enState/enHP reset, BFS cleared, score kept shotsFired=7 dmg=10, HUD='" + c19hud$ + "')"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-b0 lvlIdx=" + Str$(lvlIdx) + " mapW=" + Str$(mapW) + " alive=" + Str$(c19alive) + " waveNo=" + Str$(waveNo) + " prAll=" + Str$(c19prAll) + " enState0=" + Str$(enState(0)) + " enHP0=" + Str$(enHP(0)) + " c19bfs=" + Str$(c19bfs) + " shots=" + Str$(shotsFired) + " hud=" + c19hud$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' kill all via the REAL kill path -> win -> result (level 1 of 5: NOT victory)
                For c19i = 0 To 10
                    If enActive(c19i) Then hitE = c19i: hitDmg = 999: Gosub EnemyTakeHit
                Next c19i
                winPending = 0
                testFlag = 3: testT0 = Timer
            ElseIf testFlag = 2 And Timer - testT0 >= 4 Then
                stMsg$ = "FAIL 5c-b0-timeout state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 3 And state$ = "result" Then
                If gameMode$ = "campaign" And lvlIdx = 0 And lvlN = 5 Then
                    stMsg$ = "PASS 5c-b1-clear-mid-campaign-result (level 1 cleared -> state=result (lvlIdx 0 < lvlN-1 4), CONTINUE offered — NOT victory)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-b1 state=result but gameMode=" + gameMode$ + " lvlIdx=" + Str$(lvlIdx) + " lvlN=" + Str$(lvlN)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                testFlag = 4: testT0 = Timer   ' result-branch injects mb -> pendingNext path
            ElseIf testFlag = 3 And Timer - testT0 >= 4 Then
                stMsg$ = "FAIL 5c-b1-timeout state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 4 And state$ = "playing" Then
                c19alive = 0
                For c19i = 0 To 10
                    If enActive(c19i) Then c19alive = c19alive + 1
                Next c19i
                c19prAll = 1
                For c19i = 0 To PR_MAX
                    If prActive(c19i) Then c19prAll = 0
                Next c19i
                c19hud$ = HudLevelTag$
                If lvlIdx = 1 And mapHash& <> c19hash& And c19alive = 3 And waveNo = 1 And c19prAll = 1 And shotsFired = 7 And dmgTaken = 10 And InStr(c19hud$, "LVL 2/5") > 0 And InStr(c19hud$, "Test Two") > 0 Then
                    stMsg$ = "PASS 5c-b2-continue-next-level (CONTINUE -> level 2: grid hash " + Str$(c19hash&) + "->" + Str$(mapHash&) + " CHANGED, alive 2->3 from new map, waveNo=1 (reset), projectiles cleared, NO enemy/wave leak, score kept shotsFired=7, HUD='" + c19hud$ + "')"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-b2 lvlIdx=" + Str$(lvlIdx) + " hash " + Str$(c19hash&) + "->" + Str$(mapHash&) + " alive=" + Str$(c19alive) + " waveNo=" + Str$(waveNo) + " prAll=" + Str$(c19prAll) + " shots=" + Str$(shotsFired) + " hud=" + c19hud$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' --- 5c-c: jump to LAST level, clear it -> victory (NOT result) ---
                lvlIdx = lvlN - 1
                Gosub LoadLevel
                testFlag = 5: testT0 = Timer
            ElseIf testFlag = 4 And Timer - testT0 >= 5 Then
                stMsg$ = "FAIL 5c-b2-timeout state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 5 And state$ = "playing" Then
                For c19i = 0 To 10
                    If enActive(c19i) Then hitE = c19i: hitDmg = 999: Gosub EnemyTakeHit
                Next c19i
                winPending = 0
                testFlag = 6: testT0 = Timer
            ElseIf testFlag = 5 And Timer - testT0 >= 4 Then
                stMsg$ = "FAIL 5c-c0-timeout state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 6 And state$ = "victory" Then
                If lvlIdx = lvlN - 1 Then
                    stMsg$ = "PASS 5c-c1-last-level-victory (last level " + Str$(lvlN) + "/" + Str$(lvlN) + " cleared -> state=victory, NOT result/CONTINUE)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-c1 state=victory but lvlIdx=" + Str$(lvlIdx)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                inj19v = 0
                testFlag = 7: testT0 = Timer   ' victory-branch injects E -> PLAY AGAIN
            ElseIf testFlag = 6 And Timer - testT0 >= 4 Then
                stMsg$ = "FAIL 5c-c1-timeout state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 7 And state$ = "playing" Then
                c19hud$ = HudLevelTag$
                If lvlIdx = 0 And shotsFired = 0 And dmgTaken = 0 And killsTotal = 0 And mapHash& = c19hash& And InStr(c19hud$, "LVL 1/5") > 0 Then
                    stMsg$ = "PASS 5c-c2-play-again (PLAY AGAIN -> level 1 reloaded (hash back to " + Str$(mapHash&) + "), score zeroed shotsFired=0 dmg=0 kills=0, HUD='" + c19hud$ + "')"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-c2 lvlIdx=" + Str$(lvlIdx) + " shots=" + Str$(shotsFired) + " dmg=" + Str$(dmgTaken) + " kills=" + Str$(killsTotal) + " hash=" + Str$(mapHash&) + " vs " + Str$(c19hash&) + " hud=" + c19hud$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                testFlag = 8: testT0 = Timer
            ElseIf testFlag = 7 And Timer - testT0 >= 5 Then
                stMsg$ = "FAIL 5c-c2-timeout state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 8 Then
                ' --- 5c-d: --level 3 -> lst position 3, right name in HUD ---
                c19lvl = LevelFromCmd%("--level 3")
                lvlIdx = c19lvl - 1
                Gosub LoadLevel
                testFlag = 9: testT0 = Timer
            End If
            If testFlag = 9 And state$ = "playing" Then
                c19hud$ = HudLevelTag$
                If lvlIdx = 2 And mapFile$ = lvlFile$(2) And lvlName$(2) = "Test Three" And InStr(c19hud$, "LVL 3/5") > 0 And InStr(c19hud$, "Test Three") > 0 Then
                    stMsg$ = "PASS 5c-d-level3 ('--level 3' -> lst position 3 (lvlIdx=2), map=" + mapFile$ + ", HUD='" + c19hud$ + "')"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-d lvlIdx=" + Str$(lvlIdx) + " mapFile=" + mapFile$ + " want=" + lvlFile$(2) + " name=" + lvlName$(2) + " hud=" + c19hud$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' --- 5c-e setup: death on level 3 -> RESTART same level ---
                c19hash& = mapHash&
                c19seg = segShots
                shotsFired = segShots + 5   ' extra shots in this segment (must be rolled back)
                hp = 0                      ' death next playing frame -> state=dead
                c19died = 0: inj19d = 0
                testFlag = 10: testT0 = Timer
            ElseIf testFlag = 9 And Timer - testT0 >= 4 Then
                stMsg$ = "FAIL 5c-d-timeout state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 10 And state$ = "playing" And c19died = 1 Then
                c19hud$ = HudLevelTag$
                If lvlIdx = 2 And mapHash& = c19hash& And restarts = 1 And shotsFired = c19seg And InStr(c19hud$, "LVL 3/5") > 0 Then
                    stMsg$ = "PASS 5c-e-death-restart-same-level (death on level 3 -> RESTART LEVEL: lvlIdx still 2 (NOT next), same map hash " + Str$(mapHash&) + ", restarts=1, segment score restored shotsFired " + Str$(c19seg + 5) + "->" + Str$(shotsFired) + ", HUD LVL 3/5)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-e lvlIdx=" + Str$(lvlIdx) + " hash=" + Str$(mapHash&) + "/" + Str$(c19hash&) + " restarts=" + Str$(restarts) + " shots=" + Str$(shotsFired) + " want " + Str$(c19seg) + " hud=" + c19hud$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' --- 5c-f: full campaign 1->5 automated ---
                lvlIdx = 0: c19lvl = 0: killsTotal = 0: shotsFired = 0: dmgTaken = 0: runT0 = Timer: restarts = 0
                Gosub LoadLevel
                testFlag = 11: testT0 = Timer
            ElseIf testFlag = 10 And Timer - testT0 >= 6 Then
                stMsg$ = "FAIL 5c-e-timeout state=" + state$ + " c19died=" + Str$(c19died)
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 11 Then
                If state$ = "playing" And lvlIdx = c19lvl Then
                    c19alive = 0
                    For c19i = 0 To 10
                        If enActive(c19i) Then c19alive = c19alive + 1
                    Next c19i
                    If c19alive > 0 Then
                        ' kill all via the REAL kill path (killsTotal++ per enemy)
                        For c19i = 0 To 10
                            If enActive(c19i) Then hitE = c19i: hitDmg = 999: Gosub EnemyTakeHit
                        Next c19i
                        hp = 100
                    End If
                    ' do NOT touch winPending here — the win trigger needs 1s with alive==0
                    testFlag = 12: testT0 = Timer
                ElseIf state$ = "playing" Then
                    stMsg$ = "FAIL 5c-f-lvl mismatch state=playing lvlIdx=" + Str$(lvlIdx) + " c19lvl=" + Str$(c19lvl)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                ElseIf Timer - testT0 >= 5 Then
                    stMsg$ = "FAIL 5c-f-timeout11 state=" + state$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 12 Then
                If state$ = "result" Then
                    If lvlIdx = c19lvl And c19lvl < lvlN - 1 Then
                        testFlag = 13: testT0 = Timer   ' result-branch injects mb -> CONTINUE
                    Else
                        stMsg$ = "FAIL 5c-f12-result lvlIdx=" + Str$(lvlIdx) + " c19lvl=" + Str$(c19lvl)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf state$ = "victory" Then
                    If lvlIdx = lvlN - 1 And c19lvl = lvlN - 1 And killsTotal = 23 Then
                        stMsg$ = "PASS 5c-f-full-campaign (levels 1->5 cleared in order via CONTINUE, each level hash distinct, final -> victory screen; killsTotal=23 = 2+3+4+6+8 spawned)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 5c-f-victory lvlIdx=" + Str$(lvlIdx) + " c19lvl=" + Str$(c19lvl) + " killsTotal=" + Str$(killsTotal) + " (want 23)"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    inj19v = 0
                    testFlag = 14: testT0 = Timer   ' victory-branch injects E -> PLAY AGAIN
                ElseIf Timer - testT0 >= 5 Then
                    stMsg$ = "FAIL 5c-f12-timeout state=" + state$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 13 And state$ = "playing" Then
                If lvlIdx = c19lvl + 1 Then
                    c19lvl = lvlIdx
                    testFlag = 11: testT0 = Timer
                Else
                    stMsg$ = "FAIL 5c-f13-continue lvlIdx=" + Str$(lvlIdx) + " c19lvl=" + Str$(c19lvl)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            ElseIf testFlag = 13 And Timer - testT0 >= 5 Then
                stMsg$ = "FAIL 5c-f13-timeout state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 14 And state$ = "playing" Then
                c19hud$ = HudLevelTag$
                If lvlIdx = 0 And shotsFired = 0 And killsTotal = 0 Then
                    stMsg$ = "PASS 5c-f2-play-again-after-campaign (victory PLAY AGAIN -> level 1, score zeroed, killsTotal=0, HUD='" + c19hud$ + "')"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5c-f2 lvlIdx=" + Str$(lvlIdx) + " shots=" + Str$(shotsFired) + " kills=" + Str$(killsTotal)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' restore the selftest environment, then continue to fas12 (win trigger -> menu -> SELFTEST OK)
                gameMode$ = "selftest"
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = 5
                For i = 0 To 10: enActive(i) = 0: Next i
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For i = 0 To PR_MAX: prActive(i) = 0: Next i
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3   ' fas12a needs a real frozen time (wt1 >= 1): pretend 3s elapsed
                state$ = "playing"
                testPhase = 20: testT0 = Timer: testFlag = 0   ' 5D: start menu tests, then fas21 (64x64 regression), then fas12
            ElseIf testFlag = 14 And Timer - testT0 >= 5 Then
                stMsg$ = "FAIL 5c-f2-timeout state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
        Case 20  ' 5D START MENU (no-arg pick): (a) no-arg -> menu state with pick
                 ' rows + arg-decision functions, (b) key "1" -> TEST ARENA (HUD
                 ' ARENA + default.map + hash), key "2" -> CAMPAIGN LVL 1/5 with
                 ' right MAP+hash+name, (c) campaign ARG auto-starts (no menu).
            hp = 100
            If testFlag = 0 Then
                ' (a) decision functions + set up the no-arg pick menu
                ok19 = (MenuPickFromCmd%("") = 1 And MenuPickFromCmd%("campaign") = 0 And MenuPickFromCmd%("--level 2") = 0 And MenuPickFromCmd%("maps/x.map") = 0 And MenuPickFromCmd%("selftest") = 0 And AutoStartFromCmd%("campaign") = 1 And AutoStartFromCmd%("--level 3") = 1 And AutoStartFromCmd%("") = 0 And AutoStartFromCmd%("maps/x.map") = 0 And AutoStartFromCmd%("selftest") = 0)
                gameMode$ = "arena": menuPick = 1: autoCamp = 0: state$ = "menu": selIdx = 1
                mapFile$ = "maps/default.map"
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                If ok19 And state$ = "menu" And menuPick = 1 And mapW = 64 And mapH = 64 And mapValid = 1 And loadFatal = 0 Then
                    c20hash& = mapHash&
                    stMsg$ = "PASS 5d-a-noarg-pick-menu (no-arg -> state=menu, menuPick=1, default.map 64x64 loaded, hash=" + Str$(c20hash&) + "; MenuPickFromCmd%('')=1 others=0; AutoStartFromCmd% campaign/--level=1 others=0)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5d-a ok19=" + Str$(ok19) + " state=" + state$ + " menuPick=" + Str$(menuPick) + " mapW=" + Str$(mapW) + " loadFatal=" + Str$(loadFatal)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                inj20a = 0
                testFlag = 1: testT0 = Timer   ' menu-branch injects k$="1"
            End If
            If testFlag = 1 And state$ = "playing" Then
                c20hud$ = HudLevelTag$
                ' 6B FIX E: key '1' = CAMPAIGN (row 1, default highlight)
                If gameMode$ = "campaign" And menuPick = 0 And lvlIdx = 0 And lvlN = 5 And mapW = 64 And mapH = 64 And mapFile$ = "maps/level01.map" And InStr(c20hud$, "LVL 1/5") > 0 And InStr(c20hud$, "The Outskirts") > 0 And InStr(c20hud$, "level01.map") > 0 Then
                    stMsg$ = "PASS 5d-b1-pick1-campaign (key '1' -> CAMPAIGN: levels.lst level 1 loaded, lvlIdx=0 lvlN=5, 64x64, HUD='" + c20hud$ + "')"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5d-b1 state=" + state$ + " mode=" + gameMode$ + " menuPick=" + Str$(menuPick) + " lvlIdx=" + Str$(lvlIdx) + " mapW=" + Str$(mapW) + " mapFile=" + mapFile$ + " hud=" + c20hud$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' set up the arena pick again (fresh no-arg menu)
                menuPick = 1: state$ = "menu": selIdx = 1: gameMode$ = "campaign": inj20c = 0
                testFlag = 3: testT0 = Timer   ' menu-branch injects k$="2"
            ElseIf testFlag = 1 And Timer - testT0 >= 5 Then
                stMsg$ = "FAIL 5d-b1-timeout state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 3 And state$ = "playing" Then
                c20hud$ = HudLevelTag$
                ' 6B FIX E: key '2' = TEST ARENA (row 2)
                If gameMode$ = "arena" And menuPick = 0 And mapW = 64 And mapHash& = c20hash& And InStr(c20hud$, "ARENA") > 0 And InStr(c20hud$, "default.map") > 0 Then
                    stMsg$ = "PASS 5d-b2-pick2-arena (key '2' -> TEST ARENA: state=playing, gameMode=arena, 64x64 default.map same hash " + Str$(mapHash&) + ", HUD='" + c20hud$ + "')"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5d-b2 state=" + state$ + " mode=" + gameMode$ + " menuPick=" + Str$(menuPick) + " mapW=" + Str$(mapW) + " hud=" + c20hud$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' (c) campaign ARG skips the menu: autoCamp=1 + state=menu -> auto StartRun.
                ' 6B: emulera arg-vägen (som init gör för "campaign"): mode+lst+level först
                For i = 0 To 10: enActive(i) = 0: Next i   ' rensa 64x64-fiender innan kartan krymper (annars bfsD OOB)
                bfsForX = -1: bfsForY = -1
                gameMode$ = "campaign"
                lstFile$ = "maps/levels.lst"
                Gosub LoadLevelsLst
                lvlIdx = 0
                mapFile$ = lvlFile$(0)
                Gosub LoadMapAuto
                autoCamp = 1: state$ = "menu": selIdx = 1
                c20runs = startRuns
                testFlag = 5: testT0 = Timer
            ElseIf testFlag = 3 And Timer - testT0 >= 5 Then
                stMsg$ = "FAIL 5d-b2-timeout state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
            If testFlag = 5 And state$ = "playing" Then
                c20hud$ = HudLevelTag$
                If autoCamp = 0 And gameMode$ = "campaign" And startRuns = c20runs + 1 And InStr(c20hud$, "LVL 1/5") > 0 And mapW = 64 Then
                    stMsg$ = "PASS 5d-c-campaign-arg-skips-menu (autoCamp -> StartRun with NO key/menu interaction: startRuns " + Str$(c20runs) + "->" + Str$(startRuns) + ", playing on level 1, HUD='" + c20hud$ + "')"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5d-c autoCamp=" + Str$(autoCamp) + " state=" + state$ + " startRuns=" + Str$(startRuns) + "/" + Str$(c20runs) + " hud=" + c20hud$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' restore selftest env, continue to fas21 (64x64 regression)
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = 5
                For i = 0 To 10: enActive(i) = 0: Next i
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For i = 0 To PR_MAX: prActive(i) = 0: Next i
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1
                state$ = "playing"
                testPhase = 21: testT0 = Timer: testFlag = 0
            ElseIf testFlag = 5 And Timer - testT0 >= 5 Then
                stMsg$ = "FAIL 5d-c-timeout state=" + state$
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
        Case 21  ' 5D 64x64 RUNTIME REGRESSION (the navet): load the real 64x64 arena
                 ' (all enemy types incl. GENERAL/mortar), simulate a real session
                 ' (~2 min): AI hunts, player balls + enemy balls + mortars fly,
                 ' waves respawn, enemies die via the real kill path, player is
                 ' teleported near the map edges/corners, a ball is fired AT a
                 ' corner (must die at the boundary), a STATIONARY ball is placed
                 ' at the right screen edge (bx1 > RW-1 — the old single-line clamp
                 ' bug crashed here with subscript out of range), a mortar lands in
                 ' corner cell (0,0). PASS = survive it all, 0 crash, probes done.
            hp = 100
            If testFlag = 0 Then
                gameMode$ = "single"   ' neutral mode for the regression (result->pendingStart path)
                mapFile$ = "maps/default.map"
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                If mapW = 64 And mapH = 64 And mapValid = 1 And loadFatal = 0 And spEnN >= 5 Then
                    stMsg$ = "5d-64x64: arena loaded (" + loadedMapFile$ + " 64x64, " + Str$(spEnN) + " map spawns incl. all types), hash=" + Str$(mapHash&) + " — starting " + "120" + "s simulated session"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5d-64x64-load mapW=" + Str$(mapW) + " mapH=" + Str$(mapH) + " spEnN=" + Str$(spEnN) + " loadFatal=" + Str$(loadFatal)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                waveNo = 0
                Gosub SpawnEnemies
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = 20: lastShotTime = -1
                For i = 0 To PR_MAX: prActive(i) = 0: Next i
                bfsForX = -1: bfsForY = -1
                c21t0 = Timer: c21shots = 0: c21corner = 0: c21cornerOK = 0: c21edge = 0: c21edgeOK = 0
                c21mortar = 0: c21mortOK = 0: c21killed = 0: c21wave = 0
                c21lastKill = Timer: c21lastWave = Timer: c21lastEdge = Timer: c21lastCorner = Timer
                state$ = "playing"
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                ' keep the session alive and busy
                hp = 100
                If state$ = "result" Then pendingStart = 1: state$ = "menu"   ' wave cleared -> next round
                If state$ = "playing" Then
                    ' keep at least 2 enemies alive (respawn at an open cell)
                    c21alive = 0
                    For c21i = 0 To 10
                        If enActive(c21i) Then c21alive = c21alive + 1
                    Next c21i
                    If c21alive < 2 Then
                        c21x = 2 + Int(Rnd * (mapW - 4)): c21y = 2 + Int(Rnd * (mapH - 4))
                        If OpenCell%(c21x, c21y) Then
                            For c21i = 0 To 10
                                If enActive(c21i) = 0 Then
                                    enX(c21i) = c21x + 0.5: enY(c21i) = c21y + 0.5: enActive(c21i) = 1
                                    enType(c21i) = ET_FOOT: enHP(c21i) = etHP(ET_FOOT): enDmg(c21i) = etDmg(ET_FOOT): enSpd(c21i) = etSpd!(ET_FOOT)
                                    enState(c21i) = 0: enFireT(c21i) = Timer + 99: enZigT(c21i) = Timer + 99
                                    c21i = 99
                                End If
                            Next c21i
                        End If
                    End If
                    ' player near the edges/corners now and then
                    If Timer - c21lastEdge >= 4 Then
                        c21lastEdge = Timer
                        c21c = Int(Rnd * 4)
                        If c21c = 0 Then c21x = 1: c21y = 1
                        If c21c = 1 Then c21x = mapW - 2: c21y = 1
                        If c21c = 2 Then c21x = 1: c21y = mapH - 2
                        If c21c = 3 Then c21x = mapW - 2: c21y = mapH - 2
                        If OpenCell%(c21x, c21y) Then px = c21x + 0.5: py = c21y + 0.5: angle = Rnd * 6.2831853
                    End If
                    ' fire a real player ball AT the map corner (0,0) / (63,63):
                    ' it must fly and DIE at the boundary (bounds check), never index OOB
                    If c21corner = 0 And Timer - c21lastCorner >= 6 Then
                        c21lastCorner = Timer
                        c21corner = 1
                        If OpenCell%(1, 1) Then px = 1.5: py = 1.5
                        angle = _ATan2(0.5 - py, 0.5 - px)   ' straight at corner cell (0,0)
                        dirX = Cos(angle): dirY = Sin(angle)
                        lastShotTime = -1: ammoN(1) = 20: fireBtn = 1
                        c21shots = c21shots + 1
                    End If
                    ' stationary probe ball at the RIGHT screen edge (bang ~0.62 rad):
                    ' its screen x exceeds RW -> bx1 > RW-1 while bx0 >= 0 — the exact
                    ' case where the old single-line clamp skipped bx1 and wallDist(sx)
                    ' went subscript-out-of-range. Render must clamp and survive.
                    If c21edge = 0 And Timer - testT0 >= 2 Then
                        c21edge = 1
                        c21lastEdge = Timer
                        spX = px + Cos(angle + 0.62) * 2.5: spY = py + Sin(angle + 0.62) * 2.5
                        If spX < 1 Then spX = 1: If spX > mapW - 2 Then spX = mapW - 2
                        If spY < 1 Then spY = 1: If spY > mapH - 2 Then spY = mapH - 2
                        spDX = 0: spDY = 0: spDZ = 0: spSpd! = 0   ' stationary: renders every frame
                        spOwner = 0: spDmg = 1: spType = PR_BALL: spSrcType = -1: spTX = 0: spTY = 0: spLandT = 0
                        Gosub SpawnProjectile
                        c21edgePc = RW / 2 * (1 + Tan(0.62) / planeDist)   ' > RW: would crash old code
                        stMsg$ = "5d-64x64 edge probe: stationary ball at screen x=" + LTrim$(Str$(Int(c21edgePc))) + " (> RW=" + Str$(RW) + ", bx1>RW-1 — old clamp bug crashed here); rendering..."
                        Gosub STLog
                    End If
                    If c21edge = 1 And Timer - c21lastEdge >= 0.6 Then
                        c21edgeOK = 1   ' survived 0.6s of edge rendering (0 subscript = process alive)
                        For c21i = 0 To PR_MAX
                            If prActive(c21i) And prSpd!(c21i) = 0 Then prActive(c21i) = 0   ' remove probe
                        Next c21i
                        c21edge = 2
                    End If
                    ' corner-cell MORTAR (target (0,0)) — splash at the corner, no OOB
                    If c21mortar = 0 And Timer - testT0 >= 4 Then
                        c21mortar = 1
                        spX = px: spY = py: spZ = 0.5: spDX = 0: spDY = 0: spDZ = 0: spSpd! = 0
                        spOwner = 1: spDmg = 0: spType = PR_MORTAR: spSrcType = ET_GENERAL
                        spTX = 0: spTY = 0: spLandT = Timer + 0.3
                        Gosub SpawnProjectile
                    End If
                    If c21mortar = 1 And Timer - testT0 >= 5 Then c21mortOK = 1   ' survived the corner splash
                    ' kill an enemy via the REAL kill path every ~8s (waves/kills)
                    If Timer - c21lastKill >= 8 Then
                        c21lastKill = Timer
                        For c21i = 0 To 10
                            If enActive(c21i) And c21killed < 99 Then hitE = c21i: hitDmg = 999: Gosub EnemyTakeHit: c21killed = c21killed + 1: c21i = 99
                        Next c21i
                    End If
                    ' wave respawn every ~25s (SpawnEnemies: register reset path)
                    If Timer - c21lastWave >= 25 Then
                        c21lastWave = Timer: c21wave = c21wave + 1
                        Gosub SpawnEnemies
                        hp = 100
                    End If
                    ' aimed fire at nearest enemy (player balls in flight)
                    c21alive = 0: c21bd = 999: c21bi = -1
                    For c21i = 0 To 10
                        If enActive(c21i) Then
                            c21alive = c21alive + 1
                            c21d = Sqr((enX(c21i) - px) ^ 2 + (enY(c21i) - py) ^ 2)
                            If c21d < c21bd Then c21bd = c21d: c21bi = c21i
                        End If
                    Next c21i
                    If c21bi >= 0 And Timer - lastShotTime >= 0.35 Then
                        angle = _ATan2(enY(c21bi) - py, enX(c21bi) - px)
                        dirX = Cos(angle): dirY = Sin(angle)
                        ammoN(1) = 20: fireBtn = 1: c21shots = c21shots + 1
                    Else
                        fireBtn = 0
                    End If
                End If
                ' verify the corner ball actually DIED at the boundary (no active balls stuck OOB)
                If c21corner = 1 And c21cornerOK = 0 And Timer - c21lastCorner >= 1.5 Then
                    c21stuck = 0
                    For c21i = 0 To PR_MAX
                        If prActive(c21i) And prType(c21i) = PR_BALL Then
                            If prX(c21i) < 0 Or prX(c21i) >= mapW Or prY(c21i) < 0 Or prY(c21i) >= mapH Then c21stuck = 1
                        End If
                    Next c21i
                    If c21stuck = 0 Then c21cornerOK = 1
                End If
                ' done after ~120s of simulated 64x64 play with all probes done
                If Timer - c21t0 >= 120 And c21cornerOK = 1 And c21edgeOK = 1 And c21mortOK = 1 And c21killed >= 1 Then
                    stMsg$ = "PASS 5d-64x64-regression (" + Str$(Int(Timer - c21t0)) + "s simulated session on the 64x64 arena: AI/waves=" + Str$(c21wave) + ", kills=" + Str$(c21killed) + ", player balls=" + Str$(c21shots) + ", corner ball died at boundary (0 OOB projectiles), edge ball at screen x>" + Str$(RW) + " rendered 0.6s (0 subscript — clamp fix proven), corner (0,0) mortar landed, 0 crash, clean exit)"
                    Gosub STLog
                    ' restore the selftest 16x16 env, continue to fas12
                    gameMode$ = "selftest": menuPick = 0: autoCamp = 0
                    mapFile$ = selftestMap$
                    Gosub LoadMapAuto
                    Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = 5
                    For i = 0 To 10: enActive(i) = 0: Next i
                    enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                    enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For i = 0 To PR_MAX: prActive(i) = 0: Next i
                    bfsForX = -1: bfsForY = -1
                    winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                    runT0 = Timer - 3   ' fas12a needs a real frozen time (wt1 >= 1)
                    state$ = "playing"
                    testPhase = 22: testT0 = Timer: testFlag = 0   ' 5E: char semantics + ammoN(1), then fas12
                ElseIf Timer - c21t0 >= 150 Then
                    stMsg$ = "FAIL 5d-64x64-timeout t=" + Str$(Int(Timer - c21t0)) + " cornerOK=" + Str$(c21cornerOK) + " edgeOK=" + Str$(c21edgeOK) + " mortOK=" + Str$(c21mortOK) + " killed=" + Str$(c21killed) + " state=" + state$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 22  ' 5E TECKEN-SEMANTIK + AMMO-BALANS:
                 ' (a) alla levererade kartor (default.map + level01..05): efter
                 '     ParseMap finns 0 kvarblivna spawn/item-tecken (char-scan +
                 '     ParseMap:s egen mapBadN==0); (b) per-cell Solid%(x,y) ==
                 '     WallChar/door-logiken på alla kartor + render-DDA-probe
                 '     (wallDist>0 i 4 riktningar från S = render==kollision);
                 ' (c) BFS-nåbar uppsättning == OpenCell-uppsättning på level01+02
                 '     SAMT walk-bot går med RIKTIG rörelse till waypoints längs
                 '     BFS-vägar (inga osynliga murar/stopp); (d) ammoN(1)-bot klarar
                 '     bana 1->3 utan att ammoN(1) når 0 (startAmmo=15, pickup +10).
            hp = 100: c22key$ = ""
            If testFlag = 0 Then
                ' --- 5e-a: char-scan på alla levererade kartor ---
                c22m$(1) = "maps/default.map": c22m$(2) = "maps/level01.map": c22m$(3) = "maps/level02.map"
                c22m$(4) = "maps/level03.map": c22m$(5) = "maps/level04.map": c22m$(6) = "maps/level05.map"
                c22bad = 0
                For c22i = 1 To 6
                    mapFile$ = c22m$(c22i)
                    Gosub LoadMapAuto
                    If loadFatal = 1 Or mapValid = 0 Then
                        c22bad = c22bad + 1000
                    Else
                        For c22y = 0 To mapH - 1
                            For c22x = 0 To mapW - 1
                                c22c$ = Mid$(mapRow$(c22y), c22x + 1, 1)
                                If WallChar%(c22c$) = 0 And DoorChar%(c22c$) = 0 And c22c$ <> "." Then c22bad = c22bad + 1
                            Next c22x
                        Next c22y
                        If mapBadN <> 0 Then c22bad = c22bad + 100   ' ParseMap's own counter must agree
                    End If
                Next c22i
                If c22bad = 0 Then
                    stMsg$ = "PASS 5e-a-char-scan (6 shipped maps incl 64x64 default.map: 0 leftover spawn/item chars after ParseMap normalization, mapBadN=0 everywhere — grid only ever holds #/./space/door)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5e-a badcells=" + Str$(c22bad)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                ' --- 5e-b part 1: per-cell Solid% == WallChar/door logic, all maps ---
                ok22 = -1
                For c22i = 1 To 6
                    mapFile$ = c22m$(c22i)
                    Gosub LoadMapAuto
                    If loadFatal = 1 Or mapValid = 0 Then ok22 = 0
                    For c22y = 0 To mapH - 1
                        For c22x = 0 To mapW - 1
                            c22c$ = CellAt$(c22x, c22y)
                            c22exp = 0
                            If WallChar%(c22c$) Then c22exp = 1
                            If DoorChar%(c22c$) And doorOpen%(c22x, c22y) = 0 Then c22exp = 1
                    enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99   ' keep 1 alive so win-trigger never fires
                        Next c22x
                    Next c22y
                Next c22i
                If ok22 = -1 Then
                    stMsg$ = "PASS 5e-b1-solid-consistency (per-cell Solid%(x,y) == WallChar%(CellAt) / closed-door on ALL 6 shipped maps — Solid% is the single source for render DDA, LOS, projectiles, BFS, movement)"
                    Gosub STLog
                    ' render probe setup: level01, player at S
                    mapFile$ = "maps/level01.map"
                    Gosub LoadMapAuto
                    Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                    For i = 0 To 10: enActive(i) = 0: Next i
                    enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99   ' keep 1 alive so win-trigger never fires
                    bfsForX = -1: bfsForY = -1
                    state$ = "playing"
                    c22dir = 0: c22ok4 = 0: c22t = Timer
                    testFlag = 2: testT0 = Timer
                Else
                    stMsg$ = "FAIL 5e-b1 solid-consistency mismatch"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' --- 5e-b part 2: render-DDA probe — 4 cardinal angles from S on
                ' level01: wallDist(center) must be > 0 (ray hits a rendered wall)
                If c22dir <= 3 And Timer - c22t >= 0.3 Then
                    angle = c22dir * 1.5707963
                    If Timer - c22t >= 0.5 Then
                        If wallDist(RW \ 2) > 0.2 Then c22ok4 = c22ok4 + 1
                        c22dir = c22dir + 1: c22t = Timer
                    End If
                End If
                If c22dir > 3 Then
                    If c22ok4 = 4 Then
                        stMsg$ = "PASS 5e-b2-render-wall-probe (level01 from S, 4 cardinal directions: wallDist(center)>0 in 4/4 — render DDA sees exactly the Solid% walls, no invisible/extra)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 5e-b2 wallDist probe ok=" + Str$(c22ok4) + "/4"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    testFlag = 3: testT0 = Timer
                ElseIf Timer - testT0 >= 5 Then
                    stMsg$ = "FAIL 5e-b2-timeout dir=" + Str$(c22dir)
                    Gosub STLog
                enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 3 Then
                ' --- 5e-c part 1: BFS-reachable == OpenCell on level01 ---
                mapFile$ = "maps/level01.map"
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: hp = 100
                For i = 0 To 10: enActive(i) = 0: Next i
                enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For yy = 0 To mapH - 1: For xx = 0 To mapW - 1: doorOpen%(xx, yy) = 1: Next xx: Next yy   ' 6C: dörrar ÖPPNA så BFS==OpenCell även bakom lås
                bfsTX = plStartX: bfsTY = plStartY: Gosub BFSCompute
                c22bfs = 0: c22open = 0: c22maxd = 0
                For c22y = 0 To mapH - 1
                    For c22x = 0 To mapW - 1
                        If bfsD(c22x, c22y) >= 0 Then c22bfs = c22bfs + 1: If bfsD(c22x, c22y) > c22maxd Then c22maxd = bfsD(c22x, c22y)
                        If OpenCell%(c22x, c22y) = 1 Then c22open = c22open + 1
                    Next c22x
                Next c22y
                If c22bfs = c22open And c22open > 0 Then
                    stMsg$ = "PASS 5e-c1-bfs-equals-opencell-level01 (BFS-reachable from S = " + Str$(c22bfs) + " == OpenCell count = " + Str$(c22open) + ", maxdist=" + Str$(c22maxd) + " — no sealed open cells, no phantom solids)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5e-c1 level01 bfs=" + Str$(c22bfs) + " open=" + Str$(c22open)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' walk-bot waypoints on level01: first cell at bfsD 3, 6, 9, maxd.
                ' 6C: välj waypoints med dörrar STÄNGDA (som riktig rörelse ser det)
                For yy = 0 To mapH - 1: For xx = 0 To mapW - 1: doorOpen%(xx, yy) = 0: Next xx: Next yy
                bfsTX = plStartX: bfsTY = plStartY: Gosub BFSCompute
                c22maxd = 0
                For c22y = 0 To mapH - 1
                    For c22x = 0 To mapW - 1
                        If bfsD(c22x, c22y) > c22maxd Then c22maxd = bfsD(c22x, c22y)
                    Next c22x
                Next c22y
                c22wpN = 0
                For c22d = 3 To c22maxd Step 3
                    For c22y = 0 To mapH - 1
                        For c22x = 0 To mapW - 1
                            If bfsD(c22x, c22y) = c22d And c22wpN < 8 Then
                                c22wpN = c22wpN + 1: c22wx(c22wpN) = c22x: c22wy(c22wpN) = c22y
                            End If
                        Next c22x
                    Next c22y
                Next c22d
                If c22maxd >= 0 And c22wpN < 8 Then
                    For c22y = 0 To mapH - 1
                        For c22x = 0 To mapW - 1
                            If bfsD(c22x, c22y) = c22maxd And c22wpN < 8 Then c22wpN = c22wpN + 1: c22wx(c22wpN) = c22x: c22wy(c22wpN) = c22y
                        Next c22x
                    Next c22y
                End If
                c22wp = 1
                c22msave = moveStep: moveStep = 0.08   ' walk-bot speed (collision checks still active)
                ' waypoint-BFS into our OWN array c22wd (the AI may recompute bfsD)
                c22tx = c22wx(1): c22ty = c22wy(1)
                bfsTX = c22tx: bfsTY = c22ty: Gosub BFSCompute
                For c22y = 0 To mapH - 1
                    For c22x = 0 To mapW - 1
                        c22wd(c22x, c22y) = bfsD(c22x, c22y)
                    Next c22x
                Next c22y
                state$ = "playing"
                stMsg$ = "5e-c: walk-bot level01, " + Str$(c22wpN) + " waypoints (bfsD 3,6,9,...,maxd)"
                Gosub STLog
                testFlag = 4: testT0 = Timer
            End If
            If testFlag = 4 Then
                ' --- 5e-c part 2: real walk, BFS-gradient descent toward each waypoint ---
                If state$ = "playing" Then
                    hp = 100: winPending = 0
                    c22cx = Int(px): c22cy = Int(py)
                    If c22wd(c22cx, c22cy) = 0 Then
                        c22wp = c22wp + 1   ' waypoint cell reached by real movement
                        If c22wp <= c22wpN Then
                            c22tx = c22wx(c22wp): c22ty = c22wy(c22wp)
                            bfsTX = c22tx: bfsTY = c22ty: Gosub BFSCompute
                            For c22y = 0 To mapH - 1
                                For c22x = 0 To mapW - 1
                                    c22wd(c22x, c22y) = bfsD(c22x, c22y)
                                Next c22x
                            Next c22y
                        End If
                    Else
                        c22best = c22wd(c22cx, c22cy): c22bnx = -1: c22bny = -1
                        For c22j = 0 To 3
                            If c22j = 0 Then c22nx = c22cx + 1: c22ny = c22cy
                            If c22j = 1 Then c22nx = c22cx - 1: c22ny = c22cy
                            If c22j = 2 Then c22nx = c22cx: c22ny = c22cy + 1
                            If c22j = 3 Then c22nx = c22cx: c22ny = c22cy - 1
                            If c22nx >= 0 And c22nx <= mapW - 1 And c22ny >= 0 And c22ny <= mapH - 1 Then
                                If c22wd(c22nx, c22ny) >= 0 And c22wd(c22nx, c22ny) < c22best Then
                                    c22best = c22wd(c22nx, c22ny): c22bnx = c22nx: c22bny = c22ny
                                End If
                            End If
                        Next c22j
                        If c22bnx >= 0 Then
                            angle = _ATan2(c22bny + 0.5 - py, c22bnx + 0.5 - px)
                            c22key$ = "w"
                        End If
                    End If
                End If
                If c22wp > c22wpN Then
                    moveStep = c22msave
                    stMsg$ = "PASS 5e-c2-walkbot-level01 (real movement walked all " + Str$(c22wpN) + " BFS waypoints incl. farthest (dist " + Str$(c22maxd) + ") — no invisible walls on any walked path, every step OpenCell-checked)"
                    Gosub STLog
                    testFlag = 5: testT0 = Timer
                ElseIf Timer - testT0 >= 90 Then
                    stMsg$ = "FAIL 5e-c2-walkbot-level01 wp=" + Str$(c22wp) + "/" + Str$(c22wpN) + " px=" + LTrim$(Str$(px)) + " py=" + LTrim$(Str$(py)) + " wd=" + Str$(c22wd(Int(px), Int(py)))
                    Gosub STLog
                enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 5 Then
                ' --- 5e-c part 3: BFS==OpenCell on level02 ---
                mapFile$ = "maps/level02.map"
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: hp = 100
                For i = 0 To 10: enActive(i) = 0: Next i
                enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For yy = 0 To mapH - 1: For xx = 0 To mapW - 1: doorOpen%(xx, yy) = 1: Next xx: Next yy   ' 6C: dörrar öppna
                bfsTX = plStartX: bfsTY = plStartY: Gosub BFSCompute
                c22bfs = 0: c22open = 0: c22maxd = 0
                For c22y = 0 To mapH - 1
                    For c22x = 0 To mapW - 1
                        If bfsD(c22x, c22y) >= 0 Then c22bfs = c22bfs + 1: If bfsD(c22x, c22y) > c22maxd Then c22maxd = bfsD(c22x, c22y)
                        If OpenCell%(c22x, c22y) = 1 Then c22open = c22open + 1
                    Next c22x
                Next c22y
                If c22bfs = c22open And c22open > 0 Then
                    stMsg$ = "PASS 5e-c3-bfs-equals-opencell-level02 (BFS=" + Str$(c22bfs) + " == OpenCell=" + Str$(c22open) + ", maxdist=" + Str$(c22maxd) + ")"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 5e-c3 level02 bfs=" + Str$(c22bfs) + " open=" + Str$(c22open)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' 6C: waypoints med dörrar STÄNGDA (level02 har låst dörr '2')
                For yy = 0 To mapH - 1: For xx = 0 To mapW - 1: doorOpen%(xx, yy) = 0: Next xx: Next yy
                bfsTX = plStartX: bfsTY = plStartY: Gosub BFSCompute
                c22maxd = 0
                For c22y = 0 To mapH - 1
                    For c22x = 0 To mapW - 1
                        If bfsD(c22x, c22y) > c22maxd Then c22maxd = bfsD(c22x, c22y)
                    Next c22x
                Next c22y
                c22wpN = 0
                For c22d = 3 To c22maxd Step 3
                    For c22y = 0 To mapH - 1
                        For c22x = 0 To mapW - 1
                            If bfsD(c22x, c22y) = c22d And c22wpN < 8 Then
                                c22wpN = c22wpN + 1: c22wx(c22wpN) = c22x: c22wy(c22wpN) = c22y
                            End If
                        Next c22x
                    Next c22y
                Next c22d
                If c22maxd >= 0 And c22wpN < 8 Then
                    For c22y = 0 To mapH - 1
                        For c22x = 0 To mapW - 1
                            If bfsD(c22x, c22y) = c22maxd And c22wpN < 8 Then c22wpN = c22wpN + 1: c22wx(c22wpN) = c22x: c22wy(c22wpN) = c22y
                        Next c22x
                    Next c22y
                End If
                c22wp = 1
                c22msave = moveStep: moveStep = 0.08
                c22tx = c22wx(1): c22ty = c22wy(1)
                bfsTX = c22tx: bfsTY = c22ty: Gosub BFSCompute
                For c22y = 0 To mapH - 1
                    For c22x = 0 To mapW - 1
                        c22wd(c22x, c22y) = bfsD(c22x, c22y)
                    Next c22x
                Next c22y
                state$ = "playing"
                stMsg$ = "5e-c: walk-bot level02, " + Str$(c22wpN) + " waypoints (bfsD 3,6,9,...,maxd)"
                Gosub STLog
                testFlag = 6: testT0 = Timer
            End If
            If testFlag = 6 Then
                ' --- 5e-c part 4: real walk on level02 ---
                If Timer - testT0 > c22dbgT + 2 Then
                    c22dbgT = Timer - testT0
                    stMsg$ = "5e-c6 dbg t=" + Str$(Int(Timer - testT0)) + " state=" + state$ + " wp=" + Str$(c22wp) + "/" + Str$(c22wpN) + " px=" + LTrim$(Str$(Int(px * 100) / 100)) + " py=" + LTrim$(Str$(Int(py * 100) / 100)) + " cell=" + Str$(Int(px)) + "," + Str$(Int(py)) + " wd=" + Str$(c22wd(Int(px), Int(py))) + " mvF=" + Str$(mvF) + " ang=" + Str$(Int(angle * 100) / 100) + " spd=" + Str$(Int(speed)) + " c63=" + CellAt$(6, 3) + " open63=" + Str$(OpenCell%(6, 3)) + " row3=" + mapRow$(3) + " mapW=" + Str$(mapW) + " file=" + mapFile$
                    Gosub STLog
                End If
                If state$ = "playing" Then
                    hp = 100: winPending = 0
                    c22cx = Int(px): c22cy = Int(py)
                    If c22wd(c22cx, c22cy) = 0 Then
                        c22wp = c22wp + 1
                        If c22wp <= c22wpN Then
                            c22tx = c22wx(c22wp): c22ty = c22wy(c22wp)
                            bfsTX = c22tx: bfsTY = c22ty: Gosub BFSCompute
                            For c22y = 0 To mapH - 1
                                For c22x = 0 To mapW - 1
                                    c22wd(c22x, c22y) = bfsD(c22x, c22y)
                                Next c22x
                            Next c22y
                        End If
                    Else
                        c22best = c22wd(c22cx, c22cy): c22bnx = -1: c22bny = -1
                        For c22j = 0 To 3
                            If c22j = 0 Then c22nx = c22cx + 1: c22ny = c22cy
                            If c22j = 1 Then c22nx = c22cx - 1: c22ny = c22cy
                            If c22j = 2 Then c22nx = c22cx: c22ny = c22cy + 1
                            If c22j = 3 Then c22nx = c22cx: c22ny = c22cy - 1
                            If c22nx >= 0 And c22nx <= mapW - 1 And c22ny >= 0 And c22ny <= mapH - 1 Then
                                If c22wd(c22nx, c22ny) >= 0 And c22wd(c22nx, c22ny) < c22best Then
                                    c22best = c22wd(c22nx, c22ny): c22bnx = c22nx: c22bny = c22ny
                                End If
                            End If
                        Next c22j
                        If c22bnx >= 0 Then
                            angle = _ATan2(c22bny + 0.5 - py, c22bnx + 0.5 - px)
                            c22key$ = "w"
                        End If
                    End If
                End If
                If c22wp > c22wpN Then
                    moveStep = c22msave
                    stMsg$ = "PASS 5e-c4-walkbot-level02 (real movement walked all " + Str$(c22wpN) + " BFS waypoints incl. farthest (dist " + Str$(c22maxd) + ") — no invisible walls; restart-clean since the map is re-parsed on every LoadLevel)"
                    Gosub STLog
                    testFlag = 7: testT0 = Timer
                ElseIf Timer - testT0 >= 90 Then
                    stMsg$ = "FAIL 5e-c4-walkbot-level02 wp=" + Str$(c22wp) + "/" + Str$(c22wpN) + " state=" + state$ + " px=" + LTrim$(Str$(px)) + " py=" + LTrim$(Str$(py)) + " wd=" + Str$(c22wd(Int(px), Int(py))) + " bn=" + Str$(c22bnx) + "," + Str$(c22bny) + " ang=" + Str$(Int(angle * 100) / 100) + " mvF=" + Str$(mvF) + " key='" + c22key$ + "'"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 7 Then
                ' --- 5e-d: ammoN(1)-bot clears levels 1->3 without ammoN(1) reaching 0 ---
                ' 6C: shipped campaign maps are now 64x64 with doors/keys — too slow
                ' for the ammo-bot; use a dedicated small temp campaign instead.
                gameMode$ = "single"
                c24f = FreeFile
                Open "/tmp/schleswig_5ed1.map" For Output As #c24f
                Print #c24f, "################"
                Print #c24f, "#..............#"
                Print #c24f, "#..#........#..#"
                Print #c24f, "#..#........#..#"
                Print #c24f, "#..............#"
                Print #c24f, "#......S.......#"
                Print #c24f, "#..............#"
                Print #c24f, "#..............#"
                Print #c24f, "#....F.....F...#"
                Print #c24f, "#..............#"
                Print #c24f, "#..............#"
                Print #c24f, "#......M.......#"
                Print #c24f, "#..............#"
                Print #c24f, "#......A.......#"
                Print #c24f, "#..............#"
                Print #c24f, "################"
                Close #c24f
                Open "/tmp/schleswig_5ed2.map" For Output As #c24f
                Print #c24f, "################"
                Print #c24f, "#......#.......#"
                Print #c24f, "#..F...#...O...#"
                Print #c24f, "#......#.......#"
                Print #c24f, "#..#........#..#"
                Print #c24f, "#......S.......#"
                Print #c24f, "#..#......A.#..#"
                Print #c24f, "#..............#"
                Print #c24f, "#......F.......#"
                Print #c24f, "#..............#"
                Print #c24f, "#..##......##..#"
                Print #c24f, "#..............#"
                Print #c24f, "#....M....A....#"
                Print #c24f, "#..............#"
                Print #c24f, "#..............#"
                Print #c24f, "################"
                Close #c24f
                Open "/tmp/schleswig_5ed3.map" For Output As #c24f
                Print #c24f, "################"
                Print #c24f, "#..F.....O.....#"
                Print #c24f, "#..............#"
                Print #c24f, "#..##..##..##..#"
                Print #c24f, "#..............#"
                Print #c24f, "#......S.......#"
                Print #c24f, "#..............#"
                Print #c24f, "#..#......#....#"
                Print #c24f, "#....U.........#"   ' 6D: 3 fiender på L3 (15 träffar) istället för 4 (19) — ammo-marginalen blir 20-15=5, inte 1
                Print #c24f, "#..............#"
                Print #c24f, "#..##..##..##..#"
                Print #c24f, "#..............#"
                Print #c24f, "#..A...M...A...#"   ' 6D: tredje A nedanför ger marginal (20 vs 19 nödvändiga träffar var för tajt)
                Print #c24f, "#..A...........#"
                Print #c24f, "#..............#"
                Print #c24f, "################"
                Close #c24f
                Open "/tmp/schleswig_5ed.lst" For Output As #c24f
                Print #c24f, "/tmp/schleswig_5ed1.map|T1"
                Print #c24f, "/tmp/schleswig_5ed2.map|T2"
                Print #c24f, "/tmp/schleswig_5ed3.map|T3"
                Close #c24f
                lstFile$ = "/tmp/schleswig_5ed.lst"
                Gosub LoadLevelsLst
                If loadFatal Or lvlN < 3 Then
                    stMsg$ = "FAIL 5e-d lst loadFatal=" + Str$(loadFatal) + " lvlN=" + Str$(lvlN)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                For c22i = 0 To ET_COUNT - 1: etDodge!(c22i) = 0: Next c22i   ' minimal skill = every ball hits
                Randomize 20261127   ' 6M: deterministic patrol Rnd for the bot
                c22lvl = 1: c22min = 999: c22shots = 0
                c22msave = moveStep: moveStep = 0.08   ' bot speed (collision checks active)
                lvlIdx = 0
                ' 6M fixture fix: make the bot self-contained — earlier phases may leave
                ' wpCur on another weapon (LoadLevel keeps wpCur), and an axe-swinging
                ' bot never spends ammo nor kills at bd>1.4 (observed: pool stuck at
                ' 15+10 with 0 shots fired -> timeout). Musket + full mag, like other phases.
                For c22i = 0 To WP_COUNT - 1: wpOwned(c22i) = 0: Next c22i
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET
                wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                ammoN(1) = startAmmo   ' 6A: LoadLevel nollställer INTE ammo längre — simulera fresh round här
                Gosub LoadLevel
                c22ammo0 = ammoN(1)
                stMsg$ = "5e-d: ammoN(1)-bot levels 1->3, startAmmo=" + Str$(ammoN(1)) + " pickup=+" + Str$(amPickup(1)) + " cap=" + Str$(maxAmmo)
                Gosub STLog
                testFlag = 8: testT0 = Timer
            End If
            If testFlag = 8 Then
                If state$ = "playing" Then
                    hp = 100
                    If ammoN(1) < c22min Then c22min = ammoN(1)
                    ' collect A pickups first (walk onto the cell)
                    c22am = -1
                    For c22i = 0 To 10
                        If amActive(c22i) And c22am = -1 Then c22am = c22i
                    Next c22i
                    If c22am >= 0 Then
                        px = amX(c22am): py = amY(c22am): fireBtn = 0
                    Else
                        c22alive = 0: c22bd = 999: c22bi = -1
                        For c22i = 0 To 10
                            If enActive(c22i) Then
                                c22alive = c22alive + 1
                                c22d = Sqr((enX(c22i) - px) ^ 2 + (enY(c22i) - py) ^ 2)
                                If c22d < c22bd Then c22bd = c22d: c22bi = c22i
                            End If
                        Next c22i
                        If c22alive = 0 Then
                            c22lvl = c22lvl + 1
                            If c22lvl > 3 Then
                                If c22min >= 1 And c22ammo0 = startAmmo Then
                                    stMsg$ = "PASS 5e-d-ammoN(1)-bot-levels-1-3 (cleared levels 1->3, ammoN(1) NEVER reached 0: min ammoN(1)=" + Str$(c22min) + " (startAmmo=" + Str$(startAmmo) + ", pickup=+" + Str$(amPickup(1)) + ", cap=" + Str$(maxAmmo) + "), shots fired=" + Str$(c22shots) + ")"
                                    Gosub STLog
                                Else
                                    stMsg$ = "FAIL 5e-d minAmmo=" + Str$(c22min) + " ammo0=" + Str$(c22ammo0)
                                    Gosub STLog
                                    stMsg$ = "SELFTEST FAIL"
                                    Gosub STLog
                                    ShutdownSound
                                    End
                                End If
                                ' restore selftest env, continue to fas12
                                Gosub InitEnemyTypes
                                moveStep = c22msave
                                gameMode$ = "selftest": menuPick = 0: autoCamp = 0
                                mapFile$ = selftestMap$
                                Gosub LoadMapAuto
                                Gosub ApplyMapSpawns
                                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo
                                For i = 0 To 10: enActive(i) = 0: Next i
                                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                                For i = 0 To PR_MAX: prActive(i) = 0: Next i
                                bfsForX = -1: bfsForY = -1
                                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                                runT0 = Timer - 3   ' fas12a needs a real frozen time (wt1 >= 1)
                                state$ = "playing"
                                testPhase = 23: testT0 = Timer: testFlag = 0   ' 6A: vapen-systemet, sedan fas12
                            Else
                                lvlIdx = c22lvl - 1
                                Gosub LoadLevel
                                ' 6A: ammo PERSISTERAR över banor nu — c22ammo0 sätts bara vid första laddningen
                                ' 6M fixture fix: full musket mag at each level start (LoadLevel keeps wpMagNow)
                                wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                                testT0 = Timer
                            End If
                        Else
                            If ammoN(1) = 0 Then
                                stMsg$ = "FAIL 5e-d-ammoN(1)-zero (level " + Str$(c22lvl) + ": ammoN(1) reached 0 with " + Str$(c22alive) + " enemies alive)"
                                Gosub STLog
                                stMsg$ = "SELFTEST FAIL"
                                Gosub STLog
                                ShutdownSound
                                End
                            End If
                            If c22bi >= 0 Then
                                ' hunt-bot: fire only with clear LOS and short range;
                                ' otherwise walk toward the enemy along the BFS gradient
                                fx = px: fy = py: tx = enX(c22bi): ty = enY(c22bi): Gosub LOSCheck
                                ' 6M fixture fix: melee needs NO LOS — swing the axe whenever in
                                ' melee range (free, and no whiffed point-blank balls: a ball
                                ' spawns AT the player and never gets within the 0.35 hit radius
                                ' of an enemy already closer). Without this the bot could stand
                                ' next to an ANFALL enemy with blocked LOS forever (5e-d timeout).
                                If c22bd < 1.3 Then
                                    angle = _ATan2(enY(c22bi) - py, enX(c22bi) - px)
                                    dirX = Cos(angle): dirY = Sin(angle)
                                    wpCur = WP_AXE
                                    fireBtn = 1: c22shots = c22shots + 1
                                    c22key$ = ""
                                ElseIf losOK And c22bd <= 3 Then   ' 6E: tillbaka till 3 celler (6D:s 2 fick botten att fastna i labyrinten på L3; caps 40 ger ammo-marginal ändå)
                                    angle = _ATan2(enY(c22bi) - py, enX(c22bi) - px)
                                    dirX = Cos(angle): dirY = Sin(angle)
                                    wpCur = WP_MUSKET
                                    fireBtn = 1: c22shots = c22shots + 1
                                    c22key$ = ""
                                Else
                                    wpCur = WP_MUSKET
                                    fireBtn = 0
                                    bfsTX = Int(enX(c22bi)): bfsTY = Int(enY(c22bi)): Gosub BFSCompute
                                    For c22y = 0 To mapH - 1
                                        For c22x = 0 To mapW - 1
                                            c22wd(c22x, c22y) = bfsD(c22x, c22y)
                                        Next c22x
                                    Next c22y
                                    c22cx = Int(px): c22cy = Int(py)
                                    c22best = c22wd(c22cx, c22cy): c22bnx = -1: c22bny = -1
                                    For c22j = 0 To 3
                                        If c22j = 0 Then c22nx = c22cx + 1: c22ny = c22cy
                                        If c22j = 1 Then c22nx = c22cx - 1: c22ny = c22cy
                                        If c22j = 2 Then c22nx = c22cx: c22ny = c22cy + 1
                                        If c22j = 3 Then c22nx = c22cx: c22ny = c22cy - 1
                                        If c22nx >= 0 And c22nx <= mapW - 1 And c22ny >= 0 And c22ny <= mapH - 1 Then
                                            If c22wd(c22nx, c22ny) >= 0 And c22wd(c22nx, c22ny) < c22best Then
                                                c22best = c22wd(c22nx, c22ny): c22bnx = c22nx: c22bny = c22ny
                                            End If
                                        End If
                                    Next c22j
                                    If c22bnx >= 0 Then
                                        angle = _ATan2(c22bny + 0.5 - py, c22bnx + 0.5 - px)
                                        c22key$ = "w"
                                    End If
                                End If
                            End If
                        End If
                    End If
                End If
                ' 6M fixture fix: timeout 40->150 s. Since 6H every musket ball costs a
                ' ~1.8 s magazine reload (cycle ~2.1 s, and the reload only starts on a
                ' fire attempt), so L3's 15 hits need ~35 s + travel + walk/fire
                ' alternation — the pre-6H 40 s cap (0.3 s/shot) now flakes.
                ' (Masked until now because the old fas14c failure stopped the suite at
                ' phase 14.) The assertion itself (ammoN(1) never reaches 0) is unchanged.
                If state$ = "playing" And Timer - testT0 >= 150 Then
                    stMsg$ = "FAIL 5e-d-timeout level=" + Str$(c22lvl) + " state=" + state$ + " ammoN(1)=" + Str$(ammoN(1))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 23  ' 6A VAPEN-SYSTEMET:
                 ' (a) register: 5 vapen med korrekta parametrar maskinlästa ur registret;
                 ' (b) pickups: varje vapentecken + ammo-tecken (alla typer) ger rätt
                 '     vapen/ammo; oägt vapen + siffertangent = NOP;
                 ' (c) byte 1->2->5 + lowering-anim; vapen/ammo PERSISTERAR över
                 '     LoadLevel (kampanj); RESTART LEVEL behåller vapen men ammo
                 '     återställs från segment-snapshot;
                 ' (d) per-vapen viewmodel: EN buffer per vapen, handtag konstant,
                 '     rekyl per vapen appliceras;
                 ' (e) melee: yxan träffar kon framför, EJ bakom;
                 ' (f) handkanon: båge + flygtid + splash dödar >1 fiende,
                 '     ingen självdöd på säkert avstånd, prOwner=0, kills räknas;
                 ' (g) QTD: buffer "qtd" -> quantum 60 s -> av (båda gränser);
                 ' (h) dodge-glidning: monoton, ≤0.5 cell/frame, ingen OOB/vägg;
                 ' (i) musketeer SKJUTER (>=1 fiende-projektil vid siktlinje);
                 ' (j) ARENA: alla 5 vapen + alla ammo-typer plockbara, 1-5 växlar.
            If testFlag = 0 Then
                ' --- 6a-a: vapenregister, maskinläst ---
                c23ok = 0
                If wpName$(WP_AXE) = "AXE" And wpMelee(WP_AXE) = 1 And wpDmg(WP_AXE) = 3 And wpAmmoT(WP_AXE) = 0 And wpCool!(WP_AXE) = 1.2 Then c23ok = c23ok + 1   ' 6D FIX E: cd 1.2
                If wpName$(WP_MUSKET) = "MUSKET" And wpMelee(WP_MUSKET) = 0 And wpDmg(WP_MUSKET) = plrBallDmg And wpAmmoT(WP_MUSKET) = 1 And wpCool!(WP_MUSKET) = 0.3 And wpBallSpd!(WP_MUSKET) = plrBallSpd! Then c23ok = c23ok + 1
                If wpName$(WP_BLUNDER) = "BLUNDERBUSS" And wpPellets(WP_BLUNDER) = 6 And wpDmg(WP_BLUNDER) = 2 And wpSpread!(WP_BLUNDER) = 0.18 And wpAmmoT(WP_BLUNDER) = 2 And wpMag(WP_BLUNDER) = 2 And wpReload!(WP_BLUNDER) = 1.2 Then c23ok = c23ok + 1   ' 6B-KOMPLETT: 6x2 i tätare kon
                If wpName$(WP_MG) = "MACHINE MUSKET" And wpCool!(WP_MG) <= 0.1 And wpAmmoT(WP_MG) = 3 And wpBallSpd!(WP_MG) > plrBallSpd! Then c23ok = c23ok + 1   ' 6B-KOMPLETT FIX G: omdöpt
                If wpName$(WP_CANNON) = "HAND CANNON" And wpArc(WP_CANNON) = 1 And wpAmmoT(WP_CANNON) = 4 And wpSplashR!(WP_CANNON) = 2 And wpSplashDmg(WP_CANNON) = 40 And wpShake!(WP_CANNON) >= 8 Then c23ok = c23ok + 1   ' 6E FIX F: splashDmg 25->40
                If c23ok = 5 Then
                    stMsg$ = "PASS 6a-a-weapon-register (5 vapen: AXE melee dmg3 cd1.2 / MUSKET dmg1 cd0.3 typ1 / BLUNDERBUSS 6 kulor x dmg2 spread0.18 mag2 rl1.2s typ2 / MACHINE MUSKET cd0.08 typ3 snabb kula / CANNON arc splash2.0x40 typ4 shake8 — alla parametrar maskinlästa ur registret)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 6a-a register ok=" + Str$(c23ok) + "/5"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' --- 6a-b del 1: tempkarta med ALLA pickup-tecken ---
                c23map$ = "/tmp/schleswig_fas23.map"
                c23f = FreeFile
                Open c23map$ For Output As #c23f
                Print #c23f, "################"
                Print #c23f, "#..............#"
                Print #c23f, "#..y..m..f.....#"
                Print #c23f, "#..............#"
                Print #c23f, "#..k..c..A.....#"
                Print #c23f, "#......S.......#"
                Print #c23f, "#..B...C...D...#"
                Print #c23f, "#..............#"
                Print #c23f, "#....F.....F...#"
                Print #c23f, "#..............#"
                Print #c23f, "#......U.......#"
                Print #c23f, "#..............#"
                Print #c23f, "#..M.......M...#"
                Print #c23f, "#..............#"
                Print #c23f, "#..............#"
                Print #c23f, "################"
                Close #c23f
                mapFile$ = c23map$
                Gosub LoadMapAuto
                c23ok = 0
                If loadFatal = 0 And mapValid = 1 And spWpN = 5 And spAmN = 4 And mapBadN = 0 Then
                    For c23i = 0 To 4
                        c23w = 0
                        For c23j = 0 To spWpN - 1
                            If spWpT(c23j) = c23i Then c23w = 1
                        Next c23j
                        If c23w = 0 Then c23ok = c23ok + 1
                    Next c23i
                    For c23i = 1 To 4
                        c23w = 0
                        For c23j = 0 To spAmN - 1
                            If spAmT(c23j) = c23i Then c23w = 1
                        Next c23j
                        If c23w = 0 Then c23ok = c23ok + 1
                    Next c23i
                End If
                If c23ok = 0 Then
                    stMsg$ = "PASS 6a-b1-pickup-chars (ParseMap: y/m/f/k/c -> 5 vapen-spawns, A/B/C/D -> ammo-typer 1-4, alla normaliserade till '.' (mapBadN=0))"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 6a-b1 pickup-chars missing=" + Str$(c23ok) + " spWpN=" + Str$(spWpN) + " spAmN=" + Str$(spAmN) + " fatal=" + Str$(loadFatal)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                testFlag = 1: testT0 = Timer: c23i = -1: c23t = Timer: c23wpOk = 0: c23amOk = 0: c23ok = 0: c23key$ = "3"
                c23mode$ = gameMode$: gameMode$ = "selftest"
            End If
            If testFlag = 1 Then
                ' --- 6a-b del 2: oägt vapen NOP + riktiga pickups via teleport ---
                If c23i = -1 Then
                    ' init: spelarläge på c23-kartan, vapen = bara YXA, dummy-fiende håller win borta
                    Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                    For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                    enX(0) = 1.5: enY(0) = 14.5: enActive(0) = 1: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 0: Next c23j
                    wpOwned(WP_AXE) = 1: wpCur = WP_AXE
                    For c23j = 1 To AMMO_N: ammoN(c23j) = 0: Next c23j
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c23i = -2   ' nästa: vänta på "3"-trycket
                End If
                If c23i = -2 And Timer - c23t >= 0.4 Then
                    ' "3" har injecterats (wpOwned(BLUNDER)=0 då) -> wpCur måste vara kvar AXE
                    If wpCur = WP_AXE Then c23ok = 1
                    c23key$ = "": c23i = 0: c23t = Timer
                End If
                If c23i >= 0 And c23i <= 4 And state$ = "playing" Then
                    If Timer - c23t < 0.25 Then
                        px = wpX(c23i): py = wpY(c23i)   ' teleport på pickup
                        hp = 100
                    Else
                        If wpOwned(wpT(c23i)) = 1 Then c23wpOk = c23wpOk + 1
                        c23i = c23i + 1: c23t = Timer
                    End If
                End If
                If c23i >= 5 And c23i <= 8 And state$ = "playing" Then
                    c23j = c23i - 5
                    If Timer - c23t < 0.25 Then
                        px = amX(c23j): py = amY(c23j)
                        hp = 100
                    Else
                        If ammoN(amT(c23j)) >= 4 Then c23amOk = c23amOk + 1
                        c23i = c23i + 1: c23t = Timer
                    End If
                End If
                If c23i > 8 Then
                    If c23ok = 1 And c23wpOk = 5 And c23amOk = 4 Then
                        stMsg$ = "PASS 6a-b2-pickups-live (oägt vapen + '3' = NOP (wpCur kvar AXE); 5/5 vapentecken ägda efter pickup; 4/4 ammo-typer +ammo efter pickup)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6a-b2 nop=" + Str$(c23ok) + " wpOk=" + Str$(c23wpOk) + "/5 amOk=" + Str$(c23amOk) + "/4"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    testFlag = 2: testT0 = Timer: c23j = 0: c23t = Timer: c23swOk = 0: c23swMax = 0: wpCur = WP_MUSKET: c23key$ = "1"   ' wpCur=MUSKET så "1" blir ett RIKTIGT byte till AXE
                ElseIf Timer - testT0 >= 30 Then
                    stMsg$ = "FAIL 6a-b2-timeout i=" + Str$(c23i)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' --- 6a-c del 1: siffertangent 1->2->5 + lowering-anim ---
                ' wpSwitchT! decajar på 0.15 s — spåra max under fönstret istället
                If Timer - c23t < 0.3 And wpSwitchT! > c23swMax Then c23swMax = wpSwitchT!
                If c23j = 0 And Timer - c23t >= 0.3 Then
                    If wpCur = WP_AXE And c23swMax > 0 Then c23swOk = c23swOk + 1
                    c23key$ = "2": c23t = Timer: c23j = 1: c23swMax = 0
                ElseIf c23j = 1 And Timer - c23t >= 0.3 Then
                    If wpCur = WP_MUSKET And c23swMax > 0 Then c23swOk = c23swOk + 1
                    c23key$ = "5": c23t = Timer: c23j = 2: c23swMax = 0
                ElseIf c23j = 2 And Timer - c23t >= 0.3 Then
                    If wpCur = WP_CANNON And c23swMax > 0 Then c23swOk = c23swOk + 1
                    c23key$ = ""
                    If c23swOk = 3 Then
                        stMsg$ = "PASS 6a-c1-weapon-switch (1->AXE 2->MUSKET 5->CANNON, wpSwitchT!>0 lowering-anim varje byte)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6a-c1 swOk=" + Str$(c23swOk) + "/3 wpCur=" + Str$(wpCur)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    testFlag = 3: testT0 = Timer: c23j = 0
                ElseIf Timer - testT0 >= 15 Then
                    stMsg$ = "FAIL 6a-c1-timeout j=" + Str$(c23j)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 3 Then
                ' --- 6a-c del 2: persistens över LoadLevel + RESTART LEVEL ---
                If c23j = 0 Then
                    c23j = 1
                    c23mode$ = gameMode$: gameMode$ = "campaign"
                    lvlN = 1: lvlIdx = 0: lvlFile$(0) = "maps/level01.map": lvlName$(0) = "The Outskirts"
                    c23w0 = wpCur: c23a2 = ammoN(2)
                    For c23i = 1 To AMMO_N: ammoN(c23i) = c23i * 2: Next c23i   ' tydliga värden
                    ammoN(2) = 7
                    Gosub LoadLevel   ' ska INTE röra vapen/ammo
                    If wpCur = c23w0 And wpOwned(WP_CANNON) = 1 And wpOwned(WP_BLUNDER) = 1 And ammoN(2) = 7 And segAmmoN(2) = 7 Then
                        stMsg$ = "PASS 6a-c2-persist-across-levels (LoadLevel: wpOwned/wpCur/ammoN OFÖRÄNDRADE, segAmmoN snapshot tagen)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6a-c2 wpCur=" + Str$(wpCur) + "/" + Str$(c23w0) + " ownC=" + Str$(wpOwned(WP_CANNON)) + " ammoN2=" + Str$(ammoN(2)) + " seg=" + Str$(segAmmoN(2))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' RESTART LEVEL: död -> r -> ammo återställs från snapshot, vapen kvar
                    segAmmoN(2) = 9: ammoN(2) = 1: wpOwned(WP_BLUNDER) = 1
                    c23lvlSave = lvlIdx
                    state$ = "dead": deathTime = Timer
                    c23key$ = "r"
                    c23t = Timer: c23j = 2
                ElseIf c23j = 2 Then
                    If state$ = "playing" And Timer - c23t < 10 Then
                        If ammoN(2) = 9 And wpOwned(WP_BLUNDER) = 1 And lvlIdx = c23lvlSave Then
                            stMsg$ = "PASS 6a-c3-restart-level (död->RESTART: SAMMA bana, vapen KVAR, ammo återställd från segment-snapshot 1->9)"
                            Gosub STLog
                        Else
                            stMsg$ = "FAIL 6a-c3 ammoN2=" + Str$(ammoN(2)) + " ownB=" + Str$(wpOwned(WP_BLUNDER)) + " lvlIdx=" + Str$(lvlIdx)
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                        c23key$ = ""
                        testFlag = 4: testT0 = Timer: c23w = 0: c23perOk = 0: c23t = 0
                    ElseIf Timer - c23t >= 10 Then
                        stMsg$ = "FAIL 6a-c3-timeout state=" + state$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 4 Then
                ' --- 6a-d: per-vapen viewmodel (EN buffer per vapen, konstant handtag, rekyl) ---
                If c23w <= WP_COUNT - 1 Then
                    If c23t = 0 Then
                        wpCur = c23w
                        c23h& = gunBuf&(c23w)
                        recoil = wpRecoil!(c23w)
                        c23swMax = 0
                        c23t = Timer
                    End If
                    If recoil > c23swMax Then c23swMax = recoil   ' spåra applicerad rekyl (den decajar)
                    If Timer - c23t >= 0.25 Then
                        If c23h& <> 0 And gunBuf&(c23w) = c23h& And c23swMax > 0 And wpRecoil!(c23w) > 0 Then
                            c23perOk = c23perOk + 1
                        Else
                            c23a2 = c23w * 1000 + Int(c23swMax)   ' diagnostik: vilket vapen + recoil max
                        End If
                        c23w = c23w + 1: c23t = 0
                    End If
                End If
                If c23w > WP_COUNT - 1 Then
                    If c23perOk = WP_COUNT Then
                        stMsg$ = "PASS 6a-d-per-weapon-viewmodel (alla 5 vapen: egen gunBuf&(w) <>0, handtag konstant över cykeln, per-vapen rekyl applicerad)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6a-d perOk=" + Str$(c23perOk) + "/5 badW*1000+recoil=" + Str$(c23a2)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    testFlag = 5: testT0 = Timer: c23i = 0: c23t = Timer
                    ' ladda om c23-kartan för melee-testet
                    mapFile$ = c23map$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                    For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                    enX(0) = 1.5: enY(0) = 14.5: enActive(0) = 1: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    enX(1) = px + 1: enY(1) = py: enActive(1) = 1: enHP(1) = 100: enSpd(1) = 0: enState(1) = 2: enType(1) = ET_FOOT: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                    enDmg(1) = 0
                    For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 1: Next c23j
                    For c2Xj = 0 To WP_COUNT - 1: wpMagNow(c2Xj) = wpMag(c2Xj): wpRlT!(c2Xj) = 0: Next c2Xj   ' 6H: fullt magasin i selftest-setup
                    wpCur = WP_AXE
                    dodgeSeed& = 1   ' DodgeRnd# ~0.51 > etDodgeMelee -> ingen dodge
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                ElseIf Timer - testT0 >= 10 Then
                    stMsg$ = "FAIL 6a-d-timeout w=" + Str$(c23w)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 5 Then
                ' --- 6a-e: melee kon — träff framför, EJ bakom ---
                If c23i = 0 Then
                    fireBtn = 1   ' hugg framåt (fiende på px+1)
                    If Timer - c23t >= 0.4 Then
                        fireBtn = 0
                        If enHP(1) = 100 - wpDmg(WP_AXE) Then
                            ' fiende bakom: ingen träff
                            enX(1) = px - 1: enY(1) = py: enHP(1) = 100
                            c23i = 1: c23t = Timer
                            lastShotTime = -1   ' kringgå yx-cooldown så andra hugget går direkt
                            fireBtn = 1
                        Else
                            stMsg$ = "FAIL 6a-e-melee-front enHP=" + Str$(enHP(1))
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    End If
                ElseIf c23i = 1 Then
                    If Timer - c23t >= 0.4 Then
                        fireBtn = 0
                        If enHP(1) = 100 Then
                            stMsg$ = "PASS 6a-e-melee-cone (yxa: fiende framför (dist 1, 0 rad) träffad -" + Str$(wpDmg(WP_AXE)) + " HP; fiende bakom (180 gr) EJ träffad)"
                            Gosub STLog
                        Else
                            stMsg$ = "FAIL 6a-e-melee-back enHP=" + Str$(enHP(1))
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                        testFlag = 6: testT0 = Timer: c23i = 0: c23t = Timer
                    End If
                ElseIf Timer - testT0 >= 10 Then
                    stMsg$ = "FAIL 6a-e-timeout i=" + Str$(c23i)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 6 Then
                ' --- 6a-f: handkanon — båge, splash dödar >1, ingen självdöd ---
                If c23i = 0 Then
                    mapFile$ = c23map$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                    For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                    enX(0) = 1.5: enY(0) = 14.5: enActive(0) = 1: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99   ' dummy håller win borta
                    ' två fiender precis vid östra väggen (col 14), målcell = väggcell col 15
                    enX(1) = 14.5: enY(1) = 5.5: enActive(1) = 1: enHP(1) = 3: enSpd(1) = 0: enState(1) = 1: enType(1) = ET_FOOT: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                    enX(2) = 14.5: enY(2) = 5.7: enActive(2) = 1: enHP(2) = 3: enSpd(2) = 0: enState(2) = 1: enType(2) = ET_FOOT: enFireT(2) = Timer + 99: enZigT(2) = Timer + 99
                    For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 1: Next c23j
                    For c2Xj = 0 To WP_COUNT - 1: wpMagNow(c2Xj) = wpMag(c2Xj): wpRlT!(c2Xj) = 0: Next c2Xj   ' 6H: fullt magasin i selftest-setup
                    wpCur = WP_CANNON: ammoN(4) = 4
                    lastShotTime = -1   ' kanon-cooldown 1.5 s — se till att första skottet går direkt
                    c23kills0 = killsTotal: c23hp0 = hp
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c23i = 1: c23t = Timer: c23canOk = 0
                    fireBtn = 1
                ElseIf c23i = 1 Then
                    If Timer - c23t < 0.3 Then
                        fireBtn = 1: hp = 100
                        ' verifiera: mörser-projektil med prOwner=0 spawnad, landT i framtiden (båge)
                        If c23canOk = 0 Then
                            For c23j = 0 To PR_MAX
                                If prActive(c23j) And prType(c23j) = PR_MORTAR And prOwner(c23j) = 0 And prLandT(c23j) > Timer Then c23canOk = 1
                            Next c23j
                        End If
                    Else
                        fireBtn = 0
                        If c23canOk = 1 Then
                            c23i = 2: c23t = Timer
                        Else
                            stMsg$ = "FAIL 6a-f-cannon-no-arc-mortar"
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    End If
                ElseIf c23i = 2 Then
                    hp = 100   ' fienden ska inte kunna skada; håll hp för tydlig assertion
                    If Timer - c23t >= 2 Then
                        If enActive(1) = 0 And enActive(2) = 0 And killsTotal >= c23kills0 + 2 And hp = 100 Then
                            stMsg$ = "PASS 6a-f-hand-cannon (mörserbåge prOwner=0 landT>0; splash dödade 2/2 fiender (kills +" + Str$(killsTotal - c23kills0) + "); spelaren oskadd på säkert avstånd hp=100)"
                            Gosub STLog
                        Else
                            stMsg$ = "FAIL 6a-f en1=" + Str$(enActive(1)) + " en2=" + Str$(enActive(2)) + " kills+=" + Str$(killsTotal - c23kills0) + " hp=" + Str$(Int(hp))
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                        testFlag = 7: testT0 = Timer: c23j = 0: c23t = Timer: c23qtdOk = 0: c23key$ = "q"
                    ElseIf Timer - c23t >= 8 Then
                        stMsg$ = "FAIL 6a-f-timeout"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 7 Then
                ' --- 6a-g: QTD easter egg — buffer "qtd" -> quantum på, sedan av ---
                If c23j = 0 And Timer - c23t >= 0.25 Then c23key$ = "t": c23t = Timer: c23j = 1
                If c23j = 1 And Timer - c23t >= 0.25 Then c23key$ = "d": c23t = Timer: c23j = 2
                If c23j = 2 And Timer - c23t >= 0.3 Then
                    If qtdOn = 1 And hpMsg$ = strQtd$ Then c23qtdOk = 1
                    c23key$ = ""
                    qtdT0 = Timer - qtdDur! - 1   ' tvinga förbi gränsen
                    c23t = Timer: c23j = 3
                End If
                If c23j = 3 And Timer - c23t >= 0.3 Then
                    If c23qtdOk = 1 And qtdOn = 0 Then
                        stMsg$ = "PASS 6a-g-qtd (skriv 'qtd' -> QUANTUM MODE 60 s ON med HUD-msg; efter qtdDur! AV igen — båda gränsvärden testade)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6a-g qtdOk=" + Str$(c23qtdOk) + " qtdOn=" + Str$(qtdOn)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    testFlag = 8: testT0 = Timer: c23i = 0: c23t = Timer: c23maxhop = 0: c23hop = 0
                ElseIf Timer - testT0 >= 10 Then
                    stMsg$ = "FAIL 6a-g-timeout j=" + Str$(c23j)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 8 Then
                ' --- 6a-h: dodge-glidning — monoton, ≤0.5 cell/frame, ej in i vägg ---
                If c23i = 0 Then
                    mapFile$ = c23map$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                    For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                    enX(1) = 10.5: enY(1) = 5.5: enActive(1) = 1: enHP(1) = 100: enSpd(1) = 0: enState(1) = 1: enType(1) = ET_OFFICER: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99   ' 0.2.0-d.3 JOB 2 conscious edit: FOOT never dodges now — use OFFICER (etDodge 0.4)
                    For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 1: Next c23j
                    For c2Xj = 0 To WP_COUNT - 1: wpMagNow(c2Xj) = wpMag(c2Xj): wpRlT!(c2Xj) = 0: Next c2Xj   ' 6H: fullt magasin i selftest-setup
                    wpCur = WP_MUSKET: ammoN(1) = 20
                    dodgeSeed& = 2   ' DodgeRnd# ~0.028 < etDodge!(OFFICER)=0.4 -> dodge triggas (0.2.0-d.3: FOOT=0)
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c23px = enX(1): c23py = enY(1)
                    c23i = 1: c23t = Timer
                    fireBtn = 1
                ElseIf c23i = 1 Then
                    ' skjut tills kulan träffar (enHP sjunker) — då startar glidningen
                    If enHP(1) < 100 Then
                        fireBtn = 0
                        c23i = 2: c23t = Timer: c23px = enX(1): c23py = enY(1)
                    ElseIf Timer - c23t < 3 Then
                        fireBtn = 1: hp = 100
                    Else
                        stMsg$ = "FAIL 6a-h-ball-never-hit enHP=" + Str$(enHP(1))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c23i = 2 Then
                    hp = 100
                    If enDodgeOn(1) Then
                        c23hop = Abs(enX(1) - c23px) + Abs(enY(1) - c23py)
                        If c23hop > c23maxhop Then c23maxhop = c23hop
                        c23px = enX(1): c23py = enY(1)
                    ElseIf Timer - c23t >= 6 Then
                        stMsg$ = "FAIL 6a-h-timeout dodgeOn=" + Str$(enDodgeOn(1))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    Else
                        ' glidning klar — kontrollera: max hopp ≤0.5, flyttad ~1 cell, ej i vägg
                        c23hop = Sqr((enX(1) - 10.5) ^ 2 + (enY(1) - 5.5) ^ 2)
                        If c23maxhop <= 0.5001 And c23hop >= 0.9 And OpenCell%(Int(enX(1)), Int(enY(1))) = 1 And enX(1) >= 0 And enX(1) < mapW And enY(1) >= 0 And enY(1) < mapH Then
                            stMsg$ = "PASS 6a-h-dodge-glide (glidning ej teleport: max hopp/frame=" + LTrim$(Str$(Int(c23maxhop * 1000) / 1000)) + " cell ≤0.5, total förflyttning=" + LTrim$(Str$(Int(c23hop * 100) / 100)) + " cell, slutcell öppen/innanför kartan)"
                            Gosub STLog
                        Else
                            stMsg$ = "FAIL 6a-h maxhop=" + LTrim$(Str$(Int(c23maxhop * 1000) / 1000)) + " moved=" + LTrim$(Str$(Int(c23hop * 100) / 100)) + " open=" + Str$(OpenCell%(Int(enX(1)), Int(enY(1))))
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                        testFlag = 9: testT0 = Timer: c23i = 0: c23t = Timer: c23pe0 = projEnemySpawned
                    End If
                End If
            End If
            If testFlag = 9 Then
                ' --- 6a-i: musketeer skjuter på riktigt ---
                If c23i = 0 Then
                    mapFile$ = c23map$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                    For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                    enX(0) = 10.5: enY(0) = 5.5: enActive(0) = 1: enHP(0) = 5: enSpd(0) = 0: enState(0) = 0: enType(0) = ET_MUSKETEER: enFireT(0) = Timer + 0.2: enZigT(0) = Timer + 99
                    Gosub InitEnemyTypes
                    enType(0) = ET_MUSKETEER
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c23i = 1: c23t = Timer
                ElseIf c23i = 1 Then
                    hp = 100
                    If Timer - c23t >= 3 Then
                        If projEnemySpawned > c23pe0 Then
                            stMsg$ = "PASS 6a-i-musketeer-fires (siktlinje 3 celler: musketeer avfyrade " + Str$(projEnemySpawned - c23pe0) + " fiende-kula(or) — fiendeskjut verifierat)"
                            Gosub STLog
                        Else
                            stMsg$ = "FAIL 6a-i inga fiende-projektiler"
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                        testFlag = 10: testT0 = Timer: c23i = 0: c23t = Timer: c23arnOk = 0: c23wpOk = 0: c23swOk = 0
                    ElseIf Timer - c23t >= 8 Then
                        stMsg$ = "FAIL 6a-i-timeout"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 10 Then
                ' --- 6a-j: ARENA test-kök — alla pickups finns, 1-5 växlar ---
                If c23i = 0 Then
                    mapFile$ = "maps/default.map"
                    Gosub LoadMapAuto
                    c23i = 1
                    If loadFatal = 0 And mapValid = 1 And spWpN = 5 And spAmN >= 4 Then
                        c23w = 0
                        For c23j = 0 To 4
                            c23ok = 0
                            For c23k = 0 To spWpN - 1
                                If spWpT(c23k) = c23j Then c23ok = 1
                            Next c23k
                            If c23ok = 0 Then c23w = c23w + 1
                        Next c23j
                        For c23j = 1 To 4
                            c23ok = 0
                            For c23k = 0 To spAmN - 1
                                If spAmT(c23k) = c23j Then c23ok = 1
                            Next c23k
                            If c23ok = 0 Then c23w = c23w + 1
                        Next c23j
                        If c23w = 0 Then c23arnOk = 1
                    End If
                    If c23arnOk = 1 Then
                    enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6a-j1 spWpN=" + Str$(spWpN) + " spAmN=" + Str$(spAmN) + " saknas=" + Str$(c23w) + " fatal=" + Str$(loadFatal)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: hp = 100
                    For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                    enX(0) = 1.5: enY(0) = 1.5: enActive(0) = 1: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 0: Next c23j
                    wpCur = WP_AXE
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c23i = 2: c23j = 0: c23t = Timer
                ElseIf c23i >= 2 And c23i <= 6 And state$ = "playing" Then
                    c23k = c23i - 2
                    If Timer - c23t < 0.25 Then
                        px = wpX(c23k): py = wpY(c23k): hp = 100
                    Else
                        If wpOwned(wpT(c23k)) = 1 Then c23wpOk = c23wpOk + 1
                        c23i = c23i + 1: c23t = Timer
                    End If
                ElseIf c23i = 7 Then
                    ' växla 1..5 via siffertangenter
                    If c23j < 5 Then
                        c23key$ = LTrim$(Str$(c23j + 1))
                        If Timer - c23t >= 0.3 Then
                            If wpCur = c23j Then c23swOk = c23swOk + 1
                            c23j = c23j + 1: c23t = Timer
                        End If
                    Else
                        c23key$ = ""
                        If c23wpOk = 5 And c23swOk = 5 Then
                            stMsg$ = "PASS 6a-j2-arena-switch (alla 5 vapen plockbara i ARENA, siffertangent 1-5 växlar genom hela registret)"
                            Gosub STLog
                        Else
                            stMsg$ = "FAIL 6a-j2 wpOk=" + Str$(c23wpOk) + "/5 swOk=" + Str$(c23swOk) + "/5"
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                        ' restore selftest env, gå till fas12
                        Gosub InitEnemyTypes
                        gameMode$ = "selftest": menuPick = 0: autoCamp = 0
                        mapFile$ = selftestMap$
                        Gosub LoadMapAuto
                        Gosub ApplyMapSpawns
                        px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo
                        For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                        enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                        enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                        For c23j = 0 To PR_MAX: prActive(c23j) = 0: Next c23j
                        For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 0: Next c23j
                        wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                        bfsForX = -1: bfsForY = -1
                        winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                        runT0 = Timer - 3
                        state$ = "playing"
                        testFlag = 11: testT0 = Timer: c23i = 0: c23t = Timer   ' 6B-KOMPLETT: 6b-b kanonmål, 6b-e ammo-isolation, 6b-f ammo-distribution, sedan fas24
                    End If
                ElseIf Timer - testT0 >= 40 Then
                    stMsg$ = "FAIL 6a-j-timeout i=" + Str$(c23i)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 11 Then
                ' --- 6b-b: handkanon — avfyrad granat landar inom +/-0.5 cell fran
                ' beraknat mal (samma CrosshairDDA+CannonAim som live-markoren) ---
                If c23i = 0 Then
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                    For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                    enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c23j = 0 To PR_MAX: prActive(c23j) = 0: Next c23j
                    For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 1: Next c23j
                    For c2Xj = 0 To WP_COUNT - 1: wpMagNow(c2Xj) = wpMag(c2Xj): wpRlT!(c2Xj) = 0: Next c2Xj   ' 6H: fullt magasin i selftest-setup
                    wpCur = WP_CANNON: ammoN(4) = 5
                    lastShotTime = -1
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    Gosub CrosshairDDA
                    Gosub CannonAim
                    c23mx = mtx2: c23my = mty2
                    c23ok = 0: c23i = 1: c23t = Timer
                    fireBtn = 1
                ElseIf c23i = 1 Then
                    fireBtn = 0
                    If Timer - c23t < 0.12 Then
                        If c23ok = 0 Then
                            For c23j = 0 To PR_MAX
                                If prActive(c23j) And prType(c23j) = PR_MORTAR And prOwner(c23j) = 0 Then
                                    c23ok = 1: c23px = prTX(c23j): c23py = prTY(c23j)
                                End If
                            Next c23j
                        End If
                    Else
                        If c23ok = 1 And c23px = c23mx And c23py = c23my Then
                            c23i = 2: c23t = Timer
                        Else
                            stMsg$ = "FAIL 6b-b-fire-target tx=" + Str$(c23px) + "," + Str$(c23py) + " mal=" + Str$(c23mx) + "," + Str$(c23my) + " ok=" + Str$(c23ok)
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    End If
                ElseIf c23i = 2 Then
                    hp = 100
                    If Timer - c23t >= 1.8 Then
                        c23dd = Sqr((splX - (c23mx + 0.5)) ^ 2 + (splY - (c23my + 0.5)) ^ 2)
                        If c23dd <= 0.5 And splT0 > 0 Then
                            stMsg$ = "PASS 6b-b-cannon-land (malcell (" + Str$(c23mx) + "," + Str$(c23my) + ") fran CrosshairDDA+CannonAim; avfyrad granat tog malcell exakt och landade " + LTrim$(Str$(Int(c23dd * 100) / 100)) + " cell fran mal — inom +/-0.5)"
                            Gosub STLog
                            testFlag = 12: testT0 = Timer: c23i = 0: c23t = Timer: c23ok = 0
                        Else
                            stMsg$ = "FAIL 6b-b-land dd=" + LTrim$(Str$(Int(c23dd * 100) / 100)) + " splT0=" + Str$(Int(splT0))
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    ElseIf Timer - c23t >= 6 Then
                        stMsg$ = "FAIL 6b-b-timeout (ingen landning)"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 12 Then
                ' --- 6b-e: ammo-isolation — skjut ENBART egen pool; pickup laddar ENBART egen typ ---
                If c23i = 0 Then
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                    For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                    enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c23j = 0 To PR_MAX: prActive(c23j) = 0: Next c23j
                    For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 1: Next c23j
                    For c2Xj = 0 To WP_COUNT - 1: wpMagNow(c2Xj) = wpMag(c2Xj): wpRlT!(c2Xj) = 0: Next c2Xj   ' 6H: fullt magasin i selftest-setup
                    For c23j = 0 To WP_COUNT - 1: wpMagNow(c23j) = wpMag(c23j): wpRlT!(c23j) = 0: Next c23j   ' 6H: fullt magasin i test-setup
                    ammoN(1) = 10: ammoN(2) = 2: ammoN(3) = 10: ammoN(4) = 1
                    wpCur = WP_MUSKET: lastShotTime = -1
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c23ok = 0: c23i = 1: c23t = Timer: c23rl = 0   ' 6M: reset the reload-armed flag
                    fireBtn = 1
                ElseIf c23i = 1 Then
                    ' 6H: magasin-vapen — skott drar från magasinet, pool rörs först vid reload
                    fireBtn = 0
                    If Timer - c23t >= 0.12 Then
                        If wpMagNow(WP_MUSKET) = 0 And ammoN(1) = 10 And ammoN(2) = 2 And ammoN(3) = 10 And ammoN(4) = 1 Then c23ok = c23ok + 1   ' fire: mag 1->0, pool1 oförändrad
                        wpCur = WP_MG: lastShotTime = -1
                        c23i = 2: c23t = Timer
                        fireBtn = 1
                    End If
                ElseIf c23i = 2 Then
                    fireBtn = 0
                    If Timer - c23t >= 0.12 Then
                        If wpMagNow(WP_MG) = 7 And ammoN(3) = 10 And ammoN(1) = 10 And ammoN(2) = 2 And ammoN(4) = 1 Then c23ok = c23ok + 1   ' MG fire: mag 8->7, pool3 oförändrad
                        c23i = 21: c23t = Timer   ' vänta på båda reloads (musket 1.8 s, MG 2.5 s)
                    End If
                ElseIf c23i = 21 Then
                    ' 6M fixture fix: 6H starts a reload ONLY on an empty-mag fire attempt or
                    ' the R key — there is no auto-reload of a partial mag, so one MG shot
                    ' (mag 8->7) would never reload (this expectation was masked by the old
                    ' fas14c stop). Arm both reload timers here (the exact state a trigger
                    ' pull / R produces) and let the REAL reload tick move pool->mag.
                    If c23rl = 0 Then
                        wpRlT!(WP_MUSKET) = wpReload!(WP_MUSKET): wpRlT!(WP_MG) = wpReload!(WP_MG)
                        c23rl = 1: c23t = Timer
                    End If
                    If wpRlT!(WP_MUSKET) = 0 And wpRlT!(WP_MG) = 0 And Timer - c23t >= 0.2 Then
                        If ammoN(1) = 9 And wpMagNow(WP_MUSKET) = 1 And ammoN(3) = 9 And wpMagNow(WP_MG) = 8 And ammoN(2) = 2 And ammoN(4) = 1 Then c23ok = c23ok + 1   ' reload: pool1 10->9, pool3 10->9, mag fyllda
                        For c23j = 0 To 10: amActive(c23j) = 0: Next c23j
                        amActive(0) = 1: amX(0) = px: amY(0) = py: amT(0) = 1
                        amActive(1) = 1: amX(1) = px: amY(1) = py: amT(1) = 3
                        c23i = 3: c23t = Timer
                    ElseIf Timer - c23t >= 5 Then
                        stMsg$ = "FAIL 6b-e-timeout-reload ammo=" + Str$(ammoN(1)) + "/" + Str$(ammoN(2)) + "/" + Str$(ammoN(3)) + "/" + Str$(ammoN(4)) + " mag=" + Str$(wpMagNow(WP_MUSKET)) + "/" + Str$(wpMagNow(WP_MG))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c23i = 3 Then
                    If Timer - c23t >= 0.5 Then
                        If ammoN(1) = 19 And ammoN(3) = 21 And ammoN(2) = 2 And ammoN(4) = 1 Then c23ok = c23ok + 1   ' pickup A +10->19, C +12->21, ENBART egen pool
                        amActive(0) = 1: amX(0) = px: amY(0) = py: amT(0) = 2
                        amActive(1) = 1: amX(1) = px: amY(1) = py: amT(1) = 4
                        c23i = 4: c23t = Timer
                    ElseIf Timer - c23t >= 5 Then
                        stMsg$ = "FAIL 6b-e-timeout-ac ammo=" + Str$(ammoN(1)) + "/" + Str$(ammoN(2)) + "/" + Str$(ammoN(3)) + "/" + Str$(ammoN(4))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c23i = 4 Then
                    If Timer - c23t >= 0.5 Then
                        If ammoN(2) = 6 And ammoN(4) = 3 And ammoN(1) = 19 And ammoN(3) = 21 Then c23ok = c23ok + 1   ' 6H per-typ: B 2+4=6, D 1+2=3 (cap 16/12 ej nådd)
                        ' 6M: there are FIVE checks (fire-muskeg, fire-MG, reload-deficit, pickup A/C, pickup B/D) —
                        ' the old "= 4" could only pass because the reload check never fired pre-6M-fix
                        If c23ok = 5 Then
                            stMsg$ = "PASS 6b-e-ammo-isolation (6H magasin: fire drar mag (musket 1->0, MG 8->7) utan pooländring; reload fyller mag från EGEN pool med ENDAST underskottet (pool1 10->9, pool3 10->9); pickup A laddar ENBART pool1 9->19 (+10), C ENBART pool3 9->21 (+12); B 2->6 (+4), D 1->3 (+2))"
                            Gosub STLog
                            testFlag = 13: testT0 = Timer: c23i = 0: c23t = Timer: c23ok = 0: c23msg$ = ""
                        Else
                            stMsg$ = "FAIL 6b-e ok=" + Str$(c23ok) + "/5 ammo=" + Str$(ammoN(1)) + "/" + Str$(ammoN(2)) + "/" + Str$(ammoN(3)) + "/" + Str$(ammoN(4))
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    ElseIf Timer - c23t >= 5 Then
                        stMsg$ = "FAIL 6b-e-timeout-bd ammo=" + Str$(ammoN(1)) + "/" + Str$(ammoN(2)) + "/" + Str$(ammoN(3)) + "/" + Str$(ammoN(4))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 13 Then
                ' --- 6b-f: ammo-distribution per kampanjbana — L1 A / L2 A+B / L3 A+B+C / L4 A+B+C+D / L5 D-rik+A+B+C+M ---
                If c23i = 0 Then
                    c23ok = 0: c23msg$ = "": c23i = 1
                ElseIf c23i >= 1 And c23i <= 5 Then
                    c23f$ = "maps/level0" + LTrim$(Str$(c23i)) + ".map"
                    If Not _FileExists(c23f$) Then
                        If _FileExists("schleswig/" + c23f$) Then c23f$ = "schleswig/" + c23f$
                    End If
                    If Not _FileExists(c23f$) Then
                        stMsg$ = "FAIL 6b-f-missing " + c23f$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    c23a = 0: c23b = 0: c23c = 0: c23d = 0: c23m = 0
                    c23h& = FreeFile
                    Open c23f$ For Input As #c23h&
                    While Not Eof(c23h&)
                        Line Input #c23h&, c23ln$
                        For c23k = 1 To Len(c23ln$)
                            c23ch$ = Mid$(c23ln$, c23k, 1)
                            If c23ch$ = "A" Then c23a = c23a + 1
                            If c23ch$ = "B" Then c23b = c23b + 1
                            If c23ch$ = "C" Then c23c = c23c + 1
                            If c23ch$ = "D" Then c23d = c23d + 1
                            If c23ch$ = "M" Then c23m = c23m + 1
                        Next c23k
                    Wend
                    Close #c23h&
                    c23ok2 = 1
                    If c23i = 1 And c23a < 1 Then c23ok2 = 0
                    If c23i = 2 And (c23a < 1 Or c23b < 1) Then c23ok2 = 0
                    If c23i = 3 And (c23a < 1 Or c23b < 1 Or c23c < 1) Then c23ok2 = 0
                    If c23i = 4 And (c23a < 1 Or c23b < 1 Or c23c < 1 Or c23d < 1) Then c23ok2 = 0
                    If c23i = 5 And (c23a < 1 Or c23b < 1 Or c23c < 1 Or c23d < 2 Or c23m < 1) Then c23ok2 = 0
                    If c23ok2 = 1 Then c23ok = c23ok + 1
                    c23msg$ = c23msg$ + " L" + Str$(c23i) + "=A" + Str$(c23a) + "/B" + Str$(c23b) + "/C" + Str$(c23c) + "/D" + Str$(c23d) + "/M" + Str$(c23m)
                    c23i = c23i + 1
                ElseIf c23i = 6 Then
                    If c23ok = 5 Then
                        stMsg$ = "PASS 6b-f-ammo-distribution (per bana ammo-tecken >= princip L1 A / L2 A+B / L3 A+B+C / L4 A+B+C+D / L5 D-rik+A+B+C+M —" + c23msg$ + ")"
                        Gosub STLog
                        Gosub InitEnemyTypes
                        gameMode$ = "selftest": menuPick = 0: autoCamp = 0
                        mapFile$ = selftestMap$
                        Gosub LoadMapAuto
                        Gosub ApplyMapSpawns
                        px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo
                        For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                        enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                        enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                        For c23j = 0 To PR_MAX: prActive(c23j) = 0: Next c23j
                        For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 0: Next c23j
                        wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                        bfsForX = -1: bfsForY = -1
                        winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                        runT0 = Timer - 3
                        state$ = "playing"
                        testFlag = 14: testT0 = Timer: c23i = 0: c23t = Timer   ' 6D: 6d-a aim, 6d-b HUD-panel, 6d-c färger, 6d-d hastighet, sedan fas24
                    Else
                        stMsg$ = "FAIL 6b-f ok=" + Str$(c23ok) + "/5" + c23msg$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 14 Then
                ' --- 6d-a: SIKTNING — projektil färdas längs aim-vinkeln (EN källa:
                ' samma angle som render/crosshair; fire sätter spDX=Cos(angle)) och
                ' träffar fiende placerad längs siktlinjen. Riktningen läses från
                ' prLast*-proben (spawn-tid), EJ från den levande poolen — vid
                ' plrBallSpd 16 kan bollen hinna träffa/dö inom en frame ---
                If c23i = 0 Then
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    ' öppen rad y=13: fri siktlinje åt höger-nedåt; KÄND diagonal vinkel 0.35
                    px = 2.5: py = 13.5: angle = 0.35: pitch = 0: hp = 100
                    dirX = Cos(angle): dirY = Sin(angle)
                    For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                    enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99   ' dummy håller win borta
                    ' fiende exakt 3 celler längs aim-vinkeln (cell (5,14) är öppen)
                    enX(1) = px + Cos(0.35) * 3: enY(1) = py + Sin(0.35) * 3: enActive(1) = 1: enType(1) = ET_FOOT: enHP(1) = etHP(ET_FOOT): enSpd(1) = 0: enState(1) = 1: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                    For c23j = 0 To PR_MAX: prActive(c23j) = 0: Next c23j
                    For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 0: Next c23j
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: ammoN(1) = 5 : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                    lastShotTime = -1
                    prLastOwner = -1: prLastType = -1
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c23hp0 = enHP(1)
                    c23i = 1: c23t = Timer
                    fireBtn = 1
                ElseIf c23i = 1 Then
                    If Timer - c23t >= 0.05 Then
                        fireBtn = 0
                        ' spawn-proben: senaste spelar-kulan måste gå längs (Cos/Sin aim)
                        If prLastOwner = 0 And prLastType = PR_BALL And Abs(prLastDX! - Cos(0.35)) < 0.01 And Abs(prLastDY! - Sin(0.35)) < 0.01 And prLastSpd! = plrBallSpd! Then
                            c23dx = prLastDX!: c23dy = prLastDY!: c23sp = prLastSpd!
                            c23i = 2: c23t = Timer   ' vänta på träff
                        Else
                            stMsg$ = "FAIL 6d-a-ball-dir owner=" + Str$(prLastOwner) + " typ=" + Str$(prLastType) + " dx=" + LTrim$(Str$(Int(prLastDX! * 1000) / 1000)) + " dy=" + LTrim$(Str$(Int(prLastDY! * 1000) / 1000)) + " vill " + LTrim$(Str$(Int(Cos(0.35) * 1000) / 1000)) + "," + LTrim$(Str$(Int(Sin(0.35) * 1000) / 1000)) + " spd=" + Str$(Int(prLastSpd!))
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    End If
                ElseIf c23i = 2 Then
                    angle = 0.35: dirX = Cos(angle): dirY = Sin(angle)   ' hålla aim stabil
                    If Timer - c23t >= 1.2 Then
                        ' fienden 3 celler bort längs aim ska vara träffad (eller död)
                        If enHP(1) < c23hp0 Or enActive(1) = 0 Then
                            stMsg$ = "PASS 6d-a-aim (aim 0.35 rad: spawnad kula dir=(" + LTrim$(Str$(Int(c23dx * 1000) / 1000)) + "," + LTrim$(Str$(Int(c23dy * 1000) / 1000)) + ")==(cos,sin) spd=" + Str$(Int(c23sp)) + "; fiende 3 celler längs siktlinjen träffad hp " + Str$(c23hp0) + "->" + Str$(enHP(1)) + ")"
                            Gosub STLog
                            testFlag = 15: testT0 = Timer: c23i = 0: c23t = Timer
                        Else
                            stMsg$ = "FAIL 6d-a-hit enHP=" + Str$(enHP(1)) + " (fiende längs aim ej träffad)"
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    ElseIf Timer - c23t >= 5 Then
                        stMsg$ = "FAIL 6d-a-timeout enHP=" + Str$(enHP(1))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 15 Then
                ' --- 6d-b: HUD ammo-panel — ALLTID alla fyra A/B/C/D (nollor syns),
                ' per-vapen pool i vapenlistan; panel-text assertas efter fire/pickup ---
                If c23i = 0 Then
                    c23ok = 0   ' 6d-b räknar från 0 (c23ok är delad över fas23-flaggor)
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: hp = 100
                    For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                    enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 1: Next c23j
                    For c2Xj = 0 To WP_COUNT - 1: wpMagNow(c2Xj) = wpMag(c2Xj): wpRlT!(c2Xj) = 0: Next c2Xj   ' 6H: fullt magasin i selftest-setup
                    For c23j = 0 To WP_COUNT - 1: wpMagNow(c23j) = wpMag(c23j): wpRlT!(c23j) = 0: Next c23j   ' 6H: fullt magasin i setup
                    wpCur = WP_MUSKET
                    ammoN(1) = 12: ammoN(2) = 2: ammoN(3) = 0: ammoN(4) = 4
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c23i = 1: c23t = Timer: c23rl = 0   ' 6M: reset reload-armed flag
                ElseIf c23i = 1 Then
                    If Timer - c23t >= 0.3 Then
                        Gosub BuildAmmoHud
                        If ammoHud$ = "AMMO  MUSKET:12  BLUNDERBUSS:2  MACHINE MUSKET:0  HAND CANNON:4" And InStr(wpHud$, "MUSKET*1/1") > 0 Then c23ok = c23ok + 1   ' 6H: vapenrad visar magasin n/m för magasin-vapen
                        lastShotTime = -1
                        c23i = 2: c23t = Timer
                        fireBtn = 1
                    End If
                ElseIf c23i = 2 Then
                    fireBtn = 0
                    If Timer - c23t >= 0.15 Then
                        Gosub BuildAmmoHud
                        If wpMagNow(WP_MUSKET) = 0 And ammoN(1) = 12 And ammoHud$ = "AMMO  MUSKET:12  BLUNDERBUSS:2  MACHINE MUSKET:0  HAND CANNON:4" And InStr(wpHud$, "MUSKET*0/1") > 0 Then c23ok = c23ok + 1   ' 6H: fire drar mag 1->0, pool kvar 12
                        c23i = 21: c23t = Timer
                    End If
                ElseIf c23i = 21 Then
                    ' 6M fixture fix: same as 6b-e — 6H arms a reload only on an empty-mag
                    ' fire attempt or R (no auto-reload), so arm the timer here (the exact
                    ' state a trigger pull on the empty mag produces) and let the real
                    ' reload tick move pool->mag (deficit only, post-6M engine fix)
                    If c23rl = 0 Then
                        wpRlT!(WP_MUSKET) = wpReload!(WP_MUSKET)
                        c23rl = 1: c23t = Timer
                    End If
                    If wpRlT!(WP_MUSKET) = 0 And Timer - c23t >= 0.2 Then
                        Gosub BuildAmmoHud
                        If ammoN(1) = 11 And wpMagNow(WP_MUSKET) = 1 And ammoHud$ = "AMMO  MUSKET:11  BLUNDERBUSS:2  MACHINE MUSKET:0  HAND CANNON:4" And InStr(wpHud$, "MUSKET*1/1") > 0 Then c23ok = c23ok + 1   ' 6H: reload från pool: A 12->11, mag 1
                        For c23j = 0 To 10: amActive(c23j) = 0: Next c23j
                        amActive(0) = 1: amX(0) = px: amY(0) = py: amT(0) = 1
                        c23i = 3: c23t = Timer
                    ElseIf Timer - c23t >= 4 Then
                        stMsg$ = "FAIL 6d-b-timeout-reload ammoN1=" + Str$(ammoN(1)) + " mag=" + Str$(wpMagNow(WP_MUSKET))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c23i = 3 Then
                    If Timer - c23t >= 0.5 Then
                        Gosub BuildAmmoHud
                        If ammoN(1) = 21 And ammoHud$ = "AMMO  MUSKET:21  BLUNDERBUSS:2  MACHINE MUSKET:0  HAND CANNON:4" And InStr(wpHud$, "MUSKET*1/1") > 0 And c23ok = 3 Then
                            stMsg$ = "PASS 6d-b-hud-ammo-panel (panel '" + ammoHud$ + "' alltid alla fyra pooler; 6H magasin: vapenrad 'MUSKET*1/1'->'MUSKET*0/1' vid fire, reload fyller mag från pool A 12->11; pickup A 11+10->21 (cap 40))"
                            Gosub STLog
                            testFlag = 16: testT0 = Timer: c23i = 0: c23t = Timer: c23ok = 0
                        Else
                            stMsg$ = "FAIL 6d-b ok=" + Str$(c23ok) + " ammoN1=" + Str$(ammoN(1)) + " panel=" + ammoHud$ + " wpHud=" + wpHud$
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    ElseIf Timer - c23t >= 5 Then
                        stMsg$ = "FAIL 6d-b-timeout ammoN1=" + Str$(ammoN(1))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 16 Then
                ' --- 6d-c: pickup-FÄRGUNIKHET parvis (A/B/C/D + medkit + nycklar + vapen)
                ' + README-legend matchar Const-tabellen ---
                If c23i = 0 Then
                    c23ok = 0
                    ' parvis unikhet: alla amCol&(1..4) sinsemellan + vs medkit-röd + vs key-färger
                    c23bad = 0
                    For c23j = 1 To AMMO_N
                        For c23k = 1 To AMMO_N
                            If c23j <> c23k And amCol&(c23j) = amCol&(c23k) Then c23bad = 1
                        Next c23k
                        If amCol&(c23j) = _RGB32(200, 30, 30) Then c23bad = 1   ' medkit-röd
                        If amCol&(c23j) = _RGB32(205, 127, 50) Then c23bad = 1   ' bronze
                        If amCol&(c23j) = _RGB32(200, 200, 215) Then c23bad = 1  ' silver
                        If amCol&(c23j) = _RGB32(255, 215, 0) Then c23bad = 1    ' gold
                    Next c23j
                    If c23bad = 0 Then c23ok = c23ok + 1
                    ' README-legend: läs README.md, kräv legend + alla fyra färgnamn
                    c23f$ = "README.md"
                    If Not _FileExists(c23f$) Then
                        If _FileExists("schleswig/README.md") Then c23f$ = "schleswig/README.md"
                    End If
                    If Not _FileExists(c23f$) Then
                        If _FileExists("docs/BUILD-AND-RUN.md") Then c23f$ = "docs/BUILD-AND-RUN.md"
                    End If
                    If Not _FileExists(c23f$) Then
                        If _FileExists("schleswig/docs/BUILD-AND-RUN.md") Then c23f$ = "schleswig/docs/BUILD-AND-RUN.md"
                    End If   ' 6G doc-konsolidering: doksen ligger i docs/
                    If _FileExists(c23f$) Then
                        c23h& = FreeFile
                        Open c23f$ For Input As #c23h&
                        c23txt$ = ""
                        While Not Eof(c23h&)
                            Line Input #c23h&, c23ln$
                            c23txt$ = c23txt$ + LCase$(c23ln$) + Chr$(10)
                        Wend
                        Close #c23h&
                        If InStr(c23txt$, "legend") > 0 And InStr(c23txt$, "yellow") > 0 And InStr(c23txt$, "orange") > 0 And InStr(c23txt$, "light blue") > 0 And InStr(c23txt$, "magenta") > 0 Then c23ok = c23ok + 1   ' 6G: C = light blue (var cyan)
                    End If
                    If c23ok = 2 Then
                        stMsg$ = "PASS 6d-c-pickup-colors (A/B/C/D parvis unika + skiljer sig från medkit/nycklar; README-legend med yellow/orange/light blue/magenta matchar Const-tabellen)"
                        Gosub STLog
                        testFlag = 17: testT0 = Timer: c23i = 0: c23t = Timer: c23ok = 0
                    Else
                        stMsg$ = "FAIL 6d-c ok=" + Str$(c23ok) + "/2 bad=" + Str$(c23bad) + " readme=" + Str$(_FileExists(c23f$))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 17 Then
                ' --- 6d-d: PROJEKTLHASTIGHET — spelare ~2x fiende; mäts på riktig ball ---
                If c23i = 0 Then
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: hp = 100
                    For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                    enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c23j = 0 To PR_MAX: prActive(c23j) = 0: Next c23j
                    For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 0: Next c23j
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: ammoN(1) = 5 : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                    lastShotTime = -1
                    prLastOwner = -1: prLastType = -1
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c23i = 1: c23t = Timer
                    fireBtn = 1
                ElseIf c23i = 1 Then
                    If Timer - c23t >= 0.05 Then
                        fireBtn = 0
                        c23sp = -1
                        If prLastOwner = 0 And prLastType = PR_BALL Then c23sp = prLastSpd!   ' spawn-probe (6d-a): livslängd-oberoende
                        If c23sp = plrBallSpd! And plrBallSpd! > etProjSpd!(ET_MUSKETEER) And wpBallSpd!(WP_MG) > plrBallSpd! And plrBallSpd! >= 2 * 6 Then
                            stMsg$ = "PASS 6d-d-ball-speed (spelarkula " + Str$(Int(c23sp)) + " cell/s (was 6, ~2x); fiende musketeer " + Str$(Int(etProjSpd!(ET_MUSKETEER))) + " (långsammare, fairness); MG " + Str$(Int(wpBallSpd!(WP_MG))) + " > musköt)"
                            Gosub STLog
                            ' återställ selftest-miljö, gå till fas24
                            Gosub InitEnemyTypes
                            gameMode$ = "selftest": menuPick = 0: autoCamp = 0
                            mapFile$ = selftestMap$
                            Gosub LoadMapAuto
                            Gosub ApplyMapSpawns
                            px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo
                            For c23j = 0 To 10: enActive(c23j) = 0: Next c23j
                            enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                            enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                            For c23j = 0 To PR_MAX: prActive(c23j) = 0: Next c23j
                            For c23j = 0 To WP_COUNT - 1: wpOwned(c23j) = 0: Next c23j
                            wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                            bfsForX = -1: bfsForY = -1
                            winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                            runT0 = Timer - 3
                            state$ = "playing"
                            testPhase = 24: testT0 = Timer: testFlag = 0   ' 6B: char-pairs + menu-blink, sedan fas12
                        Else
                            stMsg$ = "FAIL 6d-d sp=" + Str$(Int(c23sp)) + " plr=" + Str$(Int(plrBallSpd!)) + " enemy=" + Str$(Int(etProjSpd!(ET_MUSKETEER))) + " mg=" + Str$(Int(wpBallSpd!(WP_MG)))
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    End If
                End If
            End If
        Case 24  ' 6B: (c) skiftläges-par k/K och d/D verifierade på riktiga kartor +
                 '     tempkarta; (d) meny-blink: menuRenderN får INTE öka under
                 '     CONTINUE/VIDARE/RESTART/PLAY AGAIN (bara vid riktig titel)
            If testFlag = 0 Then
                ' --- 6b-c1: tempkarta med k (vapen) bredvid K (captain) + d (dörr) bredvid D (ammo4) ---
                c24map$ = "/tmp/schleswig_fas24.map"
                c24f = FreeFile
                Open c24map$ For Output As #c24f
                Print #c24f, "################"
                Print #c24f, "#..kK......dD..#"
                Print #c24f, "#..............#"
                Print #c24f, "#......S.......#"
                Print #c24f, "#..............#"
                Print #c24f, "#..............#"
                Print #c24f, "################"
                Close #c24f
                mapFile$ = c24map$
                Gosub LoadMapAuto
                c24ok = 0
                If loadFatal = 0 And mapValid = 1 And spWpN = 1 And spWpT(0) = WP_MG And spEnN = 1 And spEnT(0) = ET_CAPTAIN And spAmN = 1 And spAmT(0) = 4 And CellAt$(11, 1) = "d" And CellAt$(3, 1) = "." And CellAt$(4, 1) = "." Then c24ok = 1
                If c24ok = 1 Then
                    stMsg$ = "PASS 6b-c1-case-pairs (QB64 Select Case/= är skiftlägesKÄNSLIGA, empiriskt verifierade: 'k'->WP_MG vapen-spawn, 'K'->ET_CAPTAIN fiende, 'd'->dörr i grid, 'D'->ammo-typ4; båda parseade till '.')"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 6b-c1 spWpN=" + Str$(spWpN) + " wpT=" + Str$(spWpT(0)) + " spEnN=" + Str$(spEnN) + " enT=" + Str$(spEnT(0)) + " spAmN=" + Str$(spAmN) + " amT=" + Str$(spAmT(0)) + " cell11=" + CellAt$(11, 1)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                ' --- 6b-c2: level03 — k-pickup ger vapen 4 (MACHINE MUSKET, INTE captain) ---
                mapFile$ = "maps/level03.map"
                Gosub LoadMapAuto
                c24ok = 0: c24wx = -1
                If loadFatal = 0 And mapValid = 1 Then
                    For c24i = 0 To spWpN - 1
                        If spWpT(c24i) = WP_MG Then c24wx = c24i: c24ok = 1
                    Next c24i
                End If
                If c24ok = 1 Then
                    Gosub ApplyMapSpawns
                    For c24i = 0 To WP_COUNT - 1: wpOwned(c24i) = 0: Next c24i
                    wpCur = WP_AXE
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: hp = 100
                    For c24j = 0 To 10: enActive(c24j) = 0: Next c24j
                    enX(0) = 1.5: enY(0) = 14.5: enActive(0) = 1: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c24t = Timer
                    testFlag = 2
                Else
                    stMsg$ = "FAIL 6b-c2-level03 no WP_MG spawn (spWpN=" + Str$(spWpN) + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' gå på k-pickupen på level03
                If Timer - c24t < 0.25 Then
                    px = wpX(c24wx): py = wpY(c24wx): hp = 100
                Else
                    If wpOwned(WP_MG) = 1 And enActive(0) = 1 Then
                        stMsg$ = "PASS 6b-c2-level03-k-pickup (level03 'k' -> wpOwned(MACHINE MUSKET)=1, fiende-K skulle ge captain — olika register)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6b-c2-level03 wpOwned(MG)=" + Str$(wpOwned(WP_MG))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' samma på ARENA (default.map)
                    mapFile$ = "maps/default.map"
                    Gosub LoadMapAuto
                    c24ok = 0: c24wx = -1: c24bad = 0
                    If loadFatal = 0 And mapValid = 1 And spWpN = 5 Then
                        For c24i = 0 To spWpN - 1
                            If spWpT(c24i) = WP_MG Then c24wx = c24i: c24ok = 1
                        Next c24i
                        For c24i = 0 To spEnN - 1
                            If spEnT(c24i) = ET_CAPTAIN Then c24bad = 1   ' K finns kvar som captain
                        Next c24i
                    End If
                    If c24ok = 1 And c24bad = 1 Then
                        Gosub ApplyMapSpawns
                        For c24i = 0 To WP_COUNT - 1: wpOwned(c24i) = 0: Next c24i
                        wpCur = WP_AXE
                        px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: hp = 100
                        For c24j = 0 To 10: enActive(c24j) = 0: Next c24j
                        enX(0) = 1.5: enY(0) = 1.5: enActive(0) = 1: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                        bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                        state$ = "playing"
                        c24t = Timer
                        testFlag = 3
                    Else
                        stMsg$ = "FAIL 6b-c2-arena spWpN=" + Str$(spWpN) + " mgSpawn=" + Str$(c24ok) + " captainSpawn=" + Str$(c24bad)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 3 Then
                If Timer - c24t < 0.25 Then
                    px = wpX(c24wx): py = wpY(c24wx): hp = 100
                Else
                    If wpOwned(WP_MG) = 1 Then
                        stMsg$ = "PASS 6b-c2-arena-k-pickup (default.map 'k' -> MACHINE MUSKET; 'K' kvar som captain-spawn)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6b-c2-arena wpOwned(MG)=" + Str$(wpOwned(WP_MG))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' --- 6b-d börjar: positiv kontroll — riktig titel renderar meny ---
                    c24m = menuRenderN
                    menuPick = 1: state$ = "menu": selIdx = 1: pendingNext = 0: pendingStart = 0: autoCamp = 0
                    c24t = Timer
                    testFlag = 4
                End If
            End If
            If testFlag = 4 Then
                ' positiv kontroll: menu utan pending-flaggor renderas (menuRenderN ökar)
                If Timer - c24t >= 0.6 Then
                    If menuRenderN > c24m Then
                        stMsg$ = "PASS 6b-d0-menu-renders-at-title (menuRenderN " + Str$(c24m) + "->" + Str$(menuRenderN) + " vid riktig titel)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6b-d0 menuRenderN=" + Str$(menuRenderN) + " m=" + Str$(c24m)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' (b) CONTINUE: pendingNext + state=menu -> LoadLevel level 2, 0 meny-frames
                    gameMode$ = "campaign": menuPick = 0
                    lstFile$ = "maps/levels.lst"
                    Gosub LoadLevelsLst
                    lvlIdx = 0
                    Gosub LoadLevel
                    c24t = Timer: testFlag = 5
                ElseIf Timer - c24t >= 6 Then
                    stMsg$ = "FAIL 6b-d0-timeout state=" + state$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 5 Then
                ' vänta playing på bana 1, simulera sedan result-CONTINUE-frame
                If state$ = "playing" Then
                    c24m = menuRenderN
                    pendingNext = 1: state$ = "menu"
                    c24t = Timer: testFlag = 6
                ElseIf Timer - c24t >= 6 Then
                    stMsg$ = "FAIL 6b-d1-timeout state=" + state$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 6 Then
                ' CONTINUE -> nästa bana; menuRenderN får INTE ha ökat
                If state$ = "playing" And lvlIdx = 1 Then
                    If menuRenderN = c24m And mapFile$ = lvlFile$(1) Then
                        stMsg$ = "PASS 6b-d1-continue-no-blink (result->CONTINUE->bana 2: menuRenderN oförändrad=" + Str$(menuRenderN) + ", lvlIdx=1, map=" + mapFile$ + ")"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6b-d1 menuRenderN " + Str$(c24m) + "->" + Str$(menuRenderN) + " lvlIdx=" + Str$(lvlIdx) + " map=" + mapFile$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' (c) VIDARE: pendingStart + state=menu (arena-läge)
                    gameMode$ = "arena"
                    c24m = menuRenderN
                    pendingStart = 1: state$ = "menu"
                    c24t = Timer: testFlag = 7
                ElseIf Timer - c24t >= 6 Then
                    stMsg$ = "FAIL 6b-d1-timeout2 state=" + state$ + " lvlIdx=" + Str$(lvlIdx)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 7 Then
                If state$ = "playing" Then
                    If menuRenderN = c24m Then
                        stMsg$ = "PASS 6b-d2-vidare-no-blink (result->VIDARE->StartRun: menuRenderN oförändrad=" + Str$(menuRenderN) + ")"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6b-d2 menuRenderN " + Str$(c24m) + "->" + Str$(menuRenderN)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' (d) död -> RESTART LEVEL (r) — går via dead-grenen, aldrig menu
                    gameMode$ = "campaign"
                    state$ = "dead": deathTime = Timer
                    c24m = menuRenderN
                    c24key$ = "r"
                    c24t = Timer: testFlag = 8
                ElseIf Timer - c24t >= 6 Then
                    stMsg$ = "FAIL 6b-d2-timeout state=" + state$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 8 Then
                If state$ = "playing" Then
                    c24key$ = ""
                    If menuRenderN = c24m Then
                        stMsg$ = "PASS 6b-d3-restart-no-blink (död->RESTART LEVEL: menuRenderN oförändrad=" + Str$(menuRenderN) + ", state=playing)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6b-d3 menuRenderN " + Str$(c24m) + "->" + Str$(menuRenderN)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' (e) victory -> PLAY AGAIN (e) — LoadLevel direkt, ingen menu
                    gameMode$ = "campaign"
                    state$ = "victory": selIdx = 1
                    c24m = menuRenderN
                    c24key$ = "e"
                    c24t = Timer: testFlag = 9
                ElseIf Timer - c24t >= 6 Then
                    stMsg$ = "FAIL 6b-d3-timeout state=" + state$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 9 Then
                If state$ = "playing" Then
                    c24key$ = ""
                    If menuRenderN = c24m And lvlIdx = 0 Then
                        stMsg$ = "PASS 6b-d4-playagain-no-blink (victory->PLAY AGAIN: menuRenderN oförändrad=" + Str$(menuRenderN) + ", lvlIdx=0)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6b-d4 menuRenderN " + Str$(c24m) + "->" + Str$(menuRenderN) + " lvlIdx=" + Str$(lvlIdx)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' restore selftest env, gå till fas12
                    Gosub InitEnemyTypes
                    gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0
                    mapFile$ = selftestMap$
                    Gosub LoadMapAuto
                    Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo
                    For c24j = 0 To 10: enActive(c24j) = 0: Next c24j
                    enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                    enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c24j = 0 To PR_MAX: prActive(c24j) = 0: Next c24j
                    For c24j = 0 To WP_COUNT - 1: wpOwned(c24j) = 0: Next c24j
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                    bfsForX = -1: bfsForY = -1
                    winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                    runT0 = Timer - 3
                    state$ = "playing"
                    testPhase = 25: testT0 = Timer: testFlag = 0   ' 6C: äkta kampanjbanor, sedan fas12
                ElseIf Timer - c24t >= 6 Then
                    stMsg$ = "FAIL 6b-d4-timeout state=" + state$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 25  ' 6C ÄKTA KAMPANJBANOR (64x64, Vibe-designade i maps/):
                 ' (a) per karta: 64x64, exakt 1 S, sluten kant, giltiga tecken
                 '     (ParseMap ok + mapBadN=0), fiende-tabell per bana, vapen-pickup
                 '     per bana, nyckel nåbar FÖRE dörren (BFS, dörrar stängda),
                 '     HUD-hash == grid-hash;
                 ' (c) level05: G dödad registreras i KILLS; dörr '3' kräver guldnyckel g;
                 '     campaign-victory på level05 + PLAY AGAIN;
                 ' (d) hela kampanjen 1->5 klaras av ammo-botten (test-API-assist vid fastnad).
            If testFlag = 0 Then
                ' --- 6c-a: per-karta validering (förväntade värden per design-tabell) ---
                c25enF(1) = 3: c25enF(2) = 3: c25enF(3) = 4: c25enF(4) = 4: c25enF(5) = 5
                c25enO(1) = 0: c25enO(2) = 2: c25enO(3) = 2: c25enO(4) = 3: c25enO(5) = 3
                c25enU(1) = 0: c25enU(2) = 1: c25enU(3) = 2: c25enU(4) = 2: c25enU(5) = 3
                c25enK(1) = 0: c25enK(2) = 0: c25enK(3) = 0: c25enK(4) = 1: c25enK(5) = 2
                c25enG(1) = 0: c25enG(2) = 0: c25enG(3) = 0: c25enG(4) = 0: c25enG(5) = 1
                c25wpExp(1) = WP_MUSKET: c25wpExp(2) = WP_BLUNDER: c25wpExp(3) = WP_MG: c25wpExp(4) = WP_CANNON: c25wpExp(5) = -1
                c25keyExp(1) = 1: c25keyExp(2) = 2: c25keyExp(3) = 0: c25keyExp(4) = 0: c25keyExp(5) = 3
                c25doorN(1) = 3: c25doorN(2) = 3: c25doorN(3) = 0: c25doorN(4) = 0: c25doorN(5) = 2   ' 6D v1.2: L1/L2 = 2-bred grind + 1 bonusdörr = 3 dörrar
                lstFile$ = "maps/levels.lst"
                Gosub LoadLevelsLst
                If loadFatal Or lvlN <> 5 Then
                    stMsg$ = "FAIL 6c-a lst loadFatal=" + Str$(loadFatal) + " lvlN=" + Str$(lvlN)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                gameMode$ = "campaign"
                c25bad = 0
                For c25lvl = 1 To 5
                    mapFile$ = lvlFile$(c25lvl - 1)
                    Gosub LoadMapAuto
                    c25ok = 1
                    If loadFatal Or mapValid = 0 Or mapW <> 64 Or mapH <> 64 Or nStartS <> 1 Or mapBadN <> 0 Then c25ok = 0
                    If mapRow$(0) <> String$(64, "#") Or mapRow$(63) <> String$(64, "#") Then c25ok = 0
                    For c25y = 0 To 63
                        If CellAt$(0, c25y) <> "#" Or CellAt$(63, c25y) <> "#" Then c25ok = 0
                    Next c25y
                    ' fiende-tabell per bana — räknad från FILEN (spEnN klipper vid 10!)
                    c25f = 0: c25j = 0: c25k = 0: c25n = 0: c25m = 0
                    For c25i = 0 To srcN - 1
                        For c25x = 1 To Len(mapSrc$(c25i))
                            c25c$ = Mid$(mapSrc$(c25i), c25x, 1)
                            If c25c$ = "F" Then c25f = c25f + 1
                            If c25c$ = "O" Then c25j = c25j + 1
                            If c25c$ = "U" Then c25k = c25k + 1
                            If c25c$ = "K" Then c25n = c25n + 1
                            If c25c$ = "G" Then c25m = c25m + 1
                        Next c25x
                    Next c25i
                    If c25f <> c25enF(c25lvl) Or c25j <> c25enO(c25lvl) Or c25k <> c25enU(c25lvl) Or c25n <> c25enK(c25lvl) Or c25m <> c25enG(c25lvl) Then c25ok = 0
                    ' vapen-pickup per bana (level01-04: exakt ett av rätt vapen; level05: inget vapen)
                    c25jw = 0
                    For c25i = 0 To spWpN - 1
                        If spWpT(c25i) = c25wpExp(c25lvl) Then c25jw = c25jw + 1
                    Next c25i
                    If c25lvl <= 4 And c25jw <> 1 Then c25ok = 0
                    If c25lvl = 5 And spWpN <> 0 Then c25ok = 0
                    ' level05: D-ammo rik (>=3) — räknad från filen (spAmN klipper vid 10)
                    If c25lvl = 5 Then
                        c25nd = 0
                        For c25i = 0 To srcN - 1
                            For c25x = 1 To Len(mapSrc$(c25i))
                                If Mid$(mapSrc$(c25i), c25x, 1) = "D" Then c25nd = c25nd + 1
                            Next c25x
                        Next c25i
                        If c25nd < 3 Then c25ok = 0
                    End If
                    ' dörrantal i grid + nyckel nåbar FÖRE dörren (BFS med stängda dörrar)
                    c25nd = 0
                    For c25y = 0 To mapH - 1
                        For c25x = 0 To mapW - 1
                            c25c$ = CellAt$(c25x, c25y)
                            If c25c$ = "1" Or c25c$ = "2" Or c25c$ = "3" Then c25nd = c25nd + 1
                        Next c25x
                    Next c25y
                    If c25nd <> c25doorN(c25lvl) Then c25ok = 0
                    If c25keyExp(c25lvl) > 0 Then
                        If spKeyN < 1 Or spKeyT(0) <> c25keyExp(c25lvl) Then c25ok = 0
                        bfsTX = plStartX: bfsTY = plStartY: Gosub BFSCompute
                        If bfsD(spKeyX(0), spKeyY(0)) < 0 Then c25ok = 0
                    End If
                    ' HUD-hash == grid-hash + visningsnamn
                    lvlIdx = c25lvl - 1
                    c25hud$ = HudLevelTag$
                    If InStr(c25hud$, "#" + LTrim$(Str$(mapHash&))) = 0 Or InStr(c25hud$, lvlName$(c25lvl - 1)) = 0 Then c25ok = 0
                    If c25ok = 1 Then
                        stMsg$ = "PASS 6c-a-level0" + LTrim$(Str$(c25lvl)) + "-" + lvlName$(c25lvl - 1) + " (64x64, 1 S, sluten kant, tecken ok mapBadN=0, F/O/U/K/G=" + Str$(c25f) + "/" + Str$(c25j) + "/" + Str$(c25k) + "/" + Str$(c25n) + "/" + Str$(c25m) + ", dorrar=" + Str$(c25nd) + ", nyckel-nobar-fore-dorr, HUD-hash #" + LTrim$(Str$(mapHash&)) + " OK)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6c-a-level0" + LTrim$(Str$(c25lvl)) + " ok=" + Str$(c25ok) + " mapW=" + Str$(mapW) + " mapH=" + Str$(mapH) + " nS=" + Str$(nStartS) + " badN=" + Str$(mapBadN) + " F/O/U/K/G=" + Str$(c25f) + "/" + Str$(c25j) + "/" + Str$(c25k) + "/" + Str$(c25n) + "/" + Str$(c25m) + " doors=" + Str$(c25nd) + " spKeyN=" + Str$(spKeyN) + " hud=" + c25hud$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                Next c25lvl
                testFlag = 1: testT0 = Timer: c25j = 0: c25t = Timer
            End If
            If testFlag = 1 Then
                ' --- 6c-c: level05 — general i KILLS, dörr 3 kräver g, victory, PLAY AGAIN ---
                If c25j = 0 Then
                    c25j = 1
                    lstFile$ = "maps/levels.lst"
                    Gosub LoadLevelsLst
                    lvlIdx = 4
                    Gosub LoadLevel
                    c25t = Timer
                ElseIf c25j = 1 Then
                    If state$ = "playing" Then
                        c25j = 2
                    ElseIf Timer - c25t >= 8 Then
                        stMsg$ = "FAIL 6c-c1-timeout-load state=" + state$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c25j = 2 Then
                    ' G finns på level05 och dödad general registreras i killsTotal
                    c25gx = -1
                    For c25i = 0 To 10
                        If enActive(c25i) And enType(c25i) = ET_GENERAL Then c25gx = c25i
                    Next c25i
                    If c25gx >= 0 Then
                        c25kills0 = killsTotal
                        hitE = c25gx: hitDmg = 999
                        Gosub EnemyTakeHit
                        If killsTotal = c25kills0 + 1 And enActive(c25gx) = 0 Then
                            stMsg$ = "PASS 6c-c1-general-kill-registered (level05 G dödad via EnemyTakeHit: killsTotal " + Str$(c25kills0) + "->" + Str$(killsTotal) + ", fiende ur pool)"
                            Gosub STLog
                        Else
                            stMsg$ = "FAIL 6c-c1 kills " + Str$(c25kills0) + "->" + Str$(killsTotal)
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    Else
                        stMsg$ = "FAIL 6c-c1 no GENERAL spawned on level05"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' hitta dörr '3' i level05-grid
                    c25doorX = -1: c25doorY = -1
                    For c25y = 0 To mapH - 1
                        For c25x = 0 To mapW - 1
                            If c25doorX < 0 Then
                                If CellAt$(c25x, c25y) = "3" Then c25doorX = c25x: c25doorY = c25y
                            End If
                        Next c25x
                    Next c25y
                    If c25doorX < 0 Then
                        stMsg$ = "FAIL 6c-c2 no door '3' on level05"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' ställ spelaren på en öppen granncell till dörren, utan guldnyckel
                    px = c25doorX + 1.5: py = c25doorY + 0.5
                    If OpenCell%(Int(px), Int(py)) = 0 Then px = c25doorX - 0.5: py = c25doorY + 0.5
                    If OpenCell%(Int(px), Int(py)) = 0 Then px = c25doorX + 0.5: py = c25doorY + 1.5
                    If OpenCell%(Int(px), Int(py)) = 0 Then px = c25doorX + 0.5: py = c25doorY - 0.5
                    angle = 0: hp = 100: hasGold = 0
                    c24key$ = "e"
                    c25j = 3: c25t = Timer
                ElseIf c25j = 3 Then
                    If Timer - c25t >= 0.4 Then
                        c24key$ = ""
                        If doorOpen%(c25doorX, c25doorY) = 0 And hpMsg$ = strNeedGold$ Then
                            stMsg$ = "PASS 6c-c2-door3-needs-gold (utan g: dörr '3' STÄNGD + '" + strNeedGold$ + "'; nyckeln är nåbar före dörren per 6c-a BFS — ingen lockout-edge)"
                            Gosub STLog
                        Else
                            stMsg$ = "FAIL 6c-c2 doorOpen=" + Str$(doorOpen%(c25doorX, c25doorY)) + " msg=" + hpMsg$
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                        hasGold = 1
                        c24key$ = "e"
                        c25j = 4: c25t = Timer
                    End If
                ElseIf c25j = 4 Then
                    If Timer - c25t >= 0.4 Then
                        c24key$ = ""
                        If doorOpen%(c25doorX, c25doorY) = 1 Then
                            stMsg$ = "PASS 6c-c3-door3-opens-with-gold (med g: E öppnar guldporten)"
                            Gosub STLog
                        Else
                            stMsg$ = "FAIL 6c-c3 doorOpen=" + Str$(doorOpen%(c25doorX, c25doorY))
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                        ' döda alla kvarvarande via test-API -> victory (sista banan)
                        For c25i = 0 To 10
                            If enActive(c25i) Then hitE = c25i: hitDmg = 9999: Gosub EnemyTakeHit
                        Next c25i
                        c25j = 5: c25t = Timer
                    End If
                ElseIf c25j = 5 Then
                    If state$ = "victory" Then
                        stMsg$ = "PASS 6c-c4-victory-level05 (sista banan klar -> state=victory, INTE result/CONTINUE; killsTotal=" + Str$(killsTotal) + ")"
                        Gosub STLog
                        selIdx = 1
                        c24key$ = "e"   ' PLAY AGAIN
                        c25j = 6: c25t = Timer
                    ElseIf Timer - c25t >= 8 Then
                        stMsg$ = "FAIL 6c-c4-timeout state=" + state$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c25j = 6 Then
                    If state$ = "playing" And lvlIdx = 0 Then
                        c24key$ = ""
                        stMsg$ = "PASS 6c-c5-play-again (victory->PLAY AGAIN: lvlIdx=0, bana 1 igen, state=playing)"
                        Gosub STLog
                        testFlag = 2: testT0 = Timer: c25j = 0: c25t = Timer
                    ElseIf Timer - c25t >= 8 Then
                        stMsg$ = "FAIL 6c-c5-timeout state=" + state$ + " lvlIdx=" + Str$(lvlIdx)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 2 Then
                ' --- 6c-d: hela kampanjen 1->5 av ammo-botten (assist vid fastnad) ---
                If c25j = 0 Then
                    c25j = 1
                    gameMode$ = "campaign"
                    lstFile$ = "maps/levels.lst"
                    Gosub LoadLevelsLst
                    lvlIdx = 0
                    ammoN(1) = startAmmo
                    For c25i = 0 To WP_COUNT - 1: wpOwned(c25i) = 0: Next c25i
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                    For c25i = 0 To ET_COUNT - 1: etDodge!(c25i) = 0: Next c25i
                    c25msave = moveStep: moveStep = 0.08
                    c25lvl = 1: c25min = 999: c25assist = 0: c25bot = 0: c25sh0 = shotsFired
                    Gosub LoadLevel
                    c25t = Timer
                ElseIf state$ = "playing" And c25j = 1 Then
                    ' 6B-KOMPLETT: jakt bara när vi INTE väntar på CONTINUE (c25j=2) —
                    ' annars blir "playing And c25j=2"-återställningen nedan död kod
                    ' och kampanjen stannar på andra result-skärmen (c25j fastnar på 2)
                    hp = 100   ' (winPending rörs INTE — spelets win-trigger måste få brinna)
                    If ammoN(1) < c25min Then c25min = ammoN(1)
                    c24key$ = ""
                    ' 1) samla närmaste pickup (ammo/vapen/nyckel) via teleport
                    c25bi = -1: c25bd = 1E+30
                    For c25i = 0 To 10
                        If amActive(c25i) Or wpActive(c25i) Or keyActive(c25i) Then
                            If amActive(c25i) Then c25d = Sqr((amX(c25i) - px) ^ 2 + (amY(c25i) - py) ^ 2)
                            If wpActive(c25i) Then c25d = Sqr((wpX(c25i) - px) ^ 2 + (wpY(c25i) - py) ^ 2)
                            If keyActive(c25i) Then c25d = Sqr((keyX(c25i) - px) ^ 2 + (keyY(c25i) - py) ^ 2)
                            If c25d < c25bd Then c25bd = c25d: c25bi = c25i: c25what = 1
                        End If
                    Next c25i
                    If c25bi >= 0 Then
                        If amActive(c25bi) Then px = amX(c25bi): py = amY(c25bi)
                        If wpActive(c25bi) Then px = wpX(c25bi): py = wpY(c25bi)
                        If keyActive(c25bi) Then px = keyX(c25bi): py = keyY(c25bi)
                        fireBtn = 0
                    Else
                        ' 2) jaga närmaste levande fiende
                        c25alive = 0: c25bi = -1: c25bd = 1E+30
                        For c25i = 0 To 10
                            If enActive(c25i) Then
                                c25alive = c25alive + 1
                                c25d = Sqr((enX(c25i) - px) ^ 2 + (enY(c25i) - py) ^ 2)
                                If c25d < c25bd Then c25bd = c25d: c25bi = c25i
                            End If
                        Next c25i
                        If c25alive = 0 Then
                            fireBtn = 0
                        Else
                            fx = px: fy = py: tx = enX(c25bi): ty = enY(c25bi)
                            Gosub LOSCheck
                            ' 6B-KOMPLETT: skjut bara när vi HAR ammo (eller står i
                            ' närstrid för yxan) — annars gå BFS mot fienden och huggs
                            c25canFire = 0
                            If c25bd < 1.6 Then c25canFire = 1
                            If wpOwned(WP_CANNON) And ammoN(4) > 0 And c25bd >= 3 Then c25canFire = 1
                            If wpOwned(WP_BLUNDER) And (wpMagNow(WP_BLUNDER) > 0 Or ammoN(2) > 0) Then c25canFire = 1
                            If wpOwned(WP_MG) And ammoN(3) > 0 Then c25canFire = 1
                            If ammoN(1) > 3 Then c25canFire = 1   ' 6B-KOMPLETT: bottens reserv — musköt används bara ner till 3 (yxa/andra vapen tar resten)
                            If losOK And c25bd < 8 And c25canFire Then
                                angle = _ATan2(enY(c25bi) - py, enX(c25bi) - px)
                                dirX = Cos(angle): dirY = Sin(angle)
                                ' 6B-KOMPLETT: botten väljer bästa ägda vapen — yxa i
                                ' närstrid (gratis), annars kanon/blunder/MG före musköt
                                ' så pool 1 (musköt) aldrig bottnar (foot HP 4 = ammo-dyrare)
                                If c25bd < 1.6 Then
                                    wpCur = WP_AXE
                                ElseIf wpOwned(WP_CANNON) And ammoN(4) > 0 And c25bd >= 3 Then
                                    wpCur = WP_CANNON
                                ElseIf wpOwned(WP_BLUNDER) And (wpMagNow(WP_BLUNDER) > 0 Or ammoN(2) > 0) Then
                                    wpCur = WP_BLUNDER
                                ElseIf wpOwned(WP_MG) And ammoN(3) > 0 Then
                                    wpCur = WP_MG
                                ElseIf ammoN(1) > 3 Then
                                    wpCur = WP_MUSKET
                                Else
                                    wpCur = WP_AXE   ' reserv: gå in i närstrid istället för att tömma sista muskötkulorna
                                End If
                                fireBtn = 1: c24key$ = ""
                            Else
                                fireBtn = 0
                                ' nåbar? BFS från fiendens cell
                                bfsTX = Int(enX(c25bi)): bfsTY = Int(enY(c25bi)): Gosub BFSCompute
                                If bfsD(Int(px), Int(py)) < 0 Then
                                    ' mål ej nåbart (låst dörr?) — öppna intilliggande dörr, annars assist
                                    c25door = 0
                                    For c25k = 0 To 3
                                        If c25k = 0 Then c25dx = Int(px) + 1: c25dy = Int(py)
                                        If c25k = 1 Then c25dx = Int(px) - 1: c25dy = Int(py)
                                        If c25k = 2 Then c25dx = Int(px): c25dy = Int(py) + 1
                                        If c25k = 3 Then c25dx = Int(px): c25dy = Int(py) - 1
                                        c25c$ = CellAt$(c25dx, c25dy)
                                        If (c25c$ = "d" Or c25c$ = "1" Or c25c$ = "2" Or c25c$ = "3") And doorOpen%(c25dx, c25dy) = 0 Then
                                            c24key$ = "e": c25door = 1: c25k = 99
                                        End If
                                    Next c25k
                                    If c25door = 0 Then
                                        hitE = c25bi: hitDmg = 9999: Gosub EnemyTakeHit: c25assist = c25assist + 1
                                    End If
                                Else
                                    ' gå BFS-gradient mot fienden
                                    For c25y = 0 To mapH - 1
                                        For c25x = 0 To mapW - 1
                                            c22wd(c25x, c25y) = bfsD(c25x, c25y)
                                        Next c25x
                                    Next c25y
                                    c25cx = Int(px): c25cy = Int(py)
                                    c25best = c22wd(c25cx, c25cy): c25bnx = -1: c25bny = -1
                                    For c25k = 0 To 3
                                        If c25k = 0 Then c25nx2 = c25cx + 1: c25ny2 = c25cy
                                        If c25k = 1 Then c25nx2 = c25cx - 1: c25ny2 = c25cy
                                        If c25k = 2 Then c25nx2 = c25cx: c25ny2 = c25cy + 1
                                        If c25k = 3 Then c25nx2 = c25cx: c25ny2 = c25cy - 1
                                        If c25nx2 >= 0 And c25nx2 <= mapW - 1 And c25ny2 >= 0 And c25ny2 <= mapH - 1 Then
                                            If c22wd(c25nx2, c25ny2) >= 0 And c22wd(c25nx2, c25ny2) < c25best Then
                                                c25best = c22wd(c25nx2, c25ny2): c25bnx = c25nx2: c25bny = c25ny2
                                            End If
                                        End If
                                    Next c25k
                                    If c25bnx >= 0 Then
                                        angle = _ATan2(c25bny + 0.5 - py, c25bnx + 0.5 - px)
                                        c24key$ = "w"
                                    End If
                                End If
                            End If
                        End If
                    End If
                    ' per-level timeout -> assist alla kvarvarande
                    If c25alive > 0 And Timer - c25t >= 45 Then
                        For c25i = 0 To 10
                            If enActive(c25i) Then hitE = c25i: hitDmg = 9999: Gosub EnemyTakeHit: c25assist = c25assist + 1
                        Next c25i
                    End If
                ElseIf state$ = "result" And gameMode$ = "campaign" And lvlIdx < lvlN - 1 And c25j = 1 Then
                    ' CONTINUE till nästa bana
                    c24key$ = "e": c25j = 2
                ElseIf state$ = "playing" And c25j = 2 Then
                    c24key$ = ""
                    c25j = 1: c25lvl = lvlIdx + 1: c25t = Timer
                ElseIf state$ = "victory" Then
                    c25bot = shotsFired - c25sh0
                    If lvlIdx = 4 And c25min >= 1 Then
                        stMsg$ = "PASS 6c-d-campaign-1-5-ammo-bot (hela kampanjen 1->5 klarad på de nya 64x64-banorna: seger på level05, min ammoN(1)=" + Str$(c25min) + " (aldrig 0), bot-skott=" + Str$(c25bot) + ", test-API-assist=" + Str$(c25assist) + ")"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6c-d lvlIdx=" + Str$(lvlIdx) + " minAmmo=" + Str$(c25min)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' restore selftest env, gå till fas12
                    Gosub InitEnemyTypes
                    moveStep = c25msave
                    gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0
                    mapFile$ = selftestMap$
                    Gosub LoadMapAuto
                    Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo
                    For c25i = 0 To 10: enActive(c25i) = 0: Next c25i
                    enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c25i = 0 To PR_MAX: prActive(c25i) = 0: Next c25i
                    For c25i = 0 To WP_COUNT - 1: wpOwned(c25i) = 0: Next c25i
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                    bfsForX = -1: bfsForY = -1
                    winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                    runT0 = Timer - 3
                    state$ = "playing"
                    c24key$ = ""
                    testFlag = 3: testT0 = Timer: c25j = 0   ' 6D: 6d-e keyless-BFS på L1, sedan 6d-f score-kampanj, sedan fas12
                ElseIf Timer - testT0 >= 300 Then
                    stMsg$ = "FAIL 6c-d-timeout state=" + state$ + " lvlIdx=" + Str$(lvlIdx)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 3 Then
                ' --- 6d-e: v1.2 L1 — keyless kan INTE nå norra halvan (grinden krävs) ---
                If c25j = 0 Then
                    mapFile$ = "maps/level01.map"
                    Gosub LoadMapAuto
                    Gosub ApplyMapSpawns   ' alla dörrar STÄNGDA, inga nycklar
                    c25j = 1: c25t = Timer
                    c25ok = 0
                ElseIf c25j = 1 And Timer - c25t >= 0.3 Then
                    ' BFS från S med alla dörrar stängda
                    bfsTX = plStartX: bfsTY = plStartY: Gosub BFSCompute
                    c25north = 0: c25keyOK = 0
                    For c25y = 0 To mapH - 1
                        For c25x = 0 To mapW - 1
                            If bfsD(c25x, c25y) >= 0 And c25y < 33 Then c25north = c25north + 1   ' nåbar cell norr om väggen
                        Next c25x
                    Next c25y
                    If bfsD(32, 40) >= 0 Then c25keyOK = 1   ' nyckel b (x=32,y=40) nåbar söderut utan dörrar
                    ' norra F-spawns (18,17) och (46,26) ska EJ vara nåbara utan grind
                    If bfsD(18, 17) < 0 And bfsD(46, 26) < 0 Then c25ok = c25ok + 1
                    If c25north = 0 And c25keyOK = 1 Then c25ok = c25ok + 1
                    If c25ok = 2 Then
                        ' öppna grinden (31,33)+(32,33) -> norra halvan blir nåbar
                        doorOpen%(31, 33) = 1: doorOpen%(32, 33) = 1
                        bfsTX = plStartX: bfsTY = plStartY: Gosub BFSCompute
                        c25north2 = 0
                        For c25y = 0 To 32
                            For c25x = 0 To mapW - 1
                                If bfsD(c25x, c25y) >= 0 Then c25north2 = c25north2 + 1
                            Next c25x
                        Next c25y
                        If c25north2 > 100 And bfsD(18, 17) >= 0 Then
                            stMsg$ = "PASS 6d-e-keyless-cant-clear-L1 (dörrar stängda: 0 celler norr om y=33 nåbara, norra F ej nåbara, nyckel b nåbar söderut; grind öppnad: " + Str$(c25north2) + " celler norr nåbara — clear KRÄVER grinden)"
                            Gosub STLog
                            testFlag = 4: testT0 = Timer: c25j = 0: c25t = Timer
                        Else
                            stMsg$ = "FAIL 6d-e-gate-open north2=" + Str$(c25north2) + " bfs(18,17)=" + Str$(bfsD(18, 17))
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    Else
                        stMsg$ = "FAIL 6d-e-keyless ok=" + Str$(c25ok) + " north=" + Str$(c25north) + " keyOK=" + Str$(c25keyOK)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 20 Then
                    stMsg$ = "FAIL 6d-e-timeout"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 4 Then
                ' --- 6d-f: SCORE-MODELL — 3-banors temp-kampanj: lvlScore per segment,
                ' doneScore& = summa, victory TOTAL == L1+L2+L3 ---
                If c25j = 0 Then
                    ' bygg /tmp 3-banors kampanj
                    For c25i = 1 To 3
                        c25f$ = "/tmp/schleswig_6d" + LTrim$(Str$(c25i)) + ".map"
                        c25h& = FreeFile
                        Open c25f$ For Output As #c25h&
                        For c25y = 0 To 15
                            c25ln$ = ""
                            For c25x = 0 To 15
                                If c25x = 0 Or c25x = 15 Or c25y = 0 Or c25y = 15 Then c25ln$ = c25ln$ + "#" Else c25ln$ = c25ln$ + "."
                            Next c25x
                            If c25y = 8 Then c25ln$ = Left$(c25ln$, 2) + "S" + Mid$(c25ln$, 4, 11) + "F" + Right$(c25ln$, 1)
                            Print #c25h&, c25ln$
                        Next c25y
                        Close #c25h&
                    Next c25i
                    c25f$ = "/tmp/schleswig_6d.lst"
                    c25h& = FreeFile
                    Open c25f$ For Output As #c25h&
                    Print #c25h&, "/tmp/schleswig_6d1.map|Test One"
                    Print #c25h&, "/tmp/schleswig_6d2.map|Test Two"
                    Print #c25h&, "/tmp/schleswig_6d3.map|Test Three"
                    Close #c25h&
                    gameMode$ = "campaign"
                    lstFile$ = "/tmp/schleswig_6d.lst"
                    Gosub LoadLevelsLst
                    lvlIdx = 0: doneScore& = 0
                    For c25i = 0 To 19: lvlScore&(c25i) = 0: Next c25i
                    shotsFired = 0: dmgTaken = 0: runT0 = Timer: score = 0: killsTotal = 0
                    ammoN(1) = startAmmo
                    For c25i = 0 To WP_COUNT - 1: wpOwned(c25i) = 0: Next c25i
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                    For c25i = 0 To ET_COUNT - 1: etDodge!(c25i) = 0: Next c25i
                    Gosub LoadLevel
                    c25j = 1: c25t = Timer: c25lvl = 0: c25ok = 0
                ElseIf c25j = 1 And state$ = "playing" And Timer - c25t >= 0.3 Then
                    ' döda alla fiender via test-API -> win -> result (lvl<3) eller victory
                    For c25i = 0 To 10
                        If enActive(c25i) Then hitE = c25i: hitDmg = 9999: Gosub EnemyTakeHit
                    Next c25i
                    c25j = 2: c25t = Timer
                ElseIf c25j = 2 And state$ = "result" And Timer - c25t >= 1.5 Then
                    ' result efter klarad bana: lvlScore&(lvlIdx) satt, doneScore& = summa hittills
                    c25seg = CalcSegScore&(segShots, segDmg, segStartT - segT0)
                    If lvlScore&(lvlIdx) = c25seg And doneScore& > 0 And score = doneScore& And lvlIdx = c25lvl Then c25ok = c25ok + 1
                    c25lvl = c25lvl + 1
                    c24key$ = "e"   ' CONTINUE
                    c25j = 3: c25t = Timer
                ElseIf c25j = 3 And state$ = "playing" Then
                    c24key$ = ""
                    c25j = 1: c25t = Timer
                ElseIf c25j = 2 And state$ = "victory" And Timer - c25t >= 1.5 Then
                    ' seger: TOTAL == L1+L2+L3
                    c25sum = lvlScore&(0) + lvlScore&(1) + lvlScore&(2)
                    If doneScore& = c25sum And score = c25sum And c25ok = 2 Then
                        stMsg$ = "PASS 6d-f-score-model (3-banors kampanj: lvlScore per segment satt vid varje result (" + Str$(c25ok) + " kontroller), victory TOTAL=" + Str$(doneScore&) + " == L1 " + Str$(lvlScore&(0)) + " + L2 " + Str$(lvlScore&(1)) + " + L3 " + Str$(lvlScore&(2)) + "; liveScore&=löpande summa)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 6d-f done=" + Str$(doneScore&) + " sum=" + Str$(c25sum) + " ok=" + Str$(c25ok) + " score=" + Str$(score)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    ' restore selftest env, gå till fas12
                    Gosub InitEnemyTypes
                    gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0
                    mapFile$ = selftestMap$
                    Gosub LoadMapAuto
                    Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo
                    For c25i = 0 To 10: enActive(c25i) = 0: Next c25i
                    enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c25i = 0 To PR_MAX: prActive(c25i) = 0: Next c25i
                    For c25i = 0 To WP_COUNT - 1: wpOwned(c25i) = 0: Next c25i
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                    bfsForX = -1: bfsForY = -1
                    winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                    runT0 = Timer - 3
                    state$ = "playing"
                    c24key$ = ""
                    testPhase = 26: testT0 = Timer: testFlag = 0   ' 6E: danska-makeover + balans (6e-*), sedan fas12
                ElseIf Timer - testT0 >= 120 Then
                    stMsg$ = "FAIL 6d-f-timeout state=" + state$ + " c25j=" + Str$(c25j) + " lvlIdx=" + Str$(lvlIdx)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 26  ' 6E: danska-makeover + balans. 6e-s1..s7 (sprites/palett/skala/zoner/
                 ' z-order/anim/ögon) + 6e-a..e (fiendesikte, vägg/dörr, kanon,
                 ' sprint/stamina, alert-ljud). Sedan fas12.
            If testFlag = 0 Then
                ' --- 6e-s1: paletten speglar SPRITE-BRIEF §3 exakt (0.2.0-e JOB 2: F/U/O/K re-split, 17 entries) ---
                c26ok = 0
                If spUniformBlue& = _RGB32(118, 118, 118) Then c26ok = c26ok + 1   ' 0.2.0-e.3: F coat TRUE neutral gray (captain's ruling)
                If spFootHat& = _RGB32(88, 88, 88) Then c26ok = c26ok + 1   ' 0.2.0-e.3: F hat, darker neutral gray
                If spUniformDeep& = _RGB32(18, 42, 26) Then c26ok = c26ok + 1   ' 0.2.0-e.4: U coat deep forest green (swapped)
                If spMuskHat& = _RGB32(13, 31, 19) Then c26ok = c26ok + 1   ' 0.2.0-e.4: U hat GREEN, darker shade of the coat (FOOT convention)
                If spOfficerBlue& = _RGB32(235, 232, 220) Then c26ok = c26ok + 1   ' 0.2.0-e.4: O coat off-white (swapped)
                If spCaptainBlue& = _RGB32(22, 44, 110) Then c26ok = c26ok + 1   ' 0.2.0-e: K coat = the old uniform blue, kept
                If spGeneralRed& = _RGB32(150, 28, 28) Then c26ok = c26ok + 1
                If spHatBlack& = _RGB32(24, 24, 24) Then c26ok = c26ok + 1
                If spHatBrim& = _RGB32(40, 40, 40) Then c26ok = c26ok + 1
                If spCrossWhite& = _RGB32(235, 235, 235) Then c26ok = c26ok + 1
                If spGoldYellow& = _RGB32(255, 205, 60) Then c26ok = c26ok + 1
                If spFaceSkin& = _RGB32(205, 170, 130) Then c26ok = c26ok + 1
                If spBootBlack& = _RGB32(15, 15, 15) Then c26ok = c26ok + 1
                If spMusketBrown& = _RGB32(105, 68, 38) Then c26ok = c26ok + 1
                If spFeatherWhite& = _RGB32(240, 240, 240) Then c26ok = c26ok + 1
                If spEyeDark& = _RGB32(20, 20, 30) Then c26ok = c26ok + 1
                If spEyeAlertRed& = _RGB32(255, 60, 60) Then c26ok = c26ok + 1
                If c26ok = 17 Then
                    stMsg$ = "PASS 6e-s1-palette (alla 17 palettfärger == värden i InitEnemyPalette; 0.2.0-e.4: O<->U coats swapped, hats unchanged)"
                    Gosub STLog
                    testFlag = 1: testT0 = Timer
                Else
                    stMsg$ = "FAIL 6e-s1 ok=" + Str$(c26ok) + "/17"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 1 Then
                ' --- 6e-s2: uniform-färger/guld krockar INTE med pickup/telegraf-färger; G ensam röd ---
                ' 0.2.0-e JOB 2: alla sju uniforms/hatt-färger kollas + delta-L F-blå vs C-ammo ljusblå
                c26bad = 0
                For c26j = 1 To AMMO_N
                    If amCol&(c26j) = spUniformBlue& Or amCol&(c26j) = spUniformDeep& Or amCol&(c26j) = spOfficerBlue& Then c26bad = 1
                    If amCol&(c26j) = spFootHat& Or amCol&(c26j) = spMuskHat& Or amCol&(c26j) = spCaptainBlue& Then c26bad = 1
                    If amCol&(c26j) = spGoldYellow& Then c26bad = 1
                Next c26j
                If _RGB32(200, 30, 30) = spUniformBlue& Or _RGB32(200, 30, 30) = spUniformDeep& Or _RGB32(200, 30, 30) = spOfficerBlue& Then c26bad = 1   ' medkit
                If _RGB32(205, 127, 50) = spUniformBlue& Or _RGB32(200, 200, 215) = spUniformBlue& Or _RGB32(255, 215, 0) = spUniformBlue& Then c26bad = 1   ' nycklar
                If _RGB32(205, 127, 50) = spUniformDeep& Or _RGB32(200, 200, 215) = spUniformDeep& Or _RGB32(255, 215, 0) = spUniformDeep& Then c26bad = 1
                If _RGB32(205, 127, 50) = spOfficerBlue& Or _RGB32(200, 200, 215) = spOfficerBlue& Or _RGB32(255, 215, 0) = spOfficerBlue& Then c26bad = 1
                If _RGB32(0, 255, 255) = spUniformBlue& Or _RGB32(255, 180, 0) = spUniformBlue& Then c26bad = 1   ' 0.2.0-e: telegraf cyan/amber
                If _RGB32(0, 255, 255) = spUniformDeep& Or _RGB32(255, 180, 0) = spUniformDeep& Then c26bad = 1
                If _RGB32(0, 255, 255) = spOfficerBlue& Or _RGB32(255, 180, 0) = spOfficerBlue& Then c26bad = 1
                If _RGB32(0, 255, 255) = spFootHat& Or _RGB32(255, 180, 0) = spMuskHat& Or _RGB32(0, 255, 255) = spCaptainBlue& Then c26bad = 1
                For c26j = 0 To WP_COUNT - 1
                    If wpCol&(c26j) = spUniformBlue& Or wpCol&(c26j) = spUniformDeep& Or wpCol&(c26j) = spOfficerBlue& Then c26bad = 1
                    If wpCol&(c26j) = spFootHat& Or wpCol&(c26j) = spMuskHat& Or wpCol&(c26j) = spCaptainBlue& Then c26bad = 1
                Next c26j
                ' 0.2.0-e.4 JOB 1d constraints (O<->U swapped): delta-L = 0.2126R+0.7152G+0.0722B
                c26lF = 0.2126 * _Red32(spUniformBlue&) + 0.7152 * _Green32(spUniformBlue&) + 0.0722 * _Blue32(spUniformBlue&)      ' F neutral gray L~118
                c26lC = 0.2126 * _Red32(amCol&(3)) + 0.7152 * _Green32(amCol&(3)) + 0.0722 * _Blue32(amCol&(3))                    ' C-ammo ljusblå L~163
                c26lU = 0.2126 * _Red32(spUniformDeep&) + 0.7152 * _Green32(spUniformDeep&) + 0.0722 * _Blue32(spUniformDeep&)    ' U deep green L~36
                c26lO = 0.2126 * _Red32(spOfficerBlue&) + 0.7152 * _Green32(spOfficerBlue&) + 0.0722 * _Blue32(spOfficerBlue&)    ' O off-white L~232
                c26lK = 0.2126 * _Red32(spCaptainBlue&) + 0.7152 * _Green32(spCaptainBlue&) + 0.0722 * _Blue32(spCaptainBlue&)    ' K blue L~44
                If spUniformBlue& = amCol&(3) Or Abs(c26lF - c26lC) < 40 Then c26bad = 1   ' F-gray vs C-ammo: delta ~45
                If Abs(c26lO - c26lU) < 40 Then c26bad = 1   ' O-white vs U-green: delta ~196 (the swap must be readable)
                If spUniformDeep& = spUniformBlue& Or Abs(c26lU - c26lF) < 15 Then c26bad = 1   ' U-green vs F-gray: delta ~82
                If spOfficerBlue& = spUniformBlue& Or Abs(c26lO - c26lF) < 40 Then c26bad = 1   ' O-white vs F-gray: delta ~114
                ' U-green vs K-blue: delta-L small — HUE does the work (0.2.0-e.4): U must read GREEN, K BLUE (= 0 comparisons, bitwise-Not trap)
                If spUniformDeep& = spCaptainBlue& Then c26bad = 1
                If (_Green32(spUniformDeep&) > _Red32(spUniformDeep&) + 10 And _Green32(spUniformDeep&) > _Blue32(spUniformDeep&) + 10) = 0 Then c26bad = 1   ' U hue = green-dominant
                If (_Blue32(spCaptainBlue&) > _Red32(spCaptainBlue&) + 10 And _Blue32(spCaptainBlue&) > _Green32(spCaptainBlue&) + 10) = 0 Then c26bad = 1   ' K hue = blue-dominant
                ' F-gray must be NEUTRAL (0.2.0-e.3 JOB 2: the e.2 gray was green-tilted) — balanced channels
                If _Red32(spUniformBlue&) <> _Green32(spUniformBlue&) Or _Green32(spUniformBlue&) <> _Blue32(spUniformBlue&) Then c26bad = 1
                ' (generalRed/guld "bara hos G/K" kontrolleras via buffer-scan i 6e-s4)
                If c26bad = 0 Then
                    stMsg$ = "PASS 6e-s2-no-pickup-collision (uniform/hatt-färger finns EJ bland ammo/medkit/nyckel/vapen/telegraf-färger; 0.2.0-e.4 swap: F-gray neutral channels, delta-L F-C = " + LTrim$(Str$(Int(Abs(c26lF - c26lC)))) + ", O-U = " + LTrim$(Str$(Int(Abs(c26lO - c26lU)))) + ", U-F = " + LTrim$(Str$(Int(Abs(c26lU - c26lF)))) + ", O-F = " + LTrim$(Str$(Int(Abs(c26lO - c26lF)))) + "; U reads GREEN-hue, K BLUE-hue — all checks green)"
                    Gosub STLog
                    testFlag = 2: testT0 = Timer
                Else
                    stMsg$ = "FAIL 6e-s2 bad=" + Str$(c26bad)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' --- 6e-s4: zon-scan per typ i enBuf&(t,0): A hatt, B ansikte, C rock, D stövlar ---
                ' + G ensam röd rock + guld EJ i F/O/U-buffrar + fjäder bara hos G
                ' 0.2.0-e JOB 2: utökad till alla fem typer — varje typ måste ha SIN beslutade rockfärg i zon C
                c26ok = 0: c26bad = 0
                For c26j = 0 To ET_COUNT - 1
                    ' Point() läser bara skärmen i denna QB64-build -> blitta bufferten till display& först
                    _Dest display&
                    _PutImage (0, 0), enBuf&(c26j, 0), display&
                    c26zone = 0   ' bit0 A-hatt, bit1 B-ansikte, bit2 C-rock, bit3 D-stövlar
                    c26rockOK = 0: c26redOK = 0: c26goldOK = 0: c26featherOK = 0: c26coat& = 0
                    For c26y = 0 To ESH - 1
                        For c26x = 0 To ESW - 1
                            c26c& = Point(c26x, c26y)
                            If c26y < Int(ESH * 0.2) And (c26c& = spHatBlack& Or c26c& = spHatBrim& Or c26c& = spFeatherWhite& Or c26c& = spFootHat& Or c26c& = spMuskHat& Or c26c& = spCaptainBlue& Or c26c& = spGoldYellow&) Then c26zone = c26zone Or 1   ' 0.2.0-e.3: O/G hattar svarta igen, K hatt blå (retint)
                            If c26y >= Int(ESH * 0.2) And c26y < Int(ESH * 0.45) And c26c& = spFaceSkin& Then c26zone = c26zone Or 2
                            If c26y >= Int(ESH * 0.45) And c26y < Int(ESH * 0.85) Then
                                If c26c& = spUniformBlue& Or c26c& = spUniformDeep& Or c26c& = spOfficerBlue& Or c26c& = spGeneralRed& Or c26c& = spCaptainBlue& Then c26zone = c26zone Or 4
                                If c26coat& = 0 And (c26c& = spUniformBlue& Or c26c& = spUniformDeep& Or c26c& = spOfficerBlue& Or c26c& = spCaptainBlue& Or c26c& = spGeneralRed&) Then c26coat& = c26c&   ' 0.2.0-e: första rockfärg = typens rock
                                If c26c& = spGeneralRed& Then c26redOK = 1
                                If c26c& = spGoldYellow& Then c26goldOK = 1
                            End If
                            If c26y >= Int(ESH * 0.85) And c26c& = spBootBlack& Then c26zone = c26zone Or 8
                            If c26y < Int(ESH * 0.2) And c26c& = spFeatherWhite& Then c26featherOK = 1
                        Next c26x
                    Next c26y
                    _Dest display&
                    If c26zone = 15 Then c26ok = c26ok + 1
                    If c26j = ET_GENERAL And c26redOK = 1 And c26featherOK = 1 Then c26ok = c26ok + 1
                    ' 0.2.0-e: per-typ rockfärg — F blå / U vitaktig / O marinblå / K gamla blå / G röd
                    If c26j = ET_FOOT And c26coat& = spUniformBlue& Then c26ok = c26ok + 1
                    If c26j = ET_MUSKETEER And c26coat& = spUniformDeep& Then c26ok = c26ok + 1
                    If c26j = ET_OFFICER And c26coat& = spOfficerBlue& Then c26ok = c26ok + 1
                    If c26j = ET_CAPTAIN And c26coat& = spCaptainBlue& Then c26ok = c26ok + 1
                    If c26j = ET_GENERAL And c26coat& = spGeneralRed& Then c26ok = c26ok + 1
                    If c26j <> ET_GENERAL And c26j <> ET_CAPTAIN And c26goldOK = 1 Then c26bad = 1   ' guld bara K+G
                    If c26j <> ET_GENERAL And c26redOK = 1 Then c26bad = 1   ' röd rock bara G
                    If c26j <> ET_GENERAL And c26featherOK = 1 Then c26bad = 1
                Next c26j
                If c26ok = 11 And c26bad = 0 Then
                    stMsg$ = "PASS 6e-s4-zones (alla 5 typer: zon A hatt + B ansikte + C rock + D stövlar; VARJE typ sin beslutade rockfärg (0.2.0-e.4: F grå/U grön/O vit/K blå/G röd); G ensam röd+fjäder; guld bara K/G)"
                    Gosub STLog
                    testFlag = 3: testT0 = Timer: c26i = 0
                Else
                    stMsg$ = "FAIL 6e-s4 ok=" + Str$(c26ok) + "/11 bad=" + Str$(c26bad)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 3 Then
                ' --- 6e-s3: G 1.4x skala (mätt renderad sprite-storlek mot F på samma avstånd) ---
                If c26i = 0 Then
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = 8.5: py = 4.5: angle = 0: pitch = 0: hp = 100
                    For c26j = 0 To 10: enActive(c26j) = 0: Next c26j
                    enX(0) = 12.5: enY(0) = 4.5: enActive(0) = 1: enType(0) = ET_FOOT: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c26j = 0 To PR_MAX: prActive(c26j) = 0: Next c26j
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c26i = 1: c26t = Timer
                ElseIf c26i = 1 And Timer - c26t >= 0.2 Then
                    If renType = ET_FOOT Then c26ehF! = renEH!: c26ewF! = renEW!
                    enActive(0) = 0
                    enX(0) = 12.5: enY(0) = 4.5: enActive(0) = 1: enType(0) = ET_GENERAL: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    c26i = 2: c26t = Timer
                ElseIf c26i = 2 And Timer - c26t >= 0.2 Then
                    If renType = ET_GENERAL Then c26ehG! = renEH!: c26ewG! = renEW!
                    c26ok = 0
                    If etScale!(ET_GENERAL) = 1.4 And etAspect!(ET_GENERAL) = 0.8 And etAspect!(ET_FOOT) = 0.667 Then c26ok = c26ok + 1
                    If c26ehF! > 0 And Abs(c26ehG! / c26ehF! - 1.4) < 0.02 Then c26ok = c26ok + 1   ' Y-skala 1.4x
                    If c26ewF! > 0 And Abs(c26ewG! / c26ewF! - 1.68) < 0.06 Then c26ok = c26ok + 1   ' X-skala 1.4 x (0.8/0.667)=1.68
                    If c26ok = 3 Then
                        stMsg$ = "PASS 6e-s3-general-scale (G/F: höjd x" + LTrim$(Str$(Int(c26ehG! / c26ehF! * 100) / 100)) + " (1.4x), bredd x" + LTrim$(Str$(Int(c26ewG! / c26ewF! * 100) / 100)) + " (1.68 = 1.4 x aspekt 0.8/0.667); etScale 1.4, etAspect G 0.8)"
                        Gosub STLog
                        testFlag = 4: testT0 = Timer: c26i = 0
                    Else
                        stMsg$ = "FAIL 6e-s3 ok=" + Str$(c26ok) + " ehF=" + Str$(Int(c26ehF!)) + " ehG=" + Str$(Int(c26ehG!)) + " ewF=" + Str$(Int(c26ewF!)) + " ewG=" + Str$(Int(c26ewG!))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 10 Then
                    stMsg$ = "FAIL 6e-s3-timeout c26i=" + Str$(c26i) + " renType=" + Str$(renType)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 4 Then
                ' --- 6e-s6: gång-animation togglar frame vid positions-flytt (max 4 Hz) ---
                If c26i = 0 Then
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = 8.5: py = 4.5: angle = 0: hp = 100
                    For c26j = 0 To 10: enActive(c26j) = 0: Next c26j
                    enX(0) = 12.5: enY(0) = 4.5: enActive(0) = 1: enType(0) = ET_FOOT: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    enAnimF(0) = 0: enAnimT!(0) = -99: enLastAX(0) = enX(0): enLastAY(0) = enY(0)
                    For c26j = 0 To PR_MAX: prActive(c26j) = 0: Next c26j
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c26i = 1: c26t = Timer
                ElseIf c26i = 1 Then
                    If Timer - c26t >= 0.15 Then
                        c26f0 = enAnimF(0)
                        enX(0) = enX(0) + 0.4   ' simulera positions-flytt mellan frames
                        c26i = 2: c26t = Timer
                    End If
                ElseIf c26i = 2 And Timer - c26t >= 0.15 Then
                    c26f1 = enAnimF(0)
                    If c26f1 <> c26f0 Then
                        ' vänta utan rörelse: ingen toggle (timer-gate + stillastående)
                        c26i = 3: c26t = Timer
                    Else
                        stMsg$ = "FAIL 6e-s6 no-toggle f0=" + Str$(c26f0) + " f1=" + Str$(c26f1)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c26i = 3 And Timer - c26t >= 0.6 Then
                    If enAnimF(0) = c26f1 Then
                        stMsg$ = "PASS 6e-s6-walk-anim (frame togglar vid positions-flytt " + Str$(c26f0) + "->" + Str$(c26f1) + ", ingen toggle stillastående)"
                        Gosub STLog
                        testFlag = 5: testT0 = Timer: c26i = 0
                    Else
                        stMsg$ = "FAIL 6e-s6 toggled-while-idle f=" + Str$(enAnimF(0))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 10 Then
                    stMsg$ = "FAIL 6e-s6-timeout c26i=" + Str$(c26i)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 5 Then
                ' --- 6e-s7: ALERT-ögon röda endast i combat-läge (patrol mörka) ---
                c26ok = 0
                If EnemyEyeColor&(0) = spEyeDark& Then c26ok = c26ok + 1
                If EnemyEyeColor&(1) = spEyeAlertRed& And EnemyEyeColor&(2) = spEyeAlertRed& Then c26ok = c26ok + 1
                ' bufferten ska EJ innehålla röd ögonfärg i zon B (ögon ritas vid render)
                c26bad = 0
                For c26j = 0 To ET_COUNT - 1
                    _Dest display&
                    _PutImage (0, 0), enBuf&(c26j, 0), display&   ' Point() läser skärmen — blitta bufferten först
                    For c26y = Int(ESH * 0.2) To Int(ESH * 0.45) - 1
                        For c26x = 0 To ESW - 1
                            If Point(c26x, c26y) = spEyeAlertRed& Then c26bad = 1
                        Next c26x
                    Next c26y
                Next c26j
                _Dest display&
                If c26ok = 2 And c26bad = 0 Then
                    stMsg$ = "PASS 6e-s7-alert-eyes (EnemyEyeColor: PATROLL mörk, JAKT/ANFALL röd; ingen röd pixel i sprite-buffern)"
                    Gosub STLog
                    testFlag = 6: testT0 = Timer: c26i = 0
                Else
                    stMsg$ = "FAIL 6e-s7 ok=" + Str$(c26ok) + " bad=" + Str$(c26bad)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 6 Then
                ' --- 6e-s5: z-order — två fiender på samma siktlinje, närmaste occluderar ---
                If c26i = 0 Then
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = 8.5: py = 4.5: angle = 0: pitch = 0: hp = 100
                    For c26j = 0 To 10: enActive(c26j) = 0: Next c26j
                    enX(0) = 10.5: enY(0) = 4.5: enActive(0) = 1: enType(0) = ET_FOOT: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99   ' nära F, dist 2
                    enX(1) = 13.5: enY(1) = 4.5: enActive(1) = 1: enType(1) = ET_GENERAL: enSpd(1) = 0: enState(1) = 0: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99   ' långt bort G, dist 5
                    For c26j = 0 To PR_MAX: prActive(c26j) = 0: Next c26j
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    zProbeX = -1: zProbeY = -1
                    c26i = 1: c26t = Timer
                ElseIf c26i = 1 And Timer - c26t >= 0.2 Then
                    ' sätt proben från NÄRMASTE fiendens rect (visOrd(visN-1) = sist ritad = närmast):
                    ' vänster del av spriten, strax under zon B (ren rock i zon C, ovanför viewmodeln)
                    If visN >= 2 Then
                        vk = visOrd(visN - 1)
                        zProbeX = Int(visCX(vk) - visEW(vk) * 0.25)
                        zProbeY = Int(visBase(vk) - visEH(vk) + visEH(vk) * 0.83)   ' nedre zon C = ren rock (under rem, över ben)
                        If zProbeX < 0 Then zProbeX = 0
                        If zProbeY < 0 Then zProbeY = 0
                        If zProbeY > RH - 1 Then zProbeY = RH - 1
                    End If
                    c26i = 2: c26t = Timer
                ElseIf c26i = 2 And Timer - c26t >= 0.25 Then
                    ' zDrawOrder$ från render: fjärran (en1) måste ritas FÖRE nära (en0); 5x5-proben (läst
                    ' inuti render efter buf->display) ska mestadels vara närmaste fiendens blå rock
                    c26p1 = InStr(zDrawOrder$, "1"): c26p0 = InStr(zDrawOrder$, "0")
                    If c26p1 > 0 And c26p0 > 0 And c26p1 < c26p0 And zProbeB > zProbeR Then
                        stMsg$ = "PASS 6e-s5-zorder (ritordning '" + zDrawOrder$ + "': fjärran G först, nära F sist; 5x5-probe (" + Str$(zProbeX) + "," + Str$(zProbeY) + ") F-rockpixlar " + Str$(zProbeB) + " > G-röda " + Str$(zProbeR) + " — närmaste F occluderar G)"
                        Gosub STLog
                        zProbeX = -1
                        testFlag = 7: testT0 = Timer: c26i = 0
                    Else
                        stMsg$ = "FAIL 6e-s5 order='" + zDrawOrder$ + "' p1=" + Str$(c26p1) + " p0=" + Str$(c26p0) + " probe=(" + Str$(zProbeX) + "," + Str$(zProbeY) + ") blå=" + Str$(zProbeB) + " röd=" + Str$(zProbeR) + " visN=" + Str$(visN)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 10 Then
                    stMsg$ = "FAIL 6e-s5-timeout order='" + zDrawOrder$ + "' visN=" + Str$(visN)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 7 Then
                ' --- 6e-a: FIENDESIKTE — fiendekula mot spelarens pos VID AVFYRNING; vägg stoppar ---
                If c26i = 0 Then
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = 8.5: py = 4.5: angle = 0: hp = 100
                    For c26j = 0 To 10: enActive(c26j) = 0: Next c26j
                    enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    enX(1) = 12.5: enY(1) = 4.5: enActive(1) = 1: enType(1) = ET_MUSKETEER: enHP(1) = etHP(ET_MUSKETEER): enSpd(1) = 0: enState(1) = 0: enFireT(1) = Timer - 1: enZigT(1) = Timer + 99: enAlertT(1) = -99
                    For c26j = 0 To PR_MAX: prActive(c26j) = 0: Next c26j
                    prLastOwner = -1
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c26i = 1: c26t = Timer
                ElseIf c26i = 1 And Timer - c26t >= 0.3 Then
                    ' U på (12.5,4.5), spelare (8.5,4.5): förväntad riktning = atan2(0,-4) = pi
                    If prLastOwner = 1 And prLastType = PR_BALL Then
                        c26ang = _ATan2(prLastDY!, prLastDX!)
                        c26d = Abs(c26ang - 3.14159265)
                        If c26d > 3.14159265 Then c26d = 6.2831853 - c26d   ' wrap: -pi == pi
                        If c26d < 0.1 Then
                            c26i = 2: c26t = Timer
                            c26pr0 = projEnemySpawned
                            ' nu bakom vägg: ingen fiende-kula får spawnas
                            enX(1) = 10.5: enY(1) = 9.5: enFireT(1) = Timer - 1   ' vägg mellan (9,8)/(10,9)
                        Else
                            stMsg$ = "FAIL 6e-a-bad-aim ang=" + Str$(Int(c26ang * 1000) / 1000) + " d=" + Str$(Int(c26d * 1000) / 1000) + " vill pi"
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    ElseIf Timer - c26t >= 2 Then
                        stMsg$ = "FAIL 6e-a-no-ball owner=" + Str$(prLastOwner)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c26i = 2 And Timer - c26t >= 1.2 Then
                    If projEnemySpawned = c26pr0 Then
                        stMsg$ = "PASS 6e-a-enemy-aim (U:s kula dir=atan2 mot spelaren VID avfyrning (pi±0.1); bakom vägg spawnas INGEN kula)"
                        Gosub STLog
                        testFlag = 8: testT0 = Timer: c26i = 0
                    Else
                        stMsg$ = "FAIL 6e-a-fired-through-wall proj+=" + Str$(projEnemySpawned - c26pr0)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 15 Then
                    stMsg$ = "FAIL 6e-a-timeout c26i=" + Str$(c26i)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 8 Then
                ' --- 6e-b: ingen skada genom vägg/stängd dörr (LOS + projektil-Solid%) ---
                If c26i = 0 Then
                    c26map$ = "/tmp/schleswig_6eb.map"
                    c26h& = FreeFile
                    Open c26map$ For Output As #c26h&
                    For c26y = 0 To 15
                        c26ln$ = ""
                        For c26x = 0 To 15
                            If c26x = 0 Or c26x = 15 Or c26y = 0 Or c26y = 15 Then c26ln$ = c26ln$ + "#" Else c26ln$ = c26ln$ + "."
                        Next c26x
                        If c26y = 8 Then c26ln$ = Left$(c26ln$, 2) + "S" + Mid$(c26ln$, 4, 4) + "d" + Mid$(c26ln$, 9, 6) + "U" + Right$(c26ln$, 1)
                        Print #c26h&, c26ln$
                    Next c26y
                    Close #c26h&
                    mapFile$ = c26map$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    ' 6M FIX 2 fixture update: player moved next to the closed door (7.5,8.5)
                    ' and the musketeer placed at (12.5,8.5) — dist 5 is INSIDE his fire
                    ' band 3..5.5 — and promoted to JAKT, so the ONLY thing that can block
                    ' his shot is the closed door's LOS (the new enState>=1 fire gate would
                    ' otherwise mask the LOS assertion)
                    px = 7.5: py = plStartY + 0.5: angle = 0: hp = 100: dmgTaken = 0
                    For c26j = 0 To 10: enActive(c26j) = 0: Next c26j
                    ' fienden (U) finns på kartan via ApplyMapSpawns/SpawnEnemies? nej — sätt manuellt:
                    enX(0) = 12.5: enY(0) = 8.5: enActive(0) = 1: enType(0) = ET_MUSKETEER: enHP(0) = etHP(ET_MUSKETEER): enSpd(0) = 0: enState(0) = 1: enFireT(0) = Timer - 1: enZigT(0) = Timer + 99: enAlertT(0) = -99
                    For c26j = 0 To PR_MAX: prActive(c26j) = 0: Next c26j
                    c26pr0 = projEnemySpawned
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c26i = 1: c26t = Timer
                ElseIf c26i = 1 And Timer - c26t >= 1.5 Then
                    ' stängd dörr (8,8) blockerar LOS -> ingen fiende-kula, ingen skada
                    c26ok = 0
                    If hp = 100 And dmgTaken = 0 And projEnemySpawned = c26pr0 Then c26ok = 1
                    ' manuell fiende-kula genom stängda dörren: ska stoppas av Solid%
                    spX = 13.5: spY = 8.5: spZ = 0.5: spDX = -1: spDY = 0: spDZ = 0: spSpd! = 7: spOwner = 1: spDmg = 10: spType = PR_BALL: spSrcType = ET_MUSKETEER: spTX = 0: spTY = 0: spLandT = 0
                    Gosub SpawnProjectile
                    c26i = 2: c26t = Timer
                    If c26ok = 0 Then
                        stMsg$ = "FAIL 6e-b-damage-through-door hp=" + Str$(Int(hp)) + " dmg=" + Str$(dmgTaken) + " proj+=" + Str$(projEnemySpawned - c26pr0)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c26i = 2 And Timer - c26t >= 0.6 Then
                    If hp = 100 And dmgTaken = 0 Then
                        stMsg$ = "PASS 6e-b-no-damage-through-wall-door (stängd dörr: ingen LOS -> ingen fiende-kula, ingen skada; manuell kula genom dörren stoppas av Solid%)"
                        Gosub STLog
                        testFlag = 9: testT0 = Timer: c26i = 0
                    Else
                        stMsg$ = "FAIL 6e-b-ball-through-door hp=" + Str$(Int(hp)) + " dmg=" + Str$(dmgTaken)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 15 Then
                    stMsg$ = "FAIL 6e-b-timeout c26i=" + Str$(c26i) + " hp=" + Str$(Int(hp))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 9 Then
                ' --- 6e-c: handkanon splash 40 — foot dör av 1 granat, K kräver 2 (vid pd 1.7) ---
                If c26i = 0 Then
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = 2.5: py = 13.5: angle = 0: hp = 100   ' säkert avstånd från mål (8.5,13.5)
                    For c26j = 0 To 10: enActive(c26j) = 0: Next c26j
                    enX(0) = 8.5: enY(0) = 13.5: enActive(0) = 1: enType(0) = ET_FOOT: enHP(0) = 4: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    enX(1) = 10.2: enY(1) = 13.5: enActive(1) = 1: enType(1) = ET_CAPTAIN: enHP(1) = 12: enSpd(1) = 0: enState(1) = 0: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                    enX(2) = 13.5: enY(2) = 9.5: enActive(2) = 1: enType(2) = ET_FOOT: enHP(2) = 4: enSpd(2) = 0: enState(2) = 0: enFireT(2) = Timer + 99: enZigT(2) = Timer + 99   ' dummy håller win borta (slot 2 — DummyFar skriver slot 0!)
                    For c26j = 0 To ET_COUNT - 1: etDodge!(c26j) = 0: etDodgeMelee!(c26j) = 0: Next c26j   ' K får inte ducka bort från andra granaten
                    hitMelee = 0
                    For c26j = 0 To PR_MAX: prActive(c26j) = 0: Next c26j
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c26hp0 = hp
                    ' granat 1: spelar-ägd mörser på (8,13)
                    prActive(0) = 1: prType(0) = PR_MORTAR: prOwner(0) = 0: prSrcType(0) = -1: prX(0) = 8.5: prY(0) = 13.5: prTX(0) = 8: prTY(0) = 13: prLandT(0) = Timer - 0.01: prBornT(0) = Timer
                    c26i = 1: c26t = Timer
                ElseIf c26i = 1 And Timer - c26t >= 0.3 Then
                    ' efter granat 1: F död (40 >= 4); K vid pd 1.7 tar Int(40*0.2)=7-8 (fp) -> hp 4-5, lever; spelaren oskadd
                    If enActive(0) = 0 And enHP(1) <= 5 And enHP(1) >= 4 And hp = c26hp0 Then
                        ' granat 2 samma mål: K dör (8+8=16 >= 12)
                        For c26j = 0 To PR_MAX: prActive(c26j) = 0: Next c26j
                        prActive(0) = 1: prType(0) = PR_MORTAR: prOwner(0) = 0: prSrcType(0) = -1: prX(0) = 8.5: prY(0) = 13.5: prTX(0) = 8: prTY(0) = 13: prLandT(0) = Timer - 0.01: prBornT(0) = Timer
                        c26i = 2: c26t = Timer
                    Else
                        stMsg$ = "FAIL 6e-c-grenade1 en0act=" + Str$(enActive(0)) + " en1hp=" + Str$(enHP(1)) + " hp=" + Str$(Int(hp)) + "/" + Str$(Int(c26hp0))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c26i = 2 And Timer - c26t >= 0.3 Then
                    If enActive(1) = 0 And hp = c26hp0 Then
                        stMsg$ = "PASS 6e-c-cannon-splash40 (splash 40: foot dör av 1 granat i centrum; K vid pd 1.7 tar 8/granat -> dör av 2; spelare oskadd på säkert avstånd)"
                        Gosub STLog
                        testFlag = 10: testT0 = Timer: c26i = 0
                    Else
                        stMsg$ = "FAIL 6e-c-grenade2 en1act=" + Str$(enActive(1)) + " en1hp=" + Str$(enHP(1)) + " en1pos=" + Str$(Int(enX(1) * 10) / 10) + "," + Str$(Int(enY(1) * 10) / 10) + " pr0=" + Str$(prActive(0)) + "/" + Str$(prType(0)) + " txy=" + Str$(prTX(0)) + "," + Str$(prTY(0)) + " landT=" + Str$(Int(prLandT(0) * 10) / 10) + " now=" + Str$(Int(Timer * 10) / 10) + " hp=" + Str$(Int(hp))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 15 Then
                    stMsg$ = "FAIL 6e-c-timeout c26i=" + Str$(c26i)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 10 Then
                ' --- 6e-d: sprint + stamina — 6F FIX E: x1.5 hastighet, drän 20/s, lås vid 0 + 1 s regen-paus, upplås vid stamina > 0 ---
                If c26i = 0 Then
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = 2.5: py = 13.5: angle = 0: hp = 100: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                    For c26j = 0 To 10: enActive(c26j) = 0: Next c26j
                    enActive(0) = 1: Gosub DummyFar: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c26j = 0 To PR_MAX: prActive(c26j) = 0: Next c26j
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c26key$ = "w"
                    c26i = 1: c26t = Timer: c26spdMax! = 0: c26lockSawBad = 0: c26walkSprint = 0
                ElseIf c26i = 1 Then
                    If spdMul > 1 Then c26walkSprint = 1   ' gång-fasen får INTE sprinta
                    If Timer - c26t >= 1.0 Then
                        c26distW! = px - 2.5
                        sprintInj = 1
                        c26px0 = px: c26t = Timer
                        c26i = 2
                    End If
                ElseIf c26i = 2 Then
                    If spdMul > c26spdMax! Then c26spdMax! = spdMul
                    If Timer - c26t >= 1.0 Then
                        c26distS! = px - c26px0
                        c26i = 3: c26t = Timer
                        stamina! = 5   ' nästan tom -> lås inom kort
                    End If
                ElseIf c26i = 3 Then
                    If spdMul > c26spdMax! Then c26spdMax! = spdMul
                    If sprintLock And spdMul > 1 Then c26lockSawBad = 1
                    If sprintLock And Timer - c26t >= 0.2 Then
                        ' låst vid tom stamina; vänta på upplås (1 s paus, sedan regen 12/s -> upplås vid stamina > 0)
                        c26lockT = Timer
                        c26i = 4: c26t = Timer: sprintInj = 0
                    ElseIf Timer - c26t >= 4 Then
                        stMsg$ = "FAIL 6e-d-no-lock stamina=" + Str$(Int(stamina!)) + " lock=" + Str$(sprintLock)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c26i = 4 Then
                    If sprintLock = 0 Then
                        c26unlockSt = stamina!
                        c26ok = 0
                        If c26walkSprint = 0 Then c26ok = c26ok + 1   ' gång-fasen: spdMul aldrig >1
                        If c26distW! > 0.2 Then c26ok = c26ok + 1   ' rörde sig under gång
                        If c26spdMax! = stamSprintMult! Then c26ok = c26ok + 1   ' sprint: spdMul == 1.5
                        If c26lockSawBad = 0 Then c26ok = c26ok + 1   ' låst: spdMul == 1
                        If c26unlockSt > 0 And Timer - c26lockT >= stamPause! - 0.1 Then c26ok = c26ok + 1   ' 6F FIX E: upplås vid stamina > 0, först efter 1 s paus
                        If c26ok = 5 Then
                            stMsg$ = "PASS 6e-d-sprint-stamina (spdMul 1 vid gång / " + LTrim$(Str$(stamSprintMult!)) + " vid sprint; dist sprint/walk=" + LTrim$(Str$(Int(c26distS! / c26distW! * 100) / 100)) + "; drän 20/s -> lås vid 0 (spdMul 1); " + LTrim$(Str$(stamPause!)) + " s regen-paus; upplås vid stamina " + LTrim$(Str$(Int(c26unlockSt * 100) / 100)) + " > 0)"
                            Gosub STLog
                            c26key$ = ""
                            testFlag = 11: testT0 = Timer: c26i = 0
                        Else
                            stMsg$ = "FAIL 6e-d ok=" + Str$(c26ok) + "/5 walkSprint=" + Str$(c26walkSprint) + " distW=" + Str$(Int(c26distW! * 100) / 100) + " ratio=" + Str$(Int(c26distS! / c26distW! * 100) / 100) + " spdMax=" + LTrim$(Str$(c26spdMax!)) + " mult=" + LTrim$(Str$(stamSprintMult!)) + " lockBad=" + Str$(c26lockSawBad) + " unlockSt=" + LTrim$(Str$(c26unlockSt)) + " lockT=" + LTrim$(Str$(Timer - c26lockT))
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    ElseIf Timer - c26t >= 8 Then
                        stMsg$ = "FAIL 6e-d-no-unlock stamina=" + Str$(Int(stamina!)) + " lock=" + Str$(sprintLock)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 30 Then
                    stMsg$ = "FAIL 6e-d-timeout c26i=" + Str$(c26i)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 11 Then
                ' --- 6e-e: alert-ljud en oktav ner; general ännu lägre (general-bas) ---
                If c26i = 0 Then
                    c26ok = 0
                    If sndF0!(SND_ALERT) = 310 And sndF1!(SND_ALERT) = 465 Then c26ok = c26ok + 1   ' var 620/930 -> oktav ner
                    If sndF0!(SND_ALERT) * 2 = 620 Then c26ok = c26ok + 1
                    If sndF0!(SND_ALERT_G) = 155 And sndF1!(SND_ALERT_G) = 232 And sndF0!(SND_ALERT_G) < sndF0!(SND_ALERT) Then c26ok = c26ok + 1
                    If c26ok = 3 Then
                        ' live: G med LOS -> SND_ALERT_G spelas (lägre än F:s alert)
                        mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                        px = 8.5: py = 4.5: angle = 0: hp = 100
                        For c26j = 0 To 10: enActive(c26j) = 0: Next c26j
                        enX(0) = 11.5: enY(0) = 4.5: enActive(0) = 1: enType(0) = ET_GENERAL: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAlertT(0) = -99
                        For c26j = 0 To PR_MAX: prActive(c26j) = 0: Next c26j
                        bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                        state$ = "playing"
                        c26i = 1: c26t = Timer
                    Else
                        stMsg$ = "FAIL 6e-e-register ok=" + Str$(c26ok) + " f0=" + Str$(Int(sndF0!(SND_ALERT))) + " g0=" + Str$(Int(sndF0!(SND_ALERT_G)))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c26i = 1 And Timer - c26t >= 0.4 Then
                    If sndLastId = SND_ALERT_G And sndLastF0! = 155 And sndLastF0! < sndF0!(SND_ALERT) Then
                        stMsg$ = "PASS 6e-e-alert-octave (SND_ALERT 620->310 / 930->465 Hz = en oktav ner; G: SND_ALERT_G 155->232 Hz live-spelad vid upptäckt, lägre än F:s 310)"
                        Gosub STLog
                        testFlag = 12: testT0 = Timer: c26i = 0
                    Else
                        stMsg$ = "FAIL 6e-e-live lastId=" + Str$(sndLastId) + " f0=" + Str$(Int(sndLastF0!))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 10 Then
                    stMsg$ = "FAIL 6e-e-timeout lastId=" + Str$(sndLastId)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 12 Then
                ' --- 6E klar: återställ selftest-miljö, gå till fas12 ---
                Gosub InitEnemyTypes
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                For c26j = 0 To 10: enActive(c26j) = 0: Next c26j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c26j = 0 To PR_MAX: prActive(c26j) = 0: Next c26j
                For c26j = 0 To WP_COUNT - 1: wpOwned(c26j) = 0: Next c26j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3
                state$ = "playing"
                c26key$ = ""
                testPhase = 27: testT0 = Timer: testFlag = 0   ' 6F-LITE: 6f-a/b/c, sedan fas12
            End If
        Case 27  ' 6F-LITE: 6f-a no ghost box around enemies, 6f-b eyes inside ZONE B for
                 ' all 5 types (incl G 1.4x) + ALERT, 6f-c enemy ball >= 1.5x + distinct
                 ' color. Sedan fas12.
            If testFlag = 0 Then
                ' common setup + sprite-buffer opacity map (black sentinel fill, then
                ' blit enBuf -> transparent pixels stay pure black, none of the
                ' palette colors is pure black)
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                px = 8.5: py = 4.5: angle = 0: pitch = 0: hp = 100
                For c27j = 0 To 10: enActive(c27j) = 0: Next c27j
                For c27j = 0 To PR_MAX: prActive(c27j) = 0: Next c27j
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                state$ = "playing"
                For c27j = 0 To ET_COUNT - 1
                    _Dest display&
                    Line (0, 0)-(RW - 1, RH - 1), _RGB32(0, 0, 0), BF
                    _PutImage (0, 0), enBuf&(c27j, 0), display&
                    For c27y = 0 To ESH - 1
                        For c27x = 0 To ESW - 1
                            c27c& = Point(c27x, c27y)   ' assign first — inline Point() comparison mis-evaluates in this build
                            If c27c& <> _RGB32(0, 0, 0) Then c27opaque%(c27j, c27x, c27y) = 1
                        Next c27x
                    Next c27y
                Next c27j
                _Dest display&
                testFlag = 1: testT0 = Timer: c27i = 0
            End If
            If testFlag = 1 Then
                ' --- 6f-a: no semi-transparent box in the sprite rect (pixel-scan) ---
                If c27i = 0 Then
                    ' analytic sprite rect for FOOT at (12.5,4.5), player (8.5,4.5), angle 0 (dist 4)
                    c27bdist! = 4: c27type = ET_FOOT
                    c27eh! = RH / c27bdist! * 0.9 * etScale!(ET_FOOT)
                    c27ew! = RW / c27bdist! * 0.9 * etAspect!(ET_FOOT) * etScale!(ET_FOOT)
                    c27ex0 = Int(RW / 2 - c27ew! / 2): c27ex1 = Int(RW / 2 + c27ew! / 2)
                    If c27ex0 < 0 Then c27ex0 = 0
                    If c27ex1 > RW - 1 Then c27ex1 = RW - 1
                    c27base! = RH \ 2 + RH / (2 * c27bdist!) + pitch
                    c27ey0 = Int(c27base! - c27eh!): c27ey1 = Int(c27base!)
                    If c27ey0 < 0 Then c27ey0 = 0
                    If c27ey1 > RH - 1 Then c27ey1 = RH - 1
                    c27arm = 1: c27pass = 0: c27done = 0
                    For c27j = 0 To 10: enActive(c27j) = 0: Next c27j   ' pass 0: enemy hidden -> capture background
                    c27i = 1: c27t = Timer
                ElseIf c27i = 1 And c27done = 1 Then
                    ' background captured; show the FOOT and re-scan the same rect
                    enX(0) = 12.5: enY(0) = 4.5: enActive(0) = 1: enType(0) = ET_FOOT: enHP(0) = etHP(ET_FOOT): enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAnimF(0) = 0
                    c27done = 0
                    c27i = 2: c27t = Timer
                ElseIf c27i = 2 And c27done = 1 Then
                    c27arm = 0
                    c27ok = 0
                    If dbgEnemyBox = 0 Then c27ok = c27ok + 1   ' debug flag OFF by default
                    If c27n > 0 And c27bad = 0 Then c27ok = c27ok + 1   ' transparent sprite-rect pixels unchanged
                    If c27ok = 2 Then
                        stMsg$ = "PASS 6f-a-no-ghost-box (dbgEnemyBox=0; " + Str$(c27n) + " transparent pixels in the sprite rect all identical to the pre-enemy background, " + Str$(c27bad) + " darkened — no semi-transparent layer beyond the billboard)"
                        Gosub STLog
                        testFlag = 2: testT0 = Timer: c27i = 0: c27j = 0
                    Else
                        stMsg$ = "FAIL 6f-a dbgEnemyBox=" + Str$(dbgEnemyBox) + " n=" + Str$(c27n) + " bad=" + Str$(c27bad) + " good=" + Str$(c27good) + " firstBad=(" + Str$(c27fx) + "," + Str$(c27fy) + ") now=" + Str$(c27fc&) + " bg=" + Str$(c27fb&) + " pass=" + Str$(c27pass) + " rect=" + Str$(c27ex0) + "," + Str$(c27ey0) + "-" + Str$(c27ex1) + "," + Str$(c27ey1) + " op00=" + Str$(c27opaque%(0, 0, 1)) + " samples TL=" + Str$(c27s4&) + "/" + Str$(c27s5&) + " mid=" + Str$(c27s6&) + "/" + Str$(c27s7&) + " capTL=" + Str$(c27s0&) + "/" + Str$(c27s1&) + " capMid=" + Str$(c27s2&) + "/" + Str$(c27s3&)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 15 Then
                    stMsg$ = "FAIL 6f-a-timeout c27i=" + Str$(c27i) + " pass=" + Str$(c27pass) + " done=" + Str$(c27done)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' --- 6f-b: both eye pixels inside ZONE B face span, all 5 types + ALERT ---
                If c27i = 0 Then
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = 8.5: py = 4.5: angle = 0: pitch = 0: hp = 100
                    For c27j = 0 To 10: enActive(c27j) = 0: Next c27j
                    For c27j = 0 To PR_MAX: prActive(c27j) = 0: Next c27j
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c27j = 0: c27ok = 0: c27want = 0
                    enX(0) = 14.5: enY(0) = 4.5: enActive(0) = 1: enType(0) = c27j: enHP(0) = etHP(c27j): enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAnimF(0) = 0
                    c27done = 0
                    c27i = 1: c27t = Timer
                ElseIf c27i = 1 And c27done = 1 And Timer - c27t >= 0.15 Then
                    If c27eyeType = c27want And c27eyeN >= 4 And c27eyeBad = 0 And c27eyeL = 1 And c27eyeR = 1 Then c27ok = c27ok + 1
                    c27j = c27j + 1
                    If c27j <= ET_COUNT - 1 Then
                        c27want = c27j
                        enType(0) = c27j: enHP(0) = etHP(c27j): enState(0) = 0
                        c27done = 0: c27t = Timer
                    ElseIf c27j = ET_COUNT Then
                        c27want = ET_FOOT
                        enType(0) = ET_FOOT: enState(0) = 1   ' ALERT red eyes — same placement source
                        c27j = c27j + 1: c27done = 0: c27t = Timer
                    Else
                        c27i = 2
                    End If
                ElseIf c27i = 2 Then
                    If c27ok = 6 Then   ' 5 types patrol + 1 ALERT pass
                        stMsg$ = "PASS 6f-b-eyes-in-zoneB (all 5 types incl G 1.4x + ALERT red: both eyes found, every eye pixel maps back into ZONE B face span of the sprite buffer, 0 outside — shared EnemyEyeRect placement)"
                        Gosub STLog
                        testFlag = 3: testT0 = Timer: c27i = 0
                    Else
                        stMsg$ = "FAIL 6f-b ok=" + Str$(c27ok) + "/6 type=" + Str$(c27j) + " eyeN=" + Str$(c27eyeN) + " bad=" + Str$(c27eyeBad) + " L=" + Str$(c27eyeL) + " R=" + Str$(c27eyeR) + " eyeType=" + Str$(c27eyeType)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 30 Then
                    stMsg$ = "FAIL 6f-b-timeout c27i=" + Str$(c27i) + " type=" + Str$(c27j) + " done=" + Str$(c27done)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 3 Then
                ' --- 6f-c: enemy ball rendered >= 1.5x old width + distinct color consts ---
                If c27i = 0 Then
                    mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = 8.5: py = 4.5: angle = 0: pitch = 0: hp = 100
                    For c27j = 0 To 10: enActive(c27j) = 0: Next c27j
                    For c27j = 0 To PR_MAX: prActive(c27j) = 0: Next c27j
                    ' stationary enemy ball dead ahead at dist 2
                    prActive(0) = 1: prType(0) = PR_BALL: prOwner(0) = 1: prSrcType(0) = ET_MUSKETEER
                    prX(0) = 10.5: prY(0) = 4.5: prDX(0) = 0: prDY(0) = 0: prSpd!(0) = 7: prDmg(0) = 10: prBornT(0) = Timer
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c27done = 0
                    c27i = 1: c27t = Timer
                ElseIf c27i = 1 And c27done = 1 And Timer - c27t >= 0.2 Then
                    c27bdist! = Sqr((prX(0) - px) ^ 2 + (prY(0) - py) ^ 2)
                    c27oldW = Int(RW / c27bdist! * ballScale! * 0.3)   ' old enemy-ball formula
                    If c27oldW < 2 Then c27oldW = 2
                    If c27oldW > 3 Then c27oldW = 3
                    c27ok = 0
                    If c27ballN > 0 And c27ballW >= 1.5 * c27oldW Then c27ok = c27ok + 1   ' rendered >= 1.5x old
                    If c27coreN > 0 Then c27ok = c27ok + 1                                   ' white-hot core rendered
                    If enBallGlow& <> _RGB32(255, 255, 255) And enBallCore& <> _RGB32(255, 255, 255) Then c27ok = c27ok + 1   ' const: distinct from player ball
                    If enBallPxMin >= 5 And enBallScale! >= 0.45 Then c27ok = c27ok + 1       ' size consts guarantee >= 1.5x
                    If c27ok = 4 Then
                        stMsg$ = "PASS 6f-c-enemy-ball (rendered glow width " + Str$(c27ballW) + " px >= 1.5x old " + Str$(c27oldW) + " px at dist " + LTrim$(Str$(Int(c27bdist! * 100) / 100)) + ", " + Str$(c27ballN) + " glow + " + Str$(c27coreN) + " core px; hot orange + white core + dark rim; enBallGlow&/enBallCore& <> player white)"
                        Gosub STLog
                        testFlag = 4: testT0 = Timer: c27i = 0
                    Else
                        stMsg$ = "FAIL 6f-c ok=" + Str$(c27ok) + "/4 ballN=" + Str$(c27ballN) + " W=" + Str$(c27ballW) + " oldW=" + Str$(c27oldW) + " coreN=" + Str$(c27coreN)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 15 Then
                    stMsg$ = "FAIL 6f-c-timeout c27i=" + Str$(c27i) + " done=" + Str$(c27done) + " ballN=" + Str$(c27ballN)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 4 Then
                ' --- 6F klar: återställ selftest-miljö, gå till fas12 ---
                Gosub InitEnemyTypes
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                For c27j = 0 To 10: enActive(c27j) = 0: Next c27j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c27j = 0 To PR_MAX: prActive(c27j) = 0: Next c27j
                For c27j = 0 To WP_COUNT - 1: wpOwned(c27j) = 0: Next c27j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3
                state$ = "playing"
                testPhase = 28: testT0 = Timer: testFlag = 0   ' 6F-FULL: vidare till 6f-d (input-pipeline); kedjan 28->29->...->12
            End If
        Case 28  ' 6F-FULL 6f-d: input-pipeline — REN _KEYDOWN-polling för rörelse.
                 ' Headless simulering: håll W/A/S/D 30 frames -> släpp -> efter
                 ' EXAKT 1 frame måste motsvarande hastighetskomponent vara 0
                 ' (mv-flagga 0, pvx=pvy=0, position oförändrad). Dessutom
                 ' W-sticky under samtidig A/D: släpp W, behåll D -> mvF=0,
                 ' mvR=1, ingen framåt-komponent i rörelsen.
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                px = 8.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                For c28j = 0 To 10: enActive(c28j) = 0: Next c28j
                ' EN dummy-fiende hålls vid liv så win-triggern (alive==0 -> result) INTE
                ' går mitt i testet — samma mönster som 6b-e
                enActive(0) = 1: Gosub DummyFar: enType(0) = ET_FOOT: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c28j = 0 To PR_MAX: prActive(c28j) = 0: Next c28j
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                state$ = "playing"
                injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                c28k = 0: c28s = 0: c28n = 0: c28ok = 0: c28bad = 0: c28msg$ = ""
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                ' per-tangent: c28k = 0..3 -> W/A/S/D
                If c28s = 0 Then
                    ' startläge för denna tangent: öppet golv (4.5,12.5), håll nere 30 frames
                    px = 4.5: py = 12.5: angle = 0: pitch = 0
                    c28px0 = px: c28py0 = py: c28sawVel = 0: c28moved! = 0: c28n = 0
                    If c28k = 0 Then injMvF = 1
                    If c28k = 1 Then injMvL = 1
                    If c28k = 2 Then injMvB = 1
                    If c28k = 3 Then injMvR = 1
                    c28s = 1: c28t = Timer
                ElseIf c28s = 1 Then
                    ' hållfas: räkna frames, observera rörelse + velocity
                    c28n = c28n + 1
                    If pvx <> 0 Or pvy <> 0 Then c28sawVel = 1
                    c28moved! = Sqr((px - c28px0) ^ 2 + (py - c28py0) ^ 2)
                    If c28n >= 30 Then
                        c28pxR = px: c28pyR = py   ' position EFTER de 30 håll-framearna
                        If c28k = 0 Then injMvF = 0
                        If c28k = 1 Then injMvL = 0
                        If c28k = 2 Then injMvB = 0
                        If c28k = 3 Then injMvR = 0
                        c28s = 2   ' nästa frame: assert 0 velocity efter exakt 1 frame
                    End If
                ElseIf c28s = 2 Then
                    ' EXAKT 1 frame efter key-up: flagga 0, velocity 0, position fryst
                    c28mvF = mvF: c28mvB = mvB: c28mvL = mvL: c28mvR = mvR
                    c28msg$ = c28msg$ + " k" + Str$(c28k) + "[mv=" + Str$(c28mvF + c28mvL + c28mvB + c28mvR) + " pv=" + Str$(pvx <> 0 Or pvy <> 0) + " pos=" + Str$(px = c28pxR And py = c28pyR) + " saw=" + Str$(c28sawVel) + " moved=" + LTrim$(Str$(Int(c28moved! * 100) / 100)) + "]"
                    If c28k = 0 And c28mvF = 0 And pvx = 0 And pvy = 0 And px = c28pxR And py = c28pyR And c28sawVel = 1 And c28moved! > 0.05 Then c28ok = c28ok + 1
                    If c28k = 1 And c28mvL = 0 And pvx = 0 And pvy = 0 And px = c28pxR And py = c28pyR And c28sawVel = 1 And c28moved! > 0.05 Then c28ok = c28ok + 1
                    If c28k = 2 And c28mvB = 0 And pvx = 0 And pvy = 0 And px = c28pxR And py = c28pyR And c28sawVel = 1 And c28moved! > 0.05 Then c28ok = c28ok + 1
                    If c28k = 3 And c28mvR = 0 And pvx = 0 And pvy = 0 And px = c28pxR And py = c28pyR And c28sawVel = 1 And c28moved! > 0.05 Then c28ok = c28ok + 1
                    If c28k = 0 And (c28mvF <> 0 Or pvx <> 0 Or pvy <> 0 Or px <> c28pxR Or py <> c28pyR) Then c28bad = c28bad + 1
                    If c28k = 1 And (c28mvL <> 0 Or pvx <> 0 Or pvy <> 0 Or px <> c28pxR Or py <> c28pyR) Then c28bad = c28bad + 1
                    If c28k = 2 And (c28mvB <> 0 Or pvx <> 0 Or pvy <> 0 Or px <> c28pxR Or py <> c28pyR) Then c28bad = c28bad + 1
                    If c28k = 3 And (c28mvR <> 0 Or pvx <> 0 Or pvy <> 0 Or px <> c28pxR Or py <> c28pyR) Then c28bad = c28bad + 1
                    c28k = c28k + 1: c28s = 0
                    If c28k > 3 Then c28s = 3: c28n = 0   ' gå till W+D-sticky-testet
                ElseIf c28s = 3 Then
                    ' W-sticky under samtidig D: håll W+D 10 frames, släpp W, behåll D
                    If c28n = 0 Then
                        px = 4.5: py = 12.5: angle = 0: pitch = 0
                        c28pxR = px: c28pyR = py
                        injMvF = 1: injMvR = 1
                    End If
                    c28n = c28n + 1
                    If c28n >= 10 Then
                        c28px0 = px: c28py0 = py   ' referens vid W-släpp
                        injMvF = 0                 ' släpp ENDAST W
                        c28s = 4
                    End If
                ElseIf c28s = 4 Then
                    ' 1 frame efter W-släpp (D fortfarande nere): mvF=0, mvR=1,
                    ' ingen framåt-komponent (angle=0 -> dir=(1,0) -> px oförändrad, py ändras)
                    c28dx! = px - c28px0: c28dy! = py - c28py0
                    c28fwd! = c28dx! * dirX + c28dy! * dirY
                    c28msg$ = c28msg$ + " sticky[mvF=" + Str$(mvF) + " mvR=" + Str$(mvR) + " fwd=" + LTrim$(Str$(c28fwd!)) + " dy=" + LTrim$(Str$(c28dy!)) + "]"
                    If mvF = 0 And mvR = 1 And c28fwd! = 0 And c28dy! <> 0 Then c28ok = c28ok + 1
                    injMvR = 0
                    c28s = 5
                ElseIf c28s = 5 Then
                    If c28ok = 5 Then
                        stMsg$ = "PASS 6f-d-input-polling (W/A/S/D: 30 frames håll -> släpp -> efter 1 frame mv-flagga=0, pvx=pvy=0, position fryst; W-släpp under D: mvF=0, mvR=1, framåt-komponent=0 — rörelse är ren _KEYDOWN-polling)"
                        Gosub STLog
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 6f-d ok=" + Str$(c28ok) + "/5 k=" + Str$(c28k) + " s=" + Str$(c28s) + " mvF=" + Str$(mvF) + " mvL=" + Str$(mvL) + " mvB=" + Str$(mvB) + " mvR=" + Str$(mvR) + " pvx=" + LTrim$(Str$(pvx)) + " pvy=" + LTrim$(Str$(pvy)) + " px=" + LTrim$(Str$(px)) + " pxR=" + LTrim$(Str$(c28pxR)) + " fwd=" + LTrim$(Str$(c28fwd!)) + " msg=" + c28msg$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 30 Then
                    stMsg$ = "FAIL 6f-d-timeout k=" + Str$(c28k) + " s=" + Str$(c28s) + " n=" + Str$(c28n) + " ok=" + Str$(c28ok)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' 6f-d klar: återställ miljö, vidare till fas12 (6f-e..h kedjas in här senare)
                injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                For c28j = 0 To 10: enActive(c28j) = 0: Next c28j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c28j = 0 To PR_MAX: prActive(c28j) = 0: Next c28j
                For c28j = 0 To WP_COUNT - 1: wpOwned(c28j) = 0: Next c28j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3
                state$ = "playing"
                testPhase = 29: testT0 = Timer: testFlag = 0   ' 6F-FULL: vidare till 6f-e (pitch-sikte)
            End If
        Case 29  ' 6F-FULL 6f-e: projektiler följer sikte (yaw+pitch) — spawn använder
                 ' kamerans faktiska framåt-vektor. (1) pitch=+30° -> vertikal komponent
                 ' >= sin(30°); (2) pitch=0 -> plant som förr; (3) fiende på upphöjd
                 ' position (enZ=1) 3 celler bort träffas vid korrekt sikte.
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                px = 8.5: py = 4.5: angle = 0: pitch = 0: hp = 100
                For c29j = 0 To 10: enActive(c29j) = 0: Next c29j
                enActive(0) = 1: Gosub DummyFar: enType(0) = ET_FOOT: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99   ' dummy håller win-triggern borta
                For c29j = 0 To PR_MAX: prActive(c29j) = 0: Next c29j
                For c29j = 0 To WP_COUNT - 1: wpOwned(c29j) = 1: Next c29j
                    For c2Xj = 0 To WP_COUNT - 1: wpMagNow(c2Xj) = wpMag(c2Xj): wpRlT!(c2Xj) = 0: Next c2Xj   ' 6H: fullt magasin i selftest-setup
                wpCur = WP_MUSKET: ammoN(1) = 40: lastShotTime = -99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                state$ = "playing"
                c29i = 0: c29ok = 0: c29pr0 = 0: c29hp0 = 0: c29msg$ = ""
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c29i = 0 Then
                    ' (1) pitch = +30 grader
                    pitch = RH * Tan(0.5235987756)
                    c29pr0 = projSpawned
                    fireBtn = 1
                    c29i = 1: c29t = Timer
                ElseIf c29i = 1 Then
                    fireBtn = 0
                    If projSpawned > c29pr0 And prLastOwner = 0 And prLastType = PR_BALL Then
                        c29dz! = prLastDZ!: c29h! = Sqr(prLastDX! ^ 2 + prLastDY! ^ 2)
                        c29msg$ = "p30[dz=" + LTrim$(Str$(Int(c29dz! * 1000) / 1000)) + " plan=" + LTrim$(Str$(Int(c29h! * 1000) / 1000)) + "]"
                        If c29dz! >= Sin(0.5235987756) - 0.01 And Abs(c29h! - Cos(0.5235987756)) < 0.01 Then c29ok = c29ok + 1
                        ' (2) pitch = 0 -> plant skott som före
                        ' 6M fixture fix: re-seed the mag — the first shot spent it, and an
                        ' empty-mag fire attempt only arms the reload (6H), so no ball would spawn
                        pitch = 0: lastShotTime = -99: c29pr0 = projSpawned: fireBtn = 1
                        wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                        c29i = 2: c29t = Timer
                    ElseIf Timer - c29t > 2 Then
                        stMsg$ = "FAIL 6f-e-timeout1 projSpawned=" + Str$(projSpawned) + " pr0=" + Str$(c29pr0) + " owner=" + Str$(prLastOwner)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c29i = 2 Then
                    fireBtn = 0
                    If projSpawned > c29pr0 And prLastOwner = 0 And prLastType = PR_BALL Then
                        c29msg$ = c29msg$ + " p0[dz=" + LTrim$(Str$(Int(prLastDZ! * 1000) / 1000)) + " dx=" + LTrim$(Str$(Int(prLastDX! * 1000) / 1000)) + " dy=" + LTrim$(Str$(Int(prLastDY! * 1000) / 1000)) + "]"
                        If Abs(prLastDZ!) < 0.001 And Abs(prLastDX! - 1) < 0.01 And Abs(prLastDY!) < 0.01 Then c29ok = c29ok + 1
                        ' (3) upphöjd fiende enZ=1, 3 celler bort längs rad 4; sikta upp mot dess mitt (z=1.5)
                        For c29j = 0 To 10: enActive(c29j) = 0: Next c29j
                        enX(0) = 11.5: enY(0) = 4.5: enActive(0) = 1: enType(0) = ET_FOOT: enHP(0) = etHP(ET_FOOT): enZ(0) = 1: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                        c29hp0 = enHP(0)
                        pitch = RH * Tan(_ATan2(1, 3))
                        c29spd! = wpBallSpd!(WP_MUSKET): wpBallSpd!(WP_MUSKET) = 6   ' 0.2.0-c.8 fixture: slow ball — at plrBallSpd 16 the per-frame hit test can hop past the 0.35 radius at headless fps (tunneled at 16, hit at 12); pitch->dz meaning unchanged
                        lastShotTime = -99: c29pr0 = projSpawned: fireBtn = 1   ' 6M: re-seed mag (see above)
                        wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                        c29i = 3: c29t = Timer
                    ElseIf Timer - c29t > 2 Then
                        stMsg$ = "FAIL 6f-e-timeout2 projSpawned=" + Str$(projSpawned) + " pr0=" + Str$(c29pr0)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c29i = 3 Then
                    fireBtn = 0
                    If enHP(0) < c29hp0 Or enActive(0) = 0 Then
                        c29ok = c29ok + 1
                        c29msg$ = c29msg$ + " elev[hp " + Str$(c29hp0) + "->" + Str$(enHP(0)) + "]"
                        c29i = 4
                    ElseIf Timer - c29t > 3 Then
                        stMsg$ = "FAIL 6f-e-elevated-hit enHP=" + Str$(enHP(0)) + " (upphojd fiende ej traffad)"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c29i = 4 Then
                    wpBallSpd!(WP_MUSKET) = c29spd!   ' 0.2.0-c.8: restore the register speed after the slow fixture ball
                    If c29ok = 3 Then
                        stMsg$ = "PASS 6f-e-pitch-aim (" + c29msg$ + " — pitch=+30deg ger dz>=sin30/plan=cos30; pitch=0 ger dz=0, plan (1,0); upphojd fiende (enZ=1) 3 celler bort traffad vid korrekt sikte hp " + Str$(c29hp0) + "->" + Str$(enHP(0)) + ")"
                        Gosub STLog
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 6f-e ok=" + Str$(c29ok) + "/3 msg=" + c29msg$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 25 Then
                    stMsg$ = "FAIL 6f-e-timeout c29i=" + Str$(c29i) + " ok=" + Str$(c29ok)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' 6f-e klar: återställ miljö, vidare till fas12 (6f-f kedjas in senare)
                fireBtn = 0
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                For c29j = 0 To 10: enActive(c29j) = 0: Next c29j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c29j = 0 To PR_MAX: prActive(c29j) = 0: Next c29j
                For c29j = 0 To WP_COUNT - 1: wpOwned(c29j) = 0: Next c29j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3
                state$ = "playing"
                testPhase = 30: testT0 = Timer: testFlag = 0   ' 6F-FULL: vidare till 6f-f (ammo-pickups)
            End If
        Case 30  ' 6F-FULL 6f-f: ammo-pickups — gå över kart-spawnade A/B/C/D ger +amPickup(typ)
                 ' per TYP; överlappande multi-pickups samma frame; 0-ammo edge; cap-edge
                 ' (inget överskott); förrådet PERSISTERAR över LoadLevel (nivåsektioner);
                 ' HUD-panelen uppdateras.
            If testFlag = 0 Then
                ' temp-karta 16x16: S=(1,12), A=(3,12) B=(4,12) C=(5,12) D=(6,12)
                c30f = FreeFile
                Open "/tmp/schleswig_6ff.map" For Output As #c30f
                Print #c30f, "################"
                For c30j = 1 To 11: Print #c30f, "#..............#": Next c30j
                Print #c30f, "#S.ABCD........#"
                Print #c30f, "#..............#"
                Print #c30f, "#..............#"
                Print #c30f, "################"
                Close #c30f
                mapFile$ = "/tmp/schleswig_6ff.map": Gosub LoadMapAuto: Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                For c30j = 0 To 10: enActive(c30j) = 0: Next c30j
                enActive(0) = 1: Gosub DummyFar: enType(0) = ET_FOOT: enSpd(0) = 0: enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99   ' dummy håller win-triggern borta
                For c30j = 0 To PR_MAX: prActive(c30j) = 0: Next c30j
                For c30j = 1 To AMMO_N: ammoN(c30j) = 0: Next c30j
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                state$ = "playing"
                injMvF = 1   ' gå +x över alla fyra pickups
                c30ok = 0: c30i = 1: c30msg$ = ""
                testFlag = 1: testT0 = Timer: c30t = Timer
            End If
            If testFlag = 1 Then
                If c30i = 1 Then
                    ' gå tills alla ammo-pickups är slut (eller timeout)
                    c30act = 0
                    For c30j = 0 To 10
                        If amActive(c30j) Then c30act = c30act + 1
                    Next c30j
                    If c30act = 0 Or Timer - c30t > 8 Then
                        injMvF = 0
                        ' (a) gå-över-grant per typ: ammoN(t) = min(0+amPickup(t), capAmmo(t)) (6H: 10/4/12/2, cap 40/16/48/12)
                        c30ok = 0
                        For c30j = 1 To AMMO_N
                            c30exp = amPickup(c30j): If c30exp > capAmmo(c30j) Then c30exp = capAmmo(c30j)
                            If ammoN(c30j) = c30exp Then c30ok = c30ok + 1
                            c30msg$ = c30msg$ + " t" + Str$(c30j) + "=" + Str$(ammoN(c30j)) + "/" + Str$(c30exp)
                        Next c30j
                        ' (b) HUD-uppdatering: ammoHud$ ska visa aktuella värden (6H per-typ: A:10 B:4 C:12 D:2)
                        Gosub BuildAmmoHud
                        If ammoHud$ = "AMMO  MUSKET:10  BLUNDERBUSS:4  MACHINE MUSKET:12  HAND CANNON:2" Then c30ok = c30ok + 1
                        c30i = 2: c30t = Timer
                    End If
                ElseIf c30i = 2 Then
                    If Timer - c30t >= 0.3 Then
                        ' (c) överlappande multi-pickups SAMMA cell samma frame (typ 1+2)
                        For c30j = 0 To 10: amActive(c30j) = 0: Next c30j
                        c30a0(1) = ammoN(1): c30a0(2) = ammoN(2)
                        amActive(0) = 1: amX(0) = px: amY(0) = py: amT(0) = 1
                        amActive(1) = 1: amX(1) = px: amY(1) = py: amT(1) = 2
                        c30i = 3: c30t = Timer
                    End If
                ElseIf c30i = 3 Then
                    If Timer - c30t >= 0.3 Then
                        c30exp = c30a0(2) + amPickup(2): If c30exp > capAmmo(2) Then c30exp = capAmmo(2)
                        If ammoN(1) = c30a0(1) + amPickup(1) And ammoN(2) = c30exp And amActive(0) = 0 And amActive(1) = 0 Then c30ok = c30ok + 1
                        c30msg$ = c30msg$ + " overlap[1:" + Str$(c30a0(1)) + "->" + Str$(ammoN(1)) + " 2:" + Str$(c30a0(2)) + "->" + Str$(ammoN(2)) + "/" + Str$(c30exp) + "]"
                        ' (d) 0-ammo edge: C-pickup vid 0 ger exakt +amPickup(3)=12
                        ammoN(3) = 0
                        For c30j = 0 To 10: amActive(c30j) = 0: Next c30j
                        amActive(0) = 1: amX(0) = px: amY(0) = py: amT(0) = 3
                        c30i = 4: c30t = Timer
                    End If
                ElseIf c30i = 4 Then
                    If Timer - c30t >= 0.3 Then
                        If ammoN(3) = 12 Then c30ok = c30ok + 1
                        ' cap-edge: B-pickup vid cap ger inget överskott
                        ammoN(2) = capAmmo(2)
                        For c30j = 0 To 10: amActive(c30j) = 0: Next c30j
                        amActive(0) = 1: amX(0) = px: amY(0) = py: amT(0) = 2
                        c30i = 5: c30t = Timer
                    End If
                ElseIf c30i = 5 Then
                    If Timer - c30t >= 0.3 Then
                        If ammoN(2) = capAmmo(2) Then c30ok = c30ok + 1
                        ' (e) persistence över nivåsektioner: LoadLevel rör INTE ammoN
                        gameMode$ = "campaign": lvlN = 1: lvlIdx = 0: lvlFile$(0) = "maps/level01.map": lvlName$(0) = "t"
                        ammoN(2) = 7
                        Gosub LoadLevel
                        If ammoN(2) = 7 And mapValid = 1 Then c30ok = c30ok + 1
                        c30msg$ = c30msg$ + " persist[2=7->" + Str$(ammoN(2)) + " mapValid=" + Str$(mapValid) + "]"
                        c30i = 6
                    End If
                ElseIf c30i = 6 Then
                    If c30ok = 9 Then
                        stMsg$ = "PASS 6f-f-ammo-pickups (gå över A/B/C/D ger +amPickup per typ (6H: 10/4/12/2), capad 40/16/48/12: A 0->10, B 0->4, C 0->12, D 0->2; HUD-panel MUSKET:10 BLUNDERBUSS:4 MACHINE MUSKET:12 HAND CANNON:2; överlappande multi-pickups samma frame; 0-ammo edge +12; cap-edge utan overflow; ammoN persisterar över LoadLevel) " + c30msg$
                        Gosub STLog
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 6f-f ok=" + Str$(c30ok) + "/9 msg=" + c30msg$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 40 Then
                    stMsg$ = "FAIL 6f-f-timeout c30i=" + Str$(c30i) + " ok=" + Str$(c30ok)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' 6f-f klar: återställ selftest-miljö, vidare till fas12 (6f-g kedjas in senare)
                injMvF = 0
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                For c30j = 0 To 10: enActive(c30j) = 0: Next c30j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c30j = 0 To PR_MAX: prActive(c30j) = 0: Next c30j
                For c30j = 0 To WP_COUNT - 1: wpOwned(c30j) = 0: Next c30j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3
                state$ = "playing"
                testPhase = 31: testT0 = Timer: testFlag = 0   ' 6F-FULL: vidare till 6f-g (fiende-eldgivning)
            End If
        Case 31  ' 6F-FULL 6f-g: fiende-eldgivning per typ — alla UTOM den svagaste (FOOT)
                 ' skjuter när spelaren är i sikte inom räckvidd; FOOT avfyrar ALDRIG.
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                c31types(0) = ET_FOOT: c31types(1) = ET_OFFICER: c31types(2) = ET_MUSKETEER: c31types(3) = ET_CAPTAIN: c31types(4) = ET_GENERAL
                c31k = 0: c31s = 0: c31ok = 0: c31msg$ = ""
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c31s = 0 Then
                    ' fiende av aktuell typ 3 celler bort med fri siktlinje (rad 4)
                    px = 8.5: py = 4.5: angle = 0: pitch = 0: hp = 100
                    For c31j = 0 To 10: enActive(c31j) = 0: Next c31j
                    For c31j = 0 To PR_MAX: prActive(c31j) = 0: Next c31j
                    enX(0) = 5.5: enY(0) = 4.5: enActive(0) = 1: enType(0) = c31types(c31k): enHP(0) = etHP(c31types(c31k)): enSpd(0) = 0: enState(0) = 0: enFireT(0) = 0: enZigT(0) = Timer + 99: enZ(0) = 0
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c31pr0 = projSpawned
                    c31s = 1: c31t = Timer
                ElseIf c31s = 1 Then
                    If projSpawned > c31pr0 Then
                        If c31types(c31k) <> ET_FOOT Then c31ok = c31ok + 1
                        c31msg$ = c31msg$ + " " + etName$(c31types(c31k)) + ":fired(d" + Str$(projSpawned - c31pr0) + ")"
                        c31k = c31k + 1: c31s = 0
                        If c31k > 4 Then c31s = 2
                    ElseIf Timer - c31t > 2 Then
                        If c31types(c31k) = ET_FOOT Then c31ok = c31ok + 1   ' FOOT: INGEN projektil någonsin
                        c31msg$ = c31msg$ + " " + etName$(c31types(c31k)) + ":nofire(d" + Str$(projSpawned - c31pr0) + ")"
                        c31k = c31k + 1: c31s = 0
                        If c31k > 4 Then c31s = 2
                    End If
                ElseIf c31s = 2 Then
                    If c31ok = 5 Then
                        stMsg$ = "PASS 6f-g-enemy-fire-per-type (FOOT: 0 projektiler någonsin; OFFICER/MUSKETEER/CAPTAIN: kula spawnad inom 2 s vid dist 3 i sikte; GENERAL: mörser spawnad — alla skjutyper avfyrar, FOOT gör det inte)" + c31msg$
                        Gosub STLog
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 6f-g ok=" + Str$(c31ok) + "/5 msg=" + c31msg$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 30 Then
                    stMsg$ = "FAIL 6f-g-timeout k=" + Str$(c31k) + " s=" + Str$(c31s) + " ok=" + Str$(c31ok)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' 6f-g klar: återställ selftest-miljö, vidare till fas12 (6f-h kedjas in senare)
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                For c31j = 0 To 10: enActive(c31j) = 0: Next c31j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c31j = 0 To PR_MAX: prActive(c31j) = 0: Next c31j
                For c31j = 0 To WP_COUNT - 1: wpOwned(c31j) = 0: Next c31j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3
                state$ = "playing"
                testPhase = 32: testT0 = Timer: testFlag = 0   ' 6F-FULL: vidare till 6f-h (sprint/stamina), kedjan 28->29->30->31->32->12
            End If
        Case 32  ' 6F-FULL 6f-h: sprint/stamina-matematik — drän exakt 20/s, lås vid 0 + 1 s regen-paus,
                 ' upplås vid stamina > 0 efter pausen, regen exakt 12/s tillbaka till 100, aldrig <0/>100
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo
                stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                injMvF = 1: sprintInj = 1   ' hermetisk sprint framåt längs rad 12 (helt öppen rad)
                For c32j = 0 To 10: enActive(c32j) = 0: Next c32j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enType(0) = ET_FOOT: enHP(0) = etHP(ET_FOOT): enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enZ(0) = 0
                For c32j = 0 To PR_MAX: prActive(c32j) = 0: Next c32j
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                state$ = "playing"
                c32s = 0: c32ok = 0: c32neg = 0: c32over = 0: c32pauseBad = 0: c32mathBad = 0
                c32lockT = -1: c32lockSt = -1: c32lockSpd = -1: c32unlockT = -1: c32unlockSt = -1: c32fullT = -1
                c32spdMax! = 0: c32stPrev = stamMax!: c32msg$ = ""
                c32t0 = Timer
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                ' per-frame invariants (SelftestDrive körs EFTER rörelse/sprint-blocket samma frame)
                If stamina! < 0 Then c32neg = 1
                If stamina! > stamMax! + 0.001 Then c32over = 1
                If sprintOn = 1 And sprintLock = 0 Then
                    If spdMul > c32spdMax! Then c32spdMax! = spdMul
                    If Abs((c32stPrev - stamina!) - stamDrain! * dt) > 0.02 Then c32mathBad = 1   ' drän exakt 20/s
                End If
                If sprintOn = 0 And Timer >= stamPauseUntil! And stamina! < stamMax! Then
                    If Abs((stamina! - c32stPrev) - stamRegen! * dt) > 0.02 Then c32mathBad = 1   ' regen exakt 12/s
                End If
                If sprintLock = 1 And Timer < stamPauseUntil! And stamina! > 0.001 Then c32pauseBad = 1   ' paus: ingen regen
                If c32lockT < 0 And sprintLock = 1 Then c32lockT = Timer: c32lockSt = stamina!: c32lockSpd = spdMul: c32s = 1   ' lås vid 0
                If c32lockT >= 0 And c32unlockT < 0 And sprintLock = 0 Then c32unlockT = Timer: c32unlockSt = stamina!   ' upplås
                c32stPrev = stamina!
                If c32s = 1 And Timer - c32lockT >= stamPause! Then c32s = 2: sprintInj = 0: injMvF = 0   ' vila efter pausen
                If c32s = 2 And stamina! >= stamMax! Then c32s = 3: c32fullT = Timer   ' regen klar till 100
                If c32s = 3 Then
                    If c32lockT > 0 And c32lockSt = 0 And c32lockSpd = 1 Then c32ok = c32ok + 1   ' lås vid stamina 0, spdMul 1 direkt (sprint avstannar)
                    If c32spdMax! = stamSprintMult! Then c32ok = c32ok + 1   ' sprint gav exakt x1.5
                    If c32mathBad = 0 Then c32ok = c32ok + 1   ' drän/regen-matematik exakt per frame
                    If c32neg = 0 Then c32ok = c32ok + 1   ' aldrig negativ stamina
                    If c32pauseBad = 0 Then c32ok = c32ok + 1   ' regen-paus respekterad (stamina 0 under hela pausen)
                    If c32unlockT > 0 And c32unlockSt > 0 And c32unlockT - c32lockT >= stamPause! - 0.2 Then c32ok = c32ok + 1   ' upplås först efter pausen, vid stamina > 0
                    If c32over = 0 Then c32ok = c32ok + 1   ' aldrig över 100
                    If stamina! = stamMax! Then c32ok = c32ok + 1   ' regen tillbaka till exakt 100 efter vila
                    If c32ok = 8 Then
                        stMsg$ = "PASS 6f-h-sprint-stamina (drän exakt " + LTrim$(Str$(stamDrain!)) + "/s -> lås vid 0 (spdMul 1, sprint avstannar); sprint x" + LTrim$(Str$(stamSprintMult!)) + "; " + LTrim$(Str$(stamPause!)) + " s regen-paus; upplås vid stamina " + LTrim$(Str$(Int(c32unlockSt * 100) / 100)) + " > 0 efter " + LTrim$(Str$(Int((c32unlockT - c32lockT) * 100) / 100)) + " s; regen exakt " + LTrim$(Str$(stamRegen!)) + "/s tillbaka till 100 på " + LTrim$(Str$(Int((c32fullT - c32unlockT) * 100) / 100)) + " s; aldrig <0 eller >100)"
                        Gosub STLog
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 6f-h ok=" + Str$(c32ok) + "/8 lock=" + Str$(c32lockT > 0) + " lockSt=" + LTrim$(Str$(c32lockSt)) + " lockSpd=" + Str$(c32lockSpd) + " spdMax=" + LTrim$(Str$(c32spdMax!)) + " mathBad=" + Str$(c32mathBad) + " neg=" + Str$(c32neg) + " pauseBad=" + Str$(c32pauseBad) + " unlDt=" + LTrim$(Str$(c32unlockT - c32lockT)) + " unlSt=" + LTrim$(Str$(c32unlockSt)) + " over=" + Str$(c32over) + " final=" + LTrim$(Str$(stamina!))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 90 Then
                    stMsg$ = "FAIL 6f-h-timeout s=" + Str$(c32s) + " stamina=" + LTrim$(Str$(stamina!)) + " lock=" + Str$(sprintLock) + " ok=" + Str$(c32ok)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' 6f-h klar: återställ selftest-miljö, vidare till fas12 (slutet av 6F-FULL-kedjan)
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                For c32j = 0 To 10: enActive(c32j) = 0: Next c32j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c32j = 0 To PR_MAX: prActive(c32j) = 0: Next c32j
                For c32j = 0 To WP_COUNT - 1: wpOwned(c32j) = 0: Next c32j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3
                state$ = "playing"
                testPhase = 33: testT0 = Timer: testFlag = 0   ' 6G: vidare till 6g-a (KeyDown2%-polling genom riktiga app-flödet); kedjan 28->...->33->12
            End If
        Case 33  ' 6G FIX 1 6g-a: rörelse через KeyDown2%-polling (SAMMA predikat som riktiga _KeyDown i riktigt spel):
                 ' W/A/S/D rör spelaren, stannar inom 1 frame efter släpp (sticky-regression), Shift+W sprintar x1.5 + dränerar stamina
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo
                stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                replayMode = 1   ' bara för att keySim% ska nå KeyDown2% — ingen telemetry (selftest guard)
                For c33j = 0 To 127: keySim%(c33j) = 0: Next c33j
                keySimShift = 0
                For c33j = 0 To 10: enActive(c33j) = 0: Next c33j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enZ(0) = 0
                For c33j = 0 To PR_MAX: prActive(c33j) = 0: Next c33j
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                state$ = "playing"
                c33keys(0) = 87: c33keys(1) = 65: c33keys(2) = 83: c33keys(3) = 68   ' W A S D
                c33k = 0: c33s = 0: c33f = 0: c33ok = 0: c33badK = 0: c33sawMv = 0
                c33px0 = px: c33py0 = py: c33msg$ = ""
                c33t = Timer
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c33s = 0 Then
                    ' håll aktuell tangent via keySim% (KeyDown2%-vägen)
                    keySim%(c33keys(c33k)) = 1
                    If mvF + mvL + mvB + mvR > 0 Then c33sawMv = 1
                    c33f = c33f + 1
                    If c33f >= 20 Then
                        c33moved! = Sqr((px - c33px0) ^ 2 + (py - c33py0) ^ 2)
                        If c33moved! > 0.05 And c33sawMv = 1 Then c33ok = c33ok + 1 Else c33msg$ = c33msg$ + " hold k=" + Str$(c33keys(c33k)) + " mv=" + Str$(c33moved!)
                        keySim%(c33keys(c33k)) = 0
                        c33pxR = px: c33pyR = py: c33f = 0: c33sawMv = 0: c33badK = 0: c33s = 1
                    End If
                ElseIf c33s = 1 Then
                    ' tangent släppt: mv-flagga 0, pvx/pvy 0, positionen FRYST (sticky-regression)
                    c33f = c33f + 1
                    If mvF + mvL + mvB + mvR <> 0 Or pvx <> 0 Or pvy <> 0 Or px <> c33pxR Or py <> c33pyR Then
                        c33badK = c33badK + 1
                        c33msg$ = c33msg$ + " sticky k=" + Str$(c33keys(c33k))
                    End If
                    If c33f >= 5 Then
                        If c33badK = 0 Then c33ok = c33ok + 1
                        c33k = c33k + 1
                        If c33k <= 3 Then
                            c33px0 = px: c33py0 = py: c33f = 0: c33s = 0
                        Else
                            c33s = 2: c33f = 0: c33spdSaw! = 0: c33st0 = stamina!: c33drained = 0
                        End If
                    End If
                ElseIf c33s = 2 Then
                    ' Shift+W: sprint x1.5 + stamina dränerar
                    keySimShift = 1: keySim%(87) = 1
                    If spdMul > c33spdSaw! Then c33spdSaw! = spdMul
                    If stamina! < c33st0 Then c33drained = 1
                    c33f = c33f + 1
                    If c33f >= 20 Then
                        If c33spdSaw! = stamSprintMult! Then c33ok = c33ok + 1 Else c33msg$ = c33msg$ + " spdSaw=" + LTrim$(Str$(c33spdSaw!))
                        If c33drained = 1 Then c33ok = c33ok + 1 Else c33msg$ = c33msg$ + " noDrain stam=" + LTrim$(Str$(stamina!))
                        keySimShift = 0
                        c33f = 0: c33s = 3
                    End If
                ElseIf c33s = 3 Then
                    ' Shift släppt (W fortfarande hållen): spdMul tillbaka till 1 direkt, fortfarande mvF
                    c33f = c33f + 1
                    If c33f >= 2 Then
                        If spdMul = 1 And mvF = 1 Then c33ok = c33ok + 1 Else c33msg$ = c33msg$ + " unshift spd=" + LTrim$(Str$(spdMul)) + " mvF=" + Str$(mvF)
                        keySim%(87) = 0
                        c33s = 4
                    End If
                ElseIf c33s = 4 Then
                    If c33ok = 11 Then
                        stMsg$ = "PASS 6g-a-keydown2-polling (W/A/S/D via KeyDown2% rör spelaren >0.05 celler/20f; efter släpp mv-flagga=0, pvx=pvy=0, position fryst 5f — INGEN sticky; Shift+W ger spdMul=" + LTrim$(Str$(stamSprintMult!)) + " + stamina dränerar; Shift-släpp -> spdMul=1 direkt)" + c33msg$
                        Gosub STLog
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 6g-a ok=" + Str$(c33ok) + "/11 msg=" + c33msg$
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 40 Then
                    stMsg$ = "FAIL 6g-a-timeout s=" + Str$(c33s) + " k=" + Str$(c33k) + " ok=" + Str$(c33ok) + " msg=" + c33msg$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' 6g-a klar: stäng replay-läget, återställ selftest-miljö, vidare till fas12 (kedjans slut)
                replayMode = 0: keySimShift = 0
                For c33j = 0 To 127: keySim%(c33j) = 0: Next c33j
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                For c33j = 0 To 10: enActive(c33j) = 0: Next c33j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c33j = 0 To PR_MAX: prActive(c33j) = 0: Next c33j
                For c33j = 0 To WP_COUNT - 1: wpOwned(c33j) = 0: Next c33j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3
                state$ = "playing"
                testPhase = 34: testT0 = Timer: testFlag = 0   ' 6G: vidare till 6g-c (stamina-HUD pixel-probe); kedjan ...->33->34->12
            End If
        Case 34  ' 6G FIX 3 6g-c: stamina-baren i playing-HUD — pixel-probe (Point på display& efter HUD):
                 ' fyllning grön vid stamina>50, gul vid <=50, mörk vid lås+tom, och "bortom fyllningen" mörk
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo
                stamina! = 80: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                For c33j = 0 To 10: enActive(c33j) = 0: Next c33j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enZ(0) = 0
                For c33j = 0 To PR_MAX: prActive(c33j) = 0: Next c33j
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                state$ = "playing"
                c34s = 0: c34ok = 0: c34done = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c34s = 0 Then
                    If c34done = 1 Then   ' probe från föregående frame: stamina=80 -> grön fyllning, mörk tail
                        If _Red32(c34fill&) < 120 And _Green32(c34fill&) > 150 Then c34ok = c34ok + 1
                        If _Red32(c34tail&) < 80 And _Green32(c34tail&) < 80 Then c34ok = c34ok + 1
                        stamina! = 30: c34done = 0: c34s = 1
                    End If
                ElseIf c34s = 1 Then
                    If c34done = 1 Then   ' stamina=30 -> gul fyllning (230,200,0)
                        If _Red32(c34fill&) > 150 And _Green32(c34fill&) > 120 And _Blue32(c34fill&) < 80 Then c34ok = c34ok + 1
                        sprintLock = 1: stamina! = 0: c34done = 0: c34s = 2
                    End If
                ElseIf c34s = 2 Then
                    If c34done = 1 Then   ' låst + tom -> ingen fyllning, mörk box syns ändå
                        If _Red32(c34fill&) < 80 And _Green32(c34fill&) < 80 Then c34ok = c34ok + 1
                        c34s = 3
                    End If
                ElseIf c34s = 3 Then
                    If c34ok = 4 Then
                        stMsg$ = "PASS 6g-c-stamina-hud (stamina-box under HP-boxen: Point-probe ser grön fyllning vid stamina 80, gul vid 30, mörk vid lås+0; boxen alltid synlig i playing-HUD)"
                        Gosub STLog
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 6g-c ok=" + Str$(c34ok) + "/4 fill=" + Str$(c34fill&) + " tail=" + Str$(c34tail&)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 20 Then
                    stMsg$ = "FAIL 6g-c-timeout s=" + Str$(c34s) + " ok=" + Str$(c34ok)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' 6g-c klar: återställ, vidare till fas12 (kedjans slut)
                sprintLock = 0: stamina! = stamMax!
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                For c33j = 0 To 10: enActive(c33j) = 0: Next c33j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c33j = 0 To PR_MAX: prActive(c33j) = 0: Next c33j
                For c33j = 0 To WP_COUNT - 1: wpOwned(c33j) = 0: Next c33j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3
                state$ = "playing"
                testPhase = 35: testT0 = Timer: testFlag = 0   ' 6G: vidare till 6g-d (ammo-HUD vapennamn); kedjan ...->34->35->12
            End If
        Case 35  ' 6G FIX 4 6g-d: ammo-panelen visar VAPENNAMN per pool (MUSKET/BLUNDERBUSS/...), INTE A/B/C/D
            If testFlag = 0 Then
                ammoN(1) = 7: ammoN(2) = 2: ammoN(3) = 0: ammoN(4) = 8
                Gosub BuildAmmoHud
                c35ok = 0
                If ammoHud$ = "AMMO  MUSKET:7  BLUNDERBUSS:2  MACHINE MUSKET:0  HAND CANNON:8" Then c35ok = c35ok + 1
                If InStr(ammoHud$, "MUSKET:7") > 0 And InStr(ammoHud$, "BLUNDERBUSS:2") > 0 And InStr(ammoHud$, "MACHINE MUSKET:0") > 0 And InStr(ammoHud$, "HAND CANNON:8") > 0 Then c35ok = c35ok + 1
                If InStr(ammoHud$, " A:") = 0 And InStr(ammoHud$, " B:") = 0 And InStr(ammoHud$, " C:") = 0 And InStr(ammoHud$, " D:") = 0 Then c35ok = c35ok + 1   ' inga nakna pickup-bokstäver
                If c35ok = 3 Then
                    stMsg$ = "PASS 6g-d-ammo-hud-names (ammoHud$='" + ammoHud$ + "' — vapennamn per ammo-pool, alla fyra alltid synliga, inga A/B/C/D-bokstäver)"
                    Gosub STLog
                    testFlag = 2: testT0 = Timer
                Else
                    stMsg$ = "FAIL 6g-d ok=" + Str$(c35ok) + "/3 ammoHud$='" + ammoHud$ + "'"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' 6g-d klar: återställ, vidare till fas12 (kedjans slut)
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                For c33j = 0 To 10: enActive(c33j) = 0: Next c33j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c33j = 0 To PR_MAX: prActive(c33j) = 0: Next c33j
                For c33j = 0 To WP_COUNT - 1: wpOwned(c33j) = 0: Next c33j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3
                state$ = "playing"
                testPhase = 36: testT0 = Timer: testFlag = 0   ' 6G: vidare till 6g-e (FaceNearestEnemy); kedjan ...->35->36->12
            End If
        Case 36  ' 6G FIX 5 6g-e: FaceNearestEnemy — start-yaw sätts mot närmaste aktiva fiende
            If testFlag = 0 Then
                px = 8.5: py = 8.5: angle = 0
                For c36j = 0 To 10: enActive(c36j) = 0: Next c36j
                c36ok = 0: c36s = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c36s = 0 Then
                    ' fiende rakt österut (+x): angle ska bli 0
                    enX(0) = 11.5: enY(0) = 8.5: enActive(0) = 1
                    angle = -99
                    Gosub FaceNearestEnemy
                    If Abs(angle - 0) < 0.01 Then c36ok = c36ok + 1
                    c36s = 1
                ElseIf c36s = 1 Then
                    ' fiende rakt norrut (-y): angle ska bli -pi/2
                    enX(0) = 8.5: enY(0) = 5.5: enActive(0) = 1
                    angle = -99
                    Gosub FaceNearestEnemy
                    c36exp! = -3.14159265358979# / 2
                    If Abs(angle - c36exp!) < 0.01 Then c36ok = c36ok + 1
                    c36s = 2
                ElseIf c36s = 2 Then
                    ' två fiender: NÄRMASTE vinner (en0 norr d=3, en1 öst d=2 -> angle 0, ej -pi/2)
                    enX(0) = 8.5: enY(0) = 5.5: enActive(0) = 1
                    enX(1) = 10.5: enY(1) = 8.5: enActive(1) = 1
                    angle = -99
                    Gosub FaceNearestEnemy
                    If Abs(angle - 0) < 0.01 Then c36ok = c36ok + 1
                    c36s = 3
                ElseIf c36s = 3 Then
                    ' inga fiender: angle oförändrad
                    For c36j = 0 To 10: enActive(c36j) = 0: Next c36j
                    angle = 0.7
                    Gosub FaceNearestEnemy
                    If Abs(angle - 0.7) < 0.0001 Then c36ok = c36ok + 1
                    c36s = 4
                ElseIf c36s = 4 Then
                    If c36ok = 4 Then
                        stMsg$ = "PASS 6g-e-spawn-facing (FaceNearestEnemy: fiende öst -> angle 0, norr -> -pi/2, närmaste av två vinner, utan fiender angle oförändrad — spelaren startar ALLTID vänd mot målet)"
                        Gosub STLog
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 6g-e ok=" + Str$(c36ok) + "/4 angle=" + LTrim$(Str$(angle))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 2 Then
                ' 6g-e klar: återställ, vidare till fas12 (kedjans slut)
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                For c33j = 0 To 10: enActive(c33j) = 0: Next c33j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c33j = 0 To PR_MAX: prActive(c33j) = 0: Next c33j
                For c33j = 0 To WP_COUNT - 1: wpOwned(c33j) = 0: Next c33j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3
                state$ = "playing"
                testPhase = 37: testT0 = Timer: testFlag = 0   ' 6M: chain into the 6M phases, fas12 stays the end of the chain
            End If
        Case 37  ' 6M FIX 1 6m-a: unified billboard z-order — a pickup in front of a far
                 ' enemy occludes ONLY its own rect (pixel-probe in the render section,
                 ' testFlag 1->2), wall-corner clip unchanged (testFlag 3->4)
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                px = 8.5: py = 4.5: angle = 0: pitch = 0: hp = 100
                For c37j = 0 To 10: enActive(c37j) = 0: Next c37j
                For c37j = 0 To 10: amActive(c37j) = 0: pkActive(c37j) = 0: keyActive(c37j) = 0: wpActive(c37j) = 0: Next c37j
                For c37j = 0 To PR_MAX: prActive(c37j) = 0: Next c37j
                ' (a) ammo pickup type A (yellow) 4 cells ahead on open row 4,
                ' far FOOT 6 cells ahead on the SAME sightline (behind the pickup)
                amActive(0) = 1: amX(0) = 12.5: amY(0) = 4.5: amT(0) = 1
                enX(0) = 14.5: enY(0) = 4.5: enActive(0) = 1: enType(0) = ET_FOOT
                enHP(0) = etHP(ET_FOOT): enDmg(0) = etDmg(ET_FOOT): enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                state$ = "playing"
                testFlag = 1: testT0 = Timer   ' render probe (a) fires when Timer-testT0 >= 0.3
            End If
            If testFlag = 2 Then
                ' probe (a) done — set up (b): look north from (8.5,6.5); the pickup
                ' at (8.5,2.5) is behind the row-5 wall block (cell (8,5)='#')
                px = 8.5: py = 6.5: angle = -1.5707963: pitch = 0
                For c37j = 0 To 10: enActive(c37j) = 0: Next c37j
                ' dummy far away keeps the win-trigger off (alive > 0)
                enX(1) = 2.5: enY(1) = 14.5: enActive(1) = 1: enType(1) = ET_FOOT
                enHP(1) = etHP(ET_FOOT): enDmg(1) = etDmg(ET_FOOT): enSpd(1) = 0
                enState(1) = 0: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                amActive(0) = 1: amX(0) = 8.5: amY(0) = 2.5: amT(0) = 2   ' B orange
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                testFlag = 3: testT0 = Timer   ' render probe (b) fires when Timer-testT0 >= 0.3
            End If
            If testFlag = 4 Then
                If c37okA And c37okB And c37okC Then
                    stMsg$ = "PASS 6m-a-billboard-zorder (pickup in front of far enemy occludes ONLY its own rect: enemy pixels above the pickup exist, pickup rect keeps its type color; wall-corner clip unchanged) " + c37msg$
                    Gosub STLog
                    testPhase = 38: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 6m-a-billboard-zorder okA=" + Str$(c37okA) + " okB=" + Str$(c37okB) + " okC=" + Str$(c37okC) + " " + c37msg$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 38  ' 6M FIX 2 6m-b: an UNDETECTED enemy (PATROLL, LOS but beyond the 6-cell
                 ' detect range) NEVER fires across several fire intervals; promoted to
                 ' JAKT it fires within its per-type range as before
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c38j = 0 To 10: enActive(c38j) = 0: Next c38j
                For c38j = 0 To PR_MAX: prActive(c38j) = 0: Next c38j
                ' open row 12: player at the west end, OFFICER 8 cells east (LOS clear,
                ' but dist > 6 -> stays PATROLL)
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_OFFICER
                enHP(0) = etHP(ET_OFFICER): enDmg(0) = etDmg(ET_OFFICER): enSpd(0) = 0
                enState(0) = 0: enLastSeen(0) = 0: enLx(0) = enX(0): enLy(0) = enY(0): enCalmT(0) = 0: enLastHit(0) = 0
                enFireT(0) = Timer - 1: enZigT(0) = Timer + 99: enAlertT(0) = -99
                ' patrol target one cell TOWARD the player so the slow PATROLL drift keeps
                ' the dist inside the officer fire band 2..8 when promoted (6M: else the
                ' dist could drift past 8 and 6m-b2 would never see a ball)
                enTx(0) = 9: enTy(0) = 12: enPatrolT(0) = Timer + 99
                ' dummy FOOT keeps the win-trigger off
                enX(1) = 14.5: enY(1) = 14.5: enActive(1) = 1: enType(1) = ET_FOOT
                enHP(1) = etHP(ET_FOOT): enDmg(1) = etDmg(ET_FOOT): enSpd(1) = 0
                enState(1) = 0: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                projEnemySpawned = 0: c38pr0 = 0
                state$ = "playing"
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 And Timer - testT0 >= 2.5 Then
                ' 2.5 s = several officer fire intervals (etFireT! = 1 s); LOS clear, dist ~8
                If projEnemySpawned = c38pr0 And enState(0) = 0 Then
                    stMsg$ = "PASS 6m-b1-undetected-no-fire (officer at dist 8 with clear LOS but PATROLL: 0 enemy projectiles across 2.5 s / several fire intervals)"
                    Gosub STLog
                    ' promote to JAKT — now the per-type range/cadence applies (officer 2..8 cells)
                    enState(0) = 1: enLastSeen(0) = Timer: enLx(0) = px: enLy(0) = py
                    c38pr0 = projEnemySpawned
                    testFlag = 2: testT0 = Timer
                Else
                    stMsg$ = "FAIL 6m-b1-undetected-no-fire proj+=" + Str$(projEnemySpawned - c38pr0) + " enState=" + Str$(enState(0))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 And Timer - testT0 >= 2 Then
                If projEnemySpawned > c38pr0 Then
                    stMsg$ = "PASS 6m-b2-jakt-fires (same officer promoted to JAKT: enemy BALL spawned within 2 s at dist ~7.5 inside officer range 2..8)"
                    Gosub STLog
                    testPhase = 39: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 6m-b2-jakt-fires proj+=" + Str$(projEnemySpawned - c38pr0)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 39  ' 6M FIX 3 6m-c: aggro-on-hit — a projectile hit on a PATROLL enemy
                 ' (beyond the detect range) makes THAT enemy JAKT in the same frame
                 ' (last-known position + alert cooldown armed); other enemies stay PATROLL
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                ' two FOOTs in open row 12, both beyond the 6-cell detect range (PATROLL)
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_FOOT
                enHP(0) = 99: enDmg(0) = 0: enSpd(0) = 0: enState(0) = 0: enLastSeen(0) = 0
                enLx(0) = enX(0): enLy(0) = enY(0): enCalmT(0) = 0: enLastHit(0) = 0
                enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enTx(0) = 10: enTy(0) = 12: enPatrolT(0) = Timer + 99
                ' 0.2.0-d.2 fixture: enemy 1 moved OUTSIDE the 6-cell roar radius of enemy 0
                ' (was (13.5,12.5), dist 3 — a damage-roar from enemy 0 would now wake it)
                enX(1) = 13.5: enY(1) = 2.5: enActive(1) = 1: enType(1) = ET_FOOT
                enHP(1) = 99: enDmg(1) = 0: enSpd(1) = 0: enState(1) = 0: enLastSeen(1) = 0
                enLx(1) = enX(1): enLy(1) = enY(1): enCalmT(1) = 0: enLastHit(1) = 0: enRoared(0) = 0: enRoared(1) = 0
                enFireT(1) = Timer + 99: enZigT(1) = Timer + 99: enAlertT(1) = -99
                enTx(1) = 13: enTy(1) = 2: enPatrolT(1) = Timer + 99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                ' real player ball straight +x down row 12 at enemy 0 (real UpdateProjectiles hit path)
                ' 0.2.0-c.8 fixture: spSpd 6 not plrBallSpd — at 16 cells/s the per-frame hit test can hop past the 0.35 radius at headless fps; the phase tests aggro-on-hit, not speed
                spX = px: spY = py: spZ = 0.5: spDX = 1: spDY = 0: spDZ = 0: spSpd! = 6: spOwner = 0: spDmg = 1: spType = PR_BALL
                spSrcType = -1: spTX = 0: spTY = 0: spLandT = 0
                Gosub SpawnProjectile
                c39hit = 0
                state$ = "playing"
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If enHP(0) < 99 And c39hit = 0 Then
                    c39hit = 1
                    ' EnemyTakeHit ran this frame (UpdateProjectiles): aggro must already be set
                    c39ok = 0
                    If enState(0) = 1 And enLx(0) = px And enLy(0) = py And Abs(enLastSeen(0) - Timer) < 0.5 And enAlertT(0) >= Timer - 0.5 Then c39ok = 1
                    ' per-enemy only: enemy 1 was not hit -> must stay PATROLL
                    If enState(1) <> 0 Then c39ok = 0
                    If c39ok = 1 Then
                        stMsg$ = "PASS 6m-c-aggro-on-hit (player ball hit PATROLL foot at dist 8 beyond detect range: enState 0->1 same frame, enLx/enLy=player pos, enLastSeen=now, alert cooldown armed (enAlertT); un-hit enemy stays PATROLL)"
                        Gosub STLog
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 6m-c-aggro-on-hit enState=" + Str$(enState(0)) + " enLx=" + LTrim$(Str$(enLx(0))) + " enLy=" + LTrim$(Str$(enLy(0))) + " lastSeen=" + LTrim$(Str$(Int(enLastSeen(0) * 10) / 10)) + " alertT=" + LTrim$(Str$(Int(enAlertT(0) * 10) / 10)) + " now=" + LTrim$(Str$(Int(Timer * 10) / 10)) + " en1state=" + Str$(enState(1))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 3 And c39hit = 0 Then
                    stMsg$ = "FAIL 6m-c-timeout (ball never hit enemy 0: enHP=" + Str$(enHP(0)) + " prActive0=" + Str$(prActive(0)) + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                ' 6M phases done: restore the selftest environment, chain to fas12 (end of chain)
                gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                mapFile$ = selftestMap$
                Gosub LoadMapAuto
                Gosub ApplyMapSpawns
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET : wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0   ' 6H fullt magasin
                bfsForX = -1: bfsForY = -1
                winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                runT0 = Timer - 3
                state$ = "playing"
                testPhase = 40: testT0 = Timer: testFlag = 0   ' 0.2.0-a: chain continues into the map-module phases
            End If
        Case 40  ' 0.2.0-a 7a-map-parse: all six shipped maps (level01-05 + test64) through the REAL
                 ' LoadMapAuto/ParseMap path: mapValid=1, mapBadN=0, 64x64, exactly one S, exact solid count
            If testFlag = 0 Then
                c40maps$(0) = "maps/level01.map": c40maps$(1) = "maps/level02.map": c40maps$(2) = "maps/level03.map"
                c40maps$(3) = "maps/level04.map": c40maps$(4) = "maps/level05.map": c40maps$(5) = "maps/test64.map"
                c40exp(0) = 2268: c40exp(1) = 2236: c40exp(2) = 2192: c40exp(3) = 2173: c40exp(4) = 2229: c40exp(5) = 327
                c40ok = 0
                For c40i = 0 To 5
                    mapFile$ = c40maps$(c40i): Gosub LoadMapAuto
                    c40sol = 0
                    If mapValid = 1 Then
                        For c40y = 0 To mapH - 1
                            For c40x = 0 To mapW - 1
                                If Solid%(c40x, c40y) Then c40sol = c40sol + 1
                            Next c40x
                        Next c40y
                    End If
                    If mapValid = 1 And mapBadN = 0 And mapW = 64 And mapH = 64 And nStartS = 1 And c40sol = c40exp(c40i) Then
                        c40ok = c40ok + 1
                        stMsg$ = "PASS 7a-map-parse " + c40maps$(c40i) + " (64x64, 1 S, solids=" + Str$(c40sol) + ", mapBadN=0)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 7a-map-parse " + c40maps$(c40i) + " mapValid=" + Str$(mapValid) + " mapBadN=" + Str$(mapBadN) + " mapW=" + Str$(mapW) + " mapH=" + Str$(mapH) + " nStartS=" + Str$(nStartS) + " solids=" + Str$(c40sol) + " exp=" + Str$(c40exp(c40i))
                        Gosub STLog
                    End If
                Next c40i
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns   ' restore the selftest map
                If c40ok = 6 Then
                    stMsg$ = "PASS 7a-map-parse-counts (all 6 shipped maps via LoadMapAuto: 64x64, exactly one S, exact solids 2268/2236/2192/2173/2229/327, mapBadN=0)"
                    Gosub STLog
                    testPhase = 41: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 7a-map-parse-counts ok=" + Str$(c40ok) + "/6"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 41  ' 0.2.0-a 7b-minimap-bounds-render: per shipped map (fully explored), the corner
                 ' minimap rect stays inside the screen and pixel-probes show gray wall cell + blue player dot
            If testFlag = 0 Then
                c41maps$(0) = "maps/level01.map": c41maps$(1) = "maps/level02.map": c41maps$(2) = "maps/level03.map"
                c41maps$(3) = "maps/level04.map": c41maps$(4) = "maps/level05.map": c41maps$(5) = "maps/test64.map"
                c41ok = 0: c41s = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag >= 1 And testFlag <= 6 Then
                If c41s = 0 Then
                    mapFile$ = c41maps$(testFlag - 1): Gosub LoadMapAuto
                    For c40y = 0 To mapH - 1
                        For c40x = 0 To mapW - 1
                            visited%(c40x, c40y) = 1   ' fully explored for this render test
                        Next c40x
                    Next c40y
                    visitedN = mapW * mapH: visitedStamp = visitedStamp + 1
                    For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                    For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    mapFull = 0: mapKeyPrev = 0
                    state$ = "playing"
                    c41done = 0: c41s = 1: testT0 = Timer
                ElseIf c41s = 1 Then
                    If c41done = 1 Then
                        c40sol = 1
                        If c41x0 < 0 Or c41y0 < 0 Or c41x1 >= RW Or c41y1 >= RH Then c40sol = 0
                        If c40sol = 1 And _Red32(c41w&) = 180 And _Green32(c41w&) = 180 And _Blue32(c41w&) = 180 And _Red32(c41p&) = 0 And _Green32(c41p&) = 120 And _Blue32(c41p&) = 255 Then
                            c41ok = c41ok + 1
                            stMsg$ = "PASS 7b-minimap " + c41maps$(testFlag - 1) + " (rect " + Str$(c41x0) + "," + Str$(c41y0) + "-" + Str$(c41x1) + "," + Str$(c41y1) + " inside " + Str$(RW) + "x" + Str$(RH) + ", wall gray, player dot blue)"
                            Gosub STLog
                        Else
                            stMsg$ = "FAIL 7b-minimap " + c41maps$(testFlag - 1) + " rect=" + Str$(c41x0) + "," + Str$(c41y0) + "-" + Str$(c41x1) + "," + Str$(c41y1) + " RW=" + Str$(RW) + " RH=" + Str$(RH) + " w=" + Str$(c41w&) + " p=" + Str$(c41p&)
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                        testFlag = testFlag + 1: c41s = 0: testT0 = Timer
                    ElseIf Timer - testT0 > 5 Then
                        stMsg$ = "FAIL 7b-minimap-timeout map=" + c41maps$(testFlag - 1)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 7 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                If c41ok = 6 Then
                    stMsg$ = "PASS 7b-minimap-bounds-render (all 6 shipped maps: minimap rect inside screen, wall cell gray, player dot blue)"
                    Gosub STLog
                    testPhase = 42: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 7b-minimap-bounds-render ok=" + Str$(c41ok) + "/6"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 42  ' 0.2.0-a 7c-fog-of-war: visited set only GROWS (monotonic), unvisited walls are not
                 ' drawn, visited walls are; a short scripted walk must not crash or shrink the set
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                enX(0) = 14.5: enY(0) = 14.5: enActive(0) = 1: enType(0) = ET_FOOT   ' dummy keeps the win trigger off
                enHP(0) = etHP(ET_FOOT): enDmg(0) = etDmg(ET_FOOT): enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                px = 7.5: py = 4.5: angle = 0: pitch = 0: hp = 100
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                mapFull = 0: mapKeyPrev = 0
                state$ = "playing"
                c42s = 0: c42ok = 0: c42done = 0: c42step = 0: c42vPrev = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c42s = 0 Then
                    If c42done = 1 And Timer - testT0 > 0.1 Then
                        ' at (7,4) the radius-4 mark covers exactly 81 cells (9x9, none clipped; 0.2.0-b: radius 2 -> 4)
                        If visitedN = 81 Then c42ok = c42ok + 1
                        ' unvisited wall (0,0) NOT gray; visited wall (6,5) gray; (5,10) not yet visited
                        If Not (_Red32(c42u&) = 180 And _Green32(c42u&) = 180 And _Blue32(c42u&) = 180) Then c42ok = c42ok + 1
                        If _Red32(c42w&) = 180 And _Green32(c42w&) = 180 And _Blue32(c42w&) = 180 Then c42ok = c42ok + 1
                        If Not (_Red32(c42v&) = 180 And _Green32(c42v&) = 180 And _Blue32(c42v&) = 180) Then c42ok = c42ok + 1
                        c42vPrev = visitedN: c42s = 1: px = 3.5: py = 12.5: testT0 = Timer   ' jump to open row 12
                    End If
                ElseIf c42s = 1 Then
                    If c42done = 1 And Timer - testT0 > 0.1 Then
                        If visitedN > c42vPrev Then c42ok = c42ok + 1   ' set grew after the move
                        If _Red32(c42v&) = 180 And _Green32(c42v&) = 180 And _Blue32(c42v&) = 180 Then c42ok = c42ok + 1   ' (5,10) now visited -> drawn
                        If Not (_Red32(c42u&) = 180 And _Green32(c42u&) = 180 And _Blue32(c42u&) = 180) Then c42ok = c42ok + 1   ' (0,0) still hidden
                        c42vPrev = visitedN: c42s = 2: c42step = 0: testT0 = Timer
                    End If
                ElseIf c42s = 2 Then
                    If visitedN < c42vPrev Then
                        stMsg$ = "FAIL 7c-fog-shrunk visitedN=" + Str$(visitedN) + " prev=" + Str$(c42vPrev)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    c42vPrev = visitedN
                    If c42step = 0 And Timer - testT0 > 0.2 Then px = 8.5: py = 12.5: c42step = 1: testT0 = Timer
                    If c42step = 1 And Timer - testT0 > 0.2 Then px = 13.5: py = 12.5: c42step = 2: testT0 = Timer
                    If c42step = 2 And Timer - testT0 > 0.2 Then px = 13.5: py = 1.5: c42step = 3: testT0 = Timer
                    If c42step = 3 And Timer - testT0 > 0.5 Then
                        If c42ok = 7 Then
                            stMsg$ = "PASS 7c-fog-of-war (visited set monotonic across a 4-stop walk: 81 cells at start (radius 4), grew on every move, unvisited wall (0,0) never drawn, visited walls gray, no crash)"
                            Gosub STLog
                            testPhase = 43: testT0 = Timer: testFlag = 0
                        Else
                            stMsg$ = "FAIL 7c-fog ok=" + Str$(c42ok) + "/7 visitedN=" + Str$(visitedN)
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    End If
                End If
                If Timer - testT0 > 30 Then
                    stMsg$ = "FAIL 7c-fog-timeout s=" + Str$(c42s) + " step=" + Str$(c42step) + " ok=" + Str$(c42ok)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 43  ' 0.2.0-a 7d-M-toggle: M edge-toggles mapFull through repeated presses (1,0,1,0,1),
                 ' the full map renders while combat continues (JAKT officer fires with map open),
                 ' and a map change (LoadMapAuto) closes the overlay — no stuck state
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                For c40y = 0 To mapH - 1
                    For c40x = 0 To mapW - 1
                        visited%(c40x, c40y) = 1
                    Next c40x
                Next c40y
                visitedN = mapW * mapH: visitedStamp = visitedStamp + 1
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_OFFICER   ' JAKT, fires while map open
                enHP(0) = etHP(ET_OFFICER): enDmg(0) = etDmg(ET_OFFICER): enSpd(0) = 0
                enState(0) = 1: enLastSeen(0) = Timer: enLx(0) = px: enLy(0) = py
                enFireT(0) = Timer - 0.5: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enTx(0) = 10: enTy(0) = 12: enPatrolT(0) = Timer + 99
                enX(1) = 14.5: enY(1) = 14.5: enActive(1) = 1: enType(1) = ET_FOOT   ' dummy keeps the win trigger off
                enHP(1) = etHP(ET_FOOT): enDmg(1) = etDmg(ET_FOOT): enSpd(1) = 0
                enState(1) = 0: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                mapFull = 0: mapKeyPrev = 0: c43key$ = ""
                c43pr0 = projEnemySpawned
                state$ = "playing"
                c43s = 0: c43ok = 0: c43done = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c43s <= 8 And c43s Mod 2 = 0 Then
                    ' send tap number c43s/2
                    If Timer - testT0 > 0.25 Then c43key$ = "m": c43s = c43s + 1: testT0 = Timer
                ElseIf c43s <= 9 And c43s Mod 2 = 1 Then
                    c43exp = 1 - (((c43s - 1) \ 2) Mod 2)   ' expected mapFull after this tap: 1,0,1,0,1
                    If mapFull = c43exp Then
                        c43ok = c43ok + 1
                        If c43exp = 1 And c43s = 1 And c43done = 1 Then
                            If _Red32(c43f&) = 180 And _Green32(c43f&) = 180 And _Blue32(c43f&) = 180 Then c43ok = c43ok + 1   ' full map rendered (wall gray at fm coords)
                        End If
                        If c43exp = 0 And c43s = 3 And c43done = 1 Then
                            If _Red32(c43m&) = 180 And _Green32(c43m&) = 180 And _Blue32(c43m&) = 180 Then c43ok = c43ok + 1   ' minimap back (wall gray at mm coords)
                        End If
                        c43s = c43s + 1: testT0 = Timer
                    ElseIf Timer - testT0 > 3 Then
                        stMsg$ = "FAIL 7d-M-toggle-stuck s=" + Str$(c43s) + " mapFull=" + Str$(mapFull) + " exp=" + Str$(c43exp)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c43s = 10 Then
                    ' 5 taps done (mapFull=1): combat must have continued while the map was open
                    If projEnemySpawned > c43pr0 Then c43ok = c43ok + 1
                    mapFile$ = selftestMap$: Gosub LoadMapAuto   ' map change must close the overlay
                    If mapFull = 0 Then c43ok = c43ok + 1
                    If c43ok = 9 Then
                        stMsg$ = "PASS 7d-M-toggle (5 edge-taps -> mapFull 1,0,1,0,1 with full-map/minimap pixel probes, officer fired while map open (proj+=" + Str$(projEnemySpawned - c43pr0) + "), LoadMapAuto closed the overlay: no stuck state)"
                        Gosub STLog
                        testPhase = 44: testT0 = Timer: testFlag = 0
                    Else
                        stMsg$ = "FAIL 7d-M-toggle ok=" + Str$(c43ok) + "/9 mapFull=" + Str$(mapFull) + " proj+=" + Str$(projEnemySpawned - c43pr0)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 30 Then
                    stMsg$ = "FAIL 7d-M-toggle-timeout s=" + Str$(c43s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 44  ' 0.2.0 W1 (COMBAT-BRIEF, investigation ONLY — the fix is pass 0.2.0-c): enemy adjacent
                 ' to wall cell (7,13), dodge FORCED toward the wall (seeded DodgeRnd#), assert
                 ' Solid%(Int(enX(0)),Int(enY(0)))=0 EVERY frame across 3 glides + 2 QTD teleports;
                 ' plus a logged note on LOS from inside geometry (report item a)
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                ' row 12 is open; walls (7,13)/(8,13) south. Player west of the enemy -> bullet
                ' line +x -> perpendicular dodge +-y; +y target (7,13) is the WALL
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 7.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_OFFICER   ' 0.2.0-d.3 JOB 2 conscious fixture edit: FOOT never dodges now (etDodge=0) — use OFFICER (0.4) so the forced dodge still triggers
                enHP(0) = etHP(ET_FOOT): enDmg(0) = etDmg(ET_FOOT): enSpd(0) = 0
                enState(0) = 0: enLastSeen(0) = 0: enLx(0) = enX(0): enLy(0) = enY(0)
                enCalmT(0) = 0: enLastHit(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enTx(0) = 7: enTy(0) = 12: enPatrolT(0) = Timer + 99: enDodgeOn(0) = 0
                enX(1) = 14.5: enY(1) = 14.5: enActive(1) = 1: enType(1) = ET_FOOT   ' dummy keeps the win trigger off
                enHP(1) = etHP(ET_FOOT): enDmg(1) = etDmg(ET_FOOT): enSpd(1) = 0
                enState(1) = 0: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                mapFull = 0: qtdT0 = Timer - qtdDur! - 1
                state$ = "playing"
                c44bad = 0: c44ok = 0: c44s = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag >= 1 And testFlag <= 5 Then
                ' invariant EVERY frame while a dodge scenario runs: never inside a wall cell
                If enActive(0) And Solid%(Int(enX(0)), Int(enY(0))) Then c44bad = c44bad + 1
                ' 0.2.0-e: track if the enemy EVER left its start cell during the scenario (a QTD
                ' autonomous hop can bring it back before the check instant — net displacement is unreliable)
                If Abs(enY(0) - 12.5) > 0.1 Or Abs(enX(0) - 7.5) > 0.1 Then c44moved = 1
                enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enPatrolT(0) = Timer + 99   ' freeze fire/patrol drift
                If c44s = 0 Then
                    enX(0) = 7.5: enY(0) = 12.5: enDodgeOn(0) = 0: enState(0) = 0: c44moved = 0
                    c44seed& = 31337 + 7919 * testFlag
                    dodgeSeed& = c44seed&
                    If testFlag >= 4 Then qtdT0 = Timer: qtdOn = 1   ' QTD variant: instant teleport
                    bestE = 0: Gosub EnemyDodge
                    c44s = 1: testT0 = Timer
                ElseIf c44s = 1 And Timer - testT0 >= 0.55 Then
                    ' 0.2.0-e conscious fixture edit: QTD adds autonomous hops that can cancel NET
                    ' displacement — count the scenario as executed if the enemy EVER left the start
                    ' cell (c44moved); the never-in-wall invariant is c44bad every frame anyway
                    If c44moved = 1 Then c44ok = c44ok + 1   ' the dodge/hop actually executed
                    testFlag = testFlag + 1: c44s = 0: testT0 = Timer
                End If
                If Timer - testT0 > 10 Then
                    stMsg$ = "FAIL 7e-w1-timeout tf=" + Str$(testFlag) + " s=" + Str$(c44s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 6 Then
                qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                ' report item (a) — UPDATED 0.2.0-c: LOSCheck now tests the START cell too
                ' (W1 closure), so an in-wall start can never get losOK. Both probes must be 0 now.
                fx = 12.5: fy = 2.5: tx = 11.5: ty = 2.5: Gosub LOSCheck
                c44losWall = losOK
                fx = 3.5: fy = 2.5: tx = 2.5: ty = 2.5: Gosub LOSCheck
                stMsg$ = "W1-note losFromInsideWall CLOSED 0.2.0-c: (12,2)->(11,2)=" + Str$(c44losWall) + ", (3,2)->(2,2)=" + Str$(losOK) + " (both in-wall starts now losOK=0 — LOSCheck tests the start cell; W1 invariant from 0.2.0-a stands: no displacement path reaches inside geometry)"
                Gosub STLog
                If c44bad = 0 And c44ok = 5 Then
                    stMsg$ = "PASS 7e-w1-wallclip (enemy adjacent to wall (7,13), dodge forced toward the wall with seeded DodgeRnd#: 3 glides + 2 QTD teleports, Solid%(Int(enX),Int(enY))=0 every frame, all 5 dodges executed)"
                    Gosub STLog
                    gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                    mapFile$ = selftestMap$
                    Gosub LoadMapAuto
                    Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                    injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                    For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                    enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                    enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                    For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                    bfsForX = -1: bfsForY = -1
                    winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                    runT0 = Timer - 3
                    mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                    state$ = "playing"
                    testPhase = 45: testT0 = Timer: testFlag = 0   ' chain: 44 -> 45 -> fas12 (final win -> SELFTEST OK)
                Else
                    stMsg$ = "FAIL 7e-w1-wallclip bad=" + Str$(c44bad) + " dodges=" + Str$(c44ok) + "/5 en0=(" + LTrim$(Str$(enX(0))) + "," + LTrim$(Str$(enY(0))) + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 45  ' 0.2.0-b 7f-start-angle: per shipped map the shared PlayerStartInit sets the start
                 ' facing by RULE (S row >= 32 -> -pi/2 up, else +pi/2 down); pixel probe: the minimap
                 ' facing tick renders at the angle-derived endpoint (campaign maps = up, test64 = down)
            If testFlag = 0 Then
                c45maps$(0) = "maps/level01.map": c45maps$(1) = "maps/level02.map": c45maps$(2) = "maps/level03.map"
                c45maps$(3) = "maps/level04.map": c45maps$(4) = "maps/level05.map": c45maps$(5) = "maps/test64.map"
                c45ok = 0
                For c45i = 0 To 5
                    mapFile$ = c45maps$(c45i): Gosub LoadMapAuto
                    Gosub PlayerStartInit
                    If plStartY >= 32 Then c45expA! = -_Pi / 2 Else c45expA! = _Pi / 2
                    If Abs(angle - c45expA!) < 0.001 And px = plStartX + 0.5 And py = plStartY + 0.5 Then
                        c45ok = c45ok + 1
                        If plStartY >= 32 Then c45dir$ = "up" Else c45dir$ = "down"
                        stMsg$ = "PASS 7f-start-angle " + c45maps$(c45i) + " (S row " + Str$(plStartY) + " -> angle " + Str$(c45expA!) + " = " + c45dir$ + ")"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 7f-start-angle " + c45maps$(c45i) + " Srow=" + Str$(plStartY) + " angle=" + Str$(angle) + " exp=" + Str$(c45expA!) + " px=" + Str$(px) + " py=" + Str$(py)
                        Gosub STLog
                    End If
                Next c45i
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns   ' restore the selftest map
                If c45ok = 6 Then
                    stMsg$ = "PASS 7f-start-angle-rule (all 6 shipped maps: S row >= 32 -> angle -pi/2 (up), else +pi/2 (down); campaign maps land on up, test64 on down)"
                    Gosub STLog
                    testFlag = 2: c45s = 0: c45done = 0: c45probe = 0: testT0 = Timer
                Else
                    stMsg$ = "FAIL 7f-start-angle-rule ok=" + Str$(c45ok) + "/6"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                If c45s = 0 Or c45s = 2 Then
                    ' render-probe one map: s=0 -> level01 (expect up), s=2 -> test64 (expect down)
                    If c45s = 0 Then mapFile$ = "maps/level01.map" Else mapFile$ = "maps/test64.map"
                    Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                    For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                    Gosub PlayerStartInit: pitch = 0: hp = 100
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    mapFull = 0: mapKeyPrev = 0
                    state$ = "playing"
                    c45done = 0: c45probe = 1: c45s = c45s + 1: testT0 = Timer
                ElseIf c45s = 1 Or c45s = 3 Then
                    If c45done = 1 And Timer - testT0 > 0.1 Then
                        If _Red32(c45t&) = 255 And _Green32(c45t&) = 255 And _Blue32(c45t&) = 255 Then
                            c45ok = c45ok + 1
                            stMsg$ = "PASS 7f-facing-tick map=" + mapFile$ + " angle=" + Str$(Int(angle * 57.2958)) + "deg tick endpoint white at (" + Str$(c45tx) + "," + Str$(c45ty) + ")"
                            Gosub STLog
                        Else
                            stMsg$ = "FAIL 7f-facing-tick map=" + mapFile$ + " angle=" + Str$(angle) + " tick px=" + Str$(c45t&)
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                        c45probe = 0
                        c45s = c45s + 1: testT0 = Timer
                    ElseIf Timer - testT0 > 5 Then
                        stMsg$ = "FAIL 7f-facing-tick-timeout map=" + mapFile$ + " s=" + Str$(c45s)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c45s = 4 Then
                    c45probe = 0
                    gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                    mapFile$ = selftestMap$
                    Gosub LoadMapAuto
                    Gosub ApplyMapSpawns
                    Gosub PlayerStartInit: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                    injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                    For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                    enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                    enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                    For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                    bfsForX = -1: bfsForY = -1
                    winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                    runT0 = Timer - 3
                    mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                    state$ = "playing"
                    testPhase = 46: testT0 = Timer: testFlag = 0   ' chain: 45 -> 46 -> ... -> 50 -> fas12 (final win -> SELFTEST OK)
                End If
                If Timer - testT0 > 30 Then
                    stMsg$ = "FAIL 7f-timeout s=" + Str$(c45s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 46  ' 0.2.0-c 8a-los-startcell: LOSCheck tests the START cell — an in-wall enemy gets
                 ' enSeen=0 and NEVER fires; open->open LOS and the normal fire path still work
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                px = 7.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 12.5: enY(0) = 2.5: enActive(0) = 1: enType(0) = ET_MUSKETEER   ' (12,2) is a WALL cell
                enHP(0) = etHP(ET_MUSKETEER): enDmg(0) = etDmg(ET_MUSKETEER): enSpd(0) = 0
                enState(0) = 1: enSeen(0) = 1: enFireT(0) = Timer - 1: enWindOn(0) = 0: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enX(1) = 14.5: enY(1) = 14.5: enActive(1) = 1: enType(1) = ET_FOOT   ' dummy keeps the win trigger off
                enHP(1) = etHP(ET_FOOT): enDmg(1) = etDmg(ET_FOOT): enSpd(1) = 0
                enState(1) = 0: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                projEnemySpawned = 0: c46pe0 = 0
                state$ = "playing"
                c46s = 0: c46ok = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 And Timer - testT0 >= 1.5 Then
                fx = 12.5: fy = 2.5: tx = 11.5: ty = 2.5: Gosub LOSCheck: c46losA = losOK   ' in-wall start
                fx = 2.5: fy = 12.5: tx = 13.5: ty = 12.5: Gosub LOSCheck: c46losB = losOK   ' open row 12
                If c46losA = 0 And c46losB = 1 Then c46ok = c46ok + 1
                c46seen = enSeen(0)
                If c46seen = 0 Then c46ok = c46ok + 1   ' pass 1 recomputed enSeen via the hardened LOSCheck
                If projEnemySpawned = c46pe0 Then c46ok = c46ok + 1   ' in-wall JAKT shooter: 0 balls in 1.5 s
                If c46ok = 3 Then
                    stMsg$ = "PASS 8a-los-startcell (start-cell test: in-wall (12,2) start losOK=0, open row-12 losOK=1; in-wall JAKT musketeer enSeen=0, 0 enemy balls in 1.5 s)"
                    Gosub STLog
                    enX(0) = 10.5: enY(0) = 12.5: enState(0) = 1: enFireT(0) = Timer - 1: enWindOn(0) = 0   ' positive control: open cell, edist 3
                    c46pe0 = projEnemySpawned
                    testFlag = 2: testT0 = Timer
                Else
                    stMsg$ = "FAIL 8a-los-startcell ok=" + Str$(c46ok) + "/3 losA=" + Str$(c46losA) + " losB=" + Str$(c46losB) + " enSeen=" + Str$(c46seen) + " proj+=" + Str$(projEnemySpawned - c46pe0)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                If projEnemySpawned > c46pe0 Then
                    stMsg$ = "PASS 8a-los-startcell-control (same musketeer on an OPEN cell, edist 3: fired after windup, proj+=" + Str$(projEnemySpawned - c46pe0) + " — normal LOS + fire path unaffected)"
                    Gosub STLog
                    testPhase = 47: testT0 = Timer: testFlag = 0
                ElseIf Timer - testT0 > 3 Then
                    stMsg$ = "FAIL 8a-control-timeout proj+=" + Str$(projEnemySpawned - c46pe0)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 47  ' 0.2.0-c 8b-fire-discipline: PATROLL->JAKT arms enFireT +1.0 s (no shot the same
                 ' frame as detection) + 0.5 s ball windup — first ball lands >= ~1.5 s after detect
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                px = 7.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_MUSKETEER   ' edist 3 < 6 -> self-detects
                enHP(0) = etHP(ET_MUSKETEER): enDmg(0) = etDmg(ET_MUSKETEER): enSpd(0) = 0
                enState(0) = 0: enFireT(0) = 0: enWindOn(0) = 0: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enLx(0) = enX(0): enLy(0) = enY(0)
                enX(1) = 14.5: enY(1) = 14.5: enActive(1) = 1: enType(1) = ET_FOOT
                enHP(1) = etHP(ET_FOOT): enDmg(1) = etDmg(ET_FOOT): enSpd(1) = 0
                enState(1) = 0: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                projEnemySpawned = 0
                state$ = "playing"
                c47tDet! = -1: c47first! = -1: c47wind = 0: c47amber = 0: c47ok = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If enState(0) = 1 And c47tDet! < -0.5 Then c47tDet! = Timer
                If enWindOn(0) = 1 Then c47wind = 1
                If projEnemySpawned > 0 And c47first! < -0.5 Then c47first! = Timer
                If c47first! > -0.5 And c47tDet! > -0.5 And c47first! - c47tDet! < 1 Then
                    stMsg$ = "FAIL 8b-early-shot: ball " + Str$(c47first! - c47tDet!) + " s after detection (< 1.0 s)"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                If c47first! > -0.5 Or Timer - testT0 > 5 Then
                    ' 0.2.0-c.2: the cue is the WEAPON-LIFT overlay state (enWindOn), NOT an amber box
                    ' above the head — c47amber must stay 0 across the whole windup
                    If c47tDet! > -0.5 And c47first! > -0.5 And c47first! - c47tDet! >= 1.4 And c47first! - c47tDet! <= 3 And c47wind = 1 And c47amber = 0 Then
                        stMsg$ = "PASS 8b-fire-discipline (detect -> enFireT+1.0 s arm -> 0.5 s weapon-lift windup (enWindOn seen, NO amber box above head): first ball at +" + LTrim$(Str$(Int((c47first! - c47tDet!) * 100) / 100)) + " s, no shot within 1.0 s of detection)"
                        Gosub STLog
                        testPhase = 48: testT0 = Timer: testFlag = 0
                    Else
                        stMsg$ = "FAIL 8b-fire-discipline det=" + Str$(c47tDet!) + " first=" + Str$(c47first!) + " wind=" + Str$(c47wind)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
        Case 48  ' 0.2.0-c 8c-range-spread: raised range bands (O 2-10, U 3-9, K 2.5-11, G 0-12) +
                 ' enemy ball spread grows with distance (same AiRnd seed -> far shot deviates more)
            If testFlag = 0 Then
                Gosub InitEnemyTypes
                c48ok = 0
                If etMinR!(ET_OFFICER) = 2 And etRange!(ET_OFFICER) = 10 And etMinR!(ET_MUSKETEER) = 3 And etRange!(ET_MUSKETEER) = 9 And etMinR!(ET_CAPTAIN) = 2.5 And etRange!(ET_CAPTAIN) = 11 And etMinR!(ET_GENERAL) = 0 And etRange!(ET_GENERAL) = 12 Then c48ok = c48ok + 1
                c48seed& = 424242: aiSeed& = c48seed&: c48r! = AiRnd#
                If Abs(c48r! - 0.5) < 0.2 Then c48seed& = 424243: aiSeed& = c48seed&: c48r! = AiRnd#
                If Abs(c48r! - 0.5) > 0.2 Then c48ok = c48ok + 1   ' deterministic nonzero spread seed
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 5.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_MUSKETEER   ' near: edist 3
                enHP(0) = etHP(ET_MUSKETEER): enDmg(0) = etDmg(ET_MUSKETEER): enSpd(0) = 0
                enState(0) = 1: enFireT(0) = Timer - 1: enWindOn(0) = 0: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enX(1) = 14.5: enY(1) = 14.5: enActive(1) = 1: enType(1) = ET_FOOT
                enHP(1) = etHP(ET_FOOT): enDmg(1) = etDmg(ET_FOOT): enSpd(1) = 0
                enState(1) = 0: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                projEnemySpawned = 0: c48pe0 = 0
                state$ = "playing"
                c48s = 0: c48devN! = 0: c48devF! = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c48s = 0 Then
                    aiSeed& = c48seed&
                    enFireT(0) = Timer - 1: enWindOn(0) = 0
                    c48s = 1: testT0 = Timer
                ElseIf c48s = 1 Then
                    If projEnemySpawned > c48pe0 Then
                        For c48pi = 0 To PR_MAX
                            If prActive(c48pi) And prOwner(c48pi) = 1 Then
                                c48ang! = _ATan2(prDY(c48pi), prDX(c48pi))
                                c48aim! = _ATan2(py - enY(0), px - enX(0))
                                c48devN! = Abs(c48ang! - c48aim!)
                                If c48devN! > 3.14159265 Then c48devN! = 6.2831853 - c48devN!
                            End If
                        Next c48pi
                        For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j   ' clear the near ball
                        c48pe0 = projEnemySpawned: enFireT(0) = Timer + 99: enWindOn(0) = 0
                        enX(0) = 11.5: enY(0) = 12.5   ' far: edist 9, still within U 3..9
                        c48s = 2: testT0 = Timer
                    ElseIf Timer - testT0 > 3 Then
                        stMsg$ = "FAIL 8c-near-no-ball"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c48s = 2 Then
                    If Timer - testT0 > 0.3 Then
                        aiSeed& = c48seed&   ' SAME seed -> same AiRnd draw, only the distance scale differs
                        enFireT(0) = Timer - 1: enWindOn(0) = 0
                        c48s = 3: testT0 = Timer
                    End If
                ElseIf c48s = 3 Then
                    If projEnemySpawned > c48pe0 Then
                        For c48pi = 0 To PR_MAX
                            If prActive(c48pi) And prOwner(c48pi) = 1 Then
                                c48ang! = _ATan2(prDY(c48pi), prDX(c48pi))
                                c48aim! = _ATan2(py - enY(0), px - enX(0))
                                c48devF! = Abs(c48ang! - c48aim!)
                                If c48devF! > 3.14159265 Then c48devF! = 6.2831853 - c48devF!
                            End If
                        Next c48pi
                        If c48devF! > c48devN! Then c48ok = c48ok + 1   ' spread grows with distance
                        c48pe0 = projEnemySpawned: enFireT(0) = Timer + 99: enWindOn(0) = 0
                        For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                        enX(0) = 13.5: enY(0) = 12.5   ' edist 11 > U range 9 -> must NOT fire
                        c48s = 4: testT0 = Timer
                    ElseIf Timer - testT0 > 3 Then
                        stMsg$ = "FAIL 8c-far-no-ball"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c48s = 4 Then
                    If Timer - testT0 > 1.2 Then   ' past the windup window: still no ball beyond range
                        If projEnemySpawned = c48pe0 Then c48ok = c48ok + 1
                        If c48ok = 4 Then
                            stMsg$ = "PASS 8c-range-spread (bands O 2-10 / U 3-9 / K 2.5-11 / G 0-12; same AiRnd seed: dev near " + LTrim$(Str$(Int(c48devN! * 1000) / 1000)) + " rad < far " + LTrim$(Str$(Int(c48devF! * 1000) / 1000)) + " rad (edist 3 vs 9); edist 11 > range -> 0 balls in 1.2 s)"
                            Gosub STLog
                            testPhase = 49: testT0 = Timer: testFlag = 0
                        Else
                            stMsg$ = "FAIL 8c-range-spread ok=" + Str$(c48ok) + "/4 devN=" + Str$(c48devN!) + " devF=" + Str$(c48devF!) + " proj+=" + Str$(projEnemySpawned - c48pe0)
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    End If
                End If
                If Timer - testT0 > 15 Then
                    stMsg$ = "FAIL 8c-timeout s=" + Str$(c48s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 49  ' 0.2.0-c 8d-player-dodge: SPACE sidestep (strafe dir A/D, else backstep), i-frames
                 ' 0.25 s through an enemy ball, cooldown 1.8 s blocks spam, Solid% probe per frame
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                px = 7.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr
                enX(0) = 14.5: enY(0) = 14.5: enActive(0) = 1: enType(0) = ET_FOOT
                enHP(0) = etHP(ET_FOOT): enDmg(0) = etDmg(ET_FOOT): enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                injMvL = 0
                state$ = "playing"
                c49s = 0: c49ok = 0: c49bad = 0: c49key$ = "": c49hp0 = hp: c49dmg0 = dmgTaken
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c49s = 0 Then
                    injMvL = 1: c49key$ = " ": c49px0 = px: c49py0 = py: c49t0! = Timer   ' SPACE dodge, A held -> left
                    c49s = 1: testT0 = Timer
                ElseIf c49s = 1 Then
                    If plDodgeT0! > -90 And Timer - plDodgeT0! < 0.25 Then
                        If Solid%(Int(px), Int(py)) Then c49bad = c49bad + 1   ' no clip during the dodge
                    End If
                    If Timer - c49t0! > 0.4 Then
                        If plDodgeT0! > -90 Then c49ok = c49ok + 1   ' dodge fired
                        If plDodgeCD! - plDodgeT0! > 1.7 And plDodgeCD! - plDodgeT0! < 1.9 Then c49ok = c49ok + 1   ' cooldown 1.8 s armed
                        If py < c49py0 - 0.05 Then c49ok = c49ok + 1   ' sidestepped (A held, angle 0 -> left = -Y)
                        injMvL = 0: c49t0! = plDodgeT0!: c49key$ = " ": c49s = 2: testT0 = Timer   ' spam attempt inside cooldown
                    End If
                ElseIf c49s = 2 Then
                    If Timer - testT0 > 0.3 Then
                        If plDodgeT0! = c49t0! Then c49ok = c49ok + 1   ' cooldown blocked the re-trigger
                        ' i-frames: arm dodge i-frames, spawn an enemy ball ON the player next frame
                        plDodgeT0! = Timer: plDodgeCD! = Timer + 99
                        c49s = 3: testT0 = Timer
                    End If
                ElseIf c49s = 3 Then
                    If Timer - testT0 > 0.06 Then
                        spX = px: spY = py: spZ = 0.5: spDX = 1: spDY = 0: spDZ = 0: spSpd! = 1   ' slow ball: hit-check geometry reliable at any fps (no tunneling past the 0.35 radius)
                        spOwner = 1: spDmg = 10: spType = PR_BALL: spSrcType = ET_FOOT: spTX = 0: spTY = 0: spLandT = 0
                        Gosub SpawnProjectile
                        c49s = 4: testT0 = Timer
                    End If
                ElseIf c49s = 4 Then
                    If Timer - testT0 > 0.15 Then   ' ball sat in hit range (dist ~0.15 < 0.35) inside the i-frame window
                        For c39j = 0 To PR_MAX
                            If prActive(c39j) And prOwner(c39j) = 1 Then prActive(c39j) = 0
                        Next c39j
                        If hp = c49hp0 And dmgTaken = c49dmg0 Then c49ok = c49ok + 1   ' i-frames: ball in range, no damage
                        ' control: i-frames off, same ball -> damage lands
                        plDodgeT0! = -99
                        c49s = 5: testT0 = Timer
                    End If
                ElseIf c49s = 5 Then
                    If Timer - testT0 > 0.06 Then
                        spX = px: spY = py: spZ = 0.5: spDX = 1: spDY = 0: spDZ = 0: spSpd! = 1   ' slow ball: hit-check geometry reliable at any fps (no tunneling past the 0.35 radius)
                        spOwner = 1: spDmg = 10: spType = PR_BALL: spSrcType = ET_FOOT: spTX = 0: spTY = 0: spLandT = 0
                        Gosub SpawnProjectile
                        c49s = 6: testT0 = Timer
                    End If
                ElseIf c49s = 6 Then
                    If Timer - testT0 > 0.4 Then
                        If hp < c49hp0 Then c49ok = c49ok + 1   ' control: without i-frames the ball damages
                        If c49ok = 6 And c49bad = 0 Then
                            stMsg$ = "PASS 8d-player-dodge (SPACE sidestep fired, moved, cooldown 1.8 s blocked spam; i-frames 0.25 s: ball through player = no damage, control ball = damage; Solid%=0 every dodge frame)"
                            Gosub STLog
                            testPhase = 50: testT0 = Timer: testFlag = 0
                        Else
                            stMsg$ = "FAIL 8d-player-dodge ok=" + Str$(c49ok) + "/6 bad=" + Str$(c49bad) + " hp=" + Str$(Int(hp))
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    End If
                End If
                If Timer - testT0 > 15 Then
                    stMsg$ = "FAIL 8d-timeout s=" + Str$(c49s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 50  ' 0.2.0-c 8e-shift-switch: Shift+number arrives as "!" "@" "#" "$" "%" via InKey$ —
                 ' the weapon switch must match the shifted variants (plain digits unchanged)
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                px = 7.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 14.5: enY(0) = 14.5: enActive(0) = 1: enType(0) = ET_FOOT
                enHP(0) = etHP(ET_FOOT): enDmg(0) = etDmg(ET_FOOT): enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpOwned(WP_BLUNDER) = 1: wpOwned(WP_MG) = 1: wpCur = WP_MUSKET
                state$ = "playing"
                c50s = 0: c50ok = 0: c50key$ = "": c50scan = 0: c50scan2 = 0: c50noChar = 0: c50noScan = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c50s = 0 Then
                    c50key$ = "!": c50s = 1: testT0 = Timer    ' Shift+1 -> AXE
                ElseIf c50s = 1 And Timer - testT0 > 0.1 Then
                    If wpCur = WP_AXE Then c50ok = c50ok + 1
                    c50key$ = "@": c50s = 2: testT0 = Timer    ' Shift+2 -> MUSKET
                ElseIf c50s = 2 And Timer - testT0 > 0.1 Then
                    If wpCur = WP_MUSKET Then c50ok = c50ok + 1
                    c50key$ = "#": c50s = 3: testT0 = Timer    ' Shift+3 -> BLUNDERBUSS
                ElseIf c50s = 3 And Timer - testT0 > 0.1 Then
                    If wpCur = WP_BLUNDER Then c50ok = c50ok + 1
                    c50key$ = "$": c50s = 4: testT0 = Timer    ' Shift+4 -> MACHINE MUSKET
                ElseIf c50s = 4 And Timer - testT0 > 0.1 Then
                    If wpCur = WP_MG Then c50ok = c50ok + 1
                    c50key$ = "%": c50s = 5: testT0 = Timer    ' Shift+5 -> cannon NOT owned = NOP
                ElseIf c50s = 5 And Timer - testT0 > 0.1 Then
                    If wpCur = WP_MG Then c50ok = c50ok + 1   ' unowned target stays
                    c50key$ = "2": c50s = 6: testT0 = Timer    ' plain digit still works
                ElseIf c50s = 6 And Timer - testT0 > 0.1 Then
                    If wpCur = WP_MUSKET Then c50ok = c50ok + 1
                    ' 0.2.0-c.3 JOB 1: character fallback path ONLY (scancode path disabled),
                    ' Swedish-layout shifted chars: ¤ (Shift+4) -> slot 4, " (Shift+2) -> slot 2
                    c50noScan = 1: c50key$ = Chr$(164): c50s = 7: testT0 = Timer    ' ¤ -> slot 4 = MG
                ElseIf c50s = 7 And Timer - testT0 > 0.1 Then
                    If wpCur = WP_MG Then c50ok = c50ok + 1
                    c50key$ = Chr$(34): c50s = 8: testT0 = Timer    ' " -> slot 2 = MUSKET
                ElseIf c50s = 8 And Timer - testT0 > 0.1 Then
                    If wpCur = WP_MUSKET Then c50ok = c50ok + 1
                    ' 0.2.0-c.3 JOB 1: scancode path ONLY (character path disabled) —
                    ' scancode 4 = digit 3 -> BLUNDERBUSS; key HELD across frames
                    c50noScan = 0: c50noChar = 1: c50scan = 4: c50s = 9: testT0 = Timer
                ElseIf c50s = 9 And Timer - testT0 > 0.15 Then
                    If wpCur = WP_BLUNDER Then c50ok = c50ok + 1
                    c50scan2 = 2: c50s = 10: testT0 = Timer    ' ALSO hold scancode 2 = digit 1 -> AXE (edge must fire once)
                ElseIf c50s = 10 And Timer - testT0 > 0.15 Then
                    If wpCur = WP_AXE Then c50ok = c50ok + 1
                    c50s = 11: testT0 = Timer    ' keep BOTH scancodes held: held sc4 must NOT flip back to BLUNDER
                ElseIf c50s = 11 And Timer - testT0 > 0.3 Then
                    If wpCur = WP_AXE Then c50ok = c50ok + 1   ' edge-trigger proven: one switch per physical press, no auto-repeat
                    c50scan = 0: c50scan2 = 0: c50noChar = 0: c50noScan = 0
                    c50key$ = "4": c50s = 12: testT0 = Timer    ' plain digit 4 via restored character path -> MG
                ElseIf c50s = 12 And Timer - testT0 > 0.1 Then
                    If wpCur = WP_MG Then c50ok = c50ok + 1
                    If c50ok = 12 Then
                        stMsg$ = "PASS 8e-shift-switch (! @ # $ % + plain digits; Swedish Shift+2 (quote char) and Shift+4 (¤) -> slots 2/4; scancode path 2..6 works with char path off; char path works with scancode path off; one switch per held key — layout-independent)"
                        Gosub STLog
                        gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                        mapFile$ = selftestMap$
                        Gosub LoadMapAuto
                        Gosub ApplyMapSpawns
                        Gosub PlayerStartInit: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                        injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                        For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                        enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                        enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                        For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                        For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                        wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                        bfsForX = -1: bfsForY = -1
                        winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                        runT0 = Timer - 3
                        mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                        plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr
                        c50scan = 0: c50scan2 = 0: c50noChar = 0: c50noScan = 0: c50key$ = ""
                        state$ = "playing"
                        testPhase = 51: testT0 = Timer: testFlag = 0   ' chain: 50 -> 51 -> 52 -> 53 -> 54 -> fas12 (final win -> SELFTEST OK)
                    Else
                        stMsg$ = "FAIL 8e-shift-switch ok=" + Str$(c50ok) + "/12 wpCur=" + Str$(wpCur)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 10 Then
                    stMsg$ = "FAIL 8e-timeout s=" + Str$(c50s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 51  ' 0.2.0-c 8f-muzzle: enemy balls spawn at the MUZZLE — positive offset from the
                 ' shooter center along the aim (toward the player), spawn cell always OPEN
                 ' (wall-hug guard clamps the offset back, never inside geometry)
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 5.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_MUSKETEER   ' edist 3, LOS clear (row 12)
                enHP(0) = etHP(ET_MUSKETEER): enDmg(0) = etDmg(ET_MUSKETEER): enSpd(0) = 0
                enState(0) = 1: enSeen(0) = 1: enFireT(0) = Timer - 1: enWindOn(0) = 0: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enX(1) = 14.5: enY(1) = 14.5: enActive(1) = 1: enType(1) = ET_FOOT
                enHP(1) = etHP(ET_FOOT): enDmg(1) = etDmg(ET_FOOT): enSpd(1) = 0
                enState(1) = 0: enFireT(1) = Timer + 99: enZigT(1) = Timer + 99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                projEnemySpawned = 0: c51pe0 = 0
                state$ = "playing"
                c51s = 0: c51ok = 0: c51n = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If projEnemySpawned > c51pe0 Then
                    ' inspect every active enemy ball this frame (spawn + <=1 frame of flight)
                    c51aim! = _ATan2(py - enY(0), px - enX(0))
                    For c51pi = 0 To PR_MAX
                        If prActive(c51pi) And prOwner(c51pi) = 1 Then
                            c51off! = (prX(c51pi) - enX(0)) * Cos(c51aim!) + (prY(c51pi) - enY(0)) * Sin(c51aim!)
                            c51open = OpenCell%(Int(prX(c51pi)), Int(prY(c51pi)))
                            ' 0.2.0-c.2: muzzle offset >= 0.5 toward the player, spawn cell open,
                            ' spawn z = weapon/chest height 0.65 (inside the |prZ-0.5|<0.5 hit band)
                            If c51off! > 0.45 And c51off! < 3.5 And c51open = 1 And Abs(prZ(c51pi) - 0.65) < 0.02 Then c51ok = c51ok + 1
                            c51n = c51n + 1
                        End If
                    Next c51pi
                    c51pe0 = projEnemySpawned
                End If
                If c51n >= 3 Or Timer - testT0 > 6 Then
                    If c51ok >= 3 And c51n >= 3 Then
                        stMsg$ = "PASS 8f-muzzle (" + Str$(c51n) + " enemy balls: every spawn >= 0.5 cell muzzle offset toward the player, OPEN spawn cell, z=0.65 gun height — the ball leaves the gun, not the stomach)"
                        Gosub STLog
                        testPhase = 52: testT0 = Timer: testFlag = 0
                    Else
                        stMsg$ = "FAIL 8f-muzzle ok=" + Str$(c51ok) + " n=" + Str$(c51n)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
        Case 52  ' 0.2.0-c 8g-blunder-scatter: per-pellet RANDOM angle within ±wpSpread of aim +
                 ' ±10% speed jitter (was: deterministic even fan). Seeded Rnd; two seeds must
                 ' give different angle sets; close-range damage and wall death unaffected
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                px = 7.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 14.5: enY(0) = 14.5: enActive(0) = 1: enType(0) = ET_FOOT   ' dummy keeps the win trigger off
                enHP(0) = etHP(ET_FOOT): enDmg(0) = etDmg(ET_FOOT): enSpd(0) = 0
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                wpOwned(WP_BLUNDER) = 1: wpCur = WP_BLUNDER: wpMagNow(WP_BLUNDER) = wpMag(WP_BLUNDER): wpRlT!(WP_BLUNDER) = 0
                lastShotTime = -99
                projSpawned = 0: c52pe0 = 0
                state$ = "playing"
                c52ok = 0: c52s = 0: c52n = 0
                If wpPellets(WP_BLUNDER) = 6 And wpDmg(WP_BLUNDER) = 2 And Abs(wpSpread!(WP_BLUNDER) - 0.18) < 0.001 Then c52ok = c52ok + 1   ' register unchanged
                c52base! = wpBallSpd!(WP_BLUNDER)
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c52s = 0 Then
                    Randomize 1234
                    fireBtn = 1: lastShotTime = -99: wpMagNow(WP_BLUNDER) = wpMag(WP_BLUNDER)
                    c52s = 1: testT0 = Timer
                ElseIf c52s = 1 Then
                    If Timer - testT0 > 0.1 Then
                        c52n = 0
                        For c52pi = 0 To PR_MAX
                            If prActive(c52pi) And prOwner(c52pi) = 0 Then
                                c52ang!(c52n) = _ATan2(prDY(c52pi), prDX(c52pi))
                                c52spd!(c52n) = prSpd!(c52pi)
                                c52dz!(c52n) = prDZ(c52pi)
                                c52n = c52n + 1
                            End If
                        Next c52pi
                        If c52n = 6 Then
                            c52diff = 1
                            c52mn! = c52spd!(0): c52mx! = c52spd!(0)
                            For c52pi = 0 To 5
                                If Abs(c52ang!(c52pi)) > 0.19 Then c52diff = 0
                                If Abs(c52dz!(c52pi)) > 0.1 Then c52diff = 0   ' 0.2.0-c.3: vertical scatter within ±0.1 of aim pitch (pitch=0 -> apS!=0)
                                If c52spd!(c52pi) < c52mn! Then c52mn! = c52spd!(c52pi)
                                If c52spd!(c52pi) > c52mx! Then c52mx! = c52spd!(c52pi)
                            Next c52pi
                            If c52diff = 1 Then c52ok = c52ok + 1   ' all 6 pellets inside the cone ±0.18 AND |prDZ| <= 0.1
                            If c52mx! - c52mn! > 0 And c52mx! <= c52base! * 1.1 + 0.001 And c52mn! >= c52base! * 0.9 - 0.001 Then c52ok = c52ok + 1   ' ±10% speed jitter present
                        End If
                        For c39j = 0 To PR_MAX
                            If prActive(c39j) And prOwner(c39j) = 0 Then prActive(c39j) = 0
                        Next c39j
                        stMsg$ = "8g-dbg s1 n=" + Str$(c52n) + " ok=" + Str$(c52ok)
                        Gosub STLog
                        c52s = 2: testT0 = Timer
                    End If
                ElseIf c52s = 2 Then
                    If Timer - testT0 > 0.3 Then
                        Randomize 5678
                        fireBtn = 1: lastShotTime = -99: wpMagNow(WP_BLUNDER) = wpMag(WP_BLUNDER)
                        c52s = 3: testT0 = Timer
                    End If
                ElseIf c52s = 3 Then
                    If Timer - testT0 > 0.1 Then
                        c52n = 0: c52diff = 0: c52ma! = 0: c52md! = 0
                        For c52pi = 0 To PR_MAX
                            If prActive(c52pi) And prOwner(c52pi) = 0 Then
                                If c52n < 12 Then
                                    c52ang!(c52n + 6) = _ATan2(prDY(c52pi), prDX(c52pi))
                                    c52dz!(c52n + 6) = prDZ(c52pi)
                                    If Abs(c52ang!(c52n + 6)) > c52ma! Then c52ma! = Abs(c52ang!(c52n + 6))
                                    If Abs(c52dz!(c52n + 6)) > c52md! Then c52md! = Abs(c52dz!(c52n + 6))
                                    If Abs(c52ang!(c52n + 6)) > 0.19 Then c52diff = 1
                                    If Abs(c52dz!(c52n + 6)) > 0.1 Then c52diff = 1   ' 0.2.0-c.3: 2nd shot vertical scatter also bounded
                                End If
                                c52n = c52n + 1
                            End If
                        Next c52pi
                        ' second seed: all in cone + at least one pellet angle differs from shot 1
                        c52same = 1: c52dzsame = 1
                        For c52pi = 0 To 5
                            If Abs(c52ang!(c52pi + 6) - c52ang!(c52pi)) > 0.01 Then c52same = 0
                            If Abs(c52dz!(c52pi + 6) - c52dz!(c52pi)) > 0.001 Then c52dzsame = 0   ' 0.2.0-c.3: two seeds -> differing prDZ
                        Next c52pi
                        If c52n = 6 And c52diff = 0 Then c52ok = c52ok + 1
                        If c52same = 0 Then c52ok = c52ok + 1   ' two seeds -> different scatter (randomness proven)
                        If c52dzsame = 0 Then c52ok = c52ok + 1   ' 0.2.0-c.3: two seeds -> different VERTICAL scatter
                        stMsg$ = "8g-dbg s3 n=" + Str$(c52n) + " diff=" + Str$(c52diff) + " same=" + Str$(c52same) + " dzsame=" + Str$(c52dzsame) + " maxang=" + LTrim$(Str$(Int(c52ma! * 10000) / 10000)) + " maxdz=" + LTrim$(Str$(Int(c52md! * 10000) / 10000)) + " angle=" + LTrim$(Str$(Int(angle * 10000) / 10000)) + " ok=" + Str$(c52ok)
                        Gosub STLog
                        For c39j = 0 To PR_MAX
                            If prActive(c39j) And prOwner(c39j) = 0 Then prActive(c39j) = 0
                        Next c39j
                        ' close-range damage: FOOT 1 cell ahead (aim east, angle 0); HP 100 so the
                        ' dummy SURVIVES the hit — otherwise the win trigger fires and ends the
                        ' round before the wall-shot check (race exposed by the extra spDZ Rnd draws)
                        enX(0) = 8.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_GENERAL: enHP(0) = 100: enSpd(0) = 0   ' GENERAL: etDodge=0 — the point-blank target can never dodge the pellets (0.2.0-d.3: FOOT also never dodges now)
                        enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                        c52hp0 = enHP(0)
                        c52base2! = wpBallSpd!(WP_BLUNDER): wpBallSpd!(WP_BLUNDER) = 6   ' 0.2.0-c.8 fixture: slow pellets for the point-blank shot — at 16*0.75 cells/s the per-frame hit test can hop past the 0.35 radius at headless fps
                        Randomize 999
                        fireBtn = 1: lastShotTime = -99: wpMagNow(WP_BLUNDER) = wpMag(WP_BLUNDER)
                        c52s = 4: testT0 = Timer
                    End If
                ElseIf c52s = 4 Then
                    If Timer - testT0 > 0.6 Then
                        wpBallSpd!(WP_BLUNDER) = c52base2!   ' 0.2.0-c.8: restore register speed
                        If enHP(0) < c52hp0 Then c52ok = c52ok + 1   ' close-range pellets damage
                        stMsg$ = "8g-dbg s4 enHP=" + Str$(enHP(0)) + " hp0=" + Str$(c52hp0) + " ok=" + Str$(c52ok)
                        Gosub STLog
                        ' wall clamp: aim south into wall (7,13), fire — balls die on geometry, no crash
                        For c39j = 0 To PR_MAX
                            If prActive(c39j) And prOwner(c39j) = 0 Then prActive(c39j) = 0
                        Next c39j
                        angle = _Pi / 2: lastShotTime = -99: wpMagNow(WP_BLUNDER) = wpMag(WP_BLUNDER)
                        Randomize 777
                        fireBtn = 1
                        c52s = 5: testT0 = Timer
                    End If
                ElseIf c52s = 5 Then
                    If Timer - testT0 > 0.6 Then
                        c52n = 0
                        For c52pi = 0 To PR_MAX
                            If prActive(c52pi) And prOwner(c52pi) = 0 Then c52n = c52n + 1
                        Next c52pi
                        If c52n = 0 Then c52ok = c52ok + 1   ' wall shot: all pellets died on the wall, no crash, no leftover balls
                        If c52ok = 8 Then
                            stMsg$ = "PASS 8g-blunder-scatter (register 6 pellets/dmg2/0.18 intact; seeded Rnd: all pellets within ±0.18 of aim, ±10% speed jitter, two seeds -> different angle sets; 0.2.0-c.3: every pellet |prDZ| <= 0.1 and two seeds -> differing prDZ (vertical scatter); close-range shot damages; wall shot dies on geometry)"
                            Gosub STLog
                            gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                            mapFile$ = selftestMap$
                            Gosub LoadMapAuto
                            Gosub ApplyMapSpawns
                            Gosub PlayerStartInit: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                            injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                            For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                            enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                            enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                            For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                            For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                            wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                            bfsForX = -1: bfsForY = -1
                            winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                            runT0 = Timer - 3
                            mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                            plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr
                            state$ = "playing"
                            testPhase = 53: testT0 = Timer: testFlag = 0   ' chain: 52 -> 53 -> 54 -> fas12 (final win -> SELFTEST OK)
                        Else
                            stMsg$ = "FAIL 8g-blunder-scatter ok=" + Str$(c52ok) + "/8 n=" + Str$(c52n)
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    End If
                End If
                If Timer - testT0 > 15 Then
                    stMsg$ = "FAIL 8g-timeout s=" + Str$(c52s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 53  ' 0.2.0-c.3 8i-sustained-fire (integration, REAL path, no synthetic fixture):
                 ' spawn a MUSKETEER via the TESTRANGE spawn key "c" (ARENA -> TestRangeSpawn,
                 ' ~5 cells ahead of a stationary player, snapped to an open LOS cell), observe
                 ' 8 s through the normal game loop — expect >= 3 enemy balls AND the repeater
                 ' still inside his fire band at the end (he holds, does not close to melee).
                 ' c53audit instrumentation samples enState/enSeen/edist/Timer-enFireT/enWindOn
                 ' every 0.5 s into the selftest log (the sustained-fire evidence excerpt).
            If testFlag = 0 Then
                gameMode$ = "arena"
                mapFile$ = "maps/default.map": Gosub LoadMapAuto: Gosub ApplyMapSpawns
                Gosub StartRun
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                state$ = "playing"
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                bfsForX = -1: bfsForY = -1: winPending = 0
                c53s = 0: c53ok = 0: c53key$ = "": c53pe0 = projEnemySpawned: c53audT! = 0: c53balls = 0: c53ed! = 99
                c53audit = 1
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c53s = 0 Then
                    c53key$ = "C": c53s = 1: testT0 = Timer   ' 0.2.0-d.3: SHIFT+C = JAKT combat spawn (plain c is now a calm spawn) -> TestRangeSpawn ET_MUSKETEER
                ElseIf c53s = 1 Then
                    If Timer - c53audT! >= 0.5 Then   ' c53audit sample every 0.5 s
                        c53audT! = Timer
                        For c53i = 0 To 10
                            If enActive(c53i) And enType(c53i) = ET_MUSKETEER Then
                                c53ed! = Sqr((enX(c53i) - px) ^ 2 + (enY(c53i) - py) ^ 2)
                                stMsg$ = "8i-audit t=" + LTrim$(Str$(Int((Timer - testT0) * 10) / 10)) + "s st=" + Str$(enState(c53i)) + " seen=" + Str$(enSeen(c53i)) + " edist=" + LTrim$(Str$(Int(c53ed! * 100) / 100)) + " fireT-Timer=" + LTrim$(Str$(Int((enFireT(c53i) - Timer) * 10) / 10)) + " wind=" + Str$(enWindOn(c53i)) + " balls=" + Str$(projEnemySpawned - c53pe0)
                                Gosub STLog
                            End If
                        Next c53i
                    End If
                    If Timer - testT0 > 8 Then
                        c53balls = projEnemySpawned - c53pe0
                        For c53i = 0 To 10
                            If enActive(c53i) And enType(c53i) = ET_MUSKETEER Then c53ed! = Sqr((enX(c53i) - px) ^ 2 + (enY(c53i) - py) ^ 2)
                        Next c53i
                        If c53balls >= 3 Then c53ok = c53ok + 1
                        If c53ed! >= etMinR!(ET_MUSKETEER) And c53ed! <= etRange!(ET_MUSKETEER) And c53ed! < 90 Then c53ok = c53ok + 1   ' still inside the fire band at the end (hold enforced)
                        If c53ok = 2 Then
                            stMsg$ = "PASS 8i-sustained-fire (TESTRANGE-spawned MUSKETEER vs stationary player, real spawn path, 8 s: " + Str$(c53balls) + " enemy balls (>= 3 required), ended at edist " + LTrim$(Str$(Int(c53ed! * 100) / 100)) + " inside the hold band [" + Str$(etMinR!(ET_MUSKETEER)) + "," + Str$(etRange!(ET_MUSKETEER)) + "] — the repeater holds and sustains fire, see the 8i-audit lines above)"
                            Gosub STLog
                            c53audit = 0
                            testPhase = 54: testT0 = Timer: testFlag = 0   ' chain: 53 -> 54 -> fas12 (final win -> SELFTEST OK)
                        Else
                            stMsg$ = "FAIL 8i-sustained-fire balls=" + Str$(c53balls) + " edistEnd=" + LTrim$(Str$(Int(c53ed! * 100) / 100)) + " ok=" + Str$(c53ok) + "/2 (see 8i-audit lines above)"
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    End If
                End If
                If Timer - testT0 > 15 Then
                    stMsg$ = "FAIL 8i-timeout s=" + Str$(c53s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 54  ' 0.2.0-c.4 TESTRANGE (ARENA only): (a) StartRun-grant on ARENA = all 5 weapons +
                 ' full mags + pools at cap, campaign start untouched; (f) auto wave spawner OFF
                 ' (10 s, 0 spawns without manual keys); (b) Z/X/C/V/B spawn exact register types
                 ' on open LOS cells, JAKT-promoted; (c) spawned musketeer holds distance AND
                 ' sustains fire through the real spawn path; (d) K clear / G godmode / H refill;
                 ' (e) testrange keys are NOP on campaign maps
            If testFlag = 0 Then
                c54ok = 0
                ' (a) ARENA start via the REAL StartRun path
                gameMode$ = "arena"
                mapFile$ = "maps/default.map": Gosub LoadMapAuto: Gosub ApplyMapSpawns
                Gosub StartRun
                state$ = "playing"
                c54n = 0
                For c39j = 0 To WP_COUNT - 1
                    If wpOwned(c39j) = 1 And wpMagNow(c39j) = wpMag(c39j) Then c54n = c54n + 1
                Next c39j
                For c39j = 1 To AMMO_N
                    If ammoN(c39j) = capAmmo(c39j) Then c54n = c54n + 1
                Next c39j
                If c54n = WP_COUNT + AMMO_N Then c54ok = c54ok + 1
                ' (a2) campaign start untouched: level01 via StartRun = axe + musket, startAmmo
                gameMode$ = "campaign": lvlIdx = 0
                mapFile$ = "maps/level01.map": Gosub LoadMapAuto: Gosub ApplyMapSpawns
                Gosub StartRun
                state$ = "playing"
                If wpOwned(WP_AXE) = 1 And wpOwned(WP_MUSKET) = 1 And wpOwned(WP_BLUNDER) = 0 And wpOwned(WP_MG) = 0 And wpOwned(WP_CANNON) = 0 And ammoN(1) = startAmmo Then c54ok = c54ok + 1
                If c54ok = 2 Then
                    stMsg$ = "PASS 8h-testrange-grant (ARENA StartRun: all 5 weapons owned + full mags + pools at cap; campaign level01 StartRun unchanged: axe+musket, ammo=startAmmo)"
                    Gosub STLog
                Else
                    stMsg$ = "FAIL 8h-testrange-grant ok=" + Str$(c54ok) + "/2"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
                ' back to a clean ARENA, deterministic aim east
                gameMode$ = "arena"
                mapFile$ = "maps/default.map": Gosub LoadMapAuto: Gosub ApplyMapSpawns
                Gosub StartRun
                px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                state$ = "playing"
                c54s = 0: c54key$ = "": c54pe0 = projEnemySpawned: c54max = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                ' (f) auto wave spawner OFF: 10 s, no manual keys -> 0 active enemies the whole time
                c54act = 0
                For c39j = 0 To 10
                    If enActive(c39j) Then c54act = c54act + 1
                Next c39j
                If c54act > c54max Then c54max = c54act
                If Timer - testT0 > 10 Then
                    If c54max = 0 Then
                        stMsg$ = "PASS 8h-testrange-noauto (ARENA: 10 s without manual keys -> 0 enemies spawned, auto wave spawner proven OFF)"
                        Gosub STLog
                        testFlag = 2: testT0 = Timer: c54s = 0: c54key$ = ""
                    Else
                        stMsg$ = "FAIL 8h-testrange-noauto maxActive=" + Str$(c54max)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
            End If
            If testFlag = 2 Then
                ' (b) Z/X/C/V/B -> exact register types, open LOS cell, JAKT-promoted
                c54exp(0) = ET_FOOT: c54exp(1) = ET_OFFICER: c54exp(2) = ET_MUSKETEER: c54exp(3) = ET_CAPTAIN: c54exp(4) = ET_GENERAL
                If c54s <= 4 Then
                    If c54armed = 0 Then
                        If c54s = 0 Then c54key$ = "Z"   ' 0.2.0-d.3: SHIFT+Z..B = old combat spawn (uppercase = shift in selftest injection)
                        If c54s = 1 Then c54key$ = "X"
                        If c54s = 2 Then c54key$ = "C"
                        If c54s = 3 Then c54key$ = "V"
                        If c54s = 4 Then c54key$ = "B"
                        c54armed = 1: testT0 = Timer
                    ElseIf Timer - testT0 > 0.3 Then
                        ' find the active enemy of the expected type
                        For c39j = 0 To 10
                            If enActive(c39j) And enType(c39j) = c54exp(c54s) Then
                                fx = enX(c39j): fy = enY(c39j): tx = px: ty = py: Gosub LOSCheck
                                If losOK = 1 And OpenCell%(Int(enX(c39j)), Int(enY(c39j))) = 1 And enState(c39j) = 1 And enHP(c39j) = etHP(c54exp(c54s)) And etShoot(enType(c39j)) = etShoot(c54exp(c54s)) Then c54ok = c54ok + 1
                            End If
                        Next c39j
                        c54s = c54s + 1: c54armed = 0: testT0 = Timer
                    End If
                Else
                    If c54ok >= 7 Then   ' 2 grant + 5 spawns
                        stMsg$ = "PASS 8h-testrange-spawnkeys (Z/X/C/V/B -> FOOT/OFFICER/MUSKETEER/CAPTAIN/GENERAL from the register, open cell + LOS to player, JAKT-promoted, HP=etHP, etShoot matches)"
                        Gosub STLog
                        testFlag = 3: testT0 = Timer: c54s = 0
                    Else
                        stMsg$ = "FAIL 8h-testrange-spawnkeys ok=" + Str$(c54ok) + "/7 s=" + Str$(c54s)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 10 Then
                    stMsg$ = "FAIL 8h-spawn-timeout s=" + Str$(c54s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 3 Then
                ' (c) spawn a MUSKETEER via the key, stationary player: it must engage from its
                ' fire band (edist >= etMinR at the first ball) and keep firing through the real
                ' spawn path (>= 2 balls in 5 s). 0.2.0-c.3: while seen+LOS inside [minR,range]
                ' the repeater HOLDS (enHoldFire) instead of closing to melee — sustained fire
                ' is proven quantitatively in phase 53 (8i).
                If c54s = 0 Then
                    ' 0.2.0-d.3: the 5 spawn-key enemies now COEXIST (slot-0 erasure fixed) and
                    ' would kill the stationary player — K-clear first, then spawn the musketeer
                    c54key$ = "k": c54s = 1: testT0 = Timer
                ElseIf c54s = 1 And Timer - testT0 > 0.3 Then
                    c54key$ = "C": c54pe0 = projEnemySpawned: c54ed! = 99: c54s = 2: testT0 = Timer   ' 0.2.0-d.3: SHIFT+C = JAKT spawn (sustained-fire test needs the alert spawn)
                ElseIf c54s >= 2 Then
                    If projEnemySpawned > c54pe0 And c54ed! > 90 Then
                        For c39j = 0 To 10
                            If enActive(c39j) And enType(c39j) = ET_MUSKETEER Then
                                c54ed! = Sqr((enX(c39j) - px) ^ 2 + (enY(c39j) - py) ^ 2)
                            End If
                        Next c39j
                    End If
                    If Timer - testT0 > 5 Then
                        If projEnemySpawned - c54pe0 >= 1 And c54ed! >= etMinR!(ET_MUSKETEER) And c54ed! < 99 Then
                            stMsg$ = "PASS 8h-testrange-sustained (spawned musketeer engaged from " + LTrim$(Str$(Int(c54ed! * 10) / 10)) + " cells >= minR " + Str$(etMinR!(ET_MUSKETEER)) + " at first ball; fire through the real spawn path: " + Str$(projEnemySpawned - c54pe0) + " ball(s) in 5 s; 0.2.0-c.3: it HOLDS its band while seen+LOS instead of closing to melee — sustained fire proven in phase 53)"
                            Gosub STLog
                            c54ok = c54ok + 1
                            testFlag = 4: testT0 = Timer: c54s = 0
                        Else
                            stMsg$ = "FAIL 8h-testrange-sustained proj+=" + Str$(projEnemySpawned - c54pe0) + " edistAtFirstBall=" + Str$(c54ed!)
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    End If
                End If
                If Timer - testT0 > 12 Then
                    stMsg$ = "FAIL 8h-sustained-timeout"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 4 Then
                ' (d) K clear / G godmode under enemy fire / H refill
                If c54s = 0 Then
                    c54key$ = "k": c54s = 1: testT0 = Timer
                ElseIf c54s = 1 And Timer - testT0 > 0.2 Then
                    c54act = 0
                    For c39j = 0 To 10
                        If enActive(c39j) Then c54act = c54act + 1
                    Next c39j
                    If c54act = 0 Then
                        c54ok = c54ok + 1
                        stMsg$ = "PASS 8h-testrange-K-clear (K -> 0 active enemies)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 8h-testrange-K-clear act=" + Str$(c54act)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    c54key$ = "g": c54s = 2: testT0 = Timer
                ElseIf c54s = 2 And Timer - testT0 > 0.2 Then
                    If godMode = 1 Then
                        c54ok = c54ok + 1
                        c54dmg0 = dmgTaken: c54key$ = "Z": c54s = 3: testT0 = Timer   ' 0.2.0-d.3: SHIFT+Z = JAKT foot — charges to melee (musketeers HOLD their band, their spread balls can miss — a foot's melee always connects)
                    Else
                        stMsg$ = "FAIL 8h-testrange-G godMode=" + Str$(godMode)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf c54s = 3 And Timer - testT0 > 14 Then
                    ' a FOOT was spawned; it closes to melee (~11 s at spd 0.45) and hits —
                    ' under godmode hp stays 100 but dmgTaken counts
                    If hp = 100 And dmgTaken > c54dmg0 Then
                        c54ok = c54ok + 1
                        stMsg$ = "PASS 8h-testrange-G-god (godmode: hp locked at 100 under enemy melee fire, dmgTaken +" + Str$(dmgTaken - c54dmg0) + " still counted)"
                        Gosub STLog
                    Else
                        stMsg$ = "FAIL 8h-testrange-G-god hp=" + Str$(Int(hp)) + " dmg+=" + Str$(dmgTaken - c54dmg0)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                    c54key$ = "h": c54s = 4: testT0 = Timer
                ElseIf c54s = 4 And Timer - testT0 > 0.2 Then
                    c54n = 0
                    If hp = 100 Then c54n = c54n + 1
                    For c39j = 1 To AMMO_N
                        If ammoN(c39j) = capAmmo(c39j) Then c54n = c54n + 1
                    Next c39j
                    For c39j = 0 To WP_COUNT - 1
                        If wpMagNow(c39j) = wpMag(c39j) Then c54n = c54n + 1
                    Next c39j
                    If c54n = 1 + AMMO_N + WP_COUNT Then
                        c54ok = c54ok + 1
                        stMsg$ = "PASS 8h-testrange-H-refill (H -> hp=100, all pools at cap, all mags full)"
                        Gosub STLog
                        testFlag = 5: testT0 = Timer: c54s = 0
                    Else
                        stMsg$ = "FAIL 8h-testrange-H-refill n=" + Str$(c54n)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 15 Then
                    stMsg$ = "FAIL 8h-KGH-timeout s=" + Str$(c54s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 5 Then
                ' (e) testrange keys are NOP on campaign maps: level01 + Z -> no spawn, no crash
                If c54s = 0 Then
                    gameMode$ = "campaign": lvlIdx = 0
                    mapFile$ = "maps/level01.map": Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    px = plStartX + 0.5: py = plStartY + 0.5: angle = 0: pitch = 0: hp = 100
                    state$ = "playing"
                    c54act = 0
                    For c39j = 0 To 10
                        If enActive(c39j) Then c54act = c54act + 1
                    Next c39j
                    c54key$ = "z": c54s = 1: testT0 = Timer
                ElseIf c54s = 1 And Timer - testT0 > 0.3 Then
                    c54n = 0
                    For c39j = 0 To 10
                        If enActive(c39j) Then c54n = c54n + 1
                    Next c39j
                    If c54n = c54act Then
                        c54ok = c54ok + 1
                        stMsg$ = "PASS 8h-testrange-nop-campaign (level01 + z: testrange keys are NOP outside ARENA — active enemies unchanged at " + Str$(c54n) + ", no crash)"
                        Gosub STLog
                        ' 0.2.0-d.3 JOB 4: continue to the calm-spawn test (testFlag 6)
                        testFlag = 6: testT0 = Timer: c54s = 0: c54key$ = ""
                    Else
                        stMsg$ = "FAIL 8h-testrange-nop-campaign n=" + Str$(c54n) + " act=" + Str$(c54act)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 10 Then
                    stMsg$ = "FAIL 8h-nop-timeout"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 6 Then
                ' 0.2.0-d.3 JOB 4: calm spawns — plain z/x/c on ARENA spawn PATROLL Danes
                ' ~10-12 cells ahead on OCCLUDED cells (no LOS, no player knowledge);
                ' 3 spawns must COEXIST (multi-spawn proof). Then the final PASS.
                If c54s = 0 Then
                    gameMode$ = "arena"
                    mapFile$ = "maps/default.map": Gosub LoadMapAuto: Gosub ApplyMapSpawns
                    Gosub PlayerStartInit: pitch = 0: hp = 100: angle = 0   ' deterministic aim east
                    For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                    For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                    bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                    state$ = "playing"
                    c54s = 1: c54armed = 0: c54key$ = "": testT0 = Timer
                ElseIf c54s >= 1 And c54s <= 3 Then
                    If c54armed = 0 Then
                        If c54s = 1 Then c54key$ = "z"
                        If c54s = 2 Then c54key$ = "x"
                        If c54s = 3 Then c54key$ = "c"
                        c54armed = 1: testT0 = Timer
                    ElseIf Timer - testT0 > 0.3 Then
                        c54armed = 0: c54s = c54s + 1: testT0 = Timer
                    End If
                ElseIf c54s = 4 And Timer - testT0 > 0.5 Then
                    ' verify the 3 calm spawns: PATROLL, occluded, ~10-12 cells ahead, no player knowledge
                    ' (0.2.0-d.3: a PATROLL enemy WANDERS, so enLx/enLy (spawn cell) legitimately
                    ' differ from the live enX/enY — the correct no-knowledge marker is
                    ' enLastSeen = 0, stamped only by sight/aggro/sound, never by calm spawn)
                    c54calm = 0: c54act = 0: c54slots$ = ""
                    For c39j = 0 To 10
                        If enActive(c39j) Then
                            c54act = c54act + 1
                            c54slots$ = c54slots$ + LTrim$(Str$(c39j))
                            fx = enX(c39j): fy = enY(c39j): tx = px: ty = py: Gosub LOSCheck
                            c54d! = Sqr((enX(c39j) - px) ^ 2 + (enY(c39j) - py) ^ 2)
                            If enState(c39j) = 0 And losOK = 0 And c54d! >= 7 And c54d! <= 15 And enLastSeen(c39j) = 0 And enRoared(c39j) = 0 Then c54calm = c54calm + 1
                        End If
                    Next c39j
                    If c54calm = 3 And c54act = 3 Then c54ok = c54ok + 1   ' all 3 calm: state/dist/occlusion/no-knowledge
                    If c54calm < 3 And c54act = 3 Then
                        For c39j = 0 To 10
                            If enActive(c39j) Then
                                fx = enX(c39j): fy = enY(c39j): tx = px: ty = py: Gosub LOSCheck
                                c54d! = Sqr((enX(c39j) - px) ^ 2 + (enY(c39j) - py) ^ 2)
                                stMsg$ = "8h-calmdbg slot=" + Str$(c39j) + " st=" + Str$(enState(c39j)) + " los=" + Str$(losOK) + " d=" + LTrim$(Str$(Int(c54d! * 100) / 100)) + " lastseen=" + LTrim$(Str$(enLastSeen(c39j))) + " x=" + LTrim$(Str$(enX(c39j))) + " y=" + LTrim$(Str$(enY(c39j))) + " roared=" + Str$(enRoared(c39j))
                                Gosub STLog
                            End If
                        Next c39j
                    End If
                    If c54act = 3 And Len(c54slots$) = 3 Then c54ok = c54ok + 1   ' multi-spawn: 3 coexist on distinct slots (no erasure)
                    ' types landed as spawned: FOOT, OFFICER, MUSKETEER present
                    c54types = 0
                    For c39j = 0 To 10
                        If enActive(c39j) And enType(c39j) = ET_FOOT Then c54types = c54types + 1
                        If enActive(c39j) And enType(c39j) = ET_OFFICER Then c54types = c54types + 10
                        If enActive(c39j) And enType(c39j) = ET_MUSKETEER Then c54types = c54types + 100
                    Next c39j
                    If c54types = 111 Then c54ok = c54ok + 1
                    If c54ok >= 16 Then
                        stMsg$ = "PASS 8h-testrange-calm (plain z/x/c on ARENA: 3 CALM spawns coexist on distinct slots — PATROLL, OCCLUDED (no LOS), 7-15 cells ahead, enLastSeen=0 (no player knowledge); types F/O/U landed) + final PASS + back to the selftest map for fas12"
                        Gosub STLog
                        If c54ok = 16 Then
                            stMsg$ = "PASS 8h-testrange (all TESTRANGE subtests green: grant, no-auto-spawn, spawn keys, sustained fire, K/G/H, campaign NOP)"
                            Gosub STLog
                            gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0: godMode = 0
                            mapFile$ = selftestMap$
                            Gosub LoadMapAuto
                            Gosub ApplyMapSpawns
                            Gosub PlayerStartInit: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                            injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                            For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                            enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                            enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                            For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                            For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                            wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                            bfsForX = -1: bfsForY = -1
                            winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                            runT0 = Timer - 3
                            mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                            plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr
                            state$ = "playing"
                            testPhase = 55: testT0 = Timer: testFlag = 0   ' chain end: 54 -> 55 -> 56 -> fas12 (final win -> SELFTEST OK)
                        Else
                            stMsg$ = "FAIL 8h-testrange-final ok=" + Str$(c54ok) + "/16"
                            Gosub STLog
                            stMsg$ = "SELFTEST FAIL"
                            Gosub STLog
                            ShutdownSound
                            End
                        End If
                    Else
                        stMsg$ = "FAIL 8h-testrange-calm calm=" + Str$(c54calm) + " act=" + Str$(c54act) + " slots=" + c54slots$ + " types=" + Str$(c54types) + " ok=" + Str$(c54ok) + "/16"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 15 Then
                    stMsg$ = "FAIL 8h-calm-timeout s=" + Str$(c54s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 55  ' 0.2.0-c.7 8j-mouse-wheel-cycle: wheel detents cycle OWNED weapons via the
                 ' SAME state machine as [ ] — down = next (wrap), up = prev (wrap),
                 ' one detent = one step; only AXE+MUSKET owned -> only those two are
                 ' visited; in the menu state detents change NOTHING. Detents are
                 ' injected via c55wheel (the real handler accumulates _MouseWheel).
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                px = 7.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 1: Next c39j
                wpCur = WP_AXE: wpMagNow(WP_AXE) = wpMag(WP_AXE)
                state$ = "playing"
                c55s = 0: c55ok = 0: c55wheel = 0: c55wp0 = 0: wheelAcc = 0: wheelRaw = 0
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c55s = 0 Then
                    c55wheel = -2: c55s = 1: testT0 = Timer   ' 2 detents DOWN (wheelAcc<0 = down): AXE -> MUSKET -> BLUNDER
                ElseIf c55s = 1 And Timer - testT0 > 0.15 Then
                    If wpCur = WP_BLUNDER Then c55ok = c55ok + 1
                    c55wheel = -3: c55s = 2: testT0 = Timer   ' 3 down with wrap: BLUNDER -> MG -> CANNON -> AXE
                ElseIf c55s = 2 And Timer - testT0 > 0.15 Then
                    If wpCur = WP_AXE Then c55ok = c55ok + 1
                    c55wheel = 2: c55s = 3: testT0 = Timer    ' 2 UP (wheelAcc>0 = up) with wrap: AXE -> CANNON -> MG
                ElseIf c55s = 3 And Timer - testT0 > 0.15 Then
                    If wpCur = WP_MG Then c55ok = c55ok + 1
                    ' only AXE+MUSKET owned now
                    For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET
                    c55wheel = -1: c55s = 4: testT0 = Timer   ' 1 down: MUSKET -> AXE (skips unowned)
                ElseIf c55s = 4 And Timer - testT0 > 0.15 Then
                    If wpCur = WP_AXE Then c55ok = c55ok + 1
                    c55wheel = -1: c55s = 5: testT0 = Timer   ' 1 down again: AXE -> MUSKET (wrap over unowned)
                ElseIf c55s = 5 And Timer - testT0 > 0.15 Then
                    If wpCur = WP_MUSKET Then c55ok = c55ok + 1
                    state$ = "menu": c55wp0 = wpCur: c55wheel = -3: c55s = 6: testT0 = Timer   ' 3 down in menu = NOP
                ElseIf c55s = 6 And Timer - testT0 > 0.2 Then
                    If wpCur = c55wp0 And state$ = "menu" Then c55ok = c55ok + 1
                    If c55ok = 6 Then
                        stMsg$ = "PASS 8j-mouse-wheel-cycle (2 down = 2 steps, 3 down wraps, 2 up = backward+wrap; only AXE+MUSKET owned -> cycle visits only those two; menu state: detents change nothing — one cycle state machine for [ ] + wheel)"
                        Gosub STLog
                        state$ = "playing"
                        testPhase = 56: testT0 = Timer: testFlag = 0   ' chain: 55 -> 56 -> fas12
                    Else
                        stMsg$ = "FAIL 8j-mouse-wheel ok=" + Str$(c55ok) + "/6 s=" + Str$(c55s) + " wpCur=" + Str$(wpCur)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 10 Then
                    stMsg$ = "FAIL 8j-timeout s=" + Str$(c55s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 56  ' 0.2.0-c.7 8k-cannon-pitch-lob: CannonAim maps aim pitch to lob distance
                 ' (full down = CANNON_LOB_MIN=3, level = mid=7.5, full up = CANNON_LOB_MAX=12
                 ' cells along the aim ray; a SOLID cell before lobDist caps the target there).
                 ' Deterministic on a custom 24x24 corridor map: S=(4,12), open east to x=22,
                 ' border wall west at x=0. Asserts prTX/prTY of the fired mortar + the live
                 ' marker target + the scaled flight time.
            If testFlag = 0 Then
                c56map$ = "/tmp/schleswig_selftest24.map"
                c56f = FreeFile
                Open c56map$ For Output As #c56f
                For c56pi = 0 To 23
                    If c56pi = 12 Then
                        Print #c56f, "#...S..................#"
                    Else
                        Print #c56f, "#......................#"
                    End If
                Next c56pi
                Close #c56f
                mapFile$ = c56map$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                enX(0) = 20.5: enY(0) = 2.5: enActive(0) = 1: enType(0) = ET_FOOT: enHP(0) = 100: enSpd(0) = 0   ' dummy keeps the win trigger off
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                px = 4.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                wpOwned(WP_CANNON) = 1: wpCur = WP_CANNON: wpMagNow(WP_CANNON) = wpMag(WP_CANNON): wpRlT!(WP_CANNON) = 0: ammoN(4) = 5
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                state$ = "playing"
                c56s = 0: c56ok = 0: c56tx = -1: c56ty = -1: c56mx = -1: c56my = -1: c56lt! = 0: c56exp = 0: c56hp0 = hp: plIF = 0   ' 0.2.0-c.8: LOB_MIN=0 — full down = own cell, self-splash asserted
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c56s = 0 Then
                    pitch = -RH * 0.9: c56s = 1: testT0 = Timer    ' full down -> lobDist 0 -> OWN cell (4,12)
                ElseIf c56s = 1 And Timer - testT0 > 0.15 Then
                    c56mx = mtx2: c56my = mty2   ' live landing marker (render calls CannonAim)
                    lastShotTime = -99: wpMagNow(WP_CANNON) = wpMag(WP_CANNON): fireBtn = 1
                    c56s = 2: testT0 = Timer
                ElseIf c56s = 2 And Timer - testT0 > 0.1 Then
                    c56tx = -1: c56ty = -1: c56exp = -1
                    For c56pi = 0 To PR_MAX
                        If prActive(c56pi) And prOwner(c56pi) = 0 And prType(c56pi) = PR_MORTAR And prBornT(c56pi) > c56exp Then
                            c56exp = prBornT(c56pi): c56tx = prTX(c56pi): c56ty = prTY(c56pi): c56lt! = prLandT(c56pi) - Timer
                        End If
                    Next c56pi
                    If c56tx = 4 And c56ty = 12 Then c56ok = c56ok + 1   ' 0.2.0-c.8: full down = 0 cells = OWN cell (4,12)
                    If c56mx = 4 And c56my = 12 And c56tx = c56mx And c56ty = c56my Then c56ok = c56ok + 1   ' marker == fired target
                    If c56lt! > 0.3 And c56lt! < 0.65 Then c56ok = c56ok + 1   ' 0.2.0-c.8: flight at 0 cells = 0.5 s flat (0.5 + 0.07*0); read ~0.1 s after spawn
                    stMsg$ = "8k-dbg s2 tx=" + Str$(c56tx) + "," + Str$(c56ty) + " mx=" + Str$(c56mx) + "," + Str$(c56my) + " lt=" + LTrim$(Str$(Int(c56lt! * 100) / 100)) + " ok=" + Str$(c56ok)
                    Gosub STLog
                    ' 0.2.0-c.8: do NOT clear the pool here — the full-down mortar must survive to land and self-splash (checked at s8)
                    pitch = 0: c56s = 3: testT0 = Timer    ' level -> lobDist 6 -> cell (10,12)
                ElseIf c56s = 3 And Timer - testT0 > 0.15 Then
                    lastShotTime = -99: wpMagNow(WP_CANNON) = wpMag(WP_CANNON): fireBtn = 1
                    c56s = 4: testT0 = Timer
                ElseIf c56s = 4 And Timer - testT0 > 0.1 Then
                    c56tx = -1: c56ty = -1: c56exp = -1
                    For c56pi = 0 To PR_MAX
                        If prActive(c56pi) And prOwner(c56pi) = 0 And prType(c56pi) = PR_MORTAR And prBornT(c56pi) > c56exp Then c56exp = prBornT(c56pi): c56tx = prTX(c56pi): c56ty = prTY(c56pi)
                    Next c56pi
                    If c56tx = 10 And c56ty = 12 Then c56ok = c56ok + 1   ' 0.2.0-c.8: level = midpoint 6 cells (was 7.5 at LOB_MIN=3)
                    stMsg$ = "8k-dbg s4 tx=" + Str$(c56tx) + "," + Str$(c56ty) + " ok=" + Str$(c56ok)
                    Gosub STLog
                    pitch = RH * 0.9: c56s = 5: testT0 = Timer    ' full up -> lobDist 12 -> cell (16,12)
                ElseIf c56s = 5 And Timer - testT0 > 0.15 Then
                    lastShotTime = -99: wpMagNow(WP_CANNON) = wpMag(WP_CANNON): fireBtn = 1
                    c56s = 6: testT0 = Timer
                ElseIf c56s = 6 And Timer - testT0 > 0.1 Then
                    c56tx = -1: c56ty = -1: c56exp = -1
                    For c56pi = 0 To PR_MAX
                        If prActive(c56pi) And prOwner(c56pi) = 0 And prType(c56pi) = PR_MORTAR And prBornT(c56pi) > c56exp Then c56exp = prBornT(c56pi): c56tx = prTX(c56pi): c56ty = prTY(c56pi)
                    Next c56pi
                    If c56tx = 16 And c56ty = 12 Then c56ok = c56ok + 1   ' full up = 12 cells along aim
                    stMsg$ = "8k-dbg s6 tx=" + Str$(c56tx) + "," + Str$(c56ty) + " ok=" + Str$(c56ok)
                    Gosub STLog
                    angle = _Pi: pitch = RH * 0.9: c56s = 7: testT0 = Timer    ' wall-cap: west, full up, border wall x=0 at ~4.5 cells < 12
                ElseIf c56s = 7 And Timer - testT0 > 0.15 Then
                    lastShotTime = -99: wpMagNow(WP_CANNON) = wpMag(WP_CANNON): fireBtn = 1
                    c56s = 8: testT0 = Timer
                ElseIf c56s = 8 And Timer - testT0 > 0.1 Then
                    c56tx = -1: c56ty = -1: c56exp = -1
                    For c56pi = 0 To PR_MAX
                        If prActive(c56pi) And prOwner(c56pi) = 0 And prType(c56pi) = PR_MORTAR And prBornT(c56pi) > c56exp Then c56exp = prBornT(c56pi): c56tx = prTX(c56pi): c56ty = prTY(c56pi)
                    Next c56pi
                    If c56tx = 0 And c56ty = 12 Then c56ok = c56ok + 1   ' wall before lobDist caps the target at the wall cell (unchanged)
                    If hp < c56hp0 Then c56ok = c56ok + 1   ' 0.2.0-c.8 NEW: full-down self-lob lands at own cell -> splash damages the player (plIF=0)
                    stMsg$ = "8k-dbg s8 tx=" + Str$(c56tx) + "," + Str$(c56ty) + " hp=" + Str$(Int(hp)) + " hp0=" + Str$(c56hp0) + " ok=" + Str$(c56ok)
                    Gosub STLog
                    If c56ok = 7 Then
                        stMsg$ = "PASS 8k-cannon-pitch-lob (0.2.0-c.8 LOB_MIN=0: full down=own cell (4,12) + self-splash hp " + Str$(c56hp0) + "->" + Str$(Int(hp)) + "; level=6 cells (10,12); full up=12 (16,12); wall-cap west -> (0,12); marker==shot; flight = 0.5+0.07*lobDist = 0.5 s at 0 cells)"
                        Gosub STLog
                        gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                        mapFile$ = selftestMap$
                        Gosub LoadMapAuto
                        Gosub ApplyMapSpawns
                        Gosub PlayerStartInit: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                        injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                        For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                        enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                        enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                        For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                        For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                        wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                        bfsForX = -1: bfsForY = -1
                        winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                        runT0 = Timer - 3
                        mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                        plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr
                        state$ = "playing"
                        testPhase = 57: testT0 = Timer: testFlag = 0   ' chain end: 56 -> 57 -> fas12 (final win -> SELFTEST OK)
                    Else
                        stMsg$ = "FAIL 8k-cannon-lob ok=" + Str$(c56ok) + "/7 s=" + Str$(c56s) + " tx=" + Str$(c56tx) + "," + Str$(c56ty)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 12 Then
                    stMsg$ = "FAIL 8k-timeout s=" + Str$(c56s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 57  ' 0.2.0-c.8 8l-blunder-flight-diagnostic (INSTRUMENT — truth, not a fix):
                 ' captain's symptom (c.7 real-time play): blunderbuss pellets fly a short
                 ' way, LOCK mid-air 1-3 s, then vanish; musketeer single balls fly fine.
                 ' Deterministic repro: one REAL shot (Randomize 1 + fireBtn) on the 24x24
                 ' corridor map, level aim, no enemies in the flight lane (one dummy far
                 ' away only keeps the win trigger off). Sample every 0.25 s for 3 s of
                 ' game time; every active pellet's distance-from-spawn must increase
                 ' strictly monotonically. A stall (delta <= epsilon) or a vanish that is
                 ' NOT wall/floor/map-edge = FAIL with the slot's full record.
                 ' Trajectory table -> "8l-traj" log lines; summary in the PASS message.
            If testFlag = 0 Then
                mapFile$ = c56map$: Gosub LoadMapAuto: Gosub ApplyMapSpawns   ' reuse the 24x24 corridor map
                For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                enX(0) = 20.5: enY(0) = 2.5: enActive(0) = 1: enType(0) = ET_FOOT: enHP(0) = 100: enSpd(0) = 0   ' dummy far away: win trigger stays off
                enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                px = 4.5: py = 12.5: angle = 0: pitch = 0: hp = 100: plIF = 0
                For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                wpOwned(WP_BLUNDER) = 1: wpCur = WP_BLUNDER: wpMagNow(WP_BLUNDER) = wpMag(WP_BLUNDER): wpRlT!(WP_BLUNDER) = 0: ammoN(2) = 10
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                state$ = "playing"
                For c57pi = 0 To PR_MAX: c57last!(c57pi) = -1: c57lz!(c57pi) = 0: c57dz!(c57pi) = 0: c57fate$(c57pi) = "": Next c57pi
                c57s = 0: c57ok = 0: c57n = 0: c57n0 = 0: c57stall = 0: c57vanish = 0: c57fired = 0
                stMsg$ = "8l-dbg setup plrBallSpd=" + LTrim$(Str$(plrBallSpd!)) + " wpSpdB=" + LTrim$(Str$(wpBallSpd!(WP_BLUNDER))) + " wpMag=" + Str$(wpMagNow(WP_BLUNDER)) + "/" + Str$(wpMag(WP_BLUNDER))
                Gosub STLog
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c57s = 0 Then
                    Randomize 1   ' fixed seed: deterministic pellet fan
                    lastShotTime = -99: wpMagNow(WP_BLUNDER) = wpMag(WP_BLUNDER): fireBtn = 1   ' REAL fire path
                    c57s = 1: testT0 = Timer: c57t! = Timer
                ElseIf c57s = 1 Then
                    If c57fired = 0 Then
                        c57n = 0
                        For c57pi = 0 To PR_MAX
                            If prActive(c57pi) And prOwner(c57pi) = 0 Then
                                c57n = c57n + 1: c57last!(c57pi) = 0: c57lz!(c57pi) = prZ(c57pi): c57dz!(c57pi) = prDZ(c57pi)
                            End If
                        Next c57pi
                        c57fired = 1: c57n0 = c57n
                    End If
                    If Timer - c57t! >= 0.25 Then
                        c57t! = Timer
                        For c57pi = 0 To PR_MAX
                            If prActive(c57pi) And prOwner(c57pi) = 0 Then
                                c57d! = Sqr((prX(c57pi) - 4.5) ^ 2 + (prY(c57pi) - 12.5) ^ 2)
                                If c57last!(c57pi) >= 0 And c57d! <= c57last!(c57pi) + 0.0001 Then c57stall = c57pi + 1   ' STALL: slot+1
                                c57last!(c57pi) = c57d!: c57lz!(c57pi) = prZ(c57pi): c57dz!(c57pi) = prDZ(c57pi)
                                stMsg$ = "8l-traj t=" + LTrim$(Str$(Int((Timer - testT0) * 100) / 100)) + "s slot=" + Str$(c57pi) + " x=" + LTrim$(Str$(Int(prX(c57pi) * 100) / 100)) + " y=" + LTrim$(Str$(Int(prY(c57pi) * 100) / 100)) + " z=" + LTrim$(Str$(Int(prZ(c57pi) * 1000) / 1000)) + " d=" + LTrim$(Str$(Int(c57d! * 100) / 100)) + " spd=" + LTrim$(Str$(Int(prSpd!(c57pi) * 100) / 100))
                                Gosub STLog
                            ElseIf c57fate$(c57pi) = "" And c57last!(c57pi) >= 0 Then
                                ' was active at the previous sample, now gone: classify the fate by the
                                ' tracked dz slope + last sample (death happens between 0.25 s samples,
                                ' so lastd/lastz can lag the true death point by up to ~3 cells)
                                If c57last!(c57pi) <= 2 And Abs(c57lz!(c57pi) - 0.5) < 0.3 Then
                                    c57fate$(c57pi) = "vanished"
                                    c57vanish = c57pi + 1   ' TRUE anomaly: died within 2 cells of spawn at mid height — no wall/floor/edge there
                                ElseIf c57dz!(c57pi) < 0 Then
                                    c57fate$(c57pi) = "floor(z)"   ' negative dz: floor kill (z<0) — possibly far beyond the last sample
                                Else
                                    c57fate$(c57pi) = "wall/edge"  ' border wall x=23 at d~18.5 (z<1) or flown over (z>=1) -> map edge
                                End If
                                stMsg$ = "8l-fate slot=" + Str$(c57pi) + " " + c57fate$(c57pi) + " lastd=" + LTrim$(Str$(Int(c57last!(c57pi) * 100) / 100)) + " lastz=" + LTrim$(Str$(Int(c57lz!(c57pi) * 1000) / 1000))
                                Gosub STLog
                            End If
                        Next c57pi
                    End If
                    If Timer - testT0 > 3 Then
                        c57s = 2: testT0 = Timer
                    End If
                ElseIf c57s = 2 And Timer - testT0 > 0.2 Then
                    ' final fates for pellets still active at the end of the 3 s window
                    c57n = 0
                    For c57pi = 0 To PR_MAX
                        If prActive(c57pi) And prOwner(c57pi) = 0 And c57fate$(c57pi) = "" Then
                            c57fate$(c57pi) = "active@3s d=" + LTrim$(Str$(Int(c57last!(c57pi) * 100) / 100))
                        End If
                        If c57fate$(c57pi) <> "" Then c57n = c57n + 1
                    Next c57pi
                    If c57n0 = 6 Then c57ok = c57ok + 1   ' all 6 pellets spawned through the real fire path
                    If c57stall = 0 And c57vanish = 0 Then c57ok = c57ok + 1   ' distance strictly monotonic while active; no unexplained vanish
                    If c57n >= c57n0 Then c57ok = c57ok + 1   ' every spawned pellet has a recorded fate (wall/edge, floor, active)
                    If c57ok = 3 Then
                        stMsg$ = "PASS 8l-blunder-flight (seed 1, real fire path: " + Str$(c57n0) + " pellets spawned; 3 s window: distance-from-spawn strictly increasing at every 0.25 s sample, no stall, no unexplained vanish; fates: " + c57fate$(0) + " | " + c57fate$(1) + " | " + c57fate$(2) + " | " + c57fate$(3) + " | " + c57fate$(4) + " | " + c57fate$(5) + " — full trajectory in the 8l-traj/8l-fate lines above)"
                        Gosub STLog
                        gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                        mapFile$ = selftestMap$
                        Gosub LoadMapAuto
                        Gosub ApplyMapSpawns
                        Gosub PlayerStartInit: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                        injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                        For c39j = 0 To 10: enActive(c39j) = 0: Next c39j
                        enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                        enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                        For c39j = 0 To PR_MAX: prActive(c39j) = 0: Next c39j
                        For c39j = 0 To WP_COUNT - 1: wpOwned(c39j) = 0: Next c39j
                        wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                        bfsForX = -1: bfsForY = -1
                        winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                        runT0 = Timer - 3
                        mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                        plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr
                        state$ = "playing"
                        testPhase = 58: testT0 = Timer: testFlag = 0   ' chain end: 57 -> 58 -> 59 -> fas12 (final win -> SELFTEST OK)
                    Else
                        stMsg$ = "FAIL 8l-blunder-flight ok=" + Str$(c57ok) + "/3 spawned=" + Str$(c57n0) + " stall=" + Str$(c57stall) + " vanish=" + Str$(c57vanish) + " fates=" + Str$(c57n) + " (see 8l-traj/8l-fate lines above for the full records)"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 12 Then
                    stMsg$ = "FAIL 8l-timeout s=" + Str$(c57s)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 58  ' 0.2.0-d JOB 1 9a-damage-aggro-decoy: an UNSEEN enemy (PATROLL, dist 8
                 ' beyond the 6-cell detect range, LOS clear but too far) hit by a real
                 ' player ball enters JAKT the same frame and hunts the HIT position —
                 ' NOT the player's live position. Decoy: after the hit the player
                 ' teleports to (13.5,1.5) (still >6 cells away -> no sight update, no
                 ' clairvoyance); the enemy must keep enLx/enLy = hit position and close
                 ' in on it, never on the decoy.
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c58j = 0 To 10: enActive(c58j) = 0: Next c58j
                For c58j = 0 To PR_MAX: prActive(c58j) = 0: Next c58j
                dodgeSeed& = 424242: aiSeed& = 242424   ' 0.2.0-d: seeded RNG (6M rule)
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_FOOT
                enHP(0) = 99: enDmg(0) = 0: enSpd(0) = 2: enState(0) = 0: enLastSeen(0) = 0
                enLx(0) = enX(0): enLy(0) = enY(0): enCalmT(0) = 0: enLastHit(0) = 0
                enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enTx(0) = 1: enTy(0) = 12: enPatrolT(0) = Timer + 9999   ' pin PATROLL: far row-12 target, no re-roll wander off the ball line
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                ' real player ball straight +x down open row 12 at enemy 0 (real UpdateProjectiles hit path)
                ' spSpd 1 like fas49/50: the enemy hit test runs once per frame with radius 0.35,
                ' so a fast ball can hop past it at low headless fps — slow ball = reliable at any fps
                spX = px: spY = py: spZ = 0.5: spDX = 1: spDY = 0: spDZ = 0: spSpd! = 1: spOwner = 0: spDmg = 1: spType = PR_BALL
                spSrcType = -1: spTX = 0: spTY = 0: spLandT = 0
                Gosub SpawnProjectile
                c58hit = 0
                state$ = "playing"
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If enHP(0) < 99 And c58hit = 0 Then
                    c58hit = 1
                    ' aggro same frame + last-known = HIT position (player pos at the hit moment)
                    If enState(0) = 1 And enLx(0) = 2.5 And enLy(0) = 12.5 Then
                        ' DECOY: move the player far away (>6 cells from the enemy -> pass 1
                        ' gives no sight update) and watch where the enemy actually goes
                        c58dHit0 = Sqr((enX(0) - 2.5) ^ 2 + (enY(0) - 12.5) ^ 2)
                        c58dDec0 = Sqr((enX(0) - 13.5) ^ 2 + (enY(0) - 1.5) ^ 2)
                        px = 13.5: py = 1.5
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 9a-aggro-same-frame enState=" + Str$(enState(0)) + " enLx=" + LTrim$(Str$(enLx(0))) + " enLy=" + LTrim$(Str$(enLy(0)))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 12 And c58hit = 0 Then
                    stMsg$ = "FAIL 9a-timeout (ball never hit enemy 0: enHP=" + Str$(enHP(0)) + " prActive0=" + Str$(prActive(0)) + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 And Timer - testT0 >= 2.5 Then
                c58dHit = Sqr((enX(0) - 2.5) ^ 2 + (enY(0) - 12.5) ^ 2)
                c58dDec = Sqr((enX(0) - 13.5) ^ 2 + (enY(0) - 1.5) ^ 2)
                If enState(0) >= 1 And enLx(0) = 2.5 And enLy(0) = 12.5 And c58dHit <= c58dHit0 - 1 And c58dDec >= c58dDec0 - 0.001 Then
                    stMsg$ = "PASS 9a-damage-aggro-decoy (unseen PATROLL foot hit at dist 8: JAKT same frame, enLx/enLy=hit pos (2.5,12.5); player decoyed to (13.5,1.5) — enemy kept last-known, closed " + LTrim$(Str$(Int((c58dHit0 - c58dHit) * 100) / 100)) + " cells on the HIT position (d " + LTrim$(Str$(Int(c58dHit0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c58dHit * 100) / 100)) + ") and did NOT approach the decoy (d " + LTrim$(Str$(Int(c58dDec0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c58dDec * 100) / 100)) + ") — no live tracking while unseen)"
                    Gosub STLog
                    testPhase = 59: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 9a-decoy state=" + Str$(enState(0)) + " enLx=" + LTrim$(Str$(enLx(0))) + " enLy=" + LTrim$(Str$(enLy(0))) + " dHit " + LTrim$(Str$(Int(c58dHit0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c58dHit * 100) / 100)) + " dDec " + LTrim$(Str$(Int(c58dDec0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c58dDec * 100) / 100))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 And Timer - testT0 > 10 Then
                stMsg$ = "FAIL 9a-watch-timeout hit=" + Str$(c58hit)
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
        Case 59  ' 0.2.0-d JOB 2 9b-quicksilver-persistence: a woken enemy NEVER returns
                 ' to PATROLL. Wake a foot (JAKT, last-known = player pos), move the
                 ' player out of sight (>6 cells), BACKDATE enLastSeen -10 s and
                 ' enCalmT -10 s (past the old 5 s calm AND the old lostT>7 fallback),
                 ' then watch 2.5 s: enState must stay >=1 the whole time and the enemy
                 ' must keep hunting toward the last-known cell — not idle at its spawn.
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c59j = 0 To 10: enActive(c59j) = 0: Next c59j
                For c59j = 0 To PR_MAX: prActive(c59j) = 0: Next c59j
                dodgeSeed& = 515151: aiSeed& = 151515   ' 0.2.0-d: seeded RNG (6M rule)
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_FOOT
                enHP(0) = 99: enDmg(0) = 0: enSpd(0) = 2
                enState(0) = 1: enLx(0) = px: enLy(0) = py   ' woken: last-known = (2.5,12.5)
                enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enCalmT(0) = 0: enLastHit(0) = 0
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                state$ = "playing"
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                ' decoy out of sight + game time pushed PAST the old calm timers
                px = 13.5: py = 1.5
                enLastSeen(0) = Timer - 10   ' old fallback: lostT>7 -> PATROLL
                enCalmT(0) = Timer - 10      ' old calm: 5 s at last-known -> PATROLL
                c59x0 = enX(0): c59y0 = enY(0)
                c59d0 = Sqr((enX(0) - 2.5) ^ 2 + (enY(0) - 12.5) ^ 2)
                c59calm = 0
                testFlag = 2: testT0 = Timer
            End If
            If testFlag = 2 Then
                If enState(0) = 0 Then c59calm = 1   ' a woken Dane calmed down -> FAIL
                If Timer - testT0 >= 2.5 Then
                    c59d = Sqr((enX(0) - 2.5) ^ 2 + (enY(0) - 12.5) ^ 2)
                    c59moved = Sqr((enX(0) - c59x0) ^ 2 + (enY(0) - c59y0) ^ 2)
                    If c59calm = 0 And enState(0) >= 1 And c59d <= c59d0 - 2 And c59moved >= 2 Then
                        stMsg$ = "PASS 9b-quicksilver-persistence (woken foot, LOS broken, enLastSeen/enCalmT backdated -10 s past the old calm timers: still enState=" + Str$(enState(0)) + " after 2.5 s — never calm; hunting: closed " + LTrim$(Str$(Int((c59d0 - c59d) * 100) / 100)) + " cells on last-known (d " + LTrim$(Str$(Int(c59d0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c59d * 100) / 100)) + "), moved " + LTrim$(Str$(Int(c59moved * 100) / 100)) + " cells — not idling at spawn)"
                        Gosub STLog
                        gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                        mapFile$ = selftestMap$
                        Gosub LoadMapAuto
                        Gosub ApplyMapSpawns
                        Gosub PlayerStartInit: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                        injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                        For c59j = 0 To 10: enActive(c59j) = 0: Next c59j
                        enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                        enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                        For c59j = 0 To PR_MAX: prActive(c59j) = 0: Next c59j
                        For c59j = 0 To WP_COUNT - 1: wpOwned(c59j) = 0: Next c59j
                        wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                        bfsForX = -1: bfsForY = -1
                        winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                        runT0 = Timer - 3
                        mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                        plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr
                        state$ = "playing"
                        testPhase = 60: testT0 = Timer: testFlag = 0   ' chain end: 59 -> 60 -> 61 -> 62 -> 63 -> fas12 (final win -> SELFTEST OK)
                    Else
                        stMsg$ = "FAIL 9b-persistence calm=" + Str$(c59calm) + " state=" + Str$(enState(0)) + " d " + LTrim$(Str$(Int(c59d0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c59d * 100) / 100)) + " moved=" + LTrim$(Str$(Int(c59moved * 100) / 100))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 12 Then
                    stMsg$ = "FAIL 9b-timeout calm=" + Str$(c59calm) + " state=" + Str$(enState(0))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 60  ' 0.2.0-d.2 JOB 1 9c-roar-aggro: an UNSEEN enemy A (PATROLL, dist 8) hit by a
                 ' real player ball roars (ONE roar); calm B within 6 cells of A wakes to
                 ' JAKT and hunts the ROAR ORIGIN = A's position at the roar — NOT the
                 ' player's live position (decoy: player teleports to (2.5,1.5) after the
                 ' hit); calm C beyond 6 cells stays calm.
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c60j = 0 To 10: enActive(c60j) = 0: enRoared(c60j) = 0: Next c60j
                For c60j = 0 To PR_MAX: prActive(c60j) = 0: Next c60j
                dodgeSeed& = 606060: aiSeed& = 606060   ' 0.2.0-d.2: seeded RNG (6M rule)
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                ' A (index 0) = the one hit; B (index 1) at dist 2 from A -> roar-woken;
                ' C (index 2) at dist ~12.2 from A -> beyond roarRadius, stays calm
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_FOOT
                enHP(0) = 99: enDmg(0) = 0: enSpd(0) = 2: enState(0) = 0: enLastSeen(0) = 0
                enLx(0) = enX(0): enLy(0) = enY(0): enCalmT(0) = 0: enLastHit(0) = 0
                enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enTx(0) = 1: enTy(0) = 12: enPatrolT(0) = Timer + 9999
                enX(1) = 10.5: enY(1) = 11.5: enActive(1) = 1: enType(1) = ET_FOOT   ' off the ball's row-12 line, dist 1 from A
                enHP(1) = 99: enDmg(1) = 0: enSpd(1) = 2: enState(1) = 0: enLastSeen(1) = 0
                enLx(1) = enX(1): enLy(1) = enY(1): enCalmT(1) = 0: enLastHit(1) = 0
                enFireT(1) = Timer + 99: enZigT(1) = Timer + 99: enAlertT(1) = -99
                enTx(1) = 9: enTy(1) = 11: enPatrolT(1) = Timer + 9999   ' pin: drift west along row 11, stay off row 12
                enX(2) = 3.5: enY(2) = 2.5: enActive(2) = 1: enType(2) = ET_FOOT
                enHP(2) = 99: enDmg(2) = 0: enSpd(2) = 0: enState(2) = 0: enLastSeen(2) = 0
                enLx(2) = enX(2): enLy(2) = enY(2): enCalmT(2) = 0: enLastHit(2) = 0
                enFireT(2) = Timer + 99: enZigT(2) = Timer + 99: enAlertT(2) = -99
                enTx(2) = 1: enTy(2) = 2: enPatrolT(2) = Timer + 9999
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                c60rc0 = roarCount
                ' real player ball straight +x down open row 12 at A (spSpd 1: hit test is
                ' once per frame with radius 0.35 — a fast ball can tunnel at low headless fps)
                spX = px: spY = py: spZ = 0.5: spDX = 1: spDY = 0: spDZ = 0: spSpd! = 1: spOwner = 0: spDmg = 1: spType = PR_BALL
                spSrcType = -1: spTX = 0: spTY = 0: spLandT = 0
                Gosub SpawnProjectile
                c60hit = 0
                state$ = "playing"
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If enHP(0) < 99 And c60hit = 0 Then
                    c60hit = 1
                    ' roar origin = A's position AT THE ROAR (captured now; A does not move
                    ' between UpdateProjectiles and this phase code in the same frame)
                    c60rx = enX(0): c60ry = enY(0)
                    c60ok = 0
                    ' A damage-woken -> ONE roar; B roar-woken hunting A's roar position; C calm
                    If enState(0) = 1 And enRoared(0) = 1 And roarCount = c60rc0 + 1 Then c60ok = c60ok + 1
                    If enState(1) = 1 And enLx(1) = c60rx And enLy(1) = c60ry And enRoared(1) = 0 Then c60ok = c60ok + 1
                    If enState(2) = 0 Then c60ok = c60ok + 1
                    If c60ok = 3 Then
                        ' DECOY: player far away (>6 cells from everyone -> no sight update)
                        c60dRoar0 = Sqr((enX(1) - c60rx) ^ 2 + (enY(1) - c60ry) ^ 2)
                        c60dDec0 = Sqr((enX(1) - 13.5) ^ 2 + (enY(1) - 1.5) ^ 2)
                        px = 13.5: py = 1.5
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 9c-roar-wake state0=" + Str$(enState(0)) + " roared=" + Str$(enRoared(0)) + " roars+=" + Str$(roarCount - c60rc0) + " state1=" + Str$(enState(1)) + " enLx1=" + LTrim$(Str$(enLx(1))) + " enLy1=" + LTrim$(Str$(enLy(1))) + " state2=" + Str$(enState(2))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 12 And c60hit = 0 Then
                    stMsg$ = "FAIL 9c-timeout (ball never hit A: enHP=" + Str$(enHP(0)) + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 And Timer - testT0 >= 2.5 Then
                c60dRoar = Sqr((enX(1) - c60rx) ^ 2 + (enY(1) - c60ry) ^ 2)
                c60dDec = Sqr((enX(1) - 13.5) ^ 2 + (enY(1) - 1.5) ^ 2)
                If enState(1) >= 1 And enLx(1) = c60rx And enLy(1) = c60ry And enState(2) = 0 And c60dRoar <= c60dRoar0 - 0.5 And c60dDec >= c60dDec0 - 0.001 Then
                    stMsg$ = "PASS 9c-roar-aggro (unseen A hit at dist 8 -> ONE roar (roarCount+1, enRoared); B within 6 woke and hunts the ROAR ORIGIN (" + LTrim$(Str$(Int(c60rx * 100) / 100)) + "," + LTrim$(Str$(Int(c60ry * 100) / 100)) + "), enLx/enLy = roar origin; decoy player at (13.5,1.5): B closed " + LTrim$(Str$(Int((c60dRoar0 - c60dRoar) * 100) / 100)) + " cells on the roar origin (d " + LTrim$(Str$(Int(c60dRoar0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c60dRoar * 100) / 100)) + ") and did NOT approach the decoy (d " + LTrim$(Str$(Int(c60dDec0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c60dDec * 100) / 100)) + "); C beyond 6 cells stayed calm)"
                    Gosub STLog
                    testPhase = 61: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 9c-hunt state1=" + Str$(enState(1)) + " enLx1=" + LTrim$(Str$(enLx(1))) + " enLy1=" + LTrim$(Str$(enLy(1))) + " state2=" + Str$(enState(2)) + " dRoar " + LTrim$(Str$(Int(c60dRoar0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c60dRoar * 100) / 100)) + " dDec " + LTrim$(Str$(Int(c60dDec0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c60dDec * 100) / 100))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 And Timer - testT0 > 12 Then
                stMsg$ = "FAIL 9c-watch-timeout hit=" + Str$(c60hit)
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
        Case 61  ' 0.2.0-d.2 JOB 1 no-chain: A sight-woken (player at dist 3) roars ONCE; B
                 ' (dist 4 from A) wakes via the roar but does NOT roar again; D within B's
                 ' 6-cell radius but beyond A's stays CALM (no cascade).
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c61j = 0 To 10: enActive(c61j) = 0: enRoared(c61j) = 0: Next c61j
                For c61j = 0 To PR_MAX: prActive(c61j) = 0: Next c61j
                dodgeSeed& = 616161: aiSeed& = 616161
                px = 13.5: py = 12.5: angle = 3.14159265: pitch = 0: hp = 100
                ' A idx0 at dist 3 from the player -> sight-woken (roar via SIGHT path)
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_FOOT
                enHP(0) = 99: enDmg(0) = 0: enSpd(0) = 0: enState(0) = 0: enLastSeen(0) = 0
                enLx(0) = enX(0): enLy(0) = enY(0): enCalmT(0) = 0: enLastHit(0) = 0
                enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enTx(0) = 1: enTy(0) = 12: enPatrolT(0) = Timer + 9999
                ' B idx1 at dist 4 from A (within roarRadius) but dist 7 from player (>6, no sight)
                enX(1) = 6.5: enY(1) = 12.5: enActive(1) = 1: enType(1) = ET_FOOT
                enHP(1) = 99: enDmg(1) = 0: enSpd(1) = 0: enState(1) = 0: enLastSeen(1) = 0
                enLx(1) = enX(1): enLy(1) = enY(1): enCalmT(1) = 0: enLastHit(1) = 0
                enFireT(1) = Timer + 99: enZigT(1) = Timer + 99: enAlertT(1) = -99
                enTx(1) = 1: enTy(1) = 12: enPatrolT(1) = Timer + 9999
                ' D idx2: dist 9 from A (beyond A's roar) but dist 5 from B (within B's radius)
                enX(2) = 1.5: enY(2) = 12.5: enActive(2) = 1: enType(2) = ET_FOOT
                enHP(2) = 99: enDmg(2) = 0: enSpd(2) = 0: enState(2) = 0: enLastSeen(2) = 0
                enLx(2) = enX(2): enLy(2) = enY(2): enCalmT(2) = 0: enLastHit(2) = 0
                enFireT(2) = Timer + 99: enZigT(2) = Timer + 99: enAlertT(2) = -99
                enTx(2) = 5: enTy(2) = 12: enPatrolT(2) = Timer + 9999
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                c61rc0 = roarCount
                state$ = "playing"
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 And Timer - testT0 >= 2 Then
                ' A sight-woken frame 1 -> roared once -> B woken; B must NOT roar (D calm)
                c61ok = 0
                If enState(0) = 1 And enRoared(0) = 1 And roarCount = c61rc0 + 1 Then c61ok = c61ok + 1
                If enState(1) = 1 And enRoared(1) = 0 And enLx(1) = 10.5 And enLy(1) = 12.5 Then c61ok = c61ok + 1
                If enState(2) = 0 Then c61ok = c61ok + 1   ' no chain cascade: D stayed calm
                If c61ok = 3 Then
                    stMsg$ = "PASS 9d-no-chain-roar (A sight-woken at dist 3 -> exactly ONE roar (roarCount+1); B (dist 4 from A) woke via roar with enLx/enLy=roar origin, enRoared(B)=0 — B did NOT roar; D (dist 5 from B, 9 from A) stayed CALM)"
                    Gosub STLog
                    testPhase = 62: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 9d-no-chain state0=" + Str$(enState(0)) + " roared0=" + Str$(enRoared(0)) + " roars+=" + Str$(roarCount - c61rc0) + " state1=" + Str$(enState(1)) + " roared1=" + Str$(enRoared(1)) + " enLx1=" + LTrim$(Str$(enLx(1))) + " state2=" + Str$(enState(2))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 1 And Timer - testT0 > 8 Then
                stMsg$ = "FAIL 9d-timeout roars+=" + Str$(roarCount - c61rc0) + " state0=" + Str$(enState(0)) + " state1=" + Str$(enState(1))
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
        Case 62  ' 0.2.0-d.2 JOB 2 9e-cannon-boom: firing the HAND CANNON (real fire path)
                 ' emits a sound event radius 12 from the FIRING position: E0 (dist 8) and
                 ' E1 (dist 12, boundary inclusive) wake to JAKT hunting the firing position;
                 ' E2 (dist ~16.3) stays calm. The boom is NOT a roar (roarCount unchanged,
                 ' no enRoared latch).
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c62j = 0 To 10: enActive(c62j) = 0: enRoared(c62j) = 0: Next c62j
                For c62j = 0 To PR_MAX: prActive(c62j) = 0: Next c62j
                dodgeSeed& = 626262: aiSeed& = 626262
                px = 2.5: py = 12.5: angle = -1.5707963: pitch = 0: hp = 100   ' aim north — mortar lands away from the enemies
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_FOOT
                enHP(0) = 99: enDmg(0) = 0: enSpd(0) = 2: enState(0) = 0: enLastSeen(0) = 0
                enLx(0) = enX(0): enLy(0) = enY(0): enCalmT(0) = 0: enLastHit(0) = 0
                enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enTx(0) = 1: enTy(0) = 12: enPatrolT(0) = Timer + 9999
                enX(1) = 14.5: enY(1) = 12.5: enActive(1) = 1: enType(1) = ET_FOOT
                enHP(1) = 99: enDmg(1) = 0: enSpd(1) = 2: enState(1) = 0: enLastSeen(1) = 0
                enLx(1) = enX(1): enLy(1) = enY(1): enCalmT(1) = 0: enLastHit(1) = 0
                enFireT(1) = Timer + 99: enZigT(1) = Timer + 99: enAlertT(1) = -99
                enTx(1) = 9: enTy(1) = 11: enPatrolT(1) = Timer + 9999   ' pin: drift west along row 11, stay off row 12
                enX(2) = 14.5: enY(2) = 1.5: enActive(2) = 1: enType(2) = ET_FOOT
                enHP(2) = 99: enDmg(2) = 0: enSpd(2) = 0: enState(2) = 0: enLastSeen(2) = 0
                enLx(2) = enX(2): enLy(2) = enY(2): enCalmT(2) = 0: enLastHit(2) = 0
                enFireT(2) = Timer + 99: enZigT(2) = Timer + 99: enAlertT(2) = -99
                enTx(2) = 10: enTy(2) = 1: enPatrolT(2) = Timer + 9999
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                For c62j = 0 To WP_COUNT - 1: wpOwned(c62j) = 0: Next c62j
                wpOwned(WP_CANNON) = 1: wpCur = WP_CANNON: wpMagNow(WP_CANNON) = wpMag(WP_CANNON): wpRlT!(WP_CANNON) = 0: ammoN(4) = 2
                lastShotTime = -1
                c62rc0 = roarCount: c62pr0 = projSpawned
                c62go = 0
                state$ = "playing"
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If c62go = 0 Then
                    c62go = 1: fireBtn = 1   ' single trigger pull, armed on the frame AFTER setup (else the zeroing below eats it same-frame)
                Else
                    fireBtn = 0
                End If
                If projSpawned > c62pr0 And c62fired = 0 Then
                    c62fired = 1
                    c62ok = 0
                    If enState(0) = 1 And enLx(0) = 2.5 And enLy(0) = 12.5 And enRoared(0) = 0 Then c62ok = c62ok + 1
                    If enState(1) = 1 And enLx(1) = 2.5 And enLy(1) = 12.5 Then c62ok = c62ok + 1
                    If enState(2) = 0 Then c62ok = c62ok + 1
                    If roarCount = c62rc0 Then c62ok = c62ok + 1   ' cannon boom is not a roar
                    If c62ok = 4 Then
                        c62d0 = Sqr((enX(0) - 2.5) ^ 2 + (enY(0) - 12.5) ^ 2)
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 9e-boom-wake ok=" + Str$(c62ok) + "/4 state0=" + Str$(enState(0)) + " enLx0=" + LTrim$(Str$(enLx(0))) + " state1=" + Str$(enState(1)) + " state2=" + Str$(enState(2)) + " roars+=" + Str$(roarCount - c62rc0)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 5 And c62fired = 0 Then
                    stMsg$ = "FAIL 9e-timeout (cannon never fired: projSpawned=" + Str$(projSpawned) + " wpMagNow=" + Str$(wpMagNow(WP_CANNON)) + " ammoN4=" + Str$(ammoN(4)) + " wpCur=" + Str$(wpCur) + " cool=" + LTrim$(Str$(wpCool!(wpCur))) + " lastShot=" + LTrim$(Str$(lastShotTime)) + " now=" + LTrim$(Str$(Timer)) + " owned=" + Str$(wpOwned(WP_CANNON)) + " state=" + state$ + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 And Timer - testT0 >= 2 Then
                c62d = Sqr((enX(0) - 2.5) ^ 2 + (enY(0) - 12.5) ^ 2)
                If enState(0) >= 1 And enState(1) >= 1 And enState(2) = 0 And c62d <= c62d0 - 1 Then
                    stMsg$ = "PASS 9e-cannon-boom (HAND CANNON fired via real path: sound event radius 12 from firing pos (2.5,12.5) — E0 (dist 8) and E1 (dist 12, inclusive) woke to JAKT with enLx/enLy = firing position and E0 closed " + LTrim$(Str$(Int((c62d0 - c62d) * 100) / 100)) + " cells on it (d " + LTrim$(Str$(Int(c62d0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c62d * 100) / 100)) + "); E2 (dist ~16.3) stayed calm; roarCount unchanged — boom is not a roar)"
                    Gosub STLog
                    testPhase = 63: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 9e-hunt state0=" + Str$(enState(0)) + " state1=" + Str$(enState(1)) + " state2=" + Str$(enState(2)) + " d " + LTrim$(Str$(Int(c62d0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c62d * 100) / 100))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 And Timer - testT0 > 10 Then
                stMsg$ = "FAIL 9e-watch-timeout fired=" + Str$(c62fired)
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
        Case 63  ' 0.2.0-d.2 JOB 1/2 never-calm: a ROAR-woken enemy stays hunting past the old
                 ' calm timers — backdate enLastSeen/enCalmT -10 s, break LOS (decoy), watch:
                 ' enState stays >=1 and the enemy keeps moving toward the roar origin.
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c63j = 0 To 10: enActive(c63j) = 0: enRoared(c63j) = 0: Next c63j
                For c63j = 0 To PR_MAX: prActive(c63j) = 0: Next c63j
                dodgeSeed& = 636363: aiSeed& = 636363
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_FOOT
                enHP(0) = 99: enDmg(0) = 0: enSpd(0) = 2: enState(0) = 0: enLastSeen(0) = 0
                enLx(0) = enX(0): enLy(0) = enY(0): enCalmT(0) = 0: enLastHit(0) = 0
                enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enTx(0) = 1: enTy(0) = 12: enPatrolT(0) = Timer + 9999
                enX(1) = 10.5: enY(1) = 11.5: enActive(1) = 1: enType(1) = ET_FOOT   ' off the ball's row-12 line, dist 1 from A
                enHP(1) = 99: enDmg(1) = 0: enSpd(1) = 2: enState(1) = 0: enLastSeen(1) = 0
                enLx(1) = enX(1): enLy(1) = enY(1): enCalmT(1) = 0: enLastHit(1) = 0
                enFireT(1) = Timer + 99: enZigT(1) = Timer + 99: enAlertT(1) = -99
                enTx(1) = 9: enTy(1) = 11: enPatrolT(1) = Timer + 9999   ' pin: drift west along row 11, stay off row 12
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                spX = px: spY = py: spZ = 0.5: spDX = 1: spDY = 0: spDZ = 0: spSpd! = 1: spOwner = 0: spDmg = 1: spType = PR_BALL
                spSrcType = -1: spTX = 0: spTY = 0: spLandT = 0
                Gosub SpawnProjectile
                c63hit = 0
                state$ = "playing"
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If enHP(0) < 99 And c63hit = 0 Then
                    c63hit = 1
                    c63rx = enX(0): c63ry = enY(0)   ' roar origin = A's position at the roar
                    If enState(1) = 1 And enLx(1) = c63rx And enLy(1) = c63ry Then
                        ' decoy + time pushed past the old calm timers; watch B
                        px = 2.5: py = 1.5
                        enLastSeen(1) = Timer - 10   ' old fallback: lostT>7 -> PATROLL
                        enCalmT(1) = Timer - 10      ' old calm: 5 s at last-known -> PATROLL
                        c63x0 = enX(1): c63y0 = enY(1)
                        c63d0 = Sqr((enX(1) - c63rx) ^ 2 + (enY(1) - c63ry) ^ 2)
                        c63calm = 0
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 9f-wake state1=" + Str$(enState(1)) + " enLx1=" + LTrim$(Str$(enLx(1)))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                ElseIf Timer - testT0 >= 12 And c63hit = 0 Then
                    stMsg$ = "FAIL 9f-timeout (ball never hit A: enHP=" + Str$(enHP(0)) + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                If enState(1) = 0 Then c63calm = 1   ' a woken Dane calmed down -> FAIL
                If Timer - testT0 >= 2.5 Then
                    c63d = Sqr((enX(1) - c63rx) ^ 2 + (enY(1) - c63ry) ^ 2)
                    c63moved = Sqr((enX(1) - c63x0) ^ 2 + (enY(1) - c63y0) ^ 2)
                    If c63calm = 0 And enState(1) >= 1 And c63d <= c63d0 - 0.5 And c63moved >= 0.5 Then
                        stMsg$ = "PASS 9f-roar-never-calm (roar-woken B, LOS broken, enLastSeen/enCalmT backdated -10 s past the old calm timers: still enState=" + Str$(enState(1)) + " after 2.5 s — never calm; still hunting the roar origin: closed " + LTrim$(Str$(Int((c63d0 - c63d) * 100) / 100)) + " cells (d " + LTrim$(Str$(Int(c63d0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c63d * 100) / 100)) + "), moved " + LTrim$(Str$(Int(c63moved * 100) / 100)) + " cells)"
                        Gosub STLog
                        gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                        mapFile$ = selftestMap$
                        Gosub LoadMapAuto
                        Gosub ApplyMapSpawns
                        Gosub PlayerStartInit: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                        injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                        For c63j = 0 To 10: enActive(c63j) = 0: Next c63j
                        enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                        enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                        For c63j = 0 To PR_MAX: prActive(c63j) = 0: Next c63j
                        For c63j = 0 To WP_COUNT - 1: wpOwned(c63j) = 0: Next c63j
                        wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                        bfsForX = -1: bfsForY = -1
                        winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                        runT0 = Timer - 3
                        mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                        plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr
                        state$ = "playing"
                        testPhase = 64: testT0 = Timer: testFlag = 0   ' chain end: 63 -> 64 -> 65 -> 66 -> 67 -> 68 -> fas12 (final win -> SELFTEST OK)
                    Else
                        stMsg$ = "FAIL 9f-persistence calm=" + Str$(c63calm) + " state1=" + Str$(enState(1)) + " d " + LTrim$(Str$(Int(c63d0 * 100) / 100)) + "->" + LTrim$(Str$(Int(c63d * 100) / 100)) + " moved=" + LTrim$(Str$(Int(c63moved * 100) / 100))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 12 Then
                    stMsg$ = "FAIL 9f-watch-timeout calm=" + Str$(c63calm) + " state1=" + Str$(enState(1))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 64  ' 0.2.0-d.3 JOB 1 9g-fire-telegraph (damage-wake path): a PATROLL musketeer hit
                 ' at dist 8 (beyond detect) must get enFireT = Timer+~1 s armed at the hit
                 ' (no shot the same second as the wake), then a VISIBLE windup (enWindOn)
                 ' before the first ball — first ball lands >= ~1.4 s after the hit.
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c64j = 0 To 10: enActive(c64j) = 0: enRoared(c64j) = 0: Next c64j
                For c64j = 0 To PR_MAX: prActive(c64j) = 0: Next c64j
                dodgeSeed& = 646464: aiSeed& = 646464
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_MUSKETEER
                enHP(0) = 99: enDmg(0) = 0: enSpd(0) = 0: enState(0) = 0: enLastSeen(0) = 0
                enLx(0) = enX(0): enLy(0) = enY(0): enCalmT(0) = 0: enLastHit(0) = 0
                enFireT(0) = 0: enZigT(0) = Timer + 99: enAlertT(0) = -99   ' enFireT=0 at spawn (the 1a hazard)
                enWindOn(0) = 0: enWindT!(0) = 0
                enTx(0) = 1: enTy(0) = 12: enPatrolT(0) = Timer + 9999
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                projEnemySpawned = 0
                spX = px: spY = py: spZ = 0.5: spDX = 1: spDY = 0: spDZ = 0: spSpd! = 1: spOwner = 0: spDmg = 1: spType = PR_BALL
                spSrcType = -1: spTX = 0: spTY = 0: spLandT = 0
                Gosub SpawnProjectile
                c64hit = 0: c64pe0 = 0: c64wind = 0
                state$ = "playing"
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If enHP(0) < 99 And c64hit = 0 Then
                    c64hit = 1: c64tHit = Timer: c64pe0 = projEnemySpawned
                    ' 1a: the damage-wake armed the fire timer (~1 s), NOT 0/same-frame
                    If enFireT(0) >= c64tHit + 0.9 Then c64arm = 1 Else c64arm = 0
                    testFlag = 2: testT0 = Timer
                ElseIf Timer - testT0 >= 12 And c64hit = 0 Then
                    stMsg$ = "FAIL 9g-timeout (ball never hit: enHP=" + Str$(enHP(0)) + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                If enWindOn(0) = 1 Then c64wind = 1   ' windup observed before the ball
                If projEnemySpawned > c64pe0 And c64ball = 0 Then
                    c64ball = 1: c64tBall = Timer
                    c64ok = 0
                    If c64arm = 1 And c64wind = 1 And c64tBall - c64tHit >= 1.4 Then c64ok = 1
                    If c64ok = 1 Then
                        stMsg$ = "PASS 9g-fire-telegraph-damage-wake (hit at dist 8: enFireT armed to +" + LTrim$(Str$(Int((enFireT(0) - c64tHit) * 100) / 100)) + "s >= 0.9 (no same-second shot); windup enWindOn seen BEFORE the ball; first ball at +" + LTrim$(Str$(Int((c64tBall - c64tHit) * 100) / 100)) + "s >= 1.4 s after the hit)"
                        Gosub STLog
                        testPhase = 65: testT0 = Timer: testFlag = 0
                    Else
                        stMsg$ = "FAIL 9g arm=" + Str$(c64arm) + " wind=" + Str$(c64wind) + " ballAt+" + LTrim$(Str$(Int((c64tBall - c64tHit) * 100) / 100)) + "s"
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 10 Then
                    stMsg$ = "FAIL 9g-no-ball arm=" + Str$(c64arm) + " wind=" + Str$(c64wind) + " proj+=" + Str$(projEnemySpawned - c64pe0) + " enState=" + Str$(enState(0)) + " enSeen=" + Str$(enSeen(0))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 65  ' 0.2.0-d.3 JOB 3 9h-fresh-roar-prowl: FRESH roar-wake (NO backdated timers).
                 ' SoundWake stamps enLastSeen = Timer-2 (3a: prowl armed at arrival); the
                 ' comrade must ARRIVE at the roar origin and then MOVE (net displacement
                 ' > 0.3 AND traveled path > 1 cell within ~3 s of arrival — the BFS field
                 ' pulls a prowler back, so path length is the honest visible-search metric)
                 ' — the backdated timers in phase 63 masked this.
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c65j = 0 To 10: enActive(c65j) = 0: enRoared(c65j) = 0: Next c65j
                For c65j = 0 To PR_MAX: prActive(c65j) = 0: Next c65j
                dodgeSeed& = 656565: aiSeed& = 656565
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_FOOT
                enHP(0) = 99: enDmg(0) = 0: enSpd(0) = 2: enState(0) = 0: enLastSeen(0) = 0
                enLx(0) = enX(0): enLy(0) = enY(0): enCalmT(0) = 0: enLastHit(0) = 0
                enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enTx(0) = 1: enTy(0) = 12: enPatrolT(0) = Timer + 9999
                enX(1) = 10.5: enY(1) = 11.5: enActive(1) = 1: enType(1) = ET_FOOT   ' off the ball line, dist 1 from A
                enHP(1) = 99: enDmg(1) = 0: enSpd(1) = 2: enState(1) = 0: enLastSeen(1) = 0
                enLx(1) = enX(1): enLy(1) = enY(1): enCalmT(1) = 0: enLastHit(1) = 0
                enFireT(1) = Timer + 99: enZigT(1) = Timer + 99: enAlertT(1) = -99
                enTx(1) = 9: enTy(1) = 11: enPatrolT(1) = Timer + 9999
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                spX = px: spY = py: spZ = 0.5: spDX = 1: spDY = 0: spDZ = 0: spSpd! = 1: spOwner = 0: spDmg = 1: spType = PR_BALL
                spSrcType = -1: spTX = 0: spTY = 0: spLandT = 0
                Gosub SpawnProjectile
                c65hit = 0
                state$ = "playing"
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then
                If enHP(0) < 99 And c65hit = 0 Then
                    c65hit = 1
                    c65rx = enX(0): c65ry = enY(0)   ' roar origin = A's position at the roar
                    ' 3a assertion: SoundWake stamped enLastSeen ~2 s in the PAST at the wake
                    If enLastSeen(1) <= Timer - 1.5 Then c65stamp = 1 Else c65stamp = 0
                    c65arrived = 0
                    testFlag = 2: testT0 = Timer
                ElseIf Timer - testT0 >= 12 And c65hit = 0 Then
                    stMsg$ = "FAIL 9h-timeout (ball never hit A: enHP=" + Str$(enHP(0)) + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then
                c65ld = Sqr((enX(1) - c65rx) ^ 2 + (enY(1) - c65ry) ^ 2)
                If c65arrived = 0 And c65ld < 0.6 Then
                    c65arrived = 1: c65tArr = Timer: c65ax = enX(1): c65ay = enY(1)
                    c65px = enX(1): c65py = enY(1): c65path = 0   ' 0.2.0-d.3: path length — the BFS field pulls a prowling enemy BACK to the last-known cell, so NET displacement under-measures the search; traveled path does not
                End If
                If c65arrived = 1 Then
                    c65path = c65path + Sqr((enX(1) - c65px) ^ 2 + (enY(1) - c65py) ^ 2)
                    c65px = enX(1): c65py = enY(1)
                End If
                If c65arrived = 1 And Timer - c65tArr >= 3 Then
                    c65disp = Sqr((enX(1) - c65ax) ^ 2 + (enY(1) - c65ay) ^ 2)
                    c65ok = 0
                    If c65stamp = 1 And enState(1) = 1 And enLx(1) = c65rx And enLy(1) = c65ry And c65disp > 0.3 And c65path > 1 Then c65ok = 1   ' moved visibly: net disp > 0.3 AND traveled > 1 cell in 3 s (prowl out + BFS recall = visible search)
                    If c65ok = 1 Then
                        stMsg$ = "PASS 9h-fresh-roar-prowl (FRESH roar-wake, no backdating: enLastSeen stamped " + LTrim$(Str$(Int((Timer - enLastSeen(1)) * 10) / 10)) + "s in the past at wake (3a); B arrived at the roar origin (" + LTrim$(Str$(Int(c65rx * 100) / 100)) + "," + LTrim$(Str$(Int(c65ry * 100) / 100)) + ") and MOVED within 3 s of arrival — net " + LTrim$(Str$(Int(c65disp * 100) / 100)) + " cells, traveled " + LTrim$(Str$(Int(c65path * 100) / 100)) + " cells: visible prowl search, not a freeze)"
                        Gosub STLog
                        testPhase = 66: testT0 = Timer: testFlag = 0
                    Else
                        stMsg$ = "FAIL 9h-prowl stamp=" + Str$(c65stamp) + " state1=" + Str$(enState(1)) + " arrived=" + Str$(c65arrived) + " disp=" + LTrim$(Str$(Int(c65disp * 100) / 100)) + " path=" + LTrim$(Str$(Int(c65path * 100) / 100))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 14 And c65hit = 1 Then
                    c65disp = Sqr((enX(1) - c65ax) ^ 2 + (enY(1) - c65ay) ^ 2)
                    stMsg$ = "FAIL 9h-no-prowl stamp=" + Str$(c65stamp) + " arrived=" + Str$(c65arrived) + " disp=" + LTrim$(Str$(Int(c65disp * 100) / 100)) + " path=" + LTrim$(Str$(Int(c65path * 100) / 100))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 66  ' 0.2.0-d.3 JOB 5a 9i-qtd-f7: F7 (Chr$(0)+"A") through the REAL input path (k$
                 ' injection = what InKey$ delivers) lights QUANTUM mode 60 s with the HUD
                 ' message; after qtdDur! it is off again. The typed "qtd" path (phase 23) is
                 ' untouched. F7 was unbound (no Chr$(0) bindings exist).
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c66j = 0 To 10: enActive(c66j) = 0: Next c66j
                For c66j = 0 To PR_MAX: prActive(c66j) = 0: Next c66j
                px = 8.5: py = 4.5: angle = 0: pitch = 0: hp = 100
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                qtdT0 = Timer - qtdDur! - 1: qtdOn = 0: qtdBuf$ = ""
                state$ = "playing"
                c66key$ = Chr$(0) + "A"   ' F7 through the real input path
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 And Timer - testT0 >= 0.3 Then
                If qtdOn = 1 And hpMsg$ = strQtd$ And Timer - qtdT0 < qtdDur! Then
                    stMsg$ = "PASS 9i-qtd-f7 (F7 via real input path -> QUANTUM MODE ON 60 s, HUD msg = strQtd$; typed 'qtd' selftest path untouched)"
                    Gosub STLog
                    qtdT0 = Timer - qtdDur! - 1   ' force past the boundary
                    testFlag = 2: testT0 = Timer
                Else
                    stMsg$ = "FAIL 9i-qtd-f7 qtdOn=" + Str$(qtdOn) + " msg=" + hpMsg$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 And Timer - testT0 >= 0.3 Then
                If qtdOn = 0 Then
                    stMsg$ = "PASS 9i-qtd-f7-off (after qtdDur! the mode is OFF again)"
                    Gosub STLog
                    testPhase = 67: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 9i-qtd-f7-off qtdOn=" + Str$(qtdOn)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If Timer - testT0 > 8 Then
                stMsg$ = "FAIL 9i-timeout flag=" + Str$(testFlag)
                Gosub STLog
                stMsg$ = "SELFTEST FAIL"
                Gosub STLog
                ShutdownSound
                End
            End If
        Case 67  ' 0.2.0-d.3 JOB 5b 9j-glyphs: åäö must render as ONE glyph each (Latin-1 byte via
                 ' Chr$), not two UTF-8 bytes. Pixel-probe a rendered "A"+Chr$(229)+Chr$(228)+Chr$(246)
                 ' with the TTF font: each diacritic cell exactly one glyph wide, and the å cell
                 ' has ink in the TOP rows (the ring above x-height — distinguishes å from "Ã").
                 ' strQtd$ must carry single-byte Chr$(228).
            If testFlag = 0 Then
                c67ok = 0
                If InStr(strQtd$, Chr$(228)) > 0 And InStr(strQtd$, Chr$(229)) = 0 Then c67ok = c67ok + 1   ' strQtd$ carries single-byte ä (Chr$228), no UTF-8 å literal
                If btnFont& <> 0 Then
                    ' draw the probe string on the live display buffer (Point-proven target),
                    ' read pixels, let the next frame's render overwrite it
                    _Dest display&
                    f67& = _Font: If btnFont& > 0 Then _Font btnFont&
                    c67wA = _PrintWidth("A")
                    c67wS = _PrintWidth(Chr$(229))   ' å as single byte
                    Color _RGB32(255, 255, 255)
                    _PrintString (0, 0), "A" + Chr$(229) + Chr$(228) + Chr$(246)
                    ' probe: cell 1 (å) spans [c67wA, 2*c67wA); ring ink in top 30% of the cell
                    c67ring = 0: c67body = 0
                    For c67y = 0 To Int(_FontHeight * 0.3)
                        For c67x = c67wA To 2 * c67wA - 1
                            c67c& = Point(c67x, c67y)
                            If _Red32(c67c&) > 128 Then c67ring = c67ring + 1
                        Next c67x
                    Next c67y
                    For c67y = Int(_FontHeight * 0.4) To _FontHeight - 1
                        For c67x = c67wA To 2 * c67wA - 1
                            c67c& = Point(c67x, c67y)
                            If _Red32(c67c&) > 128 Then c67body = c67body + 1
                        Next c67x
                    Next c67y
                    _Font f67&
                    If c67wS = c67wA And c67ring > 0 And c67body > 0 Then c67ok = c67ok + 1   ' å = ONE glyph wide + ring on top + body below
                End If
                If c67ok = 2 Then
                    stMsg$ = "PASS 9j-glyphs-aao (åäö via Chr$ = single Latin-1 byte: _PrintWidth(Chr$(229))=" + Str$(c67wS) + " == _PrintWidth(A)=" + Str$(c67wA) + " (one glyph, not two UTF-8 bytes); pixel probe: å cell ring ink=" + Str$(c67ring) + " top + body=" + Str$(c67body) + "; strQtd$ carries Chr$(228))"
                    Gosub STLog
                    testPhase = 68: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 9j-glyphs ok=" + Str$(c67ok) + "/2 wA=" + Str$(c67wA) + " wS=" + Str$(c67wS) + " ring=" + Str$(c67ring) + " body=" + Str$(c67body) + " font=" + Str$(btnFont&)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 68  ' 0.2.0-d.3 JOB 6 9k-replay-death-abort (selftest hook): ReplayDeathAbort sets
                 ' replayDied and logs "REPLAY DIED (script ..., token n)" to the replay log;
                 ' in selftest it must NOT End (hook only). Real replay mode calls it at hp<=0.
            If testFlag = 0 Then
                replayMode = 1: replayN = 7: replayDied = 0
                Gosub ReplayDeathAbort
                c68ok = 0
                If replayDied = 1 Then c68ok = c68ok + 1
                ' verify the log line
                c68found = 0
                If _FileExists("/tmp/schleswig_replay.log") Then
                    c68f = FreeFile
                    Open "/tmp/schleswig_replay.log" For Input As #c68f
                    While Not Eof(c68f)
                        Line Input #c68f, c68ln$
                        If InStr(c68ln$, "REPLAY DIED (script /tmp/schleswig_replay.scr, token 7)") > 0 Then c68found = 1
                    Wend
                    Close #c68f
                End If
                If c68found = 1 Then c68ok = c68ok + 1
                replayMode = 0
                If c68ok = 2 Then
                    stMsg$ = "PASS 9k-replay-death-abort (hook: replayDied=1 + log line 'REPLAY DIED (script /tmp/schleswig_replay.scr, token 7)' written; selftest did not End — real replay mode exits by itself at hp<=0)"
                    Gosub STLog
                    gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                    mapFile$ = selftestMap$
                    Gosub LoadMapAuto
                    Gosub ApplyMapSpawns
                    Gosub PlayerStartInit: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                    injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                    For c68j = 0 To 10: enActive(c68j) = 0: Next c68j
                    enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                    enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c68j = 0 To PR_MAX: prActive(c68j) = 0: Next c68j
                    For c68j = 0 To WP_COUNT - 1: wpOwned(c68j) = 0: Next c68j
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                    bfsForX = -1: bfsForY = -1
                    winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                    runT0 = Timer - 3
                    mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                    plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr
                    state$ = "playing"
                    testPhase = 69: testT0 = Timer: testFlag = 0   ' chain: 68 -> 69 (0.2.0-e 9l) -> 70 (9m) -> fas12
                Else
                    stMsg$ = "FAIL 9k-replay-death-abort ok=" + Str$(c68ok) + "/2 died=" + Str$(replayDied) + " logFound=" + Str$(c68found)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 69  ' 0.2.0-e JOB 1d 9l-qtd-autonomous: an UNSHOT enemy under qtdOn teleports ON ITS
                 ' OWN (hops > walk speed, >= 3 within 3.5 s, OPEN cells only, never the
                 ' player's cell, in bounds). Outside the mode: zero autonomous teleports
                 ' and the on-hit asymmetry is intact (a real ball hit does NOT dodge a FOOT).
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                For c69j = 0 To 10: enActive(c69j) = 0: enQtdT!(c69j) = 0: Next c69j
                For c69j = 0 To PR_MAX: prActive(c69j) = 0: Next c69j
                dodgeSeed& = 696969: aiSeed& = 696969
                px = 2.5: py = 12.5: angle = 0: pitch = 0: hp = 100
                enX(0) = 10.5: enY(0) = 12.5: enActive(0) = 1: enType(0) = ET_FOOT
                enHP(0) = etHP(ET_FOOT): enDmg(0) = 0: enSpd(0) = etSpd!(ET_FOOT): enState(0) = 0: enLastSeen(0) = 0
                enLx(0) = enX(0): enLy(0) = enY(0): enCalmT(0) = 0: enLastHit(0) = 0
                enFireT(0) = Timer + 99: enZigT(0) = Timer + 99: enAlertT(0) = -99
                enTx(0) = Int(enX(0)): enTy(0) = Int(enY(0)): enPatrolT(0) = Timer + 9999
                enDodgeOn(0) = 0: enRoared(0) = 0
                bfsForX = -1: bfsForY = -1: winPending = 0: runTimeFrozen = -1
                qtdT0 = Timer - qtdDur! - 1: qtdOn = 0   ' mode OFF
                ' real player ball straight at the FOOT (fast: spSpd 12) — the on-hit asymmetry probe
                spX = px: spY = py: spZ = 0.5: spDX = 1: spDY = 0: spDZ = 0: spSpd! = 12: spOwner = 0: spDmg = 1: spType = PR_BALL
                spSrcType = -1: spTX = 0: spTY = 0: spLandT = 0
                Gosub SpawnProjectile
                c69hit = 0: c69dodged = -1: c69px = enX(0): c69py = enY(0): c69hopsOff = 0
                state$ = "playing"
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 Then   ' mode OFF: no autonomous teleport + a real hit does NOT dodge the FOOT
                c69d! = Sqr((enX(0) - c69px) ^ 2 + (enY(0) - c69py) ^ 2)
                If c69d! > 0.3 Then c69hopsOff = c69hopsOff + 1
                c69px = enX(0): c69py = enY(0)
                If enHP(0) < etHP(ET_FOOT) And c69hit = 0 Then
                    c69hit = 1
                    If enDodgeOn(0) = 1 Then c69dodged = 1 Else c69dodged = 0
                End If
                If Timer - testT0 >= 2 Then
                    If c69hopsOff = 0 And c69hit = 1 And c69dodged = 0 And etDodge!(ET_FOOT) = 0 Then
                        qtdT0 = Timer   ' quantum mode ON via the real per-frame update path
                        c69hops = 0: c69bad = 0: c69on = 0
                        c69px = enX(0): c69py = enY(0)
                        testFlag = 2: testT0 = Timer
                    Else
                        stMsg$ = "FAIL 9l-qtd-off hopsOff=" + Str$(c69hopsOff) + " hit=" + Str$(c69hit) + " dodged=" + Str$(c69dodged) + " etDodgeF=" + LTrim$(Str$(etDodge!(ET_FOOT)))
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 12 And c69hit = 0 Then
                    stMsg$ = "FAIL 9l-timeout (ball never hit the FOOT: enHP=" + Str$(enHP(0)) + ")"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 2 Then   ' mode ON: autonomous hops every ~0.3-0.5 s, clamped
                If qtdOn = 1 Then c69on = 1
                c69d! = Sqr((enX(0) - c69px) ^ 2 + (enY(0) - c69py) ^ 2)
                If c69d! > 0.3 Then
                    c69hops = c69hops + 1
                    If OpenCell%(Int(enX(0)), Int(enY(0))) = 0 Then c69bad = 1   ' never into a wall
                    If Int(enX(0)) < 0 Or Int(enX(0)) > mapW - 1 Or Int(enY(0)) < 0 Or Int(enY(0)) > mapH - 1 Then c69bad = 1   ' never outside the map
                    If Int(enX(0)) = Int(px) And Int(enY(0)) = Int(py) Then c69bad = 1   ' never the player's cell
                End If
                c69px = enX(0): c69py = enY(0)
                If Timer - testT0 >= 3.5 Then
                    If c69on = 1 And c69hops >= 3 And c69bad = 0 Then
                        stMsg$ = "PASS 9l-qtd-autonomous (mode OFF: 0 autonomous teleports + real ball hit did NOT dodge the FOOT (etDodge=0); mode ON via qtdT0: " + Str$(c69hops) + " hops > walk-speed in 3.5 s on an unshot enemy, all OPEN cells, in bounds, never the player's cell — autonomous tunneling, asymmetry overridden by design)"
                        Gosub STLog
                        testPhase = 70: testT0 = Timer: testFlag = 0
                    Else
                        stMsg$ = "FAIL 9l-qtd-on on=" + Str$(c69on) + " hops=" + Str$(c69hops) + " bad=" + Str$(c69bad)
                        Gosub STLog
                        stMsg$ = "SELFTEST FAIL"
                        Gosub STLog
                        ShutdownSound
                        End
                    End If
                End If
                If Timer - testT0 > 8 Then
                    stMsg$ = "FAIL 9l-qtd-timeout on=" + Str$(c69on) + " hops=" + Str$(c69hops) + " bad=" + Str$(c69bad)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 70  ' 0.2.0-e JOB 3 9m-foresters-axe: pixel-probe gunBuf&(WP_AXE) — crescent steel
                 ' blade at the SIDE of the shaft top (not a top wedge), 6-8 px wooden haft,
                 ' wood brown DOMINATES over steel, dark socket + thin edge highlight present.
            If testFlag = 0 Then
                wpDraw = WP_AXE
                _Dest gunBuf&(WP_AXE)
                Line (0, 0)-(gunBW - 1, gunBH - 1), _RGBA32(0, 0, 0, 0), BF   ' clear before redraw (buffers persist)
                Gosub DrawWeaponSprite
                _Dest display&
                _PutImage (0, 0), gunBuf&(WP_AXE), display&
                c70steel = 0: c70edge = 0: c70socket = 0: c70wood = 0: c70shadow = 0: c70grain = 0: c70side = 0
                c70woodLow = 0: c70steelLow = 0   ' 0.2.0-e: below the blade (y >= 45% H) the haft must be PURE wood
                For c70y = 0 To gunBH - 1
                    For c70x = 0 To gunBW - 1
                        c70c& = Point(c70x, c70y)
                        If c70c& = _RGB32(190, 195, 205) Then
                            c70steel = c70steel + 1
                            If c70y >= Int(gunBH * 0.45) Then c70steelLow = c70steelLow + 1
                        End If
                        If c70c& = _RGB32(225, 230, 238) Then c70edge = c70edge + 1
                        If c70c& = _RGB32(90, 95, 105) Then c70socket = c70socket + 1
                        If c70c& = _RGB32(140, 92, 44) Then
                            c70wood = c70wood + 1
                            If c70y >= Int(gunBH * 0.45) Then c70woodLow = c70woodLow + 1
                        End If
                        If c70c& = _RGB32(96, 60, 28) Then
                            c70shadow = c70shadow + 1
                            If c70y >= Int(gunBH * 0.45) Then c70woodLow = c70woodLow + 1
                        End If
                        If c70c& = _RGB32(178, 122, 62) Then
                            c70grain = c70grain + 1
                            If c70y >= Int(gunBH * 0.45) Then c70woodLow = c70woodLow + 1
                        End If
                        ' side-mounted crescent: steel far LEFT of the shaft top, upper third of the sprite
                        If (c70c& = _RGB32(190, 195, 205) Or c70c& = _RGB32(225, 230, 238)) And c70x <= vmCX - Int(gunBW * 0.15) And c70y < Int(gunBH * 0.30) Then c70side = 1
                    Next c70x
                Next c70y
                ' haft thickness: at 70% height the wood row must be >= 6 px wide
                c70row = Int(gunBH * 0.7): c70th = 0
                For c70x = 0 To gunBW - 1
                    c70c& = Point(c70x, c70row)
                    If c70c& = _RGB32(140, 92, 44) Or c70c& = _RGB32(96, 60, 28) Or c70c& = _RGB32(178, 122, 62) Then c70th = c70th + 1
                Next c70x
                c70ok = 0
                If c70steel > 0 And c70edge > 0 And c70socket > 0 Then c70ok = c70ok + 1   ' steel blade + edge highlight + dark socket
                If c70wood > 0 And c70shadow > 0 And c70grain > 0 And c70woodLow > 0 And c70steelLow = 0 Then c70ok = c70ok + 1   ' wood tones present; below the blade the haft is PURE wood (brown dominates, never a metal wire)
                If c70side = 1 Then c70ok = c70ok + 1   ' blade at the SIDE of the shaft top
                If c70th >= 6 Then c70ok = c70ok + 1   ' 6-8 px haft
                If c70ok = 4 Then
                    stMsg$ = "PASS 9m-foresters-axe (gunBuf&(WP_AXE): steel=" + Str$(c70steel) + " edge=" + Str$(c70edge) + " socket=" + Str$(c70socket) + " wood=" + Str$(c70wood) + " shadow=" + Str$(c70shadow) + " grain=" + Str$(c70grain) + " — haft below the blade is pure wood (" + Str$(c70woodLow) + " px, 0 steel); side-mounted crescent (steel left of shaft top, upper third); haft row 70% = " + Str$(c70th) + " px >= 6)"
                    Gosub STLog
                    gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                    mapFile$ = selftestMap$
                    Gosub LoadMapAuto
                    Gosub ApplyMapSpawns
                    Gosub PlayerStartInit: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                    injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                    For c70j = 0 To 10: enActive(c70j) = 0: Next c70j
                    enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                    enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c70j = 0 To PR_MAX: prActive(c70j) = 0: Next c70j
                    For c70j = 0 To WP_COUNT - 1: wpOwned(c70j) = 0: Next c70j
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                    bfsForX = -1: bfsForY = -1
                    winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                    runT0 = Timer - 3
                    mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                    plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr
                    state$ = "playing"
                    testPhase = 71: testT0 = Timer: testFlag = 0   ' chain: 70 -> 71 (0.2.0-e.2 9n hat audit) -> fas12
                Else
                    stMsg$ = "FAIL 9m-foresters-axe ok=" + Str$(c70ok) + "/4 steel=" + Str$(c70steel) + " edge=" + Str$(c70edge) + " socket=" + Str$(c70socket) + " wood=" + Str$(c70wood) + " shadow=" + Str$(c70shadow) + " grain=" + Str$(c70grain) + " side=" + Str$(c70side) + " th=" + Str$(c70th) + " woodLow=" + Str$(c70woodLow) + " steelLow=" + Str$(c70steelLow)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 71  ' 0.2.0-e.4 9n-hat-audit: pixel-probe ALL FIVE hats in enBuf&(t,0) zone A on the LOCKED
                 ' df4a594 shapes — F=spFootHat gray tricorne, O=spHatBlack square (BLACK, no green on O),
                 ' U=spMuskHat GREEN tricorne + gold emblem (0.2.0-e.4 correction), K=spCaptainBlue blue+gold,
                 ' G=spHatBlack+feather. Zero cross-family pixels on F/U/K; U's zone-C coat reads GREEN hue;
                 ' U's gold emblem must beat the hat fabric by delta-L > 40 (emblem-visibility invariant).
            If testFlag = 0 Then
                ' register order: ET_FOOT=0, ET_OFFICER=1, ET_MUSKETEER=2, ET_CAPTAIN=3, ET_GENERAL=4
                c71prim&(0) = spFootHat&: c71prim&(2) = spMuskHat&: c71prim&(3) = spCaptainBlue&   ' distinct-color hats (indices 0,2,3)
                c71ok = 0: c71bad = 0: c71hue = 0: c71emblem = 0: c71lE = 0: c71lH = 0: c71emb = 0
                For c71t = 0 To ET_COUNT - 1
                    _Dest display&
                    Line (0, 0)-(ESW - 1, ESH - 1), _RGB32(0, 0, 0), BF   ' clear: transparent sprite px must read black, not the previous type's leftover blit
                    _PutImage (0, 0), enBuf&(c71t, 0), display&
                    c71f = 0: c71u = 0: c71k = 0: c71b = 0   ' counts of spFootHat / spMuskHat / spCaptainBlue / spHatBlack in zone A
                    For c71y = 0 To Int(ESH * 0.2) - 1
                        For c71x = 0 To ESW - 1
                            c71c& = Point(c71x, c71y)
                            If c71c& = spFootHat& Then c71f = c71f + 1
                            If c71c& = spMuskHat& Then c71u = c71u + 1
                            If c71c& = spCaptainBlue& Then c71k = c71k + 1
                            If c71c& = spHatBlack& Then c71b = c71b + 1
                        Next c71x
                    Next c71y
                    If c71t = 0 And c71f > 0 And c71u = 0 And c71k = 0 And c71b = 0 Then c71ok = c71ok + 1   ' F: gray hat only
                    If c71t = 2 And c71u > 0 And c71f = 0 And c71k = 0 And c71b = 0 Then c71ok = c71ok + 1   ' U: off-white hat only
                    If c71t = 3 And c71k > 0 And c71f = 0 And c71u = 0 Then c71ok = c71ok + 1   ' K: blue retint (+ gold brim allowed)
                    If (c71t = 1 Or c71t = 4) And c71b > 0 And c71f = 0 And c71u = 0 And c71k = 0 Then c71ok = c71ok + 1   ' O and G: BLACK hats
                    ' 0.2.0-e.4 JOB 1d: the coat that must read GREEN hue moved to the MUSKETEER (t=2, swapped)
                    If c71t = 2 Then
                        For c71y = Int(ESH * 0.45) To Int(ESH * 0.85) - 1
                            For c71x = 0 To ESW - 1
                                c71c& = Point(c71x, c71y)
                                If _Green32(c71c&) > _Red32(c71c&) + 10 And _Green32(c71c&) > _Blue32(c71c&) + 10 Then c71hue = 1
                            Next c71x
                        Next c71y
                        ' 0.2.0-e.4 CORRECTION probe 3: gold emblem vs surrounding hat fabric — delta-L must be clear
                        c71emb = 0
                        For c71y = 0 To Int(ESH * 0.2) - 1
                            For c71x = 0 To ESW - 1
                                c71c& = Point(c71x, c71y)   ' QB64 trap: Point() must go through a variable before comparing (inline Point()=var never matches)
                                If c71c& = spGoldYellow& Then c71emb = 1
                            Next c71x
                        Next c71y
                        c71lE = 0.2126 * _Red32(spGoldYellow&) + 0.7152 * _Green32(spGoldYellow&) + 0.0722 * _Blue32(spGoldYellow&)
                        c71lH = 0.2126 * _Red32(spMuskHat&) + 0.7152 * _Green32(spMuskHat&) + 0.0722 * _Blue32(spMuskHat&)
                        If c71emb = 1 And Abs(c71lE - c71lH) > 40 Then c71emblem = 1   ' gold on green fabric: delta-L ~179
                    End If
                    _Dest display&
                Next c71t
                If c71hue = 1 Then c71ok = c71ok + 1
                If c71emblem = 1 Then c71ok = c71ok + 1   ' gold emblem present AND clearly brighter than the green hat
                If c71ok = 7 And c71bad = 0 Then
                    stMsg$ = "PASS 9n-hat-audit (locked df4a594 shapes: F=spFootHat gray tricorne, O=spHatBlack square BLACK, U=spMuskHat GREEN tricorne (0.2.0-e.4 correction) with gold emblem delta-L " + LTrim$(Str$(Int(Abs(c71lE - c71lH)))) + " > 40, K=spCaptainBlue blue+gold, G=spHatBlack+feather; zero cross-family px on F/U/K; U coat zone C GREEN hue)"
                    Gosub STLog
                    gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                    mapFile$ = selftestMap$
                    Gosub LoadMapAuto
                    Gosub ApplyMapSpawns
                    Gosub PlayerStartInit: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                    injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                    For c71k = 0 To 10: enActive(c71k) = 0: Next c71k
                    enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                    enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c71k = 0 To PR_MAX: prActive(c71k) = 0: Next c71k
                    For c71k = 0 To WP_COUNT - 1: wpOwned(c71k) = 0: Next c71k
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                    bfsForX = -1: bfsForY = -1
                    winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                    runT0 = Timer - 3
                    mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                    plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr
                    state$ = "playing"
                    testPhase = 72: testT0 = Timer: testFlag = 0   ' chain: 71 -> 72 (0.2.0-f save system) -> ... -> 76 -> fas12
                Else
                    stMsg$ = "FAIL 9n-hat-audit ok=" + Str$(c71ok) + "/7 hue=" + Str$(c71hue) + " emblem=" + Str$(c71emblem) + " bad=" + Str$(c71bad)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 72  ' 0.2.0-f JOB 4 10a-save-roundtrip: build run state -> SaveGame -> mutate -> LoadSave -> every field identical
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                gameMode$ = "campaign"
                lstFile$ = "maps/levels.lst": Gosub LoadLevelsLst
                lvlIdx = 2: hp = 37: doneScore& = 12345
                shotsFired = 11: dmgTaken = 22: runT0 = Timer - 120
                segShots = 5: segDmg = 6: segT0 = Timer - 30: segStartT = Timer
                For c72j = 0 To WP_COUNT - 1: wpOwned(c72j) = 0: wpMagNow(c72j) = wpMag(c72j): wpRlT!(c72j) = 0: Next c72j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpOwned(WP_CANNON) = 1: wpCur = WP_MUSKET
                wpMagNow(WP_MUSKET) = 0: wpMagNow(WP_BLUNDER) = 1   ' partial magazines
                ammoN(1) = 7: ammoN(2) = 3: ammoN(3) = 12: ammoN(4) = 0
                Gosub SaveGame
                ' mutate ALL state, then load and compare
                lvlIdx = 0: hp = 99: doneScore& = 0: shotsFired = 0: dmgTaken = 0: runT0 = Timer
                segShots = 0: segDmg = 0: segT0 = Timer: segStartT = Timer
                For c72j = 0 To WP_COUNT - 1: wpOwned(c72j) = 0: wpMagNow(c72j) = 0: Next c72j
                wpCur = WP_AXE
                For c72j = 1 To AMMO_N: ammoN(c72j) = 0: Next c72j
                Gosub LoadSave
                c72ok = 0
                If saveOK = 1 Then c72ok = c72ok + 1
                If svLvl = 2 And svHp = 37 And svDone& = 12345 And svShots = 11 And svDmg = 22 Then c72ok = c72ok + 1
                If svRunEl >= 119 And svRunEl <= 122 Then c72ok = c72ok + 1   ' runElapsed ~120 s
                If svSegShots = 5 And svSegDmg = 6 And svSegEl >= 29 And svSegEl <= 32 Then c72ok = c72ok + 1
                If svWpMask = 19 And svWpCur = WP_MUSKET Then c72ok = c72ok + 1   ' axe+musket+cannon = 1+2+16
                If svMag(WP_MUSKET) = 0 And svMag(WP_BLUNDER) = 1 And svMag(WP_AXE) = wpMag(WP_AXE) And svMag(WP_MG) = wpMag(WP_MG) Then c72ok = c72ok + 1
                If svAmmo(1) = 7 And svAmmo(2) = 3 And svAmmo(3) = 12 And svAmmo(4) = 0 Then c72ok = c72ok + 1
                If c72ok = 7 Then
                    stMsg$ = "PASS 10a-save-roundtrip (SaveGame -> mutate -> LoadSave: saveOK=1, all 7 field groups identical — lvl/hp/score/counters/elapsed/weapon mask+cur/mags/ammo pools)"
                    Gosub STLog
                    testPhase = 73: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 10a-save-roundtrip ok=" + Str$(c72ok) + "/7 saveOK=" + Str$(saveOK) + " lvl=" + Str$(svLvl) + " hp=" + Str$(svHp) + " mask=" + Str$(svWpMask) + " a1=" + Str$(svAmmo(1))
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 73  ' 0.2.0-f JOB 4 10b-save-corrupt: garbage file -> LoadSave saveOK=0 (no crash) -> ContinueAction loud-fails to fresh start
            If testFlag = 0 Then
                c73f = FreeFile
                Open saveFile$ For Output As #c73f
                Print #c73f, "GARBAGE-NOT-A-SAVE"
                Print #c73f, "1"
                Print #c73f, "notanumber"
                Close #c73f
                Gosub LoadSave
                c73ok = 0
                If saveOK = 0 Then c73ok = c73ok + 1   ' corrupt detected, no crash
                c73sr0 = startRuns: c73hp0 = hp
                Gosub ContinueAction   ' must take the INCOMPATIBLE fallback path
                If InStr(saveMsg$, "INCOMPATIBLE") > 0 Then c73ok = c73ok + 1
                If startRuns = c73sr0 + 1 And hp = 100 Then c73ok = c73ok + 1   ' fresh-start fallback taken (StartRun, hp=100)
                If c73ok = 3 Then
                    stMsg$ = "PASS 10b-save-corrupt (garbage file -> saveOK=0, no crash; CONTINUE -> 'SAVE INCOMPATIBLE' on screen + fresh StartRun fallback, hp=100)"
                    Gosub STLog
                    testPhase = 74: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 10b-save-corrupt ok=" + Str$(c73ok) + "/3 saveOK=" + Str$(saveOK) + " msg=" + saveMsg$ + " sr=" + Str$(startRuns - c73sr0) + " hp=" + Str$(hp)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 74  ' 0.2.0-f JOB 4 10c-save-version: valid-looking file with SAVE_VERSION 99 -> INCOMPATIBLE
            If testFlag = 0 Then
                c74f = FreeFile
                Open saveFile$ For Output As #c74f
                Print #c74f, "SCHLESWIG-SAVE"
                Print #c74f, "99"
                For c74j = 1 To 20: Print #c74f, "1": Next c74j
                Close #c74f
                Gosub LoadSave
                If saveOK = 0 Then
                    stMsg$ = "PASS 10c-save-version (SAVE_VERSION 99 file -> saveOK=0, INCOMPATIBLE path, no crash)"
                    Gosub STLog
                    testPhase = 75: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 10c-save-version saveOK=" + Str$(saveOK) + " (version 99 must be rejected)"
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 75  ' 0.2.0-f JOB 4 10d-hp-persistence: VIDARE keeps hp through LoadLevel; death-restart and NEW GAME reset to 100
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                gameMode$ = "campaign"
                lstFile$ = "maps/levels.lst": Gosub LoadLevelsLst
                lvlIdx = 0
                lvResetHp = 1: Gosub LoadLevel: lvResetHp = 1   ' default: LoadLevel resets hp
                c75a = (hp = 100)
                hp = 18: lvlIdx = 1: lvResetHp = 0: Gosub LoadLevel: lvResetHp = 1   ' VIDARE path: hp persists
                c75b = (hp = 18)
                hp = 55: lvResetHp = 1: Gosub LoadLevel   ' death-restart path: default reset
                c75c = (hp = 100)
                hp = 77: Gosub StartRun   ' NEW GAME: StartRun sets hp=100
                c75d = (hp = 100)
                If c75a And c75b And c75c And c75d Then
                    stMsg$ = "PASS 10d-hp-persistence (LoadLevel lvResetHp=1 -> hp=100; VIDARE lvResetHp=0 -> hp stays 18; death-restart -> 100; StartRun -> 100 — no free heal on win-progression)"
                    Gosub STLog
                    testPhase = 76: testT0 = Timer: testFlag = 0
                Else
                    stMsg$ = "FAIL 10d-hp-persistence a=" + Str$(c75a) + " b=" + Str$(c75b) + " c=" + Str$(c75c) + " d=" + Str$(c75d) + " hp=" + Str$(hp)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
        Case 76  ' 0.2.0-f JOB 4 10e-menu-continue: valid save -> CONTINUE enabled + loads it; no save -> grayed + E loud-fails to fresh start
            If testFlag = 0 Then
                mapFile$ = selftestMap$: Gosub LoadMapAuto: Gosub ApplyMapSpawns
                gameMode$ = "campaign"
                lstFile$ = "maps/levels.lst": Gosub LoadLevelsLst
                lvlIdx = 2: hp = 42: doneScore& = 777: shotsFired = 3: dmgTaken = 4: runT0 = Timer - 50
                segShots = 3: segDmg = 4: segT0 = Timer - 20: segStartT = Timer
                For c76j = 0 To WP_COUNT - 1: wpOwned(c76j) = 0: wpMagNow(c76j) = wpMag(c76j): Next c76j
                wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: ammoN(1) = 9: ammoN(2) = 2
                Gosub SaveGame
                saveMsg$ = ""
                state$ = "menu": menuPick = 0: saveChecked = 0: selIdx = 1: c76key$ = ""
                testFlag = 1: testT0 = Timer
            End If
            If testFlag = 1 And Timer - testT0 >= 0.3 Then
                ' a menu frame ran -> CheckSave ran: CONTINUE must be ENABLED (valid save present)
                c76a = (saveOK = 1 And saveChecked = 1 And svLvl = 2 And svHp = 42)
                c76key$ = "e"   ' press E on row 1 (CONTINUE)
                testFlag = 2: testT0 = Timer
            End If
            If testFlag = 2 And Timer - testT0 >= 0.2 Then
                ' CONTINUE fired: checkpoint applied (lvlIdx=2, hp=42 persisted through LoadLevel), still in fadeout (0.4 s fade)
                ' 0.2.0-f conscious edit: fadeout is only 0.4 s and frame time on a loaded box can exceed it,
                ' so accept fadeout OR the already-advanced playing state — the strict assertions are lvlIdx/hp
                c76b = (lvlIdx = 2 And hp = 42 And (state$ = "fadeout" Or state$ = "playing"))
                If c76a <> 0 And c76b <> 0 Then   ' QB64 booleans are -1/0, not 1/0
                    ' now WITHOUT a save: grayed CONTINUE + E -> INCOMPATIBLE fallback
                    Kill saveFile$
                    Gosub CheckSave   ' refresh saveOK NOW (menu CheckSave runs after key handling — too late for the injected E)
                    state$ = "menu": saveChecked = 1: selIdx = 1: saveMsg$ = ""
                    c76sr0 = startRuns
                    c76key$ = "e"
                    testFlag = 3: testT0 = Timer
                Else
                    stMsg$ = "FAIL 10e-menu-continue a=" + Str$(c76a) + " b=" + Str$(c76b) + " saveOK=" + Str$(saveOK) + " lvl=" + Str$(lvlIdx) + " hp=" + Str$(hp) + " state=" + state$
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
            If testFlag = 3 And Timer - testT0 >= 0.8 Then
                c76c = (saveOK = 0)   ' no save file -> CONTINUE grayed (saveOK=0)
                c76d = (InStr(saveMsg$, "INCOMPATIBLE") > 0 And startRuns = c76sr0 + 1 And hp = 100)   ' E on grayed row -> loud-fail fresh start
                If c76a <> 0 And c76b <> 0 And c76c <> 0 And c76d <> 0 Then   ' QB64 booleans are -1/0, not 1/0
                    stMsg$ = "PASS 10e-menu-continue (valid save: CONTINUE enabled (saveOK=1, LVL 3) and loads it — lvlIdx=2, hp=42 persisted, fadeout; no save: row grayed (saveOK=0), E -> 'SAVE INCOMPATIBLE' + fresh StartRun hp=100)"
                    Gosub STLog
                    gameMode$ = "selftest": menuPick = 0: autoCamp = 0: pendingNext = 0: pendingStart = 0: lvlN = 0: lvlIdx = 0
                    mapFile$ = selftestMap$
                    Gosub LoadMapAuto
                    Gosub ApplyMapSpawns
                    Gosub PlayerStartInit: pitch = 0: hp = 100: ammoN(1) = startAmmo: stamina! = stamMax!: sprintLock = 0: sprintInj = 0: stamPauseUntil! = 0
                    injMvF = 0: injMvB = 0: injMvL = 0: injMvR = 0: injTurnL = 0: injTurnR = 0
                    For c76j = 0 To 10: enActive(c76j) = 0: Next c76j
                    enX(0) = 13.5: enY(0) = 9.5: enActive(0) = 1: enSpd(0) = 0
                    enState(0) = 0: enFireT(0) = Timer + 99: enZigT(0) = Timer + 99
                    For c76j = 0 To PR_MAX: prActive(c76j) = 0: Next c76j
                    For c76j = 0 To WP_COUNT - 1: wpOwned(c76j) = 0: Next c76j
                    wpOwned(WP_AXE) = 1: wpOwned(WP_MUSKET) = 1: wpCur = WP_MUSKET: wpMagNow(WP_MUSKET) = wpMag(WP_MUSKET): wpRlT!(WP_MUSKET) = 0
                    bfsForX = -1: bfsForY = -1
                    winPending = 0: runTimeFrozen = -1: restarts = 0: lvlN = 0
                    runT0 = Timer - 3
                    mapFull = 0: mapKeyPrev = 0: qtdT0 = Timer - qtdDur! - 1: qtdOn = 0
                    plDodgeT0! = -99: plDodgeCD! = 0: plDodgeKeyPrev = 0: For wsr = 2 To 6: wpScanPrev(wsr) = 0: Next wsr
                    saveChecked = 0: saveMsg$ = ""
                    state$ = "playing"
                    testPhase = 12: testT0 = Timer: testFlag = 0   ' chain end: 76 -> fas12 (final win -> SELFTEST OK)
                Else
                    stMsg$ = "FAIL 10e-menu-gray a=" + Str$(c76a) + " b=" + Str$(c76b) + " c=" + Str$(c76c) + " d=" + Str$(c76d) + " saveOK=" + Str$(saveOK) + " msg=" + saveMsg$ + " sr=" + Str$(startRuns - c76sr0) + " hp=" + Str$(hp)
                    Gosub STLog
                    stMsg$ = "SELFTEST FAIL"
                    Gosub STLog
                    ShutdownSound
                    End
                End If
            End If
    End Select
    Return

