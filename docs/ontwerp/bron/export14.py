# Tekent ronde 14 opnieuw: python <tijdelijke kopie van bron>/export14.py <docs/ontwerp/ronde14>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL14 = sys.argv[1]
sys.argv = ['gen14.py', HIER]
exec(open(os.path.join(HIER, 'gen14.py'), encoding='utf-8').read())
os.makedirs(DOEL14, exist_ok=True)


def schrijf14(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP14 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst14, blad14, nr14 = [], '', 113
for groep, namen in GROEPEN14:
    blad14 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr14 += 1
        blad14 += f'<h3>{nr14}. {NAMES14[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Veertien{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr14}-{naam}-{thema.lower()}'
            lijst14.append(f'{bestand} {TALL14[f]}')
            schrijf14(os.path.join(DOEL14, bestand + '.html'), KOP14 + BY14[f])
            blad14 += BY14[f]
        blad14 += '</div>\n'
schrijf14(os.path.join(DOEL14, 'index.html'), KOP14 + '<title>FitLog, ronde 14</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 14</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad14 + '</main>')
schrijf14(os.path.join(HIER, 'lijst14.txt'), '\n'.join(lijst14) + '\n')
