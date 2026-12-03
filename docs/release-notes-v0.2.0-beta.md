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

## Features in this beta

- Title screen with animated fire, menu with sound blips, load screen
- Campaign (5 maps), test arena, single-map mode; checkpoint save
  (`schleswig.sav`, single slot) with CONTINUE / NEW GAME rows in the
  in-game main menu
- Five enemy types with distinct colors, telegraphed attacks, roar/sound
  aggro, and a boss general with mortar
- Five weapons: axe, musket, blunderbuss, machine musket, hand cannon —
  per-type ammo with an N/M HUD readout
- Health is never free: medkits are the only remedy; your HP carries
  between levels
- Frame-rate independent simulation (identical behavior at any refresh rate)

## Known issues

- The game window needs two keypresses to close after "press any key" on
  some Wayland setups.
