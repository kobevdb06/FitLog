# Ronde 26: na een update een rondleiding langs wat er nieuw is, op de echte schermen.
#   python teken26.py [map voor de borden van het canvas]
# De bouwstenen komen uit teken25.py en lager, de schermen erachter uit de tekeningen van eerdere rondes.
import base64
import importlib.util
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
ONTWERP = os.path.join(HIER, '..')
CANVAS = sys.argv[1] if len(sys.argv) > 1 else None
_argv, sys.argv = sys.argv, sys.argv[:1]
_s = importlib.util.spec_from_file_location('teken25', os.path.join(ONTWERP, 'ronde25', 'teken25.py'))
r25 = importlib.util.module_from_spec(_s)
_s.loader.exec_module(r25)
sys.argv = _argv
r24, r23, r22 = r25.r24, r25.r23, r25.r22
KLEUR, ic, doek, kaart, kop, titel, blad, VINK, STER, knop0, rij, pijl, tekst = (getattr(r25, n, None) or getattr(r23, n) for n in 'KLEUR ic doek kaart kop titel blad VINK STER knop0 rij pijl tekst'.split())
SPEEL = r24.SPEEL
WAAS = {'donker': 'rgba(4,6,10,.74)', 'licht': 'rgba(20,28,45,.58)'}
STOPS = 5


def figuur(naam, t):
    return r22.beeld(naam, t)


def achter(pad, t):
    """Een eerdere tekening als scherm erachter, op 800 hoog, met de plaatjes erin."""
    map_, naam = pad.split('/')
    h = open(os.path.join(ONTWERP, map_, f'{naam}-{t}.html'), encoding='utf-8').read()
    h = h[h.index('<div style="width: 360px'):]
    h = re.sub(r'(<div style="width: 360px; height: )\d+px', r'\g<1>800px', h, count=1)
    return h.replace('[naam]', 'Sam')


def rand(k, aan):
    return k['link'] if aan else k['lijn']


def balkjes(k, nu):
    return '<div style="display: flex; gap: 4px" aria-label="%d van %d">' % (nu, STOPS) + ''.join(f'<i style="flex: 1; height: 4px; border-radius: 2px; background: {k["link"] if i < nu else (k["nl"])}"></i>' for i in range(STOPS)) + '</div>'


def uitleg(k, t, nu, naam, zin, doe='', klaar='', s=1, plek='bottom: 24px', knop='Volgende'):
    """De kaart van de rondleiding: waar je bent, wat het is, en wat je zelf kunt proberen."""
    vlak = '#232B39' if t == 'donker' else '#FFFFFF'
    regel = ''
    if doe:
        regel = f'<div style="margin-top: 10px; display: flex; align-items: center; gap: 8px; font-size: {15 * s:g}px; line-height: 1.35; font-weight: 600; color: {k["link"]}"><i style="width: 10px; height: 10px; border-radius: 5px; background: {k["link"]}; flex-shrink: 0"></i>{doe}</div>'
    if klaar:
        regel = f'<div style="margin-top: 10px; display: flex; align-items: center; gap: 8px; font-size: {15 * s:g}px; line-height: 1.35; font-weight: 600; color: {k["groen"]}">{ic(VINK, 20)}{klaar}</div>'
    vol = not doe
    stop = '<span></span>' if knop == 'Klaar' else f'<button type="button" style="{knop0}min-height: 48px; padding: 0 8px; font-size: {15 * s:g}px; font-weight: 600; color: {k["mu"]}">Stoppen</button>'
    return (f'<div role="dialog" aria-label="{naam}" style="position: absolute; left: 12px; right: 12px; {plek}; box-sizing: border-box; padding: 16px 16px 12px; border-radius: 22px; background: {vlak}; box-shadow: 0 12px 40px rgba(0,0,0,.4)">{balkjes(k, nu)}'
            f'<h2 style="margin: 14px 0 0; font-size: {20 * min(s, 1.25):g}px; line-height: 1.2; font-weight: 600; letter-spacing: -.4px">{naam}</h2>'
            f'<p style="margin: 5px 0 0; font-size: {15 * s:g}px; line-height: 1.4; color: {k["mu"]}">{zin}</p>{regel}'
            f'<div style="margin-top: 12px; display: flex; align-items: center; justify-content: space-between">{stop}'
            f'<button type="button" style="min-height: 48px; padding: 0 22px; border: 0; border-radius: 24px; background: {k["aan"] if vol else k["nl"]}; color: {k["aantx"] if vol else k["tx"]}; font-size: {15 * s:g}px; font-weight: 600">{knop}</button></div></div>')


