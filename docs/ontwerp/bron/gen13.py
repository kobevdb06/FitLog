# Ronde 13: alles beweegt op dezelfde manier.
#   python gen13.py <map met gen.py tot gen12.py en teken5.py tot teken13.py>
import os as _os13
import sys as _sys13

OUT13 = _sys13.argv[1]
# Round twelve throws its helpers away; keep them, round thirteen draws with them.
HELP12 = {}
_x12 = "exec(compile(_src12, 'teken12.py', 'exec'), _ns)"
_g12 = open(_os13.path.join(OUT13, 'gen12.py'), encoding='utf-8').read()
assert _g12.count(_x12) == 1
exec(_g12.replace(_x12, _x12 + '; HELP12[_sfx] = _ns'))
sheets.clear()
NAMES13, STYLE13 = {}, {}
_src13 = open(_os13.path.join(OUT13, 'teken13.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**HELP12[_sfx], **globals(), **{k: v for k, v in HELP12[_sfx].items() if k not in ('NAMES13',)}}
    exec(compile(_src13, 'teken13.py', 'exec'), _ns)

GROEPEN13 = [
    ('Zo beweegt FitLog', ['Pagina', 'Deel', 'Rij', 'Klein']),
]
BY13 = {f: b for f, _, b in sheets}
TALL13 = {f: TALL[f] for f in BY13}
