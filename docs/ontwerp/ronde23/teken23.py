# Ronde 23: de laatste stukken in de oude stijl. Log voeding, supplement, datum en uur, keuzes, vensters, eigen keuzelijsten.
#   python teken23.py [map voor de borden van het canvas]
# De bouwstenen (velden, kaarten, bladen, spieren, materiaal) komen uit teken22.py.
import importlib.util
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
CANVAS = sys.argv[1] if len(sys.argv) > 1 else None
_argv, sys.argv = sys.argv, sys.argv[:1]
_s = importlib.util.spec_from_file_location('teken22', os.path.join(HIER, '..', 'ronde22', 'teken22.py'))
r22 = importlib.util.module_from_spec(_s)
_s.loader.exec_module(r22)
sys.argv = _argv
KLEUR, ic, doek, kop, pil, titel, kaart, veld, getallen, blad, spier, plaat, PLAAT, SOORT, rij = (getattr(r22, n) for n in 'KLEUR ic doek kop pil titel kaart veld getallen blad spier plaat PLAAT SOORT rij'.split())
PIJL, NEER, PLUS, VINK, MEER, GAT = r22.PIJL, r22.NEER, r22.PLUS, r22.VINK, r22.MEER, r22.GAT

KRUIS = '<path d="M6 6l12 12M18 6L6 18"/>'
ZOEK = '<circle cx="11" cy="11" r="6.500"/><path d="M16 16l4.500 4.500"/>'
POTLOOD = '<path d="M4 20l1-4L16.500 4.500l3 3L8 19z"/>'
BAK = '<path d="M5 7h14M9 7V4.500h6V7M7 7l1 13h8l1-13"/>'
BLIKSEM = '<path d="M13 3L5 14h6l-1 7 8-11h-6z"/>'
WERELD = '<circle cx="12" cy="12" r="8.500"/><path d="M3.500 12h17M12 3.500c5 5 5 12 0 17M12 3.500c-5 5-5 12 0 17"/>'
LINKS = '<path d="M15 5l-7 7 7 7"/>'
MAP = '<path d="M3.500 6h6l2 2.500h9V19h-17z"/>'
MAPUIT = MAP + '<path d="M3 3l18 18"/>'
CHAT = '<path d="M4 5h16v11H9l-5 4z"/>'
WISTEKEN = '<path d="M9 6h11v12H9l-5-6zM12 9.500l5 5M17 9.500l-5 5"/>'
MAAN = '<path d="M19 14.500A8 8 0 0 1 9.500 5 8 8 0 1 0 19 14.500z"/>'
HART = '<path d="M12 20C5 15 3 11.500 3 8.500A4.500 4.500 0 0 1 12 7a4.500 4.500 0 0 1 9 1.500c0 3-2 6.500-9 11.500z"/>'
STER = r22.STER
KLOK = '<circle cx="12" cy="12" r="8.500"/><path d="M12 7v5l3.500 2"/>'
BORD = '<circle cx="12" cy="12" r="8.500"/><circle cx="12" cy="12" r="4.500"/>'
ROOD = {'donker': '#FF8A80', 'licht': '#C62828'}
knop0 = 'padding: 0; border: 0; background: transparent; font: inherit; color: inherit; '


def icoonknop(k, p, naam, s=24, kl=None):
    return f'<button type="button" aria-label="{naam}" style="{knop0}width: 48px; height: 48px; display: flex; align-items: center; justify-content: center; flex-shrink: 0; color: {kl or k["tx"]}">{ic(p, s)}</button>'


# ---- Log voeding

def logkop(k, s=1):
    return (f'<header style="padding: 38px 4px 0; display: flex; align-items: center; flex-shrink: 0">{icoonknop(k, KRUIS, "Sluiten")}'
            f'<button type="button" style="{knop0}margin-left: 8px; flex: 1; min-width: 0; min-height: 52px; text-align: left">'
            f'<span style="display: flex; align-items: center; gap: 6px; font-size: {22 * s:g}px; line-height: 1.15; font-weight: 500; letter-spacing: -.6px">Middag{ic(NEER, 20)}</span>'
            f'<span style="display: block; font-size: {14 * s:g}px; line-height: 1.35; color: {k["mu"]}">Woensdag 23 december</span></button>'
            f'{icoonknop(k, PLUS, "Toevoegen")}</header>')


def tabs(k, namen, aan, s=1):
    return (f'<nav style="display: flex; gap: {24 if s > 1 else 0}px; {"" if s > 1 else "justify-content: space-between; "}padding: 0 24px; border-bottom: 1px solid {k["lijn"]}; flex-shrink: 0; overflow: hidden">'
            + ''.join(f'<span style="padding: 14px 0 13px; white-space: nowrap; font-size: {14 * s:g}px; font-weight: {600 if n == aan else 500}; color: {k["tx"] if n == aan else k["mu"]}{"; box-shadow: inset 0 -3px 0 " + k["tx"] if n == aan else ""}">{n}</span>' for n in namen) + '</nav>')


def zoekveld(k, tekst='', s=1, hint='Zoek een product'):
    c = f'<i style="display: inline-block; width: 2px; height: 19px; margin-left: 1px; vertical-align: -4px; background: {k["link"]}"></i>'
    return (f'<div style="margin: 12px 12px 0; min-height: 50px; padding: 0 {4 if tekst else 16}px 0 16px; border-radius: 25px; background: {k["vel"]}; box-shadow: {k["scha"]}; display: flex; align-items: center; gap: 14px; flex-shrink: 0">'
            f'<span style="color: {k["mu"]}; display: flex">{ic(ZOEK, 21)}</span><span style="flex: 1; font-size: {16 * s:g}px; color: {k["tx"] if tekst else k["mu"]}">{tekst + c if tekst else hint}</span>{icoonknop(k, KRUIS, "Wissen", 20, k["mu"]) if tekst else ""}</div>')


