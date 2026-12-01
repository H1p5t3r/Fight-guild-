# Project G sound and pre-fight entrances

The native reel follows the match-day coin from the wrist flick to the table, navigates two menu items, then runs fourteen native match situations with the effects bus audible. Compare Fillet’s knife on hit, on block and against Faultless Defense. Sky Foundry closes the reel with four separately triggered beats. [Watch the native game](../exports/Project-G-Sound-Mix.mp4).

## In the game

- The 74 native combat files cover nine contact materials, swings, defense, counter and punish accents, landings, run and air-dash startups, wall impacts and breakage, and Burst. Each material has three contact takes and two swings. The mixer uses the striking surface assigned to the attack drawing, including the finishing surface inside grabs. Smoke’s elemental releases and authored projectile contacts retain their own material.
- Ordinary block has a short wooden knock, Faultless Defense has a bright ringing tail and guard break has a descending sequence of cracks. A punish adds a tight double tap beneath the weapon sound. Wall contact creaks under the initial impact. A break adds staggered fragments that fall away over the next eight tenths of a second.
- An intake starts on the accepted Burst input. The Blue pressure wave opens low and the Gold wave carries a brass ring. Both release once on action frame eight, including on whiff. Run and air-dash sounds follow the same accepted movement as their dust and line effects.
- All 45 beats across the twelve supers use the existing animation/contact events. The 23 Workshop samples and all three menu/title files also received the new mix. The coin-toss track follows the 0.84-second wrist flick, 2.45-second table contact and 2.93-second ticket movement.
- The saved effects volume and mute control are available under **Sound**. **Preview effect** includes 19 selections. The combat mixer plays confirmed events, discards corrected predictions and caps simultaneous voices at sixteen.

[Material recordings and credits](../art/audio/foley/README.md)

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

Run the following from the repository root. The audio mix needs Python, NumPy, SciPy and FFmpeg. The entrance book and film also use Pillow, ReportLab and DejaVu Sans.

```sh
python scripts/project_sfx.py
python scripts/build-character-intro-options.py
bash scripts/godot.sh --headless --editor --import
bash scripts/godot.sh --headless --script res://tests/feedback_test.gd -- --test
bash scripts/godot.sh --headless --script res://tests/dash_startup_test.gd -- --test
bash scripts/godot.sh --headless --script res://tests/sound_mix_review.gd -- --test --verify --output /tmp/project-g-sound-events.json
```

To record native footage, use Godot Movie Maker at 60 FPS with the same review script. Its standalone `--menu` argument runs the live coin toss and menu. Without that argument, it records the fourteen match situations. The animation board images, playing order, acting beats and sound cues live in [the entrance source directory](../art/character-intros/).
