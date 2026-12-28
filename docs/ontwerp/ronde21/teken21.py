# Ronde 21: "Waarmee train je?" in de stijl van de spiertegels, met een plaatje per materiaal.
#   python teken21.py [map voor de borden van het canvas]
# Het scherm erachter komt uit ronde 18 (tekening 168); alleen het menu is nieuw.
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
R18 = os.path.join(HIER, '..', 'ronde18')
CANVAS = sys.argv[1] if len(sys.argv) > 1 else None

# g = grijs (wat erbij hoort), a = blauw (waar je mee traint), t = de tegel zelf
KLEUR = {
    'donker': dict(vel='#1A202B', tegel='#28303E', tx='#F1F3F7', g='#5A667C', a='#8DB0FF',
                   aan='#F1F3F7', aantx='#10141C', aang='#A9B4C6', aana='#2B5FDB', link='#8DB0FF', mu='#A0A9B8'),
    'licht': dict(vel='#FFFFFF', tegel='#EEF1F6', tx='#1B2130', g='#AEB8C8', a='#2F6BEB',
                  aan='#1B2130', aantx='#F4F5F8', aang='#5A667C', aana='#8DB0FF', link='#2563EB', mu='#5E6675'),
}

# Alles op een vlak van 74 bij 50.
PLAAT = {
    'halterstang': '<rect x="3" y="23.500" width="68" height="3" rx="1.500" fill="{g}"/>'
                   '<rect x="12" y="8" width="6" height="34" rx="2.500" fill="{a}"/><rect x="19.500" y="13" width="4.500" height="24" rx="2" fill="{a}"/>'
                   '<rect x="56" y="8" width="6" height="34" rx="2.500" fill="{a}"/><rect x="50" y="13" width="4.500" height="24" rx="2" fill="{a}"/>',
    'dumbbells': '<g transform="rotate(-24 37 25)"><rect x="27" y="22" width="20" height="6" rx="2" fill="{g}"/>'
                 '<rect x="20" y="11" width="9" height="28" rx="3" fill="{a}"/><rect x="13" y="15" width="6" height="20" rx="2.500" fill="{a}"/>'
                 '<rect x="45" y="11" width="9" height="28" rx="3" fill="{a}"/><rect x="55" y="15" width="6" height="20" rx="2.500" fill="{a}"/></g>',
    'kabel': '<rect x="14" y="4" width="6" height="42" rx="2" fill="{g}"/><rect x="14" y="4" width="30" height="5" rx="2" fill="{g}"/><rect x="8" y="42" width="24" height="4" rx="2" fill="{g}"/>'
             '<circle cx="45" cy="9" r="5.500" fill="{g}"/><circle cx="45" cy="9" r="2" fill="{t}"/>'
             '<path d="M50 10v16" stroke="{a}" stroke-width="2.200" stroke-linecap="round" fill="none"/>'
             '<path d="M50 25l-9 11h18z" fill="none" stroke="{a}" stroke-width="2.600" stroke-linejoin="round"/><rect x="38" y="34" width="24" height="5" rx="2.500" fill="{a}"/>',
    'machine': '<rect x="45" y="4" width="3" height="42" rx="1.500" fill="{g}"/><rect x="63" y="4" width="3" height="42" rx="1.500" fill="{g}"/><rect x="43" y="3" width="25" height="4" rx="2" fill="{g}"/>'
               '<rect x="49.500" y="22" width="12" height="5" rx="1.200" fill="{a}"/><rect x="49.500" y="28.300" width="12" height="5" rx="1.200" fill="{a}"/><rect x="49.500" y="34.600" width="12" height="5" rx="1.200" fill="{a}"/><rect x="49.500" y="40.900" width="12" height="5" rx="1.200" fill="{a}"/>'
               '<path d="M55.500 7v15" stroke="{g}" stroke-width="2"/>'
               '<rect x="10" y="10" width="7" height="22" rx="3" transform="rotate(-8 13 21)" fill="{a}"/><rect x="13" y="30" width="22" height="6" rx="3" fill="{a}"/><path d="M24 36v8M14 45h22" stroke="{g}" stroke-width="3.500" stroke-linecap="round"/>',
    'lichaamsgewicht': '<rect x="9" y="3" width="56" height="4" rx="2" fill="{g}"/>'
                       '<circle cx="37" cy="14.500" r="5" fill="{a}"/><path d="M25 6.500l-1.500 10 7 7.500M49 6.500l1.500 10-7 7.500" fill="none" stroke="{a}" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>'
                       '<path d="M28.500 22.500q8.500-3 17 0l-3.500 13h-10z" fill="{a}"/><path d="M34 35l-1 12M40 35l1 12" stroke="{a}" stroke-width="4.200" stroke-linecap="round"/>',
    'ez-stang': '<path d="M3 25h20l5-5 6 10h6l6-10 5 5h20" fill="none" stroke="{g}" stroke-width="3.200" stroke-linecap="round" stroke-linejoin="round"/>'
                '<rect x="13" y="11" width="6.500" height="28" rx="2.500" fill="{a}"/><rect x="54.500" y="11" width="6.500" height="28" rx="2.500" fill="{a}"/>',
    'fitnessbal': '<ellipse cx="37" cy="46" rx="17" ry="2.500" fill="{g}"/><circle cx="37" cy="24" r="21" fill="{a}"/>'
                  '<path d="M18 16q19 8 38 0M16.500 25q20.500 9 41 0M19.500 34.500q17.500 7 35 0" fill="none" stroke="{t}" stroke-width="1.800" opacity=".55"/>',
    'foamroller': '<g transform="rotate(-14 37 25)"><rect x="9" y="13" width="54" height="24" rx="11" fill="{a}"/>'
                  '<path d="M31 14v22M40 14v22M49 14v22" stroke="{t}" stroke-width="1.800" opacity=".55"/><ellipse cx="17.500" cy="25" rx="8.500" ry="12" fill="{g}"/><ellipse cx="17.500" cy="25" rx="4" ry="6" fill="{t}"/></g>',
    'kettlebells': '<path d="M28 24C23 12 26 5 37 5s14 7 9 19" fill="none" stroke="{g}" stroke-width="5" stroke-linecap="round"/>'
                   '<path d="M37 16.500c10 0 16 6.500 16 15 0 6-3 10.500-7 14.500H28c-4-4-7-8.500-7-14.500 0-8.500 6-15 16-15z" fill="{a}"/>',
    'medicijnbal': '<ellipse cx="37" cy="45" rx="13" ry="2.300" fill="{g}"/><circle cx="37" cy="26" r="17" fill="{a}"/>'
                   '<path d="M37 9v34M20 26h34" stroke="{t}" stroke-width="2" opacity=".55"/><circle cx="37" cy="26" r="7" fill="{g}"/>',
    'weerstandsbanden': '<path d="M19 13C19 44 55 44 55 13" fill="none" stroke="{a}" stroke-width="4" stroke-linecap="round"/>'
                        '<path d="M19 15l-7-9h14zM55 15l-7-9h14z" fill="none" stroke="{g}" stroke-width="2.600" stroke-linejoin="round"/><rect x="10" y="3" width="18" height="5.500" rx="2.700" fill="{g}"/><rect x="46" y="3" width="18" height="5.500" rx="2.700" fill="{g}"/>',
    'overig': '<circle cx="24" cy="25" r="4" fill="{a}"/><circle cx="37" cy="25" r="4" fill="{a}"/><circle cx="50" cy="25" r="4" fill="{a}"/>',
}
NAAM = {'ez-stang': 'EZ-stang', 'lichaamsgewicht': 'Eigen gewicht', 'weerstandsbanden': 'Banden'}
# Op een vlak van 24 bij 24.
SOORT = {
    'Geassisteerd': '<circle cx="8.500" cy="5" r="2.800" fill="{a}"/><path d="M3.500 21v-6.500c0-3 2-4.800 5-4.800s5 1.800 5 4.800V21z" fill="{a}"/><path d="M18.500 20V8M15 11.500L18.500 8l3.500 3.500" fill="none" stroke="{g}" stroke-width="2.400" stroke-linecap="round" stroke-linejoin="round"/>',
    'Op tijd': '<path d="M9.500 2.500h5M12 3v3" stroke="{g}" stroke-width="2.400" stroke-linecap="round"/><circle cx="12" cy="13.500" r="8.500" fill="{a}"/><path d="M12 9v4.500l3 2" fill="none" stroke="{t}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>',
    'Cardio': '<path d="M12 20.500C5 15.500 2.500 12 2.500 8.500a5 5 0 0 1 9.500-2 5 5 0 0 1 9.500 2c0 3.500-2.500 7-9.500 12z" fill="{a}"/><path d="M4 12h4l2-4 3 7 2-3h5" fill="none" stroke="{t}" stroke-width="1.800" stroke-linecap="round" stroke-linejoin="round"/>',
}


