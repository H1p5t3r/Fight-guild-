# Guild Ball menu style in Project G

The game is named **Project G**. Set the name in plain text for window titles, screen readers, filenames and metadata. In drawn titles, use the shared [wordmark](../godot/assets/ui/project-g-wordmark.svg) or the [standalone emblem](../godot/assets/ui/project-g-mark.svg). The final character is the single-ball character-play symbol, including its interlocking letters and panel seams. The single and double results can be seen on [page 19 of the Guild Ball rulebook](https://docs.guildball.app/GB-S4-Rulebook-4.1.pdf#page=19). The shared vector follows [the single playbook symbol](https://github.com/cleech/GBPlaybook/blob/master/src/assets/playbook-symbol-defs.svg).

The native main menu is a fight programme called **Main Event**. Three original color illustrations pair Fillet with Hammer, Shark with Anvil, and Smoke with Tapper. Each player can choose the featured fighter.

Source: the user-supplied `guildball-menu-reference-pack-2026-11-15.zip`, taken from Guild Ball's `development/menu-polish` at `32f73150944dfa6b1e5b7b82c3d666c02644e3dc`. Every supplied checksum was verified before import. Archive SHA-256: `94ba49536ee82d856a98b4363092de1f27448a109de42bd8c86d5f21c050386b`.

## Shared owners and assets

- `godot/scripts/guild_theme.gd` owns the normal and Settings themes. Normal menus, fighter selection, the online lobby, pause/results, sprite review and the development editor use charcoal / blue / brass. Controls owns a separate cream / warm-grey / burnt-orange theme.
- `godot/Content/UI/Stock` contains the supplied PNG surfaces, Godot style resources and manifest unchanged. Button slices remain 12 logical pixels with 6/3 content padding. Panel margins and asymmetric corners retain the supplied resource measurements. Semantic actions use Essential, Primary, Secondary and Danger variations; focus remains an independent outline.
- `godot/Content/UI/Settings` contains the supplied warm SVG surfaces. They are scoped to Controls; they do not recolor ordinary menus. The reference pack also includes surfaces for future settings controls, while native Controls now supports remapping and device/deadzone settings; see [input controls](input-controls.md).
- `godot/Content/Fonts` contains Barlow Condensed regular/semibold and the supplied Phosphor font. Font licenses are retained there and in the packaged `licenses/` directory. Inner menu headings use semibold and supporting text uses regular. The home commands use Barlow Condensed ExtraBold. The existing large combat-feedback numerals keep their display font.
- Editable stock masters live in `art/ui-stock/svg`. New small checkbox glyphs live in `godot/assets/ui/icons`; they use the stock palette and remain separate from labels and behavior.
- `references/menu-style` retains the handoff, home, Controls and component-state reference captures. Other projects' sample names, data and text were not imported into game behavior.

## Layout and behavior

The 4.37-second opening follows a referee’s coin from the stadium to the featured bout ticket. The printed illustration fills the screen and the live commands appear over it. The crowd, glove, coin and desk sounds follow the Effects setting. Confirm or Back dismisses the opening. A direction dismisses it and moves focus in one press. Reduced motion opens the menu immediately.

The selected command is a gold ticket with a brief description. Versus, Combo Trials, Training and Combat Lab stay in fixed positions. Move right from a command or click the bout name to open the featured-fighter selector. Versus carries the featured painting into the Local and Online choices. The selection persists between launches. Returning from a mode restores its command. The [production notes](../art/ui/main-event/README.md) cover the camera, audio and editable source inputs.

Character select uses the masthead type, navy paper, cream lettering and ticket treatment from Main Event. The chosen pitch fills the background. The same six original full-color portraits appear on either side at their native aspect ratio, with Player 2 mirrored. The central two-column roster uses face crops of those same images. [Native screen](../exports/screenshots/menus/Project-G-Fighter-Select.jpg) · [60 fps walkthrough](../exports/Project-G-Fighter-Select.mp4)

Local players move two independent cursors using the devices from side select. Gold marks P1 and pale blue marks P2. A mirror pick carries both labels on the same tile. Each player can lock or release their own choice. The match button enables when both are ready. Practice keeps its fighter and dummy tabs. Online shows the local fighter and the pitch this player will use if hosting.

`FighterSelect` owns the draft, roster navigation and shared pitch and music controls. `FighterSelectPortrait` reveals a new pick in about 220 ms. Reduced motion cuts straight to the selected portrait. `FighterRosterTile` uses a face anchor for each drawing so the thumbnail stays legible at smaller window sizes.

`GameMenus` uses grouped panels for connection, pause and results. `controls_guide.gd` keeps its headings, scheme tabs and Close action fixed while bindings scroll. Closing it restores focus to the opening control.

`guild_backdrop.gd` supplies a teal and brass background for inner menus. Decorative layers ignore pointer input.

Page navigation uses interruptible eased slides and fades (840 ms in, 540 ms out). Match entry and resume use an 840 ms fade. `MenuMotion.FULL_DURATION_SCALE` applies the shared 3× pace to full-motion fades, slides and reveals, including loading and ceremony artwork. New navigation retargets from the visible state; outgoing pages lose pointer/focus access immediately. **Motion: Reduced** in the home footer persists locally and removes translation and smear accents, shortening fades to at most 90 ms. Ceremony pauses retain their reading time and online synchronization. Animation time never enters combat or rollback snapshots.

The project uses a 1280×720 logical canvas and scales to 1920×1080. The development workbench and gatling reference now sit below the editor's other tools, inside its scroll area, leaving the arena and practice controls usable at 720p.

## Match HUD

`FightHud` carries the same type and palette into gameplay. Character names sit **inside the HP bars**, with outlined cream lettering that remains readable over both filled and depleted sections. Portraits attach to the outside ends, on the left for P1 and the right for P2. The separate nameplate boxes are removed, and the health bars move up into their former space. An open circular timer dial, the Scrum call and two small diamond win marks complete the top HUD. Fillet and Shark use newly generated high-resolution head-and-shoulder cutouts, overlapping the outer ends without thumbnail frames; the other four fighters use tighter crops from their existing atlases. Source hashes and the portrait brief are recorded in `godot/assets/ui/fighter-portraits-generation.json`. Health uses the fighter's guild palette at every value: Blacksmiths brass, Masons slate blue, Alchemists sage, Brewers amber, Fishermen teal, and Butchers rose. Mirror matches share their guild color. Damage clears each outside end toward the center timer, with a darker guild-tinted empty region; remaining health stays next to the timer. A shallow bend at 30% remaining health lowers each inner end by eight logical pixels; rail, fill, highlight and depletion edge follow the same mirrored profile. Player labels, score marks and Momentum use brass for Player 1 and teal for Player 2 regardless of their positions. Versus fills the viewport without the application toolbar or outside margins. Escape/controller Start still opens the match menu, which now also exposes Controls. Training and Development keep their toolbars. Momentum floats over the foreground with a soft bottom fade instead of a hard full-width panel. The three Momentum sections share the shaped framing; Faultless Defense changes the meter to mint green and names the active defense.

The HUD draws above fighter sprites, while outlined combo numerals sit higher in the stage background and grow from a small two-hit count to their maximum size at ten hits. COUNTER, PUNISH, REVERSAL, the intro names, and the opening ceremony use the same headline typography. All displayed values and feedback clocks still come directly from the combat state. Training/Development retain health numbers and move/frame diagnostics; Versus shows guild identity, an optional Simple indicator and score. Positive Bonus replaces the supporting status text while active. The narrower development arena scales the HUD with a minimum size for supporting labels.

`ArenaStage` uses generated sky, architecture and floor images with horizontal parallax. The floor and fighters share one world projection; scenic anchors register architecture against it, and dynamic body shadows ground the feet; see [stage presentation](stage-art.md). The hitbox grid appears only when hitboxes are enabled. Rendering does not change positions, collisions or combat rules.

`tests/hud_preview.gd -- --test --screenshot PATH` captures the native HUD with an unsaved six-hit fixture. Add `--neutral`, `--low-health`, `--fd`, `--training`, or `--development` to review specific states; `--p1 N --p2 N` selects portraits. `--hits N` captures a chosen count from 2 to 20 for size comparisons. Fixture move edits and scores never save to the player configuration.

## Review

On a machine with a rendering display:

```bash
bash scripts/godot.sh --resolution 1280x720 --script tests/ui_smoke.gd -- --test --home --screenshot /absolute/path/home-720.png
bash scripts/godot.sh --resolution 1920x1080 --script tests/ui_smoke.gd -- --test --controls --screenshot /absolute/path/controls-1080.png
bash scripts/godot.sh --resolution 1280x720 --script tests/style_review.gd -- --screenshot /absolute/path/surface-states.png
```

For quicker character-select captures, use `tests/menu_preview.gd -- --test --fighters --p1 0 --p2 4 --screenshot /absolute/path/select.png`. `--online`, `--training` and `--mirror` inspect those variants. Use `--select-tour` for a two-player draft with a mirror pick, both locks and pitch and music changes. Use `--tour` for the full menu route. Godot records either with `--write-movie /absolute/path/tour.avi --fixed-fps 60`.

The surface fixture shows normal, hover, pressed, focus and disabled artwork together. Actual input behavior is exercised by the menu suite: entry/back paths, keyboard/controller navigation, motion-only selection, pause/rematch, input isolation, Controls tabs/fixed footer/focus return, and ENet handshake/cancellation/disconnect recovery. The host-port check also prevents delayed SpinBox text from replacing the selected value.

## Match entrance

`MatchEntry` loads the selected artwork and presents both full-body fighters in one fixed view of the pitch. The first fighter gets the opening line and listens while the second enters. Smoke can deliver her opening line on the walk. Fillet completes her walk, honing stroke and throw before her line. The second replies, the first answers and their finishing gestures start together. The first on-screen countdown call cues the match theme. “Break the line!” opens the live controls. [Entrance art, sound and recording cues](character-entrances.md)

Each line has a timed caption. The two opening phrases last 3 seconds each, the Scrum call lasts 1.8 seconds, and the release call lasts 1.65 seconds. Intermissions hold for 3.5 seconds. Full-motion loading has a 1.95-second minimum for an initial match and a 900 ms minimum between Scrums; slow resource preparation extends it until the artwork is ready.

Offline combat remains at frame zero until release. Online protocol 4 has separate readiness barriers for introductions and the opening, so the core cannot start while either player is still preparing. Skipping an intro does not skip the opening; a held selection confirm must be released before it can skip. Back cancels safely. Practice/development enter through loading without the full ceremony, and practice Reset stays immediate.

The first-to-two score screen advances automatically between Scrums. `MatchScore` records confirmed outcomes; draws replay the same call. Network preparation uses a fresh generation for each Scrum, including draw replays, so delayed inputs/state checks cannot reach the new rollback session. Both peers verify the prior score before advancing.

`tests/entry_preview.gd` captures `--loading`, `--intro`, `--second`, `--opening`, `--call`, `--final` and `--release` with `--screenshot PATH`. `--tour` records one entrance; `--match-tour` uses an unsaved KO fixture to demonstrate a real 1–1 / Final Down match through the normal presentation flow. Both support Godot's `--write-movie PATH.avi --fixed-fps 60`.
