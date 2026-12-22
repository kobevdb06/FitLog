# Round six, one theme. Runs with the helpers of gen4 as its globals.
pre6 = f'Zes{sfx}'

def bd6(k, name, html, h=800):
    NAMES6[k] = name
    pg(f'{pre6}{k}.dc.html', f'{name}, {label}', root, html, ac, h)

CLOSE6 = 'M6 6l12 12M18 6L6 18'
WARN6 = 'M12 6v7M12 17.500v.01'
INFO6 = 'M12 11v6M12 7v.01'
red6 = '#FF8A8A' if dark else '#C4282E'
other6 = [('Shoulder Press', '3 sets, 50 kg'), ('Incline Dumbbell Press', '3 sets, 30 kg'), ('Triceps Pushdown', '3 sets, 35 kg'), ('Side Lateral Raise', '3 sets, 12 kg')]
stack6 = lambda x, m='16px 12px 0': f'<div style="padding: {m}; display: flex; flex-direction: column; gap: 8px">{x}</div>'
def whead6(sub='18:42, 2 van 15 sets', more=''):
    return f'<header style="position: relative; padding: 38px 12px 0 4px; display: flex; align-items: center; background: {bg}">{ib("Verbergen", DOWN, 2.2)}<div style="flex: 1; min-width: 0"><h1 style="margin: 0; font-size: 26px; line-height: 1.15; font-weight: 500; letter-spacing: -.7px">Push</h1><span style="color: {mu}">{sub}</span></div>{more}{quiet("Afronden")}</header>'

# ---------------------------------------------------------------- een oefening toevoegen
plus6 = lambda z=32: f'<span style="width: {z}px; height: {z}px; border-radius: {z}px; background: {s2}; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{icon(PLUS, 18, 2.2)}</span>'
add6 = f'<button type="button" style="min-height: 58px; padding: 0 16px 0 8px; border: 0; background: transparent; color: {tx}; font-weight: 500; text-align: left; display: flex; align-items: center; gap: 4px"><span style="width: 32px; margin-right: 0">{plus6()}</span><span style="padding-left: 4px">Oefening toevoegen</span></button>'
cards6 = opencard + ''.join(xr(*o) for o in other6)
bd6('Toevoegen', 'Oefening toevoegen, als laatste rij', whead6() + stack6(cards6 + add6) + rest, 850)
bd6('ToevoegenBoven', 'Andere keuze: een plus bovenaan', whead6(more=f'<button type="button" aria-label="Oefening toevoegen" style="width: 48px; height: 48px; margin-right: 8px; padding: 0; border: 0; border-radius: 24px; background: {s2}; color: {tx}; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{icon(PLUS, 22, 2.2)}</button>') + stack6(cards6) + rest, 850)

# ---------------------------------------------------------------- afronden
sheet6 = lambda x: f'<div style="position: absolute; left: 0; right: 0; bottom: 0; background: {s}; border-radius: 26px 26px 0 0; padding: 12px 0 24px; box-shadow: 0 -10px 40px rgba(0,0,0,{.45 if dark else .16})"><i style="display: block; width: 36px; height: 4px; border-radius: 2px; background: {edge}; margin: 0 auto 16px"></i>{x}</div>'
wide6 = 'width: 100%; min-height: 52px; border-radius: 26px; font-size: 16px'
plain6 = lambda x, c: f'<button type="button" style="{wide6}; padding: 0 20px; border: 0; background: transparent; color: {c}; font-weight: 600">{x}</button>'
ask6 = lambda a, b, btns: sheet6(f'<h2 style="margin: 0 24px; font-size: 24px; line-height: 1.2; font-weight: 500; letter-spacing: -.6px">{a}</h2><p style="margin: 8px 24px 20px; color: {mu}; font-size: 16px">{b}</p><div style="padding: 0 12px; display: flex; flex-direction: column; gap: 8px">{btns}</div>')
bd6('Afronden', 'Afronden met sets over', whead6() + stack6(cards6 + add6) + scrim + ask6('Workout afronden?', '13 sets zijn nog niet afgevinkt.', pill('Afronden zonder die sets', False, 'width: 100%') + quiet('Bewaren als niet gedaan', wide6) + plain6('Verder trainen', tx)), 850)
none6 = opencard.replace(f'background: {ok}; color: {t["oktx"]}; border: 0', f'border: 2px solid {edge}').replace(icon(CHECK, 20, 2.8), '')
bd6('AfrondenLeeg', 'Afronden zonder iets te doen', whead6('0:48, 0 van 15 sets') + stack6(none6 + ''.join(xr(*o) for o in other6) + add6) + scrim + ask6('Stoppen met deze workout?', 'Je hebt nog niets afgevinkt, dus er is niets om te bewaren.', pill('Verder trainen', False, 'width: 100%') + plain6('Stoppen zonder bewaren', red6)), 850)

