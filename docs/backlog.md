# Project G backlog

## PC build and verification

- **Restore a verified PC download.** At the December 10 review, the Windows DLLs tracked in `godot/bin` passed the source check, but the debug and release DLLs in the repair ZIP both differed from them. The native packaging and portable-core jobs also failed on the last gameplay commits on both branches. Rebuild the repair ZIP, diagnose each failing job and launch the resulting Windows and Linux packages from a clean directory. [Main build](https://github.com/H1p5t3r/Fight-guild-/actions/runs/47339131551) · [DLC build](https://github.com/H1p5t3r/Fight-guild-/actions/runs/47518461120) · [Windows package verifier](../scripts/windows-core.py)
- **Test the player setup on hardware.** On Windows, assign two physical pads, pick fighters and colors simultaneously, disconnect and reconnect one pad, and finish a rematch. For online play, take two matching builds through host, join, a complete set and mutual rematch across separate networks. [Controller coverage](input-controls.md#verification-and-boundaries) · [Online setup](play-native.md#direct-online-prototype)

## Hearth and Alloy DLC

- **Integrate the pair with the shared roster and rollback.** The DLC branch currently has a dedicated Godot bout against Anvil or another Hearth. Each DLC captain has 100 HP. The six-fighter game uses 1,000 HP, so damage needs an explicit conversion when the pair joins the shared core. An integration test should save and replay an in-flight weapon call, a punish and a rack delivery with two independent Alloys. [DLC handoff](https://github.com/H1p5t3r/Fight-guild-/blob/feat/dlc-hearth-and-alloy/docs/hearth-and-alloy-handoff.md) · [Shared combat architecture](combat-architecture.md)
- **Put the existing DLC checks in the regular test run.** The DLC Godot runner lists the weapon-rack test. The separate bout, ground, personal moves, fieldwork, Instruction, air, defense and cutaway suites have their own entry points. Run these in branch CI so a change to a throw, super or weapon return gets tested alongside inventory. [DLC runner](https://github.com/H1p5t3r/Fight-guild-/blob/feat/dlc-hearth-and-alloy/tests/run_godot_tests.py) · [DLC test directory](https://github.com/H1p5t3r/Fight-guild-/tree/feat/dlc-hearth-and-alloy/godot/tests)

## Balance and practice

- **Playtest pressure and the defender’s answer.** Start from the recorded Fillet/Shark routes and Hammer’s Break Step. Record where a defender can guard, escape or punish at midscreen and at the wall. For Hearth, compare the Daggers → Broadsword return combo with a blocked call that exposes Alloy. [Spacing audit](combat-spacing-audit.md) · [Hammer’s kit](hammer-kit.md) · [Hearth’s return combo](https://github.com/H1p5t3r/Fight-guild-/blob/feat/dlc-hearth-and-alloy/docs/hearth-and-alloy.md#daggers-into-broadsword)
- **Expand repeatable training setups.** The frame lab already records both players or P2 alone for the session. Multiple recording slots and additional defensive dummy choices are outstanding items from the practice roadmap. [Training lab](training-lab.md) · [Presentation and practice milestones](presentation-roadmap.md)

The earlier checklists retain the original art briefs, completed milestones and deferred ideas. [Development history](backlog-history.md)
