# Main Event

The home illustrations feature Shark and Anvil, Smoke and Tapper, and Fillet and Hammer. Each new color painting uses the two fighters’ game artwork as character reference. The full-width masters in `godot/assets/ui/main-event` leave room at the left for the commands. The in-game shader adjusts the shadow beneath the text and applies a short camera settle.

The opening uses a 12-frame detail from one illustration, followed by six shots of the playable fighters. `exchanges.json` records the 60 Hz inputs, first and last exposed ticks, camera zoom and camera center for each shot. These are excerpts from the three Project G exhibition games. The native renderer uses the workshop revision selected by the game. Each film ends with the bout selected on the home screen.

To recreate the three films and their navigation sounds, use Godot 4.6.3 with the native combat extension built, FFmpeg, NumPy and SciPy. From the repository root run the following on a machine with a rendering display.

```bash
mkdir -p /tmp/project-g-main-event
for pair in 0 1 2; do
    godot --path godot --write-movie "/tmp/project-g-main-event/final-$pair.avi" \
        --fixed-fps 60 --script "$PWD/art/ui/main-event/capture.gd" -- --test --pair "$pair"
done
python art/ui/main-event/master.py /tmp/project-g-main-event
```

To record the game opening, switch the featured bout, and enter a local match through the menus, run the native review at 30 fps.

```bash
godot --path godot --write-movie /tmp/project-g-main-event/review.avi --fixed-fps 30 \
    --script res://tests/ink_menu_review.gd -- --test --fight-card-review
```
