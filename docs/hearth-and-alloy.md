# Hearth and Alloy

[Start here to continue the DLC work](hearth-and-alloy-handoff.md). The handoff links the design sheet, animation and attack guides, and live prototype.

Blacksmiths Guild DLC fighter design. The player controls Hearth. Alloy sits on a ledge in the far background and watches the pitch between calls. Hearth is weak up close. Her polearm gives Far Slash and Heavy Slash reach, with a gap in their hitboxes between her body and the striking end. An opponent who gets inside that gap can make a swing miss.

For the entrance, loss and both victory takes, see the [round acting study](hearth-and-alloy-round-acting.md).

## Playable grounded toolkit

In **Versus → Hearth & Alloy**, use left and right to walk, up to jump, and down to crouch and guard. **J / K / L / I** select Punch, Kick, Slash and Heavy. A pad uses **B / A / LT / RT**. The four weapon calls retain their existing bindings. All timings below are provisional at 60 Hz. Startup counts the first active tick. Damage in these move descriptions and tables is given in percentage points. One point takes 10 HP from a 1,000-HP life bar.

| Normal | Acting and striking surface | Startup / active / recovery |
| --- | --- | --- |
| **5K** | Hearth keeps both boots planted, turns the shaft across her hip and drives its blunt ferrule out at waist height. A standing guard can stop this mid. | 10 / 3 / 13 |
| **2K** | Hold down and press Kick. She bends under the rack, tips the shaft and sends the same ferrule out at shin height. The low catches Anvil’s standing guard. | 13 / 3 / 16 |
| **c.S** | At 128 pitch units or closer, check with the ferrule, step back and cut with the steel. Both hits are mids. | 11 / 11–12 and 26–28 / 18 |
| **f.S** | A shallow cut with the steel head. The bare shaft leaves a gap at close range. | 20 / 3 / 24 |
| **5Hs** | An overhead load opens into the longer diagonal. The steel drops to a second active rectangle on ticks 35–36. | 32 / 5 / 46 |

The first active drawing carries a material-colored smear. The next tick keeps the same boot, grip and endpoint clean. Each strike can connect once. Each normal can cancel into a stocked **Use This!** on hit. The pommel checks and both Slashes can also call on block. A blocked Heavy Slash commits Hearth to the entire recovery. A confirmed f.S also chains into 5Hs. During hitstop the drawing and action clocks hold. A buffered cancel starts when play resumes. A whiff spends the whole recovery.

### Hearth’s personal moves

Hearth can finish a confirmed Far Slash with **Long Measure** or challenge a jump with her first super, **Skewered!**. Her second super, **Instruction**, puts Alloy’s four weapon calls under the player’s control. The balance values below are provisional. Frame counts run at 60 Hz. Block advantage is for first-active contact.

| Move | Startup / active / recovery | Damage | On block | Use |
| --- | --- | --- | --- | --- |
| 5P | 7 / 2 / 12 | 3 | −6 | A short standing glove check with the other hand on the pole. |
| 2P | 8 / 2 / 13 | 3 | −7 | A crouching glove check. Either guard height works. |
| 2S | 19 / 3 / 25 | 9 | −15 | The forward steel sweeps low and gives 52 frames of hard knockdown. The bare shaft has a gap. |
| 2Hs | 24 / 3 / 32 | 13 | −23 | A rising mid from a crouched load. The steel reaches above her head. A block commits her to recovery. |
| 236S · Long Measure | 22 / 3 / 35 | 18 | −24 | Hearth advances 74 pitch units into a horizontal mid. A hit gives 66 frames of hard knockdown. |
| 236236S · Skewered! | 12 / 3 / 44 | 42 total | −33 | Two Momentum segments. The diagonal stab catches a jumping opponent. An air block or grounded opponent leaves a punishable stab. |
| 214214Hs · Instruction | 84-frame input freeze / bag release / 0 Hearth recovery | 6–10 per call + 17 on a finishing dive | Depends on the programmed weapon | Two Momentum segments. Alloy runs up to four Use This! strikes while Hearth acts. |

Long Measure keeps its 35 recovery frames on a miss. The latest possible block is −22. A player who confirms Far Slash can enter the quarter-circle during hitstop. A defender who blocks close enough can punish with standing Punch before Hearth can guard or call Alloy. The grounded opponent falls, slides and gets up. An incoming weapon cannot score an extra hit during hard knockdown.

