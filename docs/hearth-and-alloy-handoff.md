# Hearth and Alloy handoff

Hearth is the playable Blacksmith. Her billhook controls the space beyond the shaft. Alloy waits on a stage ledge, then catches and attacks with the weapon Hearth throws. Each has an independent action clock. [Design sheet](../art/characters/hearth-and-alloy/design-reference.png) · [Full kit and frame data](hearth-and-alloy.md)

## Run the current version

Use branch `feat/dlc-hearth-and-alloy`. From the repo root, launch with `bash scripts/godot.sh`, then choose **Versus → Hearth & Alloy → Fight**. Setup offers CPU Anvil, Fillet and Smoke, local and online Hearth mirrors, and nine pitch areas. Fillet closes to jab range and can turn to punish a blocked Daggers call. Smoke walks into range for her Obsidian, Sabre and Cleaver casts. The mixed bouts read the CPU’s melee, projectile and body boxes from the active Workshop build. Each captain has 1,000 HP. Hearth’s move tables use percentage points (one point deals 10 HP). Fillet and Smoke deal the exact damage and chip values from the active kit. Online mirrors run on the shared rollback session and native ENet transport. Human-controlled mixed roster matchups and the shared fighter selector are still open. [PC setup](play-native.md) · [Bout setup](../godot/scripts/hearth_bout_setup.gd) · [Shared roster](../godot/scripts/combat_model.gd)

For an online mirror, choose **Hearth mirror · Host online** on one PC and **Hearth mirror · Join online** on the other. Enter the host address and use the same UDP port (default 7042). The host chooses the pitch. Each person uses the Player 1 controls on their own PC. After the match, both players press Enter or A to rematch. [Loopback match and rematch test](../godot/tests/hearth_peer_test.gd)

| DLC bout controls | Player 1 | Player 2 in a mirror | Gamepad |
| --- | --- | --- | --- |
| Move / jump / crouch | Arrow keys | A/D, W, S | D-pad or left stick |
| Dash | Space | E | L3 |
| Punch / Kick / Slash / Heavy | J / K / L / I | V / F / G / H | B / A / LT / RT |
| Daggers / Scythe / Hatchet / Broadsword | 1 / 2 / 3 / 4 | R / T / Y / U | X / Y / LB / RB |
| Forward or back throw | Toward or away + J+K | Toward or away + V+F | Toward or away + B+A |
| Burst | N | B | R3 |

## What to carry into the next drawing

