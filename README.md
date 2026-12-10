# Project G

Project G is a 60 fps, 1v1 fighting game set on a Guild Ball pitch. Anvil, Hammer, Smoke, Tapper, Shark and Fillet compete for two Scrum wins. Each pitch sits between two guilds. Break the left or right wall to take the fight into that guild’s district.

[Watch a complete match from boot to win screen](exports/Project-G-Boot-to-Win.mp4) · [Play guide](docs/play-native.md) · [Documentation index](docs/README.md)

![Fighter and color selection in local Versus](exports/screenshots/menus/Project-G-Color-Select.jpg)

## Play or edit

- **Download the game.** Open a successful PC build and download the artifact for your operating system. [Windows and Linux instructions](docs/play-native.md)
- **Windows source checkout.** Download the source for the branch you want. Extract it, import `godot/project.godot` in 64-bit Godot **4.6.3** and press **F5**. The checkout includes both Windows combat DLLs. [Setup and troubleshooting](docs/play-native.md)
- **Local match.** Choose **Versus → Local Versus**, assign the devices and select fighters together. Each player picks a color. In a mirror the two colors must differ. Choose the pitch and music, then **Let’s Fight**. [Controls and side selection](docs/input-controls.md) · [Menus and rematches](docs/menu-flow.md)
- **Practice and tuning.** Choose **Training** for dummy behavior, recording and frame stepping, **Combo Trials** for guided routes, or **Combat Lab** to edit moves and inspect sprites. [Training frame lab](docs/training-lab.md) · [Combo trials](docs/combo-trials.md) · [Move Workshop](docs/move-workshop.md)
- **Online.** Choose **Versus → Online Versus** for a direct host/join match. Both peers need the same build and move data. The default port is UDP 7000. [Connection setup](docs/play-native.md#direct-online-prototype)

## Develop on Linux

From the repository root, use a writable tools directory outside the checkout. Setup installs the pinned dependencies, builds the native extension and runs the project checks.

```sh
export FIGHT_TOOLS="$HOME/.local/share/project-g-tools"
bash scripts/setup.sh
bash scripts/godot.sh
```

Use `bash scripts/godot.sh --editor` to edit the project. The play guide covers native rebuilds, tests and PC packaging. [Build and export](docs/play-native.md#build-and-export-on-linux) · [Current build status](docs/backlog.md)

## Characters and production

This branch adds **Versus → Hearth & Alloy**. Choose CPU Anvil, Fillet or Smoke, a local Hearth mirror, or **Host online** / **Join online** for a rollback mirror. Pick a pitch area and choose **Fight**. The ordinary Versus selector contains the original six fighters. [Hearth and Alloy handoff](docs/hearth-and-alloy-handoff.md)

Use the documentation index for fighter kits, combat rules, animation standards and source references. The media catalogue collects gameplay recordings and art reviews. [Documentation](docs/README.md) · [Downloads and review media](exports/README.md) · [Open work](docs/backlog.md)

Project G is an unofficial Guild Ball project. The characters, names and miniature images belong to their respective rights holders. [Reference sources](references/README.md) · [Licenses](licenses/)