Skewered! can start while Alloy is perched, attacking, carrying a weapon or knocked down. Spending the meter recalls him immediately. Outbound, held and carried weapons drop from their current positions. Pieces already planted remain in the field, and Alloy resumes retrieval after the super. A clean stab holds the target on a fixed point through three attacks. The stab deals 7 damage, the three hits deal 5, 5 and 6, and the spinning drop deals 19. A lethal sequence calls Takeout on the slam. Each player has a separate Momentum meter and weapon inventory in a mirror.

Use **↑** to jump and **J / K / L / I** for Punch, Kick, Slash and Heavy. Holding down selects the crouching normal. P2 uses **W** to jump, **S** to crouch and **V / F / G / H** for the four attacks. On pad use the D-pad or left stick, **B / A / LT / RT** and **Back** to leave a fight. **236** is down, down-forward, forward, relative to Hearth’s facing. Repeat it twice then press Slash for Skewered!. For Instruction, repeat down, down-back, back twice and press Heavy. Momentum starts at zero and builds on contact. The staged review supplies enough meter for each super.

[Watch the personal kit at match speed](../exports/Project-G-Hearth-Long-Measure-Skyhook.mp4) · [Inputs, frame data and recall regressions](../godot/tests/hearth_personal_test.gd)

### Short hop, air dash and jumping normals

Hearth plants the billhook, pushes off for four frames and tucks her boots under the rack. An empty hop peaks 84 pitch units above takeoff on frame 21 and lands on frame 38. Holding forward or back at takeoff gives her a shallow traveling hop. The direction of the air dash is a separate choice.

| Air dash | Stationary startup | Startup after a jumping normal hits or is blocked | Travel |
| --- | ---: | ---: | --- |
| Forward | 10 frames | 5 frames | 36 pitch units in 5 frames |
| Back | 8 frames | 4 frames | 24 pitch units in 4 frames |

Press **Space** for P1, **E** for P2 or **L3** on either pad. The button defaults to forward. Hold away for a back air dash, or double-tap either direction. Hearth gets one air dash per jump and can enter it after jump frame 8. Startup arrests her drift. She then draws her knees up and drops back onto the pitch. All four jumping normals can cancel on hit or block in either direction. A whiff keeps its recovery, and touching down during an attack starts its landing recovery.

| Normal | What connects | Startup / active / recovery | Damage | Landing recovery |
| --- | --- | --- | ---: | ---: |
| j.P | A compact glove jab at eye level for air-to-air checks | 6 / 3 / 9 | 3 | 3 |
| j.K | A down-forward boot for close jump-ins | 8 / 4 / 13 | 6 | 3 |
| j.S | A lateral cut with the billhook head for contesting air space | 13 / 3 / 19 | 9 | 4 |
| j.Hs | A slower descending axe-head cut that can reach a standing defender | 17 / 3 / 25 | 13 | 6 |

All four are overheads. A grounded defender can stand-block them. Both polearm attacks preserve the gap along the shaft. The first contact drawing carries a material-colored smear, followed by the clean endpoint. The rack and billhook use the same scale through takeoff, strike and landing.

At the top of the hop, the tucked dash puts the lowest boot hurtbox 154–155 units above the pitch. Smoke’s Venom Sabre reaches about 142, Furnace Cleaver about 124 and both Obsidian pillars reach 150. The matchup test runs the native moves through their full lifetimes in both facings. At the tested spacings, a crest dash clears all four, while an empty hop or a dash six frames late gets hit. The two persistent pillars also require enough sideways room to land outside the crystal.

[60 fps gameplay and Smoke spacing comparison](../exports/Project-G-Hearth-Aerial-Kit.mp4) · [Movement controller](../godot/scripts/hearth_air.gd) · [Drawings and registration](../scripts/hearth_air_art.py) · [Matchup regression](../godot/tests/hearth_air_test.gd)

### Aerial weapon calls, throws and Burst

Airborne Hearth can throw any stocked **Use This!** weapon from a free hop or cancel j.P, j.K, j.S or j.Hs on hit or block. On a whiff, her normal must recover first. During the four live frames from reach to release she holds her height and travels **24 pitch units backward**, six per frame, the same distance and travel speed as her back air dash. The wall limits this travel. On the fifth frame she can attack, guard or spend an available air dash while Alloy goes for the catch. The throw preserves her current air-dash charge. Hitstop pauses the throw and recoil together. The first call still snapshots the opponent’s location and a chained call aims at Alloy.

