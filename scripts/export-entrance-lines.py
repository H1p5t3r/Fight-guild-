#!/usr/bin/env python3
"""Export the live pre-fight script in recording order, grouped by fighter, followed by the announcer calls."""
import csv
import json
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
    rows = [(actor.title(), rival.title(), turn, cue+'.mp4', line, before, after, DIRECTION[actor])
            for cue,actor,rival,turn,line,before,after in dialogue_rows()]
    rows.sort(key=lambda row:(list(DIRECTION).index(row[0].lower()),row[1],row[2],row[3]))
    ceremony = json.loads((ROOT/'godot/data/match_ceremony.json').read_text())
    opening, names = ceremony['opening']
    rounds = [line.replace('1st','First').replace('2nd','Second')+'!' for line in ceremony['roundCalls']]
    release = ceremony['releaseCall']
    calls = [('stands', opening, '', names), ('guilds', names, opening, 'Scrum call')]
    calls.extend((f'round-{n}', line, names, release) for n,line in enumerate(rounds,1))
    calls.append(('release', release, 'Scrum call', ''))
    for cue, line, before, after in calls:
        rows.append(('Announcer', '', 'Countdown', f'announcer-{cue}.mp4', line, before, after,
                     'Stadium address. Give each call a clear finish.'))
    with path.open('w', newline='', encoding='utf-8-sig') as stream:
        out = csv.writer(stream, lineterminator="\n")
        out.writerow(('Actor', 'Opponent', 'Turn', 'Suggested MP4 filename', 'Line',
                      'Preceding line', 'Following line', 'Delivery'))
        out.writerows(rows)


if __name__ == '__main__':
    export(ROOT/'exports/Project-G-Entrance-Recording-Script.csv')
