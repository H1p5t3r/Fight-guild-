"""Register replacement drawings for standing guard on one floor and boot layer."""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ART = Path(__file__).resolve().parents[1] / "art/characters/standing-guard"
FIGHTERS = ("anvil", "hammer", "smoke", "tapper", "shark", "fillet")
# Holds in 60 Hz simulation ticks, in the artists' sheet order.
HOLDS = (
    (),
    (15, 4, 4, 8, 5, 6),
    (14, 5, 6, 10, 6, 5),
    (11, 3, 4, 7, 4, 5),
    (22, 4, 5, 8, 5, 7),
    (9, 3, 3, 6, 3, 4),
)
# Height of the join above the floor, as a fraction of model height.
# Anvil holds both thighs, knees and boots for the entire finger stretch.
PLANT = (0.49, 0.18, 0.14, 0.17, 0.19, 0.13)


def artwork(name, columns=1, rows=1, cell=0, trim=True):
    with Image.open(ART / (name + ".webp")) as atlas:
        w, h = atlas.size
        x, y = cell % columns, cell // columns
        im = atlas.crop(
            (
                w * x // columns,
                h * y // rows,
                w * (x + 1) // columns,
                h * (y + 1) // rows,
            )
        ).convert("RGBA")
    pixels = np.array(im)
    alpha = pixels[:, :, 3]
    if name in ("hammer", "tapper"):
        # Remove the translucent studio matte supplied with these two sheets.
        rgb = pixels[:, :, :3].astype(int)
        pale = (rgb.min(axis=2) > 145) & (np.ptp(rgb, axis=2) < 28)
        background = ndimage.binary_propagation(pale & (alpha < 234), mask=pale)
        alpha[:] = np.where(background, 0, 255)
    components, _ = ndimage.label(alpha > 58)
    owner = 1 + np.argmax(np.bincount(components.ravel())[1:])
    alpha[~ndimage.binary_dilation(components == owner, iterations=3)] = 0
    image = Image.fromarray(pixels)
    return image.crop(image.getbbox()) if trim else image


# The crease at the base of the palm is the registration landmark on each cel.
# The two end poses share a model sheet. Each intermediate has its own drawing.
HAND = (
    ("anvil-hand-ends", 0.815),
    ("anvil-pinky-passing", 0.79),
    ("anvil-pinky", 0.786),
    ("anvil-ring-passing", 0.79),
    ("anvil-ring", 0.803),
    ("anvil-middle-passing", 0.826),
    ("anvil-middle", 0.822),
    ("anvil-index-passing", 0.78),
    ("anvil-index", 0.778),
    ("anvil-thumb-passing", 0.77),
    ("anvil-hand-ends", 0.774),
)


def anvil_hands():
    # Artist registration coordinates on the 770-square model proof.
    body = artwork("anvil-raised", trim=False).resize(
        (770, 770), Image.Resampling.LANCZOS
    )
    mask = body.getchannel("A")
    ImageDraw.Draw(mask).polygon(
        [
            (87, 182),
            (246, 182),
            (246, 302),
            (201, 314),
            (194, 317),
            (191, 322),
            (183, 326),
            (169, 329),
            (154, 328),
            (142, 325),
            (134, 321),
            (86, 320),
        ],
        fill=0,
    )
    body.putalpha(mask)
    frames = []
    held = None
    for i, (name, crease) in enumerate(HAND):
        hand = (
            artwork(name, 3, 1, 2 if i == len(HAND) - 1 else 0)
            if name == "anvil-hand-ends"
            else artwork(name)
        )
        y = round(hand.height * crease)
        visible = np.flatnonzero(np.asarray(hand.getchannel("A"))[y] > 128)
        factor = 45 / (visible[-1] - visible[0] + 1)
        wrist_center = (visible[0] + visible[-1]) / 2
        registered = hand.resize(
            (round(hand.width * factor), round(hand.height * factor)),
            Image.Resampling.LANCZOS,
        )
        panel = Image.new("RGBA", (150, 160))
        panel.alpha_composite(
            registered, (round(70 - wrist_center * factor), round(131 - y * factor))
        )
        if i == 0:
            held = panel
        else:
            # The whole hand is redrawn through the knuckle overlaps. Keep
            # the wrist pegged inside the cuff on the open-hand drawing.
            yy = np.indices((panel.height, panel.width))[0]
            wrist = np.uint8(np.clip((yy - 119) / 8, 0, 1) * 255)
            panel = Image.composite(held, panel, Image.fromarray(wrist))
        canvas = Image.new("RGBA", body.size)
        canvas.alpha_composite(panel, (96, 194))
        canvas.alpha_composite(body)
        frames.append(canvas)
    # Crop once for all the replacement hands. Individual tight bounding boxes
    # otherwise give the held torso a different subpixel sampling origin.
    bounds = np.array([frame.getbbox() for frame in frames])
    left, top = bounds[:, :2].min(axis=0)
    right, bottom = bounds[:, 2:].max(axis=0)
    return [frame.crop((left, top, right, bottom)) for frame in frames]


