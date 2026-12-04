# Hearth and Alloy

Blacksmiths Guild DLC fighter design. The player controls Hearth. Alloy stays nearby in the background and tries to keep ahead of her. Hearth is weak up close. Her polearm gives Slash and Heavy Slash reach, with a gap in their hitboxes between her body and the striking end. An opponent who gets inside that gap can make a swing miss.

## Use This!

Hearth can cancel her normals into a Drive special named **Use This! (Weapon)**. She throws a stocked weapon from her back storage. The order of the call determines where she throws it.

1. **Opener.** Hearth aims at the opponent’s position when she issues the call. Alloy uses a smoke bomb to teleport there and intercept the weapon.
2. **Follow-up.** If the opener hits or is blocked, Hearth can throw one more stocked weapon to **Alloy’s current position**. He drops the weapon he is carrying, catches the next one there and attacks from that spot.

Alloy starts the weapon’s attack as soon as he catches it. Each weapon follows its own fixed arc and hitbox. An opponent who moves out of that arc can make the swing miss.

The call adds zero recovery frames to Hearth. Alloy runs through his own startup, active frames and recovery while Hearth can act. Alloy has a hurtbox only during those three phases of a **Use This!** attack.

| First swing | Follow-up | If Hearth lets the swing finish |
| --- | --- | --- |
| Hit | Hearth may call one more stocked weapon. | **Back to the Shadows** makes Alloy unhittable and teleports him back faster with the weapon he is carrying. |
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

Scythe, Hatchet and Broadsword each have one use before retrieval. Throwing one empties its slot until Alloy returns it to Hearth’s pack. **Daggers has two uses before retrieval**, and each call spends one. Hearth can spend both in a single Daggers → Daggers string if the opener hits or is blocked. That uses both calls for the outing. A single Daggers delivery refills the pair to two uses, even when both were spent.

Alloy returns weapons automatically when Hearth leaves him to do so. He delivers the weapon in his hands first. If he dropped another weapon during the chain, he makes a separate trip to retrieve it.

For example, if the opponent blocks **Use This! (Hatchet)**, Hearth can throw the broadsword to Alloy. Its wide arc has to reach the opponent from where he caught it. If it hits, **Back to the Shadows** brings the broadsword home quickly. The hatchet stays on the ground until Alloy retrieves it on his second trip.

## Visual design

The first color keys place Hearth and Alloy beside the six current standing guards. Hearth leans into the weight of her rack. Her exposed face, white hair and widely spaced hands keep the long reach of her polearm readable. Alloy has a narrow, upright silhouette, a V-shaped steel collar and two amber eyes inside a black hood. Worn steel, brass fasteners and oxblood cloth tie them to Anvil’s Blacksmiths palette.

![Hearth and Alloy in neutral and at a common scale with all six existing fighters](../art/characters/hearth-and-alloy/roster-scale.webp)

On Tideforge Quay, Alloy waits ahead of Hearth on a slightly higher floor line with a muted slate tint. He takes his full colors on the fighting line. After Daggers, one dagger remains in the rack. He takes the Broadsword on the same side and turns its weight back toward Hearth. She keeps her polearm throughout.

![Three Tideforge Quay studies showing standby, the far-side Daggers hit and Broadsword sending Anvil toward Hearth](../art/characters/hearth-and-alloy/tideforge.webp)

The transparent source drawings face right. Register grounded poses on the supporting boot or palm and carry the hips through the airborne poses. Keep the same anatomical scale when mirroring or changing depth. The rack, blade tips and cloth sit outside that measurement. [Neutral keys](../art/characters/hearth-and-alloy/guard.png) · [Pair registration](../art/characters/hearth-and-alloy/poses.json)

### Alloy’s acrobatics

Alloy’s ninjutsu influence shows in how he arrives, attacks and leaves. He emerges from the smoke already coiled around the catch. The weapon identifies the direction of the hit, and his legs and tabard carry the rotation through it. His supporting hand or boot makes the catch location readable throughout a turn.

| Use This! | Catch through contact | Finish |
| --- | --- | --- |
| Daggers | A fast one-handed cartwheel. Alloy plants his empty palm, scissors his legs overhead and cuts out with the dagger in his other hand. | The first boot comes down and his weight settles low. The exposed landing makes the long punish on block visible. |
| Scythe | He catches low, tucks into a rising corkscrew and opens diagonally. The crescent sweeps upward past his hood into the anti-air space. | The trailing boot touches down as the scythe clears his shoulder. |
| Hatchet | He springs into a tight forward somersault. The upside-down silhouette gives the defender a cue before the hatchet comes down from above. | His free hand braces the deep landing after a blocked overhead. |
| Broadsword | He winds up with both hands, rolls his torso sideways through a butterfly turn and opens into one wide swing at waist height. | His lead boot takes the weight as the blade travels past contact. It remains a plus-on-block mid. |

The flips happen at Alloy’s catch location. Daggers can appear behind the target on the opener. A second call rotates on the side where he already stands, including the Daggers → Broadsword sendback. Each weapon keeps one fixed strike arc. Alloy remains vulnerable during the windup and active frames of the flip. A clean opening hit can branch into the second call. Finishing on a clean hit triggers **Back to the Shadows**, while a blocked attack exposes his recovery.

![Six registered drawings for each weapon, aligned on the same floor line from catch to landing](../art/characters/hearth-and-alloy/acrobatics/studies.webp)

The motion study plays each phrase at full and half speed. Its exposure lengths are for art review. The native viewer reads the same pivots and exposure ticks as the exported study. Run it from the repository root with `bash scripts/godot.sh --script ../scripts/review-alloy-acrobatics.gd`. [60 fps motion study](../exports/Project-G-Alloy-Acrobatics.mp4) · [Pose registration and preview timing](../art/characters/hearth-and-alloy/acrobatics/motion.json)
