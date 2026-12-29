# Ronde 22: een eigen oefening maken met plaatjes, een vinkje in het menu van de grafiek, en namen die niets dubbel zeggen.
#   python teken22.py [map voor de borden van het canvas]
# De spieren komen uit tekening 173, het materiaal uit teken21.py, de figuren uit assets/figure.
import base64
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
ONTWERP = os.path.join(HIER, '..')
FIGUUR = os.path.join(HIER, '..', '..', '..', 'assets', 'figure')
CANVAS = sys.argv[1] if len(sys.argv) > 1 else None

bron = open(os.path.join(ONTWERP, 'ronde21', 'teken21.py'), encoding='utf-8').read()
ns = {'__file__': os.path.join(ONTWERP, 'ronde21', 'teken21.py'), 'os': os, 're': re, 'sys': sys}
exec(bron[bron.index('KLEUR = {'):bron.index('def menu(')], ns)
PLAAT, NAAM, SOORT, plaat = ns['PLAAT'], ns['NAAM'], ns['SOORT'], ns['plaat']
KLEUR = {t: dict(v) for t, v in ns['KLEUR'].items()}
KLEUR['donker'].update(bg='#10141C', rand='#6E7889', lijn='#28303E', groen='#58CE8E', waas='rgba(6,9,15,.55)', vlak='#141922', nl='#3A4458', scha='none')
KLEUR['licht'].update(bg='#F4F5F8', rand='#7D8696', lijn='#E2E6EC', groen='#1B7F4B', waas='rgba(20,28,45,.4)', vlak='#E9ECF2', nl='#D3D9E3', scha='0 1px 2px rgba(20,28,45,.05), 0 6px 20px rgba(20,28,45,.05)')

SPIER = {}
for t in KLEUR:
    h = open(os.path.join(ONTWERP, 'ronde18', f'173-spier-{t}.html'), encoding='utf-8').read()
    SPIER[t] = {n: s for s, n in re.findall(r'overflow: hidden"><svg [^>]*?(viewBox=.*?)</svg></span>(?:<span[^>]*>)?([A-Z][a-z]+)<', h, re.S)}
    assert len(SPIER[t]) == 17, (t, list(SPIER[t]))
VOLGORDE = 'Borst Schouders Lats Bovenrug Trapezius Onderrug Nek Biceps Triceps Onderarmen Quadriceps Hamstrings Bilspieren Kuiten Adductoren Abductoren Buik'.split()
teller = 0


def spier(naam, t, w, h, aan=False):
    global teller
    teller += 1
    s = re.sub(r'f18(Donker|Licht)\d+', f'f22x{teller}', SPIER[t][naam])
    if aan:
        k = KLEUR[t]
        paren = (('#8DB0FF', '#2A5BD7'), ('#3A4458', '#C3CBD9'), ('#1A202B', k['aan'])) if t == 'donker' else (('#2563EB', '#8DB0FF'), ('#D5DBE6', '#4A5468'), ('#FFFFFF', k['aan']))
        s = re.sub('|'.join(o for o, _ in paren), lambda m: dict(paren)[m[0]], re.sub(r'stop-color="#fff"', 'stop-color="white"', s))
    return f'<svg width="{w}" height="{h}" {s}</svg>'


def ic(p, s=22, extra=''):
    return f'<svg width="{s}" height="{s}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" style="flex-shrink: 0{extra}">{p}</svg>'


PIJL, NEER, PLUS, VINK = '<path d="M9 5l7 7-7 7"/>', '<path d="M6 9l6 6 6-6"/>', '<path d="M12 5v14M5 12h14"/>', '<path d="M5 12.5l4.500 4.500L19 7.500"/>'
TERUG, STER = '<path d="M20 12H4M11 5l-7 7 7 7"/>', '<path d="M12 3.500l2.600 5.400 5.900.8-4.300 4.100 1 5.900-5.200-2.800-5.200 2.800 1-5.900L3.500 9.700l5.900-.8z"/>'
FOTO = '<path d="M4 8h3l2-3h6l2 3h3v11H4z"/><circle cx="12" cy="13" r="3.500"/>'
BEKER = '<path d="M8 4h8v6a4 4 0 0 1-8 0zM8 5H4v2a4 4 0 0 0 4 4M16 5h4v2a4 4 0 0 1-4 4M12 14v4M8.500 20h7"/>'
PUNTJES = '<path d="M12 5v.01M12 12v.01M12 19v.01" stroke-width="3.500"/>'


def beeld(naam, t):
    for n in (f'{naam}_{dict(donker="dark", licht="light")[t]}.webp',):
        return 'data:image/webp;base64,' + base64.b64encode(open(os.path.join(FIGUUR, n), 'rb').read()).decode()


def doek(k, h, inhoud):
    return (f'<div style="width: 360px; height: {h}px; box-sizing: border-box; position: relative; overflow: hidden; display: flex; flex-direction: column; background: {k["bg"]}; color: {k["tx"]}; '
            f'font-family: Geist, sans-serif; font-size: 15px; line-height: 1.38; font-variant-numeric: tabular-nums">{inhoud}</div>')