def sole_center(image):
    alpha = np.asarray(image.getchannel("A"))
    band = alpha[-max(3, round(image.height * 0.04)) :]
    xs = np.flatnonzero((band > 110).any(axis=0))
    return (xs[0] + xs[-1] + 1) / 2


def crown_height(image):
    # The crown is between the raised hand and shield on all Anvil pickup cels.
    a = np.asarray(image.getchannel("A"))
    crown = np.flatnonzero(
        (a[:, round(image.width * 0.49) : round(image.width * 0.60)] > 110).any(axis=1)
    )[0]
    return image.height - crown


def register(image, factor, size, floor):
    cel = image.resize(
        (round(image.width * factor), round(image.height * factor)),
        Image.Resampling.LANCZOS,
    )
    page = Image.new("RGBA", size)
    page.alpha_composite(
        cel, (round(size[0] / 2 - sole_center(cel)), floor - cel.height)
    )
    return page


def lower_ink(page, top, floor):
    """Low-resolution color/alpha guide for registering overlapping trouser ink."""
    crop = page.crop((0, top, page.width, floor))
    thumb = crop.resize(
        (round(crop.width / 3), round(crop.height / 3)), Image.Resampling.BILINEAR
    )
    return np.array(thumb.convert("RGBa"), dtype=np.int16)


def align(image, factor, reference, size, floor, height):
    # Only translations and uniform changes of drawing resolution are applied.
    # Fit the two boots and lower body together, independent of the hand or prop.
    top = floor - round(0.45 * height)
    target = lower_ink(reference, top, floor)
    best = np.inf
    for adjustment in (1, 0.985, 1.015, 0.97, 1.03):
        page = register(image, factor * adjustment, size, floor)
        probe = lower_ink(page, top, floor)
        for dx in range(-4, 5):
            for dy in (-1, 0, 1):
                diff = target - np.roll(probe, (dy, dx), axis=(0, 1))
                score = (
                    np.abs(diff).sum() + abs(adjustment - 1) * 1000 + abs(dy) + abs(dx)
                )
                if score < best:
                    best = score
                    offset = (dx * 3, dy * 3)
                    fitted = page
    result = Image.new("RGBA", size)
    result.alpha_composite(fitted, offset)
    return result


