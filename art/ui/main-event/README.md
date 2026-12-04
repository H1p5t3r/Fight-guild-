# Main Event

The referee flips a brass guild coin above the pitch. The camera follows it down to a printed bout ticket on the officials’ desk. The ticket carries the featured fighter and their opponent. Its illustration fills the screen as the live menu takes focus. [Watch the native recording](../../../exports/ProjectG-Main-Event.mp4).

## Opening cues

| Time | Picture and sound |
| --- | --- |
| 0.00 s | The referee sets the coin on their thumb. Cloth and the distant stands establish the pitch. |
| 0.84 s | The hand opens and the coin leaves the thumb. Its two faces turn through the stadium light. |
| 2.05 s | The view cuts to the officials’ desk. The coin keeps its screen position and direction across the cut. |
| 2.45 s | The coin strikes the ticket stub, bounces and settles. The wood knock and lighter rings follow the contacts. |
| 2.93–4.37 s | The camera pushes into the printed artwork and the lighting settles into the menu grade. The command labels appear over the same picture. |

The Godot scene draws the toss, ticket, camera, and coin engraving at runtime. Both glove paintings share a wrist anchor. The featured fighter sets the illustration and billing on the ticket. [Opening choreography](../../../godot/scripts/bout_opening.gd) · [Painted assets and coin shader](../../../godot/assets/ui/main-event/coin-toss/) · [Live handoff](../../../godot/scripts/home_print.gd).

## Anatomy review

The previous drawing put an extra fist, cuff and forearm behind Anvil’s head. In the corrected painting, the night sky follows the outline of his tattooed shoulder and fur collar. [See Anvil in the live menu](../../../exports/screenshots/menus/ProjectG-Anvil-Menu.jpg).

The side-by-side crops show Anvil’s correction alongside Fillet’s knife grip, Shark’s shoulder and staff grip, Smoke’s vial pinch and Tapper’s forward fist. The review covered both of Hammer’s hands on the hammer shaft and the referee’s thumb at release as well. [Compare the drawings](../../../exports/screenshots/menus/ProjectG-Anatomy-Review.jpg).

## Reproduce the preview

Use Godot 4.6.3 with the native combat extension and a rendering display. This review runs the opening, switches between all three illustrations, and finishes on the Versus menu.

```bash
godot --path godot --write-movie /tmp/project-g-main-event.avi --fixed-fps 30 \
    --script res://tests/ink_menu_review.gd -- --test --opening-review
```

The `--opening-art` review checks ticket billing for all six featured fighters, coin continuity across the cut, audio dismissal and the final frame against the live menu. Run `python art/ui/main-event/foley.py` from the repository root with NumPy and SciPy to rebuild the opening audio and navigation sounds.
