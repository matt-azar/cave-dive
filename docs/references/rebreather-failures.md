# PO2, CO2, flooding and bailout

Tags are listed in [README.md](README.md#sources).

## The three gas problems

| Problem | Common causes | What the diver feels |
| --- | --- | --- |
| Hypoxia, low PO2 | Oxygen valve shut, unit off, empty oxygen, dead solenoid, fast ascent | Often nothing. The diver passes out |
| Hyperoxia, high PO2 | Bad cells reading low, stuck valve, diluent too rich for the depth | May be nothing before a seizure |
| Hypercapnia, high CO2 | Spent, badly packed or bypassed scrubber, failed one-way valve, hard work, dense gas | Breathlessness, headache, confusion, nausea, a sense that something is off |

In 181 rebreather deaths from 1998 to 2010, the listed causes included hypoxia 31, hypercapnia 17 and hyperoxia 7. Another 57 had too little data. [Fock]

RF4 lists two separate routes to hypercapnia: breathing CO2 in, and not breathing enough out. An inhaled-CO2 monitor only sees the first. CO2 retention rises sharply above a gas density of 6 g/L, more so with exercise. [RF4]

High CO2 also makes oxygen toxicity and narcosis worse. [Deng] [Liberty]

## PO2 numbers

| PO2, bar | Meaning | Source |
| --- | --- | --- |
| below 0.16 | The Liberty's stated lower limit | [Liberty] |
| 0.3 | Be on bailout by this point if oxygen can't be added | [Liberty] |
| 0.7 | Default low setpoint | [Liberty] |
| 1.3 | Default high setpoint | [Liberty] |
| 1.4 | Limit used for diluent depth in one accident analysis | [NSS-CDS, Roaring River 2022] |
| 1.6 | Liberty's highest setpoint, and its ascent limit for bailout gas switches | [Liberty] |

Setpoints are limited by depth. At 3 m, pure oxygen gives 1.3 bar at most. [Liberty]

## Oxygen cells

- Three cells vote. AP and JJ units average the closest two and warn when the third is more than 0.2 bar away. [Fowler] [JJ-Cells]
- Voting shows disagreement, not truth. Two old cells can agree and both be wrong. [Fowler]
- **Current limiting:** an old cell stops rising above some PO2. If two are limited below the setpoint, the unit keeps adding oxygen while the true PO2 climbs. Example: cells read 1.30, 1.26 and 1.68, the unit believes 1.28, and the truth is 1.68 and rising. [JJ-Cells]
- Clues: the solenoid fires too often at constant depth, and buoyancy creeps up. [JJ-Cells]

**Diluent flush.** Switch to low setpoint so the solenoid doesn't fight you, flush for 5 to 10 seconds, and watch all three cells. They should fall quickly and together to a known value: oxygen fraction times ambient pressure. Air at 30 m gives 0.21 x 4 = 0.84. The cell that lands there is the one to trust. [Fowler] Don't do this shallow with a low-oxygen diluent. [Fowler] [Liberty]

## Failures and responses

From [Liberty] unless tagged.

| Failure | Response |
| --- | --- |
| Can't identify the problem, or in doubt | Bail out. Going back on the loop later is allowed if the cause is found |
| Solenoid dead, oxygen available | Add oxygen by hand, in short presses, once or twice a minute when still. It takes several breaths to reach the cells. Turn the dive |
| No oxygen by any route | End the dive. Bail out before PO2 falls to 0.3 |
| Oxygen or diluent button stuck open | Pull its quick-release hose. For oxygen, turn the dive |
| Automatic diluent valve stuck open | Close it and add diluent by hand |
| No diluent | Turn the dive and don't go deeper. A high PO2 can no longer be flushed, so it means immediate bailout |
| Mild CO2 symptoms | Stop. Try to hold your breath for 10 s. If you can't, bail out and end the dive |
| Severe CO2 symptoms | Bail out at once |
| Mouthpiece out | Replace it at once. If open, it floods and buoyancy drops |
| Small flood | Work the water out through the exhaust valve |
| Large flood | Bail out and add wing gas. Water that reaches the absorbent becomes a caustic liquid. Don't inhale it |

To bail out: get the regulator ready, exhale into the loop, **close the mouthpiece**, then switch, keeping enough breath to clear the regulator. [Liberty] Leaving the mouthpiece open dumps the loop's gas and drops the diver. [NSS-CDS, Roaring River 2022] A bailout valve in the mouthpiece makes the switch easier during a CO2 hit. [RF4]

If the unit works but the display can't be read in silt, running it semi-closed stretches the gas supply. [NSS-CDS, Twin Cave 2025]

## How much bailout gas

Gas used = surface breathing rate x pressure in atmospheres x minutes. Breathing rate is what people get wrong.

| Situation | Surface rate | Source |
| --- | --- | --- |
| Calm, planning baseline | 14 L/min (0.5 cu ft) | [Lewis] |
| Bailout planning | up to 3 times normal | [Lewis] |
| Bailout planning | 1.5 cu ft/min for 5 to 10 min, then back to 0.7 | [Bosquez] |
| Real CO2 hit, average over the exit | 51 L/min (1.8 cu ft) | [Kieren-CO2] |
| Real silt-out bailout | about 65 L/min (2.3 cu ft) | [NSS-CDS, Twin Cave 2025] |

- Hires carries at least 80 cu ft, as two 40s, because one bailout can also fail. In one case a diver 3,000 ft in opened a single bailout cylinder and its hose burst. [Hires]
- Other plans: 1.5 times the gas needed to exit from the farthest point, and not counting on it for a buddy. [Bosquez] Two independent supplies that can each get the diver out. [Lewis]
- In Kieren's case the diver was 600 ft from the exit, needed about 5 minutes to settle, took 20 minutes to swim out, and used over 100 cu ft including decompression. The unit had no fault that anyone could find. [Kieren-CO2]
- Bailout can be carried, staged along the cave, or shared by the team. Hires mixes these by dive. [Hires]

## Game use

- Hypoxia should have no feeling in the game either. Only the display warns the player.
- CO2 should creep in: faster breathing sounds, clumsier handling, a narrowing view, then sudden air hunger.
- Bailout breathing rate should start very high and fall over minutes if the player stays calm.
- Bailing out should not cure CO2 at once. Kieren's diver needed 45 minutes on land.
- Automatic PO2 is the default. The failures above still apply, because the unit trusts its cells.