def hold_feet(reference, page, seam_y, radius):
    """Choose a hard ink-to-ink join in the clothing. All ink below it is held."""
    top = seam_y - radius
    box = (0, top, page.width, seam_y + radius + 1)
    a = np.asarray(reference.crop(box).convert("RGBa"), dtype=np.float32)
    b = np.asarray(page.crop(box).convert("RGBa"), dtype=np.float32)
    cost = np.abs(a - b).sum(axis=2)
    cost += 0.45 * np.abs(np.arange(cost.shape[0])[:, None] - radius)
    total = cost[:, 0]
    back = np.zeros(cost.shape, np.int16)
    for x in range(1, page.width):
        previous = np.pad(total, (1, 1), constant_values=np.inf)
        candidates = np.stack((previous[:-2] + 3, previous[1:-1], previous[2:] + 3))
        back[:, x] = np.argmin(candidates, axis=0) - 1
        total = cost[:, x] + np.min(candidates, axis=0)
    seam = np.empty(page.width, np.int16)
    y = int(np.argmin(total))
    for x in range(page.width - 1, -1, -1):
        seam[x] = top + y
        y += int(back[y, x])
    take_reference = np.arange(page.height)[:, None] >= seam
    # Preserve loose cloth and weapon tips below the join. They are separate
    # masses from the planted boots and can move through the nominal cut line.
    free = np.zeros(take_reference.shape, dtype=bool)
    for image in (reference, page):
        labels, _ = ndimage.label(take_reference & (np.asarray(image)[:, :, 3] > 70))
        soles = set(np.unique(labels[max(0, reference.getbbox()[3] - 18) :]))
        keep = np.isin(labels, list(soles | {0}))
        free |= ~keep
    take_reference &= ~ndimage.binary_dilation(free, iterations=3)
    return Image.fromarray(
        np.where(take_reference[:, :, None], np.asarray(reference), np.asarray(page))
    )


def smoke_palms():
    """Expose the moving far arm over the same two-arm guard in every cel."""
    source = [artwork("smoke", 3, 2, i, trim=False) for i in range(6)]
    rest = source[0]
    # Artist coordinates in a 512px source cell. The far sleeve emerges from
    # behind the corset. The belt, near shoulder, near sleeve and lowered hand
    # all belong to the master. The four middle source cels duplicate that arm.
    mask = Image.new("L", rest.size)
    ImageDraw.Draw(mask).polygon(
        [(321, 118), (460, 118), (460, 227), (337, 227), (332, 192),
         (328, 180), (327, 166), (324, 153), (321, 143)], fill=255
    )
    # Peg every exposure to the same master trim. A changing fingertip must
    # never shift the skull, alter scale, or move the boots under the gesture.
    bounds = rest.getbbox()
    return [Image.composite(cel, rest, mask).crop(bounds) for cel in source]


def drawings(character, native_height, native_anchor, scale):
    height = native_height * scale
    width, floor = round(height * 2.4), round(height * 1.45)
    size = (width, floor + 12)
    if character == 0:
        fingers = anvil_hands()
        lifts = [artwork("anvil-lift", 3, 1, i) for i in range(3)]
        # Start on the guard, lift the forearm, then use the same held figure while
        # the five digits fold and unfold. The open hand is the registration master.
        master = register(fingers[0], height / (730 - 254), size, floor)
        pages = [
            align(im, height / crown_height(im), master, size, floor, height)
            for im in lifts
        ]
        pages.extend(register(im, height / (730 - 254), size, floor) for im in fingers)
        forward = list(range(len(pages)))
        order = forward + list(range(len(pages) - 2, 0, -1))
        durations = [14, 4, 3, 7, 2, 4, 2, 4, 2, 4, 2, 4, 2, 10] + [
            2,
            4,
            2,
            4,
            2,
            4,
            2,
            4,
            2,
            7,
            3,
            4,
        ]
    elif character == 2:
        palms = smoke_palms()
        factor = height / palms[0].height
        pages = [register(cel, factor, size, floor) for cel in palms]
        master = pages[0]
        order = list(range(len(pages)))
        durations = HOLDS[character]
    else:
        name = FIGHTERS[character]
        cels = [artwork(name, 3, 2, i) for i in range(6)]
        factor = height / cels[0].height
        master = register(cels[0], factor, size, floor)
        pages = [master] + [
            align(im, factor, master, size, floor, height) for im in cels[1:]
        ]
        order = list(range(6))
        durations = HOLDS[character]
    # The selected union is shared even when the fingers shorten the silhouette.
    seam = floor - round(height * PLANT[character])
    painted = [hold_feet(master, p, seam, round(height * 0.018)) for p in pages]
    bounds = np.array([im.getbbox() for im in painted])
    x, y = bounds[:, :2].min(axis=0)
    right, bottom = bounds[:, 2:].max(axis=0)
    pivot = (
        round(width / 2 - native_anchor[0] * scale - x),
        round(floor - native_anchor[1] * scale - y),
    )
    return [p.crop((x, y, right, bottom)) for p in painted], pivot, order, durations