def kop(k, titel, rechts='', s=1):
    return (f'<header style="padding: 38px 12px 0 4px; display: flex; align-items: center; min-height: 48px; flex-shrink: 0"><button type="button" aria-label="Terug" style="width: 48px; height: 48px; padding: 0; border: 0; background: transparent; color: {k["tx"]}; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{ic(TERUG, 24)}</button>'
            f'<h1 style="margin: 0 0 0 8px; flex: 1; min-width: 0; font-size: {22 * s:g}px; line-height: 1.15; font-weight: 500; letter-spacing: -.6px">{titel}</h1>{rechts}</header>')


def pil(k, tekst, aan=True, s=1):
    return f'<button type="button" style="min-height: 48px; padding: 0 20px; border: 0; border-radius: 24px; background: {k["aan"] if aan else k["tegel"]}; color: {k["aantx"] if aan else k["mu"]}; font-size: {15 * s:g}px; font-weight: 600; flex-shrink: 0">{tekst}</button>'


def titel(k, tekst, rechts='', s=1):
    return f'<h2 style="margin: 26px 24px 10px; display: flex; justify-content: space-between; align-items: baseline; font-size: {18 * s:g}px; font-weight: 600; letter-spacing: -.2px">{tekst}<span style="font-size: {14 * s:g}px; font-weight: 400; letter-spacing: 0; color: {k["mu"]}">{rechts}</span></h2>'


def rij(k, plaatje, label, waarde, leeg, eerste, s=1):
    return (f'<button type="button" style="width: 100%; min-height: 76px; padding: 12px 14px 12px 12px; box-sizing: border-box; border: 0; {"" if eerste else "border-top: 1px solid " + k["lijn"] + "; "}background: transparent; color: {k["tx"]}; display: flex; align-items: center; gap: 14px; text-align: left">'
            f'<span style="width: 68px; height: 52px; border-radius: 14px; background: {k["tegel"]}; color: {k["mu"]}; display: flex; align-items: center; justify-content: center; overflow: hidden; flex-shrink: 0">{plaatje}</span>'
            f'<span style="flex: 1; min-width: 0"><span style="display: block; font-size: {14 * s:g}px; line-height: 1.3; color: {k["mu"]}">{label}</span><span style="display: block; font-size: {16 * s:g}px; line-height: 1.3; {"color: " + k["mu"] if leeg else "font-weight: 500"}">{waarde}</span></span>'
            f'<span style="color: {k["mu"]}; display: flex">{ic(PIJL, 20)}</span></button>')


def kaart(k, inhoud):
    return f'<div style="margin: 0 12px; border-radius: 18px; background: {k["vel"]}; box-shadow: {k["scha"]}; overflow: hidden">{inhoud}</div>'


def veld(k, label, waarde='', hoog=62, s=1, blad=False, typt=False, fout='', rechts='', hint='', breed=False):
    """Een veld zonder rand: het vlak van een kaart, met de naam klein erboven zodra er iets staat."""
    vlak = k['tegel'] if blad else f'{k["vel"]}; box-shadow: {k["scha"]}'
    rood = '#FF8A80' if k['bg'] == '#10141C' else '#C62828'
    kleur = rood if fout else k['link'] if typt else k['mu']
    cursor = f'<i style="display: inline-block; width: 2px; height: {19 * s:g}px; margin-left: 1px; vertical-align: -4px; background: {k["link"]}"></i>' if typt else ''
    if waarde or typt or hint or fout:
        tekst = (f'<span style="display: block; font-size: {13 * s:g}px; line-height: 1.35; color: {kleur}">{label}</span>'
                 f'<span style="display: block; font-size: {16 * s:g}px; line-height: 1.4; min-height: {22 * s:g}px{"" if waarde else "; color: " + k["mu"]}">{waarde}{cursor}{"" if waarde else hint}</span>')
    else:
        tekst = f'<span style="font-size: {16 * s:g}px; line-height: 1.4; color: {k["mu"]}">{label}</span>'
    boven = hoog > 62
    onder = f'<p style="margin: 6px 16px 0; font-size: {14 * s:g}px; color: {rood}">{fout}</p>' if fout else ''
    return (f'<div style="margin: 0 {0 if breed else 12}px; {"flex: 1; min-width: 0" if breed else ""}"><div style="min-height: {hoog}px; box-sizing: border-box; border-radius: 18px; background: {vlak}; padding: {"12px" if boven else "8px"} 16px; display: flex; align-items: {"flex-start" if boven else "center"}; gap: 10px">'
            f'<span style="flex: 1; min-width: 0">{tekst}</span>{rechts}</div>{onder}</div>')