def product(k, naam, eiwit, kcal, eerste, s=1):
    return (f'<button type="button" style="{knop0}width: 100%; min-height: {66 * min(s, 1.2):g}px; padding: 10px 16px; box-sizing: border-box; {"" if eerste else "border-top: 1px solid " + k["lijn"] + "; "}display: flex; align-items: center; gap: 12px; text-align: left">'
            f'<span style="flex: 1; min-width: 0"><span style="display: block; font-size: {16 * s:g}px; line-height: 1.35">{naam}</span><span style="display: block; font-size: {14 * s:g}px; line-height: 1.35; color: {k["mu"]}">{eiwit}</span></span>'
            f'<span style="white-space: nowrap; font-size: {17 * s:g}px; font-weight: 500">{kcal}<span style="font-size: {14 * s:g}px; font-weight: 400; color: {k["mu"]}"> kcal</span></span></button>')


def onderbalk(k, s=1, aan='Zoek'):
    return (f'<div style="position: absolute; left: 0; right: 0; bottom: 0; padding: 10px 12px 28px; background: {k["bg"]}"><div style="padding: 4px; border-radius: 26px; background: {k["vel"]}; box-shadow: {k["scha"]}; display: grid; grid-template-columns: repeat(3, 1fr); text-align: center; font-size: {14 * min(s, 1.2):g}px">'
            + ''.join(f'<span style="padding: 11px 0; border-radius: 22px; {"background: " + k["tegel"] + "; font-weight: 600" if n == aan else "color: " + k["mu"]}">{n}</span>' for n in ('AI-scan', 'Zoek', 'Barcode')) + '</div></div>')


TABS = ('Alles', 'Recent', 'Favoriet', 'Eigen', 'Maaltijden')
RECENT = [('Kipfilet', '31 g eiwit', '165'), ('Volkoren brood', '10 g eiwit', '240'), ('Magere kwark', '10 g eiwit', '60'), ('Havermout', '13 g eiwit', '370')]
ALLES = [('Aardappel, gekookt', '2 g eiwit', '87'), ('Amandelen', '21 g eiwit', '579'), ('Appel', '0,3 g eiwit', '52')]


def log(t, s=1, zoek=False):
    k = KLEUR[t]
    lijst = lambda r: '<div style="flex-shrink: 0">' + kaart(k, ''.join(product(k, *p, i == 0, s) for i, p in enumerate(r))) + '</div>'
    h = logkop(k, s) + tabs(k, TABS, 'Alles', s)
    if zoek:
        actie = lambda p, naam, onder, eerste: (f'<button type="button" style="{knop0}width: 100%; min-height: 66px; padding: 10px 16px; box-sizing: border-box; {"" if eerste else "border-top: 1px solid " + k["lijn"] + "; "}display: flex; align-items: center; gap: 14px; text-align: left"><span style="color: {k["link"]}; display: flex">{ic(p, 22)}</span>'
                 f'<span style="flex: 1"><span style="display: block; font-size: 16px; line-height: 1.35">{naam}</span><span style="display: block; font-size: 14px; line-height: 1.35; color: {k["mu"]}">{onder}</span></span></button>')
        h += zoekveld(k, 'kip', s) + titel(k, 'Gevonden', 'per 100 g', s) + lijst([RECENT[0], ('Kipgehakt', '20 g eiwit', '143')])
        h += titel(k, 'Niet wat je zoekt?', s=s) + kaart(k, actie(WERELD, 'Zoek online', 'Bij Open Food Facts', True) + actie(PLUS, 'Maak "kip" zelf aan', 'Met de cijfers van het etiket', False))
    else:
        h += zoekveld(k, s=s) + titel(k, 'Recent', 'per 100 g', s) + lijst(RECENT) + titel(k, 'Alle producten', s=s) + lijst(ALLES)
    return doek(k, 800, h + onderbalk(k, s))


def keuzerij(k, naam, onder='', aan=False, icoon='', s=1, rechts=''):
    """Eén manier om te tonen wat je koos: een vlak over de hele rij en een vinkje rechts."""
    vink = f'<span style="display: flex; color: {k["tx"]}">{ic(VINK, 24)}</span>' if aan else (f'<span style="font-size: {15 * s:g}px; color: {k["mu"]}">{rechts}</span>' if rechts else '')
    ico = f'<span style="width: 26px; display: flex; justify-content: center; color: {k["tx"] if aan else k["mu"]}; flex-shrink: 0">{icoon}</span>' if icoon else ''
    return (f'<button type="button" aria-pressed="{str(aan).lower()}" style="{knop0}width: 100%; min-height: {60 if onder else 52}px; padding: 8px 16px; box-sizing: border-box; border-radius: 18px; {"background: " + k["tegel"] + "; " if aan else ""}display: flex; align-items: center; gap: 14px; text-align: left">{ico}'
            f'<span style="flex: 1; min-width: 0"><span style="display: block; font-size: {16 * s:g}px; line-height: 1.35; font-weight: {600 if aan else 400}">{naam}</span>' + (f'<span style="display: block; font-size: {14 * s:g}px; line-height: 1.35; color: {k["mu"]}">{onder}</span>' if onder else '') + f'</span>{vink}</button>')


def groter(b, s):
    """Titel en uitleg van een blad met grote letters, zonder dat het blad de hele hoogte neemt."""
    i = b.index('bottom: 0; display: flex; flex-direction: column')
    return b[:i] + b[i:].replace('font-size: 24px', f'font-size: {24 * min(s, 1.2):g}px', 1).replace('font-size: 14px', f'font-size: {14 * s:g}px', 1)