- **Hearth.** Use the approved B *Stacked Hands* stance. She rests her weight on the planted polearm. Keep it 222 pitch units from pommel to point, with the axe facing the opponent in guard. Register both hands, the grounded boot and the rack eyelet. Far Slash and Heavy Slash hit with the blade and leave a gap along the shaft. Heavy Slash can call Alloy on hit and gives the defender a punish on block. [Billhook master](../art/characters/hearth-and-alloy/ground/billhook.webp) · [Polearm geometry and block recovery](hearth-and-alloy.md#hearths-standing-polearm-normals)
- **Alloy.** Keep his hooded face, amber eyes and forge-orange cloth. His perch changes with the fight. He leaves in smoke, arrives just before the catch and turns the catch into an acrobatic swing. Dull his colors during invulnerability. In a mirror, each Alloy has his own perch, palette and weapon inventory. [Acrobatics and visual design](hearth-and-alloy.md#alloys-acrobatics) · [Drawings and grip registration](../scripts/bake-alloy-weapon-heads.py)
- **Use This!** The opener targets the opponent’s position at input. A hit or block allows one follow-up at Alloy’s position. Opening Daggers crosses behind the target. Second-call Daggers strikes from the catch side. Ground calls add zero recovery to Hearth. An air call stalls her height and sends her backward 24 units over four frames. [Call rules](hearth-and-alloy.md#use-this) · [Air calls and throws](hearth-and-alloy.md#aerial-weapon-calls-throws-and-burst)
- **Collection and punishment.** Discarded weapons stick where they land. Alloy is safe on the way out to collect them. A normal return exposes him on the way home. A clean hit grants Back to the Shadows for the first delivery. A punish knocks him down for 240 frames. Different weapons take separate trips. One dagger delivery refills both uses. [Weapon return rules](hearth-and-alloy.md#returning-weapons)
- **Supers.** Skewered! recalls Alloy even from knockdown. Instruction accepts up to four calls, including repeats. Hearth can act when the bag leaves her hands. Only weapons used in the sequence need new returns, in first-use order. [Personal moves](hearth-and-alloy.md#hearths-personal-moves) · [Instruction timing, lockouts and finisher](hearth-and-alloy.md#instruction)

## Current in-game review

Both normal throws take **160 frames from capture to release** at 60 Hz. The defender has six frames to tech. Alloy’s two strikes land on frames 72 and 104. Both directions finish 340 units apart. If Alloy is busy or down at capture, Hearth completes the throw herself. The recording shows both directions at match speed and half speed, then the solo version. [Throw recording](../exports/Project-G-Hearth-Alloy-Throws.mp4) · [Choreography](../godot/scripts/hearth_throw.gd) · [Sprite baker](../scripts/hearth_throw_art.py) · [Pose landmarks](../scripts/hearth_throw_breakdowns.py)

For a combo regression, use **f.S → Daggers → Broadsword → f.S** against first-frame guard. The live test covers starting gaps of 170, 205 and 236 pitch units in both facings. Those are the cases to preserve when adjusting the blade’s dead zone or the Broadsword sendback. [Live bout test](../godot/tests/hearth_bout_test.gd) · [DLC gameplay recordings](../exports/README.md#hearth-and-alloy)

The fieldwork suite checkpoints Alloy on every tick of Daggers → Broadsword and replays the hit retreat, blocked punish, knockdown and both deliveries. Each restored weapon reference resolves against that Alloy’s rack. The mixed-roster spacing probe uses Fillet’s native jab against Hearth’s actual hurtboxes. At gaps of 80, 205 and 340 units, respectively, only the jab reaches, only far Slash reaches, and both miss. Smoke’s four native casts catch an empty hop and a late air dash in the tested setups. A correctly timed dash clears each cast in both facings. [Fieldwork and spacing checks](../godot/tests/hearth_fieldwork_test.gd) · [Smoke matchup checks](../godot/tests/hearth_air_test.gd)

## Markdown guides for designing a move

| Task | References |
| --- | --- |
| Match proportions, handedness, palette and silhouette | [Model sheet and palette](hearth-and-alloy.md#visual-design) · [Art direction](art-direction.md) · [Ground sprite sources](../art/characters/hearth-and-alloy/ground/README.md) |
| Plan startup, contact, smears and recovery | [Approved attack standard](attack-animation-standard.md) · [Proposed smear checklist](attack-smear-requirements.md) · [Worked sweep example](../art/characters/fillet-v1/production/sweep-timing/README.md) |
| Register frame data, active hitboxes, reach and cancels | [Combat rules](combat-rules.md#frame-notation-and-editor) · [Collision](collision-rules.md) · [Workshop hitbox editing](move-workshop.md#change-hitboxes-during-active-frames) |
| Author an air move, grab, super or victory | [Air-dash cancels](air-dash-pause.md) · [Paired throws](paired-throws.md) · [Super animation standard](super-animation-standard.md) · [Entrance and round acting](hearth-and-alloy-round-acting.md) |

## Verify a change

Run these commands from the repository root after building the native extension. The loop exercises the local bout, weapon retrieval, strikes, supers, air movement, throws, Burst and super cutaways. The regular Godot test runner includes all nine original suites and the online mirror test. Each suite prints its failure count. Check the output for Godot script errors as well.

```sh
(
  set -e
  bash scripts/godot.sh --headless --editor --import
  for suite in bout weapon_rack fieldwork ground personal instruction air defense cutaway peer; do
    bash scripts/godot.sh --headless --script "res://tests/hearth_${suite}_test.gd"
  done
)
```

For the five-take visual review, run `bash scripts/godot.sh --script ../scripts/review-hearth-throws.gd` with a display available.

The Godot bout controls the local fight. The assist controller and rack own weapon state. For integration, start with those boundaries and the deterministic core’s snapshot contract. [CPU bout](../godot/scripts/hearth_bout.gd) · [Mirror bout](../godot/scripts/hearth_mirror_bout.gd) · [Ground moves](../godot/scripts/hearth_ground.gd) · [Alloy controller](../godot/scripts/alloy_controller.gd) · [Weapon rack](../godot/scripts/hearth_weapon_rack.gd) · [Combat architecture](combat-architecture.md)
