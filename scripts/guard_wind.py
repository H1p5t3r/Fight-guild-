"""Exposure drawings for a light breeze on the loose ends of each standing costume."""

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates


# Tip position, falloff radii, maximum travel (percent of registered canvas),
# and delay as a fraction of the breeze cycle. Keep the pins inside the loose
# silhouette, away from the belt, shoulder, supporting leg and weapon grip.
TIPS = (
    (  # Anvil's torn fur at the two sides of his belt and the two beard ties.
        (21, 60, 9, 5, -1.25, -1.05, 0.07),
        (65, 57, 6, 3, -0.55, -0.7, 0.16),
        (55, 33, 3.3, 4, -0.95, -0.65, 0.17),
        (60, 33.4, 3.1, 4, -0.75, -0.50, 0.28),
        (32, 17, 6, 3, -0.55, -0.65, 0.12),
    ),
    (  # Hammer's two blue scarf ends take the gust before his heavier tabard.
        (23, 14, 18, 6, -0.7, -2.25, 0.04),
        (14, 29, 17, 12, -1.1, -2.55, 0.16),
        (53, 77, 8, 12, -1.6, -0.45, 0.30),
    ),
    (  # Smoke's loose hair, followed by the long split ends of her coat.
        (10, 25, 13, 7, -1.8, -2.25, 0.18),
        (24, 29, 11, 7, -1.6, -1.9, 0.25),
        (21, 16, 12, 6, -1.05, -1.4, 0.10),
        (14, 67, 21, 10, -2.0, -2.5, 0.16),
        (25, 78, 13, 13, -2.6, -1.45, 0.31),
        (78, 68, 7, 10, -1.4, -0.55, 0.26),
    ),
    (  # Tapper's scarf tails and the point of his embroidered waist panel.
        (30, 17.5, 9, 5, -0.95, -1.25, 0.10),
        (24, 21.2, 7, 4.5, -1.15, -1.65, 0.18),
        (14, 48, 9, 5, -0.9, -1.7, 0.05),
        (13, 57, 12, 7, -1.15, -1.8, 0.21),
        (54, 77, 5.5, 6, -1.1, -0.6, 0.31),
    ),
    (  # Shark's teal sash and the loose white hair beneath his hook.
        (61, 71, 7, 10, -1.8, -0.75, 0.16),
        (40.4, 35.5, 5.8, 3.9, -1.45, -0.75, 0.20),
        (43.0, 37, 3.8, 2.6, -1.15, -0.60, 0.27),
    ),
    (  # Fillet's long apron and the torn side ribbons below the knife.
        (55.5, 7.6, 6, 4.5, -0.7, -0.95, 0.13),
        (53.7, 12.5, 5.5, 4.0, -0.85, -1.1, 0.20),
        (44, 85, 8, 12, -2.3, -1.0, 0.18),
        (32, 77, 6.5, 9, -1.65, -1.25, 0.31),
        (16, 64, 6.5, 4, -1.3, -0.7, 0.09),
    ),
)

# Separate pins for the crouch artwork. A hanging apron or scarf moves to
# a different part of the canvas when the knees fold.
CROUCH_TIPS = (
    (
        (8, 59, 7, 5, -1.1, -0.8, 0.08),
        (64, 54, 5, 3, -0.9, -0.65, 0.21),
        (50.6, 36.7, 3, 4, -0.95, -0.65, 0.16),
        (57.4, 37.2, 3.2, 4, -0.8, -0.55, 0.29),
    ),
    (
        (26, 12, 14, 6, -0.85, -1.8, 0.06),
        (18, 26, 13, 10, -1.0, -2.0, 0.18),
        (53, 86, 7, 9, -1.6, -0.5, 0.30),
    ),
    (
        (25.5, 34.3, 10, 10, -1.5, -2, 0.18),
        (31, 44.7, 8, 8, -1.2, -1.6, 0.26),
        (31.5, 16, 8, 7, -0.8, -1.4, 0.10),
        (10, 65, 10, 11, -1.3, -2.0, 0.18),
        (12, 81, 10, 12, -1.7, -1.65, 0.30),
    ),
    (
        (31, 14, 9, 4.7, -1, -1.25, 0.11),
        (26.8, 19.2, 6, 4.6, -1.05, -1.65, 0.18),
        (51, 89, 6, 8, -1.2, -0.8, 0.24),
    ),
    (
        (37, 29.8, 9, 4.5, -0.65, -1.4, 0.11),
        (29.2, 33.6, 7.4, 6.5, -1.15, -2.2, 0.24),
        (64, 85, 7, 6, -1.0, -0.75, 0.26),
    ),
    (
        (54.8, 9.8, 5.7, 5, -0.8, -1.0, 0.12),
        (53.3, 16.7, 5.1, 4.7, -0.95, -1.25, 0.21),
        (15, 72, 7, 9, -1.55, -1.2, 0.13),
        (12, 82, 5.5, 10, -1.5, -1.0, 0.27),
        (48, 81, 5.5, 6, -1.0, -0.7, 0.31),
    ),
)

