# Hearth & Alloy handoff

Project G lives in `H1p5t3r/Fight-guild-` on branch `feat/dlc-hearth-and-alloy`. Matches → Hearth & Alloy lets you choose a pitch area and either Anvil (CPU) or a second local Hearth. The live Godot weapon study also covers retrieval and punish windows. Versus has six selectable fighters. The [grounded toolkit](hearth-and-alloy.md#playable-grounded-toolkit) includes standing and crouching pommel Kicks, two-hit retreating close Slash, far Slash, Heavy Slash, a breathing loop, a hand-flex idle break and both walk directions. The first-frame guard test passes for the Daggers → Broadsword pickup. Final balance and integration with the six-fighter Versus roster and rollback are open. [Full kit brief](hearth-and-alloy.md) · [Design sheet](../art/characters/hearth-and-alloy/design-reference.png) · [Eight-second return clip](../exports/Project-G-Hearth-Alloy-Smoke-Call.mp4)

In the DLC bout, use **← / →** to walk, **↑** to jump, **↓** to crouch and guard, **J / ↓+J** for Punch, **K / ↓+K** for the pommel strikes, **L** for close or far Slash and **I** for Heavy Slash. A pad uses **A** for Kick and **LT / RT** for the cuts. [Watch the in-game grounded toolkit](../exports/Project-G-Hearth-Grounded-Toolkit.mp4)

At 128 pitch units or closer, **L / LT** gives a pommel check followed by a retreating blade cut. Tap Slash again after either contact to chain Far Slash when the blade connects. The passing drawings track the steel over her shoulder and into the follow-up. [Compare the previous and revised swings in-game](../exports/Project-G-Hearth-Close-Slash.mp4)

## Current in-game review

Hearth’s connected forward and back throws each play for 160 frames. Hearth has 18 drawings for each direction. Alloy has 18 for the forward throw and 24 for the back throw, including six drawings for the turn out of his inverted kick. A defending Hearth has six recoil drawings. During her descent the billhook slides through four additional grip positions so the ferrule clears the floor. The choreography pins each strike to the receiver’s chest. If Alloy was busy at capture, Hearth finishes the solo throw. The review shows both throws at match speed, their half-speed replays and the solo version after a punished Hatchet. [Throw review](../exports/Project-G-Hearth-Alloy-Throws.mp4) · [Timing and rules](hearth-and-alloy.md#aerial-weapon-calls-throws-and-burst) · [Choreography](../godot/scripts/hearth_throw.gd) · [Sprite baker](../scripts/hearth_throw_art.py) · [Additional pose landmarks](../scripts/hearth_throw_breakdowns.py) · [Drawing masters](../art/characters/hearth-and-alloy/throws/)

Both local matchups have aerial **Use This!**, directional normal throws and Hearth’s Burst. A weapon call holds her height and backs her up 24 units in four frames. A forward throw or side-switching back throw resets the gap to 340 units, including at the walls. For combat timings and inputs, see the [keepaway kit](hearth-and-alloy.md#aerial-weapon-calls-throws-and-burst). The [gameplay review](../exports/Project-G-Hearth-Keepaway.mp4) shows all three additions. [Rules](../godot/scripts/hearth_defense.gd) · [Throw and Burst drawing registration](../scripts/hearth_defense_art.py) · [Regression tests](../godot/tests/hearth_defense_test.gd)

Both local fights support Hearth’s short hop, forward and backward air dashes, and four jumping normals. P1 uses **↑ / Space**, P2 uses **W / E**, and either pad uses **up / L3**. Hold away to dash back. The last three clips in the review pair the DLC controller with native Smoke to compare an empty hop, a forward dash and a back dash against live attacks. The spacing study runs separately from the match selector. [Air controls and frame data](hearth-and-alloy.md#short-hop-air-dash-and-jumping-normals) · [60 fps aerial review](../exports/Project-G-Hearth-Aerial-Kit.mp4)

For animation changes, edit the [air masters](../art/characters/hearth-and-alloy/air/) and the [wrist, rack, pivot and collision registrations](../scripts/hearth_air_art.py), then run `python3 scripts/hearth_air_art.py`. Run `bash scripts/godot.sh --headless --script res://tests/hearth_air_test.gd` to check both player sides, cancel timing, takeouts and Smoke’s four long-range specials. The gameplay recording uses [review-hearth-air.gd](../scripts/review-hearth-air.gd).

Hearth now has standing and crouching Punch, a low sweep, a rising Heavy, jumps, **236S Long Measure**, **236236S Skewered!** and **214214Hs Instruction** in both local matchups. Skewered! recalls Alloy immediately even from his four-second knockdown and preserves each unstocked weapon for retrieval. Instruction accepts up to four calls, including repeats and field weapons, during its freeze. The bag leaves Hearth actionable. Only a final clean hit gives Alloy his vault. Only weapons he caught need a new return trip, in first-use order. Uncaught satchel weapons go straight back to stock on an interruption. There are 18 gameplay frames between the end of one programmed swing’s recovery and the next catch. The kit notes include its frame data, guard rules and both players’ controls. [Instruction and its match review](hearth-and-alloy.md#instruction) [Personal moves](hearth-and-alloy.md#hearths-personal-moves) · [60 fps gameplay](../exports/Project-G-Hearth-Long-Measure-Skyhook.mp4)

The Alloy recovery reel shows all four spinning throws at match speed, the invincibility colors on both players, and Alloy rolling back after Anvil punishes a blocked Hatchet. The replay shows the roll at one-third speed and compares the same Hatchet pose on hit and block. [Watch the 60 fps Alloy recovery review](../exports/Project-G-Alloy-Recovery.mp4)

The fieldwork reel shows the four rebuilt strikes at match speed, a quarter-speed look at the weapon arcs and two independently controlled Alloys at Netmakers’ Landing. The final exchange shows Hearth’s billhook in Far Slash and Heavy Slash. [60 fps gameplay](../exports/Project-G-Alloy-Fieldwork.mp4) · [Weapon and contact sheet](../exports/Project-G-Alloy-Forged-Weapons.webp)

For a mirror, pick **Hearth & Alloy · Player 2**. P1 uses the usual bindings. P2 uses **A / D** to walk, **S** to guard low, **V / F / G / H** to attack and **R / T / Y / U** for Daggers, Scythe, Hatchet and Broadsword. Hold away for a standing guard. Two connected pads use the same button layout, one per player. P2 wears a blue-green alternate. Each apprentice keeps his own inventory, smoke, exposure windows and delivery. [Mirror bout](../godot/scripts/hearth_mirror_bout.gd)

The earlier review covers Hearth’s polearm load, Anvil’s blocked Heavy punish and both victory takes. [Polearm and victory reel](../exports/Project-G-Hearth-Alloy-Weapon-Pass.mp4)

[Watch the earlier DLC bout review](../exports/Project-G-Hearth-Alloy-DLC-Audit.mp4). It shows the supported entrance, the close Slash chain into Heavy, the Daggers → Broadsword pickup in both facings, Anvil punishing a blocked Hatchet, Scythe and a two-weapon Takeout. The review sets starting positions, health and defensive timing between examples. Each contact, delivery, knockdown and round change plays through the local match controller.

At starting gaps of 170, 205 and 236 pitch units, **f.S → Daggers → Broadsword → f.S** stays a combo against first-frame guard on either side. First-active block advantage for Alloy is **−30 Daggers, −5 Scythe, −12 Hatchet and +4 Broadsword**. Hearth can continue moving or attacking on her own clock. These values are provisional. [Move timing and strike arcs](hearth-and-alloy.md#starting-weapons) · [Live match regression](../godot/tests/hearth_bout_test.gd)

[Entrance and round-end acting](hearth-and-alloy-round-acting.md) covers the three-line entrance, protective loss and two health-based victories. The floor weapons and the five visible rack slots keep their inventory through the result.

## What to carry into the next drawing

- **The player controls Hearth.** In her selected **B · Stacked Hands** idle, she supports her weight on the polearm planted between her boots. Keep her billhook at 222 pitch units from pommel to point in every drawing. The axe faces the opponent in guard, with the open billhook behind the shaft and the point above it. Use the [painted billhook master](../art/characters/hearth-and-alloy/ground/billhook.webp) and [in-game registration](../exports/Project-G-Hearth-Billhook.webp). Far Slash steps 12 units and Heavy Slash lunges 52 at full spacing. One hand leaves the pole to throw from her rack. Her weak close game depends on a gap between her body and the damaging blade of Far Slash and Heavy Slash. [Pose registration and rack slots](../art/characters/hearth-and-alloy/poses.json)
- **Alloy** is the hooded apprentice with two amber eyes. Both wear forge orange (`#E66F18`). He sits on a distant ledge, smoke-bombs away on input and turns the catch straight into a swing. In the 60 Hz preview he appears empty-handed on frame 31, catches on 34 and carries the weapon into the swing on 35, counting from zero. [Source drawings and timing](../art/characters/hearth-and-alloy/acrobatics/motion.json) · [Weapon drawings, grip sockets and smear registration](../scripts/bake-alloy-weapon-heads.py)

| Use This! | Movement and gameplay intent |
| --- | --- |
| Scythe | Low catch and rear-leg drive into an upward anti-air sweep. |
| Hatchet | Forward somersault into a strong overhead. Punishable on block. |
| Broadsword | Two-handed butterfly turn into a slow, wide mid. Plus on block for frame traps. |
| Daggers | Fast one-handed cartwheel. The opener crosses behind the target. A second-call dagger strikes from the catch side. Alloy is heavily punishable on block. |

**Calls.** Hearth cancels normals into **Use This! (Weapon)** on Drive with zero added recovery. Heavy Slash takes 32 frames to start and permits the cancel on hit. On block the defender has a 36–40 frame punish window, depending on the active tick. Alloy acts on his own clock. The opener targets the opponent’s position at input. Hit or block allows one follow-up at Alloy’s location. A whiff ends the chain. After two calls Hearth waits for his retreat. Each weapon keeps a fixed arc. The tested combo is **Hearth normal → Daggers → Broadsword → Hearth normal**, with Broadsword sending the opponent back into polearm range.

**Returns.** Every spent weapon sticks in the ground. Alloy retrieves behind both fighters. Ordinary calls return newest first. Instruction prioritizes the order the player entered. Different weapons take separate trips. Two daggers refill together. Running out and pulling a weapon free are safe. On a normal return he is vulnerable from turning home until the rack refills. Back to the Shadows protects the first delivery after a clean hit. Alloy has no HP. A confirmed punish drops his load and hard-knocks him down for four seconds (240 ticks). Skewered! can recall him during this period. His colors dull immediately on protection. The last 32 ticks take him over his shoulder and back into the retrieval lane. On wake-up he resumes collection or can answer **Use This!** with a stocked weapon while his hands are free. [Return rules](hearth-and-alloy.md#returning-weapons) · [Watch the in-game knockdown](../exports/Project-G-Alloy-Hard-Knockdown.mp4)

## Markdown guides for designing a move

| When working on… | Read this |
| --- | --- |
| Model, palette and scale | Check head size, handedness, grips and planted feet in both facings. [Art direction](art-direction.md) · [Sprite production](sprite-production.md) |
| Windup, impact and recovery | Hold the load through startup. Put the biggest extension on first active. Draw the feet, hips and shoulders catching the swing’s weight. [Approved animation standard](attack-animation-standard.md) · [Worked example for Fillet’s sweep](../art/characters/fillet-v1/production/sweep-timing/README.md) |
| Smears and continuity | Follow each material from grip to tip, or along the striking limb. Cross in front of the body and show the same endpoint clean on the next frame. [Proposed smear checklist](attack-smear-requirements.md) |
| Frame data, cancels and reach | Set the inner hitbox edge. Check whiff, hit, block and cancel in both facings at match speed. [Combat rules](combat-rules.md#frame-notation-and-editor) · [Collision rules](collision-rules.md) · [Move Workshop](move-workshop.md#change-hitboxes-during-active-frames) |
| Air attacks, grabs and supers | [Movement transitions](movement-transitions.md) · [Aerial normal dash cancels](air-dash-pause.md) · [Paired throws](paired-throws.md) · [Super animation standard](super-animation-standard.md) |

## Run the current version

From the repo root, launch the game with `bash scripts/godot.sh` and select **Matches → Hearth & Alloy**. **1–4** call Daggers, Scythe, Hatchet and Broadsword. The separate weapon study also accepts **Shift + number** for a scripted block and **P** for a test hit on Alloy.

```sh
bash scripts/godot.sh --script ../scripts/review-hearth-bout.gd -- --weapon-pass
bash scripts/godot.sh --script ../scripts/review-alloy-acrobatics.gd -- --live
bash scripts/godot.sh --headless --script tests/hearth_bout_test.gd
bash scripts/godot.sh --script ../scripts/review-alloy-recovery.gd
bash scripts/godot.sh --script ../scripts/review-alloy-fieldwork.gd
bash scripts/godot.sh --headless --script tests/hearth_fieldwork_test.gd
bash scripts/godot.sh --script ../scripts/review-hearth-personal.gd
bash scripts/godot.sh --headless --script tests/hearth_personal_test.gd
bash scripts/godot.sh --headless --script tests/hearth_ground_test.gd
bash scripts/godot.sh --headless --script tests/hearth_weapon_rack_test.gd
```

The local opponent and input loop live in the bout. Reuse the tested weapon and inventory rules when moving this fighter into the native Versus simulation. [Local bout](../godot/scripts/hearth_bout.gd) · [Hearth’s normals](../godot/scripts/hearth_ground.gd) · [Alloy’s controller](../godot/scripts/alloy_controller.gd) · [Weapon rack](../godot/scripts/hearth_weapon_rack.gd) · [Combat architecture](combat-architecture.md)
