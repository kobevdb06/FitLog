# Ronde 24: de coach past de lopende training aan, gesprekken met een naam, en de druk op een tabblad.
#   python teken24.py [map voor de borden van het canvas]
# De bouwstenen komen uit teken23.py en teken22.py.
import importlib.util
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
CANVAS = sys.argv[1] if len(sys.argv) > 1 else None
_argv, sys.argv = sys.argv, sys.argv[:1]
_s = importlib.util.spec_from_file_location('teken23', os.path.join(HIER, '..', 'ronde23', 'teken23.py'))
r23 = importlib.util.module_from_spec(_s)
_s.loader.exec_module(r23)
sys.argv = _argv
r22 = r23.r22
KLEUR, ic, doek, kaart, PLUS, PIJL, VINK, ZOEK, POTLOOD, CHAT, icoonknop, knop0 = (getattr(r23, n) for n in 'KLEUR ic doek kaart PLUS PIJL VINK ZOEK POTLOOD CHAT icoonknop knop0'.split())
PUNTJES = r22.PUNTJES
MENU = '<path d="M4 6h16M4 12h16M4 18h16"/>'
PIJLOP = '<path d="M12 19V5M6 11l6-6 6 6"/>'
SPEEL = '<path d="M8 6v12l10-6z" fill="currentColor"/>'


def coachkop(k, naam, s=1):
    return (f'<header style="padding: 38px 4px 0; display: flex; align-items: center; flex-shrink: 0">{icoonknop(k, MENU, "Gesprekken")}'
            f'<div style="flex: 1; min-width: 0; margin-left: 4px"><h1 style="margin: 0; font-size: {27 * min(s, 1.15):g}px; line-height: 1.15; font-weight: 500; letter-spacing: -.8px">Coach</h1>'
            f'<div style="font-size: {14 * s:g}px; line-height: 1.35; color: {k["mu"]}; white-space: nowrap; overflow: hidden; text-overflow: ellipsis">{naam}</div></div>{icoonknop(k, POTLOOD, "Nieuw gesprek", 22)}{icoonknop(k, PUNTJES, "Meer")}</header>')


def vraagbalk(k):
    return (f'<div style="position: absolute; left: 12px; right: 12px; bottom: 24px; min-height: 58px; box-sizing: border-box; padding: 5px 5px 5px 16px; border-radius: 29px; background: {k["vel"]}; box-shadow: {k["scha"]}; display: flex; align-items: center; gap: 14px; color: {k["mu"]}">'
            f'{ic(PLUS, 22)}<span style="flex: 1; font-size: 15px">Vraag je coach</span><span style="width: 48px; height: 48px; border-radius: 24px; background: {k["aan"]}; color: {k["aantx"]}; display: flex; align-items: center; justify-content: center">{ic(PIJLOP, 22)}</span></div>')


def regel(k, naam, waarde, was='', s=1):
    onder = f'<span style="display: block; font-size: {14 * s:g}px; color: {k["mu"]}">was {was}</span>' if was else ''
    return (f'<div style="display: flex; justify-content: space-between; gap: 16px; margin-top: 5px; font-size: {15 * s:g}px; line-height: 1.4"><span style="color: {k["mu"]}">{naam}</span>'
            f'<span style="text-align: right">{waarde}{onder}</span></div>')


