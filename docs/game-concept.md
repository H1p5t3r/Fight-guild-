# Game concept

## Agreed direction

- A 1v1 fighting game using Guild Ball characters, with Guilty Gear Strive as the closest reference.
- No ball, goals, or sports mechanics.
- Captains and their individual identities drive the roster. Squadies may be considered if they fill a needed fighting-game archetype.
- Initial roster: Anvil, Smoke, Tapper, Shark, Fillet, and Hammer.
- Remake all six reference guides in the new game's visual style.
- Retain each character's original miniature weapons, using external reference research where the supplied concept sheets differ.

## Initial character proposals

These are working translations discussed during planning, not finalized movesets.

| Fighter | Proposed role | Distinction |
| --- | --- | --- |
| Anvil | Defensive powerhouse | Holds ground and punishes commitments; his original shield supports this identity. |
| Smoke | Setplay / okizeme specialist | Uses knockdown time to establish cloud setups, then exploits them through teleport positioning and timed threats. |
| Tapper | Stance-based brawling grappler | Uses a Strive Leo normal-kit baseline and collar-grab/headbutt entries into a Dempsey-style stance with no blocking and looping high/low/throw pressure. |
| Shark | Mobile hit-and-run fighter | Creates openings through movement and evasive positioning. |
| Fillet | Bleed-driven rushdown | Opens a wound and sustains aggressive offense. |
| Hammer | Advancing bruiser | Takes ground and converts clean hits into forceful knockdowns. |

Anvil holds ground while Hammer takes it. Shark creates openings through movement; Fillet sustains pressure through bleed. These are intended distinctions to test, not established balance facts.

## Smoke's specific design requirement

The user explicitly refined Smoke from general setup/space control into an **okizeme specialist**. Her clouds and teleports should depend on setting up during knockdown offense.

Proposed loop: earn a knockdown → place clouds → threaten a wake-up mixup through teleport positioning → convert into another setup.

Smoke’s implemented cloud placement, teleports, burst timing and defensive counterplay are documented in her [kit guide](smoke-design.md).

## Playable implementation

Project G uses Godot on PC with 2D sprites and a deterministic C++ combat simulation. Versus plays first to two Scrum wins. The five attack buttons are P, K, S, Hs and D. Specials and supers use motion inputs. The game also has a dash macro and remappable controls. Local Training provides practice tools, while Combat Lab exposes the move editor and JSON import/export. [Play guide](play-native.md) · [Combat rules](combat-rules.md) · [Architecture](combat-architecture.md)

Tapper’s stance and Smoke’s knockdown setups have dedicated kit guides. The original Leo study records the reference used for Tapper’s normals. [Tapper](tapper-design.md) · [Smoke](smoke-design.md) · [Leo reference](research/leo-tapper-2026-11-18.md)

## Still open

Matchup balance, physical controller testing on Windows and wider direct-online playtests remain open. PS5 is a target that requires console access and a suitable Godot port. [Current backlog](backlog.md)
