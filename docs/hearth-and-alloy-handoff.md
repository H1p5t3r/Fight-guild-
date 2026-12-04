# Hearth & Alloy handoff

Project G lives in `H1p5t3r/Fight-guild-` on branch `feat/dlc-hearth-and-alloy`. Matches → Hearth & Alloy opens the local DLC bout against Anvil. The live Godot weapon study also covers retrieval and punish windows. Versus has six selectable fighters. The [grounded toolkit](hearth-and-alloy.md#playable-grounded-toolkit) includes standing and crouching pommel Kicks, two-hit retreating close Slash, far Slash, Heavy Slash, a breathing loop, a hand-flex idle break and both walk directions. Match tuning and Versus integration are open. [Full kit brief](hearth-and-alloy.md) · [Design sheet](../art/characters/hearth-and-alloy/design-reference.png) · [Eight-second return clip](../exports/Project-G-Hearth-Alloy-Smoke-Call.mp4)

In the DLC bout, use **← / →** to walk, **↓** to guard, **K / ↓+K** for the pommel strikes, **L** for close or far Slash and **I** for Heavy Slash. A pad uses **A** for Kick and **LT / RT** for the cuts. [Watch the in-game grounded toolkit](../exports/Project-G-Hearth-Grounded-Toolkit.mp4)

At 128 pitch units or closer, **L / LT** gives a pommel check followed by a retreating blade cut. Tap Slash again after either contact to chain Far Slash when the blade connects. The passing drawings track the steel over her shoulder and into the follow-up. [Compare the previous and revised swings in-game](../exports/Project-G-Hearth-Close-Slash.mp4)

## Current animation pass

[Entrance and round-end acting](hearth-and-alloy-round-acting.md) covers the supported arrival, protective loss and two health-based victories. [Watch the in-game capture](../exports/Project-G-Hearth-Alloy-Round-Acting.mp4).

## What to carry into the next drawing

- **The player controls Hearth.** In her selected **B · Stacked Hands** idle, she supports her weight on the polearm planted between her boots. Keep her polearm at 222 pitch units from pommel to tip in every drawing. Far Slash steps 12 units and Heavy Slash lunges 52 at full spacing. One hand leaves the pole to throw from her rack. Her weak close game depends on a gap between her body and the damaging blade of Far Slash and Heavy Slash. [Pose registration and rack slots](../art/characters/hearth-and-alloy/poses.json)
- **Alloy** is the hooded apprentice with two amber eyes. Both wear forge orange (`#E66F18`). He sits on a distant ledge, smoke-bombs away on input and turns the catch straight into a swing. In the 60 Hz preview he appears empty-handed on frame 11, catches on 14 and carries the weapon into the swing on 15, counting from zero. [Drawings and art timing](../art/characters/hearth-and-alloy/acrobatics/motion.json)

| Use This! | Movement and gameplay intent |
| --- | --- |
| Scythe | Rising corkscrew into an upward anti-air sweep. |
| Hatchet | Forward somersault into a strong overhead. Punishable on block. |
| Broadsword | Two-handed butterfly turn into a slow, wide mid. Plus on block for frame traps. |
| Daggers | Fast one-handed cartwheel. The opener crosses behind the target. A second-call dagger strikes from the catch side. Alloy is heavily punishable on block. |

**Calls.** Hearth cancels normals into **Use This! (Weapon)** on Drive with zero added recovery. Alloy acts on his own clock. The opener targets the opponent’s position at input. Hit or block allows one follow-up at Alloy’s location. A whiff ends the chain. After two calls Hearth waits for his retreat. Each weapon keeps a fixed arc. The combo to prove on both sides is **Hearth normal → Daggers → Broadsword → Hearth normal**, with Broadsword sending the opponent back into polearm range.

**Returns.** Every spent weapon sticks in the ground. Alloy retrieves behind both fighters, newest first. Different weapons take separate trips. Two daggers refill together. Running out and pulling a weapon free are safe. On a normal return he is vulnerable from turning home until the rack refills. Back to the Shadows protects the first delivery after a clean hit. Alloy has no HP. Every confirmed hit drops his load and hard-knocks him down for four seconds (240 ticks). On wake-up he resumes collection or can answer **Use This!** with a stocked weapon while his hands are free. [Return rules](hearth-and-alloy.md#returning-weapons) · [Watch the in-game knockdown](../exports/Project-G-Alloy-Hard-Knockdown.mp4)

## Markdown guides for designing a move

| When working on… | Read this |
| --- | --- |
| Model, palette and scale | Check head size, handedness, grips and planted feet in both facings. [Art direction](art-direction.md) · [Sprite production](sprite-production.md) |
| Windup, impact and recovery | Hold the load through startup. Put the biggest extension on first active. Draw the feet, hips and shoulders catching the swing’s weight. [Approved animation standard](attack-animation-standard.md) · [Worked example for Fillet’s sweep](../art/characters/fillet-v1/production/sweep-timing/README.md) |
| Smears and continuity | Follow each material from grip to tip, or along the striking limb. Cross in front of the body and show the same endpoint clean on the next frame. [Proposed smear checklist](attack-smear-requirements.md) |
| Frame data, cancels and reach | Set the inner hitbox edge. Check whiff, hit, block and cancel in both facings at match speed. [Combat rules](combat-rules.md#frame-notation-and-editor) · [Collision rules](collision-rules.md) · [Move Workshop](move-workshop.md#change-hitboxes-during-active-frames) |
| Air attacks, grabs and supers | [Movement transitions](movement-transitions.md) · [Aerial normal dash cancels](air-dash-pause.md) · [Paired throws](paired-throws.md) · [Super animation standard](super-animation-standard.md) |

## Run the current version

From the repo root, run the study or its test. **1–4** call Daggers, Scythe, Hatchet and Broadsword. **Shift + number** simulates a block. **P** tests opponent contact.

```sh
bash scripts/godot.sh --script ../scripts/review-alloy-acrobatics.gd -- --live
bash scripts/godot.sh --headless --script tests/hearth_weapon_rack_test.gd
```

For implementation, follow the prototype’s inventory and timing into the native 60 Hz simulation when adding Versus and rollback. [Weapon rack](../godot/scripts/hearth_weapon_rack.gd) · [Alloy controller](../scripts/alloy-retrieval-study.gd) · [Viewer](../scripts/review-alloy-acrobatics.gd) · [Combat architecture](combat-architecture.md)