def getallen(k, regels, blad=False):
    """Getallen horen samen: een kaart met regels, de naam links en het getal rechts."""
    vlak = k['tegel'] if blad else f'{k["vel"]}; box-shadow: {k["scha"]}'
    lijn = k['lijn'] if not blad else ('#364053' if k['bg'] == '#10141C' else '#DDE2EA')
    uit = ''
    for i, (naam, waarde, eenheid, typt) in enumerate(regels):
        cursor = f'<i style="display: inline-block; width: 2px; height: 20px; margin-left: 1px; vertical-align: -4px; background: {k["link"]}"></i>' if typt else ''
        getal = f'<b style="font-size: 18px; font-weight: 500">{waarde}{cursor}</b>' if waarde or typt else f'<span style="font-size: 15px; color: {k["mu"]}">mag leeg</span>'
        uit += (f'<div style="min-height: 54px; padding: 0 16px; {"" if i == 0 else "border-top: 1px solid " + lijn + "; "}display: flex; align-items: center; justify-content: space-between; gap: 12px">'
                f'<span style="font-size: 16px{"; color: " + k["link"] if typt else ""}">{naam}</span><span style="white-space: nowrap">{getal}{f"<span style={chr(34)}font-size: 15px; color: {k['mu']}; margin-left: 5px{chr(34)}>{eenheid}</span>" if waarde or typt else ""}</span></div>')
    return f'<div style="margin: 0 12px; border-radius: 18px; background: {vlak}; overflow: hidden">{uit}</div>'


def formulier(t, vol, s=1):
    k = KLEUR[t]
    leeg = ic(PLUS, 24)
    fotovak = lambda n: f'<button type="button" style="flex: 1; min-width: 0; height: 132px; border: 0; border-radius: 18px; background: {k["vel"]}; box-shadow: {k["scha"]}; color: {k["mu"]}; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px; font-size: {14 * s:g}px">{ic(FOTO, 26)}<span>{n}</span></button>'
    if vol:
        spieren = (rij(k, spier('Schouders', t, 66, 49.5), 'Hoofdspier', 'Schouders', False, True, s)
                   + rij(k, spier('Triceps', t, 66, 49.5), 'Werken mee', 'Triceps en trapezius', False, False, s))
        hoe = rij(k, plaat(PLAAT['dumbbells'], k, False, 60, 40.5, '74 50'), 'Gewicht en herhalingen', 'Dumbbells', False, True, s)
    else:
        spieren = rij(k, leeg, 'Hoofdspier', 'Kies een spier', True, True, s) + rij(k, leeg, 'Werken mee', 'Mag leeg blijven', True, False, s)
        hoe = rij(k, leeg, 'Materiaal of soort', 'Kies waarmee', True, True, s)
    h = (kop(k, 'Eigen oefening', pil(k, 'Opslaan', vol, s), s) + '<div style="height: 18px"></div>'
         + veld(k, 'Naam', 'Press in de deuropening' if vol else '', s=s)
         + titel(k, 'Spieren', s=s) + kaart(k, spieren)
         + titel(k, 'Hoe doe je ze?', s=s) + kaart(k, hoe)
         + titel(k, 'Uitvoering', 'mag leeg', s)
         + veld(k, 'Uitleg' if vol else 'Hoe voer je ze uit?', 'Ga recht staan en duw de dumbbells boven je hoofd.' if vol else '', 96, s)
         + f'<div style="display: flex; gap: 8px; margin: 8px 12px 0">{fotovak("Beginhouding")}{fotovak("Eindhouding")}</div>'
         + f'<p style="margin: 10px 24px 0; font-size: {14 * s:g}px; color: {k["mu"]}">Met twee foto\'s speelt de beweging zich af.</p>')
    return doek(k, 1050 if s > 1 else 860, h)


def tegel(k, naam, svg, op, s=1, vast=''):
    kl = f'background: {k["aan"]}; color: {k["aantx"]}' if op else f'background: {k["tegel"]}; color: {k["tx"]}'
    return (f'<button type="button" aria-pressed="{str(op).lower()}" style="height: {106 if s > 1 else 88}px; padding: 8px 4px 9px; box-sizing: border-box; border: 0; border-radius: 18px; {kl}; {"opacity: .45; " if vast else ""}'
            f'display: flex; flex-direction: column; align-items: center; justify-content: space-between; overflow: hidden; font-size: {14 * s:g}px; line-height: 1.3; font-weight: 600; white-space: nowrap">'
            f'<span style="height: 50px; display: flex; align-items: center">{svg}</span><span>{vast or naam}</span></button>')


