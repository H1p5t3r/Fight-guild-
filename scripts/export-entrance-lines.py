#!/usr/bin/env python3
"""Export the live pre-fight script in recording order, grouped by actor."""
import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DIRECTION = {
    'anvil': 'Veteran smith. Size up the work, then the person. Allow a quiet smile.',
    'hammer': 'Measured and practical. Land the dry observation without selling the joke.',
    'smoke': 'Curious and precise. Offer the rival an observation, like an experiment shared.',
    'tapper': 'Warm, grounded publican. Speak across a bar to someone you already know.',
    'shark': 'Economical and level. Keep your attention on the rival as the ball moves.',
    'fillet': 'Low, alert and exact. Let the single knife note do some of the talking.',
}


def export(path):
    lines = json.loads((ROOT/'godot/data/entrance_dialogue.json').read_text())
    rows = []
    for pair, takes in lines.items():
        players = pair.split('-')
        for variant, exchange in zip('ab', takes):
            for side, line in enumerate(exchange):
                speaker, rival = players[side], players[1-side]
                rows.append((speaker.title(), rival.title(), 'Opening' if side == 0 else 'Reply',
                             f'{pair}-{variant}-p{side+1}.ogg', line, exchange[1-side],
                             1.19 if side == 0 else 0.48, DIRECTION[speaker]))
    with path.open('w', newline='', encoding='utf-8-sig') as stream:
        out = csv.writer(stream, lineterminator="\n")
        out.writerow(('Actor', 'Opponent', 'Turn', 'Recording filename', 'Spoken line',
                      'Other half of exchange', 'Start in shot (seconds)', 'Delivery'))
        out.writerows(sorted(rows,key=lambda row:(list(DIRECTION).index(row[0].lower()),row[1],row[2],row[3])))


if __name__ == '__main__':
    export(ROOT/'exports/Project-G-Entrance-Recording-Script.csv')
