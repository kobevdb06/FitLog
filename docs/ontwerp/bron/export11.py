# Tekent ronde 11 opnieuw: python <tijdelijke kopie van bron>/export11.py <docs/ontwerp/ronde11>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL11 = sys.argv[1]
sys.argv = ['gen11.py', HIER]
exec(open(os.path.join(HIER, 'gen11.py'), encoding='utf-8').read())
os.makedirs(DOEL11, exist_ok=True)


def schrijf11(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP11 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst11, blad11, nr11 = [], '', 92
for groep, namen in GROEPEN11:
    blad11 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr11 += 1
        blad11 += f'<h3>{nr11}. {NAMES11[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Elf{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr11}-{naam}-{thema.lower()}'
            lijst11.append(f'{bestand} {TALL11[f]}')
            schrijf11(os.path.join(DOEL11, bestand + '.html'), KOP11 + BY11[f])
            blad11 += BY11[f]
        blad11 += '</div>\n'
schrijf11(os.path.join(DOEL11, 'index.html'), KOP11 + '<title>FitLog, ronde 11</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 11</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad11 + '</main>')
schrijf11(os.path.join(HIER, 'lijst11.txt'), '\n'.join(lijst11) + '\n')
