# Ronde 16: de geschiedenis van een oefening, in kolommen, en nergens nog een @ voor de RPE.
#   python gen16.py <map met gen.py tot gen15.py en teken5.py tot teken16.py>
import os as _os16
import sys as _sys16

OUT16 = _sys16.argv[1]
# Round fifteen throws its helpers away; keep them, round sixteen draws with them.
HELP15 = {}
_x15 = "exec(compile(_src15, 'teken15.py', 'exec'), _ns)"
_g15 = open(_os16.path.join(OUT16, 'gen15.py'), encoding='utf-8').read()
assert _g15.count(_x15) == 1
exec(_g15.replace(_x15, _x15 + '; HELP15[_sfx] = _ns'))
sheets.clear()
NAMES16 = {}
_src16 = open(_os16.path.join(OUT16, 'teken16.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**HELP15[_sfx], **globals(), **{k: v for k, v in HELP15[_sfx].items() if k != 'NAMES16'}}
    exec(compile(_src16, 'teken16.py', 'exec'), _ns)

GROEPEN16 = [
    ('De geschiedenis van een oefening', ['Lijst', 'Alles', 'ZonderRpe', 'Tijd']),
    ('Een oude training', ['Training']),
]
BY16 = {f: b for f, _, b in sheets}
TALL16 = {f: TALL[f] for f in BY16}
