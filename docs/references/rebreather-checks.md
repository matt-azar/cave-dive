# Rebreather assembly and pre-dive checks

Tags are listed in [README.md](README.md#sources).

## Order of work

This order combines [Liberty] and [Silent]. Units differ in detail.

1. **Pack the scrubber.** Fill in thirds and tap to settle, level the surface so no channels form, then close it. Reset the scrubber timer. [Liberty]
2. **Assemble.** Seat the canister and head, then fit counterlungs, hoses, and gas supply hoses. Fit the correct spacer if the unit uses different canister sizes; a missing spacer has killed a diver (see [accidents.md](accidents.md)). [Liberty] [NSS-CDS, Peacock 2025]
3. **Analyze every gas**, label it, and read every pressure. The label is not a check. [Silent]
4. **Calibrate the oxygen cells** with oxygen. [Liberty]
5. **Check the mouthpiece one-way valves.** Block one side at a time. You should be unable to inhale from the blocked inhale side, or exhale into the blocked exhale side. [Liberty]
6. **Electronics.** Batteries under load, cells agree, solenoid fires, head-up display lights work. [Liberty]
7. **Negative pressure test.** Suck the loop down, close the mouthpiece, hold still. It must stay collapsed.
8. **Positive pressure test.** Fill the loop, close the mouthpiece, hold still. It must stay firm.
9. **Open the cylinder valves.** The Liberty tests are done with the oxygen valve closed, so this is a real chance to forget it. [Liberty]
10. **Prebreathe**, seated, nose blocked by the mask, watching PO2.
11. **Don the unit.**
12. **Pre-entry check**, read aloud and answered, right before the water: unit on, oxygen on, diluent on, wing and suit inflation connected and working. [RF4]
13. **In the water:** bubble check with a buddy, then a few breaths from each bailout regulator. [Liberty]

Both pressure tests are needed because some seals leak in only one direction. [Silent]

## Numbers

| Item | Value | Source |
| --- | --- | --- |
| Pressure test hold | 60 s, pass if the change is under 10 mbar | [Liberty] |
| Pressure test hold | 3 to 5 min | [Silent] |
| Prebreathe | 5 min | [Heinerth] [GUE-CCR1] |
| Don't dive below | 70 bar oxygen or 70 bar diluent | [Liberty] |
| Scrubber life | 168 min, tested in 4 C water at 40 m with hard work; about 2.5 kg of absorbent | [Liberty] |
| Oxygen use for planning | 1.78 L/min hard work [Liberty]; 2 L/min as a high round figure [Lewis] | |
| Diluent for a simple 40 m dive | 50 to 70 bar, nearly all on descent | [Liberty] |
| Cell age limit | 12 months | [GUE-CCR1] [JJ-Cells] |
| PO2 setpoints, factory default | low 0.7, high 1.3 bar | [Liberty] |

## What the prebreathe does and doesn't prove

It proves the unit can hold its PO2 setpoint. It is a poor test of the scrubber. In a blinded trial, divers stopped a 5-minute prebreathe in 15 of 20 runs with no scrubber at all, and in only 2 of 20 with a partly failed scrubber. [Deng]

The partly failed case is the dangerous one, because it feels normal at the surface and becomes serious at depth. [Deng] [Silent] calls the prebreathe a chemistry check. Follow [Deng] and [Liberty] instead, which both say it can miss a bad scrubber.

## Culture

- A failed step stops the build. Fix it and repeat that test from its start. [Silent]
- Divers skip checklists out of complacency, and some dive with a known fault. Heinerth's five rules: be trained and current, follow the checklist, prebreathe, decide honestly whether to dive, and carry enough bailout to abort. [Menduno]
- Don't dive with fewer working cells than the manufacturer requires. [Heinerth]

## Cave team check at the surface

Before a cave dive the team matches equipment out loud: primary light, first backup, second backup, cutting tool, gauges, slate. Then it agrees four limits: gas turn point, maximum depth, distance, and time. Then it practices gas sharing if there is any doubt. [Exley]

## Game use

- Let the player skip or rush any step. The consequence should come later, at depth, and be traceable in the debrief.
- A partly failed scrubber should pass the prebreathe most of the time. A missing one should usually be noticed.
- Leaving the oxygen valve shut should show as PO2 falling during the prebreathe. A player who skips it finds out in the water.
- Wrong gas must be caught by analyzing, not by reading the label.
