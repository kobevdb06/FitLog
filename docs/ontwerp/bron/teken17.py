# Round seventeen: the other places where numbers still stood in a sentence. The same columns as round sixteen: the names once, on top, and every number right under the one above it.
pre17 = f'Zeventien{sfx}'

def bd17(k, name, html, h=800):
    NAMES17[k] = name
    pg(f'{pre17}{k}.dc.html', f'{name}, {label}', root, html, ac, h)

NUM17 = 'font-size: 16px; font-weight: 500; font-variant-numeric: tabular-nums; text-align: center; white-space: nowrap'
def grid17(cols, cells, pad='0 16px', h=34, x=''):
    return f'<div style="display: grid; grid-template-columns: {cols}; align-items: center; padding: {pad}; min-height: {h}px; {x}">{"".join(cells)}</div>'
name17 = lambda x, a='center': f'<span style="color: {mu}; font-size: 13px; text-align: {a}">{x}</span>'
num17 = lambda x, c=None: f'<span style="{NUM17}; color: {c or (mu if x == "-" else tx)}">{x}</span>'
line17 = f'border-bottom: 1px solid {ln}'

# ---------------------------------------------------------------- 1: a routine, one exercise open
C17 = '40px 1fr 1fr'
def set17(n, kg, rep, quiet17=False):
    c = mu if quiet17 else None
    return grid17(C17, [f'<span style="text-align: center; font-weight: 500; color: {mu}">{n}</span>', num17(kg, c), num17(rep, c)], '0 16px 0 14px')
open17 = (f'<div style="padding: 0 0 6px">' + grid17(C17, [name17('Set'), name17('Kg'), name17('Keer')], '0 16px 0 14px', 28)
   + set17('W', '40', 10, True) + set17(1, '80', 8) + set17(2, '85', 6) + set17(3, '90', 5)
   + f'<div style="display: flex; align-items: center; padding: 4px 16px 0 24px; min-height: 48px"><span style="flex: 1; color: {mu}">Rust 90 sec</span><button type="button" style="min-height: 48px; padding: 0; border: 0; background: transparent; color: {ac}; font-weight: 600">Bekijk de oefening</button></div></div>')
list17 = ro('Barbell Bench Press', '4 sets, tot 90 kg', False, open17) + ro('Shoulder Press', '3 × 8, 50 kg') + ro('Incline Dumbbell Press', '3 × 10, 30 kg') + ro('Triceps Pushdown', '3 × 12, 35 kg') + ro('Side Lateral Raise', '3 × 15, 12 kg', True)
bd17('Routine', 'Een routine, een oefening opengeklapt', rhead.replace('<h1 style="margin: 0; flex: 1', '<span style="flex: 1', 1).replace('</h1>', '</span>', 1) + sect(list17, '6px 12px 0') + foot5(pill('Start workout', True, 'flex: 1')) + nv('Trainen'), 966)

# ---------------------------------------------------------------- 2: the warm-up sheet
W17 = '64px 1fr 1fr'
warm17 = lambda p, kg, rep: grid17(W17, [f'<span style="color: {mu}">{p}</span>', num17(kg), num17(rep)], '0 24px', 38)
field17 = f'<div style="margin: 0 24px 14px; padding: 9px 16px 10px; border-radius: 14px; background: {s2}"><span style="display: block; color: {mu}; font-size: 13px">Werkgewicht</span><b style="font-size: 18px; font-weight: 600">90 kg</b></div>'
bd17('Opwarmen', 'Warming-up berekenen', half8 + scrim + sheet6(title8('Warming-up') + f'<p style="margin: -6px 24px 16px; color: {mu}">Opbouw naar je werkgewicht, afgerond op wat je echt kunt laden.</p>' + field17
   + grid17(W17, [name17('Zwaarte', 'left'), name17('Kg'), name17('Keer')], '0 24px', 28) + warm17('40%', '35', 5) + warm17('60%', '55', 3) + warm17('80%', '72,5', 2) + warm17('90%', '80', 1)
   + f'<div style="padding: 18px 12px 0; display: flex">{pill("Toevoegen als warming-up", False, "flex: 1")}</div>'))