def voorstel(t, klaar=False, s=1):
    k = KLEUR[t]
    kopje = lambda n, nieuw='': f'<div style="margin-top: 16px; font-size: {16 * s:g}px; line-height: 1.35; font-weight: 600">{n}</div>' + (f'<div style="font-size: {14 * s:g}px; color: {k["mu"]}">{nieuw}</div>' if nieuw else '')
    if klaar:
        voet = (f'<div style="margin-top: 14px; min-height: 48px; display: flex; align-items: center; gap: 8px; font-size: {15 * s:g}px"><span style="color: {k["groen"]}; display: flex">{ic(VINK, 22)}</span><span style="flex: 1">Toegepast</span>'
                f'<button type="button" style="{knop0}min-height: 48px; padding: 0 4px; color: {k["link"]}; font-weight: 600">Bekijken</button></div>')
    else:
        voet = (f'<button type="button" style="width: 100%; margin-top: 18px; min-height: 52px; border: 0; border-radius: 26px; background: {k["aan"]}; color: {k["aantx"]}; font-size: {15 * s:g}px; font-weight: 600">Toepassen</button>'
                f'<div style="margin-top: 10px; font-size: {14 * s:g}px; color: {k["mu"]}">Afvinken doe je zelf.</div>')
    inhoud = (f'<div style="padding: 14px 16px 16px"><div style="font-size: {14 * s:g}px; color: {k["mu"]}">Voorstel: je training</div><div style="margin-top: 4px; font-size: {15 * s:g}px">Vorige keer haalde je alle sets.</div>'
              + kopje('Bench Press') + regel(k, 'Set 2', '82,5 kg × 8', '80 kg × 8', s) + regel(k, 'Set 3', '82,5 kg × 8', '80 kg × 8', s) + regel(k, 'Set 4, nieuw', '60 kg × 12', s=s)
              + kopje('Cable Fly', 'Nieuwe oefening') + regel(k, 'Set 1', '15 kg × 12', s=s) + regel(k, 'Set 2', '15 kg × 12', s=s) + voet + '</div>')
    vraag = (f'<div style="align-self: flex-end; max-width: 282px; box-sizing: border-box; margin: 20px 16px 0 0; padding: 10px 16px; border-radius: 20px 20px 6px 20px; background: {k["tegel"]}; font-size: {15 * s:g}px">Mag ik zwaarder? En zet er een oefening voor mijn borst bij.</div>')
    h = coachkop(k, 'Push, 30 dec', s) + vraag + f'<div style="margin: 14px 20px 10px; font-size: {15 * s:g}px">Ja. Kijk even na of dit klopt.</div>' + f'<div style="flex-shrink: 0">{kaart(k, inhoud)}</div>'
    return doek(k, 1010 if s > 1 else 800, h + vraagbalk(k))


def gesprekken(t):
    k = KLEUR[t]
    def g(naam, aan=False):
        return (f'<div style="min-height: 48px; padding: 0 4px 0 14px; border-radius: 16px; {"background: " + k["tegel"] + "; font-weight: 600; " if aan else ""}display: flex; align-items: center; gap: 12px; font-size: 15px"><span style="display: flex; color: {k["tx"] if aan else k["mu"]}">{ic(CHAT, 20)}</span>'
                f'<span style="flex: 1; min-width: 0; white-space: nowrap; overflow: hidden; text-overflow: ellipsis">{naam}</span><span style="width: 40px; display: flex; justify-content: center; color: {k["mu"]}">{ic(PUNTJES, 20)}</span></div>')
    kopje = lambda n: f'<div style="margin: 18px 14px 6px; font-size: 14px; color: {k["mu"]}">{n}</div>'
    lade = (f'<div style="position: absolute; left: 0; top: 0; bottom: 0; width: 306px; box-sizing: border-box; padding: 42px 12px 0; border-radius: 0 28px 28px 0; background: {k["vel"]}">'
            f'<div style="padding: 4px; border-radius: 24px; background: {k["bg"]}; display: grid; grid-template-columns: 1fr 1fr; text-align: center; font-size: 14px"><span style="padding: 9px 0; border-radius: 20px; background: {k["tegel"]}; font-weight: 600">Chats</span><span style="padding: 9px 0; color: {k["mu"]}">Schema\'s</span></div>'
            f'<div style="margin-top: 10px; min-height: 48px; padding: 0 16px; border-radius: 24px; background: {k["bg"]}; color: {k["mu"]}; display: flex; align-items: center; gap: 14px; font-size: 15px">{ic(ZOEK, 20)}Zoek in gesprekken</div>'
            f'<div style="margin-top: 10px; min-height: 48px; padding: 0 14px; display: flex; align-items: center; gap: 12px; font-size: 15px; font-weight: 600">{ic(PLUS, 20)}Nieuw gesprek</div>'
            + kopje('Vandaag') + g('Vraag over eten', True) + g('Zwaarder op bench') + kopje('Afgelopen week') + g('Stijve schouder') + g('Slaap en herstel') + g('Oefening voor je rug') + '</div>')
    return doek(k, 800, coachkop(k, 'Vraag over eten') + f'<div style="position: absolute; inset: 0; background: {k["waas"]}"></div>' + lade)