def keuzes(rijen):
    return f'<div style="padding: 0 8px">{"".join(rijen)}</div>'


def moment(t):
    k = KLEUR[t]
    i = keuzes([keuzerij(k, n, aan=n == 'Middag', rechts=r) for n, r in (('Ontbijt', '446 kcal'), ('Middag', ''), ('Avond', ''), ('Tussendoor', ''))])
    return doek(k, 800, blad(k, 'Voor welk moment?', 'Woensdag 23 december.', i, '', log(t)))


def plusmenu(t):
    k = KLEUR[t]
    m = (f'<div style="position: absolute; right: 12px; top: 84px; width: 236px; padding: 8px 0; border-radius: 20px; background: {k["tegel"] if t == "donker" else k["vel"]}; box-shadow: 0 10px 34px rgba(0,0,0,.35)">'
         + ''.join(f'<button type="button" style="{knop0}width: 100%; min-height: 50px; padding: 0 18px; display: flex; align-items: center; gap: 14px; font-size: 16px"><span style="color: {k["mu"]}; display: flex">{ic(p, 22)}</span>{n}</button>' for p, n in ((BLIKSEM, 'Snel toevoegen'), (PLUS, 'Nieuw product'), (BORD, 'Nieuwe maaltijd'))) + '</div>')
    return log(t).rsplit('</div>', 1)[0] + m + '</div>'


def hoeveel(t, bestaand=False):
    k = KLEUR[t]
    macro = ''.join(f'<div><div style="font-size: 20px; line-height: 1.25; font-weight: 500; letter-spacing: -.3px">{w}</div><div style="font-size: 14px; color: {k["mu"]}">{n}</div></div>' for n, w in ((('Kcal', '296'), ('Eiwit', '10 g'), ('Koolh.', '53 g'), ('Vet', '5 g')) if bestaand else (('Kcal', '248'), ('Eiwit', '47 g'), ('Koolh.', '0 g'), ('Vet', '5 g'))))
    if not bestaand:
        kopje = (f'<div style="display: flex; align-items: center; padding: 0 4px 0 24px"><h2 style="margin: 0; flex: 1; font-size: 24px; line-height: 1.2; font-weight: 500; letter-spacing: -.6px">Kipfilet</h2>{icoonknop(k, POTLOOD, "Product aanpassen", 22, k["mu"])}</div>'
                 f'<div style="display: grid; grid-template-columns: repeat(4, auto); justify-content: space-between; padding: 4px 28px 18px 24px">{macro}</div>')
        return toetsblad(k, kopje + toetsen(k, t, 'Hoeveel at je?', '150', 'g', ('−50', '−10', '+10', '+50')), log(t))
    i = (veld(k, 'Hoeveel', '80' if bestaand else '150', typt=not bestaand, blad=True, rechts=f'<span style="font-size: 16px; color: {k["mu"]}">g</span>')
         + f'<div style="display: grid; grid-template-columns: repeat(4, auto); justify-content: space-between; padding: 18px 28px 4px 28px">{macro}</div>')
    if bestaand:
        i += '<div style="height: 10px"></div>' + veld(k, 'Moment', 'Ontbijt', blad=True, rechts=f'<span style="color: {k["mu"]}; display: flex">{ic(NEER, 20)}</span>')
    d = blad(k, f'<span style="display: flex; align-items: center; justify-content: space-between; margin-right: -12px">{"Havermout" if bestaand else "Kipfilet"}{icoonknop(k, POTLOOD, "Product aanpassen", 22, k["mu"])}</span>',
             '370 kcal per 100 g' if bestaand else '165 kcal per 100 g', i, 'Opslaan' if bestaand else 'Toevoegen aan middag', log(t))
    if bestaand:
        d = d.rsplit('</div>', 1)[0] + f'<button type="button" style="{knop0}min-height: 48px; margin: 6px 12px 0; color: {ROOD[t]}; font-size: 15px; font-weight: 600">Verwijderen</button></div>'
    return doek(k, 800, d)


# ---- Supplement

DAGEN = ('ma', 'di', 'wo', 'do', 'vr', 'za', 'zo')


def dagen(k, aan=DAGEN, vlak='tegel'):
    return '<div style="display: flex; justify-content: space-between; gap: 4px">' + ''.join(f'<button type="button" aria-pressed="{str(d in aan).lower()}" style="width: 43px; height: 43px; padding: 0; border: 0; border-radius: 22px; background: {k["aan"] if d in aan else k[vlak]}; color: {k["aantx"] if d in aan else k["tx"]}; font-size: 14px; font-weight: 600">{d}</button>' for d in DAGEN) + '</div>'


def regel(k, naam, onder, rechts, eerste, icoon='', s=1):
    ico = f'<span style="display: flex; color: {k["mu"]}">{icoon}</span>' if icoon else ''
    return (f'<button type="button" style="{knop0}width: 100%; min-height: 66px; padding: 10px 14px 10px 16px; box-sizing: border-box; {"" if eerste else "border-top: 1px solid " + k["lijn"] + "; "}display: flex; align-items: center; gap: 14px; text-align: left">{ico}'
            f'<span style="flex: 1; min-width: 0"><span style="display: block; font-size: {16 * s:g}px; line-height: 1.35">{naam}</span>' + (f'<span style="display: block; font-size: {14 * s:g}px; line-height: 1.35; color: {k["mu"]}">{onder}</span>' if onder else '') + f'</span><span style="font-size: {16 * s:g}px; font-weight: 500; white-space: nowrap">{rechts}</span><span style="color: {k["mu"]}; display: flex">{ic(PIJL, 20)}</span></button>')