# ---------------------------------------------------------------- verplaatsen
# The list, card by card, as it stands before and after the fold. y in px.
OPEN_H = 286
finger = lambda y, extra='': f'<i aria-hidden="true" style="position: absolute; left: 6px; top: {y}px; width: 44px; height: 44px; border-radius: 22px; background: {tx}26; border: 2px solid {tx}99; box-sizing: border-box; {extra}"></i>'
lift6 = f'background: {"#303A4B" if dark else "#fff"}; box-shadow: 0 1px 3px rgba(0,0,0,{.4 if dark else .08}), 0 16px 36px rgba(0,0,0,{.55 if dark else .2});'
at6 = lambda y, x, extra='': f'<div style="position: absolute; left: 12px; right: 12px; top: {y}px; {extra}">{x}</div>'
row6 = [('Barbell Bench Press', '2 van 3 sets gedaan')] + other6
slot6 = f'<div style="height: 58px; border-radius: 18px; background: {s if dark else "#E6EAF1"}; {"opacity: .7" if dark else ""}"></div>'
area6 = lambda x: f'<div style="position: relative; flex: 1; overflow: hidden">{x}</div>'
under6 = rest.replace('margin-top: auto', f'position: relative; background: {bg}')
P0 = [16, 16 + OPEN_H + 8]
P0 += [P0[1] + 66 * i for i in (1, 2, 3)]
P1 = [16 + 66 * i for i in range(5)]
held6 = lambda y: at6(y, xr(*row6[1], lift6, tx), 'left: 6px; right: 6px;')
bd6('Sleep1', '1. Vastpakken', whead6() + area6(at6(P0[0], opencard) + ''.join(at6(P0[i], xr(*row6[i])) for i in (2, 3, 4)) + held6(P0[1]) + finger(P0[1] + 7)) + under6)
mid = lambda i: round(P0[i] + (P1[i] - P0[i]) * .6)
h6 = round(OPEN_H + (58 - OPEN_H) * .6)
bd6('Sleep2', '2. Halverwege, na een tiende seconde', whead6() + area6(at6(16, f'<div style="{card} height: {h6}px; overflow: hidden; position: relative"><div style="opacity: .45">{opencard}</div></div>') + ''.join(at6(mid(i), xr(*row6[i])) for i in (2, 3, 4)) + held6(mid(1)) + finger(P0[1] + 7)) + under6)
bd6('Sleep3', '3. Alles dicht, van boven naar beneden', whead6() + area6(at6(P1[0], xr(*row6[0])) + at6(P1[1], slot6) + ''.join(at6(P1[i], xr(*row6[i])) for i in (2, 3, 4)) + held6(P1[1]) + finger(P0[1] + 7)) + under6)

