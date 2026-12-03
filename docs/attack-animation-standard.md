# Attack animation standard — approved Fillet timing process

Supers additionally follow the [26 November super direction](super-animation-standard.md):
full-body crescent motion, sudden impact, long follow-through and permission to
adjust timing when needed. That exception applies only to supers.

The user approved Fillet's held-pose sweep on 2026-11-19 and requested this
process across the rest of her kit and future attacks. This supersedes automatic
"new drawing every two frames" as the default. A drawing is a choice, not a timer.

1. Read the current move data first: first active frame, active windows, recovery,
   hitstop, hitbox changes, root travel, airborne/grounded transitions, branches
   and capture/release events. Preserve all gameplay values.
2. Write an exposure plan before making art. Hold a compact loaded pose through
   the last startup frame. The **largest attacking-limb/weapon movement must be
   the last-startup → first-active transition**. Do not spend that extension on
   a nearly completed strike during startup. A moving approach still follows its
   existing gameplay root; presentation must not change travel or contact time.
3. Show readable contact, then a smaller follow-through, withdrawal and settled
   recovery. Use deliberate holds. Keep extra active drawings only where they
   explain an actual path or hitbox change. Recovery may settle visually before
   it becomes actionable; its remaining lock still comes from the move data.
4. Reuse consistent approved drawings where possible. Use one source sheet and
   one fixed body scale per action; anchor support feet or the airborne pelvis.
   Never alternate incompatible drawings merely to increase frame count. Verify
   head size, limb lengths, palette, knife ownership and silhouette continuity.
5. Generate missing art with the image generator and preserve source PNG bytes,
   prompts, references and checksums. Follow approved choreography. If a new
   direction needs a choice, use windup/contact/follow-through options with
   direction arrows before production. Fillet's remaining kit is explicitly
   authorized to use the supplied implementation-pack choreography directly.
6. Keep effects separate where possible. Weapon arcs may extend the visible cut
   to its authored hitbox (explicitly authorized for Fillet); they add no hurtbox
   or damage area. No automatic limb stretching, crossfade or blended poses.
   Carry each smear through the last stretch of actual travel. On the next
   animation frame, show the solid striking limb or weapon in the **same end
   position** for at least one clean frame. Reuse the endpoint drawing and
   pivot, removing only the trail. Overlay the two frames at the fighter's
   root to check the grip, tip and supporting foot. A legal cancel or
   interruption still takes effect on its authored tick.
   For a broad weapon swing, trace the exposed handle from the gripping
   hand through to the striking end. Give each moving section its own
   material colors, sampled from the solid drawing. Let the bands narrow
   near the arm and keep the fingers visible in front of the sweep.
7. Use saved simulation clocks for pose selection: action age for attacks,
   shared capture clock for paired moves, and actual hitstop/counter slowdown.
   Paired latch and release accents follow their own real event times; never
   invent an impact on a missed capture. Landing, interruption, legal cancels
   and rollback take precedence over a decorative clip.
8. Review **at 1× / 60 Hz first**, then slow down for alignment checks. Show whiff
   and real contact separately. Validate both facings, feet/pelvis registration,
   strike reach, first-active timing, recovery end, edited timings and replay.
   Use MP4 or the browser player for exact game-speed presentation; slow GIFs
   are inspection aids. A pretty still or a smooth slow loop is insufficient.

For inherited rasters, record the selected loaded/contact/finish/retract source
keys explicitly. Measure the attacking tip/limb in adjacent keys when reviewing
the active snap; a large overall root displacement must not mask a weak strike.
Two-frame throws combine preparation into frame 1 and latch on frame 2. Rekka
branches preserve their common entry until the authored divergence frame.

Reference implementation: [Fillet 2S timing](../art/characters/fillet-v1/production/sweep-timing/README.md).
Current whole-kit plan: [Fillet kit timing](../art/characters/fillet-v1/production/kit-timing/README.md).

Shark's full-kit application is documented in [Shark v2](../art/characters/shark-kit-v2/README.md). A normal-throw capture must have separate whiff and connected recovery tracks: latch/load follows the capture clock, and the release pose only begins after capture succeeds. Include separate weapon endpoints and effect extents when framing an animation review so long attacks stay visible. Validate atlas alpha in the runtime as well as in the image preview; image-tool previews can conceal translucent background haze.

