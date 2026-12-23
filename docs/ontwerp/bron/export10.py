# Tekent ronde 10 opnieuw: python <tijdelijke kopie van bron>/export10.py <docs/ontwerp/ronde10>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL10 = sys.argv[1]
sys.argv = ['gen10.py', HIER]
exec(open(os.path.join(HIER, 'gen10.py'), encoding='utf-8').read())
os.makedirs(DOEL10, exist_ok=True)


def schrijf10(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP10 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst10, blad10, nr10 = [], '', 85
for groep, namen in GROEPEN10:
    blad10 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr10 += 1
        blad10 += f'<h3>{nr10}. {NAMES10[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Tien{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr10}-{naam}-{thema.lower()}'
            lijst10.append(f'{bestand} {TALL10[f]}')
            schrijf10(os.path.join(DOEL10, bestand + '.html'), KOP10 + BY10[f])
            blad10 += BY10[f]
        blad10 += '</div>\n'
schrijf10(os.path.join(DOEL10, 'index.html'), KOP10 + '<title>FitLog, ronde 10</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 10</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad10 + '</main>')
schrijf10(os.path.join(HIER, 'lijst10.txt'), '\n'.join(lijst10) + '\n')