def blad(k, kopje, uitleg, inhoud, knop, achter, voor='', s=1):
    return (f'<div aria-hidden="true" style="position: absolute; inset: 0; overflow: hidden">{achter}</div><div aria-hidden="true" style="position: absolute; inset: 0; background: {k["waas"]}"></div>'
            f'<div style="position: absolute; left: 0; right: 0; bottom: 0; {"top: 40px; " if s > 1 else ""}display: flex; flex-direction: column; background: {k["vel"]}; border-radius: 26px 26px 0 0; padding: 12px 0 20px; box-shadow: 0 -10px 40px rgba(0,0,0,.3)">'
            f'<i style="display: block; width: 36px; height: 4px; border-radius: 2px; background: {k["g"]}; margin: 0 auto 14px; flex-shrink: 0"></i>'
            f'<h2 style="margin: 0 24px 3px; font-size: {24 * min(s, 1.25):g}px; line-height: 1.2; font-weight: 500; letter-spacing: -.6px; flex-shrink: 0">{kopje}</h2>'
            f'<p style="margin: 0 24px 12px; font-size: {14 * s:g}px; line-height: 1.35; color: {k["mu"]}; flex-shrink: 0">{uitleg}</p>'
            f'<div style="flex: 1; min-height: 0; overflow: hidden">{inhoud}</div>'
            + (f'<div style="display: flex; gap: 8px; padding: 14px 12px 0; flex-shrink: 0">{voor}<button type="button" style="min-height: 52px; border: 0; border-radius: 26px; background: {k["aan"]}; color: {k["aantx"]}; font-size: {16 * min(s, 1.2):g}px; font-weight: 600; flex: 1">{knop}</button></div>' if knop else '')
            + '</div>')


def rooster(s=1):
    return f'<div style="display: grid; grid-template-columns: repeat({2 if s > 1 else 3}, 1fr); gap: 8px; padding: 0 12px">'


def nieuw(k, tekst, s=1):
    return (f'<button type="button" style="height: {106 if s > 1 else 88}px; padding: 8px 4px 9px; box-sizing: border-box; border: 1.500px dashed {k["rand"]}; border-radius: 18px; background: transparent; color: {k["mu"]}; display: flex; flex-direction: column; align-items: center; justify-content: space-between; font-size: {14 * s:g}px; line-height: 1.3; font-weight: 600">'
            f'<span style="height: 48px; display: flex; align-items: center">{ic(PLUS, 26)}</span><span>{tekst}</span></button>')


def hoofdspier(t):
    k = KLEUR[t]
    i = rooster() + ''.join(tegel(k, n, spier(n, t, 80, 60, n == 'Schouders'), n == 'Schouders') for n in VOLGORDE) + nieuw(k, 'Nieuwe spier') + '</div>'
    return doek(k, 800, blad(k, 'Welke spier werkt het hardst?', 'Tik er één aan.', i, '', formulier(t, True)))


def meewerkers(t):
    k = KLEUR[t]
    aan = ('Triceps', 'Trapezius')
    i = rooster() + ''.join(tegel(k, n, spier(n, t, 80, 60, n in aan), n in aan, vast='Hoofdspier' if n == 'Schouders' else '') for n in VOLGORDE) + nieuw(k, 'Nieuwe spier') + '</div>'
    wis = f'<button type="button" style="min-height: 52px; padding: 0 14px; border: 0; background: transparent; color: {k["link"]}; font-size: 15px; font-weight: 600">Wissen</button>'
    return doek(k, 800, blad(k, 'Welke werken mee?', 'Meer dan één mag. Niets kiezen mag ook.', i, 'Klaar met 2 spieren', formulier(t, True), wis))


def waarmee(t, s=1):
    k = KLEUR[t]
    r = rooster(s)
    i = (r + ''.join(tegel(k, NAAM.get(m, m[0].upper() + m[1:]), plaat(PLAAT[m], k, m == 'dumbbells', 74, 50, '74 50'), m == 'dumbbells', s) for m in PLAAT) + '</div>'
         + f'<h3 style="margin: 14px 24px 8px; font-size: {18 * min(s, 1.25):g}px; font-weight: 600; letter-spacing: -.2px">Soort</h3>'
         + r + ''.join(tegel(k, m, plaat(p, k, False, 38, 38, '24 24'), False, s) for m, p in SOORT.items()) + '</div>'
         + f'<button type="button" style="min-height: 48px; margin: 4px 12px 0; padding: 0 12px; border: 0; background: transparent; color: {k["link"]}; display: flex; align-items: center; gap: 10px; font-size: {15 * s:g}px; font-weight: 600">{ic(PLUS, 20)}Zelf iets toevoegen</button>')
    return doek(k, 800, blad(k, 'Hoe doe je ze?', 'Per set vul je gewicht en herhalingen in.', i, 'Klaar', formulier(t, True), s=s))


def tabs(k, aan):
    return (f'<nav style="display: flex; justify-content: space-between; padding: 0 18px 0 30px; border-bottom: 1px solid {k["lijn"]}; flex-shrink: 0">'
            + ''.join(f'<span style="padding: 13px 0 14px; font-size: 13px; font-weight: {600 if n == aan else 500}; color: {k["tx"] if n == aan else k["mu"]}; {"box-shadow: inset 0 -3px 0 " + k["tx"] if n == aan else ""}">{n}</span>' for n in ('Info', 'Geschiedenis', 'Grafieken', 'Records')) + '</nav>')


