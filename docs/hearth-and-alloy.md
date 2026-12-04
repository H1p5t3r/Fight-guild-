# Hearth and Alloy

[Start here to continue the DLC work](hearth-and-alloy-handoff.md). The handoff links the design sheet, animation and attack guides, and live prototype.

Blacksmiths Guild DLC fighter design. The player controls Hearth. Alloy sits on a ledge in the far background and watches the pitch between calls. Hearth is weak up close. Her polearm gives Slash and Heavy Slash reach, with a gap in their hitboxes between her body and the striking end. An opponent who gets inside that gap can make a swing miss.

## Use This!

Hearth can cancel her normals into a Drive special named **Use This! (Weapon)**. She throws a stocked weapon from her back storage. The order of the call determines where she throws it.

1. **Opener.** Hearth aims at the opponent’s position when she issues the call. Alloy sets off a smoke bomb at his seat on the input frame. He disappears while the weapon travels, then materializes at the locked spot with his receiving hand open.
2. **Follow-up.** If the opener hits or is blocked, Hearth can throw one more stocked weapon to **Alloy’s current position**. Alloy releases the first weapon after its swing. Another local smoke burst covers his departure from that spot. He reappears on the same side, catches the next weapon and turns with it. The first weapon can still be falling.

Alloy starts the weapon’s attack as soon as he catches it. Each weapon follows its own fixed arc and hitbox. An opponent who moves out of that arc can make the swing miss.

The call adds zero recovery frames to Hearth. Alloy runs through his own startup, active frames and recovery while Hearth can act. He becomes vulnerable when he appears for the catch. A clean hit gives him Back to the Shadows protection from contact through the first delivery. A block or whiff leaves his attack recovery punishable.

| First swing | Follow-up | If Hearth lets the swing finish |
| --- | --- | --- |
| Hit | Hearth may call one more stocked weapon. | **Back to the Shadows** makes Alloy unhittable. He collects his weapon and uses the faster smoke retreat to deliver it to Hearth. |
| Block | Hearth may call one more stocked weapon. | Alloy is vulnerable during his recovery. An opponent who punishes him takes **Use This!** offline for a duration to be tuned. |
| Whiff | The chain ends. | Alloy completes his vulnerable recovery and returns normally. |

Two calls are the limit for one outing. After the second swing, Hearth must wait for Alloy to retreat before starting another sequence, including when the second swing hits or is blocked.

## Starting weapons

| Weapon | Attack and role | On block |
| --- | --- | --- |
| Scythe | An upward anti-air sweep to intercept jumps. | Advantage to be tuned. |
| Hatchet | A strong overhead that threatens a crouching opponent. | Negative. |
| Broadsword | A slower mid with a wide swing. Hearth’s main frame-trap tool after her plus-on-block options. | Plus. |
| Daggers | A fast strike. The opener places Alloy behind the target. On the second call he strikes from the side where he catches the daggers, even if he is in front. | Extremely negative for Alloy. |

## Daggers into Broadsword

**Hearth normal (hit confirm) → Use This! (Daggers) → Use This! (Broadsword) → Hearth normal**

Hearth confirms her normal into Daggers, putting Alloy behind the opponent. When Daggers hits, she throws him the Broadsword at that same spot. He swings toward Hearth and knocks the opponent back into her reach. The hit sends them left when Hearth is on the left and right when she is on the right. Both calls are spent. Hearth lands the follow-up herself while Alloy retreats.

Tune Daggers’ hitstun to cover the second throw, catch and slower Broadsword startup. Broadsword’s knockback and hitstun should give Hearth time to connect a normal at its actual striking range. For a Slash or Heavy Slash pickup, that puts the opponent beyond the polearm’s inner dead zone.

Playtest from normal polearm spacing at midscreen with Hearth on each side. A defender guarding at the first possible frame after the opening hit must stay in one uninterrupted combo through Hearth’s follow-up normal.

## Returning weapons

Scythe, Hatchet and Broadsword each have one use before retrieval. Throwing one empties its slot until Alloy returns it to Hearth’s pack. **Daggers has two uses before retrieval**, and each call spends one. Hearth can spend both in a single Daggers → Daggers string if the opener hits or is blocked. That spends both calls for the outing and leaves two distinct daggers on the pitch.

After **every swing**, Alloy lets go. The dagger and broadsword bury point-first, the hatchet catches on its bit, and the scythe lodges on its crescent. The weapon stays at its landing spot on hit, block, whiff or interruption. It also stays there when Hearth chains another call or Alloy disappears into smoke. A planted weapon causes no hit and stays on the pitch while Alloy is offline.

Left to himself, Alloy goes to the weapon, pulls it free, carries it back and puts it into Hearth’s rack. The rack slot becomes usable at that handoff. For two different weapons he collects and returns the **most recent weapon first**, then goes back for the earlier one. On a Daggers → Daggers string he collects both physical daggers and delivers them together. If Hearth spent only one, the other remains available throughout.

After attack recovery, Alloy moves to the far edge of the pitch. He travels behind both fighters for the whole retrieval. The run out, the pickup and the pull from the ground are safe, including the trip between two dropped daggers. On a normal delivery, his vulnerable window opens when he turns home with the weapon and closes on the frame it enters the rack. Back to the Shadows protects the fast delivery following a clean hit. A later, separate delivery follows the normal rule.

A confirmed hit during an exposed return takes Alloy offline and drops what he is carrying at that spot. Hearth’s slot stays empty. When the lockout expires, Alloy resumes collection.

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

Run `bash scripts/godot.sh --script ../scripts/review-alloy-acrobatics.gd -- --live` to try a call on the pitch. Press **1** for Daggers, **2** for Scythe, **3** for Hatchet or **4** for Broadsword. Hold **Shift** with the number to have the opponent block. Press **P** to test opponent contact on that frame. The review uses a two-second lockout so the next collection is easy to see. Match lockout duration is still open for tuning.

A second call after contact chains from Alloy’s current position. The viewer also accepts `--area 0` through `--area 8`. Use `--returns-only` for the recorded two-weapon outing or omit the options for the full study. [Tideforge smoke call at 60 fps](../exports/Project-G-Hearth-Alloy-Smoke-Call.mp4) · [60 fps motion and retrieval study](../exports/Project-G-Alloy-Acrobatics.mp4) · [Pose registration and preview timing](../art/characters/hearth-and-alloy/acrobatics/motion.json)