def trainen(t, hoe, s=1):
    """hoe: 'nu' (grijs vlak achter het woord), 'druk' (het woord licht op), 'los' (de lijn staat eronder)."""
    k = KLEUR[t]
    def tab(n):
        aan = n == ("Schema's" if hoe == 'los' else 'Workouts')
        druk = n == "Schema's" and hoe in ('nu', 'druk')
        kleur = k['tx'] if aan or (druk and hoe == 'druk') else k['mu']
        vlak = f'background: {"rgba(255,255,255,.12)" if t == "donker" else "rgba(20,28,45,.12)"}; ' if druk and hoe == 'nu' else ''
        vinger = (f'<i style="position: absolute; left: 50%; top: 50%; width: 38px; height: 38px; margin: -19px 0 0 -19px; border-radius: 19px; border: 2px dashed {k["link"]}; box-sizing: border-box"></i>' if druk else '')
        return f'<span style="position: relative; height: 48px; display: flex; align-items: center; box-sizing: border-box; {vlak}font-size: {15 * s:g}px; font-weight: {600 if aan else 500}; color: {kleur}{"; box-shadow: inset 0 -2px 0 " + k["tx"] if aan else ""}">{n}{vinger}</span>'
    kop = (f'<header style="padding: 38px 4px 0 24px; display: flex; align-items: center"><h1 style="margin: 0; flex: 1; font-size: 28px; line-height: 1.2; font-weight: 500; letter-spacing: -.8px">Trainen</h1>{icoonknop(k, ZOEK, "Zoeken")}{icoonknop(k, PLUS, "Toevoegen")}{icoonknop(k, PUNTJES, "Meer")}</header>'
           f'<nav style="padding: 0 24px; border-bottom: 1px solid {k["lijn"]}; display: flex; gap: 24px">{tab("Workouts")}{tab("Schema" + chr(39) + "s")}{tab("Cardio")}</nav>')
    if hoe == 'los':
        onder = f'<div style="padding: 20px 24px"><div style="font-size: 14px; color: {k["mu"]}">Loopt nu</div><div style="font-size: 26px; line-height: 1.25; font-weight: 500; letter-spacing: -.6px">Winterschema</div><div style="font-size: 14px; color: {k["mu"]}">Week 3 van 8</div></div>'
    else:
        onder = (f'<div style="padding: 20px 24px; display: flex; align-items: center"><div style="flex: 1"><div style="font-size: 14px; color: {k["mu"]}">Vandaag gepland</div><div style="font-size: 26px; line-height: 1.25; font-weight: 500; letter-spacing: -.6px">Push</div><div style="font-size: 14px; color: {k["mu"]}">4 oefeningen, ±35 min</div></div>'
                 f'<button type="button" style="min-height: 50px; padding: 0 24px; border: 0; border-radius: 25px; background: {k["aan"]}; color: {k["aantx"]}; font-size: 15px; font-weight: 600; display: flex; align-items: center; gap: 8px">{ic(SPEEL, 16)}Start</button></div>')
    return doek(k, 300, kop + onder)


