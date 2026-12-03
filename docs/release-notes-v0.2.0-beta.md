# MADNESS OF URANIBORG — v0.2.0-beta release notes

A Wolfenstein-style raycaster FPS set in 1676: you are a snapphan fighting
Danish troops around Schleswig. Clear every map of its garrison to advance
through the five-level campaign.

## Run it (Linux)

Unzip `madness-of-uraniborg-v0.2.0-beta-linux.zip`, then from the unzipped
folder:

    ./schleswig

Wayland-native; the mouse is captured on the first click in-game.

## Controls

- WASD / arrow keys — move and turn (mouse look when captured)
- Mouse — look; left click — fire
- Shift — sprint (drains stamina, bar under HP)
- Space — sidestep dodge (brief i-frames, cooldown)
- E — use / open doors / pick up keys; menus are selected with E or 1/2/3
- 1-5 or [ ] / mouse wheel — switch weapons
- R — reload
- M — full map overlay; minimap is always top-right
- ESC — pause / quit from menu

## What's new since v0.1.0-beta

**Maps & navigation**
- Corner minimap, plus a full-screen map (M) with fog-of-war:
  you only see what you've explored

**Smarter Danes**
- They hunt where your shot came from — no clairvoyance while
  unseen
- A woken Dane roars, and nearby Danes hunt the sound
- Every attack is telegraphed: the windup is visible on the
  sprite before the shot

**Combat**
- Cannon pitch: lob cannonballs over obstacles
- Blunderbuss fires a proper random pellet scatter from the
  muzzle
- Weapon keys work on any keyboard layout (Swedish included),
  plus mouse-wheel cycling

**Weapons & look**
- MINI CANNON is now HAND CANNON
- New forester's axe viewmodel (1600s peat axe)
- Uniform pass: distinct colors and hats per enemy type
- Ammo readout shows current/max per weapon (N/M)

**Title & meta**
- New title screen: MADNESS OF URANIBORG — animated fire,
  menu blips, GET PSYCHED load screen, QUIT option
- Checkpoint saves: CONTINUE / NEW GAME in the main menu
- Frame-rate independent simulation: identical behavior at
  any refresh rate

## Known issues

- The game window needs two keypresses to close after "press any key" on
  some Wayland setups.
