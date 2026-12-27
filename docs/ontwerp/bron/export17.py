# Tekent ronde 17 opnieuw: python <tijdelijke kopie van bron>/export17.py <docs/ontwerp/ronde17>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL17 = sys.argv[1]
sys.argv = ['gen17.py', HIER]
exec(open(os.path.join(HIER, 'gen17.py'), encoding='utf-8').read())
os.makedirs(DOEL17, exist_ok=True)


def schrijf17(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP17 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst17, blad17, nr17 = [], '', 156
for groep, namen in GROEPEN17:
    blad17 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr17 += 1
        blad17 += f'<h3>{nr17}. {NAMES17[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Zeventien{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr17}-{naam}-{thema.lower()}'
            lijst17.append(f'{bestand} {TALL17[f]}')
            schrijf17(os.path.join(DOEL17, bestand + '.html'), KOP17 + BY17[f])
            blad17 += BY17[f]
        blad17 += '</div>\n'
schrijf17(os.path.join(DOEL17, 'index.html'), KOP17 + '<title>FitLog, ronde 17</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 17</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad17 + '</main>')
schrijf17(os.path.join(HIER, 'lijst17.txt'), '\n'.join(lijst17) + '\n')