| Ground throw | Input | Release |
| --- | --- | --- |
| Forward | Toward + Punch and Kick together | Hearth steps in, braces the shaft and hops into the lift. Alloy meets the launch with a knee, chambers his leg and side-kicks the opponent down the pitch. |
| Back | Away + Punch and Kick together | Hearth turns under the grip and throws across her back. Alloy follows the reversal with a cartwheel kick and a descending heel. |

Both throws start in 2 frames and reach 104 pitch units. A connected throw lasts **160 frames from capture to release**, or 2⅔ seconds at 60 fps. The defender can tech during the first 6 frames. Release deals 90 HP (9%) and gives the opponent 42 frames of knockdown. The captains finish **340 pitch units apart**. At a wall Hearth takes the unused displacement. P1 uses **J+K**, P2 uses **V+F**, and pad uses **B+A** with the selected direction.

A perched Alloy prepares after the tech window closes and leaves in smoke on frame 42. Hearth lifts on 48. Alloy strikes on 72 and 104. The opponent lands on 132 and skids 38 units as Alloy returns to his perch on 146. If Alloy is busy or down at capture, Hearth carries the opponent through the lift and throws them herself. Alloy’s weapon and recovery clocks keep running. A weapon goes back into stock when he hands it over. [60 fps throw review](../exports/Project-G-Hearth-Alloy-Throws.mp4) · [Choreography and contact marks](../godot/scripts/hearth_throw.gd) · [Sprite registration](../scripts/hearth_throw_art.py)

With a full **BURST!** gauge, press **N** for P1, **B** for P2 or **R3** on pad. Keyboard also accepts Drive (**O** for P1 or **Q** for P2) plus any normal. Hearth draws her arms in around the pack and releases a pressure ring on frame 8. A clean neutral Gold Burst fills Momentum. A Blue Burst escapes hitstun or blockstun. A blocked ground Burst is **−45**. A blocked air Burst leaves **30 frames of grounded recovery after touchdown**. Supers and grabs lock both gauges. Charge carries between rounds and refills for a rematch.

[60 fps gameplay review](../exports/Project-G-Hearth-Keepaway.mp4) · [Gameplay and meter tests](../godot/tests/hearth_defense_test.gd)

### Instruction

Enter up to four **Use This!** button presses during the 84-frame freeze (1.4 seconds). Keys **1 / 2 / 3 / 4** select Daggers / Scythe / Hatchet / Broadsword. Player two uses **R / T / Y / U**. Both controllers use **X / Y / LB / RB**. Release and tap again to repeat a call. Four of one kind is legal, including when its weapon is already on the pitch. Leaving slots empty shortens the program. With zero entries Hearth spends the meter and throws an empty bag. Alloy resumes any collection already owed.

Hearth releases the bag on the last freeze tick. From that frame she can move, jump, guard or start another eligible attack. The bag carries just the pieces needed for the program. Alloy reuses matching steel already on the pitch first. One Daggers call needs one blade, two calls can use the pair, and later calls reuse them. A previously carried piece drops where Alloy was recalled. The first catch is on tick 33 after release. Each swing uses its normal hitbox and guard height. First-slot Daggers crosses behind the target. Later calls attack from Alloy’s established side. Between programmed swings there are **18 gameplay frames (0.30 seconds)** after the previous recovery and before the next catch. Hitstop pauses the count. Alloy takes his full punishable recovery on block or whiff. A clean intermediate hit sends him into smoke two frames after releasing the weapon. Hearth can act throughout the gap. The final clean hit goes directly into the vault animation.

Programmed Daggers / Scythe / Hatchet / Broadsword deal **6 / 8 / 9 / 10** damage. A clean hit on the last entered slot confirms **one** Alloy-only vault. He keeps that implement in hand, crosses the opponent and drives it down for **17 damage** and **58 frames of hard knockdown**. A final block or whiff ends the sequence on the weapon’s recovery. The super’s own damage gives Hearth no Momentum.

