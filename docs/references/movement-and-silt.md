# Kicks, trim, buoyancy, silt and flow

Tags are listed in [README.md](README.md#sources).

## Body position

- Horizontal is the target, including on ascent and descent. [Liberty] GUE accepts up to 20 degrees off level and 3 ft off target depth. [GUE-Cave2]
- Exley taught slightly head-down and feet-up, knees bent, back arched, which keeps fin wash off the floor. [Exley]
- Hands are not for swimming. Fins do the work, except when pulling on rock. [Kieren-Kicks]

## Kicks

| Kick | Motion | Use |
| --- | --- | --- |
| **Frog** | Knees bent about 90 degrees. Lower legs spread apart, with the fin blades level with the floor. Legs straighten and the fins sweep back in an arc and close together. Then glide | The default. Thrust goes backward, not down, so silt stays put. Least effort |
| **Modified frog** | Same, but smaller, from the knees and ankles | Low or tight passages |
| **Helicopter turn** | Fins scull in opposite directions while the ankles rotate | Turning on the spot |
| **Back kick** | Legs start straight and together. Ankles flex out, then the fins are drawn outward and up toward the body | Stopping, backing out of tight spots |
| **Modified flutter** | Thighs still, knees sharply bent, only the lower legs move | Slow movement near silt |
| **Flutter** | From the hips, straight legs | Fast, tiring, raises the most silt. Exley: only near the ceiling |

Frog, helicopter and back kick are from [Kieren-Kicks]. Flutter kicks are from [SDI-Kicks], with [Exley] on use.

The glide is part of the stroke. Kicking again too early adds drag and slows the diver. [Kieren-Kicks] GUE requires at least three silt-safe kicks for Cave 2, and one must be the back kick. [GUE-Cave2]

## Pulling

In "pull and glide," the fins are still and the hands pull on rock. [Exley] It moves the diver without fin wash, and it is the usual answer to strong flow. Exley also describes pushing off a solid ceiling with the fin tips. Neither works if the rock sheds silt. [Exley]

## Buoyancy on a rebreather

- **Breathing doesn't change depth.** Gas only moves between lungs and loop. Small corrections come from the wing. [Liberty]
- Three gas spaces shrink on descent: suit, wing and loop. The automatic valve refills the loop with diluent. [Silent]
- Carry the least loop gas that allows a full breath. Extra loop gas is unwanted lift. [Silent]
- On ascent the loop expands. Vent it through the exhaust valve or the nose, not the mouth. [Liberty]
- Cylinders barely get lighter over a dive, unlike open circuit. [Silent] [Liberty]
- A quick puff of diluent gives brief lift, but it wastes gas and costs oxygen to correct. [Liberty]
- Losing the loop's gas means sinking fast. [NSS-CDS, Roaring River 2022] Overfull loop, suit or wing means being pinned to the ceiling. [NSS-CDS, Twin Cave 2025]

## Silt

- It is in every underwater cave, as heavy sand, fine red clay or soft brown muck. [Exley]
- One careless fin stroke near the floor can take visibility from over 100 ft to zero in seconds, even in a large tunnel. [Exley]
- It usually hangs for hours. Coarse sand settles sooner. [Exley]
- Exhaust bubbles knock silt off ceilings. [Exley] A rebreather makes few bubbles, but a diver on bailout makes many. (Our inference.)
- Heavy rain can wash silt into some caves. [Exley]
- Look behind you often. Rising silt means changing technique or turning the dive. [Exley]
- Silt-outs also start at restrictions, and from stuck or struggling divers. [NSS-CDS, Jackson Blue 2023 and Twin Cave 2025]

## Flow

- In a spring, flow comes out toward the entrance. Swimming in is work and drifting out is easy. In a siphon it is the reverse, and that has killed divers. [NSS-CDS, Manatee 2022]
- Direction shows in drifting silt and in the scallops carved in the walls. [Exley]
- Eddies can mislead a diver about direction. [Farr]
- Hard work raises CO2 and oxygen use, and so uses up the scrubber sooner. [Liberty]

## Game use

- Silt raised should depend on fin wash aimed at the floor: kick type, pitch, height, and strength. Test it at low height and with feet-down trim.
- Different floor materials should hang for different times.
- Bailout should add bubbles and ceiling silt.
- Flow should carry silt toward the exit, so in this cave a player's own cloud follows them out.
- Current code: `scripts/diver.gd`, `scripts/buoyancy.gd`, `scripts/cave_flow.gd`.
