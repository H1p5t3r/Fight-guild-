# Pre-fight entrances

Both players enter the same view of the pitch. Player one opens the scene and gets the first line. The timing within that entrance follows the fighter’s storyboard. They hold their own listening idle throughout player two’s arrival. Player two completes their gesture and answers. Player one gets the last line. Both finish their animations on a shared cue and settle into their actual frame-zero gameplay guards.

The three lines appear as captions. Footsteps and props carry the entrance audio. After the finishes, the selected match theme starts with the first on-screen stadium call. The game opens controls on “Break the line!” A fresh press of **Skip intros** moves directly to the countdown. Training and Development have their short start. Subsequent Scrums retain their score and countdown. Online peers agree on the take and wait for one another before the countdown and before release.

[Compare Smoke and Fillet’s talking faces at match speed](../exports/Project-G-Talking-Faces.mp4) · [Watch the native 60 fps entrances, opening with Smoke–Fillet in both orders](../exports/Project-G-Fighter-Entrances.mp4) · [Compare Fillet’s two throws, synchronized at release](../exports/Project-G-Steel-Throw-Comparison.mp4)

| Fighter | Entrance and listening pose | Shared finish |
| --- | --- | --- |
| Anvil | Turns his shield edge-on and leaves an open palm towards his opponent. | Draws the hand back and braces behind the shield. |
| Hammer | Plants his maul, dusts his gauntlets and listens over the upright haft. | Regrips the maul and drops into guard. |
| Smoke | Walks out of a dark bank of smoke. As player one, her line starts on the walk and ends as her boots settle. As player two, she plants before replying. The bank rolls behind her through the conversation. | Sweeps her rear hand toward the bank, sends it back toward the wing, and rises above her ground shadow with pale wisps around her. |
| Tapper | Sets his tankard on a crate and waits with the empty hand extended. | Reclaims his tankard and brings the staff around. |
| Shark | Stops a rolling ball under his forward boot and balances on the planted leg. | Rolls the ball back and squares up with his polearm. |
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

The presenter runs at 60 Hz. Smoke and Fillet use whole inked drawings exposed for specific numbers of ticks. Contact, passing and recovery have their own drawings. The feet pause at heel strike, while the body travels through each stride in stage space. Dialogue can lengthen a planted listening beat. The listening head supplies the eye, hairline and jaw for every speech exposure. Each spoken accent uses mouth ink registered to that head at the original drawing resolution. Wind moves the loose hair and costume during listening holds. Fillet plants her rear boot as she lowers into guard. Smoke’s floating drawings register on her eye so lifting a toe does not jolt her head. Each fighter begins playing the gameplay guard on her own landing drawing and carries that phase through the countdown to frame zero.

Smoke opens her line 12 ticks into her first step. She takes weight on both feet while speaking and makes a final step onto her mark as her opening line ends. As the answering fighter, she completes her walk and plant before the reply. Her dismissing hand sets the bank moving back on finish tick 18. She rises on tick 38, then relaxes her raised leg into the native floating stance. Her pale entrance wisps fade into the gameplay vapor on the last stadium call.

Fillet takes a shorter approach when she opens and a full stride when she answers. Two honing strokes precede the throw. Measured from the start of her honing action, she releases the steel on tick 54 and it sticks on tick 64. Its grip follows the drawing in her hand. In the air it turns end over end about its balance point, hits beside the rival’s front boot and settles around its fixed tip within four more ticks. Her lower legs stay planted throughout the honing and throw. Both finishing gestures start together after the third line.

The editable artwork, including the walk breakdowns, wrist flick and guard recoveries, lives in `art/character-intros/entrance-sheets/`. Run `python scripts/bake-pitch-entrances.py --fighters smoke fillet` to rebuild these two performances from the archived drawings. `--board-sources DIRECTORY` registers replacement sheets using their archived basenames, such as `fillet-cast-board.png`. Run `python tests/entrance_ink_test.py` to check the shipped mouth drawings, alpha silhouettes, Fillet’s planted heel and the final neutral exposures. The two performances use Pillow, NumPy, SciPy and FFmpeg for the Foley. Rebuilding the other four from source also uses OpenCV.

```sh
python scripts/bake-pitch-entrances.py
bash scripts/godot.sh --headless --editor --import
bash scripts/godot.sh --write-movie entrances.avi --fixed-fps 60 --script res://tests/character_entrance_review.gd -- --test > entrances.log
python scripts/cut-entrance-review.py entrances.avi entrances.log exports/Project-G-Fighter-Entrances.mp4
```

The recorder enters the normal local match selector and records the live effects and match music with the dialogue and countdown visible on screen. The cut removes menu and loading intervals between matches. The first two chapters show Smoke and Fillet exchanging roles, followed by Anvil–Hammer and Shark–Tapper. Add `--storyboards` after `--test` for the two revised entrances only. Use `--pair 4,3` after `--test` to record only Shark versus Tapper.