def licht(k, t, x, y, w, h, r=18, ring=True):
    """Alles donker, behalve waar het om gaat."""
    rnd = f'0 0 0 3px {k["link"]}, 0 0 0 9px {"rgba(141,176,255,.28)" if t == "donker" else "rgba(141,176,255,.45)"}, ' if ring else ''
    return f'<div aria-hidden="true" style="position: absolute; left: {x}px; top: {y}px; width: {w}px; height: {h}px; border-radius: {r}px; box-shadow: {rnd}0 0 0 1200px {WAAS[t]}"></div>'


def ring(k, t, x, y, w, h, r):
    return licht(k, t, x, y, w, h, r).replace(f', 0 0 0 1200px {WAAS[t]}', '')


def scherm(t, h, over, hoog=800):
    k = KLEUR[t]
    return doek(k, hoog, f'<div aria-hidden="true" style="position: absolute; inset: 0; overflow: hidden">{h}</div>{over}')


# ---- De schermen waar de rondleiding langs gaat

OEF = {
    'alles': (876, [('3/4 Sit-Up', 'buik, lichaamsgewicht', 'three_quarter_situp'), ('90/90 Hamstring', 'hamstrings, lichaamsgewicht', ''), ('Ab Crunch Machine', 'buik, machine', 'ab_machine'), ('Ab Roller', 'buik, overig', 'ab_wheel'), ('Adductor', 'adductoren, machine', 'adductor')]),
    'borst': (84, [('Alternating Floor Press', 'borst, kettlebells', 'alternating_floor_press'), ('Barbell Bench Press', 'borst, halterstang', 'bench'), ('Barbell Incline Bench Press', 'borst, halterstang', 'incline_bench'), ('Butterfly', 'borst, machine', 'butterfly'), ('Cable Chest Press', 'borst, kabel', 'cable_chest_press')]),
}


def oefeningen(t, welke):
    k = KLEUR[t]
    h = achter('ronde18/164-alles', t)
    n, rijen = OEF[welke]
    i = h.index('876 oefeningen')
    begin = h[:h.rindex('<', 0, i)]
    if welke == 'borst':
        knoppen = list(re.finditer(r'<button type="button" aria-pressed="(true|false)".*?</button>', begin, re.S))
        a, b = knoppen[0][0], knoppen[1][0]
        uit, aan = re.search(r'background: (#\w+);([^>]*?)color: (#\w+)', b), re.search(r'background: (#\w+);([^>]*?)color: (#\w+)', a)
        a2 = a.replace('"true"', '"false"', 1).replace(aan[0], uit[0], 1)
        b2 = b.replace('"false"', '"true"', 1).replace(uit[0], aan[0], 1)
        b2 = re.sub(r'<svg.*?</svg>', lambda _: r22.spier('Borst', t, 74, 50, True), b2, count=1, flags=re.S)
        begin = begin.replace(a, a2, 1).replace(b, b2, 1)
    lijst = ''
    for naam, onder, f in rijen:
        p = os.path.join(r22.FIGUUR, f'{f}_{dict(donker="dark", licht="light")[t]}_thumb.webp')
        plaatje = f'<img alt="" src="data:image/webp;base64,{base64.b64encode(open(p, "rb").read()).decode()}" style="width: 46px; height: 46px; display: block">' if f and os.path.exists(p) else ic(r22.FOTO, 22)
        lijst += (f'<div style="margin: 0 20px; min-height: 66px; display: flex; align-items: center; gap: 14px; border-bottom: 1px solid {k["lijn"]}"><span style="width: 46px; height: 46px; border-radius: 12px; overflow: hidden; background: {k["tegel"]}; color: {k["mu"]}; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{plaatje}</span>'
                  f'<span style="flex: 1; min-width: 0"><span style="display: block; font-size: 16px; font-weight: 500; line-height: 1.3">{naam}</span><span style="display: block; font-size: 14px; color: {k["mu"]}">{onder}</span></span><span style="color: {k["mu"]}; display: flex">{ic(STER, 20)}</span></div>')
    return begin + f'<div style="padding: 20px 24px 6px; font-size: 14px; color: {k["mu"]}; flex-shrink: 0">{n} oefeningen</div>{lijst}</div>'


