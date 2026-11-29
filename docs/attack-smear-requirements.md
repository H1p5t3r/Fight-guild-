# Attack animation and smear requirements

**Proposed for approval.** This checklist covers new attacks and revisions across Anvil, Hammer, Smoke, Tapper, Shark and Fillet. Use it alongside the approved [attack animation standard](attack-animation-standard.md) and [paired throw conventions](paired-throws.md).

| Step | Production requirement | Acceptance check |
| --- | --- | --- |
| 1. Map the move | Read the playable move definition and its presentation tracks. Mark startup, each active window, hitstop, root travel, recovery, cancels and branches. For a grab or super, mark the catch, each blow, turns and release on their own clocks. | A reviewer can point to the tick and drawing for each physical strike on hit, block and whiff wherever those outcomes apply. Preserve the authored combat data. |
| 2. Stage the body | Rough in the load, delivery, contact, follow-through and return. Show how the feet or airborne pelvis support the movement, how the hips and shoulders turn, and how the character arrests the swing. Give jabs and heavy swings different spacing. | At match zoom with effects hidden, the silhouette shows the striking part, direction and height. The contact still snaps. |
| 3. Lock the model | Register drawings to a common scale and gameplay pivot. Track a rigid head landmark, torso length, supporting foot, each shoulder–elbow–wrist chain, grip and weapon end. Identify which hand owns each weapon. | Compare entry, extreme, endpoint and return in both facings. Deliberate squash, stretch or foreshortening resolves on a solid drawing. Fillet keeps the long and short knives in their respective hands. |
| 4. Trace each moving surface | Mark the surface on the preceding drawing, each fast passing drawing and the terminal drawing. Follow an elbow through the wrist to the fist, a knee through the shin to the boot, or a forearm through the grip and exposed handle to the striking end. Mark each knife separately when both swing. | Stepping forward traces the same surface through one continuous path. A direction change or second blow gets its own trace. |
| 5. Draw and color the smear | Draw the swept area between those positions. Vary its width with the turn and speed. Sample colors from the corresponding sleeve, skin, wrap, grip, shaft and striking surface. Put the stroke in front where the action crosses the body. Preserve the leading edge and the silhouette at contact. | At gameplay scale the viewer can follow the arc and identify the striking part, the grip and its materials. Existing hand-drawn strokes count toward the pass. |
| 6. Follow through and land clean | Carry the ink as long as the surface travels quickly, including a continued swing after the first contact. Taper it as the surface brakes. Follow the last smear with at least one clean exposure at the same local endpoint, using the same body drawing, pivot, scale and facing. | Toggle between the last inked exposure and the next clean exposure at a locked root. The tip, grip, limbs and planted foot coincide. Hitstop repeats the saved exposure. A legal interruption takes effect on its gameplay tick. |
| 7. Review grabs as two-character actions | Give each embedded punch, headbutt, blade cut or slam an attacker-owned trace at that beat. Register the contacting part against the receiver. Allow quiet time for the clinch, carry and windup. Check front throws, back throws, side switches, command grabs, confirmed supers and release follow-through. | At match speed each blow reads separately. Frame-step the receiver and both silhouettes through a turn. Ground dust, projectile travel and damage-over-time keep their own presentation. |
| 8. Verify in game | Review groups of five at normal speed, then step individual simulation ticks on a fixed-root view. Check actual left/right match playback, hit, block, whiff, charge, interruption, hitstop and return where applicable. Compare render-before/render-after snapshots and attack geometry. | The review package includes a playable build, a match-speed sample, a frame-steppable roster and the observed test results. Record exceptions or failed checks against the specific move and beat. |

## Current pass

The workshop enables **167 move slots**. Six use the previously approved drawn strokes, including Tapper’s standing Heavy Slash. Anvil’s Bulwark and Plant, Hammer’s Break Step, Tapper’s stance exit and Shark’s 2D are the five quiet movement or stance actions. The remaining 156 use material-colored runtime strokes. All twelve supers have individual surface records. A physical cast can have a short hand or hammer stroke while the projectile continues independently.

Tapper’s collar finish switches to his head, and his kneeling tackle finish uses the fist. Fillet’s two command grabs use release-relative knife cues, and Wound uses the attacker’s blade gesture. Anvil’s two command grabs register the lifting and slamming surfaces. The strike supers select their surfaces from the authored pose track, including the connected finish.

The current workshop passed 12,628 live move exposures across both facings. The roster check recorded 302 clean endpoints. A second run covered 124 near-range sequences across both player slots and facings, with 412 clean endpoint comparisons and 2,240 frozen-clock comparisons. The nine confirmed strike-super regressions also passed, including Whiskey Chaser’s three blocked contacts.

## Registering a move

Use the current workshop asset and the fighter manifest to find the drawing actually displayed by the arena. A collar atlas, a confirmed super or a connected finish can replace the generic attack drawing. Trace the displayed pixels at a fixed zoom. Convert an atlas landmark to facing-right fighter units by subtracting the frame pivot and multiplying by the drawing’s world units per pixel. Review the other facing through the game’s own mirroring.

In `godot/assets/fighters/swing-motion.json`, select the fighter index and move slot. For an ordinary strike, `surface` stores three coordinate pairs in proximal-joint, wrist/grip and striking-end order. `surface_pose` identifies its reference drawing. `poses` tracks the moving tip, and `trace` supplies replacement landmarks when the wrist, weapon angle or striking hand changes. The five `swatches` run from the body toward the striking end. Inspect the colors against the solid art at match size.

Place each ordinary beat in `marks` relative to first active. Its `contacts` entry gives the preceding tip and last inked tick. For supers, key `super_surfaces` by the displayed authored pose and use `second` for a simultaneous stroke. For an embedded grab strike, `grab_surfaces` gives the owner pose and capture tick. A negative tick counts backward from release. For example, Fillet’s forward command grab uses cues 15, 11, 7 and 3 ticks before release. Extending the intervening hold keeps that knife sequence attached to the finish.

## Reproducing the checks

Run these commands from the repository root with Godot 4.6.3 and the native extension installed.

```sh
godot --headless --path godot --script res://tests/attack_motion_test.gd
godot --headless --path godot --script res://tests/capture_smear_test.gd
godot --headless --path godot --script res://tests/paired_throws_test.gd
godot --headless --path godot --script res://tests/pose_transitions_test.gd
godot --headless --path godot --script res://tests/fillet_scale_test.gd
```

The roster test renders all enabled moves in both directions and compares the native snapshot and active hitboxes before and after rendering. The close-range test switches attacker slot and facing, checks specific grab and super beats, checks silence on the receiver and compares endpoint drawings. These checks cover timing and registration. The match reel and frame viewer support the artistic approval.
