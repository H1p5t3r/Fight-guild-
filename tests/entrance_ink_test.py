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
MOUTH = {'smoke': (1,-279,15,-266), 'fillet': (9,-258,24,-244),
         'tapper': (-1,-271,12,-260), 'hammer': (35,-280,49,-269),
         'anvil': (4,-313,35,-294)}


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
        performances = [(n,'speak','idle',box) for n,box in MOUTH.items()]
        performances.append(('hammer','empty_speak','empty_idle',(29,-274,42,-263)))
        for name, speaking, idle, (left, top, right, bottom) in performances:
            speech = clip(name, speaking)
            neutral = clip(name, idle)[0]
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
        for name in (*MOUTH,'shark'):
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

    def test_staff_travels_through_a_full_turn_and_clears_each_smear(self):
        block = FIGHTERS['tapper']['blocking']
        angles = block['spin_angles']
        self.assertGreater(angles[-1] - min(angles), 360)
        self.assertAlmostEqual(angles[-1] % 360, 319)
        finish, clean = (clip('tapper', k) for k in ('finish', 'finish_clean'))
        accents = [i for i in range(len(finish)) if finish[i] != clean[i]]
        self.assertGreaterEqual(len(accents), 5)
        for i in accents:
            self.assertEqual(finish[i+1], clean[i])
        for name in ('tapper','hammer'):
            catch = FIGHTERS[name]['blocking']['guard_start']
            frames = clip(name,'finish')
            np.testing.assert_allclose(back_foot(name,frames[catch-1]),back_foot(name,frames[catch]),atol=1)

    def test_keep_ups_preserve_the_head_boot_and_mouth_at_every_knee_phase(self):
        name = 'shark'
        neutral = clip(name,'idle')
        def registered(frame):
            result = Image.new('RGBA',(600,410))
            result.paste(ink(name,frame),(285-frame[5],398-frame[6]))
            return result
        first = registered(neutral[0])
        head = (135,94,334,155)
        sole = (188,365,226,399)
        for i,frame in enumerate(neutral):
            base = registered(frame)
            self.assertEqual(base.crop(head).tobytes(),first.crop(head).tobytes())
            self.assertEqual(base.crop(sole).tobytes(),first.crop(sole).tobytes())
            shapes = {base.tobytes()}
            for expression in ('speak','speak_mid','speak_wide'):
                speaking = registered(clip(name,expression)[i])
                self.assertEqual(speaking.getchannel('A').tobytes(),base.getchannel('A').tobytes())
                left,top,right,bottom = ImageChops.difference(speaking.convert('RGB'),base.convert('RGB')).getbbox()
                self.assertTrue(257<=left<right<=274 and 119<=top<bottom<=134,expression)
                shapes.add(speaking.tobytes())
            self.assertEqual(len(shapes),4)
        self.assertGreaterEqual(len(set(neutral)),6)

    def test_shield_stays_lodged_until_the_breakout_and_feet_land_on_guard(self):
        name = 'anvil'
        block = FIGHTERS[name]['blocking']
        floor_x,floor_y = block['floor']
        def shield_tip(frame):
            px,py = frame[5:]
            box = (px+floor_x-6,py+floor_y-34,px+floor_x+6,py+floor_y-5)
            return ink(name,frame).crop(box).tobytes()
        held = shield_tip(clip(name,'walk')[0])
        self.assertGreater(sum(held),0)
        frames = clip(name,'finish')
        for key in ('walk','arrive','idle','speak'):
            for cel in set(clip(name,key)): self.assertEqual(shield_tip(cel),held,key)
        for cel in set(frames[:block['unlodge']]): self.assertEqual(shield_tip(cel),held)
        self.assertNotEqual(shield_tip(frames[block['unlodge']]),held)
        for actor in ('shark','anvil'):
            contact = FIGHTERS[actor]['blocking']['guard_start']
            end = clip(actor,'finish')
            np.testing.assert_allclose(back_foot(actor,end[contact-1]),back_foot(actor,end[contact]),atol=1)

    def test_planted_maul_stays_on_its_mark_through_dialogue_and_reach(self):
        name = 'hammer'
        x,y = FIGHTERS[name]['blocking']['park_floor']
        def base(frame):
            px,py = frame[5:]
            # Inside the steel, clear of its antialiased edge over different boots.
            return ink(name,frame).crop((px+x-22,py+y-36,px+x+22,py+y-5)).tobytes()
        target = base(clip(name,'idle')[0])
        parked = FIGHTERS[name]['blocking']['park']
        frames = clip(name,'arrive')[parked:]+clip(name,'finish')[:36]
        for key in ('idle','speak','throw','empty_idle','empty_speak'):
            frames += clip(name,key)
        for frame in set(frames):
            self.assertEqual(base(frame),target)


if __name__ == '__main__':
    unittest.main()
