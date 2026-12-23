# Ronde 8: katrollen op kabels en machines.
#   python gen8.py <map met gen.py tot gen7.py en teken5.py tot teken8.py>
import os as _os8
import sys as _sys8

OUT8 = _sys8.argv[1]
# Round seven throws its helpers away; keep them, round eight draws with them.
HELP7 = {}
_x7 = "exec(compile(_src7, 'teken7.py', 'exec'), _ns)"
_g7 = open(_os8.path.join(OUT8, 'gen7.py'), encoding='utf-8').read()
assert _g7.count(_x7) == 1
exec(_g7.replace(_x7, _x7 + '; HELP7[_sfx] = _ns'))
sheets.clear()
NAMES8 = {}
_src8 = open(_os8.path.join(OUT8, 'teken8.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**HELP7[_sfx], **globals(), **{k: v for k, v in HELP7[_sfx].items() if k not in ('NAMES8',)}}
    exec(compile(_src8, 'teken8.py', 'exec'), _ns)

GROEPEN8 = [
    ('Tijdens de training', ['Training', 'Kiezen', 'AnderToestel', 'Eerdere']),
    ('Instellen en terugkijken', ['Instellingen', 'Geschiedenis']),
]
BY8 = {f: b for f, _, b in sheets}
TALL8 = {f: TALL[f] for f in BY8}