def plusregel(k, tekst):
    return f'<button type="button" style="{knop0}width: 100%; min-height: 54px; padding: 0 16px; border-top: 1px solid {k["lijn"]}; color: {k["link"]}; display: flex; align-items: center; gap: 14px; font-size: 15px; font-weight: 600">{ic(PLUS, 22)}{tekst}</button>'


def supplement(t, vol):
    k = KLEUR[t]
    neer = f'<span style="color: {k["mu"]}; display: flex">{ic(NEER, 20)}</span>'
    ideeen = ''.join(f'<span style="padding: 10px 15px; border-radius: 20px; background: {k["tegel"] if t == "donker" else k["vel"]}; box-shadow: {k["scha"]}; font-size: 14px; font-weight: 600; white-space: nowrap">{n}</span>' for n in ('Creatine', 'Vitamine D3', 'Magnesium', 'Omega-3'))
    h = (kop(k, 'Supplement', (MEER(k) if vol else '') + pil(k, 'Opslaan', vol)) + '<div style="height: 18px"></div>' + veld(k, 'Naam', 'Creatine' if vol else '')
         + ('' if vol else f'<div style="display: flex; gap: 6px; padding: 10px 0 2px 12px; overflow: hidden; flex-shrink: 0">{ideeen}</div>') + GAT
         + f'<div style="display: flex; gap: 8px; margin: 0 12px">{veld(k, "Dosis", "5" if vol else "", breed=True)}{veld(k, "Eenheid", "g", rechts=neer, breed=True)}</div>'
         + titel(k, 'Wanneer')
         + kaart(k, regel(k, '08:00', 'Elke dag', '5 g' if vol else '', True, ic(KLOK, 22)) + (regel(k, 'Na je workout', 'Op trainingsdagen', '5 g', False, ic(BLIKSEM, 22)) if vol else '') + plusregel(k, 'Moment toevoegen'))
         + GAT + veld(k, 'Met of zonder eten', 'Maakt niet uit', rechts=neer)
         + titel(k, 'Voorraad') + getallen(k, [('Nog in huis', '60' if vol else '', 'g', False)])
         + f'<p style="margin: 8px 24px 0; font-size: 14px; color: {k["mu"]}">Nog een week over? Dan krijg je een melding.</p>'
         + titel(k, 'Tot wanneer') + veld(k, 'Laatste dag', 'Geen einddatum', rechts=neer) + GAT + veld(k, 'Notitie, mag leeg'))
    return doek(k, 960 if vol else 930, h)


def supmoment(t):
    k = KLEUR[t]
    i = (getallen(k, [('Uur', '08:00', '', False), ('Hoeveel', '5', 'g', False)], blad=True)
         + '<h3 style="margin: 20px 24px 10px; font-size: 16px; font-weight: 600">Welke dagen?</h3>'
         + f'<div style="padding: 0 12px">{dagen(k, ("ma", "di", "wo", "do", "vr"))}</div>')
    d = blad(k, 'Moment', 'Je krijgt dan een melding.', i, 'Klaar', supplement(t, True))
    return doek(k, 800, d.rsplit('</div>', 1)[0] + f'<button type="button" style="{knop0}min-height: 48px; margin: 6px 12px 0; color: {ROOD[t]}; font-size: 15px; font-weight: 600">Moment verwijderen</button></div>')


# ---- Datum en uur

def achter(t, waar='training'):
    k = KLEUR[t]
    if waar != 'training':
        kopje, deel, regels = {
            'profiel': ('Profiel', 'Gegevens', (('Naam', 'Sam'), ('Geboortedatum', '3 mrt 1995'), ('Geslacht', 'Man'), ('Lengte', '180 cm'), ('Waar je traint', 'Nog niet beschreven'))),
            'workout': ('Push', 'Oefeningen', (('Bench Press', '4 sets, 82,5 kg'), ('Shoulder Press', '4 sets, 34,5 kg'), ('Side Lateral Raise', '4 sets, 10 kg'), ('Triceps Pushdown', '4 sets, 25 kg'))),
            'trainen': ('Trainen', 'Push pull benen', (('Push', 'Vandaag, 4 oefeningen'), ('Pull', 'Donderdag, 4 oefeningen'), ('Benen', '3 dagen geleden, 3 oefeningen'))),
            'coach': ('Coach', 'Vandaag', (('Hoeveel eiwit heb ik nodig?', 'Ongeveer 160 g per dag'), ('Hoe pak ik Push aan?', 'Begin op 82,5 kg'))),
            'records': ('Bench Press', 'Records', (('Doel', 'Nog 17,5 kg'), ('Geschatte 1RM', '107 kg'), ('Zwaarste gewicht', '82,5 kg'))),
        }[waar]
        return doek(k, 800, kop(k, kopje) + titel(k, deel) + kaart(k, ''.join(regel(k, a, b, '', i == 0) for i, (a, b) in enumerate(regels))))
    h = (kop(k, 'Training bewerken', f'<span style="padding: 0 12px; color: {k["link"]}; font-size: 15px; font-weight: 600">Bewaren</span>') + '<div style="height: 18px"></div>' + veld(k, 'Naam', 'Pull') + GAT
         + kaart(k, regel(k, 'Datum', '27 dec 2026', '', True) + regel(k, 'Begonnen', '18:00', '', False) + regel(k, 'Duur', '1 u 4 min', '', False)))
    return doek(k, 800, h)