# ---------------------------------------------------------------- 3: a session the coach proposes
S17 = '1fr 1fr 1fr 1.2fr'
def coach17(n, sets, rep, kg, rest17, warm='', why='', last=False):
    w = f'<span style="color: {mu}; font-size: 14px; font-weight: 400; white-space: nowrap">{warm}</span>' if warm else ''
    y = f'<p style="margin: 2px 0 0; color: {mu}; font-size: 14px; line-height: 1.4">{why}</p>' if why else ''
    return f'<div style="padding: 10px 0 8px; {"" if last else line17}"><div style="display: flex; align-items: baseline; flex-wrap: wrap; justify-content: space-between; gap: 0 10px"><b style="font-size: 16px; font-weight: 600">{n}</b>{w}</div>{grid17(S17, [num17(sets), num17(rep), num17(kg), num17(rest17)], "0", 32)}{y}</div>'
bar17 = f'<div style="margin-top: auto; padding: 10px 12px 12px"><div style="background: {s}; {t["sh"]} border-radius: 28px; padding: 4px 4px 4px 6px; display: flex; align-items: center">{ib("Toevoegen", PLUS, 2, mu, 44)}<span style="flex: 1; color: {mu}; font-size: 16px">Vraag je coach</span><button type="button" aria-label="Versturen" style="width: 48px; height: 48px; border: 0; border-radius: 24px; background: {tx}; color: {bg}; display: flex; align-items: center; justify-content: center">{icon("M12 19V5M6 11l6-6 6 6", 22, 2.4)}</button></div></div>'
bd17('Coach', 'De coach bouwt je schema: een sessie', f'<header style="padding: 38px 6px 6px 8px; display: flex; align-items: center; border-bottom: 1px solid {ln}">{ib("Gesprekken", LIST)}<h1 style="margin: 0; flex: 1; font-size: 18px; font-weight: 600; padding-left: 4px">Winterschema</h1>{ib("Nieuw gesprek", PEN2)}{ib("Meer", MORE, 2.8)}</header>'
   + f'<div style="padding: 18px 12px 0; display: flex; flex-direction: column; gap: 14px; font-size: 16px; line-height: 1.45"><p style="margin: 0 8px">Dit is je eerste sessie. Akkoord, of wil je iets anders?</p>'
   + f'<section style="{card} padding: 16px; font-size: 15px; line-height: 1.38"><span style="color: {mu}">Sessie van je schema, maandag</span><h2 style="margin: 2px 0 0; font-size: 20px; font-weight: 600">Push</h2><span style="color: {mu}">Nadruk op borst</span>'
   + grid17(S17, [name17('Sets'), name17('Keer'), name17('Kg'), name17('Rust')], '14px 0 0', 26, line17)
   + coach17('Bench Press', 4, 6, '100', '2 min', '2 warming-ups') + coach17('Shoulder Press', 3, 8, '50', '2 min', why='Rustig zakken, je schouder was stijf.') + coach17('Triceps Pushdown', 3, 12, '35', '90 s') + coach17('Push-up', 3, 15, '-', '60 s', last=True)
   + f'<div style="display: flex; gap: 8px; padding-top: 10px">{pill("Akkoord", False, "flex: 1; min-height: 48px")}{quiet("Aanpassen", "flex: 1")}</div></section></div>' + bar17 + nv('Chat'), 890)