def balkonder(k, t, door):
    """Het veld, de lopende training en het menu. door: het gesprek loopt erachter door."""
    pil = '#28303E' if t == 'donker' else '#1B2130'
    if door:
        veld = 'rgba(40,48,62,.92)' if t == 'donker' else 'rgba(255,255,255,.92)'
        rand = '' if t == 'donker' else 'border: 1px solid #E1E4EA; '
        grond = ''
    else:
        veld, rand, grond = k['vel'], '', f'background: {k["bg"]}; '
    menu = ''.join(f'<span style="flex: 1; text-align: center; font-size: 13px; color: {k["tx"] if n == "Chat" else k["mu"]}; font-weight: {600 if n == "Chat" else 400}">{n}</span>' for n in ('Start', 'Trainen', 'Voortgang', 'Chat', 'Profiel'))
    return (f'<div style="position: absolute; left: 0; right: 0; bottom: 64px; padding: 0 12px 8px; {grond}">'
            f'<div style="min-height: 58px; box-sizing: border-box; padding: 5px 5px 5px 16px; border-radius: 29px; background: {veld}; {rand}box-shadow: {k["scha"]}; display: flex; align-items: center; gap: 14px; color: {k["mu"]}">{ic(PLUS, 22)}<span style="flex: 1; font-size: 15px">Vraag je coach</span>'
            f'<span style="width: 48px; height: 48px; border-radius: 24px; background: {k["aan"]}; color: {k["aantx"]}; display: flex; align-items: center; justify-content: center">{ic(PIJLOP, 22)}</span></div>'
            f'<div style="margin-top: 20px; min-height: 60px; box-sizing: border-box; padding: 8px 16px; border-radius: 26px; background: {pil}; color: #F1F3F7; display: flex; align-items: center; gap: 14px"><i style="width: 10px; height: 10px; border-radius: 5px; background: #8DB0FF; box-shadow: 0 0 0 5px rgba(141,176,255,.22)"></i>'
            f'<span style="flex: 1"><b style="display: block; font-size: 16px; font-weight: 600; line-height: 1.25">Push</b><span style="font-size: 14px; color: #B8C0CD">3 van 14 sets</span></span><span style="font-size: 20px; font-weight: 500">24:18</span></div></div>'
            f'<div style="position: absolute; left: 0; right: 0; bottom: 0; height: 64px; box-sizing: border-box; padding-top: 22px; border-top: 1px solid {k["lijn"]}; background: {k["bg"]}; display: flex">{menu}</div>')


def doorlopen(t, door):
    k = KLEUR[t]
    vragen = (('Is mijn gewicht goed voor Bench Press?', 'Nu bezig: Push'), ('Bench Press voelt zwaar vandaag, wat doe ik?', 'Nu bezig: Push'), ('Waarmee vervang ik Bench Press als het toestel bezet is?', 'Nu bezig: Push'), ('Hoeveel rust neem ik tussen mijn sets?', 'Nu bezig: Push'), ('Wat eet ik na deze training?', 'Voeding'))
    rijen = ''.join(f'<div style="padding: 13px 16px; {"border-top: 1px solid " + k["lijn"] if i else ""}"><div style="font-size: 15px">{v}</div><div style="font-size: 14px; color: {k["mu"]}">{w}</div></div>' for i, (v, w) in enumerate(vragen))
    return doek(k, 800, coachkop(k, 'Nieuw gesprek') + f'<div style="padding: 22px 24px 16px"><div style="font-size: 24px; font-weight: 500; letter-spacing: -.5px">Vraag je coach</div><div style="margin-top: 6px; font-size: 14px; color: {k["mu"]}">Over trainen, herstel en de app. Onder elk antwoord staat wat hij in je logboek opzocht.</div><div style="margin-top: 22px; font-size: 16px; font-weight: 600">Voor jou, nu</div></div>'
                f'<div style="flex-shrink: 0">{kaart(k, rijen)}</div>' + balkonder(k, t, door))


