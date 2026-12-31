# Ronde 25: je nacht vanzelf ingevuld, uit wanneer het scherm van je gsm aan en uit ging.
#   python teken25.py [map voor de borden van het canvas]
# De bouwstenen komen uit teken24.py, teken23.py en teken22.py.
import importlib.util
import os
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
CANVAS = sys.argv[1] if len(sys.argv) > 1 else None
_argv, sys.argv = sys.argv, sys.argv[:1]
_s = importlib.util.spec_from_file_location('teken24', os.path.join(HIER, '..', 'ronde24', 'teken24.py'))
r24 = importlib.util.module_from_spec(_s)
_s.loader.exec_module(r24)
sys.argv = _argv
r23, r22 = r24.r23, r24.r22
KLEUR, ic, doek, kaart, kop, titel, blad, PLUS, PIJL, VINK, POTLOOD, MAAN, icoonknop, knop0 = (getattr(r23, n) for n in 'KLEUR ic doek kaart kop titel blad PLUS PIJL VINK POTLOOD MAAN icoonknop knop0'.split())
INFO = '<circle cx="12" cy="12" r="8.500"/><path d="M12 11v5M12 7.800v.2"/>'
ZON = '<circle cx="12" cy="12" r="4"/><path d="M12 3v2M12 19v2M3 12h2M19 12h2M5.600 5.600l1.400 1.400M17 17l1.400 1.400M18.400 5.600L17 7M7 17l-1.400 1.400"/>'
GSM = '<rect x="7" y="3" width="10" height="18" rx="2.500"/><path d="M11 18h2"/>'
OOGUIT = '<path d="M3 12c2.500-4 5.500-6 9-6s6.500 2 9 6c-2.500 4-5.500 6-9 6s-6.500-2-9-6z"/><circle cx="12" cy="12" r="2.500"/><path d="M4 4l16 16"/>'
SLOT = '<rect x="5" y="10.500" width="14" height="9.500" rx="2.500"/><path d="M8 10.500V8a4 4 0 0 1 8 0v2.500"/>'


def rij(k, naam, onder='', rechts='', icoon='', eerste=False, s=1, dik=False):
    ico = f'<span style="display: flex; color: {k["mu"]}; flex-shrink: 0">{ic(icoon, 22)}</span>' if icoon else ''
    return (f'<div style="min-height: 52px; padding: 12px 16px; box-sizing: border-box; {"" if eerste else "border-top: 1px solid " + k["lijn"] + "; "}display: flex; align-items: center; gap: 14px">{ico}'
            f'<span style="flex: 1; min-width: 0"><span style="display: block; font-size: {16 * s:g}px; line-height: 1.35; font-weight: {600 if dik else 400}">{naam}</span>'
            + (f'<span style="display: block; margin-top: 1px; font-size: {14 * s:g}px; line-height: 1.35; color: {k["mu"]}">{onder}</span>' if onder else '') + f'</span>{rechts}</div>')


def pijl(k):
    return f'<span style="display: flex; color: {k["mu"]}">{ic(PIJL, 20)}</span>'


def icoon(k, p):
    return f'<span style="display: flex; color: {k["mu"]}">{ic(p, 20)}</span>'


def schuif(k, aan):
    return (f'<span style="width: 52px; height: 32px; box-sizing: border-box; border-radius: 16px; flex-shrink: 0; position: relative; background: {k["aan"] if aan else k["tegel"]}; border: 2px solid {k["aan"] if aan else k["rand"]}">'
            f'<i style="position: absolute; top: 50%; {"right: 3px" if aan else "left: 5px"}; width: {22 if aan else 14}px; height: {22 if aan else 14}px; margin-top: {-11 if aan else -7}px; border-radius: 11px; background: {k["aantx"] if aan else k["rand"]}"></i></span>')


def knop(k, tekst, s=1):
    return f'<div style="padding: 0 12px; flex-shrink: 0"><button type="button" style="width: 100%; min-height: 52px; border: 0; border-radius: 26px; background: {k["aan"]}; color: {k["aantx"]}; font-size: {16 * min(s, 1.2):g}px; font-weight: 600">{tekst}</button></div>'