# The same, moving at the speed it gets in the app. One round is 6 seconds, so
# 220 ms is 3.7 percent of it.
E6 = 'cubic-bezier(.2,.8,.2,1)'
Y6 = {
    0: [(0, P0[0]), (100, P0[0])],
    1: [(0, P0[1]), (22, P0[1]), (25.7, P1[1]), (38, P1[1]), (50, P1[3]), (60, P1[3]), (63.7, P0[3]), (100, P0[3])],
    2: [(0, P0[2]), (22, P0[2]), (25.7, P1[2]), (41, P1[2]), (44, P1[1]), (60, P1[1]), (63.7, P0[1]), (100, P0[1])],
    3: [(0, P0[3]), (22, P0[3]), (25.7, P1[3]), (47, P1[3]), (50, P1[2]), (60, P1[2]), (63.7, P0[2]), (100, P0[2])],
    4: [(0, P0[4]), (22, P0[4]), (25.7, P1[4]), (60, P1[4]), (63.7, P0[4]), (100, P0[4])],
}
kf6 = lambda n, pts, f: f'@keyframes {n}{{' + ''.join(f'{p}%{{{f(v)}}}' for p, v in pts) + '}\n'
css6 = ''.join(kf6(f'rij{i}', Y6[i], lambda v: f'transform:translateY({v}px);animation-timing-function:{E6}') for i in Y6)
css6 += kf6('hoogte', [(0, OPEN_H), (22, OPEN_H), (25.7, 58), (60, 58), (63.7, OPEN_H), (100, OPEN_H)], lambda v: f'height:{v}px;animation-timing-function:{E6}')
css6 += kf6('vol', [(0, 1), (22, 1), (24.5, 0), (61, 0), (63.7, 1), (100, 1)], lambda v: f'opacity:{v}')
css6 += kf6('kort', [(0, 0), (23, 0), (25.7, 1), (60, 1), (62.5, 0), (100, 0)], lambda v: f'opacity:{v}')
css6 += kf6('vast', [(0, 0), (19, 0), (21, 1), (60, 1), (62, 0), (100, 0)], lambda v: f'opacity:{v}')
_d = P1[3] - P1[1]
css6 += '@keyframes vinger{' + f'0%,14%{{opacity:0;transform:translateY(0) scale(1.3)}}18%,38%{{opacity:1;transform:translateY(0) scale(1)}}50%,59%{{opacity:1;transform:translateY({_d}px) scale(1)}}62%,100%{{opacity:0;transform:translateY({_d}px) scale(1.3)}}' + '}\n'
css6 += '@keyframes heel{0%{opacity:0}2%,96%{opacity:1}100%{opacity:0}}\n'
css6 += '.b{animation-duration:6s;animation-iteration-count:infinite;animation-fill-mode:both}\n@media (prefers-reduced-motion: reduce){.b{animation:none !important}}\n'
mov6 = lambda i, x, z=1: f'<div class="b" style="position: absolute; left: 12px; right: 12px; top: 0; z-index: {z}; transform: translateY({P0[i]}px); animation-name: rij{i}">{x}</div>'
first6 = f'<div class="b" style="{card} position: relative; height: {OPEN_H}px; overflow: hidden; animation-name: hoogte"><div class="b" style="animation-name: vol">{opencard}</div><div class="b" style="position: absolute; left: 0; right: 0; top: 0; opacity: 0; animation-name: kort">{xr(*row6[0])}</div></div>'
held = f'<div style="position: relative">{xr(*row6[1])}<div class="b" style="position: absolute; left: -6px; right: -6px; top: 0; opacity: 0; animation-name: vast">{xr(*row6[1], lift6, tx)}</div></div>'
bd6('SleepBeweging', 'Zo beweegt het (speelt vanzelf af)', whead6() + area6(f'<div class="b" style="position: absolute; inset: 0; animation-name: heel">{mov6(0, first6)}{"".join(mov6(i, xr(*row6[i])) for i in (2, 3, 4))}{mov6(1, held, 3)}<div style="position: absolute; left: 0; top: {P0[1] + 7}px; z-index: 4"><div class="b" style="opacity: 0; animation-name: vinger">{finger(0)}</div></div></div>') + under6)
STYLE6[f'{pre6}SleepBeweging.dc.html'] = css6

# ---------------------------------------------------------------- meldingen
MB = '#303A4B' if dark else tx
def toast6(kind, a, act='', sub=''):
    look = {
        'weg': ('transparent', '#F1F3F7', M_ICONS['bin'], 1.9),
        'goed': ('#5BC98C', '#10141C', CHECK, 2.6),
        'fout': ('#D93036', '#FFFFFF', WARN6, 2.6),
        'info': ('#475063', '#F1F3F7', INFO6, 2.6),
        'record': ('#5BC98C', '#10141C', M_ICONS['cup'], 2),
    }[kind]
    ring = '<svg width="36" height="36" viewBox="0 0 36 36" aria-hidden="true" style="position: absolute; inset: 0"><circle cx="18" cy="18" r="16" fill="none" stroke="#56627A" stroke-width="2.500"></circle><circle cx="18" cy="18" r="16" fill="none" stroke="#8DB0FF" stroke-width="2.500" stroke-linecap="round" stroke-dasharray="70 101" transform="rotate(-90 18 18)"></circle></svg>' if kind == 'weg' else ''
    b = f'<button type="button" style="min-height: 48px; padding: 0 14px; border: 0; background: transparent; color: #A9C4FF; font-size: 15px; font-weight: 600; white-space: nowrap; flex-shrink: 0">{act}</button>' if act else ''
    under = f'<span style="display: block; color: #C3CAD6; font-size: 14px; font-weight: 400">{sub}</span>' if sub else ''
    return f'<div role="status" style="min-height: 56px; box-sizing: border-box; padding: 4px {4 if act else 18}px 4px 10px; border-radius: 28px; background: {MB}; color: #F1F3F7; display: flex; align-items: center; gap: 12px; box-shadow: 0 8px 28px rgba(0,0,0,{.45 if dark else .22})"><span style="position: relative; width: 36px; height: 36px; border-radius: 18px; background: {look[0]}; color: {look[1]}; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{ring}{icon(look[2], 18, look[3])}</span><span style="flex: 1; min-width: 0; padding: 6px 0; font-size: 15px; line-height: 1.35; font-weight: 500">{a}{under}</span>{b}</div>'
