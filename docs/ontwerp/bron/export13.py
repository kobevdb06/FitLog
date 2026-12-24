# Tekent ronde 13 opnieuw: python <tijdelijke kopie van bron>/export13.py <docs/ontwerp/ronde13>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL13 = sys.argv[1]
sys.argv = ['gen13.py', HIER]
exec(open(os.path.join(HIER, 'gen13.py'), encoding='utf-8').read())
os.makedirs(DOEL13, exist_ok=True)


def schrijf13(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP13 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
lijst13, blad13, nr13 = [], '', 109
for groep, namen in GROEPEN13:
    blad13 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr13 += 1
        blad13 += f'<h3>{nr13}. {NAMES13[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Dertien{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr13}-{naam}-{thema.lower()}'
            lijst13.append(f'{bestand} {TALL13[f]}')
            schrijf13(os.path.join(DOEL13, bestand + '.html'), KOP13 + '<style>' + STYLE13[f] + '</style>' + BY13[f])
            blad13 += '<style>' + STYLE13[f] + '</style>' + BY13[f]
        blad13 += '</div>\n'
schrijf13(os.path.join(DOEL13, 'index.html'), KOP13 + '<title>FitLog, ronde 13</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 13</h1><p>Links donker, rechts licht. De tekeningen spelen vanzelf af, in de snelheid van de app. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad13 + '</main>')
schrijf13(os.path.join(HIER, 'lijst13.txt'), '\n'.join(lijst13) + '\n')