def bench(t):
    h = re.sub(r'Lie back on a flat bench\.[^<]*', 'Ga op je rug op een vlakke bank liggen. Neem de stang iets breder dan je schouders en haal ze uit het rek.', achter('ronde19/175-bench-press', t))
    assert 'vlakke bank' in h
    return re.sub(r'src="bench-\w+\.webp"', lambda _: f'src="{figuur("bench", t)}"', h)


def coach(t):
    k = KLEUR[t]
    regels = r24.regel(k, 'Set 2', '82,5 kg × 8', '80 kg × 8') + r24.regel(k, 'Set 3', '82,5 kg × 8', '80 kg × 8')
    voorstel = (f'<div style="padding: 14px 16px 16px"><div style="font-size: 14px; color: {k["mu"]}">Voorstel: je training</div><div style="margin-top: 4px; font-size: 15px">Vorige keer haalde je alle sets.</div><div style="margin-top: 14px; font-size: 16px; font-weight: 600">Bench Press</div>{regels}'
                f'<button type="button" style="width: 100%; margin-top: 16px; min-height: 52px; border: 0; border-radius: 26px; background: {k["aan"]}; color: {k["aantx"]}; font-size: 15px; font-weight: 600">Toepassen</button></div>')
    vraag = f'<div style="align-self: flex-end; margin: 20px 16px 0 0; padding: 10px 16px; border-radius: 20px 20px 6px 20px; background: {k["tegel"]}; font-size: 15px">Mag ik zwaarder?</div>'
    return doek(k, 800, r24.coachkop(k, 'Voorbeeld') + vraag + f'<div style="margin: 14px 20px 10px; font-size: 15px">Ja. Kijk even na of dit klopt.</div><div style="flex-shrink: 0">{kaart(k, voorstel)}</div>' + r24.vraagbalk(k))


# ---- De borden

def held(t, h=212):
    return f'<div style="margin: 2px 12px 16px; height: {h}px; border-radius: 20px; overflow: hidden; background: {KLEUR[t]["tegel"]}; display: flex; align-items: center; justify-content: center"><img alt="De figuur van FitLog met een stang boven het hoofd" src="{figuur("overhead_squat", t)}" style="width: 100%; height: 100%; object-fit: cover; display: block"></div>'


def onderaan(k, t, inhoud, knop, tweede, s=1):
    return (f'<div aria-hidden="true" style="position: absolute; inset: 0; background: {k["waas"]}"></div><div style="position: absolute; left: 0; right: 0; bottom: 0; background: {k["vel"]}; border-radius: 26px 26px 0 0; padding: 12px 0 16px; box-shadow: 0 -10px 40px rgba(0,0,0,.3)">'
            f'<i style="display: block; width: 36px; height: 4px; border-radius: 2px; background: {k["g"]}; margin: 0 auto 14px"></i>{inhoud}'
            f'<div style="padding: 18px 12px 0"><button type="button" style="width: 100%; min-height: 52px; border: 0; border-radius: 26px; background: {k["aan"]}; color: {k["aantx"]}; font-size: {16 * min(s, 1.25):g}px; font-weight: 600">{knop}</button>'
            + (f'<button type="button" style="{knop0}width: 100%; min-height: 48px; margin-top: 4px; font-size: {15 * s:g}px; font-weight: 600; color: {k["mu"]}">{tweede}</button>' if tweede else '') + '</div></div>')


def woorden(k, groot, klein, s=1):
    return (f'<h2 style="margin: 0 24px; font-size: {26 * min(s, 1.2):g}px; line-height: 1.2; font-weight: 500; letter-spacing: -.7px">{groot}</h2>'
            f'<p style="margin: 6px 24px 0; font-size: {16 * s:g}px; line-height: 1.4; color: {k["mu"]}">{klein}</p>')


