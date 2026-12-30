# Handoff: step 2, rebreather and procedures

## Goal

A careful dive is calm. A careless one goes wrong in a way the player can trace to a mistake. No monsters or scripted scares.

## Done, on `dev`

- Diver physics (`scripts/diver.gd`, `scripts/buoyancy.gd`): body that bends at the waist and knees, resistance from tight rock (`scripts/body_contact.gd`; `contact.squeeze` and `contact.scrape` should feed exertion, stress and silt), frog kick with glide, flutter kick, back kick, pull and glide, wing gas under Boyle's law, drag relative to moving water.
- First 800 ft of the Devil's system (`cave/`), with outflow (`scripts/cave_flow.gd`), guidelines (`scripts/cave_lines.gd`), and daylight and water (`scripts/water.gd`).
- First-person view and dive light (`scripts/diver_view.gd`), and a plain text readout (`scripts/hud.gd`) that the wrist handset should replace.
- The diver model is a separate thread and lives in `diver/`.

## To build

1. **Surface start.** Every dive starts at the surface with donning the rebreather and checking the unit and gas. The player floats in the spring run at `CaveLayout.START`.
2. **Rebreather.** PO2, oxygen and diluent supply, scrubber time, and bailout. The unit holds PO2 automatically by default. Manual PO2 is a setting.
3. **Silt.** Flutter kicks near the floor stir it up. A frog kick, with thrust straight back and fins up, leaves the floor almost undisturbed. Bumping or pulling on silt also raises some. Clouds drift with `CaveFlow`.
4. **Line work.** A primary reel from open water to the gold line (it starts 100 ft in), jump spools across the gaps to side lines, and following a line by touch in zero visibility.
5. **Backup lights and stress.** Exertion and trouble raise breathing and oxygen use.

## Matt's decisions

- Rebreather first. Automatic PO2 by default, with manual behind a setting.
- The cave and divers must look good, and physics and movement must feel realistic.
- The frog kick must be correct, so that it doesn't stir up sediment.
- Testing and reviews stay minimal before the first release.
- Matt was a certified military rebreather diver. Ask Matt about unit behavior and pre-dive checks.

## Controls

The first group works now. The second is a draft that Matt has seen but not approved in full.

| Now | Key |
| --- | --- |
| Swim, steer | WASD, mouse |
| Flutter kick | Hold Shift |
| Add / vent wing gas | Space / C |
| Pull along rock | Hold left mouse |
| Primary light | F |
| Readout (becomes the handset) | Tab |

| Draft | Key |
| --- | --- |
| Add diluent / oxygen by hand | Q / E |
| Switch to bailout | Hold B |
| Backup light | G |
| Tie off / follow the line | R / hold right mouse |

## Test

See the README for commands. The headless test takes about 30 seconds and swims every passage. This repository was built in a container without a graphics card, so check visible changes on dellpc. Don't open the game window there while Matt is using the desktop, because it captures the mouse.
