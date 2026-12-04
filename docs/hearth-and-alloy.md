# Hearth and Alloy

[Start here to continue the DLC work](hearth-and-alloy-handoff.md). The handoff links the design sheet, animation and attack guides, and live prototype.

Blacksmiths Guild DLC fighter design. The player controls Hearth. Alloy sits on a ledge in the far background and watches the pitch between calls. Hearth is weak up close. Her polearm gives Far Slash and Heavy Slash reach, with a gap in their hitboxes between her body and the striking end. An opponent who gets inside that gap can make a swing miss.

For the entrance, loss and both victory takes, see the [round acting study](hearth-and-alloy-round-acting.md).

## Playable grounded toolkit

In **Matches → Hearth & Alloy**, use left and right to walk, down to guard, **K** for Kick, **L** for proximity Slash, and **I** for Heavy Slash. On a pad use the D-pad, **A**, **LT** and **RT** respectively. The four weapon calls retain their existing bindings. All timings below are provisional at 60 Hz. Startup counts the first active tick.

| Normal | Acting and striking surface | Startup / active / recovery |
| --- | --- | --- |
| **5K** | Hearth keeps both boots planted, turns the shaft across her hip and drives its blunt ferrule out at waist height. A standing guard can stop this mid. | 7 / 3 / 13 |
| **2K** | Hold down and press Kick. She bends under the rack, tips the shaft and sends the same ferrule out at shin height. The low catches Anvil’s standing guard. | 9 / 3 / 16 |
| **c.S** | At 128 pitch units or closer, check with the ferrule, step back and cut with the steel. Both hits are mids. | 7 / 7–8 and 17–19 / 18 |
| **f.S** | A shallow cut with the steel head. The bare shaft leaves a gap at close range. | 10 / 3 / 18 |
| **5Hs** | An overhead load opens into the longer diagonal. The steel drops to a second active rectangle on ticks 19–20. | 16 / 5 / 26 |

The first active drawing carries a material-colored smear. The next tick keeps the same boot, grip and endpoint clean. Each strike can connect once. A confirmed normal can cancel into a stocked **Use This!** on hit or block. A confirmed f.S also chains into 5Hs. During hitstop the drawing and action clocks hold. A buffered cancel starts when play resumes. A whiff spends the whole recovery.

### Close Slash into Far Slash

Press **L / LT** once at close range for both hits. Tap Slash again after either contact to queue Far Slash. It starts after the second contact has shown its clean endpoint. If the blade misses, the queued follow-up expires with recovery. Far Slash still uses its own 12-unit step and steel hitbox.

Hearth loads the pommel through tick 6 and checks the opponent at waist height on 7–8. On 9–16 she retreats 72 pitch units. She pulls the grip across her hip, takes the weight on her rear boot, brings the blade over her shoulder and catches the downswing on her lead leg. The chained Far Slash begins from that extended cut. On recovery she draws the wood back to her chest before leaning on the ferrule. The return cut lands on 17–19. Each first active exposure uses its material smear, followed by the same clean endpoint. Both hits use the registered 222-unit polearm. If Hearth's wall arrests her retreat after contact, Anvil slides back by the remaining distance over those same ticks. A whiff moves Hearth alone.

When Far Slash cancels into Heavy Slash, the extended steel brakes at the hip and travels back over her shoulder before the downward strike. The provisional damage is 4 + 6, then 11 for Far Slash. On an early buffer the three hits connect before Anvil can recover. A guarding Anvil can block all three. [Watch the match-speed route, slow replay and corner guard](../exports/Project-G-Hearth-Close-Slash.mp4)

### Stance and travel

Hearth breathes over the planted pole with both hands stacked. During a longer rest she looks down, opens her upper hand to ease its stiffness and stacks it again. An input can interrupt the gesture immediately. Forward walking places the pole ahead and brings her weight onto the lead boot. Retreat has six separate drawings in which she slides the rear boot back while still watching Anvil. Both cycles advance by distance traveled. The remaining weapons follow the rack in each pose, and Alloy returns spent weapons to Hearth’s current position.

The local bout starts with Hearth on the left. Facing, footwork, the throw origin, strike arcs, opponent hurtboxes and sendback share the same stage coordinates when the matchup is mirrored. The input replay demonstrates the confirmed string from both sides. [In-game capture](../exports/Project-G-Hearth-Alloy-DLC-Audit.mp4) · [Source sprites and registration](../art/characters/hearth-and-alloy/ground/) · [Godot regression test](../godot/tests/hearth_ground_test.gd)

## Hearth’s standing polearm normals

