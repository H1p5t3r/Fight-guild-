# Project G backlog

## PC build and verification

- **Restore a verified PC download.** The Windows repair ZIP has been repackaged and verified against source. Check that the native Linux and Windows game packages launch from a clean directory. [Main build](https://github.com/H1p5t3r/Fight-guild-/actions/runs/47339131551) · [DLC build](https://github.com/H1p5t3r/Fight-guild-/actions/runs/47518461120) · [Windows package verifier](../scripts/windows-core.py)
- **Test the player setup on hardware.** On Windows, assign two physical pads, pick fighters and colors simultaneously, disconnect and reconnect one pad, and finish a rematch. For online play, take two matching builds through host, join, a complete set and mutual rematch across separate networks. [Controller coverage](input-controls.md#verification-and-boundaries) · [Online setup](play-native.md#direct-online-prototype)

## Hearth and Alloy DLC

- **Integrate the pair with the shared roster and rollback.** The DLC branch currently has a dedicated Godot bout against CPU Anvil, Fillet or Smoke, or another Hearth locally or online. Both modes use 1,000 HP. Mixed bouts use the shared kit’s exact damage and chip values for Fillet and Smoke. DLC tests now replay a delayed input with two independent Alloys and verify matching hashes across two connected peers through a set and rematch. Human-controlled mixed roster matchups and integration with the shared fighter picker are open. [DLC handoff](hearth-and-alloy-handoff.md) · [Shared combat architecture](combat-architecture.md)

## Balance and practice

- **Playtest pressure and the defender’s answer.** Start from the recorded Fillet/Shark routes and Hammer’s Break Step. Record where a defender can guard, escape or punish at midscreen and at the wall. For Hearth, compare the Daggers → Broadsword return combo with a blocked call that exposes Alloy. [Spacing audit](combat-spacing-audit.md) · [Hammer’s kit](hammer-kit.md) · [Hearth’s return combo](hearth-and-alloy.md#daggers-into-broadsword)
- **Expand repeatable training setups.** The frame lab already records both players or P2 alone for the session. Multiple recording slots and additional defensive dummy choices are outstanding items from the practice roadmap. [Training lab](training-lab.md) · [Presentation and practice milestones](presentation-roadmap.md)

The earlier checklists retain the original art briefs, completed milestones and deferred ideas. [Development history](backlog-history.md)
