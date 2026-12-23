# Ronde 11: vastlopen beter herkennen, met een voorstel.
#   python gen11.py <map met gen.py tot gen10.py en teken5.py tot teken11.py>
import os as _os11
import sys as _sys11

OUT11 = _sys11.argv[1]
# Round ten throws its helpers away; keep them, round eleven draws with them.
HELP10 = {}
_x10 = "exec(compile(_src10, 'teken10.py', 'exec'), _ns)"
_g10 = open(_os11.path.join(OUT11, 'gen10.py'), encoding='utf-8').read()
assert _g10.count(_x10) == 1
exec(_g10.replace(_x10, _x10 + '; HELP10[_sfx] = _ns'))
sheets.clear()
NAMES11 = {}
_src11 = open(_os11.path.join(OUT11, 'teken11.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**HELP10[_sfx], **globals(), **{k: v for k, v in HELP10[_sfx].items() if k not in ('NAMES11',)}}
    exec(compile(_src11, 'teken11.py', 'exec'), _ns)

GROEPEN11 = [
    ('Herkennen en voorstellen', ['Voortgang', 'Stil', 'Zakt', 'Cijfers', 'Voorstellen']),
    ('Wat je ermee doet', ['Bezig', 'Training', 'Gelijk', 'Hielp']),
]
BY11 = {f: b for f, _, b in sheets}
TALL11 = {f: TALL[f] for f in BY11}