def tekst(k, x, s=1, boven=14):
    return f'<p style="margin: {boven}px 24px 0; font-size: {14 * s:g}px; line-height: 1.45; color: {k["mu"]}">{x}</p>'


def spieren(k, s=1):
    def b(n, deel, over):
        kl = k['groen'] if deel == 100 else k['link']
        return (f'<div style="min-height: 48px; padding: 0 16px; {"" if n == "Lats" else "border-top: 1px solid " + k["lijn"] + "; "}display: flex; align-items: center; gap: 12px; font-size: {15 * s:g}px"><span style="width: {96 * min(s, 1.2):g}px">{n}</span>'
                f'<span style="flex: 1; height: 4px; border-radius: 2px; background: {k["lijn"]}"><i style="display: block; width: {deel}%; height: 4px; border-radius: 2px; background: {kl}"></i></span><span style="width: {86 * min(s, 1.2):g}px; text-align: right; color: {kl if deel == 100 else k["mu"]}">{over}</span></div>')
    return kaart(k, b('Lats', 68, 'Nog 21 u') + b('Bovenrug', 70, 'Nog 20 u') + b('Schouders', 100, 'Hersteld') + b('Biceps', 100, 'Hersteld'))


def herstelkop(k, s=1):
    return f'<header style="padding: 38px 8px 0 24px; display: flex; align-items: center; flex-shrink: 0"><h1 style="margin: 0; flex: 1; font-size: {22 * min(s, 1.15):g}px; line-height: 1.15; font-weight: 500; letter-spacing: -.6px">Herstel</h1>{icoonknop(k, INFO, "Over Herstel")}</header>'


def herstel(t, hoe, s=1, los=False):
    """hoe: 'leeg' (nog niet aan), 'nacht' (vanzelf ingevuld), 'geen' (niets gevonden)."""
    k = KLEUR[t]
    if hoe == 'leeg':
        r = (rij(k, 'Afgelopen nacht invullen', 'Korte nachten rekken je herstel; lange maken het niet korter.', icoon(k, PLUS), eerste=True, s=s)
             + rij(k, 'Vanzelf, met je gsm', rechts=pijl(k), dik=True, s=s) + rij(k, 'Van je horloge', rechts=pijl(k), dik=True, s=s))
    elif hoe == 'nacht':
        r = (rij(k, '7 u 20 geslapen', '23:10 tot 06:30, slaapscore 83<br>Geschat met je gsm', icoon(k, POTLOOD), eerste=True, s=s)
             + rij(k, 'Alle nachten', rechts=pijl(k), dik=True, s=s))
    else:
        r = (rij(k, 'Afgelopen nacht invullen', 'Je scherm bleef niet lang genoeg uit om een nacht te herkennen.', icoon(k, PLUS), eerste=True, s=s)
             + rij(k, 'Alle nachten', rechts=pijl(k), dik=True, s=s))
    opening = {'leeg': 'Je spieren zijn hersteld.', 'nacht': 'Je spieren zijn hersteld, 7 u 20 geslapen.', 'geen': 'Je spieren zijn hersteld.'}[hoe]
    h = (herstelkop(k, s) + f'<div style="padding: 18px 24px 0; flex-shrink: 0"><div style="font-size: {27 * min(s, 1.15):g}px; line-height: 1.2; font-weight: 500; letter-spacing: -.8px">Klaar voor Push</div><div style="margin-top: 4px; font-size: {14 * s:g}px; color: {k["mu"]}">{opening}</div></div>'
         + titel(k, 'Per spiergroep', s=s) + f'<div style="flex-shrink: 0">{spieren(k, s)}</div>' + titel(k, 'Afgelopen nacht', s=s) + f'<div style="flex-shrink: 0">{kaart(k, r)}</div>')
    return h if los else doek(k, 800 if s == 1 else 860, h)