Instruction is available while Alloy is perched, collecting, carrying or handing steel back. His knockdown, attack (including the initial weapon flight), attack recovery, retreat and an active super lock it out. A rejected attempt preserves the meter. Only pieces Alloy caught for a swing need a new delivery, whether the strike hit, was blocked or missed. If he is interrupted, any uncaught pieces from the satchel go straight back into Hearth’s stock. Weapons already spent before the super still need their original pickup. Alloy returns used kinds in first-use order, bundles spent daggers on one trip, then collects other outstanding pieces newest first. Four Broadswords leave one broadsword to retrieve. Skewered! can interrupt Instruction, even after an Alloy punish, and leaves outstanding weapons available for collection.

[Compare the two cutaways](../exports/screenshots/super-freeze/Project-G-Hearth-Alloy-Supers.webp) · [Watch both supers in local matches](../exports/Project-G-Hearth-Instruction.mp4) · [Program and inventory regression tests](../godot/tests/hearth_instruction_test.gd)

### Close Slash into Far Slash

Press **L / LT** once at close range for both hits. Tap Slash again after either contact to queue Far Slash. It starts after the second contact has shown its clean endpoint. If the blade misses, the queued follow-up expires with recovery. Far Slash still uses its own 12-unit step and steel hitbox.

Hearth loads the pommel through tick 10 and checks the opponent at waist height on 11–12. On 13–20 she retreats 72 pitch units. She pulls the grip across her hip, takes the weight on her rear boot, brings the blade over her shoulder and catches the downswing on her lead leg. The chained Far Slash begins from that extended cut. On recovery she draws the wood back to her chest before leaning on the ferrule. The return cut lands on 26–28. Each first active exposure uses its material smear, followed by the same clean endpoint. Both hits use the registered 222-unit polearm. If Hearth's wall arrests her retreat after contact, Anvil slides back by the remaining distance over those same ticks. A whiff moves Hearth alone.

When Far Slash cancels into Heavy Slash, the extended steel brakes at the hip and travels back over her shoulder before the downward strike. The provisional damage is 4 + 6, then 11 for Far Slash. On an early buffer the three hits connect before Anvil can recover. A guarding Anvil can block all three. [Watch the match-speed route, slow replay and corner guard](../exports/Project-G-Hearth-Close-Slash.mp4)

### Stance and travel

Hearth breathes over the planted pole with both hands stacked. During a longer rest she looks down, opens her upper hand to ease its stiffness and stacks it again. An input can interrupt the gesture immediately. Forward walking places the pole ahead and brings her weight onto the lead boot. Retreat has six separate drawings in which she slides the rear boot back while still watching Anvil. Both cycles advance by distance traveled. The remaining weapons follow the rack in each pose, and Alloy returns spent weapons to Hearth’s current position.

The local bout starts with Hearth on the left. Facing, footwork, the throw origin, strike arcs, opponent hurtboxes and sendback share the same stage coordinates when the matchup is mirrored. The input replay demonstrates the confirmed string from both sides. [In-game capture](../exports/Project-G-Hearth-Alloy-DLC-Audit.mp4) · [Source sprites and registration](../art/characters/hearth-and-alloy/ground/) · [Godot regression test](../godot/tests/hearth_ground_test.gd)

## Hearth’s standing polearm normals

First design pass for **standing far Slash (f.S)** and **standing Heavy Slash (5Hs)**. Both are grounded mids. Use f.S as the quicker spacing check and the first candidate for the Daggers → Broadsword pickup. Use 5Hs as the slower, longer-reaching commitment off a confirmed f.S or a deeper sendback. Both leave a close opponent inside the blade. Close Slash supplies the retreating starter at point-blank range.

Use the [forge-orange design sheet](../art/characters/hearth-and-alloy/design-reference.png) and selected [Stacked Hands registration](../art/characters/hearth-and-alloy/poses.json). Start and settle in the stacked grip. Keep Hearth’s head and hair, shoulder plates, loaded-rack silhouette, pole length and hand order consistent across all keys. Paint the torn apron and sleeves with the sheet’s orange ramp. Hearth’s personal polearm has a broad forward axe blade, a straight point and a deep rear billhook. Keep it at 222 pitch units from ferrule to point through every pose, including the handoff, cast and round endings. Register the opening step at the boots, transfer weight to the lead leg and rotate the weapon through her hands. Keep the rack attached to the torso and expose only the weapons in stock. [Billhook and axe in guard and Heavy Slash](../exports/Project-G-Hearth-Billhook.webp)

### Provisional exposure and collision

