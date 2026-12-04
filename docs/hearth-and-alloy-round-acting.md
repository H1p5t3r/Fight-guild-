# Hearth and Alloy on entrance and round end

**Play from Matches → Hearth & Alloy.** The local first-to-two bout pits Hearth against Anvil on Tideforge Quay. Use 1–4 for Daggers, Scythe, Hatchet and Broadsword, or X, Y, LB and RB on a gamepad. Hold Down to guard. Enter or A skips the entrance or continues after the round. Esc returns to Matches. [Watch the in-game capture at 60 Hz](../exports/Project-G-Hearth-Alloy-Round-Acting.mp4). Exposures and combat timings are provisional. The boards direct the acting. Use the [forge-orange sheet](../art/characters/hearth-and-alloy/design-reference.png) for anatomy, costume, polearm and relative scale.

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

The supported walk now has six drawings. A second six-drawing sheet follows the stop, unclip, shared grip, speech and pommel lift. At the knock, the presenter switches to the registered Stacked Hands sprite and plays Alloy’s smoke on its own clock. Loss, catch and turn retain their original acting drawings. All five sheets use the existing roster gutter detection and matte cleanup. The bake sets one anatomical scale per sheet, registers each cropped drawing to its supporting boot, knee, hand or pommel, and writes lossless pages. During the catch the planted pommel stays at the same world offset as Hearth’s guard.

[Compare the live drawings at a common scale](../art/characters/hearth-and-alloy/cinematics/acting-scale.webp) · [Generated masters, references and checksums](../art/characters/hearth-and-alloy/cinematics/masters/generation.json) · [Rebuild the runtime pages](../scripts/bake-hearth-round-acting.py)

Two differences are still visible. Hearth holds one speaking face throughout her line. The shared-grip pose also paints the pole into the pair, so grip placement and pole length depend on the drawing through the transfer. The roster’s registered mouth cels and separately keyed props provide references for those beats.

## Playback and production notes

Select the win take from Hearth’s health at the settled round result, before the next Scrum resets it. Compare twice her remaining HP to her maximum HP directly so display rounding cannot choose the take. The local bout ends on knockout.

Use the final positions of both fighters to place the pair in either facing. If Alloy finished the round mid-call or carrying a weapon, take over from his last visible position with a single smoke transition. Keep spent rack slots empty for the pose. The cinematic reappearance is presentation only. A round result owns the combat outcome.

The local bout uses separate sprite exposures for the entrance, guard, catch and turn. On the composed win, Hearth and Alloy use independent tracks so the kneel follows Anvil’s final position. The artwork uses the loaded rack throughout the acting. Variable rack contents remain visible during weapon play. [Runtime acting and round selection](../godot/scripts/hearth_bout.gd) · [Cel regions and foot pivots](../godot/data/hearth_acting.json)