# Pose exposures in simulation ticks, including a held lull across the seam.
WIND_HOLDS = (12, 7, 6, 6, 8, 9, 8, 7, 6, 7, 7, 10)


def sampled_wind(character, base, crouching=False):
    """Bake variations into the neutral drawing, preserving untouched ink exactly."""
    w, h = base.size
    y, x = np.mgrid[:h, :w].astype(np.float32)
    u, v = x * 100 / w, y * 100 / h
    source = np.asarray(base.convert("RGBa"))
    original = np.asarray(base)
    tips = []
    for cx, cy, rx, ry, dx, dy, lag in (CROUCH_TIPS if crouching else TIPS)[character]:
        radius = np.sqrt(((u - cx) / rx) ** 2 + ((v - cy) / ry) ** 2)
        weight = np.clip(1 - radius**2, 0, 1) ** 2
        tips.append((weight, dx * w / 100, dy * h / 100, lag))
    drawings = [base]
    for key in range(1, len(WIND_HOLDS)):
        phase = key / len(WIND_HOLDS)
        dx = np.zeros_like(x)
        dy = np.zeros_like(y)
        for weight, travel_x, travel_y, lag in tips:
            # A gust catches the silk, crests, then lets it hang. Offset the
            # different free ends while keeping the entry drawing exact.
            angle = 2 * np.pi * (phase - lag)
            start = -2 * np.pi * lag
            gust = (np.cos(start) - np.cos(angle)) * 0.56
            ripple = (np.sin(2 * angle) - np.sin(2 * start)) * 0.12
            dx += weight * travel_x * (gust + ripple)
            dy += weight * travel_y * (gust - ripple)
        if character == 5 and not crouching:
            # The broad blade rolls a few degrees around the near wrist. Its
            # whole cutting edge shares the same rotation; pin the cuff.
            # The dagger hand answers later with a smaller rise at its tip.
            for grip_x, grip_y, span, slope, amplitude, lag in (
                (24, 55.2, 44, 0.012, -0.033, 0.18),
                (75, 31.5, 16, 1.18, -0.047, 0.31),
            ):
                length = u - grip_x
                distance = np.abs(v - (grip_y + slope * length))
                band = np.clip((7.2 - distance) / 3.0, 0, 1)
                extent = np.clip(length / 4, 0, 1) * np.clip((span - length) / 3, 0, 1)
                theta = (
                    amplitude
                    * (np.cos(2 * np.pi * lag) - np.cos(2 * np.pi * (phase - lag)))
                    / 2
                )
                dx -= band * extent * theta * (v - grip_y) * h / 100
                dy += band * extent * theta * length * w / 100
        moved = (np.abs(dx) + np.abs(dy)) > 0.001
        coords = np.stack((y[moved] - dy[moved], x[moved] - dx[moved]))
        output = original.copy()
        pixels = np.stack(
            [
                map_coordinates(channel, coords, order=1, mode="constant")
                for channel in source.transpose(2, 0, 1)
            ],
            axis=1,
        )
        output[moved] = np.asarray(
            Image.fromarray(pixels[None, :, :], "RGBa").convert("RGBA")
        )[0]
        drawings.append(Image.fromarray(output))
    return drawings
