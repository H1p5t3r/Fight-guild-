"""The ordered turns and stable recording IDs used by the native match entrance."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TURNS = ('Opening', 'Reply', 'Rejoinder')
ENDINGS = ('p1', 'p2', 'p1-return')


def dialogue_rows():
    dialogue = json.loads((ROOT/'godot/data/entrance_dialogue.json').read_text())
    for pair, takes in dialogue.items():
        fighters = pair.split('-')
        for variant, exchange in zip('ab', takes):
            for turn, sentence in enumerate(exchange):
                side = turn % 2
                yield (f'{pair}-{variant}-{ENDINGS[turn]}', fighters[side], fighters[1-side],
                       TURNS[turn], sentence, exchange[turn-1] if turn else '',
                       exchange[turn+1] if turn+1 < len(exchange) else '')
