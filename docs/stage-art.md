# Guild pitches

Choose a **Pitch** at fighter select. The fighters meet on the marked center of that venue. Each guild owns one side of the shared ground and the playable district beyond its wall.

| Venue | Left wall and destination | Center surface | Right wall and destination |
| --- | --- | --- | --- |
| Keystone Common | Masons · Stonecutters’ Yard | Grass | Brewers · Coopers’ Yard |
| Coppermarket | Butchers · The Cutting Hall | Red clay | Alchemists · The Glasshouse |
| Tideforge Quay | Fishermen · Netmakers’ Landing | Dock planks | Blacksmiths · The Hammer Forge |

Stone arches face copper brewing vats at Keystone. Oxblood awnings face a green glass conservatory at Coppermarket. Net lofts and rigging face the lit furnace at Tideforge. The halfway line, center circle and touchlines mark the shared playing surface. The guild districts have their own architecture, wall materials and break fragments.

An inward break from either district brings both fighters back to midfield. A further outward break keeps play in that guild’s district. Each new Scrum, instant rematch and Training reset starts in the center of the selected venue. In online matches the host selects the pitch for both players.

## Art and camera

Review the three midfields and six guild districts at full width, or watch both walls break in each venue. [Art overview](../exports/screenshots/stages/Project-G-Guild-Pitches.jpg) · [60 fps gameplay footage](../exports/Project-G-Guild-Pitches.mp4)

The nine playable views use 16 original scenery images. Each pitch has one distant skyline, one playing surface and three architecture plates for its center and guild ends. A six-guild material atlas supplies one 512 × 512 tile per guild. The large pieces of a broken wall carry the same painted detail as the intact wall. A separate debris atlas supplies the smaller fittings and splinters. Four painted dust drawings share a registered impact point.

The runtime plates are 1536 × 1024 WebP images in `godot/assets/stages/pitches/`. Their horizon, architecture curb and floor edge share registration. The fighters’ ground plane sits at source y=810. The architecture and sky scroll at 54% and 16% of the fighting line’s travel, with pan bounded at the artwork’s edges. The pitch surface meets the actual camera pan of the stands at the far curb. At the fighting line, a planted boot follows the same ground point. The near apron pans faster. Terrain and chalk share those three anchors through wall breaks as well. The stands sit across the far touchline so their rooflines remain visible at combat zoom. The separate chalk plate follows the floor projection exactly and is visible only on the three center fields. Its editable drawing is [pitch-lines.svg](../art/stages/pitch-lines.svg). The fighter selector thumbnails are composites of the same artwork.

The stage and wall art from the earlier Charter Grounds build is archived in the parent asset directory. Its original generation manifests remain in `art/stages/generation/`.

## Wall travel and verification

A standard break lasts 96 ticks at 60 Hz. On tick 11 the defender lifts out of the fracture. Each captain has five airborne drawings with individual timing and a sixth drawing for first contact. The defender hits the floor on tick 48, slides on their back for 35 ticks across 30% of the viewport, then gets up. The attacker stays behind in the departure area and starts running in from beyond the edge of the destination view on tick 55. Both regain control together. Tick numbers here count from zero at the break trigger.

The core commits the destination at two thirds of the break. The fighters finish 160 world units apart, facing each other. Their midpoint is x=250 after a left break and x=750 after a right break on the 1,000-unit field. Reduced Motion uses a steady cut before touchdown and a 22%-width skid with the same knockdown, run-in and release timing. Workshop break durations scale these beats proportionally. The visible crossing between areas takes its cue from the Strive wall-break sequence. [PlayStation’s illustrated sequence](https://blog.ja.playstation.com/2021/06/11/20210611-ggst/)

`tests/recovery_test.cpp` exercises all 18 directed breaks at five durations, including replay from both sides of the cut. `godot/tests/stage_test.gd` drives six center-to-district routes with actual inputs and checks parallax, contact boundaries, rollback and landing continuity. The two-process network test gives the host and guest different pitch selections and checks their agreement.

To capture all six breaks with the paired guild captains in the native game, run the following with a display available. The preview lowers the wall pool for a shorter setup.

```sh
bash scripts/godot.sh --resolution 1280x720 --write-movie /absolute/path/pitches.avi --fixed-fps 60 \
  --script tests/stage_preview.gd -- --test --captures /existing/capture/folder
```

Append `--quick` for selected stills or `--reduced` for the reduced-motion presentation. Use `--quick --verify-visibility --all-routes` to render and check the playing field on every break tick, including inward and outward breaks from the six districts.
