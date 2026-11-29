# Run and air-dash startups

The live roster uses Leo Whitefang’s forward and backward air-dash timings from Guilty Gear Strive. Fillet, Smoke and Tapper can dash forward in the air. Tapper can also retreat. A standing jump with four prejump frames can start a buffered dash on its eighth frame. The dash clocks below start when the dash input is accepted and count the first tick as frame 1. [Leo movement data](https://www.dustloop.com/w/GGST/Leo_Whitefang/Frame_Data)

| Air action | First movement | Earliest attack | Last dash frame | Uninterrupted horizontal travel |
| --- | ---: | ---: | ---: | ---: |
| Forward | 18 | 18 | 24 | 193.13 world pixels |
| Backward | 1 | 6 | 11 | 69.19 world pixels |

The forward dash arrests the jump, then drives horizontally for seven ticks. The backdash spends its first five ticks moving under commitment. Both resume falling after their final dash tick. The target distances use 70% of the original stage-scaled range (3/8 of Leo’s published distance), rounded to the core’s hundredths of a pixel per tick. Obstacles, attack cancels and Fillet’s existing bleed speed modifier affect actual travel.

A run kicks one five-drawing dust cloud from the planted foot. Air-dash startup aligns six tapered ink strokes at the launch point, then the fighter leaves the strokes behind. Both effects use resolved movement and rollback history.

## Workshop tuning

The selected character has two editable values in **Movement & defense → Jumps & air movement**:

- **Air forward pause** (`airDashPauseFrames`): 1–30 frames before a forward air dash.
- **Air backward pause** (`airBackdashPauseFrames`): 0–30 frames before an air backdash. A zero-pause step retreat moves immediately and can cancel on frame 6.

The same values are available in Godot's movement editor. Burst duration starts after the pause; increasing the pause does not shorten the burst. Run/step/hover air styles apply their configured horizontal speed after the hold. Air teleports relocate on the first frame after the hold and use the remaining burst duration as recovery. **Ground teleport startup** continues to control ground teleports.

The accepted dash keeps its original direction, forward/backward profile and air-action cost if the opponent crosses sides during the pause. Attacks and jumps use the usual input buffer through the hold; an attack accepted afterward inherits the new burst's velocity according to its inertia setting. Pre-dash momentum is never restored. Hitstop freezes the hold, a hit or block interrupts it, and rollback restores the exact remaining pause. Disabled or exhausted air dashes do not stop momentum.

Schema/core **22** adds the two movement fields and the rollback state. Earlier move JSON imports gain the default pauses while preserving existing movement, attacks and workshop art briefs. Current exports preserve customized pauses. Both online peers must use the updated build.
