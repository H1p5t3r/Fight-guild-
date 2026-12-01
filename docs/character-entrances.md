# Pre-fight entrances

Both players enter the same view of the pitch. Player one opens the scene and gets the first line. The timing within that entrance follows the fighter’s storyboard. They hold their own listening idle throughout player two’s entrance. Anvil starts crouched on his mark even when he answers. His boot adjustment waits for his cue. Player two completes their gesture and answers. Player one gets the last line. Both finish their animations on a shared cue and settle into their actual frame-zero gameplay guards.

The three lines appear as captions. Footsteps and props carry the entrance audio. After the finishes, the selected match theme starts with the first on-screen stadium call. The game opens controls on “Break the line!” A fresh press of **Skip intros** moves directly to the countdown. Training and Development have their short start. Subsequent Scrums retain their score and countdown. Online peers agree on the take and wait for one another before the countdown and before release.

[Watch Shark and Anvil in both player orders](../exports/Project-G-Shark-Anvil-Entrances.mp4) · [Watch Tapper and Hammer in both player orders](../exports/Project-G-Tapper-Hammer-Entrances.mp4) · [Compare Smoke and Fillet’s talking faces at match speed](../exports/Project-G-Talking-Faces.mp4) · [Watch the full six-match entrance reel at 60 fps](../exports/Project-G-Fighter-Entrances.mp4) · [Compare Fillet’s two throws, synchronized at release](../exports/Project-G-Steel-Throw-Comparison.mp4)

| Fighter | Entrance and listening pose | Shared finish |
| --- | --- | --- |
| Anvil | Starts crouched beside his lodged shield, tugs his boot strap, stands with a grin and opens his hands for the exchange. | Braces, closes his forward hand on the grip, pulls the shield free and turns it into his playable guard as turf falls away. |
| Hammer | Drags the maul by its pommel, swings the head forward and parks it on the pitch. He chalks both hands, delivers his line and flicks the pouch behind him. | Steps up to the planted maul, sets both hands on the haft, loads his legs and rolls the head off its base into his low playable guard. |
| Smoke | Walks out of a dark bank of smoke. As player one, her line starts on the walk and ends as her boots settle. As player two, she plants before replying. The bank rolls behind her through the conversation. | Sweeps her rear hand toward the bank, sends it back toward the wing, and rises above her ground shadow with pale wisps around her. |
| Tapper | Walks in drinking, holds up one finger, wipes his mouth with his forearm and throws the stein behind him in the same sweep. He speaks and listens with the throwing arm extended. | Unslings the hooked staff, turns his shoulders through a full spin and catches it in his ordinary rising-diagonal gameplay guard. |
| Shark | Walks in dribbling, flicks the ball up and keeps it bouncing on his knee while speaking and listening. | Takes a final setup touch, kicks the ball low past the opposing boots and plants in his playable guard with the gaff across his shoulders. |
| Fillet | Hones a knife against a separate straight steel, tosses the steel end over end and sheaths the knife. The steel sticks beside her rival’s mark. She speaks with both hands at her belt. | Draws both knives, flourishes them in opposing arcs and sinks into her low stalker guard. The steel stays in the floor. |

Fillet enters carrying the knife and steel and begins honing on her mark. When she opens, she is visible taking her first step from the wing. When she answers, her entire entrance waits for the opener to finish speaking. Her steel lands short of the rival’s front boot in either order, even if that rival has yet to arrive. It stays in place through the countdown and fades into the floor during the opening moments of play. Skipping before the throw lands leaves the floor clear.

## Dialogue and recordings

There are two three-line exchanges for each of the 36 ordered matchups, including mirrors. Reversing a matchup changes who opens. Returning to a local pairing alternates takes within the session. The recording sheet groups all 216 fighter lines by actor, gives the lines immediately before and after each cue, and includes the six announcer calls. Its suggested MP4 filenames identify each cue. Rebuild it with `python scripts/export-entrance-lines.py`. [Recording script](../exports/Project-G-Entrance-Recording-Script.csv)

The current build presents fighter dialogue and stadium calls as text. The caption duration and acting accents live in `godot/data/entrance_caption_timing.json`. New MP4 recordings can supply the audio for either role. During integration, match each take to its cue ID and extract the audio as a mono Ogg Vorbis file in `godot/assets/entrances/voices/`. For example, Hammer’s reply in the first Tapper–Hammer exchange uses `tapper-hammer-a-p2.ogg`. The release call uses `announcer-release.ogg`.

```sh
mkdir -p godot/assets/entrances/voices
ffmpeg -i "Hammer reply.mp4" -map 0:a:0 -vn -ac 1 -c:a libvorbis -q:a 5 godot/assets/entrances/voices/tapper-hammer-a-p2.ogg
```

An empty cue leaves its caption and movement on the existing clock. A supplied fighter take sets the duration of its turn. Announcer takes play at the existing countdown beats. Footsteps, props and any supplied dialogue use the effects volume. The selected fighter theme uses the music volume.

