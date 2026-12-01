"""Authoring rules must reject excess/ambiguous hurt regions before compilation."""
import copy
import importlib.util
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('combat_data', ROOT / 'scripts/generate-combat-data.py')
generator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(generator)


class HurtboxContract(unittest.TestCase):
    def setUp(self):
        self.pose = {'hurt': {'head': [2, 0, 8, 6], 'legs': [0, 20, 10, 40], 'torsoArms': [-2, 5, 12, 24]}}

    def test_three_roles_have_stable_native_order(self):
        self.assertEqual(generator.hurt_rectangles(self.pose, 'test'), [[0, 20, 10, 40], [-2, 5, 12, 24], [2, 0, 8, 6]])

    def test_one_described_extension_is_optional(self):
        self.pose['hurt']['extension'] = [10, 10, 25, 16]
        with self.assertRaisesRegex(ValueError, 'describe'):
            generator.hurt_rectangles(self.pose, 'test')
        self.pose['extensionFor'] = 'extended punching arm'
        self.assertEqual(len(generator.hurt_rectangles(self.pose, 'test')), 4)

    def test_fifth_box_is_rejected_instead_of_dropped(self):
        self.pose['hurt'].update(extension=[10, 10, 25, 16], secondExtension=[-10, 10, 0, 16])
        self.pose['extensionFor'] = 'outstretched arms'
        with self.assertRaisesRegex(ValueError, '4 maximum'):
            generator.hurt_rectangles(self.pose, 'test')

    def test_three_boxes_cannot_omit_a_required_body_region(self):
        del self.pose['hurt']['head']
        self.pose['hurt']['extension'] = [10, 10, 25, 16]
        self.pose['extensionFor'] = 'punching arm'
        with self.assertRaisesRegex(ValueError, 'head'):
            generator.hurt_rectangles(self.pose, 'test')

    def test_every_authored_pose_follows_the_contract(self):
        data = json.loads((ROOT / 'godot/data/fighter_collision.json').read_text())
        counts = []
        for fighter in data['fighters']:
            for phase, poses in fighter['poses'].items():
                for index, pose in enumerate(poses):
                    counts.append(len(generator.hurt_rectangles(copy.deepcopy(pose), f"{fighter['name']} {phase} {index}")))
        self.assertEqual(len(counts), 1431)  # Includes the stat-timed super action/capture bank.
        self.assertEqual(set(counts), {3, 4})


class KitWorkshopRevision(unittest.TestCase):
    def test_roster_air_dashes(self):
        data = ROOT / 'godot/data'
        workshop = data / 'workshop'
        previous = json.loads((workshop / '2026-12-01-fillet-shark/ProjectG-Fillet-Shark.json').read_text())
        current = json.loads((workshop / '2026-12-01-air-dashes/ProjectG-Air-Dashes.json').read_text())
        defaults = json.loads((data / 'starter_moves.json').read_text())
        profiles = {
            'Anvil': (16, 800, 5, 12, 600, 4),
            'Hammer': (12, 2300, 7, 8, 1300, 6),
            'Smoke': (16, 2759, 7, 10, 1200, 7),
            'Tapper': (16, 2759, 7, 8, 1000, 7),
            'Shark': (8, 3200, 6, 4, 1900, 5),
            'Fillet': (8, 3200, 6, 4, 1900, 5),
        }
        fields = ('airDashPauseFrames', 'airDashSpeed', 'airDashFrames',
                  'airBackdashPauseFrames', 'airBackdashSpeed', 'airBackdashFrames')
        for old, new, starter in zip(previous['characters'], current['characters'], defaults['characters']):
            expected = dict(zip(fields, profiles[new['name']]))
            expected.update(airDashEnabled=1, airBackdashEnabled=1, airDashUses=1, airDashStyle=1, airBackdashStyle=1)
            old['movement'].update(expected)
            self.assertEqual(old, new)
            self.assertEqual({k: starter['movement'][k] for k in expected}, expected)

    def test_fillet_and_shark_preserve_other_workshop_edits(self):
        workshop = ROOT / 'godot/data/workshop'
        old = json.loads((workshop / '2026-11-29-movement/FightGuild-Movement.json').read_text())['characters']
        new = json.loads((workshop / '2026-12-01-fillet-shark/ProjectG-Fillet-Shark.json').read_text())['characters']
        expected = copy.deepcopy(old)
        expected[4]['moves'][15] = new[4]['moves'][15]
        self.assertEqual(expected[4]['moves'][15]['actionType'], 17)
        fillet = expected[5]
        fillet['extensions']['params']['bleedBlockPercent'] = 50
        for move in fillet['moves']:
            routes = move.get('extensions', {}).get('routes', {}).get('special', [])
            if move['enabled'] and move['category'] in (0, 1) and move['specialCancel'] and 14 in routes:
                routes.append(28)
        for slot in [28, 29, 30, 35, 36]:
            self.assertFalse(old[5]['moves'][slot]['enabled'])
            fillet['moves'][slot] = new[5]['moves'][slot]
        for slot in [45, 46]:
            fillet['moves'][slot]['damage'] = 80
        self.assertEqual(expected, new)


if __name__ == '__main__':
    unittest.main()
