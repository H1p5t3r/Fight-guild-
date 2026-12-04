"""Bake the six material-specific color ramps into one trilinear RGB lookup."""
from colorsys import hsv_to_rgb, rgb_to_hsv
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[1] / "godot/assets/fighters/costumes"
STEPS = 32


def smooth(lo, hi, x):
    t = min(1, max(0, (x - lo) / (hi - lo)))
    return t * t * (3 - 2 * t)


def around(h, center, inner, outer):
    distance = abs((h - center + .5) % 1 - .5)
    return 1 - smooth(inner, outer, distance)


def ramp(rgb, weight, hue, saturation, value):
    ink = hsv_to_rgb(hue % 1, min(1, saturation), min(1, value))
    return tuple(a + (b - a) * weight for a, b in zip(rgb, ink))


def costume(fighter, rgb):
    h, s, v = rgb_to_hsv(*rgb)
    # Match the painted materials. Preserve ink outlines and the specular white.
    weight = smooth(.035, .15, v)
    if fighter == 0:
        # Oxidized shield and tobacco leather share a muted reddish-brown ramp.
        cloth = around(h, .023, .018, .045) * (1 - smooth(.47, .535, s))
        cloth *= (1 - smooth(.49, .66, v)) * smooth(.055, .17, s)
        return ramp(rgb, weight * cloth, .571, .64, v * 1.26 + .045)
    if fighter == 1:
        cloth = around(h, .635, .067, .145) * smooth(.13, .38, s)
        return ramp(rgb, weight * cloth, .962, s * .92 + .05, v * 1.13 + .035)
    if fighter == 2:
        # Olive hood panels, gloves, gold edging and the green glass at her belt.
        cloth = around(h, .147, .038, .077) * smooth(.18, .38, s)
        return ramp(rgb, weight * cloth, .777 + .028 * v, .55 + .28 * s, v * 1.13 + .055)
    if fighter == 3:
        cloth = around(h, .992, .028, .056) * smooth(.27, .52, s)
        return ramp(rgb, weight * cloth, .418, .42 + .52 * s, v * 1.10 + .07)
    if fighter == 4:
        cloth = max(around(h, .515, .05, .115), around(h, .601, .02, .075))
        cloth *= smooth(.15, .42, s)
        return ramp(rgb, weight * cloth, .008 + .047 * v, .39 + .48 * s, v * 1.17 + .14)
    cloth = around(h, .984, .033, .061) * smooth(.25, .49, s)
    return ramp(rgb, weight * cloth, .613, .40 + .57 * s, v * 1.20 + .085)


# Silhouettes on the six full-bleed win illustrations, in percent of each painting.
# Clip the color pass where stadium banners and lights use the same pigments.
WIN_SILHOUETTES = [
    [  # Anvil
        (0, 40), (7, 32), (15, 27), (26, 22), (39, 21), (40, 16), (46, 12), (52, 13), (57, 19),
        (58, 24), (67, 29), (76, 28), (85, 29), (92, 32), (95, 38), (99, 40), (100, 100),
        (0, 100), (0, 81), (14, 69), (8, 65), (1, 55),
    ],
    [  # Hammer
        (0, 15), (8, 11), (19, 11), (27, 17), (39, 24), (40, 18), (44, 14), (50, 13), (55, 16),
        (58, 22), (57, 27), (66, 27), (74, 28), (85, 32), (89, 40), (91, 49), (89, 58), (80, 61),
        (67, 59), (66, 68), (78, 84), (80, 100), (13, 100), (17, 89), (1, 95), (9, 85), (20, 77),
        (27, 69), (27, 59), (21, 63), (17, 76), (22, 90), (16, 95), (13, 89), (14, 67), (5, 66),
        (0, 60), (1, 55), (12, 48), (13, 42), (3, 42), (0, 38),
    ],
    [  # Smoke
        (0, 38), (9, 31), (23, 21), (31, 22), (36, 18), (48, 14), (61, 16), (63, 23), (60, 31),
        (68, 31), (71, 36), (70, 43), (75, 45), (79, 35), (89, 29), (94, 29), (93, 33), (82, 40),
        (78, 55), (71, 59), (62, 57), (55, 53), (59, 66), (70, 72), (77, 81), (92, 88), (99, 97),
        (83, 90), (89, 100), (0, 100), (0, 80), (10, 74), (18, 68), (11, 68), (7, 65), (6, 59),
        (8, 51), (0, 54),
    ],
    [  # Tapper
        (0, 39), (17, 34), (14, 24), (16, 17), (22, 14), (28, 15), (28, 21), (22, 28), (20, 33),
        (33, 25), (40, 18), (48, 15), (52, 20), (54, 28), (68, 28), (73, 23), (68, 10), (70, 6),
        (82, 4), (84, 10), (89, 11), (93, 15), (93, 25), (89, 32), (77, 44), (72, 48), (66, 49),
        (61, 58), (64, 66), (75, 83), (87, 100), (0, 100), (8, 84), (0, 82), (0, 70), (6, 66),
        (3, 60), (0, 56),
    ],
    [  # Shark
        (4, 14), (4, 11), (9, 9), (18, 9), (19, 11), (12, 12), (10, 16), (16, 19), (22, 23),
        (26, 29), (32, 22), (38, 14), (44, 10), (51, 11), (57, 16), (59, 23), (55, 29), (61, 25),
        (71, 25), (75, 29), (76, 34), (85, 39), (89, 47), (85, 54), (75, 58), (62, 60), (68, 66),
        (72, 73), (81, 88), (82, 100), (17, 100), (22, 87), (24, 76), (18, 73), (13, 69), (9, 62),
        (6, 54), (9, 47), (14, 36), (7, 42), (11, 31), (20, 26), (17, 22), (8, 20),
    ],
    [  # Fillet
        (3, 53), (7, 47), (11, 40), (18, 33), (31, 29), (23, 25), (27, 21), (20, 18), (27, 12),
        (24, 8), (34, 10), (41, 7), (49, 9), (57, 13), (60, 19), (59, 27), (55, 31), (61, 33),
        (69, 40), (84, 33), (92, 29), (98, 29), (99, 33), (91, 38), (84, 51), (78, 63), (72, 65),
        (67, 61), (64, 55), (61, 70), (70, 81), (86, 100), (2, 100), (10, 88), (20, 78), (24, 71),
        (16, 69), (10, 63),
    ],
]


def bake_win_masks():
    w, h = 240, 300
    atlas = Image.new("L", (6 * w, h))
    for fighter, outline in enumerate(WIN_SILHOUETTES):
        mask = Image.new("L", (w, h))
        points = [(round(x * w / 100), round(y * h / 100)) for x, y in outline]
        ImageDraw.Draw(mask).polygon(points, fill=255)
        atlas.paste(mask.filter(ImageFilter.GaussianBlur(1.5)), (fighter * w, 0))
    atlas.save(OUT / "win-masks.png", optimize=True)


def main():
    # Red is horizontal, green vertical, blue selects a horizontal slice.
    image = Image.new("RGB", (STEPS * STEPS, 6 * STEPS))
    pixels = image.load()
    for fighter in range(6):
        for b in range(STEPS):
            for g in range(STEPS):
                for r in range(STEPS):
                    rgb = (r / (STEPS - 1), g / (STEPS - 1), b / (STEPS - 1))
                    result = costume(fighter, rgb)
                    pixels[b * STEPS + r, fighter * STEPS + g] = tuple(round(c * 255) for c in result)
    image.save(OUT / "color-ramps.png", optimize=True)
    bake_win_masks()


if __name__ == "__main__":
    main()