def oefkop(k, naam, aan):
    knoppen = ''.join(f'<span style="width: 44px; height: 48px; display: flex; align-items: center; justify-content: center">{ic(p, 24)}</span>' for p in (STER, PUNTJES))
    return kop(k, f'<span style="font-size: 17px; line-height: 1.25; letter-spacing: -.3px; display: block">{naam}</span>', knoppen) + tabs(k, aan)


def prknop(k):
    return f'<button type="button" style="position: absolute; right: 16px; bottom: 36px; height: 56px; padding: 0 20px 0 18px; border: 0; border-radius: 28px; background: {k["aan"]}; color: {k["aantx"]}; display: flex; align-items: center; gap: 10px; font-size: 15px; font-weight: 600; box-shadow: 0 6px 20px rgba(0,0,0,.25)">{ic(BEKER, 22)}PR-poging</button>'


def grafiek(t, open_):
    k = KLEUR[t]
    lijn = 'M0 138H46C64 138 72 116 98 112S130 92 146 90S172 74 190 74H244C262 74 270 56 292 52S318 40 336 30'
    h = oefkop(k, 'Barbell Bench Press - Medium Grip', 'Grafieken')
    h += (f'<div style="padding: 8px 24px 0"><button type="button" aria-expanded="{str(open_).lower()}" style="min-height: 48px; padding: 0; border: 0; background: transparent; color: {k["mu"]}; display: flex; align-items: center; gap: 6px; font-size: 14px">Geschatte 1RM{ic(NEER, 18, "; transform: rotate(180deg)" if open_ else "")}</button>'
          f'<div style="font-size: 68px; line-height: 1; font-weight: 400; letter-spacing: -3px">107<span style="font-size: 24px; letter-spacing: 0; color: {k["mu"]}; margin-left: 4px">kg</span></div>'
          f'<p style="margin: 12px 0 0; font-size: 16px; color: {k["mu"]}">Zoveel til je naar schatting één keer. Dat is <b style="font-weight: 500; color: {k["groen"]}">16 kg meer</b> dan op 10 nov.</p></div>'
          f'<svg width="360" height="200" viewBox="0 0 360 200" aria-hidden="true" style="display: block; margin-top: 8px"><defs><linearGradient id="g22{t}{int(open_)}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{k["a"]}" stop-opacity=".3"/><stop offset="1" stop-color="{k["a"]}" stop-opacity="0"/></linearGradient></defs>'
          f'<path d="{lijn}V190H0z" fill="url(#g22{t}{int(open_)})"/><path d="{lijn}" fill="none" stroke="{k["a"]}" stroke-width="2.500"/><circle cx="336" cy="30" r="9" fill="{k["a"]}" opacity=".35"/><circle cx="336" cy="30" r="5" fill="{k["tx"]}"/></svg>'
          f'<div style="display: flex; justify-content: space-between; padding: 0 24px; font-size: 12px; color: {k["mu"]}"><span>10 nov</span><span>24 nov</span><span>8 dec</span><span>22 dec</span></div>'
          f'<div style="margin: 16px 24px 0; padding: 4px; border-radius: 24px; background: {k["vel"]}; display: grid; grid-template-columns: repeat(4, 1fr); font-size: 13px; text-align: center">'
          + ''.join(f'<span style="padding: 11px 0; border-radius: 20px; {"background: " + k["tegel"] + "; font-weight: 600" if n == "3 maanden" else "color: " + k["mu"]}">{n}</span>' for n in ('1 maand', '3 maanden', '1 jaar', 'Alles')) + '</div>'
          f'<div style="display: grid; grid-template-columns: 1fr 1fr; padding: 16px 24px 0">'
          + ''.join(f'<div><div style="font-size: 22px; line-height: 1.2; font-weight: 500; letter-spacing: -.4px">{w}</div><div style="font-size: 14px; line-height: 1.35; color: {k["mu"]}">{l}</div></div>' for w, l in (('107 kg', 'Beste, 22 dec'), ('8 keer', 'Sinds 10 nov'))) + '</div>')
    if open_:
        h += (f'<div style="position: absolute; left: 16px; top: 186px; width: 224px; padding: 8px 0; border-radius: 20px; background: {k["tegel"] if t == "donker" else k["vel"]}; box-shadow: 0 10px 34px rgba(0,0,0,.35)">'
              + ''.join(f'<button type="button" style="width: 100%; min-height: 48px; padding: 0 16px; border: 0; background: transparent; color: {k["tx"]}; display: flex; align-items: center; justify-content: space-between; font-size: 16px; font-weight: {600 if n == "Geschatte 1RM" else 400}">{n}{"<span style=" + chr(34) + "display: flex; color: " + k["link"] + chr(34) + ">" + ic(VINK, 20) + "</span>" if n == "Geschatte 1RM" else ""}</button>' for n in ('Geschatte 1RM', 'Volume per sessie', 'Beste set', 'Totale reps')) + '</div>')
    return doek(k, 800, h + prknop(k))


