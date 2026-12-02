# Overhead startup warning

A tapered amber crescent hooks downward above the attacker. Its open center and pointed ends follow the original brush drawing. A slightly deeper band through the bend and a longer ivory highlight help it read against the crowd and costumes. [Warning artwork](../godot/assets/effects/overhead-cut.svg)

The crescent appears at full opacity on the first startup frame. It turns into the swing over four ticks, settles by tick six and holds through startup, including Smoke’s charge. Contact or interruption clears it immediately. On a whiff it fades for up to two active ticks. Reduced motion uses the resting crescent throughout the same window.

Placement follows the attacker’s head. Fillet’s Crown Split uses five points from her illustrated flip to keep the crescent with her as she tucks and extends. At long range its resting width has a 44-pixel floor in the smallest supported arena. It slides beside the head near the HUD. Simultaneous overheads separate toward their respective fighters when the marks would overlap. The saved combat state drives these rules through pause, hitstop and rollback.

The current move’s guard level and grounded origin determine eligibility. The stock kit contains six qualifying move slots.

| Fighter | Overheads |
| --- | --- |
| Hammer | 236S |
| Smoke | 5D and charged 5[D] |
| Tapper | Dempsey stance heavy slash |
| Fillet | Crown Cut (236S → 6S) and Crown Split (214S → 2K) |

Crown Split inherits its grounded special route and carries the warning in the air. The roster’s 27 jump attacks use ordinary jump-in presentation. Lows, throws and non-striking stance entries have their own presentation.

The review opens with the original crescent and the revised crescent on the same Crown Cut at game speed, then shows both facings and all three arenas, including a held charge, two jump-ins and a low sweep. [Watch at 60 fps](../exports/Project-G-Overhead-Indicator.mp4)

## Verification and capture

```bash
bash scripts/godot.sh --headless --editor --import --quit
bash scripts/godot.sh --headless --audio-driver Dummy --script res://tests/overhead_test.gd -- --test
bash scripts/godot.sh --headless --audio-driver Dummy --script res://tests/overhead_review.gd -- --test --verify
python scripts/capture-overhead-review.py
```

The capture script writes a fresh 60 fps run of the current build to `build/overhead-warning/review.mp4`.