float6 = lambda x, b: f'<div style="position: absolute; left: 12px; right: 12px; bottom: {b}px">{x}</div>'
bd6('MeldingWeg', 'Iets weggehaald, tijdens een training', whead6() + stack6(cards6 + add6) + rest + float6(toast6('weg', 'Set verwijderd', 'Zet terug'), 98), 890)
bd6('MeldingRecord', 'Een record', whead6('21:10, 3 van 15 sets') + stack6(cards6 + add6) + rest + float6(toast6('record', 'Nieuw record', '', 'Bench Press, 90 kg × 5'), 98), 890)

five = lambda k: BY5[f'Vijf{sfx}{k}.dc.html']
def on5(k, name, src, extra, h):
    b = five(src); b = b[b.index('>') + 1:-len('</div>')]
    bd6(k, name, b + extra, h)
on5('MeldingGoed', 'Iets gelukt', 'Routine', float6(toast6('goed', 'Kopie gemaakt'), 166), TALL5[f'Vijf{sfx}Routine.dc.html'])
on5('MeldingFout', 'Iets mislukt', 'Hartslag', float6(toast6('fout', 'Ophalen lukte niet', 'Opnieuw', 'Staat Health Connect aan?'), 88), TALL5[f'Vijf{sfx}Hartslag.dc.html'])

# A mistake in a field is said at the field, not in a message.
_b = five('Bewerk'); _b = _b[_b.index('>') + 1:-len('</div>')]
_a = f'border-bottom: 1.5px solid {edge}"><span style="position: absolute'
assert _b.count(_a) == 1 and _b.count('value="Push"') == 1
_b = _b.replace(_a, f'border-bottom: 2px solid {red6}"><span style="position: absolute').replace('value="Push"', 'value="" placeholder="Naam" aria-invalid="true"', 1)
_i = _b.index('</label>') + len('</label>')
_b = _b[:_i] + f'<p role="alert" style="margin: 8px 24px 0; color: {red6}; display: flex; align-items: center; gap: 8px">{icon("M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 8v5M12 16v.01", 18, 2)}Geef je workout een naam</p>' + _b[_i:]
bd6('FoutBijVeld', 'Een fout staat bij het veld', _b, 850)

kop6 = lambda a, b: f'<p style="margin: 22px 24px 10px">{a}<span style="display: block; color: {mu}; font-size: 14px">{b}</span></p>'
wrap6 = lambda x: f'<div style="margin: 0 12px">{x}</div>'
bd6('MeldingSoorten', 'Alle soorten naast elkaar', f'<h1 style="margin: 0; padding: 38px 24px 0; font-size: 26px; font-weight: 500; letter-spacing: -.7px">Meldingen</h1>'
    + kop6('Weggehaald', 'Het ringetje loopt leeg. Zolang kan je het terugzetten') + wrap6(toast6('weg', 'Set verwijderd', 'Zet terug'))
    + kop6('Gelukt', '3 seconden') + wrap6(toast6('goed', 'Schema aangepast'))
    + kop6('Goed om te weten', '5 seconden') + wrap6(toast6('info', 'FitLog vraagt het over 3 dagen opnieuw'))
    + kop6('Mislukt', 'Blijft staan tot je veegt of opnieuw probeert') + wrap6(toast6('fout', 'Bewaren lukte niet', 'Opnieuw'))
    + kop6('Een record', '5 seconden, met een korte tril') + wrap6(toast6('record', 'Nieuw record', '', 'Bench Press, 90 kg × 5')), 760)
