# Tekent ronde 16 opnieuw: python <tijdelijke kopie van bron>/export16.py <docs/ontwerp/ronde16>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL16 = sys.argv[1]
sys.argv = ['gen16.py', HIER]
exec(open(os.path.join(HIER, 'gen16.py'), encoding='utf-8').read())
os.makedirs(DOEL16, exist_ok=True)


def schrijf16(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP16 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst16, blad16, nr16 = [], '', 151
for groep, namen in GROEPEN16:
    blad16 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr16 += 1
        blad16 += f'<h3>{nr16}. {NAMES16[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Zestien{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr16}-{naam}-{thema.lower()}'
            lijst16.append(f'{bestand} {TALL16[f]}')
            schrijf16(os.path.join(DOEL16, bestand + '.html'), KOP16 + BY16[f])
            blad16 += BY16[f]
        blad16 += '</div>\n'
schrijf16(os.path.join(DOEL16, 'index.html'), KOP16 + '<title>FitLog, ronde 16</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 16</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad16 + '</main>')
schrijf16(os.path.join(HIER, 'lijst16.txt'), '\n'.join(lijst16) + '\n')
