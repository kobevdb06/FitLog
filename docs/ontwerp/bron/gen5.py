# Ronde 5: de aanpassingen na het eerste gebruik op de telefoon.
#   python gen5.py <map met gen.py tot gen4.py en teken5.py>
import json as _json
import os as _os
import re as _re
import sys as _sys

OUT5 = _sys.argv[1]
exec(open(_os.path.join(OUT5, 'gen4.py'), encoding='utf-8').read())
sheets.clear()
NAMES5 = {}


def by5(name):
    b = [x for f, _, x in sheets if f == name][0]
    return b[b.index('>') + 1:-len('</div>')]


_src = open(_os.path.join(OUT5, 'teken5.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**globals(), **HELP[_sfx]}
    exec(compile(_src, 'teken5.py', 'exec'), _ns)

GROEPEN5 = [
    ('Een workout bewerken en bekijken', ['Bewerk', 'BewerkKleur', 'KleurWiel', 'BewerkSleep', 'WorkoutSleep', 'Routine']),
    ('Zoeken en camera', ['Balk', 'BalkZoek', 'Camera', 'CameraKlaar']),
    ('Voortgang, Meer: trainingen', ['Geschiedenis', 'GeschiedenisZoek', 'Training', 'Week', 'Maand']),
    ('Voortgang, Meer: herstel en gezondheid', ['Herstel', 'HerstelSpier', 'Gezondheid', 'Slaap', 'Stappen', 'Hartslag', 'Rapporten']),
    ("Voortgang, Meer: maten en foto's", ['Maten', 'Maat', 'Fotos', 'FotosKies', 'Vergelijk']),
]
BY5 = {f: b for f, _, b in sheets}
TALL5 = {f: TALL[f] for f in BY5}