def begin(t, s=1):
    k = KLEUR[t]
    i = held(t, 212 if s == 1 else 190) + woorden(k, 'FitLog is vernieuwd', 'Bekijk de vijf grootste veranderingen, op hun eigen plek in de app. Je mag overal zelf aan zitten.', s)
    return scherm(t, achter('schermen/01-start', t), onderaan(k, t, i, 'Start de rondleiding', 'Niet nu', s))


def stop1(t, s=1):
    k = KLEUR[t]
    return scherm(t, oefeningen(t, 'alles'), licht(k, t, 84, 213, 88, 88)
                  + uitleg(k, t, 1, 'Zoek op je lichaam', 'Tik een spier aan en je ziet alleen de oefeningen daarvoor.', 'Probeer het: tik op Borst', s=s, plek='top: 326px'))


def stop1klaar(t):
    k = KLEUR[t]
    return scherm(t, oefeningen(t, 'borst'), licht(k, t, 6, 207, 348, 334, 22, False)
                  + uitleg(k, t, 1, 'Zoek op je lichaam', 'Tik een spier aan en je ziet alleen de oefeningen daarvoor.', klaar='Gelukt, 84 oefeningen voor je borst'))


def stop2(t):
    k = KLEUR[t]
    return scherm(t, bench(t), licht(k, t, 12, 151, 336, 252, 20, False) + uitleg(k, t, 2, 'Oefeningen bewegen in 3D', 'De figuur doet de oefening voor. Blauw zijn de spieren die werken.', plek='top: 424px'))


def stop3(t):
    k = KLEUR[t]
    return scherm(t, coach(t), licht(k, t, 12, 193, 336, 270, 18, False) + ring(k, t, 28, 395, 304, 52, 26)
                  + uitleg(k, t, 3, 'De coach past je training aan', 'Hij stelt voor, jij beslist. Dit is een voorbeeld: er verandert niets in je logboek.', 'Probeer het: tik op Toepassen'))


def stop4(t):
    k = KLEUR[t]
    return scherm(t, r25.herstel(t, 'leeg'), licht(k, t, 12, 560, 336, 52, 12)
                  + uitleg(k, t, 4, 'Je nacht vult zich vanzelf in', 'FitLog kijkt hoelang je scherm uit bleef. Het staat uit tot jij het aanzet.', 'Zet het hier aan, of ga verder', plek='bottom: 262px'))


def stop5(t):
    k = KLEUR[t]
    return scherm(t, achter('ronde14/121-cardio-leeg', t), licht(k, t, 206, 91, 70, 40, 12)
                  + uitleg(k, t, 5, 'Cardio hoort er nu bij', 'Kies de toestellen van jouw fitness. FitLog houdt de tijd bij.', plek='bottom: 24px', knop='Klaar'))


def einde(t, s=1):
    k = KLEUR[t]
    def r(n, gezien, eerste=False):
        teken = f'<span style="display: flex; color: {k["groen"]}">{ic(VINK, 22)}</span>' if gezien else '<span style="width: 22px"></span>'
        return f'<div style="min-height: 48px; padding: 6px 24px; box-sizing: border-box; display: flex; align-items: center; gap: 14px; font-size: {16 * s:g}px; line-height: 1.3">{teken}<span style="flex: 1">{n}</span>{pijl(k)}</div>'
    i = ((held(t) if s == 1 else '') + woorden(k, 'Je bent weer helemaal mee', 'Tik op een regel om er nog eens naartoe te gaan.', s) + '<div style="height: 10px"></div>'
         + ''.join(r(n, True) for n in ('Zoek op je lichaam', 'Oefeningen in 3D', 'De coach past je training aan', 'Je nacht vanzelf', 'Cardio')))
    return scherm(t, achter('schermen/01-start', t), onderaan(k, t, i, 'Aan de slag', '', s))


