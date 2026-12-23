# Tekent ronde 9 opnieuw: python <tijdelijke kopie van bron>/export9.py <docs/ontwerp/ronde9>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL9 = sys.argv[1]
sys.argv = ['gen9.py', HIER]
exec(open(os.path.join(HIER, 'gen9.py'), encoding='utf-8').read())
os.makedirs(DOEL9, exist_ok=True)


def schrijf9(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP9 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst9, blad9, nr9 = [], '', 78
for groep, namen in GROEPEN9:
    blad9 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr9 += 1
        blad9 += f'<h3>{nr9}. {NAMES9[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Negen{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr9}-{naam}-{thema.lower()}'
            lijst9.append(f'{bestand} {TALL9[f]}')
            schrijf9(os.path.join(DOEL9, bestand + '.html'), KOP9 + BY9[f])
            blad9 += BY9[f]
        blad9 += '</div>\n'
schrijf9(os.path.join(DOEL9, 'index.html'), KOP9 + '<title>FitLog, ronde 9</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 9</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad9 + '</main>')
schrijf9(os.path.join(HIER, 'lijst9.txt'), '\n'.join(lijst9) + '\n')
