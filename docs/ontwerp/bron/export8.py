# Tekent ronde 8 opnieuw: python <tijdelijke kopie van bron>/export8.py <docs/ontwerp/ronde8>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL8 = sys.argv[1]
sys.argv = ['gen8.py', HIER]
exec(open(os.path.join(HIER, 'gen8.py'), encoding='utf-8').read())
os.makedirs(DOEL8, exist_ok=True)


def schrijf8(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP8 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst8, blad8, nr8 = [], '', 72
for groep, namen in GROEPEN8:
    blad8 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr8 += 1
        blad8 += f'<h3>{nr8}. {NAMES8[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Acht{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr8}-{naam}-{thema.lower()}'
            lijst8.append(f'{bestand} {TALL8[f]}')
            schrijf8(os.path.join(DOEL8, bestand + '.html'), KOP8 + BY8[f])
            blad8 += BY8[f]
        blad8 += '</div>\n'
schrijf8(os.path.join(DOEL8, 'index.html'), KOP8 + '<title>FitLog, ronde 8</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 8</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad8 + '</main>')
schrijf8(os.path.join(HIER, 'lijst8.txt'), '\n'.join(lijst8) + '\n')
