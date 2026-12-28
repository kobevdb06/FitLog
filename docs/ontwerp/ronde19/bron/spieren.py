# Haalt uit de oefeningenlijst van de app welke spieren elke beweging laat oplichten: de hoofdspier vol, de andere zacht.
#   python spieren.py       (schrijft spieren.js; oefeningen.json zegt welke beweging bij welke oefening hoort)
import json
import os

HIER = os.path.dirname(os.path.abspath(__file__))
NAAM = {'bilspieren': 'bil', 'kuiten': 'kuit'}
lijst = json.load(open(os.path.join(HIER, 'oefeningen.json'), encoding='utf-8'))
alle = {e['name']: e for e in json.load(open(os.path.join(HIER, '..', '..', '..', '..', 'assets', 'data', 'exercises.json'), encoding='utf-8'))['exercises']}
uit = {}
for beweging, naam in lijst.items():
    e = alle[naam]
    uit[beweging] = {**{NAAM.get(m, m): .4 for m in e['secondary_muscles']}, NAAM.get(e['primary_muscle'], e['primary_muscle']): 1}
with open(os.path.join(HIER, 'spieren.js'), 'w', encoding='utf-8', newline='\n') as f:
    f.write('// Gemaakt door spieren.py uit assets/data/exercises.json.\n')
    f.write('globalThis.FitSpieren = ' + json.dumps(uit, ensure_ascii=False) + ';\n')
print(len(uit), sorted({m for u in uit.values() for m in u}))