Count action ticks from one, with startup naming the first active tick. These timings run in the local DLC bout. At full spacing f.S steps forward 12 pitch units and 5Hs lunges 52. The wall and the opponent’s pushbox limit the step. Hearth recovers where her lead boot landed. Read the actual attack age for presentation, including when it freezes on hit or block. Damage, stun and hitstop use provisional values in the local bout. Pushback and final match tuning remain open.

| Move | Loaded hold | First active and smear | Clean contact and follow-through | Locked recovery |
| --- | --- | --- | --- | --- |
| **f.S** | **1–19.** Step six units, draw back over the rear shoulder, then bring the weight under the crown of the cut. After Close Slash the grip first brakes at the hip. | **20.** Turn the hips and deliver the steel to waist height. The final six units of the step carry it forward. | **21–22.** The planted boot, both hands and tip hold their endpoint clean. | **23–46.** Let the edge dip, lift the shaft and return to the crutch stance. |
| **5Hs** | **1–31.** Take the first stride, sit into the rear load through 21, then drive off the rear leg. | **32.** The hips and hands turn together. The lead foot finishes the 52-unit lunge as the steel comes down. | **33–34.** Hold the contact drawing clean. **35–36.** The lower follow-through owns the final two active ticks. | **37–82.** Brace on the lead leg, brake the blade low, then bring the butt back under Hearth’s weight. |

For each first-active smear, trace from the loaded drawing’s forearm and grip along the exposed shaft to the steel head. Use sleeve orange, leather grip, wood shaft, brass fittings and steel as separate sampled bands. Narrow the bands near the hands, keep the leading fingers readable and bring the trail in front where the shaft crosses the apron. Use the solid contact drawing under the trail. On the next exposure remove only the trail, with grip, tip, body, pivot and facing held. The final two active ticks of 5Hs use a smaller solid change in blade angle. Keep this slower than the first-active snap.

Author reach from the right-facing clean blade in world space, with zero at Hearth’s registered root. Put the inner edge at the nearest damaging steel and the outer edge at the tip. Fit the rectangle to the blade silhouette without extending it along the bare shaft, butt or smear. Measure the total reach of 5Hs from the start of its lunge. Refit the active steel rectangle on its lower key. Verify those edges against a defender’s actual hurtboxes at legal pushbox spacing. Use legs, torso and arms, and head for Hearth’s hurtboxes, with an optional fourth box only if needed for an extended limb. The rack and polearm add no projecting hurtbox. Mirror the art and both box sets around the same root. Keep the stable standing pushbox.

Far Slash chains into Heavy on hit or block. Heavy can call on a clean hit. On block it has ten ticks of blockstun and 46 ticks of recovery. Anvil recovers 40 frames earlier on a first-active block and 36 earlier on the last active tick. From inside his step-in range he can close the distance and punish before Hearth can guard. A whiff also spends the full recovery. Use the contact tick, cancel input tick and first actionable Hearth tick to check that Drive adds zero recovery. Alloy’s departure, catch and swing run on his own clock. A Slash or Heavy Slash never spends rack stock by itself.