NAMEN = [('Bench Press', 'Barbell, halterstang', 'Halterstang'), ('Biceps Curl', 'Dumbbell, dumbbells', 'Dumbbells'), ('Kettlebell Swing', 'Dumbbell, kettlebells', 'Kettlebells'),
         ('Preacher Curl', 'Barbell, ez-stang', 'EZ-stang'), ('Face Pull met band', 'Kabel, weerstandsbanden', 'Banden'), ('Pull-up', 'Lichaamsgewicht', 'Eigen gewicht'),
         ('Plank', 'Tijd, lichaamsgewicht', 'Eigen gewicht, op tijd'), ('Hamstring rekken', 'Tijd', 'Op tijd'), ('Loopband', 'Cardio, machine', 'Machine, cardio')]


def info(t):
    k = KLEUR[t]
    stip = lambda n, eerst: f'<span style="padding: 9px 15px 9px 12px; border-radius: 20px; background: {k["tegel"] if t == "donker" else k["vel"]}; display: flex; align-items: center; gap: 8px; font-size: 14px; font-weight: {600 if eerst else 400}"><i style="width: 8px; height: 8px; border-radius: 4px; background: {k["a"]}; {"" if eerst else "opacity: .55"}"></i>{n}</span>'
    h = (oefkop(k, 'Barbell Bench Press - Medium Grip', 'Info')
         + f'<div style="margin: 8px 12px 0; height: 252px; border-radius: 18px; background: {k["vel"]}; overflow: hidden; flex-shrink: 0"><img alt="" src="{beeld("bench", t)}" style="width: 100%; height: 100%; object-fit: cover; display: block"></div>'
         + f'<div style="padding: 18px 24px 0"><h2 style="margin: 0; font-size: 17px; font-weight: 600; letter-spacing: -.2px">Barbell Bench Press - Medium Grip</h2><p style="margin: 3px 0 0; font-size: 15px; color: {k["mu"]}">Halterstang</p>'
         + f'<h3 style="margin: 22px 0 10px; font-size: 18px; font-weight: 600; letter-spacing: -.2px">Spieren</h3><div style="display: flex; gap: 8px">{stip("Borst", 1)}{stip("Schouders", 0)}{stip("Triceps", 0)}</div>'
         + '<h3 style="margin: 22px 0 6px; font-size: 18px; font-weight: 600; letter-spacing: -.2px">Uitvoering</h3><p style="margin: 0; font-size: 15px; line-height: 1.45">Ga op je rug op een vlakke bank liggen. Pak de stang op middelbrede greep: halverwege de beweging maken je onderarmen en bovenarmen dan een hoek van 90 graden.</p></div>')
    return doek(k, 800, h + prknop(k))


def namen(t):
    k = KLEUR[t]
    r = ''.join(f'<div style="padding: 9px 16px 10px; {"" if i == 0 else "border-top: 1px solid " + k["lijn"]}"><div style="font-size: 16px; font-weight: 500">{n}</div><div style="display: flex; align-items: center; gap: 8px; font-size: 14px; line-height: 1.35"><span style="flex: 1; color: {k["mu"]}; text-decoration: line-through">{oud}</span><span style="flex: 1">{nw}</span></div></div>' for i, (n, oud, nw) in enumerate(NAMEN))
    h = (f'<div style="padding: 40px 24px 0"><h1 style="margin: 0 0 6px; font-size: 24px; line-height: 1.2; font-weight: 500; letter-spacing: -.8px">Elke naam één keer</h1><p style="margin: 0; font-size: 15px; color: {k["mu"]}">Links zoals het nu is, rechts zoals het wordt. Dit is een overzicht, geen scherm van de app.</p></div><div style="height: 18px"></div>' + kaart(k, r))
    return doek(k, 800, h)


MEER = lambda k: f'<span aria-label="Meer" style="width: 44px; height: 48px; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{ic(PUNTJES, 24)}</span>'
GAT = '<div style="height: 8px; flex-shrink: 0"></div>'


def velden(t):
    k = KLEUR[t]
    neer = f'<span style="color: {k["mu"]}; display: flex">{ic(NEER, 20)}</span>'
    naam = lambda n: f'<p style="margin: 16px 24px 7px; font-size: 14px; color: {k["mu"]}">{n}</p>'
    h = (f'<div style="padding: 40px 24px 2px"><h1 style="margin: 0 0 4px; font-size: 24px; line-height: 1.2; font-weight: 500; letter-spacing: -.8px">Zo wordt elk veld</h1><p style="margin: 0; font-size: 15px; color: {k["mu"]}">Een overzicht, geen scherm van de app.</p></div>'
         + naam('Leeg') + veld(k, 'Naam') + naam('Je typt') + veld(k, 'Naam', 'Face pu', typt=True)
         + naam('Ingevuld') + veld(k, 'Naam', 'Face pull met band') + naam('Iets vergeten') + veld(k, 'Naam', fout='Geef de oefening een naam.')
         + naam('Kiezen uit een lijst') + veld(k, 'Eenheid', 'g', rechts=neer)
         + naam('Getallen samen') + getallen(k, [('Eiwit', '31', 'g', False), ('Koolhydraten', '12', 'g', True), ('Vet', '', 'g', False)]))
    return doek(k, 860, h)