def aanzetten(t, s=1):
    k = KLEUR[t]
    lees = (rij(k, 'Wanneer je scherm aan en uit ging', 'De langste rust in de nacht is je slaap.', icoon=GSM, eerste=True, s=s)
            + rij(k, 'Niet welke apps je gebruikt', 'Android geeft dat mee, maar FitLog slaat het over en bewaart het niet.', icoon=OOGUIT, s=s)
            + rij(k, 'Het blijft op je gsm', 'FitLog bewaart alleen je nacht: twee tijden.', icoon=SLOT, s=s))
    h = (kop(k, 'Slaap met je gsm', s=min(s, 1.1)) + f'<div style="padding: 20px 24px 0; font-size: {24 * min(s, 1.2):g}px; line-height: 1.25; font-weight: 500; letter-spacing: -.6px">Je nacht staat er al als je opstaat</div>'
         + tekst(k, 'FitLog kijkt ’s ochtends hoe lang je scherm uit bleef en vult je nacht in. Klopt het niet, dan pas je het aan.', s, 8)
         + titel(k, 'Wat FitLog leest', s=s) + f'<div style="flex-shrink: 0">{kaart(k, lees)}</div>'
         + tekst(k, 'Android noemt dit Gebruikstoegang. Zet FitLog daar aan.', s, 20) + '<div style="height: 14px; flex-shrink: 0"></div>' + knop(k, 'Toegang geven', s)
         + f'<div style="text-align: center"><button type="button" style="{knop0}min-height: 48px; padding: 0 16px; font-size: {15 * s:g}px; font-weight: 600">Het lukt niet</button></div>')
    return doek(k, 800 if s == 1 else 1010, h)


def lukt_niet(t):
    k = KLEUR[t]
    def stap(n, x, y):
        return (f'<div style="padding: 10px 24px; display: flex; gap: 14px"><span style="width: 28px; height: 28px; border-radius: 14px; background: {k["tegel"]}; display: flex; align-items: center; justify-content: center; font-size: 14px; font-weight: 600; flex-shrink: 0">{n}</span>'
                f'<span style="flex: 1; font-size: 16px; line-height: 1.35; padding-top: 3px">{x}<span style="display: block; margin-top: 2px; font-size: 14px; color: {k["mu"]}">{y}</span></span></div>')
    i = (stap(1, 'Probeer FitLog eerst aan te zetten', 'Pas als Android het geweigerd heeft, verschijnt de keuze van stap 2.')
         + stap(2, 'Open de app-info van FitLog', 'Tik rechtsboven op de drie puntjes en kies Beperkte instellingen toestaan.')
         + stap(3, 'Kom terug en geef de toegang', 'Dit hoef je maar één keer te doen.'))
    achter = aanzetten(t)
    return doek(k, 800, blad(k, 'Houdt Android het tegen?', 'Dat doet Android bij apps die niet uit de Play Store komen.', i, 'App-info openen', achter))


def staat_aan(t):
    k = KLEUR[t]
    nachten = (rij(k, 'Vandaag', '23:10 tot 06:30', '<span style="font-size: 16px">7 u 20</span>', eerste=True) + rij(k, 'Gisteren', '23:45 tot 07:05', '<span style="font-size: 16px">7 u 20</span>')
               + rij(k, 'Dinsdag 29 december', '00:20 tot 07:00', '<span style="font-size: 16px">6 u 40</span>') + rij(k, 'Alle nachten', rechts=pijl(k), dik=True))
    h = (kop(k, 'Slaap met je gsm') + '<div style="height: 14px; flex-shrink: 0"></div>' + f'<div style="flex-shrink: 0">{kaart(k, rij(k, "Je nacht vanzelf invullen", "Elke ochtend, als je FitLog opent.", schuif(k, True), eerste=True))}</div>'
         + titel(k, 'Al gevonden') + f'<div style="flex-shrink: 0">{kaart(k, nachten)}</div>'
         + tekst(k, 'Wat je zelf invult, blijft altijd staan. Een nacht van je horloge gaat ook voor.')
         + tekst(k, 'Je gsm meet niet of je echt slaapt, alleen of je scherm uit was. Lig je lang wakker, dan telt dat mee.', boven=10))
    return doek(k, 800, h)


