# Hearth and Alloy on entrance and round end

**Play from Matches → Hearth & Alloy.** The local first-to-two bout opens with Anvil on Tideforge Quay by default. Its setup also offers a second local Hearth and all nine pitch areas. Use 1–4 for Daggers, Scythe, Hatchet and Broadsword, or X, Y, LB and RB on a gamepad. Hold Down to guard. Enter or A skips the entrance. Between scrums the game displays the winner and fades automatically. At the end of the set, Enter or A rematches and Esc or B returns to the main menu. Esc during play returns to Matches. [Watch the in-game capture at 60 Hz](../exports/Project-G-Hearth-Alloy-DLC-Audit.mp4). Exposures and combat timings are provisional. The boards direct the acting. Use the forge-orange design for anatomy, costume and relative scale. The same personal polearm carries the front axe and rear billhook through the entrance, handoff and round result. [Character reference](../art/characters/hearth-and-alloy/design-reference.png) · [Current polearm](../exports/Project-G-Hearth-Billhook.webp)

## Supported arrival

- **Walk together.** Hearth comes from the wing with the polearm clipped diagonally to her back. She rests her arm across Alloy’s shoulders. His shorter step lands first so his shoulder is under her when her trailing boot lifts. On their mark he steadies her until both soles settle.
- **Pass the weight from Alloy to the pole.** Alloy unclips the shaft, clears the blade from the rack and presents it butt-down. For one drawing both hold the same shaft. Hearth closes her fingers, plants the pommel and leans into it. Only then does he let go and step behind her, hands ready at her elbow and back.
- **Play the conversation.** Hearth frees one hand to gesture. Alloy watches her balance through her line and the opponent’s response. Hold this pose to the actual dialogue. In either player slot, use the shared finish after the three-line exchange so the pommel never cuts off the reply. [Entrance and dialogue cues](character-entrances.md)
- **Give Alloy his cue.** Hearth takes the shaft in both hands, lifts the pommel a handspan and bangs it on the pitch. On ground contact, play one knock and start the smoke bomb at Alloy’s boots. Let the cloud clear to an empty spot. Reveal Alloy seated on the current stage’s painted ledge, watching Hearth settle into Stacked Hands. A skipped entrance should resolve directly to that same pair of poses. [Perches and idle registration](../art/characters/hearth-and-alloy/poses.json)

[Entrance keys in reading order](../art/characters/hearth-and-alloy/cinematics/entrance-keys.png)

## Round loss · Stand between

Let Hearth’s finishing recoil spend itself. Her free palm finds the floor, the shaft slips out and comes to rest beside her. If she is already down, pick up from that drawing. Alloy smoke-steps from his last visible position into the space between her and her opponent. He lands looking outward, widens his stance and raises an empty palm. Hold long enough to read “stay back.” His hood turns toward Hearth first. Then he drops the nearer knee and lays his other hand on her shoulder. She lifts her eyes to him. He holds his position on her opponent-facing side.

## Win A · Caught before the fall

Use when Hearth wins with **50% HP or less**. Coming out of the finishing action, she plants the pole and tries to stand. Her grip holds for a beat after her knees begin to fold. Alloy arrives behind her on the open side of the rack. He catches her under the upper arm and across the back before either knee hits the pitch. Give him a visible settling step as her weight arrives. He straightens his legs to help her rise. She keeps one hand on the pole and lowers her chin. Her mouth stays closed and her gaze settles on the pitch as she catches her breath. End with his shoulder still bearing her weight.

## Win B · Trust the apprentice

Use when Hearth wins with **more than 50% HP**. She brings the pole upright and straightens to her full height. Set her boot, then turn her hips, shoulders and finally the loaded rack until her back faces the opponent. Hold her there. Alloy crosses in smoke and kneels beside the fallen opponent’s near shoulder. Let his glove find their wrist, hold still, then lift his hood at a small response. Hearth keeps looking away through his check.

[Round keys, with loss, supported win and composed win in rows two through four](../art/characters/hearth-and-alloy/cinematics/round-studies.png)

## Sprite production review

Hammer’s entrance separates the drag, stride, lift and planted holds into short drawing sets. His walk uses contact and passing drawings with a measured boot peg. Tapper’s spinning staff separates from the body, and his planted dialogue uses local mouth replacements. Shark’s victory scale is checked against the playable guard using the face, gauntlet and front sole. The six fighters’ victory tracks use a scale for each performance and carry the foot pivot with each frame. [Hammer stride source](../art/character-intros/entrance-sheets/hammer-drag-board.webp) · [Entrance registration](../scripts/guild_captain_entrances.py) · [Victory scale review](recovery-art.md#round-victories) · [Sprite production](sprite-production.md)

Hearth’s first pass used one eight-cell sheet for her entire arrival. The first walk drawing separated her from Alloy, pale matte survived around some outlines, and the horizontal pivots came from fractions of the cell width. The JSON and shipped atlases alone could not reproduce the cleanup.

The supported walk now has six drawings. The handoff sheet follows the stop, unclip, shared grip, speech and pommel lift. A seventh cel changes only the mouth during Hearth’s lines. The closed mouth holds during Anvil’s reply. At the knock, the presenter switches to the registered Stacked Hands sprite and plays Alloy’s smoke on its own clock. Loss, catch and turn retain their original acting drawings. All five sheets use the existing roster gutter detection and matte cleanup. The bake sets one anatomical scale per sheet, registers each cropped drawing to its supporting boot, knee, hand or pommel, and writes lossless pages. During the catch the planted pommel stays at the same world offset as Hearth’s guard.

[Compare the live drawings at a common scale](../art/characters/hearth-and-alloy/cinematics/acting-scale.webp) · [Generated masters, references and checksums](../art/characters/hearth-and-alloy/cinematics/masters/generation.json) · [Rebuild the runtime pages](../scripts/bake-hearth-round-acting.py)

The bake fits the same 222-unit pole through the transfer, removes the old steel fragments around the hood and keeps the original fingers in front of the wood. The three captioned beats are Hearth, Anvil and Hearth. Anvil uses his roster entrance for the boot, shield and final lift.

## Playback and production notes

Select the win take from Hearth’s health at the settled round result, before the next Scrum resets it. Compare twice her remaining HP to her maximum HP directly so display rounding cannot choose the take. The local bout ends on knockout.

Use the final positions of both fighters to place the pair in either facing. If Alloy finished the round mid-call or carrying a weapon, take over from his last visible position with a single smoke transition. Keep spent rack slots empty for the pose. The cinematic reappearance is presentation only. A round result owns the combat outcome.

The local bout uses separate sprite exposures for the entrance, guard, catch and turn. On the composed win, Hearth and Alloy use independent tracks so the kneel follows Anvil’s final position. At close spacing Alloy kneels on the open side of the near wrist so Hearth’s turned silhouette stays visible. If the back touches the wall he uses the shield-side wrist. Fifteen result drawings expose the carried scythe, broadsword, hatchet and individual daggers wherever the camera can see them. The drawn equipment keys use the same stock as the HUD. A loose weapon continues falling to its actual landing mark. The final blow displays **Takeout!** for 48 presentation frames while the attack advances on every third frame. The fall and a 12-tick grounded hold precede the victory acting. The winner call follows its final pose. [Runtime acting and round selection](../godot/scripts/hearth_bout.gd) · [Cel regions and foot pivots](../godot/data/hearth_acting.json) · [Result rack sockets](../godot/data/hearth_acting_rack.json)