def verder(t):
    k = KLEUR[t]
    i = woorden(k, 'Verder met de rondleiding?', 'Je was bij 3 van de 5: de coach past je training aan.') + f'<div style="padding: 18px 24px 2px">{balkjes(k, 3)}</div>'
    return scherm(t, achter('schermen/01-start', t), onderaan(k, t, i, 'Verder', 'Laat maar'))


def nieuw(t, s=1):
    k = KLEUR[t]
    def groep(rijen):
        return f'<div style="flex-shrink: 0">{kaart(k, "".join(rij(k, n, o, pijl(k) if p else "", eerste=i == 0, s=s) for i, (n, o, p) in enumerate(rijen)))}</div>'
    h = (kop(k, 'Wat is er nieuw', s=min(s, 1.1)) + f'<div style="padding: 18px 12px 0; flex-shrink: 0"><button type="button" style="width: 100%; min-height: 52px; border: 0; border-radius: 26px; background: {k["aan"]}; color: {k["aantx"]}; font-size: {16 * min(s, 1.25):g}px; font-weight: 600; display: flex; align-items: center; justify-content: center; gap: 10px">{ic(SPEEL, 18)}Start de rondleiding</button></div>'
         + titel(k, '1.92.0', '1 januari', s) + groep([('Je nacht vult zich vanzelf in', 'Ook zonder horloge', True)])
         + titel(k, '1.91.0', '30 december', s) + groep([('De coach past je training aan', 'Jij beslist met Toepassen', True), ('Gesprekken met een naam', '', False), ('Datum, uur en getal in één stijl', '', False)])
         + titel(k, '1.90.0', '29 december', s) + groep([('Eigen oefening met plaatjes', 'Kies spieren en materiaal', True), ('Rustigere invulvelden', '', False)])
         + titel(k, '1.89.1', '28 december', s) + groep([('Kies je materiaal met plaatjes', '', True)]))
    return doek(k, 800, h)


def instellingen(t):
    k = KLEUR[t]
    BEL = '<path d="M4 20V9l8-5 8 5v11zM9 20v-6h6v6"/>'
    return doek(k, 470, kop(k, 'Instellingen') + titel(k, 'Over') + kaart(k, rij(k, 'Iets melden', 'Een e-mail aan de maker, met je versie en je gsm erin', icoon=r23.CHAT, eerste=True)
                + rij(k, 'Wat is er nieuw', 'De rondleiding, en alles per versie', pijl(k), icoon=STER)
                + rij(k, 'Nieuwe versie zoeken', 'Je hebt 1.92.0. Opent de downloadpagina.', icoon='<path d="M12 4v11M7 10l5 5 5-5M5 20h14"/>')
                + rij(k, 'Over FitLog', rechts=pijl(k), icoon=r25.INFO)))


# ---- Wie veel versies miste: eerst de vijf grootste, dan de rest

def begin_veel(t, s=1):
    k = KLEUR[t]
    i = held(t, 212 if s == 1 else 190) + woorden(k, '14 nieuwe dingen', 'Zoveel kwam erbij sinds je vorige versie. We beginnen met de vijf grootste, op hun eigen plek in de app.', s)
    return scherm(t, achter('schermen/01-start', t), onderaan(k, t, i, 'Start de rondleiding', 'Niet nu', s))


def regels(k, namen, teken, pijlen, s=1):
    return ''.join(f'<div style="min-height: 48px; padding: 6px 24px; box-sizing: border-box; display: flex; align-items: center; gap: 14px; font-size: {16 * s:g}px; line-height: 1.3">{teken}<span style="flex: 1">{n}</span>{pijl(k) if pijlen else ""}</div>' for n in namen)


def einde_veel(t, s=1):
    k = KLEUR[t]
    vink = f'<span style="display: flex; color: {k["groen"]}">{ic(VINK, 22)}</span>'
    i = (woorden(k, 'Dat waren de vijf grootste', 'Er zijn nog 9 nieuwe dingen. Je kunt ze ook later bekijken, bij Instellingen.', s) + '<div style="height: 10px"></div>'
         + regels(k, ('Zoek op je lichaam', 'Oefeningen in 3D', 'De coach past je training aan', 'Je nacht vanzelf', 'Cardio'), vink, True, s))
    return scherm(t, achter('schermen/01-start', t), onderaan(k, t, i, 'Nog 9 bekijken', 'Aan de slag', s))