[Animation standard](attack-animation-standard.md) · [Fillet sweep exposure example](../art/characters/fillet-v1/production/sweep-timing/README.md) · [Smear checklist](attack-smear-requirements.md) · [Combat rules](combat-rules.md#frame-notation-and-editor) · [Collision rules](collision-rules.md) · [Timed hitbox editing](move-workshop.md#change-hitboxes-during-active-frames)

### First match review

- At midscreen in both facings, check point-blank whiff, inner edge, tip contact and just beyond the tip. Hold the opponent in legal spacing and step across each active key. On 5Hs, check the lower box where it replaces the first box. Compare hit and block at the inner edge and tip, and confirm a crouching defender can block each mid.
- Run hit, block and whiff at 1× and 60 Hz before stepping the replay. Check the solid silhouettes with effects hidden. At fixed root, compare ticks 20/21 and 32/33 for identical grip, tip and boot placement. Check hitstop on contact, Drive cancels on hit, Far Slash cancels on block, the full blocked Heavy lockout, whiff recovery, and mirrored strike and body geometry. Repeat after editing startup or active duration to check that the presentation follows the resulting phase boundaries.
- Record **f.S → Daggers → Broadsword → f.S** with Hearth on each side. Have the defender guard as soon as possible after the starter. Both of Alloy’s swings must keep the combo continuous, and Broadsword must place a body hurtbox inside f.S’s active blade but outside the shaft gap. Log action ticks, defender stun expiry and defender position relative to Hearth at each contact. Try 5Hs as a pickup once the f.S route holds in both facings.
- Tune the combo in the live match using Daggers hitstun for the second throw and catch, then Broadsword sendback and hitstun for the pickup. Preserve the blade gap when changing that spacing. The prototype’s smoke/catch exposures are provisional alongside the new normal timings.

The live regression starts the route at 170, 205 and 236 pitch units in each facing. All six trials land four hits against a defender instructed to guard on the first available frame. Versus integration and final balance are open. [Regression](../godot/tests/hearth_bout_test.gd) · [In-game examples](../exports/Project-G-Hearth-Alloy-DLC-Audit.mp4)

## Use This!

Hearth can cancel her normals into a Drive special named **Use This! (Weapon)**. She throws a stocked weapon from her back storage. The order of the call determines where she throws it.

1. **Opener.** Hearth aims at the opponent’s position when she issues the call. Alloy sets off a smoke bomb at his seat on the input frame. He disappears while the weapon travels, then materializes at the locked spot with his receiving hand open.
2. **Follow-up.** If the opener hits or is blocked, Hearth can throw one more stocked weapon to **Alloy’s current position**. Alloy releases the first weapon after its swing. Another local smoke burst covers his departure from that spot. He reappears on the same side, catches the next weapon and turns with it. The first weapon can still be falling.

Alloy starts the weapon’s attack as soon as he catches it. Each weapon follows its own fixed arc and hitbox. An opponent who moves out of that arc can make the swing miss.

Ground calls add zero recovery frames to Hearth. Air calls hold her height for four frames and move her back the distance of her back air dash. Alloy runs his own startup, active and recovery clocks. He becomes vulnerable when he appears for the catch. A clean hit gives him Back to the Shadows protection from contact through the first delivery. A block or whiff leaves his attack recovery punishable. [Aerial call timing](#aerial-weapon-calls-throws-and-burst)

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
| Daggers | Fast cartwheel cut. Crosses behind on the opener and keeps the catch side on the follow-up. | 38 | 3 | 16 | 50 | −30 |
| Scythe | A rising crescent that reaches above the standing head. | 40 | 4 | 21 | 23 | −5 |
| Hatchet | A descending overhead that opens crouching guard. | 42 | 4 | 24 | 24 | −12 |
| Broadsword | A slow, wide mid for frame traps and the sendback. | 44 | 4 | 27 | 35 | +4 |

Each active tick checks the same weapon-specific arc against the opponent’s current body regions. Stepping out can make a locked throw miss. Stepping in on the last active tick can still take the hit. A blocked attack opens one follow-up opportunity. When Hearth lets the blocked opener finish, Anvil’s seven-frame response punishes Daggers and Hatchet. [Collision and timing](../godot/scripts/alloy_controller.gd) · [Block and late-contact tests](../godot/tests/hearth_bout_test.gd)

## Daggers into Broadsword

**Hearth normal (hit confirm) → Use This! (Daggers) → Use This! (Broadsword) → Hearth normal**

Hearth confirms her normal into Daggers, putting Alloy behind the opponent. When Daggers hits, she throws him the Broadsword at that same spot. He swings toward Hearth and knocks the opponent back into her reach. The hit sends them left when Hearth is on the left and right when she is on the right. Both calls are spent. Hearth lands the follow-up herself while Alloy retreats.

Far Slash gives 42 ticks of hitstun. Daggers gives 50 to cover the second throw, catch and slower Broadsword startup. Broadsword sends Anvil up to 72 pitch units toward Hearth and brakes at far Slash spacing when the target begins outside it. Its 35 ticks of hitstun allow the returning cut to connect beyond the shaft gap.

Playtest from normal polearm spacing at midscreen with Hearth on each side. A defender guarding at the first possible frame after the opening hit must stay in one uninterrupted combo through Hearth’s follow-up normal.

## Returning weapons

Scythe, Hatchet and Broadsword each have one use before retrieval. Throwing one empties its slot until Alloy returns it to Hearth’s pack. **Daggers has two uses before retrieval**, and each call spends one. Hearth can spend both in a single Daggers → Daggers string if the opener hits or is blocked. That spends both calls for the outing and leaves two distinct daggers on the pitch.

After **every swing**, Alloy lets go. The dagger and broadsword bury point-first, the hatchet catches on its bit, and the scythe lodges on its crescent. The weapon stays at its landing spot on hit, block, whiff or interruption. It also stays there when Hearth chains another call or Alloy disappears into smoke. A planted weapon causes no hit and stays on the pitch while Alloy is down.

Left to himself, Alloy goes to the weapon, pulls it free, carries it back and puts it into Hearth’s rack. The rack slot becomes usable at that handoff. For two different weapons he collects and returns the **most recent weapon first**, then goes back for the earlier one. On a Daggers → Daggers string he collects both physical daggers and delivers them together. If Hearth spent only one, the other remains available throughout.

After attack recovery, Alloy steps into a lane about 22 pitch units behind the captains. He draws at 88% of his foreground height during the delivery. He travels behind both fighters for the whole retrieval. The run out, the pickup and the pull from the ground are safe, including the trip between two dropped daggers. On a normal delivery, his vulnerable window opens when he turns home with the weapon and closes on the frame it enters the rack. His cloth and equipment lose saturation whenever he is invincible, including on his perch. His full orange or blue-green palette returns on the exact frame opponents can punish him. Loose weapons keep their painted colors. Back to the Shadows protects the fast delivery following a clean hit. A later, separate delivery follows the normal rule.

Only Hearth has a health bar for the pair. Every confirmed hit on Alloy ends his outing in a hard knockdown. He drops any weapon in flight or in hand at its visible position and falls at the point of impact. In the final 32 ticks he tucks over one shoulder, plants his palms and rolls back into the retrieval lane. A punish during a delivery sends him a little farther back from that lane. For four seconds (240 gameplay ticks at 60 Hz) he cannot collect or deliver weapons or answer **Use This!**. Further swings cannot restart the timer. On the first recovered tick he resumes collection. Until he picks a weapon up, Hearth can redirect him with a fresh call from the stocked slots. Each dropped weapon still needs a physical handoff to refill its slot.

For example, a blocked Hatchet followed by a clean Broadsword leaves both planted. Alloy can take the quick **Back to the Shadows** trip with the broadsword once he picks it up. The hatchet stays where it landed through that entire delivery.

## Visual design

Hearth wears forge orange on her undersleeves and torn apron. Alloy carries the same dye on his tabard hems and the anvil marks printed on ivory. The base cloth is `#E66F18`, with a `#974911` shadow and a `#F47920` highlight. Their worn steel, brass fasteners and leather follow the Blacksmiths Guild’s other equipment.

![Hearth in her stacked-hands idle, Alloy at the same gameplay scale, his perched idle and dagger cartwheel, their weapon rack and costume palette](../art/characters/hearth-and-alloy/design-reference.png)

[Print the one-page A3 design reference](../art/characters/hearth-and-alloy/design-reference.pdf)

The original scale study places the pair beside the six standing guards. Hearth’s heavy rack and light hair distinguish her upper body. Alloy’s lean frame, V-shaped steel collar and two amber eyes identify him even at background scale.

![Hearth and Alloy in neutral and at a common scale with all six existing fighters](../art/characters/hearth-and-alloy/roster-scale.webp)

Each of the nine stage areas has six seats on its painted middle layer. Alloy can watch from the forge sill, a quay post, a balcony or a rail. His hips track the support as the camera moves. Once a different seat stays closer to the fight for 14 ticks, he changes places in smoke. Hearth can call him throughout the move. In a local mirror, each apprentice uses three separate seats and returns to his own captain. [Watch the two apprentices on the quay](../exports/Project-G-Alloy-Fieldwork.mp4)

![Tideforge Quay at match scale, from Hearth and Alloy at rest through the smoke departure, empty-handed reappearance and catch](../art/characters/hearth-and-alloy/tideforge.webp)

The transparent source drawings face right. Register grounded poses on the supporting boot or palm and carry the hips through the airborne poses. Keep the same anatomical scale when mirroring or changing depth. The rack, blade tips and cloth sit outside that measurement. [Neutral keys](../art/characters/hearth-and-alloy/guard.png) · [Pair registration](../art/characters/hearth-and-alloy/poses.json)

### Hearth’s standing idle

**B · Stacked hands** is Hearth’s standing idle. She leans her shoulders over both grips with the pole butt planted between her boots. On a call she takes one hand off the pole to throw and settles it back on the shaft. The boot contacts, scale and pole stay registered through the gesture. Each expended weapon leaves a visible empty slot until its delivery.

The original comparison shows B between the walking-stick and underarm-brace sketches, with all three grounded on Tideforge Quay.

![Three standing idle pose options for Hearth, first in isolation and then at match scale on Tideforge Quay](../art/characters/hearth-and-alloy/idle/stances.webp)

### Alloy’s acrobatics

Alloy’s ninjutsu influence shows in how he arrives, attacks and leaves. At 60 fps his first departure drawing starts on the call, he clears the origin on frame 3, and he reappears empty-handed on frame 31. Each throw spins end over end around the painted implement’s balance point. Daggers makes an extra turn. The rotation slows near the apex so the silhouette stays readable, and the grip meets his glove on frame 34. On frame 35 his hips carry the catch straight into the swing. Counting from the catch, Daggers hits in four ticks, Scythe in six, Hatchet in eight and Broadsword in ten. Each weapon uses one forged illustration for its rack hardware, flight, held poses, discard and retrieval. The broadsword briefly turns edge-on as his shoulders rotate. The first active tick shows a front-layer trace from the forearm through the grip to the blade, followed by the same pose clean. The throw and the swing share the live 60 Hz clock. The weapon identifies the direction of the hit, and his legs and tabard carry the rotation through it. His supporting hand or boot makes the catch location readable throughout a turn.

| Use This! | Catch through contact | Finish |
| --- | --- | --- |
| Daggers | A fast one-handed cartwheel. Alloy plants his empty palm, scissors his legs overhead and cuts out with the dagger in his other hand. | The first boot comes down and his weight settles low. The exposed landing makes the long punish on block visible. |
| Scythe | He catches near the floor, drives off his rear leg and brings both fists up. The crescent sweeps past his hood into the anti-air space. | The trailing boot touches down as the scythe clears his shoulder. |
| Hatchet | He springs into a tight forward somersault. The upside-down silhouette gives the defender a cue before the hatchet comes down from above. | His free hand braces the deep landing after a blocked overhead. |
| Broadsword | He winds up with both hands, rolls his torso sideways through a butterfly turn and opens into one wide swing at waist height. | His lead boot takes the weight as the blade travels past contact. It remains a plus-on-block mid. |

The flips happen at Alloy’s catch location. Daggers can appear behind the target on the opener. A second call rotates on the side where he already stands, including the Daggers → Broadsword sendback. Each weapon keeps one fixed strike arc. Alloy remains vulnerable during the windup and active frames of the flip. A clean opening hit can branch into the second call. Finishing on a clean hit triggers **Back to the Shadows**, while a blocked attack exposes his recovery.

![Eight sampled moments for each weapon, aligned on the same floor line from catch through discard](../art/characters/hearth-and-alloy/acrobatics/studies.webp)

The motion study plays each swing and discard at full and half speed, then follows the Daggers → Broadsword string on Tideforge Quay. Watch the dagger during the broadsword delivery. It stays in the same plank until Alloy comes back. The counts beside Hearth’s rack update at each handoff. The viewer uses the same registered weapon heads, first-active smears and timing as the playable bout.

Run `bash scripts/godot.sh --script ../scripts/review-alloy-acrobatics.gd -- --live` to try a call on the pitch. Press **1** for Daggers, **2** for Scythe, **3** for Hatchet or **4** for Broadsword. Hold **Shift** with the number to have the opponent block. Press **P** to test opponent contact on that frame. The review and the playable bout use the same four-second hard knockdown.

A second call after contact chains from Alloy’s current position. The viewer also accepts `--area 0` through `--area 8`. Use `--returns-only` for the recorded two-weapon outing or omit the options for the full study. [Current match-speed attacks and local mirror](../exports/Project-G-Alloy-Fieldwork.mp4) · [Forged weapons and contact poses](../exports/Project-G-Alloy-Forged-Weapons.webp) · [Tideforge smoke call at 60 fps](../exports/Project-G-Hearth-Alloy-Smoke-Call.mp4) · [60 fps motion and retrieval study](../exports/Project-G-Alloy-Acrobatics.mp4) · [Pose registration and preview timing](../art/characters/hearth-and-alloy/acrobatics/motion.json)
