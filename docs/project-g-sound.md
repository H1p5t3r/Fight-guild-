# Project G sound and pre-fight entrances

The comparison alternates the previous mix and the library mix over the same Godot inputs, with the effects slider at 65% in both takes. Fillet’s sequence plays the same knife on a clean hit, block and Faultless Defense. After Anvil’s wall break, the last six seconds play an uninterrupted Fillet–Shark exchange with the new effects and the match theme. [Watch the 60 fps comparison](../exports/Project-G-Library-Foley.mp4).

## In the game

- Native combat uses 79 files. Each of the ten materials has three contact takes and two swings. Tapper’s staff gets a wooden knock and a small metal catch. Anvil’s shield rings, Hammer’s maul lands low with a scatter of grit, and Fillet’s blades cut across a short body impact.
- Shark’s Tidebreak releases with displaced water. On a clean hit the water lands over a low thump. On guard the splash sits beneath the block or Faultless Defense cue. Earlier Workshop kits with a different move in that slot retain their original sound routing.
- Ordinary block is short and dry. Faultless Defense has a glass attack with a trailing metal ring. Blue Burst uses a pressure thump and a rush of air. Gold Burst adds a bell. A wall break carries material fragments across the flight.
- All 45 beats in the twelve supers, the 22 entrance tracks, four victory props, three title and menu effects and 25 Workshop effects use the same offline library workflow. For the title, the coin leaves the hand at 0.84 seconds and strikes the table at 2.45. The ticket slides at 2.93.
- **Sound → Preview effect** offers 20 selections. The mixer plays confirmed events, cancels a swing tail on its own impact and caps simultaneous voices at sixteen.

[Source recordings and licenses](../art/audio/foley/README.md) · [Credits included with downloads](../licenses/Audio-Foley.txt).

## Pre-fight entrances

The six selected entrances play in versus matches with captioned dialogue, footsteps and prop sounds. Smoke and Fillet now use their entrance storyboards. The smoke retreat and lift, honing strokes, spinning steel, floor contact and double draw have their own sound cues. The original book and 3.5-second sound sketches preserve the other options. [Watch all six fighters, with Smoke and Fillet opening in both orders](../exports/Project-G-Fighter-Entrances.mp4) · [Recording and animation notes](character-entrances.md)

| Fighter | A · Personal ritual | B · On the pitch | C · The challenge | Selected concept |
| --- | --- | --- | --- | --- |
| Anvil | Rivet test | Dead ball | Open invitation | C |
| Hammer | Chalk up | Set the line | Captain’s call | A |
| Smoke | Check the sample | Through the fog | Measure the air | B |
| Tapper | Last call | Back in touch | Knock twice | A |
| Shark | Take up slack | Sole control | Past the mark | B |
| Fillet | Blade mirror | Off the rail | One clean note | C |

The final acting beat returns both hands, weapons and personal equipment to the match guard. Tapper rehooks his tankard before taking the staff. Shark’s straight hair settles at his rope belt. The line, rail, crate and ball are sideline dressing.

[Illustrated options](../exports/Project-G-Character-Intro-Options.pdf) · [Timed foley sketches](../exports/Project-G-Intro-Sound-Sketches.mp4)

## Rebuild

Run the following from the repository root. The audio mix needs Python, NumPy, SciPy, Pillow and FFmpeg. The entrance book and film also use Pillow, ReportLab and DejaVu Sans.

```sh
python scripts/project_sfx.py
python scripts/build-character-intro-options.py
bash scripts/godot.sh --headless --editor --import
bash scripts/godot.sh --headless --script res://tests/feedback_test.gd -- --test
bash scripts/godot.sh --headless --script res://tests/dash_startup_test.gd -- --test
bash scripts/godot.sh --headless --script res://tests/sound_mix_review.gd -- --test --verify --output /tmp/project-g-sound-events.json
```

To record native footage, use Godot Movie Maker at 60 FPS with the same review script. Its standalone `--menu` argument runs the live coin toss and menu. Without that argument, it records the sixteen match situations. The animation board images, playing order, acting beats and sound cues live in [the entrance source directory](../art/character-intros/).
