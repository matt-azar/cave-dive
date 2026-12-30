# Cave Dive

A realistic cave diving game built in Godot. The current build is a prototype: a rebreather diver in an approximation of the first 800 ft of the Devil's system at Ginnie Springs, Florida. See [cave/SOURCES.md](cave/SOURCES.md) for what is real and what is invented.

## Run it

Open the folder in Godot 4.7, or from this folder:

```
godot --path .
```

Or run `./play`, which also gets the latest version first.

The console prints which graphics card the game is using. The frame rate is capped at 60 to limit heat.

| Control | Action |
| --- | --- |
| Mouse | Look. The body follows the head, slowly. |
| W | Frog kick: one push, then a glide |
| Shift + W | Flutter kick: faster, stirs up silt |
| S | Back kick |
| A / D | Scull sideways |
| Left mouse | Pull along the rock, for strong flow |
| Right mouse | Hold the guideline and follow it by touch |
| R | Tie off, tie in to another line, or reel back in. Hold to free the logger. At the surface, end the dive |
| Space / C | Add gas to the wing / vent it |
| Hold Tab | Raise the handset and gauges |
| Q / E | Add diluent / oxygen by hand |
| Hold B | Switch to bailout, or back to the loop |
| Hold 1 / 2 / 3 | Turn the oxygen / diluent / bailout valve |
| V | Third person |
| F / G | Primary light / backup lights |
| Backspace | Restart |
| H / M | Show or hide the help / mute |
| F3 | True values, for tuning |
| Esc | Pause: map of the cave with your position, settings |
| F11 | Full screen |

## How it behaves

- **Buoyancy follows Boyle's law.** Gas in the wing shrinks as you descend, so you sink faster the deeper you go, and it expands on the way up.
- **Breathing doesn't move you.** A rebreather's loop volume stays constant, so only depth, the wing and your fins change your position.
- **The body bends.** The chest, hips and shins are separate parts joined at the waist and knees, so the diver can snake through any gap a person in this gear could fit. The rebreather on the back is what catches on low ceilings.
- **Tight rock resists.** Suit and gear give a few centimeters, then drag. The view shakes, the gear scrapes and turning gets harder. In the White Room squeeze, about 18 inches high, frog kicks wedge you and pulling gets you through. Hold S while pulling to back out.
- **The springs push you out.** Flow is gentle in rooms and strong in restrictions such as the Lips. Frog kicks alone barely hold there, so pull along the rock.
- **The rebreather is quiet.** You hear the breathing loop, its valves and short oxygen pulses, not exhaust bubbles. Pulses come faster when you ascend or work hard and stop while you descend. Bubbles mean gas is being vented.
- **Every dive starts at the surface.** Click a step on the card, work the gear, and judge the result yourself. One or two things are wrong with the gear on each dive. "Skip" gives you a unit that is already checked. The order of steps is `STEPS` in `scripts/pre_dive.gd`.
- **The rebreather is simulated, not scripted.** `scripts/rebreather.gd` tracks the gas in the loop. A shut valve, worn cells or a leaking scrubber cause trouble through that math. Low PO2 gives no warning except on the display.
- **The body reacts.** `scripts/diver_body.gd` covers effort, stress, carbon dioxide and oxygen exposure. If you pass out, the dive ends with an account of what went wrong and which check would have caught it.
- **Gear can fail during the dive, but never without a cause.** Scraping the ceiling can roll the oxygen valve shut, hard knocks break the light or loosen a hose, and long minutes in silt jam the diluent valve open. A weak battery or sticking solenoid shows at the surface first. See `scripts/gear_wear.gd`.
- **Decompression.** `scripts/decompression.gd` uses the Bühlmann ZH-L16C model. The handset shows no-stop time, then stops. A 15 minute dive to 95 ft needs none.
- **Line work.** You carry a primary reel, two jump spools and a safety spool. Run the reel from open water to the gold line, and a spool across each gap to a side line.
- **Silt.** A flutter kick washes down onto the floor and raises clouds that can take visibility to zero. A frog kick barely disturbs it. Touching or pulling on a silty floor also raises some. Clouds drift with the flow, so in this cave they follow you out.
- **The dive has a goal.** Recover a water logger from the Bone Room and bring it back, about 15 minutes in all. The plan, with its turn limits, is in `scripts/dive_plan.gd` and on the surface card. The pause map marks the logger.
- **Every dive ends in a report.** Your route on the map, what to fix, what you did right, and a timeline. `scripts/dive_review.gd` judges the dive against the plan. There is no score.
- **The gold line leads out.** Arrows point to the exit and give the distance in feet. Side lines start after a gap.

The start and pause menus are in `menu/`. The map is drawn from `cave/cave_layout.gd`. To add a setting, add a row to `menu/settings.gd`.

Tuning values are exported at the top of `scripts/diver.gd`.

## Test and rebuild

```
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . res://tests/test_diver.tscn
godot --headless --fixed-fps 60 --path . res://tests/test_silt.tscn
godot --headless --fixed-fps 60 --path . res://tests/test_prep.tscn
godot --headless --fixed-fps 60 --path . res://tests/test_gear.tscn
godot --headless --fixed-fps 60 --path . res://tests/test_lines.tscn
godot --headless --path . res://tests/test_rebreather.tscn
godot --headless --fixed-fps 60 --path . res://tests/test_dive.tscn
godot --headless --path . --script res://tools/build_cave.gd
godot --fixed-fps 60 --path . res://tools/shots.tscn -- /tmp
```

`test_dive.tscn` swims the whole planned dive with an autopilot and prints the report. It takes about two minutes.

`shots.tscn` saves pictures of set scenes. `build_cave.gd` rebuilds the cave mesh after changes to `cave/cave_layout.gd` and takes about 20 seconds.

`python3 tools/build_sounds.py` (needs numpy and scipy) rebuilds the sounds in `audio/sounds`, which are all synthesized. `tests/record_dive.tscn` swims a scripted dive and saves what the diver hears:

```
godot --headless --path . res://tests/record_dive.tscn -- /tmp/dive.wav
```

## Diving references

[docs/references/](docs/references/README.md) has notes on cave diving and rebreather procedure, with sources.
