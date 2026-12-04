# Hearth and Alloy

Blacksmiths Guild DLC fighter design. The player controls Hearth. Alloy stays nearby in the background and tries to keep ahead of her. Hearth is weak up close. Her polearm gives Slash and Heavy Slash reach, with a gap in their hitboxes between her body and the striking end. An opponent who gets inside that gap can make a swing miss.

## Use This!

Hearth can cancel her normals into a Drive special named **Use This! (Weapon)**. She throws a stocked weapon from her back storage. The order of the call determines where she throws it.

1. **Opener.** Hearth aims at the opponent’s position when she issues the call. Alloy uses a smoke bomb to teleport there and intercept the weapon.
2. **Follow-up.** If the opener hits or is blocked, Hearth can throw one more stocked weapon to **Alloy’s current position**. Alloy releases the first weapon after its swing. He catches the next weapon there and strikes from that spot, even while the first weapon is falling.

Alloy starts the weapon’s attack as soon as he catches it. Each weapon follows its own fixed arc and hitbox. An opponent who moves out of that arc can make the swing miss.

The call adds zero recovery frames to Hearth. Alloy runs through his own startup, active frames and recovery while Hearth can act. Alloy has a hurtbox only during those three phases of a **Use This!** attack.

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

For example, a blocked Hatchet followed by a clean Broadsword leaves both planted. Alloy can take the quick **Back to the Shadows** trip with the broadsword once he picks it up. The hatchet stays where it landed through that entire delivery.

## Visual design

The first color keys place Hearth and Alloy beside the six current standing guards. Hearth leans into the weight of her rack. Her exposed face, white hair and widely spaced hands keep the long reach of her polearm readable. Alloy has a narrow, upright silhouette, a V-shaped steel collar and two amber eyes inside a black hood. Worn steel, brass fasteners and oxblood cloth tie them to Anvil’s Blacksmiths palette.

![Hearth and Alloy in neutral and at a common scale with all six existing fighters](../art/characters/hearth-and-alloy/roster-scale.webp)

On Tideforge Quay, Alloy waits ahead of Hearth on a slightly higher floor line with a muted slate tint. He takes his full colors on the fighting line. After Daggers, one dagger remains in the rack. His first dagger is planted when he takes the Broadsword on the same side and turns its weight back toward Hearth. She keeps her polearm throughout.

![Three Tideforge Quay studies showing standby, the far-side Daggers hit and Broadsword sending Anvil toward Hearth](../art/characters/hearth-and-alloy/tideforge.webp)

The transparent source drawings face right. Register grounded poses on the supporting boot or palm and carry the hips through the airborne poses. Keep the same anatomical scale when mirroring or changing depth. The rack, blade tips and cloth sit outside that measurement. [Neutral keys](../art/characters/hearth-and-alloy/guard.png) · [Pair registration](../art/characters/hearth-and-alloy/poses.json)

### Hearth’s idle stance options

All three poses plant the blunt end of Hearth’s polearm on the same floor as her boots. In **A · Walking stick** she takes weight through one hand while the other steadies her pack strap. In **B · Stacked hands** she eases her shoulders forward over both grips. In **C · Underarm brace** she settles on one hip with the shaft tucked against her side and her free hand on her thigh.

The lower row shows all three at match scale on Tideforge Quay. For the idle loop, keep the pole butt and supporting boots planted while the white hair and split apron move in the breeze.

![Three standing idle pose options for Hearth, first in isolation and then at match scale on Tideforge Quay](../art/characters/hearth-and-alloy/idle/stances.webp)

### Alloy’s acrobatics

Alloy’s ninjutsu influence shows in how he arrives, attacks and leaves. He emerges from the smoke already coiled around the catch. The weapon identifies the direction of the hit, and his legs and tabard carry the rotation through it. His supporting hand or boot makes the catch location readable throughout a turn.

| Use This! | Catch through contact | Finish |
| --- | --- | --- |
| Daggers | A fast one-handed cartwheel. Alloy plants his empty palm, scissors his legs overhead and cuts out with the dagger in his other hand. | The first boot comes down and his weight settles low. The exposed landing makes the long punish on block visible. |
| Scythe | He catches low, tucks into a rising corkscrew and opens diagonally. The crescent sweeps upward past his hood into the anti-air space. | The trailing boot touches down as the scythe clears his shoulder. |
| Hatchet | He springs into a tight forward somersault. The upside-down silhouette gives the defender a cue before the hatchet comes down from above. | His free hand braces the deep landing after a blocked overhead. |
| Broadsword | He winds up with both hands, rolls his torso sideways through a butterfly turn and opens into one wide swing at waist height. | His lead boot takes the weight as the blade travels past contact. It remains a plus-on-block mid. |

The flips happen at Alloy’s catch location. Daggers can appear behind the target on the opener. A second call rotates on the side where he already stands, including the Daggers → Broadsword sendback. Each weapon keeps one fixed strike arc. Alloy remains vulnerable during the windup and active frames of the flip. A clean opening hit can branch into the second call. Finishing on a clean hit triggers **Back to the Shadows**, while a blocked attack exposes his recovery.

![Seven registered drawings for each weapon, aligned on the same floor line from catch through discard](../art/characters/hearth-and-alloy/acrobatics/studies.webp)

The motion study plays each swing and discard at full and half speed, then follows the Daggers → Broadsword string on Tideforge Quay. Watch the dagger during the broadsword delivery. It stays in the same plank until Alloy comes back. The counts beside Hearth’s rack update at each handoff. The exposure lengths are for art review.

Run the native prototype from the repository root with `bash scripts/godot.sh --script ../scripts/review-alloy-acrobatics.gd`. Append `-- --returns-only` to start at the two-weapon sequence. [60 fps motion and retrieval study](../exports/Project-G-Alloy-Acrobatics.mp4) · [Pose registration and preview timing](../art/characters/hearth-and-alloy/acrobatics/motion.json)