def aanpassen(t):
    k = KLEUR[t]
    def tijd(p, n, u):
        return f'<div style="min-height: 56px; padding: 0 24px; display: flex; align-items: center; gap: 16px; font-size: 16px"><span style="display: flex; color: {k["mu"]}">{ic(p, 24)}</span><span style="flex: 1">{n}</span><span style="font-size: 18px; font-weight: 600">{u}</span></div>'
    snel = ''.join(f'<span style="flex: 1; min-height: 48px; border-radius: 24px; background: {k["tegel"]}; display: flex; align-items: center; justify-content: center; font-size: 15px; font-weight: 600">{n}</span>' for n in ('+15 min', '+30 min', '+1 uur'))
    i = (tijd(MAAN, 'In slaap gevallen', '23:10') + f'<div style="padding: 2px 24px 8px 64px; font-size: 14px; color: {k["mu"]}">Viel je later in slaap?</div><div style="display: flex; gap: 8px; padding: 0 16px 10px">{snel}</div>'
         + tijd(ZON, 'Wakker geworden', '06:30') + f'<p style="margin: 8px 24px 0; font-size: 14px; line-height: 1.45; color: {k["mu"]}">Geschat met je gsm. Om 03:12 keek je even; dat telt niet als wakker.</p>')
    b = blad(k, 'Afgelopen nacht', 'Samen 7 u 20 slaap.', i, 'Opslaan', herstel(t, 'nacht', los=True))
    weg = f'<div style="text-align: center; padding-top: 6px"><button type="button" style="{knop0}min-height: 48px; padding: 0 16px; font-size: 15px; font-weight: 600; color: {r23.ROOD[t]}">Deze nacht verwijderen</button></div>'
    assert b.endswith('</div>')
    return doek(k, 800, b[:-6] + weg + '</div>')


BLADEN = [
    ('242', 'herstel-leeg', 'Herstel: nieuw is Vanzelf, met je gsm', lambda t: herstel(t, 'leeg')),
    ('243', 'aanzetten', 'Aanzetten, met wat FitLog leest', aanzetten),
    ('244', 'lukt-niet', 'Als Android het tegenhoudt', lukt_niet),
    ('245', 'staat-aan', 'Het staat aan', staat_aan),
    ('246', 'herstel-nacht', '’s Ochtends: je nacht staat er al', lambda t: herstel(t, 'nacht')),
    ('247', 'aanpassen', 'Aanpassen met één tik', aanpassen),
    ('248', 'herstel-geen', 'Geen nacht herkend', lambda t: herstel(t, 'geen')),
    ('249', 'aanzetten-groot', 'Aanzetten, grote letters', lambda t: aanzetten(t, 1.3)),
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
    open(os.path.join(HIER, 'index.html'), 'w', encoding='utf-8', newline='\n').write(r22.KOP + '<title>FitLog, ronde 25</title><style>main{padding:28px 24px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;flex-wrap:wrap;gap:24px;align-items:flex-start}</style><main><h1>Ronde 25: je nacht vanzelf ingevuld</h1>' + index + '</main>\n')
    if CANVAS:
        def stapel(bladen, van, tot, naam_, tt):
            """Donker boven, licht eronder, in één bord: het canvas zit aan zijn aantal bestanden."""
            r23.BLADEN, r23.CANVAS = bladen, CANVAS
            (a, w, h), (b, _, h2) = r23.rijtje('donker', van, tot), r23.rijtje('licht', van, tot)
            r23.bord(naam_, tt, f'<div style="width: {w}px; height: {h + 60 + h2}px">{a}<div style="height: 60px"></div>{b}</div>', w, h + 60 + h2, KLEUR['donker']['link'])
            print(f'{naam_}.dc.html', w, h + 60 + h2, tt, sep='|')
        stapel(BLADEN, 242, 249, 'VijfentwintigSlaap', 'Je nacht vanzelf ingevuld, donker en licht')
        stapel(r24.BLADEN, 235, 237, 'VierentwintigDonkerTabs', 'Drukken op een tabblad, donker en licht')
