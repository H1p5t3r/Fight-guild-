#!/usr/bin/env python3
"""Export the live pre-fight script in recording order, grouped by actor."""
import csv
from entrance_lines import ROOT, dialogue_rows
DIRECTION = {
    'anvil': 'Veteran smith. Size up the work, then the person. Allow a quiet smile.',
    'hammer': 'Measured and practical. Land the dry observation without selling the joke.',
    'smoke': 'Curious and precise. Offer the rival an observation, like an experiment shared.',
    'tapper': 'Warm, grounded publican. Speak across a bar to someone you already know.',
    'shark': 'Economical and level. Keep your attention on the rival as the ball moves.',
    'fillet': 'Low, alert and exact. Let the single knife note do some of the talking.',
}


def export(path):
    rows = [(actor.title(), rival.title(), turn, cue+'.ogg', line, before, after, DIRECTION[actor])
            for cue,actor,rival,turn,line,before,after in dialogue_rows()]
    with path.open('w', newline='', encoding='utf-8-sig') as stream:
        out = csv.writer(stream, lineterminator="\n")
        out.writerow(('Actor', 'Opponent', 'Turn', 'Recording filename', 'Spoken line',
                      'Preceding line', 'Following line', 'Delivery'))
        out.writerows(sorted(rows,key=lambda row:(list(DIRECTION).index(row[0].lower()),row[1],row[2],row[3])))


if __name__ == '__main__':
    export(ROOT/'exports/Project-G-Entrance-Recording-Script.csv')