def plaat(tekening, k, aan, w, h, vak):
    kl = dict(g=k['aang'] if aan else k['g'], a=k['aana'] if aan else k['a'], t=k['aan'] if aan else k['tegel'])
    return f'<svg width="{w}" height="{h}" viewBox="0 0 {vak}" aria-hidden="true" style="display: block; flex-shrink: 0">{tekening.format(**kl)}</svg>'


def menu(k, aan, knop, groot):
    s = 1.4 if groot else 1
    kolommen = 2 if groot else 3
    def tegel(m, svg):
        op = m in aan
        return (f'<button type="button" aria-pressed="{str(op).lower()}" style="height: {106 if groot else 88}px; padding: 8px 4px 9px; box-sizing: border-box; border: 0; border-radius: 18px; '
                f'background: {k["aan"] if op else k["tegel"]}; color: {k["aantx"] if op else k["tx"]}; display: flex; flex-direction: column; align-items: center; justify-content: space-between; '
                f'font-size: {14 * s:g}px; line-height: 1.3; font-weight: 600; white-space: nowrap">{svg}<span>{NAAM.get(m, m[0].upper() + m[1:])}</span></button>')

    rooster = f'<div style="display: grid; grid-template-columns: repeat({kolommen}, 1fr); gap: 8px; padding: 0 12px">'
    tegels = ''.join(tegel(m, plaat(PLAAT[m], k, m in aan, 74, 50, "74 50")) for m in PLAAT)
    soort = ''.join(tegel(m, f'<span style="height: 50px; display: flex; align-items: center">{plaat(p, k, m in aan, 38, 38, "24 24")}</span>') for m, p in SOORT.items())
    leeg = not aan
    return (f'<div style="position: absolute; left: 0; right: 0; bottom: 0; {"top: 56px; " if groot else ""}display: flex; flex-direction: column; background: {k["vel"]}; border-radius: 26px 26px 0 0; padding: 12px 0 24px; box-shadow: 0 -10px 40px rgba(0,0,0,.3)">'
            f'<i style="display: block; width: 36px; height: 4px; border-radius: 2px; background: {k["g"]}; margin: 0 auto 16px; flex-shrink: 0"></i>'
            f'<h2 style="margin: 0 16px 14px; font-size: {24 * (1.25 if groot else 1):g}px; line-height: 1.2; font-weight: 500; letter-spacing: -.6px; flex-shrink: 0">Waarmee train je?</h2>'
            f'<div style="{"flex: 1; min-height: 0; overflow: hidden" if groot else ""}">'
            f'{rooster}{tegels}</div>'
            f'<h2 style="margin: 20px 16px 10px; font-size: {18 * (1.25 if groot else 1):g}px; font-weight: 600; letter-spacing: -.2px">Soort</h2>'
            f'{rooster}{soort}</div></div>'
            f'<div style="display: flex; gap: 8px; padding: {14 if groot else 20}px 12px 0; flex-shrink: 0">'
            f'<button type="button" style="min-height: 52px; padding: 0 14px; border: 0; border-radius: 26px; background: transparent; color: {k["mu"] if leeg else k["link"]}; {"opacity: .5; " if leeg else ""}font-size: {15 * s:g}px; font-weight: 600">Wissen</button>'
            f'<button type="button" style="min-height: 52px; padding: 0 {8 if groot else 20}px; border: 0; border-radius: 26px; background: {k["aan"]}; color: {k["aantx"]}; font-size: {16 * (1.2 if groot else 1):g}px; font-weight: 600; flex: 1">{knop}</button></div></div>')


