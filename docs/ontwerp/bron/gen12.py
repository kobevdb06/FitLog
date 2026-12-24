# Ronde 12: de training van vandaag als widget.
#   python gen12.py <map met gen.py tot gen11.py en teken5.py tot teken12.py>
import os as _os12
import sys as _sys12

OUT12 = _sys12.argv[1]
# Round eleven throws its helpers away; keep them, round twelve draws with them.
HELP11 = {}
_x11 = "exec(compile(_src11, 'teken11.py', 'exec'), _ns)"
_g11 = open(_os12.path.join(OUT12, 'gen11.py'), encoding='utf-8').read()
assert _g11.count(_x11) == 1
exec(_g11.replace(_x11, _x11 + '; HELP11[_sfx] = _ns'))
sheets.clear()
NAMES12 = {}
_src12 = open(_os12.path.join(OUT12, 'teken12.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**HELP11[_sfx], **globals(), **{k: v for k, v in HELP11[_sfx].items() if k not in ('NAMES12',)}}
    exec(compile(_src12, 'teken12.py', 'exec'), _ns)

GROEPEN12 = [
    ('Op je startscherm', ['Vandaag', 'Bezig', 'Klaar', 'Rust']),
    ('Andere gevallen', ['Pincode', 'Klein', 'Groot', 'Anders']),
]
BY12 = {f: b for f, _, b in sheets}
TALL12 = {f: TALL[f] for f in BY12}
