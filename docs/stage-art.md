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

The nine playable views use 16 original generated images. Each pitch has one distant skyline, one playing surface and three architecture plates for its center and guild ends. A six-guild material atlas supplies the two facing walls at each venue, using one 512 × 512 tile per guild. The eight-region debris atlas supplies the fragments.

The runtime plates are 1536 × 1024 WebP images in `godot/assets/stages/pitches/`. Their horizon, architecture curb and floor edge share registration. The fighters’ ground plane sits at source y=810. The architecture and sky scroll at 54% and 16% of the floor’s travel, with pan bounded at the artwork’s edges. The stands sit across the far touchline so their rooflines remain visible at combat zoom. The separate chalk plate follows the floor projection exactly and is visible only on the three center fields. Its editable drawing is [pitch-lines.svg](../art/stages/pitch-lines.svg). The fighter selector thumbnails are composites of the same artwork.

The stage and wall art from the earlier Charter Grounds build is archived in the parent asset directory. Its original generation manifests remain in `art/stages/generation/`.

## Wall travel and verification

The default break lasts 96 simulation ticks at 60 Hz. The core captures both fighters’ positions, break direction and source area. The defender travels through the wall. The cut to the destination occurs with one third of the sequence remaining. Reduced motion uses the same destination and landing with a stationary transition. Workshop configurations retain their authored break durations.

`tests/recovery_test.cpp` exercises all 18 directed breaks at five durations, including replay from both sides of the cut. `godot/tests/stage_test.gd` drives six center-to-district routes with actual inputs and checks parallax, contact boundaries, rollback and landing continuity. The two-process network test gives the host and guest different pitch selections and checks their agreement.

To capture all six breaks with the paired guild captains in the native game, run the following with a display available. The preview lowers the wall pool for a shorter setup.

```sh
bash scripts/godot.sh --resolution 1280x720 --write-movie /absolute/path/pitches.avi --fixed-fps 60 \
  --script tests/stage_preview.gd -- --test --captures /existing/capture/folder
```

Append `--quick` for selected stills or `--reduced` for the reduced-motion presentation.
