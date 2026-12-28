# Tekent ronde 18 opnieuw: python <tijdelijke kopie van bron>/export18.py <docs/ontwerp/ronde18>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL18 = sys.argv[1]
sys.argv = ['gen18.py', HIER]
exec(open(os.path.join(HIER, 'gen18.py'), encoding='utf-8').read())
os.makedirs(DOEL18, exist_ok=True)


def schrijf18(pad, tekst):
    # De plaatjes staan al in het project: ernaar verwijzen in plaats van ze in elk blad te kopieren.
    for _, _, uid in EX18.values():
        tekst = tekst.replace(THUMB18(uid), f'../../../assets/exercises/{uid}_thumb.webp')
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP18 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst18, blad18, nr18 = [], "", 163
for groep, namen in GROEPEN18:
    blad18 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr18 += 1
        blad18 += f'<h3>{nr18}. {NAMES18[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Achttien{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr18}-{naam}-{thema.lower()}'
            lijst18.append(f'{bestand} {TALL18[f]}')
            schrijf18(os.path.join(DOEL18, bestand + '.html'), KOP18 + BY18[f])
            blad18 += BY18[f]
        blad18 += '</div>\n'
schrijf18(os.path.join(DOEL18, 'index.html'), KOP18 + '<title>FitLog, ronde 18</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 18</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad18 + '</main>')
schrijf18(os.path.join(HIER, 'lijst18.txt'), '\n'.join(lijst18) + '\n')