def product(t):
    k = KLEUR[t]
    h = (kop(k, 'Product', MEER(k) + pil(k, 'Opslaan')) + '<div style="height: 18px"></div>'
         + f'<button type="button" style="margin: 0 12px 8px; min-height: 48px; border: 0; border-radius: 24px; background: {k["tegel"]}; color: {k["tx"]}; display: flex; align-items: center; justify-content: center; gap: 10px; font-size: 15px; font-weight: 600; flex-shrink: 0">{ic(FOTO, 21)}Foto van het etiket</button>'
         + veld(k, 'Naam', 'Kipfilet') + GAT + veld(k, 'Merk, mag leeg') + GAT + veld(k, 'Barcode, mag leeg', rechts=f'<span style="color: {k["mu"]}; display: flex">{ic('<path d="M4 8V5h3M17 5h3v3M20 16v3h-3M7 19H4v-3M8 9v6M12 9v6M16 9v6"/>', 24)}</span>')
         + titel(k, 'Per 100 g') + getallen(k, [('Energie', '165', 'kcal', False), ('Eiwit', '31', 'g', True), ('Koolhydraten', '', 'g', False), ('Vet', '4', 'g', False), ('Vezels', '', 'g', False)])
         + titel(k, 'Een portie', 'mag leeg') + veld(k, 'Naam', hint='bijvoorbeeld 1 boterham') + GAT + getallen(k, [('Gewicht', '', 'g', False)]))
    return doek(k, 920, h)


def snel(t):
    k = KLEUR[t]
    keuze = ''.join(f'<span style="padding: 10px 12px; border-radius: 20px; font-size: 14px; font-weight: 600; background: {k["aan"] if n == "Middag" else k["tegel"]}; color: {k["aantx"] if n == "Middag" else k["tx"]}">{n}</span>' for n in ('Ontbijt', 'Middag', 'Avond', 'Tussendoor'))
    i = (veld(k, 'Naam, mag leeg', blad=True) + GAT + getallen(k, [('Energie', '450', 'kcal', True), ('Eiwit', '', 'g', False), ('Koolhydraten', '', 'g', False), ('Vet', '', 'g', False)], blad=True)
         + f'<div style="display: flex; gap: 6px; padding: 16px 12px 4px">{keuze}</div>')
    return doek(k, 800, blad(k, 'Snel toevoegen', 'Alleen de energie moet erin.', i, 'Toevoegen', product(t)))


def supplement(t):
    k = KLEUR[t]
    neer = f'<span style="color: {k["mu"]}; display: flex">{ic(NEER, 20)}</span>'
    dagen = ''.join(f'<span style="flex: 1; height: 36px; border-radius: 18px; background: {k["aan"]}; color: {k["aantx"]}; display: flex; align-items: center; justify-content: center; font-size: 13px; font-weight: 600">{d}</span>' for d in 'MDWDVZZ')
    h = (kop(k, 'Bewerken', MEER(k) + pil(k, 'Opslaan')) + '<div style="height: 18px"></div>' + veld(k, 'Naam', 'Creatine') + GAT
         + f'<div style="display: flex; gap: 8px; margin: 0 12px">{veld(k, "Dosis", "5", breed=True)}{veld(k, "Eenheid", "g", rechts=neer, breed=True)}</div>'
         + titel(k, 'Wanneer') + kaart(k, f'<div style="padding: 14px 14px 14px"><div style="display: flex; justify-content: space-between; font-size: 16px; padding: 0 2px 12px"><span style="font-weight: 500">08:00</span><span style="color: {k["link"]}; font-weight: 600">5 g</span></div><div style="display: flex; gap: 4px">{dagen}</div></div>')
         + f'<button type="button" style="margin: 2px 12px 0; min-height: 48px; padding: 0 12px; border: 0; background: transparent; color: {k["link"]}; display: flex; align-items: center; gap: 10px; font-size: 15px; font-weight: 600; flex-shrink: 0">{ic(PLUS, 20)}Moment toevoegen</button>'
         + '<div style="display: flex; gap: 6px; padding: 4px 12px 0">' + ''.join(f'<span style="padding: 10px 14px; border-radius: 20px; font-size: 14px; font-weight: 600; background: {k["aan"] if n == "Maakt niet uit" else k["tegel"]}; color: {k["aantx"] if n == "Maakt niet uit" else k["tx"]}">{n}</span>' for n in ('Bij het eten', 'Nuchter', 'Maakt niet uit')) + '</div>'
         + titel(k, 'Voorraad') + getallen(k, [('Nog in huis', '60', 'g', False)]) + f'<p style="margin: 8px 24px 0; font-size: 14px; color: {k["mu"]}">Gaat omlaag met elke dosis. Nog een week over? Dan krijg je een melding.</p>'
         + titel(k, 'Tot wanneer') + veld(k, 'Laatste dag', 'Geen einddatum', rechts=neer) + GAT + veld(k, 'Notitie, mag leeg'))
    return doek(k, 910, h)