The [20 November guide audit](attack-animation-audit-2026-11-20.md) adds a repeatable
review check: include hit, block and whiff recordings, a silhouette/effects toggle,
and the previous actual recording. For casts, separate the caster's visual
follow-through from the projectile's saved lifetime. A body may settle during
its existing action lock, but art must never shorten that lock. Check the source
against the moving hand as well as the feet; a recovery jump should not be larger
than the first-active strike. Record unresolved readability issues explicitly.

The [Fillet guide audit](fillet-animation-audit-2026-11-20.md) adds two source
registration checks: inspect transparent atlas gutters at runtime (generated
figures need not occupy equal-width cells), and compare anatomical anchors
across source columns before assigning pivots. A narrow swept strike must lose
its low trail when its later active geometry becomes high-only. Validate the
actual pixels with effects hidden; a detached effect cannot substitute for
missing arm/weapon reach.

## Lessons from the approved Tapper exchange

For each rough, give the animator the preceding pose, the next playable action,
and the opponent's position at contact. Name the supporting foot, what starts
the turn, the path of the striking surface, and where the fighter catches their
weight. In Tapper's side switch, his boot brakes, his face finds Fillet on the
new side, and his sash finishes traveling in the old direction. Those details
give the next punch a starting position. Use each fighter's own posture and
equipment to find an equally legible transition.

Keep skull size, costume landmarks and weapon length consistent across held
keys. A passing drawing can compress, stretch or repeat a moving part. Review
the complete exchange with both fighters at match scale, first with impact
effects hidden. Include the defender's response and one legal cancel where
applicable. Keep review batches to five actions and get approval before the
next batch.

### Smear review — Tapper standing Heavy Slash (5Hs)

Use the approved whiff as the baseline. Keep the passing drawing on frame 13.
Try a hand-drawn smear on frame 14, then show the solid staff on first active,
frame 15. Trace the brass hook from above Tapper's head toward its contact
position. Widen the gold shape along the outer sweep, taper it toward the grip,
and leave clear space around the face and hands. Keep the leading hook short
of its contact position until frame 15. Select the cel from the attack clock
so hitstop holds the solid contact drawing. Treat the smear as fighter art
so it also reads on whiff with sparks disabled.

Compare the approved and smear versions on whiff, hit and block at normal
speed, including a tip-range hit. Check that the arc reads in the intended
direction, that its far edge suggests the real reach, and that the contact
pose still has the sharpest arrival. Use repeated foreshortened shapes for a
swing coming toward the camera and a tapered ribbon for a swing across the
screen when those paths suit the move.

The 28 November A/B review candidate uses a tapered brass arc joined to the
front hook on frame 14. The rear hook stays solid. The four native replays
cover a whiff, hit, block, and a left-facing hit at maximum range. Hit and block
hold the solid frame-15 drawing for the existing 14 ticks of hitstop. The
maximum-range hit still shows daylight between the solid hook and the defender.
Review the smear on its own merits and track that contact alignment separately.
The follow-through revision keeps the same frame 14. On frame 15, a brass
arc meets the solid contact hook and freezes with it during hitstop. A new
passing pose on frame 16 lowers the shoulders, hands and staff together. A
shorter arc followed the hook into its low finish in the first revision.
The current review carries the swing one tick farther. Frame 16 rolls the
shoulders and shaft down from contact, frame 17 passes the front knee, and
frame 18 lands in the low finish with the last trail. Frame 19 reuses the
frame-18 body and staff with the trail removed. In the whiff replay, hiding
the trail on frame 18 gives a pixel-identical frame 19. The current candidate
widens frames 14–18 to the hand. Cream and taupe follow the handle wrap,
bronze follows the collar, and bright brass follows the outer hook. This
revision was approved and is now registered in Tapper’s playable Heavy Slash.

## Roster rollout and drawing continuity

Use the full-body and material-colored smear treatment for Anvil, Hammer,
Smoke, Tapper, Shark and Fillet. Shark gets newly staged attacks across all
28 enabled slots, including throws, follow-ups, Drive and supers. Review moves in groups of five. For this rollout the owner delegated the remaining approvals and integration.

Check the entire sequence from guard through recovery and back to guard.
Trace each arm from a recognizable shoulder through the elbow and wrist to
the fingers. Follow the same grip, costume asymmetry and weapon end into the
next drawing. During a turn, mark where the far arm passes behind the ribs
and where it reappears. Repeat the check facing both directions. Compare the
clean body under the final trail with the next clean exposure at the same
root and scale. For paired moves, track both bodies through the release.

