# Hearth’s grounded sprites

These transparent ImageGen masters use the [forge-orange design sheet](../design-reference.png) for the model and the [empty Stacked Hands guard](../idle/stacked-empty.webp) for the body and the rack. The walk master also guided the retreat. The Kick sheet guided the Slash and Heavy sheets. The separate two-row load master turns the blade behind her before each cut.

| Master | Drawings |
| --- | --- |
| neutral.png | Supported rest, inhale, exhale, look down, flex the upper hand, regrip |
| walk.png, retreat.png | Six distance-driven keys per direction |
| kick.png | Standing pommel load, contact, brake; then low pommel load, contact, brake |
| slash.png, heavy.png | Cut, follow-through and recovery keys |
| slash-loads.png | Rearward waist load and raised overhead load |

Run `python scripts/bake-hearth-ground.py` from the repository root. It uses the roster’s alpha matte pass, registers the grounded sole and upper rack eyelet and writes lossless WebP atlases and world-space collision data. The heavy shaft is extended along its painted slope to preserve its longer reach. Each inked contact reuses the clean cel and pivot. The cap or steel head owns the strike rectangle. The body has separate leg, torso/arm and head regions. Runtime composition attaches the five existing weapon-slot sprites to the moving pack.

[Move design and controls](../../../../docs/hearth-and-alloy.md#playable-grounded-toolkit) · [Animation standard](../../../../docs/attack-animation-standard.md) · [Material smears](../../../../docs/attack-smear-requirements.md) · [Collision rules](../../../../docs/collision-rules.md)