def maandkop(k, tekst, s=1, open_=False):
    draai = '; transform: rotate(180deg)' if open_ else ''
    return (f'<div style="display: flex; align-items: center; padding: 0 8px 4px 24px"><button type="button" style="{knop0}flex: 1; min-height: 48px; display: flex; align-items: center; gap: 6px; font-size: {17 * s:g}px; font-weight: 600">{tekst}{ic(NEER, 18, draai)}</button>'
            + ('' if open_ else icoonknop(k, LINKS, 'Vorige maand', 20) + f'<span style="opacity: .4">{icoonknop(k, PIJL, "Volgende maand", 20)}</span>') + '</div>')


def datum(t, s=1):
    k = KLEUR[t]
    cel = f'height: {48 if s == 1 else 52}px; display: flex; align-items: center; justify-content: center; position: relative; '
    r = ''.join(f'<span style="{cel}height: 28px; font-size: {14 * min(s, 1.2):g}px; color: {k["mu"]}">{d}</span>' for d in DAGEN) + f'<span></span>'
    for d in range(1, 32):
        kies, nu, later = d == 27, d == 29, d > 29
        vlak = f'background: {k["aan"]}; color: {k["aantx"]}; font-weight: 600; ' if kies else ''
        r += f'<button type="button" style="{knop0}{cel}"><span style="width: 40px; height: 40px; border-radius: 20px; display: flex; align-items: center; justify-content: center; font-size: {16 * s:g}px; {vlak}{"opacity: .35" if later else ""}">{d}</span>{"<i style=" + chr(34) + "position: absolute; bottom: 1px; width: 14px; height: 3px; border-radius: 2px; background: " + k["tx"] + chr(34) + "></i>" if nu else ""}</button>'
    i = maandkop(k, 'December 2026', s) + f'<div style="display: grid; grid-template-columns: repeat(7, 1fr); padding: 0 12px">{r}</div>'
    b = groter(blad(k, 'Wanneer trainde je?', 'Tik op een dag.', i, '', achter(t)), s)
    return doek(k, 800, b)


def raster(k, namen, aan, kol):
    return (f'<div style="display: grid; grid-template-columns: repeat({kol}, 1fr); gap: 8px; padding: 0 12px">'
            + ''.join(f'<button type="button" style="height: 52px; padding: 0; border: 0; border-radius: 18px; font-size: 16px; font-weight: {600 if n == aan else 500}; background: {k["aan"] if n == aan else k["tegel"]}; color: {k["aantx"] if n == aan else k["tx"]}">{n}</button>' for n in namen) + '</div>')


def geboorte(t, maand):
    k = KLEUR[t]
    if maand:
        i = raster(k, 'jan feb mrt apr mei jun jul aug sep okt nov dec'.split(), 'mrt', 3)
        b = blad(k, 'Geboortedatum', 'Welke maand?', maandkop(k, '1995', open_=False).replace('Vorige maand', 'Vorig jaar').replace('Volgende maand', 'Volgend jaar').replace('opacity: .4', '') + i, '', achter(t, 'profiel'))
    else:
        b = blad(k, 'Geboortedatum', 'Eerst het jaar, dan de maand en de dag.', raster(k, [str(j) for j in range(1980, 2012)], '1995', 4), '', achter(t, 'profiel'))
    return doek(k, 800, b)


def toetsen(k, t, label, waarde, eenheid, snel, komma=','):
    plusvlak, plustx = ('#27396A', '#DCE6FF') if t == 'donker' else ('#DCE7FF', '#1D4FC4')
    vlak = k['tegel']
    def toets(inhoud, extra='', bg=vlak, kl=k['tx']):
        return f'<button type="button" style="min-height: 52px; padding: 0; border: 0; border-radius: 14px; background: {bg}; color: {kl}; font-size: 22px; font-weight: 500; display: flex; align-items: center; justify-content: center; {extra}">{inhoud}</button>'
    r = ''.join(toets(n, 'font-size: 15px; min-height: 46px; font-weight: 600; ', plusvlak if n[0] == '+' else vlak, plustx if n[0] == '+' else k['tx']) for n in snel)
    n = lambda c: toets(c)
    g = (n('1') + n('2') + n('3') + toets(ic(WISTEKEN, 24)) + n('4') + n('5') + n('6') + toets(ic(VINK, 28), 'grid-row: 2 / span 3; grid-column: 4; ', k['aan'], k['aantx'])
         + n('7') + n('8') + n('9') + (toets(komma) if komma else '<span></span>') + toets('0', 'grid-column: 2 / span 2; '))
    return (f'<div style="display: flex; align-items: center; padding: 0 4px 8px 24px"><span style="flex: 1; font-size: 15px; color: {k["mu"]}">{label}</span><span style="font-size: 30px; line-height: 1.1; font-weight: 500; letter-spacing: -.6px">{waarde}<span style="font-size: 16px; letter-spacing: 0; color: {k["mu"]}; font-weight: 400"> {eenheid}</span></span>{icoonknop(k, KRUIS, "Sluiten", 22, k["mu"])}</div>'
            f'<div style="display: grid; grid-template-columns: repeat({len(snel)}, 1fr); gap: 6px; padding: 0 12px 8px">{r}</div><div style="display: grid; grid-template-columns: repeat(4, 1fr); gap: 6px; padding: 0 12px">{g}</div>')


def toetsblad(k, inhoud, erachter):
    return doek(k, 800, f'<div aria-hidden="true" style="position: absolute; inset: 0; overflow: hidden">{erachter}</div><div aria-hidden="true" style="position: absolute; inset: 0; background: {k["waas"]}"></div>'
                f'<div style="position: absolute; left: 0; right: 0; bottom: 0; background: {k["vel"]}; border-radius: 26px 26px 0 0; padding: 12px 0 24px; box-shadow: 0 -10px 40px rgba(0,0,0,.3)"><i style="display: block; width: 36px; height: 4px; border-radius: 2px; background: {k["g"]}; margin: 0 auto 10px"></i>{inhoud}</div>')


