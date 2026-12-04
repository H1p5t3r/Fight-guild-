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

On Tideforge Quay, Alloy waits ahead of Hearth on a slightly higher floor line with a muted slate tint. He takes his full colors on the fighting line. The Daggers drawing shows one dagger left in the rack. In the Broadsword drawing the sword slot is also empty, Alloy holds the sword in both hands, and Hearth still has her polearm. These are staged key poses for visual review.

![Three Tideforge Quay studies showing standby, the far-side Daggers hit and Broadsword sending Anvil toward Hearth](../art/characters/hearth-and-alloy/tideforge.webp)

The transparent source sheets face right. Each character has a separate crop, boot pivot and drawing scale. Keep the same anatomical scale when mirroring, changing depth or drawing a lower attack pose. The rack, blade tips and cloth sit outside that measurement. [Neutral keys](../art/characters/hearth-and-alloy/guard.png) · [Daggers keys](../art/characters/hearth-and-alloy/daggers.png) · [Broadsword keys](../art/characters/hearth-and-alloy/broadsword.png) · [Pose registration](../art/characters/hearth-and-alloy/poses.json)
