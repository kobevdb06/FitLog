# Tekent ronde 7 opnieuw: python <tijdelijke kopie van bron>/export7.py <docs/ontwerp/ronde7>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL7 = sys.argv[1]
sys.argv = ['gen7.py', HIER]
exec(open(os.path.join(HIER, 'gen7.py'), encoding='utf-8').read())
os.makedirs(DOEL7, exist_ok=True)


def schrijf7(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP7 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst7, blad7, nr7 = [], '', 65
for groep, namen in GROEPEN7:
    blad7 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr7 += 1
        blad7 += f'<h3>{nr7}. {NAMES7[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Zeven{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr7}-{naam}-{thema.lower()}'
            lijst7.append(f'{bestand} {TALL7[f]}')
            schrijf7(os.path.join(DOEL7, bestand + '.html'), KOP7 + BY7[f])
            blad7 += BY7[f]
        blad7 += '</div>\n'
schrijf7(os.path.join(DOEL7, 'index.html'), KOP7 + '<title>FitLog, ronde 7</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 7</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad7 + '</main>')
schrijf7(os.path.join(HIER, 'lijst7.txt'), '\n'.join(lijst7) + '\n')
