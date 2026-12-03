"""Register inked guard and recovery drawings at the native fighter's foot origin."""

import argparse
import json
import hashlib
import subprocess
import tempfile
from pathlib import Path

import numpy as np
import guard_wind
import standing_guard
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "godot"
ART = GAME / "assets/fighters"
SOURCES = ROOT / "art/characters/guard-and-recovery"
FIGHTERS = json.loads((ART / "manifest.json").read_text())["fighters"]
WORKSHOP = GAME / "data/workshop"
MOVES = json.loads(
    (WORKSHOP / json.loads((WORKSHOP / "current.json").read_text())["file"]).read_text()
)["characters"]
INK = json.loads((ART / "swing-motion.json").read_text())
SCALE = 3
# Number of simulation ticks on rest, pickup, accent, release, settle and reset.
CADENCE = [
    (18, 4, 7, 3, 6, 9),
    (22, 5, 8, 4, 6, 10),
    (16, 6, 11, 5, 8, 8),
    (13, 3, 5, 3, 5, 8),
    (26, 3, 4, 2, 6, 10),
    (12, 3, 5, 2, 4, 6),
]
# Measured skull-to-sole heights of the first heavy passing drawing, in world units.
HEAVY_HEIGHT = [151, 141, 145, 145, 139, 119]
# The three drawings in each strip share a gameplay root at three pixels per
# world unit. Intervals are inclusive and use the authored attack clock.
ATTACK_BREAKDOWNS = {
    4: ("shark-2s.png", 6, (165, 335), [(19, 21), (22, 24), (28, 32)]),
    5: ("fillet-5hs.png", 3, (204, 414), [(10, 12), (19, 22), (23, 26)]),
}


def source_crop(path, cols, rows, col, row):
    with Image.open(path) as atlas:
        w, h = atlas.size
        tile = atlas.crop(
            (
                w * col // cols,
                h * row // rows,
                w * (col + 1) // cols,
                h * (row + 1) // rows,
            )
        ).convert("RGBA")
    pixels = np.array(tile)
    alpha = pixels[:, :, 3]
    # Two source sheets have a translucent matte outside the actual ink.
    if path.name in ("guard-0.png", "heavy-3.png"):
        alpha[:] = np.uint8(np.clip((alpha.astype(float) - 231) / 16, 0, 1) * 255)
    # The grid gutter can include a neighbor's hair or weapon. Select the figure
    # owning this cell; restore antialiased edge coverage around its silhouette.
    labels, _ = ndimage.label(alpha > 45)
    sizes = np.bincount(labels.ravel())
    main = labels == 1 + np.argmax(sizes[1:])
    keep = ndimage.binary_dilation(main, iterations=3)
    alpha[~keep] = 0
    image = Image.fromarray(pixels)
    return image.crop(image.getbbox())


def support(image):
    """Horizontal center of visible support on the sole line, in source pixels."""
    mask = np.asarray(image.getchannel("A")) > 85
    # The forward boot can land slightly higher in the orthographic drawing.
    band = mask[-max(3, round(image.height * 0.052)) :]
    xs = np.flatnonzero(band.any(axis=0))
    return (xs[0] + xs[-1] + 1) / 2


def native(character, phase, pose):
    sheet = FIGHTERS[character][phase]
    fr = sheet["frames"][pose]
    x, y, w, h = fr["region"]
    with Image.open(ART / fr.get("file", sheet["file"])) as atlas:
        im = atlas.convert("RGBA").crop((x, y, x + w, y + h))
    box = im.getchannel("A").point(lambda a: 255 if a > 70 else 0).getbbox()
    clipped = im.crop(box)
    units = 150 / fr.get(
        "render_body_height", fr.get("body_height", sheet["body_height"])
    )
    anchor = (
        (box[0] + support(clipped) - fr["pivot"][0]) * units,
        (box[3] - fr["pivot"][1]) * units,
    )
    return clipped, clipped.height * units, anchor


