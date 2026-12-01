"""Check the shipped pitch atlases in actor coordinates, including packed pivots."""
import json
import unittest
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops

GAME = Path(__file__).resolve().parents[1] / 'godot'
FIGHTERS = json.loads((GAME / 'data/pitch_entrances.json').read_text())['fighters']
# Bounds of the painted lip area relative to the actor's ground mark. Include
# antialiasing from the one downsample between the source sheet and pitch art.
MOUTH = {'smoke': (1, -279, 15, -266), 'fillet': (9, -258, 24, -244)}


@lru_cache(None)
def page(name, index):
    with Image.open(GAME / f'assets/entrances/pitch/{name}-{index:02d}.webp') as sheet:
        return sheet.convert('RGBA')


def clip(name, motion):
    info = FIGHTERS[name]
    start, duration = info['clips'][motion]
    return [tuple(f) for f in info['frames'][start:start + duration]]


def ink(name, frame):
    index, x, y, w, h = frame[:5]
    return page(name, index).crop((x, y, x + w, y + h))


def back_foot(name, frame):
    y, x = np.nonzero(np.asarray(ink(name, frame).getchannel('A')) > 160)
    back = (x < x.min() + .42 * np.ptp(x)) & (y > y.max() - .15 * np.ptp(y))
    floor = y[back].max()
    center = np.median(x[back & (y >= floor - 5)])
    return np.array([center - frame[5], floor - frame[6]])


class EntranceInkTest(unittest.TestCase):
    def test_talking_only_changes_the_painted_mouth(self):
        for name, (left, top, right, bottom) in MOUTH.items():
            speech = clip(name, 'speak')
            neutral = clip(name, 'idle')[0]
            self.assertEqual((speech[0], speech[-1]), (neutral, neutral), name)
            base = ink(name, neutral)
            expressions = set()
            for frame in set(speech):
                with self.subTest(name=name, frame=frame[:3]):
                    self.assertEqual(frame[3:], neutral[3:])
                    cel = ink(name, frame)
                    self.assertEqual(cel.getchannel('A').tobytes(), base.getchannel('A').tobytes())
                    delta = ImageChops.difference(cel.convert('RGB'), base.convert('RGB'))
                    bounds = delta.getbbox()
                    if bounds:
                        x, y, r, b = bounds
                        self.assertTrue(left <= x - frame[5] < r - frame[5] <= right)
                        self.assertTrue(top <= y - frame[6] < b - frame[6] <= bottom)
                        self.assertGreater(max(band[1] for band in delta.getextrema()), 25)
                    expressions.add(cel.tobytes())
            self.assertEqual(len(expressions), 4, name)

    def test_guard_uses_the_registered_native_pose(self):
        for name in MOUTH:
            finish = clip(name, 'finish')
            start = FIGHTERS[name]['blocking']['guard_start']
            neutral = clip(name, 'guard')[0]
            self.assertGreaterEqual(len(finish) - start, 9, name)
            self.assertNotEqual(finish[start - 1], neutral, name)
            self.assertEqual(set(finish[start:]), {neutral}, name)
        neutral = clip('fillet', 'guard')[0]
        start = FIGHTERS['fillet']['blocking']['guard_start']
        for frame in set(clip('fillet', 'finish')[start - 22:]):
            np.testing.assert_allclose(back_foot('fillet', frame), back_foot('fillet', neutral), atol=1)


if __name__ == '__main__':
    unittest.main()