def fillet_inspection(base, pivot):
    """Register the inspection to the standing guard’s face and planted heels."""
    poses = [artwork("fillet-inspection", 3, 2, i) for i in range(6)]
    bbox = base.getbbox()
    floor = bbox[3]
    # Tight crops lose the sheet coordinates. Use the two soles as the origin
    # and one scale for every key so rising adds height without enlarging her.
    factor = (floor - bbox[1]) / poses[0].height
    pad = round(base.height * 0.32)
    width = base.width + 2 * pad
    size = (width, base.height + pad)
    rest = Image.new("RGBA", size)
    rest.alpha_composite(base, (pad, pad))
    center = pad + sole_center(base.crop((0, 0, base.width, floor)))
    mid = round(center)
    baseline = pad + floor

    def heel_centers(image):
        soles = np.asarray(image)[baseline - 12 : baseline - 4, :, 3]
        return [
            int(np.median(np.where(half > 110)[1]))
            for half in (soles[:, :mid], soles[:, mid:])
        ]

    target = heel_centers(rest)
    pages = []
    # Ear-to-nose spans measured on the registered art at 3 px per world unit.
    # A raised chin and a straight knee change height, not the size of the head.
    spans = (40.5, 41.0, 39.9, 41.2, 39.9, 43.0)
    for pose, span in zip(poses, spans, strict=True):
        pose_scale = factor * 39.1 / span
        leg = pose.resize(
            (round(pose.width * pose_scale), round(pose.height * pose_scale)),
            Image.Resampling.LANCZOS,
        )
        cel = Image.new("RGBA", size)
        cel.alpha_composite(
            leg, (round(center - sole_center(leg)), pad + floor - leg.height)
        )
        # Peg each leg to its own heel. Distribute the registration offset
        # between the boot and the upper thigh, leaving the raised torso alone.
        drawn = heel_centers(cel)
        pixels = np.array(cel)
        for row in range(baseline - base.height // 3, baseline):
            weight = np.clip(1 - (baseline - row - 18) / (base.height * 0.29), 0, 1)
            for side, region in enumerate((slice(0, mid), slice(mid, width))):
                dx = round((target[side] - drawn[side]) * weight)
                if dx:
                    strip = pixels[row, region].copy()
                    pixels[row, region] = 0
                    if dx > 0:
                        pixels[row, region][dx:] = strip[:-dx]
                    else:
                        pixels[row, region][:dx] = strip[-dx:]
        pages.append(hold_feet(rest, Image.fromarray(pixels), baseline - 19, 6))
    return [rest] + pages, (pivot[0] + pad, pivot[1] + pad)


def shark_hair(poses, first):
    """Install the registered hair retouches without re-trimming the fighter."""
    with Image.open(ART / "shark-straight-hair.webp") as atlas:
        cell_w, cell_h = atlas.width // 5, atlas.height // 4
        for index, pose in enumerate(poses, first):
            x, y = index % 5 * cell_w, index // 5 * cell_h
            if pose.width > cell_w or pose.height < cell_h:
                raise ValueError(
                    "Shark's hair retouch no longer fits the source drawing"
                )
            # Replacement ink includes the clear pixels left by the old mane.
            pose.paste(atlas.crop((x, y, x + pose.width, y + cell_h)), (0, 0))
