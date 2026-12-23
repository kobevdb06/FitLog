# Ronde 9: je toestellen per oefening.
#   python gen9.py <map met gen.py tot gen8.py en teken5.py tot teken9.py>
import os as _os9
import sys as _sys9

OUT9 = _sys9.argv[1]
# Round eight throws its helpers away; keep them, round nine draws with them.
HELP8 = {}
_x8 = "exec(compile(_src8, 'teken8.py', 'exec'), _ns)"
_g8 = open(_os9.path.join(OUT9, 'gen8.py'), encoding='utf-8').read()
assert _g8.count(_x8) == 1
exec(_g8.replace(_x8, _x8 + '; HELP8[_sfx] = _ns'))
sheets.clear()
NAMES9 = {}
_src9 = open(_os9.path.join(OUT9, 'teken9.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**HELP8[_sfx], **globals(), **{k: v for k, v in HELP8[_sfx].items() if k not in ('NAMES9',)}}
    exec(compile(_src9, 'teken9.py', 'exec'), _ns)

GROEPEN9 = [
    ('Tijdens de training', ['Training', 'Kiezen', 'NieuwToestel', 'AnderToestel', 'Machine']),
    ('Bij de oefening en later', ['Oefening', 'Geschiedenis']),
]
BY9 = {f: b for f, _, b in sheets}
TALL9 = {f: TALL[f] for f in BY9}
