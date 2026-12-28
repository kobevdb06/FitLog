# Ronde 20: de uitleg bij een oefening in het Nederlands, voor en na.
#   python teken20.py [map voor de borden van het canvas]
# Het scherm zelf komt uit ronde 19 (tekening 174); alleen de uitleg verandert.
import json
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
R19 = os.path.join(HIER, '..', 'ronde19')
CANVAS = sys.argv[1] if len(sys.argv) > 1 else None
VB = json.load(open(os.path.join(HIER, 'voorbeelden.json'), encoding='utf-8'))
BEELD = {'donker': '/_blob/b1a5e5e49969abcc5d0e9533362d49be', 'licht': None}
if CANVAS:
    BEELD['licht'] = re.search(r'/_blob/\w+', open(os.path.join(CANVAS, 'NegentienLichtVideo.dc.html'), encoding='utf-8').read()).group()
KLEUR = {'donker': dict(bg='#10141C', s='#1A202B', tx='#F1F3F7', mu='#A0A9B8', ac='#8DB0FF'),
         'licht': dict(bg='#F4F5F8', s='#FFFFFF', tx='#1B2130', mu='#5E6675', ac='#2563EB')}
H = {'nu': 1970, 'nederlands': 1690}


def scherm(thema, taal, h):
    t = open(os.path.join(R19, f'174-squat-{thema}.html'), encoding='utf-8').read()
    kop, blad = t.split('</title>', 1)
    p = ''.join(f'<p style="margin: 0 24px 16px; font-size: 16px; line-height: 1.5">{x}</p>' for x in VB[0][taal])
    blad = re.sub(r'<p style="margin: 0 24px; font-size: 16px; line-height: 1\.5">.*?</p>', lambda _: p, blad)
    blad = blad.replace('height: 890px', f'height: {h}px').replace(f'src="squat-{thema}.webp"', f'src="../ronde19/squat-{thema}.webp"')
    return kop.split('<title>')[0], blad.strip()


def tien(thema):
    c = KLEUR[thema]
    uit = ''
    for v in VB:
        en, nl = (''.join(f'<p style="margin: 0 0 12px">{x}</p>' for x in v[k]) for k in ('en', 'nl'))
        uit += (f'<section style="background: {c["s"]}; border-radius: 24px; padding: 24px 28px 14px"><h2 style="margin: 0 0 14px; font-size: 22px; font-weight: 600">{v["naam"]}</h2>'
                f'<div style="display: grid; grid-template-columns: 1fr 1fr; gap: 36px"><div style="color: {c["mu"]}"><b style="display: block; margin-bottom: 6px">Nu</b>{en}</div><div><b style="display: block; margin-bottom: 6px; color: {c["ac"]}">Nederlands</b>{nl}</div></div></section>')
    return f'<div style="width: 1200px; box-sizing: border-box; padding: 32px; display: flex; flex-direction: column; gap: 20px; background: {c["bg"]}; color: {c["tx"]}; font-family: Geist, sans-serif; font-size: 16px; line-height: 1.5">{uit}</div>'


HT = 5070
index = ''
for nr, k, naam in (('180', 'nu', 'De uitleg nu, in het Engels'), ('181', 'nederlands', 'De uitleg in het Nederlands'), ('182', 'voorbeelden', 'Tien voorbeelden')):
    index += f'<h2>{nr}. {naam}</h2><div class="paar">'
    for thema in ('donker', 'licht'):
        if k == 'voorbeelden':
            blad, w, h = tien(thema), 1200, HT
        else:
            KOP, blad = scherm(thema, 'en' if k == 'nu' else 'nl', H[k])
            w, h = 360, H[k]
        with open(os.path.join(HIER, f'{nr}-{k}-{thema}.html'), 'w', encoding='utf-8', newline='\n') as f:
            f.write(KOP + f'<title>{nr}. {naam}</title>' + blad + '\n')
        index += blad
        if CANVAS:
            b = blad.replace(f'../ronde19/squat-{thema}.webp', BEELD[thema])
            ac = KLEUR[thema]['ac']
            with open(os.path.join(CANVAS, f'Twintig{thema.capitalize()}{k.capitalize()}.dc.html'), 'w', encoding='utf-8', newline='\n') as f:
                f.write(f'''<!doctype html>
<html lang="nl">
<head>
<meta charset="utf-8">
<title>{naam}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Geist:wght@300..700&display=swap">
<style>
body{{margin:0}}
a{{color:{ac}}}a:hover{{color:{ac}}}
button{{font:inherit;cursor:pointer}}
</style>
</helmet>
{b}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{w},"height":{h}}}}}'>
class Component extends DCLogic {{
renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
''')
    index += '</div>\n'
with open(os.path.join(HIER, 'index.html'), 'w', encoding='utf-8', newline='\n') as f:
    f.write(KOP + '<title>FitLog, ronde 20</title><style>main{padding:28px 24px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;flex-wrap:wrap;gap:24px;align-items:flex-start}</style><main><h1>Ronde 20: de uitleg in het Nederlands</h1>' + index + '</main>\n')