First design pass for **standing far Slash (f.S)** and **standing Heavy Slash (5Hs)**. Both are grounded mids. Use f.S as the quicker spacing check and the first candidate for the Daggers → Broadsword pickup. Use 5Hs as the slower, longer-reaching commitment off a confirmed f.S or a deeper sendback. Both leave a close opponent inside the blade. Close Slash supplies the retreating starter at point-blank range.

Use the [forge-orange design sheet](../art/characters/hearth-and-alloy/design-reference.png) and selected [Stacked Hands registration](../art/characters/hearth-and-alloy/poses.json). Start and settle in the stacked grip. Keep Hearth’s head and hair, shoulder plates, loaded-rack silhouette, pole length and hand order consistent across all keys. Paint the torn apron and sleeves with the sheet’s orange ramp. Use the same 222-unit polearm from ferrule to spear point in every pose, including its handoff, cast and round endings. Register the opening step at the boots, transfer weight to the lead leg and rotate the weapon through her hands. Keep the rack attached to the torso and expose only the weapons in stock.

### Provisional exposure and collision

Count action ticks from one, with startup naming the first active tick. These timings run in the local DLC bout. At full spacing f.S steps forward 12 pitch units and 5Hs lunges 52. The wall and the opponent’s pushbox limit the step. Hearth recovers where her lead boot landed. Read the actual attack age for presentation, including when it freezes on hit or block. Damage, stun and hitstop use provisional values in the local bout. Pushback and final match tuning remain open.

| Move | Loaded hold | First active and smear | Clean contact and follow-through | Locked recovery |
| --- | --- | --- | --- | --- |
| **f.S** | **1–9.** Take a short step, carry the hands up across the chest and bring the grip over the brow. From Close Slash, brake the extended blade at the hip first. | **10.** Drive from rear hip to lead knee and open the shoulders into a short, shallow cut at waist height. Keep both hands on the shaft. The tip covers its largest distance on tick 10. | **11–12.** Hold the same body and blade endpoint clean. Keep the active blade box fixed across 10–12. | **13–30.** Let the lead knee catch the weight while the blade dips past contact. Draw back to the stacked grip and replant the butt before the lock ends. |
| **5Hs** | **1–15.** Stride forward, plant the lead boot and raise the blade above the rear shoulder. Keep the elbows bent and twist the hips over the rear boot. The lead heel is ready to pivot under the rack’s weight. | **16.** Turn hard through the hips and open the arms into a broad downward diagonal. The blade meets the opponent at chest height and makes its largest movement on tick 16. | **17–18.** Hold the endpoint clean. **19–20.** Let the blade finish lower and forward on its authored arc, with the lead leg braced. Move the active box down with the visible blade on 19. | **21–46.** Hold the weighted finish before lifting the blade back over the lead hand, returning the hips to center and replanting the butt. |

For each first-active smear, trace from the loaded drawing’s forearm and grip along the exposed shaft to the steel head. Use sleeve orange, leather grip, wood shaft, brass fittings and steel as separate sampled bands. Narrow the bands near the hands, keep the leading fingers readable and bring the trail in front where the shaft crosses the apron. Use the solid contact drawing under the trail. On the next exposure remove only the trail, with grip, tip, body, pivot and facing held. The final two active ticks of 5Hs use a smaller solid change in blade angle. Keep this slower than the first-active snap.

Author reach from the right-facing clean blade in world space, with zero at Hearth’s registered root. Put the inner edge at the nearest damaging steel and the outer edge at the tip. Fit the rectangle to the blade silhouette without extending it along the bare shaft, butt or smear. Measure the total reach of 5Hs from the start of its lunge. Refit the active steel rectangle on its lower key. Verify those edges against a defender’s actual hurtboxes at legal pushbox spacing. Use legs, torso and arms, and head for Hearth’s hurtboxes, with an optional fourth box only if needed for an extended limb. The rack and polearm add no projecting hurtbox. Mirror the art and both box sets around the same root. Keep the stable standing pushbox.

Support f.S → 5Hs and allow either move to cancel into a stocked **Use This!** on hit or block. A whiff still spends the normal’s recovery. Use the contact tick, cancel input tick and first actionable Hearth tick to check that Drive adds zero recovery. Alloy’s departure, catch and swing run on his own clock. A Slash or Heavy Slash never spends rack stock by itself.

