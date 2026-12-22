# Ronde 6: toevoegen en afronden, verplaatsen, en de meldingen.
#   python gen6.py <map met gen.py tot gen5.py, teken5.py en teken6.py>
import os as _os6
import sys as _sys6

OUT6 = _sys6.argv[1]
exec(open(_os6.path.join(OUT6, 'gen5.py'), encoding='utf-8').read())
BY5 = {f: b for f, _, b in sheets}
sheets.clear()
NAMES6, STYLE6 = {}, {}
_src6 = open(_os6.path.join(OUT6, 'teken6.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**globals(), **HELP[_sfx]}
    exec(compile(_src6, 'teken6.py', 'exec'), _ns)
for _f, _css in STYLE6.items():
    _p = _os6.path.join(OUT6, 'project', _f) if _os6.path.exists(_os6.path.join(OUT6, 'project', _f)) else _os6.path.join(OUT6, _f)
    _t = open(_p, encoding='utf-8').read()
    assert _t.count('body{margin:0}') == 1
    open(_p, 'w', encoding='utf-8', newline='\n').write(_t.replace('body{margin:0}', 'body{margin:0}\n' + _css))

GROEPEN6 = [
    ('Toevoegen en afronden', ['Toevoegen', 'ToevoegenBoven', 'Afronden', 'AfrondenLeeg']),
    ('Een oefening verplaatsen', ['SleepBeweging', 'Sleep1', 'Sleep2', 'Sleep3']),
    ('Meldingen', ['MeldingSoorten', 'MeldingWeg', 'MeldingRecord', 'MeldingGoed', 'MeldingFout', 'FoutBijVeld']),
]
BY6 = {f: b for f, _, b in sheets}
TALL6 = {f: TALL[f] for f in BY6}