def schakelaar(t, hoe):
    """hoe: 'nu' (grijs vlak bij het drukken) of 'druk' (het woord licht op)."""
    k = KLEUR[t]
    baan, pil = (k['vel'], '#28303E') if t == 'donker' else ('#EBEEF3', '#FFFFFF')
    def optie(n):
        aan, druk = n == '3 maanden', n == '1 jaar'
        vlak = f'background: {"rgba(255,255,255,.12)" if t == "donker" else "rgba(20,28,45,.12)"}; ' if druk and hoe == 'nu' else f'background: {pil}; ' if aan else ''
        vinger = f'<i style="position: absolute; left: 50%; top: 50%; width: 34px; height: 34px; margin: -17px 0 0 -17px; border-radius: 17px; border: 2px dashed {k["link"]}; box-sizing: border-box"></i>' if druk else ''
        kleur = k['tx'] if aan or (druk and hoe == 'druk') else k['mu']
        return f'<span style="position: relative; flex: 1; height: {48 if druk and hoe == "nu" else 40}px; border-radius: 24px; {vlak}display: flex; align-items: center; justify-content: center; font-size: 14px; font-weight: {600 if aan else 500}; color: {kleur}">{n}{vinger}</span>'
    kop = f'<header style="padding: 42px 24px 0"><h1 style="margin: 0; font-size: 28px; line-height: 1.2; font-weight: 500; letter-spacing: -.8px">Voortgang</h1></header>'
    return doek(k, 300, kop + f'<div style="margin: 18px 24px 0; height: 48px; padding: 0 4px; border-radius: 24px; background: {baan}; display: flex; align-items: center; box-sizing: border-box; flex-shrink: 0">{optie("4 weken")}{optie("3 maanden")}{optie("1 jaar")}</div>'
                f'<div style="padding: 24px 24px"><div style="font-size: 18px; font-weight: 600">Je kracht</div><div style="margin-top: 14px; font-size: 14px; color: {k["mu"]}">Bench Press</div><div style="font-size: 24px; font-weight: 500">+ 5 kg</div></div>')


BLADEN = [
    ('231', 'coach-voorstel', 'De coach stelt een wijziging voor', voorstel),
    ('232', 'coach-toegepast', 'Na Toepassen', lambda t: voorstel(t, True)),
    ('233', 'coach-groot', 'Voorstel, grote letters', lambda t: voorstel(t, s=1.3)),
    ('234', 'gesprekken', 'Elk gesprek een naam', gesprekken),
    ('235', 'tab-nu', 'Eerst: een grijs vlak bij het drukken', lambda t: trainen(t, 'nu')),
    ('236', 'tab-druk', 'Gebouwd: het woord licht op', lambda t: trainen(t, 'druk')),
    ('237', 'tab-los', 'Losgelaten: de lijn staat eronder', lambda t: trainen(t, 'los')),
    ('238', 'coach-stopt', 'Eerst: het gesprek stopt boven het veld', lambda t: doorlopen(t, False)),
    ('239', 'coach-loopt-door', 'Gebouwd: het loopt erachter door', lambda t: doorlopen(t, True)),
    ('240', 'schakelaar-nu', 'Eerst: een grijs vlak bij het drukken', lambda t: schakelaar(t, 'nu')),
    ('241', 'schakelaar-druk', 'Gebouwd: het woord licht op', lambda t: schakelaar(t, 'druk')),
]
r23.BLADEN = BLADEN
r23.CANVAS = CANVAS
TUSSEN = r23.TUSSEN

if __name__ == '__main__':
    index = ''
    for nr, naam_, tt, f in BLADEN:
        index += f'<h2>{nr}. {tt}</h2><div class="paar">'
        for thema in KLEUR:
            b = f(thema)
            open(os.path.join(HIER, f'{nr}-{naam_}-{thema}.html'), 'w', encoding='utf-8', newline='\n').write(r22.KOP + f'<title>{nr}. {tt}</title>' + b + '\n')
            index += b
        index += '</div>\n'
    open(os.path.join(HIER, 'index.html'), 'w', encoding='utf-8', newline='\n').write(r22.KOP + '<title>FitLog, ronde 24</title><style>main{padding:28px 24px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;flex-wrap:wrap;gap:24px;align-items:flex-start}</style><main><h1>Ronde 24: de coach en de tabbladen</h1>' + index + '</main>\n')
    if CANVAS:
        for g, tt, van, tot in (('Coach', 'De coach', 231, 234), ('Tabs', 'Drukken op een tabblad', 235, 237), ('Door', 'De coach loopt door, en de ronde schakelaar', 238, 241)):
            for thema in KLEUR:
                b, w, h = r23.rijtje(thema, van, tot)
                n = f'Vierentwintig{thema.capitalize()}{g}'
                r23.bord(n, f'{tt}, {thema}', b, w, h, KLEUR[thema]['link'])
                print(f'{n}.dc.html', w, h, f'{tt}, {thema}', sep='|')