def naamgeven(t):
    k = KLEUR[t]
    d = (f'<div aria-hidden="true" style="position: absolute; inset: 0; background: {k["waas"]}"></div>'
         f'<div style="position: absolute; left: 32px; right: 32px; top: 236px; padding: 24px 0 18px; border-radius: 26px; background: {k["vel"]}; box-shadow: 0 16px 50px rgba(0,0,0,.35)"><h2 style="margin: 0 24px 16px; font-size: 22px; line-height: 1.2; font-weight: 500; letter-spacing: -.6px">Nieuwe map</h2>'
         + veld(k, 'Naam', typt=True, hint='bijvoorbeeld Benen', blad=True)
         + f'<div style="display: flex; justify-content: flex-end; gap: 6px; padding: 18px 16px 0"><button type="button" style="min-height: 48px; padding: 0 14px; border: 0; background: transparent; color: {k["link"]}; font-size: 15px; font-weight: 600">Annuleren</button>{pil(k, "Opslaan", True)}</div></div>')
    return doek(k, 800, f'<div aria-hidden="true" style="position: absolute; inset: 0; overflow: hidden">{formulier(t, True)}</div>' + d)


BLADEN = [
    ('186', 'eigen-leeg', 'Eigen oefening, nog leeg', lambda t: formulier(t, False)),
    ('187', 'eigen-ingevuld', 'Eigen oefening, ingevuld', lambda t: formulier(t, True)),
    ('188', 'hoofdspier', 'Hoofdspier kiezen', hoofdspier),
    ('189', 'werken-mee', 'Welke spieren werken mee', meewerkers),
    ('190', 'hoe', 'Hoe doe je ze', waarmee),
    ('191', 'grafiek', 'Grafiek, met de knop vrij', lambda t: grafiek(t, False)),
    ('192', 'grafiek-keuze', 'Grafiek, met vinkje in het menu', lambda t: grafiek(t, True)),
    ('193', 'info', 'Info, met een naam', info),
    ('194', 'namen', 'Namen, nu en straks', namen),
    ('195', 'groot-eigen', 'Eigen oefening, grote letters', lambda t: formulier(t, True, 1.4)),
    ('196', 'groot-hoe', 'Hoe doe je ze, grote letters', lambda t: waarmee(t, 1.4)),
    ('197', 'velden', 'Zo wordt elk veld', velden),
    ('198', 'velden-product', 'Product', product),
    ('199', 'velden-snel', 'Snel toevoegen', snel),
    ('200', 'velden-supplement', 'Supplement', supplement),
    ('201', 'velden-naam', 'Een naam geven', naamgeven),
]
KOP = '<!doctype html><meta charset="utf-8"><link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Geist:wght@300..700&display=swap"><style>body{margin:0;background:#fff}button{font-family:inherit}</style>'
if __name__ == '__main__':
    index = ''
    for nr, naam, tt, f in BLADEN:
        index += f'<h2>{nr}. {tt}</h2><div class="paar">'
        for thema in KLEUR:
            b = f(thema)
            open(os.path.join(HIER, f'{nr}-{naam}-{thema}.html'), 'w', encoding='utf-8', newline='\n').write(KOP + f'<title>{nr}. {tt}</title>' + b + '\n')
            index += b
            if CANVAS:
                hoog = re.search(r'height: (\d+)px', b)[1]
                ac = KLEUR[thema]['link']
                bord = f'Tweeentwintig{thema.capitalize()}{"".join(x.capitalize() for x in naam.split("-"))}'
                open(os.path.join(CANVAS, bord + '.dc.html'), 'w', encoding='utf-8', newline='\n').write(f'''<!doctype html>
<html lang="nl">
<head>
<meta charset="utf-8">
<title>{tt}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Geist:wght@300..700&display=swap">
<style>
body{{margin:0}}
a{{color:{ac}}}a:hover{{color:{ac}}}
button{{font-family:inherit;cursor:pointer}}
</style>
</helmet>
{b}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":360,"height":{hoog}}}}}'>
class Component extends DCLogic {{
renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
''')
        index += '</div>\n'
    open(os.path.join(HIER, 'index.html'), 'w', encoding='utf-8', newline='\n').write(KOP + '<title>FitLog, ronde 22</title><style>main{padding:28px 24px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;flex-wrap:wrap;gap:24px;align-items:flex-start}</style><main><h1>Ronde 22: een eigen oefening, de grafiek en de namen</h1>' + index + '</main>\n')
