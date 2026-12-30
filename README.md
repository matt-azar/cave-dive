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
| Shift + W | Flutter kick: faster |
| S | Back kick |
| A / D | Scull sideways |
| Left mouse | Pull along the rock, for strong flow and squeezes. Add S to back out. |
| Space / C | Add gas to the wing / vent it |
| F | Dive light |
| M | Mute |
| Backspace | Restart |
| Tab / H | Show or hide the readout / the help |
| Esc | Free the mouse (click to recapture) |
| F11 | Full screen |

## How it behaves

- **Buoyancy follows Boyle's law.** Gas in the wing shrinks as you descend, so you sink faster the deeper you go, and it expands on the way up.
- **Breathing doesn't move you.** A rebreather's loop volume stays constant, so only depth, the wing and your fins change your position.
- **The body bends.** The chest, hips and shins are separate parts joined at the waist and knees, so the diver can snake through any gap a person in this gear could fit. The rebreather on the back is what catches on low ceilings.
- **Tight rock resists.** Suit and gear give a few centimeters, then drag. The view shakes, the gear scrapes and turning gets harder. In the White Room squeeze, about 18 inches high, frog kicks wedge you and pulling gets you through. Hold S while pulling to back out.
- **The springs push you out.** Flow is gentle in rooms and strong in restrictions such as the Lips. Frog kicks alone barely hold there, so pull along the rock.
- **The rebreather is quiet.** You hear the breathing loop, its valves and short oxygen pulses, not exhaust bubbles. Pulses come faster when you ascend or work hard and stop while you descend. Bubbles mean gas is being vented.
- **Silt.** A flutter kick washes down onto the floor and raises clouds that can take visibility to zero. A frog kick barely disturbs it. Touching or pulling on a silty floor also raises some. Clouds drift with the flow, so in this cave they follow you out.
- **The gold line leads out.** Arrows point to the exit and give the distance in feet. Side lines start after a gap.

Tuning values are exported at the top of `scripts/diver.gd`.

## Test and rebuild

```
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . res://tests/test_diver.tscn
godot --headless --fixed-fps 60 --path . res://tests/test_silt.tscn
godot --headless --path . --script res://tools/build_cave.gd
godot --fixed-fps 60 --path . res://tools/shots.tscn -- /tmp
```

`shots.tscn` saves pictures of set scenes. `build_cave.gd` rebuilds the cave mesh after changes to `cave/cave_layout.gd` and takes about 20 seconds.

`python3 tools/build_sounds.py` (needs numpy and scipy) rebuilds the sounds in `audio/sounds`, which are all synthesized. `tests/record_dive.tscn` swims a scripted dive and saves what the diver hears:

```
godot --headless --path . res://tests/record_dive.tscn -- /tmp/dive.wav
```

## Diving references

[docs/references/](docs/references/README.md) has notes on cave diving and rebreather procedure, with sources.