def uur(t):
    k = KLEUR[t]
    return toetsblad(k, toetsen(k, t, 'Hoe laat begon je?', f'18<span style="color: {k["mu"]}">:</span>00', '', ('−15', '−5', '+5', '+15'), ''), achter(t))


# ---- Keuzes

def bladkeuze(t, kopje, uitleg, rijen, erachter, s=1):
    k = KLEUR[t]
    b = groter(blad(k, kopje, uitleg, keuzes(rijen(k)), '', erachter), s)
    return doek(k, 800, b)


def rust(t, s=1):
    return bladkeuze(t, 'Rust tussen sets', 'Voor deze oefening.', lambda k: [keuzerij(k, n, aan=n == '90 seconden', s=s) for n in ('Geen rust', '30 seconden', '60 seconden', '90 seconden', '2 minuten', '2,5 minuten', '3 minuten', '4 minuten')], achter(t, 'workout'), s)


def mapkeuze(t):
    return bladkeuze(t, 'In welke map?', 'Zo staan je routines bij elkaar.', lambda k: [keuzerij(k, 'Geen map', icoon=ic(MAPUIT)), keuzerij(k, 'Push pull benen', aan=True, icoon=ic(MAP)), keuzerij(k, 'Coach', 'De coach mag routines hier aanpassen', icoon=ic(CHAT)), keuzerij(k, 'Nieuwe map', icoon=ic(PLUS))], achter(t, 'trainen'))


def schema(t):
    k = KLEUR[t]
    opties = ('Laat de coach kiezen', 'Full body', 'Upper/lower', 'Push/pull/legs', 'Push/pull/legs/push/pull', 'Eigen split')
    h = (kop(k, 'Nieuw schema') + titel(k, 'Wat wil je bereiken?') + veld(k, 'Je doel', 'Sterker worden op bench en squat', 96)
         + titel(k, 'Split') + kaart(k, '<div style="padding: 6px">' + ''.join(keuzerij(k, n, aan=n == 'Push/pull/legs') for n in opties) + '</div>')
         + titel(k, 'Trainingsdagen') + f'<div style="padding: 0 12px">{dagen(k, ("ma", "wo", "vr"), "tegel" if t == "donker" else "vel")}</div>')
    return doek(k, 860, h + f'<div style="position: absolute; left: 12px; right: 12px; bottom: 28px; min-height: 52px; border-radius: 26px; background: {k["aan"]}; color: {k["aantx"]}; font-size: 16px; font-weight: 600; display: flex; align-items: center; justify-content: center">Bespreek met de coach</div>')


def melden(t):
    k = KLEUR[t]
    i = keuzes([keuzerij(k, n, aan=n == 'Klopt niet') for n in ('Gevaarlijk of schadelijk advies', 'Kwetsend of ongepast', 'Klopt niet', 'Iets anders')]) + GAT + veld(k, 'Toelichting, mag leeg', blad=True) + f'<p style="margin: 10px 24px 0; font-size: 14px; color: {k["mu"]}">Je mail-app opent met je vraag en dit antwoord erin. Er gaat niets weg tot jij het verstuurt.</p>'
    return doek(k, 800, blad(k, 'Wat is er mis?', 'Laat het de maker van FitLog weten.', i, 'E-mail opstellen', achter(t, 'coach')))


# ---- Vensters

def toetsenbord(k, t):
    vlak, toets = ('#0B0E14', '#262D3A') if t == 'donker' else ('#DDE1E9', '#FFFFFF')
    rijen = ''
    for r in ('qwertyuiop', 'asdfghjkl', 'zxcvbnm'):
        rijen += '<div style="display: flex; justify-content: center; gap: 5px; margin-bottom: 9px">' + ''.join(f'<span style="width: 30px; height: 42px; border-radius: 6px; background: {toets}; display: flex; align-items: center; justify-content: center; font-size: 18px">{c}</span>' for c in r) + '</div>'
    return f'<div aria-hidden="true" style="position: absolute; left: 0; right: 0; bottom: 0; height: 262px; padding: 10px 4px 0; box-sizing: border-box; background: {vlak}; color: {k["tx"]}">{rijen}<div style="width: 180px; height: 42px; border-radius: 6px; background: {toets}; margin: 0 auto"></div></div>'


def typblad(t, kopje, uitleg, inhoud, knop, waar):
    k = KLEUR[t]
    b = blad(k, kopje, uitleg, inhoud(k), knop, achter(t, waar)).replace('position: absolute; left: 0; right: 0; bottom: 0; ', 'position: absolute; left: 0; right: 0; bottom: 262px; ', 1)
    if not uitleg:
        b = re.sub(r'(letter-spacing: -\.6px; flex-shrink: 0">[^<]*</h2>)<p [^>]*></p>', r'\1<div style="height: 12px"></div>', b)
    return doek(k, 800, b + toetsenbord(k, t))


def naam(t):
    return typblad(t, 'Naam van de map', '', lambda k: veld(k, 'Naam', 'Push pull benen', typt=True, blad=True), 'Opslaan', 'trainen')


def notitie(t):
    return typblad(t, 'Notitie', 'Je ziet ze de volgende keer terug bij deze oefening.', lambda k: veld(k, 'Notitie', 'Bank op stand 3, ellebogen niet te wijd', 110, typt=True, blad=True), 'Opslaan', 'workout')


