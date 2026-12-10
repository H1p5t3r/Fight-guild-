# Fillet and Shark: first signature moves

These are playable starting values. Startup minimums are 2f for grabs, 3f for P normals, and 5f for other attacks; none grants invulnerability. The existing normal/Drive buttons and universal 2D / 4P+K / 6P+K remain available.

| Fighter | Input | Action | Startup / active / recovery | Damage |
| --- | --- | --- | --- | --- |
| Fillet | 236K | Traveling knife spiral; both knives lead the low rotation | 14 / 12 / 20 | 60 |
| Fillet | 236S | Upward knife slash, rekka starter | 12 / 3 / 22 | 35 |
| Fillet | 236S > 6S | Mid stab | 8 / 3 / 20 | 30 |
| Fillet | 236S > 2S or 236S > 6S > 2S | Low knife slice; soft knockdown | 9 / 4 / 26 | 45 |
| Shark | 214S | Ground hook aimed 45° upward | 20 / 8 / 26 | 25 |
| Shark | j.214P | Air hook aimed 45° downward | 18 / 8 / 26 | 25 |
| Shark | P after the matching hook hits | Ground/air short-blade stab | 8 / 5 / 20 | 45 |

Directions are relative to facing. `>` means a new button press during the preceding move; holding S or P never repeats an attack. Fillet can follow up after hit/block contact, or after the active frames finish on whiff, until its authored follow-up window closes (12 frames after the last active frame by default). The full route and the shortcut both end in the same low. Shark's P follow-up requires an unblocked hook hit and the matching ground/air state; block or whiff does not unlock it. The shared gatlings and explicit move-specific routes determine cancels. [Current gatling chart](combo-decay.md)

Use the listed motion inputs for starters. Follow-up directions remain **6S / 2S** for Fillet and **P** for Shark. The simplified-input modifier and shortcuts have been removed. Development’s Controls guide lists the keyboard/controller bindings.

## Hook and movement behavior

Shark's ground **214S upward hook only connects with airborne opponents**, including airborne hitstun. Standing, crouching, guarding, grounded hitstun, prejump and landing opponents are ineligible even if their hurtboxes overlap the spear. A grounded whiff causes no damage, blockstun, pull or tether and does not unlock the on-hit stab. The downward air hook can still hit grounded opponents.

The hooked spear travels from the hand to a **250px forward endpoint**, rising or falling one pixel per horizontal pixel. Eight narrow rectangles follow the spear itself; the tether has no hitbox or hurtbox. This makes the ground version an angled aerial catch and the air version a downward catch, rather than a full rectangular sweep. The visible spear reads its endpoints from the authoritative core, including hitstop and rollback. It extends during eight active ticks and retracts during the first eight recovery ticks. The pose holds for that retraction; this is procedural weapon travel, not additional generated animation frames.

On hit, the victim is reeled toward the attacker over ten unfrozen ticks, ending at pushbox separation plus 5px. Body separation and stage bounds still apply. The target cannot act or tech during the reel. Interrupting the attacker releases the victim; a follow-up hit replaces the reel with its own reaction. The hitstun permits the stab to combo from a normal jump. Timing, range, thickness, pull duration/gap and follow-up conditions are editable.

**Fillet, Shark, Hammer and Smoke run forward. Anvil and Tapper use a step dash.** Start with 66 (two fresh forward presses within ten ticks) or Dash. Hold forward or Dash to maintain a run. Releasing both, crouching or guarding stops the run. Back + Dash produces a backward step; step direction is fixed for the burst. Jumping from a run or step retains horizontal speed. All six fighters can air dash forward and backward and cancel a connected aerial normal into either. [Air-dash frame data](air-dash-pause.md)

Attacks inherit horizontal velocity, multiplied by their **Carry speed %** (100% by default). Character-specific **Attack drag** slows that inherited velocity each unfrozen attack tick. **Active travel** adds the move's own forward speed during active frames; Fillet's spiral starts at 11px/tick. Run/step speed remains available for the button-buffer window (five ticks by default) while directions form a motion command. Starting an attack consumes that retained speed once; it expires after the window and is cleared by hits, guard and blocked movement. Hitstop pauses both movement and this carry window. Pushboxes and stage bounds prevent movement through another body or the wall.

