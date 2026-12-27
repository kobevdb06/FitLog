# Ronde 15: de meldingen buiten de app: rust voorbij, cardio, en alles op een plek in de instellingen.
#   python gen15.py <map met gen.py tot gen14.py en teken5.py tot teken15.py>
import os as _os15
import sys as _sys15

OUT15 = _sys15.argv[1]
# Round fourteen throws its helpers away; keep them, round fifteen draws with them.
HELP14 = {}
_x14 = "exec(compile(_src14, 'teken14.py', 'exec'), _ns)"
_g14 = open(_os15.path.join(OUT15, 'gen14.py'), encoding='utf-8').read()
assert _g14.count(_x14) == 1
exec(_g14.replace(_x14, _x14 + '; HELP14[_sfx] = _ns'))
sheets.clear()
NAMES15 = {}
_src15 = open(_os15.path.join(OUT15, 'teken15.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**HELP14[_sfx], **globals(), **{k: v for k, v in HELP14[_sfx].items() if k not in ('NAMES15',)}}
    exec(compile(_src15, 'teken15.py', 'exec'), _ns)

GROEPEN15 = [
    ('Rust voorbij', ['Rust', 'RustSlot', 'RustGeen']),
    ('Cardio', ['Cardio', 'CardioAfstand', 'CardioPauze', 'CardioDoel']),
    ('Instellingen', ['Meldingen', 'MeldingenUit']),
]
BY15 = {f: b for f, _, b in sheets}
TALL15 = {f: TALL[f] for f in BY15}
