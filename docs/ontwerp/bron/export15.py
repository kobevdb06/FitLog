# Tekent ronde 15 opnieuw: python <tijdelijke kopie van bron>/export15.py <docs/ontwerp/ronde15>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL15 = sys.argv[1]
sys.argv = ['gen15.py', HIER]
exec(open(os.path.join(HIER, 'gen15.py'), encoding='utf-8').read())
os.makedirs(DOEL15, exist_ok=True)


def schrijf15(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP15 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst15, blad15, nr15 = [], '', 142
for groep, namen in GROEPEN15:
    blad15 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr15 += 1
        blad15 += f'<h3>{nr15}. {NAMES15[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Vijftien{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr15}-{naam}-{thema.lower()}'
            lijst15.append(f'{bestand} {TALL15[f]}')
            schrijf15(os.path.join(DOEL15, bestand + '.html'), KOP15 + BY15[f])
            blad15 += BY15[f]
        blad15 += '</div>\n'
schrijf15(os.path.join(DOEL15, 'index.html'), KOP15 + '<title>FitLog, ronde 15</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 15</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad15 + '</main>')
schrijf15(os.path.join(HIER, 'lijst15.txt'), '\n'.join(lijst15) + '\n')
