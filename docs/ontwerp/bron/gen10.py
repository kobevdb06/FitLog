# Ronde 10: week, maand en jaar op één pagina.
#   python gen10.py <map met gen.py tot gen9.py en teken5.py tot teken10.py>
import os as _os10
import sys as _sys10

OUT10 = _sys10.argv[1]
# Round nine throws its helpers away; keep them, round ten draws with them.
HELP9 = {}
_x9 = "exec(compile(_src9, 'teken9.py', 'exec'), _ns)"
_g9 = open(_os10.path.join(OUT10, 'gen9.py'), encoding='utf-8').read()
assert _g9.count(_x9) == 1
exec(_g9.replace(_x9, _x9 + '; HELP9[_sfx] = _ns'))
sheets.clear()
NAMES10 = {}
_src10 = open(_os10.path.join(OUT10, 'teken10.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**HELP9[_sfx], **globals(), **{k: v for k, v in HELP9[_sfx].items() if k not in ('NAMES10',)}}
    exec(compile(_src10, 'teken10.py', 'exec'), _ns)

GROEPEN10 = [
    ('Eén overzicht', ['Voortgang', 'Week', 'Maand', 'Jaar']),
    ('Meer over het jaar', ['JaarKlaar', 'EersteJaar', 'Start']),
]
BY10 = {f: b for f, _, b in sheets}
TALL10 = {f: TALL[f] for f in BY10}