For Shark, the bare right shoulder leads to the hook hand. The ivory jawbone
pad sits on the left shoulder of the dagger arm. A side change mirrors the
whole fighter. Track the hook, butt ring and triangular dagger separately.
In the first review batch, the far Slash leads with the butt ring and the
Heavy Slash carries the open hook through a wider arc. The five approved attacks are 5P, 5K, f.S, 5Hs and 2S. Their registered drawings are in the playable atlas.

### Scale and foreground smear review for every batch

At locked camera zoom, place each cel at its gameplay pivot on the same floor
line. Include the actual preceding and following guard, standing or crouching
as appropriate. Trace a short rigid head landmark and compare the mass of the
torso and boots. For upright returns, measure eye height above the planted
sole against idle. For a low move, compare the return with crouch guard.
Check entry, passing, contact, follow-through, clean hold, recovery and any
playable cancel in both facings. Show the batch on one world-space grid.
Record any intentional foreshortening, squash or stretch and the drawing on
which normal proportions return. Keep camera impact zoom out of the size
measurement, then verify the result at match zoom.

The striking surface determines the smear. On a kick, follow the pant leg,
shin, cuff and sole. On a jab, carry the forearm and hand into the contact
edge. Match the material colors across the sweep. Put the main stroke in
front of the fighter as the strike crosses the body. A rear windup can pass
behind the shoulder and emerge in front. Check the overlap against the clean
drawing so the grip, face and striking edge read. Add distinct smear drawings
through fast travel, shorten the trail as the limb brakes, and follow the last
one with the exact same registered pose shown clean. Count exposures on the
action clock so a hitstop hold counts as one drawing.


### Playable roster pass

The workshop currently enables 167 move slots. Shark has 28 newly staged tracks. His 2Hs changes from waist-level reach to an overhead hook on the second active frame. His throws use the paired clock for their grip and release. Undertow uses separate recovery drawings for its side switch and its miss.

Anvil, Hammer, Smoke, Tapper and Fillet use their existing drawings with move-specific contact landmarks, material colors and weight transfer. The arena reads the saved action or capture clock for both the body and the foreground stroke. The registered point on the striking surface stays fixed at contact while the hips and chest continue through the pose. Tapper’s 5Hs and the first five Shark attacks carry their approved strokes in the art itself.

Run the presentation regression from the repository root with `godot --headless --path godot --script res://tests/attack_motion_test.gd`. It previews each enabled move in both directions and checks the native snapshot and attack boxes across each render.

### Guard and attack transitions

At rest, hold the fighter’s weight, foot placement, head and weapon grip. Give loose material a small breeze with a delay between the free ends. Hammer’s scarf tips catch it ahead of his tabard. Pin the hair at the scalp. Smoke’s long locks and coat tails follow on different beats. Use a shorter lift for Fillet’s cropped hair and move the ends of Anvil’s beard. Shark’s silver hair falls in a straight curtain. Carry its soft hem through the standing guard, crouch, knife check and recovery drawings. Fillet stays low with small blade movements while her torn apron stirs.

Personality gestures belong to occasional idle breaks. After three complete standing loops, each fighter has a 40% chance to play their gesture. A missed roll gets another chance two loops later. Anvil raises his free hand and stretches each finger while his knees stay planted. Hammer lifts his hammer, Smoke turns her palm, Tapper raises his staff, Shark checks his knife, and Fillet straightens to inspect both blades before lowering into guard. Player input interrupts the gesture. Review both facings at match zoom and check the full return to guard.

Holding crouch uses a separate wind loop with the loose material registered to the lowered pose. Tapper’s Dempsey Roll uses its eight approved stance drawings on the original 28-tick loop. Give each guard gesture a readable accent and time to settle. Play the loop at match size through the wrap. Check the soles against the floor, the head and shoulder scale against the model, and each weapon against its gripping hand.

For Fillet, compare the visible ear to the nose tip at one camera scale. The standing reference spans about 39 pixels in the 3× transition atlas. Use it to register crouch and inspection drawings. Let her head rise as her knees straighten and keep her soles on their original marks. The scale regression also checks the area of her dark hair across the standing, crouching and inspection drawings.

Attack transitions cut between registered drawings on simulation ticks. An attack can borrow a brief guard pickup or catch on the way back. The six standing heavies have dedicated passing drawings, including Shark’s forward heavy. Aerial actions use their airborne posture. Chained attacks go directly to the next move’s pickup. The active window, the final smear and its clean hold use the original attack timing. For a long recovery, place the catch before the settled pose so the character can finish and hold still.

