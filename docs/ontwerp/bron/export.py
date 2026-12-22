# Tekent het goedgekeurde ontwerp (ronde 4) opnieuw.
#
# Kopieer de map docs/ontwerp/bron eerst naar een tijdelijke map: de scripts
# schrijven hulpbestanden naast zichzelf. Daarna:
#
#   python <tijdelijke map>/export.py <pad naar docs/ontwerp>
#
# Dat vernieuwt index.html en schermen/*.html. De png's maak je daarna met een
# browser zonder venster; lijst.txt geeft per scherm de naam en de hoogte.
import json
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL = sys.argv[1]
sys.argv = ['gen4.py', HIER]
exec(open(os.path.join(HIER, 'gen4.py'), encoding='utf-8').read())


def slug(naam):
    return re.sub('(?<!^)(?=[A-Z])', '-', naam).lower()


def schrijf(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
GROEPEN = ['Hoofdschermen', 'Coach', 'Extra schermen']
SCHERMEN = os.path.join(DOEL, 'schermen')
os.makedirs(SCHERMEN, exist_ok=True)

lijst, blad, nummer = [], '', 0
for groep, namen in zip(GROEPEN, ORDER):
    blad += f'<h2>{groep}</h2>\n'
    for k in namen:
        nummer += 1
        blad += f'<h3>{nummer:02d}. {NAMES.get(k, k)}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            html = by[f'Rond{thema}{k}.dc.html']
            hoogte = re.search(r'width: 360px; height: (\d+)px', html)[1]
            bestand = f'{nummer:02d}-{slug(k)}-{thema.lower()}'
            lijst.append(f'{bestand} {hoogte}')
            schrijf(os.path.join(SCHERMEN, bestand + '.html'), KOP + html)
            blad += html
        blad += '</div>\n'

schrijf(
    os.path.join(DOEL, 'index.html'),
    KOP
    + '<title>FitLog, visuele update</title>'
    + '<style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}'
    + '.paar{display:flex;gap:24px;align-items:flex-start}'
    + 'h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style>'
    + '<main><h1>FitLog, visuele update (ronde 4)</h1>'
    + '<p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. '
    + 'De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n'
    + blad
    + '</main>',
)
schrijf(os.path.join(HIER, 'lijst.txt'), '\n'.join(lijst) + '\n')
print(len(lijst), 'schermen')
