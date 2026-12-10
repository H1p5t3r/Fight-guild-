# Play Project G in Godot

**Windows source checkout.** On GitHub, choose the branch, open **Code → Download ZIP**, and extract the repository. In 64-bit **Godot 4.6.3**, import `godot/project.godot` and press **F5**. The source includes both Windows combat DLLs. Linux requires a local build of the native extension. [Build and export on Linux](#build-and-export-on-linux)

**Packaged game.** Sign in to GitHub, open a successful build for your branch, and scroll to **Artifacts**. Download **ProjectG-Windows** or **ProjectG-Linux**. Older runs bundle both in **ProjectG-native-PC**. Extract the artifact and the platform ZIP inside. Run `ProjectG.exe` or `ProjectG.x86_64` with the PCK and native library beside it. On Linux, use `chmod +x ProjectG.x86_64` if the executable bit was lost. [Main builds](https://github.com/H1p5t3r/Fight-guild-/actions/workflows/combat.yml?query=branch%3Amain) · [Hearth and Alloy builds](https://github.com/H1p5t3r/Fight-guild-/actions/workflows/combat.yml?query=branch%3Afeat%2Fdlc-hearth-and-alloy)

## Windows: “Could not resolve external class member core”

This can happen when Godot cannot load the native `FightCore` class. Close the editor and restore both DLLs from the **same Git revision** as your game. They belong under the folder containing `project.godot`.

- `bin/libfight_core.windows.template_debug.x86_64.dll` serves the editor and F5.
- `bin/libfight_core.windows.template_release.x86_64.dll` serves release exports.

Use the tracked copies in `godot/bin`. The [Windows repair ZIP](../exports/FightGuild-Windows-Core.zip) contains the matching debug and release DLLs. Reopen the project and inspect the first GDExtension error in **Output** if loading still fails. [Tracked Windows libraries](../godot/bin/) · [Package verifier](../scripts/windows-core.py)

## Choose a mode

The opening coin toss lands on your featured fight card. Confirm or Back skips the opening, and reduced motion takes you straight to the menu. Navigate with the mouse, arrow keys and Enter, or a controller’s D-pad and A. Esc or B goes back. Controls opens in its warm Settings skin.

- **Versus → Local versus → Choose your side → Fighter select → Let’s fight:** assign a keyboard/controller to each side, then play a first-to-two Scrum match with a win screen, running match record and Instant Rematch.
- **Versus → Online versus → Fighter select → Connection:** choose only your local fighter, then Host or Join. Both peers connect, prepare their fighters and finish the opening before combat starts.
- **Training → Fighter select → Start training:** choose your fighter and a dummy, then practice with dummy behavior, starting Momentum, input history, hitboxes, pause, frame step and reset controls. **Record / Replay / Frame lab** capture exchanges and inspect both players; [training guide](training-lab.md).
- **Combat Lab → Fighter select → Open combat lab:** practice controls plus the move editor, sprite review, buffer/Momentum tuning, data import/export and rollback workbench.

Choose Anvil, Hammer, Smoke, Tapper, Shark or Fillet. All fighters use motion inputs. The training dummy can stand, guard, crouch guard, run a practice sequence, use Faultless Defense, repeat Hs attacks or attempt reversals after guarding.

**Esc / gamepad Start / Menu** opens the match menu. Offline rounds freeze there; Resume keeps the exact round, Restart scrum restarts the current Scrum while retaining earlier wins, and Change fighters can be canceled without losing the round. Online play continues with neutral input while the menu is open; leaving closes the connection. Applied move edits survive navigation between modes. Save locally to retain them after quitting.

At local fighter select, the two assigned devices move independent cursors. Punch locks a fighter and Kick unlocks that player’s choice. With a mouse, left-click picks for P1 and right-click picks for P2. Each fighter has two colors. Mirror opponents must choose different colors. The music selector defaults to the saved Sound rule. [Fighter select and controls](menu-flow.md)

Matches use **1st Scrum**, **2nd Scrum**, and **Final Down** when tied 1–1. First to two Scrum wins takes the match; draws replay the current Scrum. Win markers sit beside the health bars. Each Scrum resets health, Momentum and the timer.

**Takeout!** appears the instant a hit takes the last point of health. The finishing hit completes its 48-tick slowdown and any wall flight finishes. The defeated fighter stays in their knockdown drawing. Both fighters reach the floor, the landing holds for 12 ticks, and the winner plays a 150-tick victory on the pitch. Remaining health above 500 of 1000 selects A. At or below 500 HP the winner plays B. A decisive timeout uses the same landing and victory. A draw replays the Scrum. Online peers confirm the end of the performance before recording the score. The winner’s name appears over their final pose for 1.15 seconds. The whole screen fades to black over 0.30 seconds, swaps underneath black, and fades in over 0.35 seconds on the next Scrum or the match scorecard.

The twelve takes use individually drawn faces and fixed character scales. The cel start times, foot pivots and prop sounds are in `godot/data/round_victories.json`. To exercise both health branches across the roster, run `bash scripts/godot.sh --headless --script res://tests/round_victory_review.gd -- --test`.

A loading card and two fighter introductions lead into “The stands hunger for legends.” → “Let the guilds give them names.” → the Scrum call → “Break the line!” Press Enter/A or click **Skip intros** to skip the spotlights. The first Scrum uses all four opening beats. Later Scrums use the numbered call and “Break the line!” Held buttons must be released before attacking. Practice resets remain immediate.

[Menu paths and edge cases](menu-flow.md)

Open **Sound** from Home or the pause menu for separate **music and effects**
volume controls. Fighter themes follow Player 1 by default; choose Player 2 or a
specific fighter's song and use **Preview theme** to audition it. Music continues
through Scrums and screen freezes, softens during pauses, and resumes at the same
position after muting or returning to the game. [Songs and playback settings](fighter-music.md).

Open **Controls** from Home or the match menu to remap each player's physical
keys, controller buttons and triggers, choose their controller, adjust stick and
trigger thresholds, or try **Test inputs**. Settings save locally in
`user://controls.json`, independently of move JSON. The table below shows defaults;
side selection can swap the two keyboard layouts. See [control setup](input-controls.md).

| Action | Player 1 keyboard | Player 2 keyboard | Gamepad |
| --- | --- | --- | --- |
| Match menu | Esc | Esc | Start |
| Movement / jump / crouch | WASD | Arrows | D-pad or left stick |
| P | J | Numpad 1 | Bottom face button |
| K | K | Numpad 2 | Left face button |
| S | L | Numpad 3 | Top face button |
| Hs | I | Numpad 5 | Right face button |
| D | O | Numpad 6 | Right shoulder |
| Burst (D plus any attack) | O + J, K, L or I | Numpad 6 + 1, 2, 3 or 5 | Right shoulder + any face button |
| Run / dash macro | Space | Numpad 0 | Left shoulder |
| Faultless Defense (hold away too) | Q | Numpad Enter | Right trigger |

Specials and supers require their motion plus the attack button. Directions are relative to facing. Normals have standing, crouching, command and air variants. Controls can be remapped per player. [Super inputs and roles](supers.md).

Hold back + any two of P/K/S/Hs as an alternative FD chord. Momentum builds through approaching, attacking and defending; FD and supers spend it. Each super costs two segments (66.67%) and triggers the screen-rip freeze. Its three equal HUD sections fill continuously to 100%; the divisions do not alter gain or costs. Choose **Start Momentum: 100%** in Training to try a super immediately. FD prevents chip damage and adds pushback. Empty meter falls back to ordinary guard. Negative Penalty is deferred.

Block animations distinguish negative/even attacks, plus-on-block pressure and guard break. Enable **Guard break on block** for a move to test its exposed stance: backdash inputs during the stun are discarded and blockstun grab protection is absent. See [Momentum and defense](momentum-defense.md).

When every lamp in **BURST!** is lit below your health, press **D + P/K/S/Hs** during hitstun or blockstun to escape. In neutral the same input triggers Gold Burst. A clean Gold hit fills your Momentum. A red X covers both scoreboards during supers, wall stick, wall break and grabs. Release the chord and press it again once the lock ends.

Watch the fighter curl up. The ring hits on frame 8 for every fighter. Block a grounded Burst and you can act **45 frames earlier**. Block an airborne Burst and you can punish the descent and **30 frames after landing**. See the [Burst frame data](momentum-defense.md#burst).

Combos show a large number behind the fighters on the attacker's current side. **COUNTER** means startup/active interruption; **PUNISH** means a hit during recovery; **REVERSAL** means an eligible move started on the first actionable frame after stun. Try **Attack loop** or **Guard → reversal** for practice. [Combo and timing rules](combat-feedback.md) cover the editable +4 hitstun/+3 hitstop counter defaults and five-frame reversal input buffer. Reversal timing does not grant invulnerability.

## Fillet and Shark signatures

Fillet can cancel a grounded normal into **214S Carving Arc** for a low or an airborne overhead. While the opponent is bleeding, blocked normals build grey health for her Vault and Skim cashouts. Shark’s **236P Tidebreak** sends a wave across the floor. His Drive attaches a line on hit, then **2D Reel In** pulls the opponent. [Moves and frame data](signature-moves.md#carving-arc-and-tidebreak) · [Shark’s Drive](../art/characters/shark-kit-v2/README.md)

## Iterate

Enter **Combat Lab** for move editing and sprite review. Training also offers pause, frame step and hitboxes.

- **Pause / +1 frame:** inspect startup, active frames, hitstop and recovery. Generated windup and active images follow simulation timing.
- **Development workbench:** scroll below the editor controls for the rollback latency check and gatling reference.
- **Move editor:** choose a fighter/move, adjust values, then Apply & reset. Startup minimums: **2f for grabs, 3f for P normals, 5f for other attacks**. Hitbox back/front, bottom and height control the attack rectangle. Save locally or export/import JSON. Old schema-1–6 saves retain edits and their previous hitbox ranges; Restore default move set loads the new preliminary kits.
- **Sprite review:** inspect all existing attack, defense and movement poses at the same body scale, with collision and facing toggles. Compare windup, impact and recovery against the [animation standard](attack-animation-standard.md).
- **Hitboxes:** cyan body hurtboxes, green pushboxes and orange active hitboxes show the actual simulation geometry. Weapons never extend hurtboxes. Walking, dashing and advancing moves respect body spacing; jump-overs require vertical clearance. See [collision rules](collision-rules.md) and [preliminary move stats](move-stats.md).

Saves use Godot's `user://` directory: normally `%APPDATA%/Godot/app_userdata/Project G` on Windows and `~/.local/share/godot/app_userdata/Project G` on Linux. The first launch copies existing controls, move edits, motion preferences and combo-trial progress from the old Fight Guild save folder. The cloud launcher uses writable directories under `FIGHT_TOOLS`. Export move JSON before moving between machines.

## Direct online prototype

Both players need the same build and move data. Go to **Versus → Online versus**, choose your local fighter and continue to the connection screen. One player hosts UDP port 7000; the other enters that computer's address and joins. Both use Player 1 controls locally. Allow that UDP port through the host's firewall as needed. `127.0.0.1` works only for two processes on the same computer.

This direct ENet connection uses rollback, two frames of input delay, bounded prediction and confirmed-state checks. No room server is needed. Editing is locked while connected. Scrums within a match advance automatically. On the win screen, choose **Instant Rematch** to invite your opponent. Both players enter the first Scrum of the next match as soon as the other accepts. The record follows this set until you leave. **Main Menu** exits to the title menu and **Online lobby** returns to connection setup. A disconnect during play returns you to setup. A disconnect at the win screen leaves the final score visible. Matchmaking, automatic NAT traversal and reconnect are backlog work; direct Internet hosting may require router configuration.

## Validation and limits

Linux native rendering, menu routes/back paths, keyboard and simulated-controller navigation, first-to-two matches, draw replay, intro/readiness gates, pause/rematch, connection recovery, all 30 basic buttons, editing, sprite loading, rollback and two independent UDP peers are tested. Windows is cross-compiled/exported; Windows gameplay and physical controllers need hardware playtesting. PS5 requires approved console access and a compatible Godot port provider; no PS5 build is included.

Input-buffer parity with Strive and physical Windows/controller testing are open. Input and platform follow-ups are recorded in the controls guide and backlog. [Open work](backlog.md) · [Input controls](input-controls.md)

## Generated arenas

Choose the pitch on fighter select. Keystone Common pairs Masons on the left with Brewers on the right, Coppermarket pairs Butchers with Alchemists, and Tideforge Quay pairs Fishermen with Blacksmiths. A break from midfield takes the fight into the guild district on that side. The host chooses the online pitch. The default wall transition lasts 96 frames at 60 Hz. [Stage art and wall routes](stage-art.md).

Walls fill the entire visible border. Hitstun collisions damage a hidden pool by incoming horizontal speed and stop that speed. The collision after depletion splats; strike the splat to travel. Each side has its own persistent pool, refreshed by a new arena or round. Tune **Wall health** under Development → Combo gravity & walls.

## Build and export on Linux

Install Git, curl, Python 3 with pip, a C++17 compiler and Godot’s Linux runtime libraries. From the repo root, set `FIGHT_TOOLS` to a writable directory outside the checkout. Setup installs Godot 4.6.3, SCons and pinned godot-cpp bindings, builds the Linux debug extension and then runs the checks.

```sh
export FIGHT_TOOLS="$HOME/.local/share/project-g-tools"
bash scripts/setup.sh
bash scripts/godot.sh
```

Use `bash scripts/godot.sh --editor` for the editor and `bash scripts/test-godot.sh` to rerun the checks. After changing core code, rebuild with `bash scripts/build-godot.sh`. After changing default move data or collision authoring, run `python scripts/generate-combat-data.py` before rebuilding.

To package both PC targets, install MinGW-w64 for Windows cross-compilation, then run the following from the same shell. This produces the Windows, Linux and editable project ZIPs under `build/`. For a Linux-only export, build the Linux release library and pass `Linux` to the export script.

```sh
bash scripts/install-godot.sh --templates
bash scripts/build-godot.sh target=template_release
bash scripts/build-godot.sh platform=windows
bash scripts/build-godot.sh platform=windows target=template_release
python scripts/windows-core.py check
python scripts/windows-core.py package --output exports/FightGuild-Windows-Core.zip
python scripts/windows-core.py check --archive exports/FightGuild-Windows-Core.zip
bash scripts/export-godot.sh
```
