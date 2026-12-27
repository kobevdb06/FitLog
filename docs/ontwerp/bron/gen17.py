# Ronde 17: de overige schermen waar getallen nog in een zin stonden, in kolommen.
#   python gen17.py <map met gen.py tot gen16.py en teken5.py tot teken17.py>
import os as _os17
import sys as _sys17

OUT17 = _sys17.argv[1]
# Round sixteen throws its helpers away; keep them, round seventeen draws with them.
HELP16 = {}
_x16 = "exec(compile(_src16, 'teken16.py', 'exec'), _ns)"
_g16 = open(_os17.path.join(OUT17, 'gen16.py'), encoding='utf-8').read()
assert _g16.count(_x16) == 1
exec(_g16.replace(_x16, _x16 + '; HELP16[_sfx] = _ns'))
sheets.clear()
NAMES17 = {}
_src17 = open(_os17.path.join(OUT17, 'teken17.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**HELP16[_sfx], **globals(), **{k: v for k, v in HELP16[_sfx].items() if k != 'NAMES17'}}
    exec(compile(_src17, 'teken17.py', 'exec'), _ns)

GROEPEN17 = [
    ('Sets in kolommen', ['Routine', 'Opwarmen', 'Coach', 'Sessie']),
    ('Lijsten in kolommen', ['Records', 'RecordsSoort', 'Cardio']),
]
BY17 = {f: b for f, _, b in sheets}
TALL17 = {f: TALL[f] for f in BY17}
