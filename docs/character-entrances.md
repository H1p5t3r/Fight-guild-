# Pre-fight entrances

At the start of a versus match, the first player addresses their opponent. The reverse shot belongs to the responding fighter. Both players get a full-body gesture, an over-the-shoulder angle and a speaking close-up. Players can skip the pair with one fresh confirm press. Training, restarts and later scrums go directly to the existing countdown.

| Fighter | Entrance | Foley contact |
| --- | --- | --- |
| Anvil | Turns the shield edge-on and offers his open hand. | Iron turns at 0.23 s. His boot digs in at 2.28 s. |
| Hammer | Plants the maul, chalks his gauntlets and takes the haft again. | Maul plant at 0.22 s. Chalk pat at 1.15 s. |
| Smoke | Glides through a bank of vapour with the split coat following her shoulders. | Vapour arrives at 0.10 s. Cloth releases at 1.02 s. |
| Tapper | Sets his tankard on the crate, leaves it standing, then returns it to his belt. | Rim and wood meet at 1.17 s. The belt catches at 2.32 s. |
| Shark | Stops the rolling ball under his forward boot and sends it behind his heel. | Sole contact at 1.06 s. The roll resumes at 1.85 s. |
| Fillet | Taps the spines of her knives together and opens into her low guard. | One steel note at 1.11 s. |

## Recording

The dialogue file contains two exchanges for each of the 36 ordered matchups. Reversing the players changes who leads and what they say. Local returns to the same matchup alternate takes during the session. An online host sends its choice to both players with the match-start message.

The recording spreadsheet groups the lines by actor and includes the other half of each exchange. Run `python scripts/export-entrance-lines.py` after editing `godot/data/entrance_dialogue.json`.

Place a mono Ogg Vorbis take in `godot/assets/entrances/voices/` with its exact recording filename. For example, `tapper-hammer-a-p2.ogg` is Hammer's reply to Tapper's opening in take A. Trim the lead to the first breath and leave the natural ending. The first speaker has a 1.19-second lead-in and the reply has a 0.48-second lead-in. The shot extends when a recorded delivery needs more time. With an empty slot, subtitles, facial animation and the gesture's material sounds carry the exchange.

The review reel's optional guide voices and the separate A/B auditions are synthetic casting references made with Kokoro-82M v1.0. The guide voices mix the published voice styles. Each alternate reads the same line so the deliveries can be compared. [Kokoro model and licensing](https://github.com/thewh1teagle/kokoro-onnx#license)

## Art and playback

To reproduce the audio auditions, use Python with ONNX Runtime, NumPy, SciPy and `kokoro-onnx==0.6.1`. Run `python scripts/render-entrance-auditions.py --model MODEL.onnx --voices VOICES.bin --output takes`. The casting sheet records the release, checksums and voice mix for each A/B read. [Audition casting sheet](../art/character-intros/voice-auditions.json)

The native character atlases hold twelve registered whole-body drawings per fighter. The six close-up drawings are aligned on the near eye. The far shoulder belongs to the selected rival, including in mirror matches. The full-resolution RGBA originals are in `art/character-intros/entrance-sheets/`. Rebuild the registered atlases and selected Foley with `python scripts/bake-character-entrances.py --sheets --foley`.

The review runs the same presenter and exposure clock as a match. Use Godot's Movie Maker with `--fixed-fps 60 --write-movie entrances.avi --script res://tests/character_entrance_review.gd -- --test` to record the six pairings. Every fighter appears once on each player side.