[Animation standard](attack-animation-standard.md) · [Fillet sweep exposure example](../art/characters/fillet-v1/production/sweep-timing/README.md) · [Smear checklist](attack-smear-requirements.md) · [Combat rules](combat-rules.md#frame-notation-and-editor) · [Collision rules](collision-rules.md) · [Timed hitbox editing](move-workshop.md#change-hitboxes-during-active-frames)

### First match review

- At midscreen in both facings, check point-blank whiff, inner edge, tip contact and just beyond the tip. Hold the opponent in legal spacing and step across each active key. On 5Hs, check the lower box where it replaces the first box. Compare hit and block at the inner edge and tip, and confirm a crouching defender can block each mid.
- Run hit, block and whiff at 1× and 60 Hz before stepping the replay. Check the solid silhouettes with effects hidden. At fixed root, compare ticks 10/11 and 16/17 for identical grip, tip and boot placement. Check hitstop on contact, legal Drive cancels on hit and block, whiff recovery, and mirrored strike and body geometry. Repeat after editing startup or active duration to check that the presentation follows the resulting phase boundaries.
- Record **f.S → Daggers → Broadsword → f.S** with Hearth on each side. Have the defender guard as soon as possible after the starter. Both of Alloy’s swings must keep the combo continuous, and Broadsword must place a body hurtbox inside f.S’s active blade but outside the shaft gap. Log action ticks, defender stun expiry and defender position relative to Hearth at each contact. Try 5Hs as a pickup once the f.S route holds in both facings.
- Tune the combo in the live match using Daggers hitstun for the second throw and catch, then Broadsword sendback and hitstun for the pickup. Preserve the blade gap when changing that spacing. The prototype’s smoke/catch exposures are provisional alongside the new normal timings.

The live regression starts the route at 170, 205 and 236 pitch units in each facing. All six trials land four hits against a defender instructed to guard on the first available frame. Versus integration and final balance are open. [Regression](../godot/tests/hearth_bout_test.gd) · [In-game examples](../exports/Project-G-Hearth-Alloy-DLC-Audit.mp4)

## Use This!

Hearth can cancel her normals into a Drive special named **Use This! (Weapon)**. She throws a stocked weapon from her back storage. The order of the call determines where she throws it.

1. **Opener.** Hearth aims at the opponent’s position when she issues the call. Alloy sets off a smoke bomb at his seat on the input frame. He disappears while the weapon travels, then materializes at the locked spot with his receiving hand open.
2. **Follow-up.** If the opener hits or is blocked, Hearth can throw one more stocked weapon to **Alloy’s current position**. Alloy releases the first weapon after its swing. Another local smoke burst covers his departure from that spot. He reappears on the same side, catches the next weapon and turns with it. The first weapon can still be falling.

Alloy starts the weapon’s attack as soon as he catches it. Each weapon follows its own fixed arc and hitbox. An opponent who moves out of that arc can make the swing miss.

The call adds zero recovery frames to Hearth. Alloy runs through his own startup, active frames and recovery while Hearth can act. He becomes vulnerable when he appears for the catch. A clean hit gives him Back to the Shadows protection from contact through the first delivery. A block or whiff leaves his attack recovery punishable.

| First swing | Follow-up | If Hearth lets the swing finish |
| --- | --- | --- |
| Hit | Hearth may call one more stocked weapon. | **Back to the Shadows** makes Alloy unhittable. He collects his weapon and uses the faster smoke retreat to deliver it to Hearth. |
| Block | Hearth may call one more stocked weapon. | Alloy is vulnerable during his recovery. An opponent who punishes him knocks him down for four seconds. |
| Whiff | The chain ends. | Alloy completes his vulnerable recovery and returns normally. |

Two calls are the limit for one outing. After the second swing, Hearth must wait for Alloy to retreat before starting another sequence, including when the second swing hits or is blocked.

## Starting weapons

The call input is tick zero. The table gives the first active tick measured from that input, followed by active duration, damage, hitstun and first-active block advantage. Positive means Alloy leaves his vulnerable attack recovery before the defender can act. Hearth acts independently. Hitstop pauses both clocks. These are the working values for the local bout.

| Weapon | Strike | First active | Active ticks | Damage | Hitstun | On block |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Daggers | Fast cartwheel cut. Crosses behind on the opener and keeps the catch side on the follow-up. | 22 | 3 | 16 | 44 | −30 |
| Scythe | A rising crescent that reaches above the standing head. | 27 | 4 | 21 | 23 | −5 |
| Hatchet | A descending overhead that opens crouching guard. | 32 | 4 | 24 | 24 | −12 |
| Broadsword | A slow, wide mid for frame traps and the sendback. | 36 | 4 | 27 | 25 | +4 |

Each active tick checks the same weapon-specific arc against Anvil’s current body regions. Stepping out can make a locked throw miss. Stepping in on the last active tick can still take the hit. A blocked attack opens one follow-up opportunity. When Hearth lets the blocked opener finish, Anvil’s seven-frame response punishes Daggers and Hatchet. [Collision and timing](../godot/scripts/alloy_controller.gd) · [Block and late-contact tests](../godot/tests/hearth_bout_test.gd)

## Daggers into Broadsword

**Hearth normal (hit confirm) → Use This! (Daggers) → Use This! (Broadsword) → Hearth normal**

Hearth confirms her normal into Daggers, putting Alloy behind the opponent. When Daggers hits, she throws him the Broadsword at that same spot. He swings toward Hearth and knocks the opponent back into her reach. The hit sends them left when Hearth is on the left and right when she is on the right. Both calls are spent. Hearth lands the follow-up herself while Alloy retreats.

Far Slash gives 25 ticks of hitstun. Daggers gives 44 to cover the second throw, catch and slower Broadsword startup. Broadsword sends Anvil up to 72 pitch units toward Hearth and brakes at far Slash spacing when the target begins outside it. Its 25 ticks of hitstun allow the returning cut to connect beyond the shaft gap.

Playtest from normal polearm spacing at midscreen with Hearth on each side. A defender guarding at the first possible frame after the opening hit must stay in one uninterrupted combo through Hearth’s follow-up normal.

## Returning weapons

Scythe, Hatchet and Broadsword each have one use before retrieval. Throwing one empties its slot until Alloy returns it to Hearth’s pack. **Daggers has two uses before retrieval**, and each call spends one. Hearth can spend both in a single Daggers → Daggers string if the opener hits or is blocked. That spends both calls for the outing and leaves two distinct daggers on the pitch.

After **every swing**, Alloy lets go. The dagger and broadsword bury point-first, the hatchet catches on its bit, and the scythe lodges on its crescent. The weapon stays at its landing spot on hit, block, whiff or interruption. It also stays there when Hearth chains another call or Alloy disappears into smoke. A planted weapon causes no hit and stays on the pitch while Alloy is down.

Left to himself, Alloy goes to the weapon, pulls it free, carries it back and puts it into Hearth’s rack. The rack slot becomes usable at that handoff. For two different weapons he collects and returns the **most recent weapon first**, then goes back for the earlier one. On a Daggers → Daggers string he collects both physical daggers and delivers them together. If Hearth spent only one, the other remains available throughout.

After attack recovery, Alloy moves to the far edge of the pitch. He travels behind both fighters for the whole retrieval. The run out, the pickup and the pull from the ground are safe, including the trip between two dropped daggers. On a normal delivery, his vulnerable window opens when he turns home with the weapon and closes on the frame it enters the rack. Back to the Shadows protects the fast delivery following a clean hit. A later, separate delivery follows the normal rule.

Only Hearth has a health bar for the pair. Every confirmed hit on Alloy ends his outing in a hard knockdown. He drops any weapon in flight or in hand and stays down where he was hit. For four seconds (240 gameplay ticks at 60 Hz) he cannot collect or deliver weapons or answer **Use This!**. Further swings cannot restart the timer. On the first recovered tick he resumes collection. Until he picks a weapon up, Hearth can redirect him with a fresh call from the stocked slots. Each dropped weapon still needs a physical handoff to refill its slot.

For example, a blocked Hatchet followed by a clean Broadsword leaves both planted. Alloy can take the quick **Back to the Shadows** trip with the broadsword once he picks it up. The hatchet stays where it landed through that entire delivery.

## Visual design

Hearth wears forge orange on her undersleeves and torn apron. Alloy carries the same dye on his tabard hems and the anvil marks printed on ivory. The base cloth is `#E66F18`, with a `#974911` shadow and a `#F47920` highlight. Their worn steel, brass fasteners and leather follow the Blacksmiths Guild’s other equipment.

![Hearth in her stacked-hands idle, Alloy at the same gameplay scale, his perched idle and dagger cartwheel, their weapon rack and costume palette](../art/characters/hearth-and-alloy/design-reference.png)

[Print the one-page A3 design reference](../art/characters/hearth-and-alloy/design-reference.pdf)

The original scale study places the pair beside the six standing guards. Hearth’s heavy rack and light hair distinguish her upper body. Alloy’s lean frame, V-shaped steel collar and two amber eyes identify him even at background scale.

![Hearth and Alloy in neutral and at a common scale with all six existing fighters](../art/characters/hearth-and-alloy/roster-scale.webp)

On Tideforge Quay, Alloy sits on the masonry sill above the forge. He rests one elbow on his raised knee, lets the other boot swing and turns his hood to watch the pitch. His seat is registered to the painted middle layer, so the stone and his hips move together when the camera pans or zooms. Each of the nine stage areas has its own painted support. He returns to the same perch after the last handoff.

![Tideforge Quay at match scale, from Hearth and Alloy at rest through the smoke departure, empty-handed reappearance and catch](../art/characters/hearth-and-alloy/tideforge.webp)

The transparent source drawings face right. Register grounded poses on the supporting boot or palm and carry the hips through the airborne poses. Keep the same anatomical scale when mirroring or changing depth. The rack, blade tips and cloth sit outside that measurement. [Neutral keys](../art/characters/hearth-and-alloy/guard.png) · [Pair registration](../art/characters/hearth-and-alloy/poses.json)

### Hearth’s standing idle

**B · Stacked hands** is Hearth’s standing idle. She leans her shoulders over both grips with the pole butt planted between her boots. On a call she takes one hand off the pole to throw and settles it back on the shaft. The boot contacts, scale and pole stay registered through the gesture. Each expended weapon leaves a visible empty slot until its delivery.

The original comparison shows B between the walking-stick and underarm-brace sketches, with all three grounded on Tideforge Quay.

![Three standing idle pose options for Hearth, first in isolation and then at match scale on Tideforge Quay](../art/characters/hearth-and-alloy/idle/stances.webp)

### Alloy’s acrobatics

Alloy’s ninjutsu influence shows in how he arrives, attacks and leaves. At 60 fps his first departure drawing starts on the call, he clears the origin on frame 3, and he reappears empty-handed on frame 11. The thrown grip meets his glove on frame 14. On frame 15 his hips and shoulders are already carrying the weapon into the swing. Frames are counted from zero and describe the prototype artwork. The weapon identifies the direction of the hit, and his legs and tabard carry the rotation through it. His supporting hand or boot makes the catch location readable throughout a turn.

| Use This! | Catch through contact | Finish |
| --- | --- | --- |
| Daggers | A fast one-handed cartwheel. Alloy plants his empty palm, scissors his legs overhead and cuts out with the dagger in his other hand. | The first boot comes down and his weight settles low. The exposed landing makes the long punish on block visible. |
| Scythe | He catches low, tucks into a rising corkscrew and opens diagonally. The crescent sweeps upward past his hood into the anti-air space. | The trailing boot touches down as the scythe clears his shoulder. |
| Hatchet | He springs into a tight forward somersault. The upside-down silhouette gives the defender a cue before the hatchet comes down from above. | His free hand braces the deep landing after a blocked overhead. |
| Broadsword | He winds up with both hands, rolls his torso sideways through a butterfly turn and opens into one wide swing at waist height. | His lead boot takes the weight as the blade travels past contact. It remains a plus-on-block mid. |

The flips happen at Alloy’s catch location. Daggers can appear behind the target on the opener. A second call rotates on the side where he already stands, including the Daggers → Broadsword sendback. Each weapon keeps one fixed strike arc. Alloy remains vulnerable during the windup and active frames of the flip. A clean opening hit can branch into the second call. Finishing on a clean hit triggers **Back to the Shadows**, while a blocked attack exposes his recovery.

![Eight registered drawings for each weapon, aligned on the same floor line from catch through discard](../art/characters/hearth-and-alloy/acrobatics/studies.webp)

The motion study plays each swing and discard at full and half speed, then follows the Daggers → Broadsword string on Tideforge Quay. Watch the dagger during the broadsword delivery. It stays in the same plank until Alloy comes back. The counts beside Hearth’s rack update at each handoff. The exposure lengths are for art review.

Run `bash scripts/godot.sh --script ../scripts/review-alloy-acrobatics.gd -- --live` to try a call on the pitch. Press **1** for Daggers, **2** for Scythe, **3** for Hatchet or **4** for Broadsword. Hold **Shift** with the number to have the opponent block. Press **P** to test opponent contact on that frame. The review and the playable bout use the same four-second hard knockdown.

A second call after contact chains from Alloy’s current position. The viewer also accepts `--area 0` through `--area 8`. Use `--returns-only` for the recorded two-weapon outing or omit the options for the full study. [Tideforge smoke call at 60 fps](../exports/Project-G-Hearth-Alloy-Smoke-Call.mp4) · [60 fps motion and retrieval study](../exports/Project-G-Alloy-Acrobatics.mp4) · [Pose registration and preview timing](../art/characters/hearth-and-alloy/acrobatics/motion.json)