def doel(t):
    k = KLEUR[t]
    return toetsblad(k, toetsen(k, t, 'Je doel', '100', 'kg', ('−5', '−2,5', '+2,5', '+5')), achter(t, 'records'))


def bijgekocht(t):
    k = KLEUR[t]
    return toetsblad(k, toetsen(k, t, 'Hoeveel heb je nu?', '300', 'g', ('−50', '−10', '+10', '+50')), supplement(t, True))


# ---- Eigen keuzelijsten en kleine foutjes

def lijsten(t, vol):
    k = KLEUR[t]
    def eigen(plaatje, naam_, onder, eerste):
        return (f'<div style="min-height: 72px; padding: 10px 2px 10px 12px; box-sizing: border-box; {"" if eerste else "border-top: 1px solid " + k["lijn"] + "; "}display: flex; align-items: center; gap: 14px"><span style="width: 68px; height: 52px; border-radius: 14px; background: {k["tegel"]}; color: {k["a"]}; display: flex; align-items: center; justify-content: center; flex-shrink: 0; font-size: 18px; font-weight: 600">{plaatje}</span>'
                f'<span style="flex: 1; min-width: 0"><span style="display: block; font-size: 16px; line-height: 1.35; font-weight: 500">{naam_}</span><span style="display: block; font-size: 14px; line-height: 1.35; color: {k["mu"]}">{onder}</span></span>{icoonknop(k, BAK, "Verwijderen", 22, k["mu"])}</div>')
    nieuw = lambda tekst, eerste: plusregel(k, tekst) if not eerste else plusregel(k, tekst).replace(f'border-top: 1px solid {k["lijn"]}; ', '')
    if vol:
        a = eigen('Ti', 'Tibialis', 'Hersteltijd 48 uur', True)
        b = eigen(plaat(PLAAT['overig'], k, False, 60, 40.5, '74 50'), 'Sled', 'Gewicht en herhalingen', True) + eigen(plaat(SOORT['Op tijd'], k, False, 34, 34, '24 24'), 'Grijpkracht', 'Op tijd', False)
    else:
        a = b = ''
    h = (kop(k, 'Eigen keuzelijsten') + f'<p style="margin: 12px 24px 0; font-size: 15px; line-height: 1.4; color: {k["mu"]}">Mist er iets als je zelf een oefening maakt? Voeg het hier toe, dan staat het tussen de tegels.</p>'
         + titel(k, 'Spieren') + kaart(k, a + nieuw('Nieuwe spier', not vol)) + titel(k, 'Materiaal en soort') + kaart(k, b + nieuw('Nieuw materiaal of soort', not vol))
         + f'<p style="margin: 10px 24px 0; font-size: 14px; line-height: 1.4; color: {k["mu"]}">Een eigen spier staat niet op het lichaam. Bij materiaal kies je wat je per set invult.</p>')
    return doek(k, 800, h)


def leegweek(t, titel_, icoon, kopje, tekst):
    k = KLEUR[t]
    h = (kop(k, titel_) + f'<div style="display: flex; align-items: center; padding: 12px 4px 0 24px"><span style="flex: 1; font-size: 17px; line-height: 1.3; font-weight: 600">28 dec tot 3 jan<span style="display: block; font-size: 14px; font-weight: 400; color: {k["mu"]}">Deze week</span></span>{icoonknop(k, LINKS, "Vorige week", 20)}<span style="opacity: .4">{icoonknop(k, PIJL, "Volgende week", 20)}</span></div>'
         f'<div style="flex: 1; display: flex; flex-direction: column; align-items: center; justify-content: center; text-align: center; padding: 0 40px 120px"><span style="width: 64px; height: 64px; border-radius: 32px; background: {k["tegel"]}; color: {k["mu"]}; display: flex; align-items: center; justify-content: center; margin-bottom: 18px">{ic(icoon, 28)}</span>'
         f'<h2 style="margin: 0 0 6px; font-size: 17px; font-weight: 600">{kopje}</h2><p style="margin: 0; font-size: 15px; line-height: 1.45; color: {k["mu"]}">{tekst}</p></div>')
    return doek(k, 800, h)


def over(t):
    k = KLEUR[t]
    b = lambda kopje, tekst: f'<h2 style="margin: 24px 24px 6px; font-size: 18px; font-weight: 600; letter-spacing: -.2px">{kopje}</h2>' + ''.join(f'<p style="margin: 0 24px 10px; font-size: 15px; line-height: 1.45">{x}</p>' for x in tekst)
    h = (kop(k, 'Over FitLog') + b('Oefeningen', ['De lijst met oefeningen komt uit free-exercise-db, vrijgegeven in het publiek domein. De namen zijn in het Engels gebleven, omdat die in de zaal ingeburgerd zijn. De spieren, het materiaal en de uitleg zijn vertaald.',
         'De figuren die de oefeningen voordoen, zijn voor FitLog gemaakt met MakeHuman en Blender. Ze zitten in de app zelf, dus er wordt niets opgehaald terwijl je traint.'])
         + f'<p style="margin: 14px 24px 0; font-size: 14px; color: {k["mu"]}">Alleen de tweede alinea is nieuw. De rest van het scherm blijft zoals het is.</p>')
    return doek(k, 800, h)