# ---------------------------------------------------------------- 4: a session of the schema, open
P17 = '1fr 52px 52px'
sess17 = lambda n, sets, rep: grid17(P17, [f'<span style="font-size: 15px; min-width: 0">{n}</span>', num17(sets), num17(rep)], '0', 34)
wk17 = ''.join(f'<div style="flex: 1; text-align: center"><i style="display: block; height: 6px; border-radius: 3px; background: {ac if i < 4 else (f"linear-gradient(90deg, {ac} 50%, {track} 50%)" if i == 4 else track)}"></i><span style="display: block; margin-top: 7px; font-size: 13px; color: {tx if i == 4 else mu}; font-weight: {600 if i == 4 else 400}">{i + 1}</span></div>' for i in range(8))
in17 = (f'<div style="{line17}; padding-bottom: 14px">' + ses('wo', 'Pull', '4 oefeningen', upp, True) + f'<button type="button" style="display: block; width: 100%; padding: 0 16px 12px 54px; border: 0; background: transparent; color: {tx}; text-align: left">'
   + grid17(P17, [name17('Oefening', 'left'), name17('Sets'), name17('Keer')], '0', 28) + sess17('Deadlift', 3, 5) + sess17('Pull-up', 4, 8) + sess17('Barbell Row', 3, 10) + sess17('Hammer Curl', 3, 12)
   + f'</button><div style="display: flex; gap: 8px; padding: 0 16px">{quiet("Lichter", "flex: 1")}{pill("Start", True, "flex: 1; min-height: 48px")}</div></div>')
tab17 = f'<div role="tablist" style="display: flex; gap: 24px; padding: 2px 24px 0; border-bottom: 1px solid {ln}">' + ''.join(f'<button type="button" role="tab" aria-selected="{str(x == "Schema" + chr(39) + "s").lower()}" style="min-height: 48px; padding: 0; border: 0; border-bottom: 2.5px solid {tx if x[0] == "S" else "transparent"}; background: transparent; color: {tx if x[0] == "S" else mu}; font-size: 16px; font-weight: {600 if x[0] == "S" else 500}">{x}</button>' for x in ('Workouts', "Schema's", 'Cardio')) + '</div>'
bd17('Sessie', 'Je schema, een sessie opengeklapt', head('Trainen', ib('Meer', MORE, 2.8)) + tab17
   + f'<div style="padding: 24px 24px 0"><h2 style="margin: 0; font-size: 24px; font-weight: 500; letter-spacing: -.6px">Sterker in 8 weken</h2><p style="margin: 4px 0 14px; color: {mu}">Week 5 van 8. Nog 2 sessies deze week.</p><div style="display: flex; gap: 6px">{wk17}</div></div>'
   + h2('Deze week') + sect(ses('ma', 'Push', '4 oefeningen', dn) + in17 + ses('vr', 'Benen', '3 oefeningen', chev, True)) + '<div style="height: 20px"></div>' + nv('Trainen'), 852)

# ---------------------------------------------------------------- 5: records, one row an exercise
chips17 = lambda on: '<div style="display: flex; gap: 8px; padding: 8px 0 6px 16px; overflow: hidden; flex-shrink: 0">' + ''.join(f'<button type="button" aria-pressed="{str(x == on).lower()}" style="min-height: 48px; padding: 0 16px; border: 0; border-radius: 24px; background: {tx if x == on else s2}; color: {bg if x == on else tx}; font-weight: 600; white-space: nowrap; flex-shrink: 0">{x}</button>' for x in ('Alle', 'Zwaarste gewicht', 'Geschatte 1RM', 'Meeste reps')) + '</div>'
SORT17 = 'M4 7h16M4 12h11M4 17h6'
R17 = '1fr 1fr 1fr 1fr'
def rec17(n, when, vals, cols=R17, last=False, new=None):
    cells = [num17(v, ok if i == new else None) for i, v in enumerate(vals)]
    return f'<button type="button" style="display: block; width: 100%; padding: 12px 0 8px; border: 0; {"" if last else line17}; background: transparent; color: {tx}; text-align: left"><span style="display: flex; align-items: baseline; gap: 10px; padding: 0 16px"><b style="flex: 1; font-size: 16px; font-weight: 600">{n}</b><span style="color: {mu}; font-size: 14px">{when}</span></span>{grid17(cols, cells, "2px 4px 0", 32)}</button>'
