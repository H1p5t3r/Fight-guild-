# Overhead startup warning

A cream glint ignites at the attacker’s upper torso. Amber strokes gather from below and rise behind the fighter, framing their silhouette, while three narrow sparks rise in front. This is the original body flare used before the overhead crescent. [Original artwork](../godot/assets/effects/overhead-v1/overhead.png)

The gather appears on the first startup frame. Four action ticks in, it opens into the full flare. The glint fades over eight ticks. The flare holds through startup, including Smoke’s charged Dust. On a whiff, it dissipates over at most two active ticks. Contact or interruption clears the effect immediately.

The rear flare follows the fighter’s body position. The chest glint follows the torso through the attack pose, facing changes and camera movement. Reduced motion holds the amber flare and sparks still during startup and omits the ignition flash. Pause, hitstop and rollback use the saved action age to reproduce the same drawing.

The current move’s guard level and grounded origin determine eligibility. The stock kit contains six qualifying move slots.

| Fighter | Overheads |
| --- | --- |
| Hammer | 236S |
| Smoke | 5D and charged 5[D] |
| Tapper | Dempsey stance heavy slash |
| Fillet | Crown Cut (236S → 6S) and Crown Split (214S → 2K) |

Crown Split inherits its grounded special route and carries the warning in the air. The roster’s 27 jump attacks use ordinary jump-in presentation. Lows, throws and non-striking stance entries have their own presentation.

The native review opens with Fillet’s Crown Cut and shows the flare on both sides across three arenas, including Smoke’s held charge and Fillet’s airborne Crown Split. The final three attacks show ordinary jump and low presentation. [Watch at 60 fps](../exports/Project-G-Overhead-Indicator.mp4)

## Verification and capture

```bash
bash scripts/godot.sh --headless --editor --import --quit
bash scripts/godot.sh --headless --audio-driver Dummy --script res://tests/overhead_test.gd -- --test
bash scripts/godot.sh --headless --audio-driver Dummy --script res://tests/overhead_review.gd -- --test --verify
python scripts/capture-overhead-review.py
```

The capture script writes a fresh 60 fps run of the current build to `build/overhead-warning/review.mp4`.
