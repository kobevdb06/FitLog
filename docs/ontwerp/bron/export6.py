# Tekent ronde 6 opnieuw: python <tijdelijke kopie van bron>/export6.py <docs/ontwerp/ronde6>
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL6 = sys.argv[1]
sys.argv = ['gen6.py', HIER]
exec(open(os.path.join(HIER, 'gen6.py'), encoding='utf-8').read())
os.makedirs(DOEL6, exist_ok=True)


def schrijf6(pad, tekst):
    with open(pad, 'w', encoding='utf-8', newline='\n') as f:
        f.write(tekst)


KOP6 = HEAD.replace('display:flex;gap:20px;background:#888', 'background:#fff')
stijl6 = lambda f: f'<style>{STYLE6[f]}</style>' if f in STYLE6 else ''
lijst6, blad6, nr6 = [], '', 51
for groep, namen in GROEPEN6:
    blad6 += f'<h2>{groep}</h2>\n'
    for k in namen:
        nr6 += 1
        blad6 += f'<h3>{nr6}. {NAMES6[k]}</h3>\n<div class="paar">'
        for thema in ('Donker', 'Licht'):
            f = f'Zes{thema}{k}.dc.html'
            naam = re.sub('(?<!^)(?=[A-Z])', '-', k).lower()
            bestand = f'{nr6}-{naam}-{thema.lower()}'
            lijst6.append(f'{bestand} {TALL6[f]}')
            schrijf6(os.path.join(DOEL6, bestand + '.html'), KOP6 + stijl6(f) + BY6[f])
            blad6 += stijl6(f) + BY6[f]
        blad6 += '</div>\n'
schrijf6(os.path.join(DOEL6, 'index.html'), KOP6 + '<title>FitLog, ronde 6</title><style>main{padding:32px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;gap:24px;align-items:flex-start}h2{margin:56px 0 8px;font-size:28px}h3{margin:32px 0 12px}</style><main><h1>FitLog, ronde 6</h1><p>Links donker, rechts licht. Alle cijfers zijn voorbeelden. De uitleg staat in docs/VISUELE-UPDATE-PLAN.md.</p>\n' + blad6 + '</main>')
schrijf6(os.path.join(HIER, 'lijst6.txt'), '\n'.join(lijst6) + '\n')