def punt(k):
    return f'<i style="width: 8px; height: 8px; border-radius: 4px; background: {k["link"]}; flex-shrink: 0"></i>'


def klein(t):
    k = KLEUR[t]
    i = (held(t) + woorden(k, 'Je bent weer helemaal mee', 'Dit is ook nieuw, maar wijst zichzelf uit.') + '<div style="height: 10px"></div>'
         + regels(k, ('Gesprekken met een naam', 'Datum, uur en getal in één stijl', 'Uitleg in het Nederlands', 'Geschiedenis in kolommen'), punt(k), False))
    return scherm(t, achter('schermen/01-start', t), onderaan(k, t, i, 'Aan de slag', ''))


VERSIES = [
    ('1.92.0', '1 januari', [('Je nacht vult zich vanzelf in', 'Ook zonder horloge', True)]),
    ('1.91.0', '30 december', [('De coach past je training aan', 'Jij beslist met Toepassen', True), ('Gesprekken met een naam', '', False), ('Datum, uur en getal in één stijl', '', False)]),
    ('1.90.0', '29 december', [('Eigen oefening met plaatjes', 'Kies spieren en materiaal', True)]),
    ('1.89.1', '28 december', [('Kies je materiaal met plaatjes', '', True)]),
    ('1.87.0', '28 december', [('Oefeningen bewegen in 3D', 'De figuur doet het voor', True), ('Zoek op je lichaam', 'Tik een spier aan', True), ('Uitleg in het Nederlands', '', False)]),
    ('1.86.0', '27 december', [('Meldingen kennen je volgende set', '', True), ('Geschiedenis in kolommen', '', False)]),
    ('1.85.0', '25 december', [('Cardio', 'Met de toestellen van je fitness', True), ('Een dropset hangt aan zijn set', '', True), ('Je training op je beginscherm', 'Een widget', True)]),
    ('1.83.1', '24 december', [('Wat je doet als een oefening stilstaat', '', True), ('Week, maand en jaar op één plek', '', True)]),
]


def nieuw_veel(t, onder=False):
    """Blauwe punt: nieuw sinds je vorige versie. Daaronder een streep, en dan wat je al kende."""
    k = KLEUR[t]
    def groep(rijen, vers):
        uit = ''
        for i, (n, o, p) in enumerate(rijen):
            r = rij(k, n, o, pijl(k) if p else '', eerste=i == 0)
            if vers:
                r = r.replace('<span style="flex: 1; min-width: 0">', punt(k) + '<span style="flex: 1; min-width: 0">', 1)
            uit += r
        return f'<div style="flex-shrink: 0">{kaart(k, uit)}</div>'
    streep = (f'<div style="margin: 26px 24px 0; display: flex; align-items: center; gap: 12px; flex-shrink: 0; font-size: 14px; color: {k["link"]}"><i style="flex: 1; height: 1px; background: {k["link"]}"></i>Hierboven is nieuw voor jou<i style="flex: 1; height: 1px; background: {k["link"]}"></i></div>')
    lijst = ''
    for v_, d, r in VERSIES[5 if onder else 0:]:
        if v_ == '1.83.1':
            lijst += streep
        lijst += titel(k, v_, d).replace('<h2 style="', '<h2 style="flex-shrink: 0; ') + groep(r, v_ != '1.83.1')
    if onder:
        return doek(k, 800, kop(k, 'Wat is er nieuw') + lijst)
    teller = f'<p style="margin: 14px 24px 0; display: flex; align-items: center; gap: 10px; font-size: 15px; flex-shrink: 0">{punt(k)}14 nieuw sinds je vorige versie</p>'
    knop = f'<div style="padding: 14px 12px 0; flex-shrink: 0"><button type="button" style="width: 100%; min-height: 52px; border: 0; border-radius: 26px; background: {k["aan"]}; color: {k["aantx"]}; font-size: 16px; font-weight: 600; display: flex; align-items: center; justify-content: center; gap: 10px">{ic(SPEEL, 18)}Start de rondleiding</button></div>'
    return doek(k, 800, kop(k, 'Wat is er nieuw') + teller + knop + lijst)


