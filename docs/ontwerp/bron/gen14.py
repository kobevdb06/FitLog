# Ronde 14: een dropset hangt aan de set erboven, tot falen is RPE 10, en cardio per toestel.
#   python gen14.py <map met gen.py tot gen13.py en teken5.py tot teken14.py>
import os as _os14
import sys as _sys14

OUT14 = _sys14.argv[1]
# Round thirteen throws its helpers away; keep them, round fourteen draws with them.
HELP13 = {}
_x13 = "exec(compile(_src13, 'teken13.py', 'exec'), _ns)"
_g13 = open(_os14.path.join(OUT14, 'gen13.py'), encoding='utf-8').read()
assert _g13.count(_x13) == 1
exec(_g13.replace(_x13, _x13 + '; HELP13[_sfx] = _ns'))
sheets.clear()
NAMES14 = {}
_src14 = open(_os14.path.join(OUT14, 'teken14.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**HELP13[_sfx], **globals(), **{k: v for k, v in HELP13[_sfx].items() if k not in ('NAMES14',)}}
    exec(compile(_src14, 'teken14.py', 'exec'), _ns)

GROEPEN14 = [
    ('Een drop hangt aan zijn set', ['Training', 'Afgevinkt', 'Meer', 'Kiezen']),
    ('Tot falen, en later', ['Falen', 'FalenDrop', 'Geschiedenis']),
    ('Cardio, de eerste keer', ['CardioLeeg', 'CardioKiezen', 'CardioWaarden', 'CardioEigen', 'CardioIcoon']),
    ('Cardio, beginnen', ['Cardio', 'CardioStartVrij', 'CardioStart', 'CardioStartAfstand', 'CardioStartEigen']),
    ('Cardio, bezig', ['CardioBezigVrij', 'CardioBezig', 'CardioBezigAfstand', 'CardioPauze']),
    ('Cardio, de grafiek', ['CardioBezigEigen', 'CardioVerloop']),
    ('Cardio, stoppen en opslaan', ['CardioEinde', 'CardioNa']),
    ('Cardio, de coach', ['CardioPrompts', 'CardioPrompt']),
    ('Cardio, achteraf', ['CardioKlaar', 'CardioVoortgang']),
]
BY14 = {f: b for f, _, b in sheets}
TALL14 = {f: TALL[f] for f in BY14}
