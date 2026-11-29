# Smoke — approved A standing / H crouching idles

Smoke uses **A / Open Current** while standing and **H / Uncoiled Vapor** while
crouching. Both retain the approved olive hood, dark hair, ivory tails and
alchemist equipment. In the playable standing guard, her boots skim the floor at the bottom of the loop. Smoke stays grounded for movement, throws and blocking throughout the visual rise.

The underlying collision and editor clips each have four generated body keys, held for 20 action frames each. The playable guard uses the standing cycle described below. Eight
separate gray/olive vapor keys crossfade behind her over the same 80-frame loop.
The vapor uses her saved `idleTime`, so hitstop freezes it and scrubbing or
rollback restores it. It stays with her foreground group, hides during attack,
hit/block and travel poses, and never receives collision boxes. During G3/R4
movement it is replaced by a directional wake; see [movement loops](smoke-movement.md).

The two body clips append pose phases 11 and 12. Their anatomical hurtboxes
use legs, torso/arms, head and one extended-arm region: four boxes maximum.
Hair, hood, coat tails, vials and smoke are excluded. Each source clip has a fixed
standing-equivalent scale, so H remains a low crouch instead of being enlarged.
Attack art, attack tuning, user drafts and push dimensions are preserved.

In the browser editor choose **Smoke → Movement & defense → Preview action →
Idle stance / Crouching idle**. Play or scrub the same preview used for attacks.
In Godot, **Development → Sprite & collision review → Ready / Crouch** supports
looping, frame selection, mirroring and the matching body boxes.

Approved comparison sheets live in `art/characters/smoke-idle-v1/`. Production
PNGs and exact prompts are in `godot/assets/fighters/smoke-idle-v1/`. Original
image-generated pixels are unchanged; registration and collision are metadata.
Run `python scripts/register-smoke-idle-art.py` then
`python scripts/generate-combat-data.py` to reproduce the registration. The
first vapor generation was rejected for diffuse haze at cell edges; its clean
replacement was produced with the image generator, not pixel manipulation.


## Playable standing guard and palm turn

The standing breeze loop lasts 93 action ticks. Smoke rises 5.5 world pixels to its crest and settles to her neutral height at the loop boundary. The registered drawing moves as a whole while the hair and coat tails follow the breeze. The saved quiet-idle clock sets the height, so pause and rollback reproduce the same exposure. Crouch uses its own grounded loop.

The occasional 46-tick break turns the far palm up and opens it again. All six exposures use one head, torso, near arm and pair of boots. Only the far sleeve, wrist and hand change. Register the palm to the corset edge using `smoke_palms` in `scripts/standing_guard.py`. Review the lowered glove and waist on the four passing drawings in both facings.