## Editing and art

In **Development**, select a move and expand **Input & advanced rules** for signature pose, follow-up source slots, active travel, inertia and hook settings. **Run, step dash & inertia** edits the selected character's movement profile. Disabled reserved slots are shown explicitly in the editor; the other fighters do not gain these specials. Slot layout is stable at 32 per fighter, with 157 enabled moves across the cast.

**Sprite review → Signature attack** shows each pair with body/strike overlays and mirrored facing. Fillet and Shark each have four windup and four active drawings. The spear is a separate generated layer. Sources remain unchanged; manifests record regions, foot anchors, scales and checksums, and `signature-generation.json` records prompts and cleanup provenance. The sixteen new body poses use three hurtboxes plus at most one arm extension; blades, spear, rope and smears never add hurt area.

Schema 7 introduced the signature configuration and preserves schema 1–6 edits, supplies new fields/slots and movement defaults, and includes these settings in online compatibility fingerprints. Existing Fillet 236S timing/geometry edits are retained during migration; use **Restore default move set** to adopt the complete newly tuned starter. Save/export applies to the whole set. Visuals remain provisional windup/active studies; dedicated run poses and impact/follow-through/recovery drawings remain in the sprite pipeline backlog.

Schema 8 adds [cancel windows, scaled combo damage and landing recovery](combat-tuning.md). The full Fillet rekka now deals 89 damage, its shortcut 70, and either Shark hook-to-stab 52 against the default fighters. Air hook/stab landing recovery is 12f/10f. Earlier saves retain their legacy balance until defaults are restored.

## Carving Arc and Tidebreak

The December 1 Workshop batch adds the following moves. Frames count from the first tick of the motion command and exclude hitstop. Directions are relative to facing.

### Fillet

Enter **Carving Arc** with **214S** from neutral or from a grounded normal that already allows a special cancel on hit or block. Fillet travels forward for 16 frames. The first fresh follow-up press on frames 6–17 selects the branch. Holding the entry button leaves the default low selected.

| Follow-up | First active frame | Base damage | On block |
| --- | ---: | ---: | ---: |
| Wait · Ankle Slice | 28 | 38 | −5 |
| Down + K · Crown Split | 32 | 48 | −12 |
| K · Diving Cut | 24 | 32 | −8 |
| P · Empty Landing | — | 0 | — |

Crown Split strikes overhead on frames 32–34. Fillet’s feet remain above the floor through all three contact frames and hold there during hitstop. She lands on frame 39 and finishes her recovery on the ground. Each possible high or low contact gives the defender the punish window listed above. A throw chord during the flip selects Empty Landing.

While the opponent is bleeding, a blocked normal or command normal adds half its base damage to grey health, rounded down. Blocked specials retain the 20% rate. Faultless Defense prevents either addition. Grey health caps at 160 and always leaves at least one real HP. Vault (236D) and Skim (214D) each deal 80 base damage plus the grey health captured when the grab connects. Fillet’s ordinary throw deals 45.

### Shark

**Tidebreak (236P)** rolls a breaker across five successive hitbox positions along the floor. The thin wake behind the crest is cosmetic. It commits on frame 7. Interrupt Shark earlier to stop the cast. A crest can hit a standing, crouching or airborne defender. One contact or equal-strength projectile clash spends the wave.

| Active frames | 16–21 | 22–27 | 28–33 | 34–39 | 40–45 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Base damage | 40 | 35 | 30 | 25 | 20 |
| Center from Shark at cast time | 55 px | 112 px | 169 px | 226 px | 283 px |

Shark acts again on frame 55. On the first active frame he is −12 on block and +35 on a grounded knockdown. A later block improves his advantage by one frame per tick of travel. The move has 60% starter proration.

References for the airborne branch structure and ground-wave timing are the [Street Fighter 6 Cammy move list](https://www.streetfighter.com/6/character/cammy/movelist) and the supplied [Dustloop Sol Badguy frame data](https://www.dustloop.com/w/GGST/Sol_Badguy/Frame_Data).
