# Tekent ronde 5 opnieuw: python <tijdelijke kopie van bron>/export5.py <docs/ontwerp/ronde5>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL5 = sys.argv[1]
sys.argv = ['gen5.py', HIER]
exec(open(os.path.join(HIER, 'gen5.py'), encoding='utf-8').read())
os.makedirs(DOEL5, exist_ok=True)


def schrijf5(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP5 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst5, blad5, nr5 = [], '', 25
for groep, namen in GROEPEN5:
    blad5 += f'<h2>{groep}</h2>\n'
    for k in namen:
        # Drawn later: keeps the numbers of the others as they were.
        nr5 += k != 'KleurWiel'
        nummer5 = '27b' if k == 'KleurWiel' else nr5
        blad5 += f'<h3>{nummer5}. {NAMES5[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Vijf{thema}{k}.dc.html'
            if f not in BY5:
                continue
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nummer5}-{naam}-{thema.lower()}'
            lijst5.append(f'{bestand} {TALL5[f]}')
            schrijf5(os.path.join(DOEL5, bestand + '.html'), KOP5 + BY5[f])
            blad5 += BY5[f]
        blad5 += '</div>\n'
schrijf5(os.path.join(DOEL5, 'index.html'), KOP5 + '<title>FitLog, ronde 5</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 5</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad5 + '</main>')
schrijf5(os.path.join(HIER, 'lijst5.txt'), '\n'.join(lijst5) + '\n')
