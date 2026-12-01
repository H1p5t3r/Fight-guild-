# Pre-fight entrances

Both players enter the same view of the pitch. Player one walks to their mark, performs the first half of their entrance and addresses their opponent. They hold their own listening idle throughout player two’s arrival. Player two completes their gesture and answers. Player one gets the last line. Both finish their animations on a shared cue and settle into their actual frame-zero gameplay guards.

The selected match theme and the first spoken stadium call start together after the finishes. The game opens controls on “Break the line!” A fresh press of **Skip intros** moves directly to the announcer. Training and Development have their short start. Subsequent Scrums retain their score and countdown. Online peers agree on the take and wait for one another before the countdown and before release.

[Watch all six fighters in three native matches](../exports/Project-G-Fighter-Entrances.mp4)

| Fighter | Entrance and listening pose | Shared finish |
| --- | --- | --- |
| Anvil | Turns his shield edge-on and leaves an open palm towards his opponent. | Draws the hand back and braces behind the shield. |
| Hammer | Plants his maul, dusts his gauntlets and listens over the upright haft. | Regrips the maul and drops into guard. |
| Smoke | Floats in through ankle-height vapour. Her coat tails and hair settle around her as she listens. | Gathers her trailing costume and settles into her hovering guard. |
| Tapper | Sets his tankard on a crate and waits with the empty hand extended. | Reclaims his tankard and brings the staff around. |
| Shark | Stops a rolling ball under his forward boot and balances on the planted leg. | Rolls the ball back and squares up with his polearm. |
| Fillet | Brings the spines of her blades together. The blades remain visible as she listens. | Opens them apart and lowers into guard. |

## Recorded exchanges

There are two three-line exchanges for each of the 36 ordered matchups, including mirrors. Reversing a matchup changes who opens. Returning to a local pairing alternates takes within the session. The recording sheet groups all 216 cues by actor and gives the lines immediately before and after each cue. Rebuild it with `python scripts/export-entrance-lines.py`. [Recording script](../exports/Project-G-Entrance-Recording-Script.csv)

The native game includes six synthetic guide voices and a separate announcer. A mono Ogg Vorbis recording placed in `godot/assets/entrances/voices/` overrides its guide cue. In the first take of Tapper versus Hammer, the filenames are `tapper-hammer-a-p1.ogg`, `tapper-hammer-a-p2.ogg` and `tapper-hammer-a-p1-return.ogg`. The recorded duration drives the timeline. The guide envelope also times body accents during speech. Voice, footsteps and props use the effects volume. The selected fighter theme uses the music volume.

The guide bank uses Kokoro-82M v1.0 and the A read for each fighter. The original A/B auditions remain available for casting. To rebuild the native bank, use Python with NumPy, SciPy, FFmpeg, ONNX Runtime and `kokoro-onnx==0.6.1`. [Casting sheet](../art/character-intros/voice-auditions.json) · [Model and license](https://github.com/thewh1teagle/kokoro-onnx#license)

```sh
python scripts/render-entrance-auditions.py --model MODEL.onnx --voices VOICES.bin --game-bank --output godot/assets/entrances/voices
```

## Drawing and capture

The walk-in, gesture, listening, speaking and finishing clips contain 1,745 registered full-body frames across the roster. The countdown adds 558 frames of guard movement drawn from the six gameplay idles. The game advances one slot per 60 Hz movement tick. Each fighter has six new walk keys and six new listening and speaking keys, plus the approved ritual drawings. Offline interpolation uses painted contours, knee and boot registrations, and optical flow. A sheet-wide scale preserves stature. A fighter’s last frame comes from their native standing guard at the gameplay pivot. Wind and Smoke’s hover continue through the calls. The guard loop lands back on the same neutral drawing when the fight opens. The pitch projection is calculated from the starting positions and viewport and held for the entire exchange.

The 72-tick approach includes two walking cycles. The first ritual lasts 80–112 ticks, depending on the fighter. Each listening loop lasts 60 ticks. The three recordings determine the length of the exchange. Both finishing gestures start on the same tick, with the shorter one settling first. The announcer waits for both. The guide exchanges take about 12–15 seconds before the first call.

The editable source drawings are in `art/character-intros/entrance-sheets/`. The pitch baker needs Pillow, NumPy, SciPy, OpenCV 4.12 and FFmpeg for the recorded Foley materials. A new source sheet can be registered with `--sources DIRECTORY`. The default uses the archived, cleaned keys.

```sh
python scripts/bake-pitch-entrances.py
bash scripts/godot.sh --headless --editor --import
bash scripts/godot.sh --write-movie entrances.avi --fixed-fps 60 --script res://tests/character_entrance_review.gd -- --test > entrances.log
python scripts/cut-entrance-review.py entrances.avi entrances.log exports/Project-G-Fighter-Entrances.mp4
```

The recorder enters the normal local match selector and records the live effects, dialogue, announcer and music buses. The cut removes menu and loading intervals between the three complete match entrances. Use `--pair 4,3` after `--test` to record only Shark versus Tapper.
