# Project G documentation

## Play and build

| I want to… | Start here |
| --- | --- |
| Run the PC game or troubleshoot the editor | [Native play guide](play-native.md) · [Build and export on Linux](play-native.md#build-and-export-on-linux) |
| Play locally, play online or rematch | [Menu flow](menu-flow.md) · [Controller setup](input-controls.md) · [Direct online play](play-native.md#direct-online-prototype) |
| Practice a punish or learn a route | [Training and frame step](training-lab.md) · [Combo trials](combo-trials.md) · [Recorded combo routes](combo-showcase-2026-11-25.md) |
| Watch the game or review recent changes | [Gameplay and art recordings](../exports/README.md) · [Open work](backlog.md) |

## Combat and kits

For the values loaded by the game, follow the file named in the [active Workshop batch](../godot/data/workshop/current.json). The [generated move tables](move-stats.md) describe the starter data. Locally saved edits can also change what runs in your match. [Move Workshop guide](move-workshop.md)

| Topic | Guides |
| --- | --- |
| Hits, cancels and combos | [Combat rules](combat-rules.md) · [Gatlings and damage scaling](combo-decay.md) · [Collision](collision-rules.md) |
| Defense and movement | [Momentum, FD and Burst](momentum-defense.md) · [Air dashes and cancels](air-dash-pause.md) · [Paired throws](paired-throws.md) · [Knockdown and walls](recovery-and-walls.md) |
| Anvil and Hammer | [Anvil’s armor and grabs](anvil-grappler.md) · [Hammer’s Break Step](hammer-kit.md) |
| Smoke and Tapper | [Smoke’s clouds and teleports](smoke-design.md) · [Tapper’s stance](tapper-design.md) |
| Shark and Fillet | [Shark’s line and Reel In](../art/characters/shark-kit-v2/README.md) · [Fillet’s Wound and captures](fillet-v1-implementation.md) · [Carving Arc, bleed and Tidebreak](signature-moves.md#carving-arc-and-tidebreak) |
| Supers | [Inputs and costs for all six fighters](supers.md) · [Super-freeze presentation](super-freeze-presentation.md) |
| Hearth and Alloy DLC | [Branch handoff and play instructions](https://github.com/H1p5t3r/Fight-guild-/blob/feat/dlc-hearth-and-alloy/docs/hearth-and-alloy-handoff.md) · [DLC kit and frame data](https://github.com/H1p5t3r/Fight-guild-/blob/feat/dlc-hearth-and-alloy/docs/hearth-and-alloy.md) |

## Art, sound and engineering

- Draw a move using the approved animation standard. The separate smear checklist records the proposed acceptance criteria. [Attack animation standard](attack-animation-standard.md) · [Smear checklist](attack-smear-requirements.md) · [Sprite production](sprite-production.md) · [Super animation standard](super-animation-standard.md)
- Match the character to the approved model and equipment. [Six-fighter reference PDF](../exports/character-reference-guides.pdf) · [Fillet and Shark model guides](fillet-shark-references.md) · [Art direction](art-direction.md)
- Check how a fighter moves between actions, reacts to contact and enters the pitch. [Movement transitions](movement-transitions.md) · [Receiver reactions](receiver-reactions.md) · [Character entrances](character-entrances.md)
- Work on stage, menu or sound presentation. [Stage art and guild routes](stage-art.md) · [Menu style](menu-style.md) · [Combat feedback](combat-feedback.md) · [Sound effects and sources](project-g-sound.md) · [Fighter music](fighter-music.md)
- Trace a game rule from Godot to the deterministic C++ simulation. [Combat architecture](combat-architecture.md) · [Tuning and input buffers](combat-tuning.md) · [Native verification script](../scripts/test-godot.sh)

## Design history

The backlog tracks open work. Earlier checklists, move submissions and reference studies preserve the decisions behind the current build. [Open work](backlog.md) · [Development history](backlog-history.md) · [November presentation plan](presentation-roadmap.md) · [Original game concept](game-concept.md) · [Move batches](move-batches/) · [Research](research/) · [Archived art](../art/archive/README.md)
