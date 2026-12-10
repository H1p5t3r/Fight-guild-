# Hearth’s grounded sprites

These ImageGen masters use the [forge-orange design sheet](../design-reference.png) for the model and the [empty Stacked Hands guard](../idle/stacked-empty.webp) for the body and the rack. The walk master also guided the retreat. The Kick sheet guided the Slash and Heavy sheets. The separate two-row load master supplies Heavy Slash’s rearward windup.

| Master | Drawings |
| --- | --- |
| neutral.png | Supported rest, inhale, exhale, look down, flex the upper hand, regrip |
| walk.png, retreat.png | Six distance-driven keys per direction |
| kick.png | Standing pommel load, contact, brake; then low pommel load, contact, brake |
| slash.png, heavy.png | Cut, follow-through and recovery keys |
| slash-loads.png | Rearward waist load and raised overhead load |
| slash-passes.png, slash-turn.png, slash-catches.png | Twelve paired-hand poses for the Close Slash retreat, overhead turn, Far Slash pickup and return to support. The short handles register the rigid polearm between the hands. |

Run `python scripts/bake-hearth-ground.py` from the repository root. It uses the roster’s alpha matte pass, registers the grounded sole and upper rack eyelet and writes lossless WebP atlases and world-space collision data. Both this bake and the round-acting bake fit the [billhook head](billhook.webp) to the original Stacked Hands shaft and ferrule. Every drawing uses the same rigid 222-unit pole. Each cel records its pommel and tip relative to the boot pivot. Change the fighter’s step distance in the grounded controller to tune reach. The passing-pose bake lifts the white matte and restores the fingers over the shaft. During Close, Far and Heavy Slash, the renderer sweeps the wood, ferrule, socket, forward axe and recurved bill through the last part of their rotation between registered poses, accounting for the actual step. Each inked contact reuses the clean cel and pivot. The cap or steel head owns the strike rectangle. The body has separate leg, torso/arm and head regions. Runtime composition attaches the five existing weapon-slot sprites to the moving pack.

The personal kit uses four new action masters. `stride-cut.png` contains the cross-step, rear load, horizontal contact and brake for Long Measure. `checks.png` supplies the glove checks, sweep and rising Heavy. `thorn.png` supplies the super stab, brace, jump and captured Hearth. `izuna.png` supplies Alloy’s airborne strikes, clinch, rotation and landing. The cut-in uses the separate `skyhook.png` illustration.

The bake keeps the receiver and dropped pole on separate layers during the mirror capture. The pin uses a chest landmark in each defender’s drawing. Its rotated painted outline meets the pitch before the prone drawing takes over. [Registration and bake](../../../../scripts/hearth_personal_art.py) · [Image prompts and source checksums](generation.json)

[Move design and controls](../../../../docs/hearth-and-alloy.md#playable-grounded-toolkit) · [Animation standard](../../../../docs/attack-animation-standard.md) · [Material smears](../../../../docs/attack-smear-requirements.md) · [Collision rules](../../../../docs/collision-rules.md)

Instruction has its own [cut-in, throw and vault masters](../instruction/) and [generation record](../instruction/generation.json). From the repository root, run `python scripts/bake-hearth-instruction.py` to rebuild the match atlases and grip registration. The throw fits Hearth’s existing billhook to her support hand. Alloy’s vault attaches whichever of the four physical weapons he used last to the six registered gloves. Its material-colored drive smear clears on the following tick while the grip and tip hold position.

The six hit reactions in [hit-reactions.webp](hit-reactions.webp) use the standing guard’s drawing scale. Each row runs from impact through recoil to replant. The rear boot fixes the floor position, the lead fist fixes the billhook, and the pack buckle locates the live weapon stock. Run `python scripts/bake-hearth-reactions.py` from the repository root to rebuild both runtime atlases and their registration data.