class Sheet:
    def __init__(self):
        self.im = Image.new("RGBA", (3072, 3072))
        self.x = self.y = 2
        self.bottom = self.right = 0
        self.frames = []

    def put(self, image, units, anchor, fixed_pivot=None):
        w, h = (
            max(1, round(image.width * units * SCALE)),
            max(1, round(image.height * units * SCALE)),
        )
        if self.x + w + 2 > self.im.width:
            self.x, self.y = 2, self.bottom + 4
        if self.y + h + 2 > self.im.height:
            raise ValueError("Sheet overflow")
        if fixed_pivot is None:
            pivot_x = round(support(image) * units * SCALE - anchor[0] * SCALE)
            pivot_y = round(h - anchor[1] * SCALE)
        else:
            pivot_x, pivot_y = fixed_pivot
        self.im.paste(image.resize((w, h), Image.Resampling.LANCZOS), (self.x, self.y))
        self.frames.append([0, self.x, self.y, w, h, pivot_x, pivot_y])
        self.right = max(self.right, self.x + w + 2)
        self.bottom = max(self.bottom, self.y + h)
        self.x += w + 4
        return len(self.frames) - 1

    def save(self, path):
        self.im.crop((0, 0, self.right, self.bottom + 2)).save(
            path, lossless=True, method=4
        )


def exposures(frames, durations):
    t = 0
    keys = []
    for frame, span in zip(frames, durations, strict=True):
        keys.append([t, frame])
        t += span
    return {"period": t, "keys": keys}


def register(c):
    sheet = Sheet()
    loops, guards = {}, {}
    for row, mode in enumerate(("stand", "crouch")):
        phase, pose = (
            (("idle", 0) if "idle" in FIGHTERS[c] else ("ready", 0))
            if not row
            else (
                ("crouch_idle", 0) if "crouch_idle" in FIGHTERS[c] else ("active", 11)
            )
        )
        _, height, anchor = native(c, phase, pose)
        row_images = [
            source_crop(SOURCES / f"guard-{c}.png", 3, 2, i, row) for i in range(3)
        ]
        if c == 5 and mode == "crouch":
            # The crouch redraw's facial landmarks are 4% larger than its
            # native counterpart even after matching their silhouette heights.
            height *= 0.96
        units = height / row_images[0].height
        base, load, reset = [sheet.put(im, units, anchor) for im in row_images]
        accents = [
            source_crop(SOURCES / f"accent-{c}.png", 2, 2, i, row) for i in range(2)
        ]
        # Both supplementary drawings share one scale. See the per-sheet measurements.
        accent_units = height * ACCENT_HEIGHT[c][row] / accents[0].height
        if c == 4 and mode == "stand":
            # The alternate left drawing puts the shoulder hook in the knife hand.
            im, h, foot = native(c, "idle", 1)
            accent = sheet.put(im, h / im.height, foot)
            rebound = sheet.put(accents[1], accent_units, anchor)
        elif c == 5 and mode == "stand":
            # Keep the armored shoulder on the far arm throughout the knife check.
            im, h, foot = native(c, "ready", 0)
            rebound = sheet.put(im, h / im.height, foot)
            im = source_crop(SOURCES / "heavy-5.png", 2, 1, 0, 0)
            accent = sheet.put(im, HEAVY_HEIGHT[c] / im.height, anchor)
        else:
            accent, rebound = [sheet.put(im, accent_units, anchor) for im in accents]
        durations = list(CADENCE[c])
        if row:
            durations[0] += 5
        loops[mode] = exposures([base, reset, load, accent, rebound, reset], durations)
        guards[mode] = (load, reset)
    if c == 3:
        roll = FIGHTERS[c]["stance_idle_presentation"]
        ids = []
        for pose in roll["poses"]:
            im, height, anchor = native(c, roll["phase"], pose)
            ids.append(sheet.put(im, height / im.height, anchor))
        loops["roll"] = exposures(ids, roll["frame_ticks"])
        guards["roll"] = (ids[1], ids[6])
    im, height, anchor = native(c, "active", 8)
    guards["air"] = sheet.put(im, height / im.height, anchor)
    images = [source_crop(SOURCES / f"heavy-{c}.png", 2, 1, i, 0) for i in range(2)]
    _, _, anchor = native(c, "idle" if "idle" in FIGHTERS[c] else "ready", 0)
    heavy = [sheet.put(im, HEAVY_HEIGHT[c] / images[0].height, anchor) for im in images]
    if c == 3:
        # Pull the reaching arm back through its own airborne collar drawing.
        im, h, foot = native(c, "signature_windup", 23)
        guards["air_collar"] = sheet.put(im, h / im.height, foot)
    return sheet, loops, guards, heavy


