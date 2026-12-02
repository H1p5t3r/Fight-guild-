# Overhead startup warning

A downward amber arrow and the word **HIGH** appear above the attacker on the first startup frame. The ivory letters sit on solid dark ink so the cue reads against both sunlit costumes and shadow. The arrow turns with the fighter and the lettering always reads left to right. [Warning artwork](../godot/assets/effects/overhead-cut.svg)

The cue opens at full opacity and 112% scale, settles to its resting size over five action ticks and holds through startup, including Smoke’s charge. Contact or interruption clears it immediately. On a whiff it fades across the first two active ticks, or one tick for a one-frame active window. Reduced motion displays the full-strength resting drawing for the same window.

Placement follows the attacker’s head. Fillet’s Crown Split uses five points from her illustrated flip to keep the cue with her as she tucks and extends. The marker has a minimum screen width of 90 pixels in the smallest supported arena. It slides beside the head near the HUD. When both fighters threaten high at close range, their markers separate toward their respective sides. The saved combat state drives these rules through pause, hitstop and rollback.

The current move’s guard level and grounded origin determine eligibility. The stock kit contains six qualifying move slots.

| Fighter | Overheads |
| --- | --- |
| Hammer | 236S |
| Smoke | 5D and charged 5[D] |
| Tapper | Dempsey stance heavy slash |
| Fillet | Crown Cut (236S → 6S) and Crown Split (214S → 2K) |

Crown Split inherits its grounded special route and carries the warning in the air. The roster’s 27 jump attacks use ordinary jump-in presentation. Lows, throws and non-striking stance entries have their own presentation.

The review opens with the previous and revised Crown Cut at game speed, then shows both facings and all three arenas, including a held charge, two jump-ins and a low sweep. [Watch at 60 fps](../exports/Project-G-Overhead-Indicator.mp4)

## Verification and capture

```bash
bash scripts/godot.sh --headless --editor --import --quit
bash scripts/godot.sh --headless --audio-driver Dummy --script res://tests/overhead_test.gd -- --test
bash scripts/godot.sh --headless --audio-driver Dummy --script res://tests/overhead_review.gd -- --test --verify
python scripts/capture-overhead-review.py
```

The capture script writes a fresh 60 fps run of the current build to `build/overhead-warning/review.mp4`.