The crouch and attack-transition sheets live in `art/characters/guard-and-recovery`. Rebuild the registered sheets with `python scripts/bake-pose-transitions.py` from the repository root using Godot, NumPy, SciPy and Pillow. Run `godot --headless --path godot --script res://tests/pose_transitions_test.gd` to check playable idle loops, pause, and the active windows.

Shark's crouching Slash lifts the lead boot on frames 19–21, replants on 22–24 and returns the elbow to guard on 28–32. Fillet's standing Heavy Slash turns the hips and shoulder on 10–12, lands on 13, catches her weight on 19–22 and draws the long knife past her hip on 23–26. Each strip has three drawings on one foot registration. The comparison replays the match inputs at full and half speed, then shows each move on whiff, hit, block and a special cancel. [Watch the comparison](../exports/Project-G-Attack-Redraws.mp4).

The [proposed production checklist](attack-smear-requirements.md) collects the roster smear workflow, grab and super requirements, and regression commands for owner approval.

## Roster wind-ups and recoveries

We reviewed all 173 enabled attacks at gameplay size. The Shark 2S and Fillet 5Hs pilot led to 141 additional full-body drawings across 102 more attacks. Each drawing appears at a named point in the native move clock. The largest extension still lands on the original impact frame.

| Fighter | Additional attacks | New drawings | Inputs |
| --- | ---: | ---: | --- |
| Anvil | 17 | 29 | `f.S`, `5Hs`, `2S`, `2Hs`, `6P`, `6Hs`, `63214P`, `j.P`, `j.S`, `j.Hs`, `j.D`, `4P+K`, `6P+K`, `[4]6Hs`, `c.S`, `j.4P+K`, `j.6P+K` |
| Hammer | 13 | 25 | `f.S`, `5Hs`, `2S`, `2Hs`, `6Hs`, `236P`, `236S`, `623Hs`, `j.Hs`, `4P+K`, `6P+K`, `j.4P+K`, `j.6P+K` |
| Smoke | 24 | 26 | `5P`, `5K`, `f.S`, `5Hs`, `2P`, `2K`, `2S`, `2Hs`, `6P`, `6Hs`, `5D`, `623Hs`, `j.P`, `j.K`, `j.S`, `j.Hs`, `j.D`, `2D`, `4P+K`, `6P+K`, `236K`, `c.S`, `6[Hs]`, `5[D]` |
| Tapper | 19 | 27 | `f.S`, `5Hs`, `2S`, `2Hs`, `6P`, `6K`, `6Hs`, `5D`, `j.P`, `j.K`, `j.S`, `j.Hs`, `j.D`, `2D`, `4P+K`, `6P+K`, `st.236D`, `j.4P+K`, `j.6P+K` |
| Shark | 18 | 22 | `f.S`, `2Hs`, `6P`, `6K`, `6S`, `6Hs`, `5D`, `j.P`, `j.K`, `j.S`, `j.Hs`, `j.D`, `2D`, `4P+K`, `6P+K`, `214S`, `j.214P`, `j.214P>P` |
| Fillet | 11 | 12 | `2Hs`, `6Hs`, `5D`, `236K`, `236S>6S`, `236S>2S`, `Arc > wait`, `Arc > 2K`, `Arc > K`, `236D`, `214D` |

Review the last held wind-up beside the first impact drawing. When that wind-up skips the weight transfer, draw the foot, hip and shoulder starting the turn while the striking surface stays loaded. In recovery, trace the weapon or hand from the clean endpoint to guard. Add a drawing where the elbow folds, the supporting foot takes weight, or the shoulder arrests the swing. Smoke and Tapper needed this especially when the native pose switches directly to idle.

Check airborne moves twice, once with room to finish and once when landing interrupts the action. Anvil and Tapper have grounded drawings for the landing of j.D. On Shark’s aerial cast, check the empty palm against the live tether in both facings. Play whiff, hit, block and cancel at match speed, freeze on impact, and compare the original hitboxes and clean endpoint.

The registration file pairs each published drawing with its reference poses, foot or airborne pivot, and exact exposure windows. The art directions link the input reference sheets and preserve their checksums. [Registration](../art/characters/guard-and-recovery/roster/registration.json) · [Art directions](../art/characters/guard-and-recovery/roster/art-direction.json) · [60 fps roster comparison](../exports/Project-G-Roster-Attack-Redraws.mp4)
