# Overhead startup warning

A short amber stroke hooks downward over the attacker’s windup. Its dark outline and ivory leading edge keep it legible against bright costumes and stage lighting. The same shape asks the defender to block high across every guild. [Warning artwork](../godot/assets/effects/overhead-cut.svg)

The full mark is visible on the first displayed startup frame. It turns into place over four action ticks and settles by tick six. Smoke’s held charge holds the settled drawing. Contact or interruption clears the mark immediately. A whiff has a tail of up to two active ticks. Reduced motion uses the stationary, full-strength drawing for the same warning window.

Placement follows the attacker’s head, including facing, stage zoom and vertical movement. Fillet’s Crown Split uses five points registered to the illustrated flip, so the stroke follows her upper body as she tucks and extends. Near the HUD the mark moves beside the head. All motion comes from the saved combat state, so pausing, hitstop and rollback reproduce the same frame.

The current move’s guard level and grounded origin determine eligibility. The stock kit contains six qualifying move slots.

| Fighter | Overheads |
| --- | --- |
| Hammer | 236S |
| Smoke | 5D and charged 5[D] |
| Tapper | Dempsey stance heavy slash |
| Fillet | Crown Cut (236S → 6S) and Crown Split (214S → 2K) |

Crown Split inherits its grounded special route and carries the warning in the air. The roster’s 27 jump attacks use ordinary jump-in presentation. Lows, throws and non-striking stance entries have their own presentation.

The review opens with the previous and revised Crown Cut at game speed, then shows the revised cue in live combat, a held charge, two jump-ins and a low sweep. [Watch at 60 fps](../exports/Project-G-Overhead-Indicator.mp4)

## Verification and capture

```bash
bash scripts/godot.sh --headless --editor --import --quit
bash scripts/godot.sh --headless --audio-driver Dummy --script res://tests/overhead_test.gd -- --test
bash scripts/godot.sh --headless --audio-driver Dummy --script res://tests/overhead_review.gd -- --test --verify
python scripts/capture-overhead-review.py
```

The capture script writes a fresh 60 fps run of the current build to `build/overhead-warning/review.mp4`.