BLADEN = [
    ('250', 'begin', 'Eén keer, na de update', begin),
    ('251', 'spieren', '1. Zelf proberen, op het echte scherm', stop1),
    ('252', 'spieren-gelukt', 'Na het tikken', stop1klaar),
    ('253', 'figuur', '2. Alleen kijken', stop2),
    ('254', 'coach', '3. Een voorbeeld, als je het zelf nog niet hebt', stop3),
    ('255', 'nacht', '4. Meteen aanzetten', stop4),
    ('256', 'cardio', '5. De laatste', stop5),
    ('257', 'einde', 'Klaar', einde),
    ('258', 'verder', 'Halverwege gestopt', verder),
    ('259', 'wat-is-nieuw', 'Terugkijken, per versie', nieuw),
    ('260', 'instellingen', 'Waar je het terugvindt', instellingen),
    ('261', 'begin-groot', 'Begin, grote letters', lambda t: begin(t, 1.4)),
    ('262', 'spieren-groot', 'Zelf proberen, grote letters', lambda t: stop1(t, 1.4)),
    ('263', 'einde-groot', 'Klaar, grote letters', lambda t: einde(t, 1.4)),
    ('264', 'wat-is-nieuw-groot', 'Per versie, grote letters', lambda t: nieuw(t, 1.4)),
    ('265', 'begin-veel', 'Veel versies gemist: het begin', begin_veel),
    ('266', 'einde-veel', 'Na de eerste vijf', einde_veel),
    ('267', 'klein', 'Aan het eind: de kleine dingen', klein),
    ('268', 'nieuw-veel', 'Per versie, met een punt bij wat nieuw is', nieuw_veel),
    ('269', 'nieuw-veel-onder', 'Naar onder: tot waar het nieuw was', lambda t: nieuw_veel(t, True)),
    ('270', 'begin-veel-groot', 'Het begin, grote letters', lambda t: begin_veel(t, 1.4)),
    ('271', 'einde-veel-groot', 'Na de eerste vijf, grote letters', lambda t: einde_veel(t, 1.4)),
]

if __name__ == '__main__':
    index = ''
    for nr, naam_, tt, f in BLADEN:
        index += f'<h2>{nr}. {tt}</h2><div class="paar">'
        for thema in KLEUR:
            b = f(thema)
            open(os.path.join(HIER, f'{nr}-{naam_}-{thema}.html'), 'w', encoding='utf-8', newline='\n').write(r22.KOP + f'<title>{nr}. {tt}</title>' + b + '\n')
            index += b
        index += '</div>\n'
    open(os.path.join(HIER, 'index.html'), 'w', encoding='utf-8', newline='\n').write(r22.KOP + '<title>FitLog, ronde 26</title><style>main{padding:28px 24px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;flex-wrap:wrap;gap:24px;align-items:flex-start}</style><main><h1>Ronde 26: een rondleiding na een update</h1>' + index + '</main>\n')
    if CANVAS:
        def stapel(bladen, groepen, naam_, tt):
            """Per groep donker boven en licht eronder, alles in één bord: het canvas zit aan zijn aantal bestanden."""
            r23.BLADEN, r23.CANVAS = bladen, CANVAS
            rijen = [r23.rijtje(t, van, tot) for van, tot in groepen for t in KLEUR]
            w, h = max(r[1] for r in rijen), sum(r[2] for r in rijen) + 60 * (len(rijen) - 1)
            r23.bord(naam_, tt, f'<div style="width: {w}px; height: {h}px">' + '<div style="height: 60px"></div>'.join(r[0] for r in rijen) + '</div>', w, h, KLEUR['donker']['link'])
            print(f'{naam_}.dc.html', w, h, tt, sep='|')
        stapel(BLADEN, [(250, 264), (265, 271)], 'ZesentwintigRondleiding', 'Een rondleiding na een update, donker en licht')
        # De coach van ronde 24 stond in twee borden; samen in één maakte plaats voor dit nieuwe.
        stapel(r24.BLADEN, [(231, 234)], 'VierentwintigDonkerCoach', 'De coach, donker en licht')