top17 = lambda cols, *n: grid17(cols, [name17(x) for x in n], '0 16px', 32)
bd17('Records', 'Records: een oefening, een regel', head('Records', ib('Sorteren', SORT17), True) + chips17('Alle')
   + h2('Met gewicht', '18px 24px 4px') + top17(R17, 'Kg', '1RM', 'Volume', 'Keer')
   + sect(rec17('Barbell Squat', '23 dec', ('102,5', '133', '923', 9)) + rec17('Leg Press', '23 dec', ('152,5', '198', '1.373', 12)) + rec17('Standing Calf Raises', '23 dec', ('72,5', '94', '653', 15)) + rec17('Bench Press', '21 dec', ('82,5', '107', '743', 9), last=True))
   + h2('Zonder gewicht', '24px 24px 4px') + top17('1fr 1fr 1fr', 'Keer', 'Tijd', 'Afstand')
   + sect(rec17('Push-up', '19 dec', (28, '-', '-'), '1fr 1fr 1fr') + rec17('Plank', '15 dec', ('-', '1:30', '-'), '1fr 1fr 1fr') + rec17("Farmer's Walk", '8 dec', ('-', '0:45', '60 m'), '1fr 1fr 1fr', True)) + '<div style="height: 20px; flex-shrink: 0"></div>' + nv('Voortgang'), 940)
one17 = lambda n, when, v, last=False: f'<button type="button" style="display: flex; align-items: center; gap: 12px; width: 100%; min-height: 60px; padding: 6px 16px; border: 0; {"" if last else line17}; background: transparent; color: {tx}; text-align: left"><span style="flex: 1; font-size: 16px; font-weight: 500">{n}<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">{when}</span></span><b style="font-size: 18px; font-weight: 500; font-variant-numeric: tabular-nums">{v}</b></button>'
bd17('RecordsSoort', 'Records, een soort gekozen', head('Records', ib('Sorteren', SORT17), True) + chips17('Zwaarste gewicht')
   + sect(one17('Leg Press', '23 december', '152,5 kg') + one17('Barbell Squat', '23 december', '102,5 kg') + one17('Bench Press', '21 december', '82,5 kg') + one17('Standing Calf Raises', '23 december', '72,5 kg', True), '14px 12px 0') + nv('Voortgang'))

# ---------------------------------------------------------------- 6: earlier times on one machine
K17 = '64px 1fr 1fr 1fr 20px'
def run17(d, km, tm, kcal, last=False, best=False):
    return f'<button type="button" style="display: block; width: 100%; padding: 0; border: 0; {"" if last else line17}; background: transparent; color: {tx}">{grid17(K17, [f"""<span style="text-align: left; color: {mu}">{d}</span>""", num17(km, ok if best else None), num17(tm), num17(kcal), f"""<span style="color: {mu}; display: flex">{icon(CHEV, 18)}</span>"""], "0 10px 0 16px", 48)}</button>'
bd17('Cardio', 'Een cardiotoestel, eerdere keren', head('Loopband', ib('Aanpassen', EDIT9, 1.8), True) + f'<div style="margin: 10px 24px 0; color: {mu}; display: flex; align-items: center; gap: 4px">Afstand{icon(DOWN, 18)}</div><div style="margin: 2px 24px 8px; font-size: 56px; line-height: 1.1; font-weight: 500; letter-spacing: -2.5px">5,20<span style="font-size: 20px; letter-spacing: 0; color: {mu}"> km</span></div>' + km14()
   + h2('Eerdere keren', '26px 24px 6px') + grid17(K17, [name17('Dag', 'left'), name17('Km'), name17('Tijd'), name17('Kcal'), ''], '0 22px 0 28px', 30)
   + month16('December', '4 keer').replace('18px 24px 8px', '4px 24px 8px') + sect(run17('do 24', '5,20', '32:10', 410, best=True) + run17('di 22', '4,80', '30:00', 372) + run17('do 17', '4,60', '30:00', 360) + run17('za 12', '4,50', '28:30', 338, True))
   + month16('November', '2 keer') + sect(run17('za 28', '4,60', '30:00', '-') + run17('di 24', '4,10', '27:40', 305, True)) + foot14(wide14('Start', True)), 960)
