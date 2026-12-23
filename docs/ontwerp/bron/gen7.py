# Ronde 7: een poging op een record.
#   python gen7.py <map met gen.py tot gen6.py en teken5.py tot teken7.py>
import os as _os7
import sys as _sys7

OUT7 = _sys7.argv[1]
# Rounds five and six throw their helpers away; keep them, round seven draws with them.
HELP5, HELP6 = {}, {}


def _met(bestand, tekst, erbij):
    bron = open(_os7.path.join(OUT7, bestand), encoding='utf-8').read()
    assert bron.count(tekst) == 1
    return bron.replace(tekst, erbij)


_x5 = "exec(compile(_src, 'teken5.py', 'exec'), _ns)"
_g5 = _met('gen5.py', _x5, _x5 + '; HELP5[_sfx] = _ns')
_x6 = "exec(compile(_src6, 'teken6.py', 'exec'), _ns)"
_g6 = _met('gen6.py', _x6, _x6 + '; HELP6[_sfx] = _ns')
_r5 = "open(_os6.path.join(OUT6, 'gen5.py'), encoding='utf-8').read()"
assert _g6.count(_r5) == 1
exec(_g6.replace(_r5, '_g5'))
sheets.clear()
NAMES7 = {}
_src7 = open(_os7.path.join(OUT7, 'teken7.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**globals(), **HELP5[_sfx], **HELP6[_sfx]}
    exec(compile(_src7, 'teken7.py', 'exec'), _ns)

GROEPEN7 = [
    ('Tijdens de training', ['Opwarmen', 'Poging', 'NietGehaald', 'Gehaald', 'SetsVoorReps']),
    ('Achteraf', ['Wijzigen', 'Geschiedenis']),
]
BY7 = {f: b for f, _, b in sheets}
TALL7 = {f: TALL[f] for f in BY7}