BLADEN = [
    ('202', 'log', 'Log voeding', log),
    ('203', 'log-zoek', 'Zoeken, met online en zelf maken', lambda t: log(t, zoek=True)),
    ('204', 'log-moment', 'Voor welk moment', moment),
    ('205', 'log-plus', 'De plus bovenaan', plusmenu),
    ('206', 'log-hoeveel', 'Hoeveel', hoeveel),
    ('207', 'log-aanpassen', 'Aanpassen, met rood verwijderen', lambda t: hoeveel(t, True)),
    ('208', 'sup-nieuw', 'Supplement, nog leeg', lambda t: supplement(t, False)),
    ('209', 'sup-vol', 'Supplement, ingevuld', lambda t: supplement(t, True)),
    ('210', 'sup-moment', 'Moment van een supplement', supmoment),
    ('211', 'datum', 'Datum kiezen', datum),
    ('212', 'jaar', 'Geboortedatum, het jaar', lambda t: geboorte(t, False)),
    ('213', 'maand', 'Geboortedatum, de maand', lambda t: geboorte(t, True)),
    ('214', 'uur', 'Uur kiezen', uur),
    ('215', 'keuze-rust', 'Kiezen: rusttijd', rust),
    ('216', 'keuze-map', 'Kiezen: map', mapkeuze),
    ('217', 'keuze-schema', 'Kiezen: schema', schema),
    ('218', 'keuze-melden', 'Kiezen: antwoord melden', melden),
    ('219', 'naam', 'Naam wijzigen', naam),
    ('220', 'notitie', 'Notitie', notitie),
    ('221', 'doel', 'Doel in kg', doel),
    ('222', 'bijgekocht', 'Bijgekocht', bijgekocht),
    ('223', 'lijsten-vol', 'Eigen keuzelijsten', lambda t: lijsten(t, True)),
    ('224', 'lijsten-leeg', 'Eigen keuzelijsten, nog leeg', lambda t: lijsten(t, False)),
    ('225', 'slaap-leeg', 'Slaap, lege week', lambda t: leegweek(t, 'Slaap', MAAN, 'Geen nachten', 'Vul een nacht in bij Herstel, of laat ze van je horloge komen.')),
    ('226', 'hartslag-leeg', 'Hartslag, lege week', lambda t: leegweek(t, 'Hartslag', HART, 'Geen trainingen', 'Draag je horloge tijdens een training, dan staat je hartslag hier.')),
    ('227', 'over', 'Over FitLog, tekst klopt weer', over),
    ('228', 'groot-log', 'Log voeding, grote letters', lambda t: log(t, 1.3)),
    ('229', 'groot-datum', 'Datum, grote letters', lambda t: datum(t, 1.3)),
    ('230', 'groot-keuze', 'Rusttijd, grote letters', lambda t: rust(t, 1.3)),
]
GROEPEN = [('LogVoeding', 'Log voeding', 202, 207), ('SupplementDatum', 'Supplement, datum en uur', 208, 214), ('KeuzesVensters', 'Kiezen, een naam en een getal', 215, 222), ('LijstenFoutjes', 'Eigen keuzelijsten, foutjes en grote letters', 223, 230)]
TUSSEN = 80


def bord(naam_, tt, b, w, h, ac):
    open(os.path.join(CANVAS, naam_ + '.dc.html'), 'w', encoding='utf-8', newline='\n').write(f'''<!doctype html>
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
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{w},"height":{h}}}}}'>
class Component extends DCLogic {{
renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
''')


def rijtje(thema, van, tot):
    delen, hs = [], []
    for nr, _, tt, f in BLADEN:
        if van <= int(nr) <= tot:
            b = f(thema)
            hs.append(int(re.search(r'height: (\d+)px', b)[1]) + 36)
            delen.append(f'<div style="width: 360px; flex-shrink: 0"><div style="height: 36px; font-family: Geist, sans-serif; font-size: 16px; line-height: 24px; color: #5E6675">{nr}. {tt}</div>{b}</div>')
    w = len(delen) * (360 + TUSSEN) - TUSSEN
    return f'<div style="width: {w}px; height: {max(hs)}px; display: flex; gap: {TUSSEN}px; align-items: flex-start">{"".join(delen)}</div>', w, max(hs)


if __name__ == '__main__':
    index = ''
    for nr, naam_, tt, f in BLADEN:
        index += f'<h2>{nr}. {tt}</h2><div class="paar">'
        for thema in KLEUR:
            b = f(thema)
            open(os.path.join(HIER, f'{nr}-{naam_}-{thema}.html'), 'w', encoding='utf-8', newline='\n').write(r22.KOP + f'<title>{nr}. {tt}</title>' + b + '\n')
            index += b
        index += '</div>\n'
    open(os.path.join(HIER, 'index.html'), 'w', encoding='utf-8', newline='\n').write(r22.KOP + '<title>FitLog, ronde 23</title><style>main{padding:28px 24px;font-family:Geist,sans-serif;color:#1B2130}.paar{display:flex;flex-wrap:wrap;gap:24px;align-items:flex-start}</style><main><h1>Ronde 23: de laatste stukken in de oude stijl</h1>' + index + '</main>\n')
    if CANVAS:
        licht, lw, lh = [], 0, 0
        for g, tt, van, tot in GROEPEN:
            b, w, h = rijtje('donker', van, tot)
            bord(f'DrieentwintigDonker{g}', tt, b, w, h, KLEUR['donker']['link'])
            print(f'DrieentwintigDonker{g}.dc.html', w, h, tt, sep='|')
            b, w, h = rijtje('licht', van, tot)
            licht.append(b)
            lw, lh = max(lw, w), lh + h + (TUSSEN if lh else 0)
        bord('DrieentwintigLichtAlles', 'Alles in licht', f'<div style="width: {lw}px; height: {lh}px; display: flex; flex-direction: column; gap: {TUSSEN}px">{"".join(licht)}</div>', lw, lh, KLEUR['licht']['link'])
        print('DrieentwintigLichtAlles.dc.html', lw, lh, 'Alles in licht', sep='|')