# Height relative to the original registered guard, allowing a bent knee in the accent.
ACCENT_HEIGHT = [
    (0.96, 0.98),
    (0.95, 0.98),
    (0.97, 0.98),
    (0.96, 0.98),
    (0.98, 0.97),
    (0.94, 0.95),
]


def track(c, slot, seq, mode, timing, guards, heavy, connected=False):
    start, active, recovery = timing
    total = sum(timing)
    ink = INK[str(c)][str(slot)]
    cutoff = max(
        start + active,
        start
        + max(
            [0]
            + [
                int(k) + int(v.get("end", 2)) + 2
                for k, v in ink.get("contacts", {}).items()
            ]
        ),
    )
    if c == 4 and ink.get("baked"):
        cutoff = max(start + active, start + 4)
    if connected:
        cutoff = max(active, 4)
    result = {}

    def at(t):
        return next(item[1:] for item in reversed(seq) if item[0] <= t)

    def assign(t, source, entry=False):
        phase, pose = at(t)
        fr = FIGHTERS[c][phase]["frames"][pose]
        if fr.get("effect") or "trail" in fr.get("name", ""):
            return
        result[t] = [f"{phase}:{pose}", source, entry]

    heavy_move = slot == (11 if c == 4 else 3) and mode == "stand" and not connected
    if mode != "air":
        pickup, catch = guards[mode]
        if heavy_move:
            pickup, catch = heavy
        if not connected and start >= 5:
            # Leave a clean authored load before the swing starts on its existing tick.
            count = min(3 if heavy_move else 2, max(1, (start - 3) // 3))
            for t in range(count):
                assign(t, pickup, True)
        settle = min(4 if heavy_move else 3, max(1, recovery // 3))
        # Use the catching drawing on the final approach to guard. The move's
        # other body keys, including every contact/clean endpoint, stay on their clock.
        rest_tick = total
        for t, phase, pose in seq:
            name = FIGHTERS[c][phase]["frames"][pose].get("name", "").lower()
            if t > cutoff and (
                phase in ("idle", "ready", "crouch_idle")
                or "settle" in name
                or "return to guard" in name
            ):
                rest_tick = t
                break
        for t in range(max(cutoff, rest_tick - settle), rest_tick):
            assign(t, catch)
    else:
        # Aerial actions recover into their own tuck. Never insert a standing guard.
        if start >= 5:
            assign(0, guards["air"], True)
        if c == 3 and slot in (41, 42):
            for t in range(cutoff, min(total, cutoff + 2)):
                assign(t, guards["air_collar"])
            return result
        if total > cutoff:
            end = next(
                (
                    t
                    for t, phase, pose in seq
                    if t >= cutoff and phase == "active" and pose == 8
                ),
                total,
            )
            if end == total and at(cutoff) == ["active", 8]:
                end = min(cutoff + 3, total)
            for t in range(max(cutoff, end - 2), end):
                assign(t, guards["air"])
    return result


def roster_drawing(source, cel):
    x, y, w, h = cel["region"]
    image = source.crop((x, y, x + w, y + h))
    # Hair and weapons may cross a nominal cell boundary. The interior seed
    # selects this actor even if the crop also contains a neighboring cutout.
    alpha = np.asarray(image.getchannel("A"))
    labels, _ = ndimage.label(alpha > 40)
    sx, sy = cel["seed"]
    owner = labels[sy, sx]
    if owner == 0:
        raise ValueError("Empty registration seed")
    keep = ndimage.binary_dilation(labels == owner, iterations=4)
    image.putalpha(Image.fromarray(np.where(keep, alpha, 0).astype("uint8")))
    return image.resize(tuple(cel["size"]), Image.Resampling.LANCZOS)


def register_roster(c, sheets, frames, clips, sequences, out):
    grips = {}
    resting = {"idle:0", "ready:0", "crouch_idle:0", "stance:0", "active:8", "active:11"}
    page = max(frame[0] for frame in frames) + 1
    atlas = Sheet()
    for board in sheets:
        path = SOURCES / "roster" / board["file"]
        if hashlib.sha256(path.read_bytes()).hexdigest() != board["sha256"]:
            raise ValueError(f"Drawing sheet changed: {path}")
        with Image.open(path) as raw:
            source = raw.convert("RGBA")
        for cel in board["drawings"]:
            image = roster_drawing(source, cel)
            index = len(frames) + atlas.put(image, 1 / SCALE, (0, 0), cel["pivot"])
            if "rope_grip" in cel:
                grips[str(index)] = cel["rope_grip"]
            for slot, first, last in cel["windows"]:
                key = str(slot)
                clip = clips[key]
                sequence = sequences[key]
                clip.setdefault("breakdowns", []).append([first, last, index])
                if cel.get("landed"):
                    tracks = [clip["modes"].setdefault("landed", {})]
                else:
                    tracks = [mode for name, mode in clip["modes"].items() if name != "landed"]
                for mode in tracks:
                    if cel["beat"] == "release":
                        # Once a strike has returned to idle there is no second
                        # guard catch to play at the end of its recovery lock.
                        for tick in list(mode):
                            if tick >= first and isinstance(mode[tick][0], str) and mode[tick][0] in resting:
                                del mode[tick]
                    for tick in range(first, last + 1):
                        _, phase, pose = next(k for k in reversed(sequence) if k[0] <= tick)
                        expected = f"{phase}:{pose}"
                        if cel["beat"] == "release" and expected in resting:
                            # Holding down or keeping the stick neutral changes the native rest key.
                            expected = sorted(resting)
                        mode[tick] = [expected, index, False]
    for frame in atlas.frames:
        frame[0] = page
    frames.extend(atlas.frames)
    atlas.save(out / f"{c}-{page}.webp")
    return grips


def bake(c, keys, out):
    sheets = json.loads((SOURCES / "roster" / "registration.json").read_text())[str(c)]
    redraw_slots = {window[0] for board in sheets for cel in board["drawings"]
                    for window in cel["windows"]}
    sheet, loops, guards, heavy = register(c)
    clips = {}
    for k, seq in keys[str(c)].items():
        slot = int(k)
        baked_special = bool(seq) and all(phase == "kit_specials" for _, phase, _ in seq)
        if baked_special and slot not in redraw_slots:
            continue
        mv = MOVES[c]["moves"][slot]
        timing = [mv[x] for x in ("startup", "active", "recovery")]
        low = mv["direction"] == 2 or slot in (4, 5, 6, 7, 22)
        default = (
            "air"
            if mv["air"]
            else "roll"
            if c == 3 and 35 <= slot <= 40
            else "crouch"
            if low
            else "stand"
        )
        modes = (
            ["air"]
            if default == "air"
            else ["roll", "stand"]
            if default == "roll"
            else ["stand", "crouch"]
        )
        clip = {
            "timing": timing,
            "art": mv["artPose"],
            "default": default,
            "modes": {
                m: {} if baked_special else track(c, slot, seq, m, timing, guards, heavy)
                for m in modes
            },
        }
        sp = FIGHTERS[c].get("super_presentations", {}).get(k, {})
        if sp.get("connected"):
            sequence = [[t, sp["phase"], p] for t, p in sp["connected"]]
            clip["connected"] = track(
                c,
                slot,
                sequence,
                "roll" if c == 3 else default,
                [0, 0, sp["owner_recovery"]],
                guards,
                heavy,
                True,
            )
        clips[k] = clip
    if c == 4:
        # The first thirteen drawings include standing, crouching, airborne and
        # heavy guard transitions. They can be displayed directly after idle.
        poses = [
            sheet.im.crop((x, y, x + w, y + h)) for _, x, y, w, h, *_ in sheet.frames
        ]
        standing_guard.shark_hair(poses, 0)
        for pose, frame in zip(poses, sheet.frames, strict=True):
            sheet.im.paste(pose, (frame[1], frame[2]))
    sheet.save(out / f"{c}-0.webp")
    phase = "idle" if "idle" in FIGHTERS[c] else "ready"
    _, height, anchor = native(c, phase, 0)
    cels, pivot, order, durations = standing_guard.drawings(c, height, anchor, SCALE)

    if c == 4:
        standing_guard.shark_hair(cels, 13)

    def add_page(images, page_no, pivot):
        atlas = Sheet()
        ids = [
            len(sheet.frames) + atlas.put(im, 1 / SCALE, anchor, pivot) for im in images
        ]
        for frame in atlas.frames:
            frame[0] = page_no
        sheet.frames.extend(atlas.frames)
        atlas.save(out / f"{c}-{page_no}.webp")
        return ids

    wind = guard_wind.sampled_wind(c, cels[0])
    loops["stand"] = exposures(add_page(wind, 1, pivot), guard_wind.WIND_HOLDS)
    if c == 2:
        loops["stand"]["hover_height"] = 5.5  # World pixels above the neutral boot pivot.
    if c == 5:
        inspection, pivot = standing_guard.fillet_inspection(cels[0], pivot)
        ids = add_page(inspection, 2, pivot)
        gesture = exposures(ids + [ids[0]], [5, 4, 7, 20, 24, 8, 5, 6])
    else:
        ids = add_page(cels, 2, pivot)
        gesture = exposures([ids[i] for i in order], durations)
    low_frame = sheet.frames[loops["crouch"]["keys"][0][1]]
    _, x, y, w, h, pivot_x, pivot_y = low_frame
    low_wind = guard_wind.sampled_wind(
        c, sheet.im.crop((x, y, x + w, y + h)), crouching=True
    )
    loops["crouch"] = exposures(
        add_page(low_wind, 3, (pivot_x, pivot_y)), guard_wind.WIND_HOLDS
    )
    if c in ATTACK_BREAKDOWNS:
        filename, slot, root, holds = ATTACK_BREAKDOWNS[c]
        with Image.open(SOURCES / filename) as strip:
            width = strip.width // len(holds)
            drawings = [
                strip.crop((i * width, 0, (i + 1) * width, strip.height))
                for i in range(len(holds))
            ]
        ids = add_page(drawings, 4, root)
        sequence = keys[str(c)][str(slot)]
        for drawing, (first, last) in zip(ids, holds, strict=True):
            for tick in range(first, last + 1):
                _, phase, pose = next(key for key in reversed(sequence) if key[0] <= tick)
                for mode in clips[str(slot)]["modes"].values():
                    mode[tick] = [f"{phase}:{pose}", drawing, False]
    grips = register_roster(c, sheets, sheet.frames, clips, keys[str(c)], out)
    (out / f"{c}.json").write_text(
        json.dumps(
            {
                **({"rope_grips": grips} if grips else {}),
                "scale": SCALE,
                "frames": sheet.frames,
                "idle": loops,
                "idle_break": gesture,
                "clips": clips,
            },
            separators=(",", ":"),
        )
        + "\n"
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--character", type=int, choices=range(6))
    parser.add_argument("--keys", type=Path)
    parser.add_argument("--output", type=Path, default=ART / "pose-transitions")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as temp:
        path = args.keys or Path(temp) / "keys.json"
        if args.keys is None:
            subprocess.run(
                [
                    "godot",
                    "--headless",
                    "--path",
                    str(GAME),
                    "--script",
                    str(
                        Path(__file__).with_name("sample-pose-transitions.gd").resolve()
                    ),
                    "--",
                    str(path),
                ],
                check=True,
            )
        keys = json.loads(path.read_text())
        for c in range(6) if args.character is None else [args.character]:
            bake(c, keys, args.output)


if __name__ == "__main__":
    main()