## Drawing and capture

The presenter runs at 60 Hz. All six fighters use whole inked drawings exposed for specific numbers of ticks. Contact, passing and recovery have their own drawings. The feet pause at heel strike, while the body travels through each stride in stage space. Dialogue can lengthen a planted listening beat. The listening head supplies the eye, hairline and jaw for every speech exposure. Each spoken accent uses mouth ink registered to that head at the original drawing resolution. Wind moves loose hair or costume on the planted listening poses. Shark keeps playing the ball. Fillet plants her rear boot as she lowers into guard. Smoke’s floating drawings register on her eye so lifting a toe does not jolt her head. All six begin playing the native guard on the landing drawing and carry its phase through the countdown to frame zero.

Smoke opens her line 12 ticks into her first step. She takes weight on both feet while speaking and makes a final step onto her mark as her opening line ends. As the answering fighter, she completes her walk and plant before the reply. Her dismissing hand sets the bank moving back on finish tick 18. She rises on tick 38, then relaxes her raised leg into the native floating stance. Her pale entrance wisps fade into the gameplay vapor on the last stadium call.

Fillet takes a shorter approach when she opens and a full stride when she answers. Two honing strokes precede the throw. Measured from the start of her honing action, she releases the steel on tick 54 and it sticks on tick 64. Its grip follows the drawing in her hand. In the air it turns end over end about its balance point, hits beside the rival’s front boot and settles around its fixed tip within four more ticks. Her lower legs stay planted throughout the honing and throw. Both finishing gestures start together after the third line.

Tapper takes 72 ticks to walk onto his mark. He releases the stein on tick 34 of his arrival action, before his line. The smaller belt vessel stays on his costume. On the shared finish, the staff comes off his back and turns 398 degrees from the wind-up to the diagonal catch. The wrist and the inked shaft share a pivot. The fastest exposures have separate ivory, brown and brass arcs, followed by a clean drawing at the same angle. Reduced motion uses the clean drawings throughout. The catch on finish tick 58 is his native standing guard.

Hammer parks the maul on arrival-action tick 22. His first line in either role cues the toss. On its last word, the pouch separates from the hand using the same painted pixels, launch position and scale. He waits empty-handed beside the grounded maul and stays empty-handed for a return line. The head stays on its mark through his two-hand brace. The weight shifts through his knees and hips as he rolls it off the floor, and his low native guard begins on finish tick 62.

Shark’s four walking touches take 90 ticks. His toe starts lifting the ball on arrival tick 9. The ball stays on the toe through tick 15, then flies to his raised knee. A single keep-up clock spans both speakers and the return line. It fits whole knee contacts into the exchange so a supplied recording can run longer without interrupting the bounce. His knee, knife and cloth have their own drawings, while four mouth shapes share the same head. The last setup touch begins on the shared cue. His boot passes the ball on tick 27, and his native guard begins on tick 59. The ball rolls behind and past the opposing boots in either direction.

Anvil starts crouched with both hands at his forward boot. In the answering role he holds that drawing during the opening line. His 40-tick boot adjustment and planted rise begin on his own entrance cue. The shield is one rigid painted layer behind his forward hand throughout the exchange. On the shared finish his fingers close first. The shield breaks free on tick 28, rises along its slot and turns as he draws his elbow in. The native shield guard begins on tick 57. Reduced motion omits the loose turf.

The editable drawings and props live in `art/character-intros/entrance-sheets/`. Rebuild the new pair with `python scripts/bake-pitch-entrances.py --fighters shark anvil`. The same command accepts `--fighters tapper hammer` or `--fighters smoke fillet`. Pass `--board-sources DIRECTORY` to register replacement sheets such as `shark-keep-board.png`. Run `python tests/entrance_ink_test.py` to check lip and silhouette continuity, Shark’s planted boot and juggling poses, the embedded shield, Fillet’s heel, Tapper’s smear exposures, Hammer’s maul and the guard handoffs. The bake uses Pillow, NumPy and SciPy, with FFmpeg for Foley.

```sh
python scripts/bake-pitch-entrances.py
bash scripts/godot.sh --headless --editor --import
bash scripts/godot.sh --write-movie entrances.avi --fixed-fps 60 --script res://tests/character_entrance_review.gd -- --test > entrances.log
python scripts/cut-entrance-review.py entrances.avi entrances.log exports/Project-G-Fighter-Entrances.mp4
```

The recorder enters the normal local match selector and records the live effects and match music with the dialogue and countdown visible on screen. The cut removes menu and loading intervals between matches. The first two chapters show Shark and Anvil exchanging roles, followed by the two orders of Tapper–Hammer and Smoke–Fillet. Add `--shark-anvil` after `--test` for the new pair, `--captains` after `--test` for the Tapper–Hammer pair or `--storyboards` for Smoke and Fillet. Use `--pair 4,3` after `--test` to record only Shark versus Tapper.
