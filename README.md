# Cave Dive

A realistic cave diving game built in Godot. This is the first prototype: one rebreather diver, one dive light, and one gray test cave, made to find out whether swimming feels right.

## Run it

Open the folder in Godot 4.7, or from this folder:

```
godot --path .
```

The console prints which graphics card the game is using. The frame rate is capped at 60 to limit heat.

| Control | Action |
| --- | --- |
| Mouse | Look. The body follows the head, slowly. |
| W | Frog kick: one push, then a glide |
| Shift + W | Flutter kick: faster |
| S | Back kick |
| A / D | Scull sideways |
| Space / C | Add gas to the wing / vent it |
| F | Dive light |
| R | Restart |
| Tab / H | Show or hide the readout / the help |
| Esc | Free the mouse (click to recapture) |
| F11 | Full screen |

## How it behaves

- **Buoyancy follows Boyle's law.** Gas in the wing shrinks as you descend, so you sink faster the deeper you go, and it expands on the way up.
- **Breathing doesn't move you.** A rebreather's loop volume stays constant, so only depth, the wing and your fins change your position.
- **The body is solid.** It is about 1.8 m long and needs room to turn. In the squeeze you can look around but not turn around.

Tuning values are exported at the top of `scripts/diver.gd`.

## Test and rebuild

```
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . res://tests/test_diver.tscn
godot --headless --path . --script res://tools/build_cave.gd
```

The last command rebuilds the cave mesh after changes to `cave/cave_layout.gd`. The cave is an invented test space, not a real cave.
