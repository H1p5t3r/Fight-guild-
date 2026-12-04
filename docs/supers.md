# Supers — native roster

Every fighter has two grounded supers. Each costs **two Momentum segments**
(6667 of 10000 units, rounded up) when it starts, even on block or whiff. Activation
uses the saved **54-tick screen-rip freeze** and displays the move's name. Supers
do not earn activation or contact meter for their owner.

Watch the [completed twelve-super animation showcase](../exports/FightGuild-All-Supers-Animated-V3-2026-11-26.mp4), recorded in native Godot at 60 FPS with sound. The [production guide](super-animation-v3.md) links each full hit/block/miss review, source records and validation.

These are provisional balance values, captured from the current native build.
Normal combo proration still applies; the video starts each demonstration fresh.
Exsanguinate's demonstration begins with 150 stored grey life.

| Fighter | Super / input | Purpose and limitation |
| --- | --- | --- |
| Anvil | **Sky Foundry — 63214Hs** | Invincible airborne-only command grab, 333 base damage; retains the approved lift/slam. It cannot grab a grounded opponent. |
| Anvil | **Iron Dominion — 63214S** | Advancing shield strike, 280 damage; one upper-body armor hit and +14 on first-active block. Lows and throws bypass the armor. |
| Hammer | **Freemason — 236236S** | 360-damage hammer finisher with strong corner carry. Committed and punishable on block. |
| Hammer | **Grand Design — 214214Hs** | Delayed moving stone wave, 120 base damage. A launch creates a follow-up opportunity; Hammer recovers while the wave remains. Does not refresh Drive. |
| Smoke | **Flashpoint — 236236S** | Invincible close flame backhand, 300 damage and hard knockdown. Short reach and punishable block recovery. |
| Smoke | **The Air Is Mine — 214214Hs** | Stationary gas field with three blockable 50-damage pulses. Hold back/neutral/forward during the cast for near/middle/far placement. Clears if Smoke is hit. |
| Tapper | **Last Orders — 236236S** | Regular-stance invincible uppercut/headbutt, 340 damage. A confirmed hit enters Dempsey stance; unsafe on block. |
| Tapper | **Whiskey Chaser — 214214Hs** | Dempsey-only hook barrage, 260 cinematic damage. Three block pulses, plus pressure and a stance finish; no invulnerability. |
| Shark | **No Safe Harbour — 236236S** | Long horizontal hook, reel and carry, 310 damage. Narrow vertical coverage lets opponents jump over its lane. |
| Shark | **Undertow — 214214Hs** | Invincible close hook sweep, 220 damage. Switches sides and restores spear spacing after confirmation. |
| Fillet | **Bloodletting — 236236S** | Advancing crosscut, 250 damage. Applies/refreshes her owned bleed and ends in hard knockdown. |
| Fillet | **Exsanguinate — 214214Hs** | Close knife finisher, 300 scaled base damage plus up to 150 stored grey life. Consumes that bleed once. |

## Confirmation and control

Ten supers become paired cinematic sequences on an unblocked confirmation. Both
players are locked until the finish; strikes, projectiles, Drive and buffered
cancels cannot interrupt the sequence. Outstanding projectiles clear on capture.
Damage resolves once at the finish, preserving the combo's scaling. The timer and
status clocks pause during the cinematic; KO presentation waits for its finish.
Ordinary throws retain their existing timeout rules.

**The Air Is Mine** and **Grand Design** are the exceptions: they create normal
blockable projectile contacts, and the caster can move or attack after recovering
from the cast. Their purpose requires follow-ups. Neither cast can be canceled.
All other supers also have no outgoing cancels, including on block or whiff.

A clean special hit opens a super cancel through that special’s remaining animation. This includes aerial specials and a projectile from the current cast. A blocked, armored or missed special does not open the cancel. The full super motion takes priority over a single-button follow-up, including when buffered during hitstop. Grounded supers can start in the air through this route. Meter and stance requirements still apply. Eligible normals and command normals keep their authored contact windows.

Cinematic supers and special command grabs break either wall if the defender finishes within 80 pitch pixels of their wall-clamped position, even at full wall health. The check follows the final receiver position after a side switch. Grand Design checks its wave impact. The Air Is Mine checks its final pulse, or natural expiration if its last contact was a hit. An interrupted or clashed field has no finish. Ordinary throws and Tapper’s blockable collar headbutt keep their own wall behavior.
Invulnerability and
armor apply only where explicitly authored; spending meter does not make every
super invulnerable. Two simultaneous cinematic strikes clash symmetrically. An
unblocked cinematic strike wins over a simultaneous ordinary strike before capture.

## Motion-only controls and compatibility

The simple-input modifier, per-move shortcuts, character-select toggles and native
editor fields have been removed. Older move JSON still imports, but its shortcut
fields do nothing. Older control presets release the modifier's key/trigger for
remapping. Reserved input/configuration positions remain in the file format so
Faultless Defense and existing authored fields do not shift.

The two double-quarter-circle motions have a ten-tick longer total recognition
window than the ordinary motion window, with the same per-direction gap limit.
Anvil retains half-circle-back inputs. Online protocol 5 and rules revision 8
reject older gameplay builds; both peers need the same native build and move data.
Old binary snapshots are incompatible with the added cinematic state.

## Art and reproduction

All twelve supers use original generated art: 196 body drawings, 72 separate
effect drawings, twelve dedicated portraits and 45 original synthesized sounds.
Grand Design and The Air Is Mine also have independent six-key projectile loops.
Fixed anatomical scale, held anticipation and a first-active snap follow the
[animation standard](attack-animation-standard.md). Saved combat clocks drive
contact holds and recovery; no procedural body smears or warped inbetweens are
added. Anvil's shield effects retain magma orange.

Each folder under [supers-v2](../art/characters/supers-v2/) records its source
hashes, prompts, references, atlas registration and exposure plan. Original PNG
pixels are preserved. The full presentation pass leaves native move data and
collision tables unchanged. All twelve cut-ins use the existing rip-and-knit
[presentation system](super-freeze-presentation.md).

The authoring batch is `godot/data/workshop/2026-11-25-supers/FightGuild-Supers.json`.
The browser Move Workshop has not been rebuilt or published. The [production guide](super-animation-v3.md) gives per-super art registration and capture commands. The original gameplay build can be reproduced with:

```bash
python scripts/author-supers.py
python scripts/register-super-art.py
python scripts/generate-combat-data.py --native-only
bash scripts/build-godot.sh
bash scripts/test-godot.sh
python scripts/capture-super-showcase.py
```

The core suite covers inputs in both facings/player slots, meter, freeze,
block/whiff, cinematic ownership, simultaneous attacks, outstanding projectiles,
utility recovery, status payouts, scaling and replay. Native tests restore every
captured tick, verify imported data and confirm presentation never mutates combat.
Windows debug/release DLLs are cross-compiled and included with source downloads;
Windows hardware playtesting remains separate.