BLADEN = [
    ('183', 'een-gekozen', 'Halterstang gekozen', ['halterstang'], 'Toon 170 oefeningen', False),
    ('184', 'meer-gekozen', 'Meer dan een gekozen', ['dumbbells', 'kabel', 'Op tijd'], 'Toon 24 oefeningen', False),
    ('185', 'grote-letters', 'Met grote letters', ['halterstang'], 'Toon 170 oefeningen', True),
]
index = ''
for nr, naam, titel, aan, knop, groot in BLADEN:
    index += f'<h2>{nr}. {titel}</h2><div class="paar">'
    for thema in ('donker', 'licht'):
        t = open(os.path.join(R18, f'168-materiaal-{thema}.html'), encoding='utf-8').read()
        voor = t[:t.index('<div style="position: absolute; left: 0; right: 0; bottom: 0;')]
        voor = re.sub(r'(text-align: center">)1(</i>)', rf'\g<1>{len(aan)}\2', voor)
        KOP = voor[:voor.index('<div style="width: 360px')]
        blad = voor[len(KOP):] + menu(KLEUR[thema], aan, knop, groot) + '</div>'
        with open(os.path.join(HIER, f'{nr}-{naam}-{thema}.html'), 'w', encoding='utf-8', newline='\n') as f:
            f.write(KOP + f'<title>{nr}. {titel}</title>' + blad + '\n')
        index += blad
        if CANVAS:
            ac = KLEUR[thema]['link']
            bord = f'Eenentwintig{thema.capitalize()}{"".join(x.capitalize() for x in naam.split("-"))}'
            with open(os.path.join(CANVAS, bord + '.dc.html'), 'w', encoding='utf-8', newline='\n') as f:
                f.write(f'''<!doctype html>
<html lang="nl">
<head>
<meta charset="utf-8">
<title>{titel}</title>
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
{blad}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":360,"height":800}}}}'>
class Component extends DCLogic {{
renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
''')
    index += '</div>\n'
with open(os.path.join(HIER, 'index.html'), 'w', encoding='utf-8', newline='\n') as f:
    f.write(KOP + '<title>FitLog, ronde 21</title><style>main{padding:28px 24px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;flex-wrap:wrap;gap:24px;align-items:flex-start}</style><main><h1>Ronde 21: waarmee train je?</h1>' + index + '</main>\n')
