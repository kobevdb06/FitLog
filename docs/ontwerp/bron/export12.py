# Tekent ronde 12 opnieuw: python <tijdelijke kopie van bron>/export12.py <docs/ontwerp/ronde12>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL12 = sys.argv[1]
sys.argv = ['gen12.py', HIER]
exec(open(os.path.join(HIER, 'gen12.py'), encoding='utf-8').read())
os.makedirs(DOEL12, exist_ok=True)


def schrijf12(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP12 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst12, blad12, nr12 = [], '', 101
for groep, namen in GROEPEN12:
    blad12 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr12 += 1
        blad12 += f'<h3>{nr12}. {NAMES12[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Twaalf{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr12}-{naam}-{thema.lower()}'
            lijst12.append(f'{bestand} {TALL12[f]}')
            schrijf12(os.path.join(DOEL12, bestand + '.html'), KOP12 + BY12[f])
            blad12 += BY12[f]
        blad12 += '</div>\n'
schrijf12(os.path.join(DOEL12, 'index.html'), KOP12 + '<title>FitLog, ronde 12</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 12</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad12 + '</main>')
schrijf12(os.path.join(HIER, 'lijst12.txt'), '\n'.join(lijst12) + '\n')
