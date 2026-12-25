# Round fourteen, one theme: a drop set hangs off the set before it, like a branch in git. Runs with the helpers of gen4 to gen13.
pre14 = f'Veertien{sfx}'
rec14 = '#F5A623' if dark else '#8A5700'

def bd14(k, name, html, h=800):
    NAMES14[k] = name
    pg(f'{pre14}{k}.dc.html', f'{name}, {label}', root, html, ac, h)

G14 = 'display: grid; grid-template-columns: 40px 1fr 74px 56px 58px 52px; align-items: center'
cols14 = f'<div style="{G14}; padding: 0 4px 2px 0; color: {mu}; font-size: 13px"><span style="text-align: center">Set</span><span>Vorige</span><span style="text-align: center">Kg</span><span style="text-align: center">Keer</span><span style="text-align: center">RPE</span><span></span></div>'
num14 = lambda v, box: f'<span style="text-align: center; font-size: 18px; font-weight: 600; margin-right: 6px; {"background: " + s2 + "; border-radius: 10px; padding: 9px 0" if box else ""}">{v}</span>'
tick14 = lambda n, on: f'<button type="button" aria-label="{n} afvinken" style="width: 48px; height: 48px; padding: 0; border: 0; background: transparent; display: flex; align-items: center; justify-content: center"><span style="width: 32px; height: 32px; box-sizing: border-box; border-radius: 10px; display: flex; align-items: center; justify-content: center; {f"background: {ok}; color: " + t["oktx"] if on else f"border: 2px solid {edge}"}">{icon(CHECK, 20, 2.8) if on else ""}</span></button>'

# A set. Tot falen has no field for the RPE: it is 10, always.
def set14(n, prev, kg, rep, rpe='-', done=False, fail=False):
    c = rec14 if fail else mu if n == 'W' or done else tx
    r = f'<span style="text-align: center; font-size: 18px; font-weight: 600; margin-right: 6px; color: {mu if not done else tx}">10</span>' if fail else num14(rpe, not done)
    return f'<div style="{G14}; min-height: 54px; padding: 0 4px 0 0"><span style="text-align: center; font-weight: 600; color: {c}">{n}</span><span style="color: {mu}; font-size: 14px">{prev}</span>{num14(kg, not done)}{num14(rep, not done)}{r}{tick14("Set " + str(n), done)}</div>'

# A drop: the line leaves the set above it, bends, and ends at the row. No number, no RPE and no box of its own.
def drop14(prev, kg, rep, done=False, more=False, first=True):
    top = 14 if first else 27
    line = f'<svg width="40" height="{54 + top}" viewBox="0 0 40 {54 + top}" fill="none" stroke="{ac}" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="position: absolute; left: 0; top: -{top}px"><path d="M20 {2 if first else 0}V{top + 17}q0 10 10 10h1"></path>{f"""<path d="M20 {top + 15}V{54 + top}"></path>""" if more else ""}<circle cx="34" cy="{top + 27}" r="3" fill="{ac}" stroke="none"></circle></svg>'
    was = f'<span style="display: block; color: {mu}; font-size: 13px; line-height: 1.2">{prev}</span>' if prev else ''
    return f'<div style="{G14}; position: relative; min-height: 54px; padding: 0 4px 0 0">{line}<span></span><span style="color: {ac}; font-weight: 500; line-height: 1.2; padding-left: 3px">Drop{was}</span>{num14(kg, not done)}{num14(rep, not done)}<span></span><span></span></div>'

EX14 = 'Bench Press'
card14 = lambda x: f'<section style="{card} padding: 6px 0 2px">{top9(EX14)}{cols14}{x}{add8}</section>'
page14 = lambda sub, x, foot='': whead6(sub) + stack6(card14(x) + xr('Shoulder Press', '3 sets, 50 kg')) + foot
one14 = lambda d=False: set14(1, '120 × 4', '120', 4, '8' if d else '-', d)
two14 = lambda d=False: set14(2, '120 × 4', '120', 4, '9' if d else '-', d)

bd14('Training', 'Een drop hangt aan de set erboven', page14('0:40, 0 van 6 sets', one14() + two14() + set14(3, '110 × 5', '110', 5) + drop14('90 × 8', '90', 8)))
bd14('Afgevinkt', 'Eén tik vinkt de set en de drop af', page14('9:20, 3 van 6 sets', one14(True) + two14(True) + set14(3, '110 × 5', '110', 5, '9', True) + drop14('90 × 8', '90', 8, True), rest))
bd14('Meer', 'Twee keer zakken na één set', page14('6:10, 2 van 6 sets', one14(True) + two14(True) + set14(3, '110 × 5', '110', 5) + drop14('90 × 8', '90', 8, more=True) + drop14('', '70', 10, first=False)))

def kind14(m, a, b, on=False, c=None):
    return f'<button type="button" aria-pressed="{str(on).lower()}" style="width: 100%; min-height: 60px; padding: 6px 16px; border: 0; border-radius: 16px; background: {s2 if on else "transparent"}; color: {tx}; text-align: left; display: flex; align-items: center; gap: 14px"><span style="width: 24px; text-align: center; font-weight: 600; color: {c or tx}">{m}</span><span style="flex: 1; font-size: 16px; font-weight: 500">{a}<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">{b}</span></span>{f"""<span style="display: flex">{icon(CHECK, 22, 2.4)}</span>""" if on else ""}</button>'
branch14 = f'<svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="{ac}" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M7 3v8q0 6 6 6h2"></path><circle cx="18" cy="17" r="2.5" fill="{ac}" stroke="none"></circle></svg>'
sheet14 = sheet6(title8('Set 3') + f'<div style="padding: 0 8px">{kind14("3", "Gewone set", "Telt mee voor je volume en records", True)}{kind14("W", "Warming-up", "Telt niet mee", c=mu)}{kind14("F", "Tot falen", "RPE staat dan op 10", c=rec14)}</div>'
    + f'<div style="margin: 8px 24px; border-top: 1px solid {ln}"></div><div style="padding: 0 8px"><button type="button" style="width: 100%; min-height: 60px; padding: 6px 16px; border: 0; background: transparent; color: {ac}; text-align: left; display: flex; align-items: center; gap: 14px">{branch14}<span style="flex: 1; font-size: 16px; font-weight: 600">Drop toevoegen<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">Direct verder met minder gewicht</span></span></button></div>')
bd14('Kiezen', 'Tik op het nummer van de set', page14('0:40, 0 van 6 sets', one14() + two14() + set14(3, '110 × 5', '110', 5)) + scrim + sheet14)

bd14('Falen', 'Tot falen: de RPE staat vast op 10', page14('6:10, 2 van 6 sets', one14(True) + two14(True) + set14('F', '110 × 5', '110', 5, fail=True)))
bd14('FalenDrop', 'Tot falen, en dan nog een drop', page14('6:10, 2 van 6 sets', one14(True) + two14(True) + set14('F', '110 × 5', '110', 5, fail=True) + drop14('90 × 8', '90', 8)))

under14 = lambda a: f'<div style="position: relative; min-height: 38px; padding: 0 16px 0 56px; display: flex; align-items: center; gap: 8px"><svg width="56" height="52" viewBox="0 0 56 52" fill="none" stroke="{ac}" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="position: absolute; left: 0; top: -14px"><path d="M21 3V23q0 10 10 10h6"></path><circle cx="41" cy="33" r="3" fill="{ac}" stroke="none"></circle></svg><span style="color: {ac}; font-weight: 500">Drop</span><span>{a}</span></div>'
bd14('Geschiedenis', 'Later, in je geschiedenis', f'''{head('Push', ib('Meer', MORE, 2.8), True)}
<p style="margin: 0 24px; color: {mu}">Donderdag 24 december, 18:04</p>{facts(('41 min', 'Duur'), ('3.380 kg', 'Volume'), ('6', 'Sets'))}
{gap(tx5(EX14, ts(1, '120 kg × 4 @8') + ts(2, '120 kg × 4 @9') + ts(3, '110 kg × 5 @9') + under14('90 kg × 8')) + tx5('Shoulder Press', ts(1, '50 kg × 8') + ts(2, '50 kg × 8') + ts(3, '50 kg × 7')), '16px 12px 0')}{nv('Voortgang')}''')

# ---------------------------------------------------------------- cardio
# A machine has values of its own. Some you change on the way (incline), some you read off at the end (calories). The app keeps the time.
C14 = {
    'loop': 'M12.7 4a1.7 1.7 0 1 1-3.4 0 1.7 1.7 0 0 1 3.4 0zM3 20.500h13l3.500-2M19.500 18.500V8.500H16M10.500 8.500l-1 5 3 2v3M9.500 13.500l-1.500 3-3 .5M10.500 8.500L7.500 10v2.500M10.500 8.500l2.500 2.500h2',
    'fiets': 'M8.500 17a3 3 0 1 1-6 0 3 3 0 0 1 6 0zM21.500 17a3 3 0 1 1-6 0 3 3 0 0 1 6 0zM5.500 17l3.500-7h6l3.500 7M9 10L8 7H6M12 17l3-7-1-4h3',
    'cross': 'M13.7 4a1.7 1.7 0 1 1-3.4 0 1.7 1.7 0 0 1 3.4 0zM12 8.500v5.500M12 14l-3 5M12 14l3 5M6 20.500h5M13 17.500h5M5.500 6v7.500l6.500-3.500M18.500 6v7.500L12 10',
    'roei': 'M9.7 5a1.7 1.7 0 1 1-3.4 0 1.7 1.7 0 0 1 3.4 0zM2 20.500h20M8 9l-1.500 7h5.500l5 3M8 9.500l5 3 7-1.500M20 7.500v7M4.500 16.500H8M18.500 20.500l-2-4',
    'trap': 'M10.7 4a1.7 1.7 0 1 1-3.4 0 1.7 1.7 0 0 1 3.4 0zM3 20.500h5v-4h5v-4h5v-4h3M9 8.500v4.500M9 8.500l4 1.500',
    'eigen': PLUS,
}
# The icons a value can have; an own value picks one from this list.
V14 = {
    'Snelheid': 'M4.500 17a8.500 8.500 0 1 1 15 0M12 14.500l4-5', 'Helling': 'M3 19h18V8z', 'Gewicht': ICON['Trainen'],
    'Vlam': 'M12 3c1 4 6 6 6 11a6 6 0 0 1-12 0c0-3 2-4 2-6 2 1 3 2 3 4 1-2 2-5 1-9z', 'Hart': 'M12 20l-7.500-7.500a4.700 4.700 0 0 1 7.500-5.500 4.700 4.700 0 0 1 7.500 5.500z',
    'Kracht': 'M13 3L5 14h6l-1 7 8-11h-6z', 'Druppel': 'M12 3.500c3 4 6 7 6 10.500a6 6 0 0 1-12 0c0-3.500 3-6.500 6-10.500z', 'Klok': 'M20.500 12a8.500 8.500 0 1 1-17 0 8.500 8.500 0 0 1 17 0zM12 7v5l3 2',
    'Afstand': 'M3 8h18v8H3zM7 8v3M11 8v4M15 8v3M18 8v3', 'Ritme': 'M4 11a8 8 0 0 1 14-4l2 2M20 4v5h-5M20 13a8 8 0 0 1-14 4l-2-2M4 20v-5h5',
    'Wind': 'M3 9h11a2.500 2.500 0 1 0-2.500-2.500M3 13h15a2.500 2.500 0 1 1-2.500 2.500M3 17h7', 'Berg': 'M2.500 19L9 7l4 7 2.500-4 6 9z', 'Warmte': 'M10 14V5a2 2 0 0 1 4 0v9a4 4 0 1 1-4 0z',
    'Niveau': 'M5 20v-5M10 20v-9M15 20V7M20 20V4', 'Doel': 'M20.500 12a8.500 8.500 0 1 1-17 0 8.500 8.500 0 0 1 17 0zM15.500 12a3.500 3.500 0 1 1-7 0 3.500 3.500 0 0 1 7 0z',
    'Ster': 'M12 4l2.500 5.200 5.700.8-4.100 4 1 5.700-5.100-2.700-5.100 2.700 1-5.700-4.100-4 5.700-.8z',
    'Stappen': 'M8 4c2 0 3 2 3 4.500S10 13 10 13H6.500S5 11 5 8.500 6 4 8 4zM6.500 16H10a1.700 1.700 0 0 1-3.500 0zM16 7c2 0 3 2 3 4.500S17.500 16 17.500 16H14s-1-2-1-4.500S14 7 16 7zM14 19h3.500a1.700 1.700 0 0 1-3.500 0z',
    'Regelaar': 'M4 8h9M17 8h3M4 16h3M11 16h9M15 6v4M9 14v4', 'Lagen': 'M12 4l9 5-9 5-9-5zM3 14l9 5 9-5', 'Op en neer': 'M8 20V5M4.500 8.500L8 5l3.500 3.500M16 4v15M12.500 15.500L16 19l3.500-3.500',
}
tabs14 = f'<div role="tablist" style="display: flex; gap: 24px; padding: 2px 24px 0; border-bottom: 1px solid {ln}">' + ''.join(f'<button type="button" role="tab" aria-selected="{str(x == "Cardio").lower()}" style="min-height: 48px; padding: 0; border: 0; border-bottom: 2.5px solid {tx if x == "Cardio" else "transparent"}; background: transparent; color: {tx if x == "Cardio" else mu}; font-size: 16px; font-weight: {600 if x == "Cardio" else 500}">{x}</button>' for x in ('Workouts', "Schema's", 'Cardio')) + '</div>'
foot14 = lambda x: f'<div style="margin-top: auto; padding: 14px 24px 24px; display: flex; gap: 8px">{x}</div>'
wide14 = lambda x, play=False: pill(x, play, 'flex: 1')
badge14 = lambda d, on=False, z=44: f'<span style="width: {z}px; height: {z}px; border-radius: {z // 2}px; background: {tx if on else s2}; color: {bg if on else tx}; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{icon(C14[d], round(z * .55), 1.9)}</span>'
sec14 = lambda x, sub='', m='24px 24px 8px': f'<div style="margin: {m}"><h2 style="margin: 0; font-size: 18px; font-weight: 600; letter-spacing: -.2px">{x}</h2>{f"""<p style="margin: 2px 0 0; color: {mu}; font-size: 14px">{sub}</p>""" if sub else ""}</div>'
steps14 = lambda n, of: f'<div role="img" aria-label="Stap {n} van {of}" style="display: flex; gap: 6px; padding: 8px 24px 0">' + ''.join(f'<i style="flex: 1; height: 4px; border-radius: 2px; background: {tx if i < n else s2}"></i>' for i in range(of)) + '</div>'

# De eerste keer
bd14('CardioLeeg', 'De eerste keer: nog geen toestellen', head('Trainen', ib('Meer', MORE, 2.8)) + tabs14
   + f'<div style="flex: 1; display: flex; flex-direction: column; justify-content: center; padding: 0 24px 40px"><div style="display: flex; gap: 10px; margin-bottom: 24px">{badge14("loop", z=56)}{badge14("fiets", z=56)}{badge14("roei", z=56)}</div><h2 style="margin: 0; font-size: 26px; line-height: 1.2; font-weight: 500; letter-spacing: -.6px">Welke cardio heeft jouw fitness?</h2><p style="margin: 8px 0 24px; color: {mu}">Kies je toestellen en zeg wat er op hun scherm staat. FitLog houdt zelf de tijd bij.</p>{pill("Toestellen kiezen", False, "align-self: flex-start")}</div>' + nv('Trainen'))
def pick14(d, a, on): return f'<button type="button" aria-pressed="{str(on).lower()}" style="min-height: 112px; padding: 14px; border: {f"2px solid {tx}" if on else "2px solid transparent"}; box-sizing: border-box; border-radius: 18px; background: {s}; color: {tx}; text-align: left; display: flex; flex-direction: column; justify-content: space-between"><span style="display: flex; justify-content: space-between; align-items: flex-start">{icon(C14[d], 30, 1.8)}{f"""<span style="width: 24px; height: 24px; border-radius: 12px; background: {tx}; color: {bg}; display: flex; align-items: center; justify-content: center">{icon(CHECK, 16, 3)}</span>""" if on else ""}</span><span style="font-size: 16px; font-weight: 500">{a}</span></button>'
grid14 = lambda x, m='18px 12px 0': f'<div style="margin: {m}; display: grid; grid-template-columns: 1fr 1fr; gap: 8px">{x}</div>'
bd14('CardioKiezen', 'Stap 1: tik aan wat er staat', head('Jouw toestellen', '', True) + steps14(1, 4) + f'<p style="margin: 14px 24px 0; color: {mu}">Tik alles aan wat je gebruikt. Je kan dit later nog aanpassen.</p>'
   + grid14(pick14('loop', 'Loopband', True) + pick14('fiets', 'Fiets', True) + pick14('cross', 'Crosstrainer', False) + pick14('roei', 'Roeitoestel', True) + pick14('trap', 'Traploper', False) + pick14('eigen', 'Eigen toestel', False)) + foot14(wide14('Verder met 3 toestellen')))
def val14(a, unit, on, last=False): return f'<div style="min-height: 56px; padding: 0 10px 0 16px; display: flex; align-items: center; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="flex: 1; font-size: 16px">{a}<span style="color: {mu}">, {unit}</span></span>{sw(on, a)}</div>'
own14 = f'<button type="button" style="width: 100%; min-height: 56px; margin-top: 8px; padding: 0 24px; border: 0; background: transparent; color: {ac}; font-size: 16px; font-weight: 600; text-align: left; display: flex; align-items: center; gap: 12px">{icon(PLUS, 22)}Eigen waarde</button>'
way14 = 'Stand die je onderweg verandert'; end14 = 'Cijfer dat je op het einde afleest'
bd14('CardioWaarden', 'Stap 2: wat staat er op dit toestel?', head('Loopband', '', True) + steps14(2, 4)
   + f'<p style="margin: 14px 24px 0; color: {mu}">Zet aan wat jouw loopband toont. De tijd houdt FitLog zelf bij.</p>'
   + sec14('Verander je onderweg') + f'<section style="{card} margin: 0 12px">{val14("Snelheid", "km/u", True)}{val14("Helling", "%", True, True)}</section>'
   + sec14('Lees je af op het einde') + f'<section style="{card} margin: 0 12px">{val14("Afstand", "km", True)}{val14("Calorieën", "kcal", True)}{val14("Hartslag", "per min", False, True)}</section>' + own14 + foot14(wide14('Volgende: Fiets')))
rad14 = lambda a, b, on: f'<button type="button" role="radio" aria-checked="{str(on).lower()}" style="width: 100%; min-height: 64px; padding: 8px 16px; border: 0; border-radius: 16px; background: {s2 if on else "transparent"}; color: {tx}; text-align: left; display: flex; align-items: center; gap: 12px"><span style="flex: 1; font-size: 16px; font-weight: 500">{a}<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">{b}</span></span>{f"""<span style="display: flex">{icon(CHECK, 22, 2.4)}</span>""" if on else ""}</button>'
def own2_14(dim=''): return title8('Eigen waarde') + field9('Naam', 'Gewichtsvest') + field9('Eenheid, mag leeg blijven', 'kg') + f'<button type="button" style="width: calc(100% - 24px); min-height: 62px; margin: 0 12px 10px; padding: 6px 12px 6px 16px; border: 0; border-radius: 16px; background: {s2}; color: {tx}; text-align: left; display: flex; align-items: center; gap: 12px"><span style="flex: 1"><span style="display: block; color: {mu}; font-size: 14px">Icoon</span><span style="font-size: 16px; font-weight: 600">Gewicht</span></span>{icon(V14["Gewicht"], 26, 1.9)}<span style="display: flex; color: {mu}">{chev}</span></button>'
bd14('CardioEigen', 'Een eigen waarde, met naam, eenheid en icoon', head('Loopband', '', True) + steps14(2, 4) + scrim + sheet6(own2_14()
   + f'<div role="radiogroup" aria-label="Wanneer vul je dit in" style="padding: 6px 8px 14px">{rad14("Verander je onderweg", "Zoals helling of weerstand", True)}{rad14("Lees je af op het einde", "Zoals calorieën of afstand", False)}</div><div style="padding: 0 24px; display: flex">{wide14("Toevoegen")}</div>'))
def ic14(n): on = n == 'Gewicht'; return f'<button type="button" aria-label="{n}" aria-pressed="{str(on).lower()}" style="height: 60px; padding: 0; border: 0; border-radius: 16px; background: {tx if on else s2}; color: {bg if on else tx}; display: flex; align-items: center; justify-content: center">{icon(V14[n], 26, 1.9)}</button>'
bd14('CardioIcoon', 'Een icoon kiezen uit de lijst', head('Loopband', '', True) + steps14(2, 4) + scrim + sheet6(title8('Icoon voor Gewichtsvest')
   + f'<div style="padding: 4px 12px 18px; display: grid; grid-template-columns: repeat(5, 1fr); gap: 8px">{"".join(ic14(n) for n in V14)}</div><div style="padding: 0 24px; display: flex">{wide14("Klaar")}</div>'))

# Een sessie
def tile14(d, a, b): return f'<button type="button" style="min-height: 124px; padding: 14px; border: 0; border-radius: 18px; background: {s}; color: {tx}; text-align: left; display: flex; flex-direction: column; justify-content: space-between; {"" if dark else "box-shadow: 0 1px 3px rgba(20,30,60,.08)"}">{icon(C14[d], 30, 1.8)}<span style="font-size: 16px; font-weight: 500">{a}<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">{b}</span></span></button>'
bd14('Cardio', 'Cardio naast Workouts en Schema\'s', head('Trainen', ib('Toestellen aanpassen', EDIT9, 1.8) + ib('Meer', MORE, 2.8)) + tabs14
   + f'<section style="padding: 20px 24px 6px; display: flex; align-items: center; justify-content: space-between; gap: 12px"><div><span style="color: {mu}">Zoals dinsdag</span><h2 style="margin: 0; font-size: 32px; line-height: 1.15; font-weight: 500; letter-spacing: -1px">Loopband</h2><span style="color: {mu}">30 min, 4,80 km</span></div>{pill("Start")}</section>'
   + h2('Jouw toestellen', '20px 24px 10px') + grid14(tile14('loop', 'Loopband', 'Dinsdag, 4,80 km') + tile14('fiets', 'Fiets', 'Maandag, 45 min') + tile14('roei', 'Roeitoestel', 'Nog niet gebruikt') + f'<button type="button" style="min-height: 124px; padding: 14px; border: 1.5px dashed {edge}; border-radius: 18px; background: transparent; color: {mu}; font-size: 16px; text-align: left; display: flex; flex-direction: column; justify-content: space-between">{icon(PLUS, 28)}Toestel toevoegen</button>', '0 12px')
   + h2('Deze week', '24px 24px 0') + facts(('1 u 15', 'Tijd'), ('2', 'Keer'), ('702', 'Kcal'), m='8px 24px 20px') + nv('Trainen'), 830)
start14 = lambda a, u, v, last=False, ic=None: f'<div style="min-height: 60px; padding: 0 12px 0 16px; display: flex; align-items: center; gap: 12px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="display: flex">{icon(V14[ic or a], 24, 1.9)}</span><span style="flex: 1; font-size: 16px">{a}<span style="color: {mu}">, {u}</span></span><span style="min-width: 74px; box-sizing: border-box; padding: 9px 12px; border-radius: 10px; background: {s2}; text-align: center; font-size: 18px; font-weight: 600">{v}</span></div>'
GOAL14 = ('Vrij', 'Tijd', 'Afstand')
def startpage14(name, title, on, body, own=False):
    bd14(name, title, head('Loopband', ib('Aanpassen', EDIT9, 1.8), True)
       + f'<p style="margin: 2px 24px 0; color: {mu}">Dinsdag 30 min, 4,80 km, 372 kcal</p>' + sec14('Doel', m='28px 24px 10px') + f'<div role="group" aria-label="Doel" style="margin: 0 12px">{segs(GOAL14, on)}</div>'
       + f'<div style="height: 96px; display: flex; flex-direction: column; justify-content: center">{body}</div>'
       + sec14('Zo begin je', 'Je standen van dinsdag', '14px 24px 10px') + f'<section style="{card} margin: 0 12px">{start14("Snelheid", "km/u", "9,5")}{start14("Helling", "%", "1", not own)}{start14("Gewichtsvest", "kg", "0", True, "Gewicht") if own else ""}</section>' + foot14(wide14('Start', True)))
def pick2_14(v, u, less, more): return f'<div style="margin: 0 24px; display: flex; align-items: center; justify-content: space-between">{ib(less, "M5 12h14", 2.2)}<span style="font-size: 56px; line-height: 1.1; font-weight: 500; letter-spacing: -2.5px">{v}<span style="font-size: 20px; letter-spacing: 0; color: {mu}"> {u}</span></span>{ib(more, PLUS, 2.2)}</div>'
startpage14('CardioStartVrij', 'Vrij: gewoon beginnen', 0, f'<p style="margin: 0 24px; color: {mu}; text-align: center">Geen doel. De tijd loopt tot je zelf stopt.</p>')
startpage14('CardioStart', 'Tijd: hoe lang wil je gaan?', 1, pick2_14('30', 'min', '5 minuten minder', '5 minuten meer'))
startpage14('CardioStartAfstand', 'Afstand: hoe ver wil je gaan?', 2, pick2_14('5,0', 'km', 'Halve kilometer minder', 'Halve kilometer meer') + f'<p style="margin: 2px 24px 0; color: {mu}; font-size: 14px; text-align: center">Ongeveer 32 min op 9,5 km/u</p>')
startpage14('CardioStartEigen', 'Met een eigen waarde en haar icoon', 1, pick2_14('30', 'min', '5 minuten minder', '5 minuten meer'), True)
round14 = lambda n, d: f'<button type="button" aria-label="{n}" style="width: 52px; height: 52px; padding: 0; border: 0; border-radius: 26px; background: {s2}; color: {tx}; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{icon(d, 24, 2.2)}</button>'
# How a value went: steps, because a machine jumps from one setting to the next. (from, to, value), in minutes.
SP14 = [(0, 6, 9.5), (6, 12, 10), (12, 17, 9.4), (17, 32.17, 9.8)]
HE14 = [(0, 8, 1), (8, 20, 3), (20, 27, 6), (27, 32.17, 2)]
VE14 = [(0, 10, 0), (10, 32.17, 5)]
nl14 = lambda v: f'{v:g}'.replace('.', ',')
def course14(name, data, now, end, w=300, h=50, cur=None, dot=True, unit=''):
    d = [(a, min(b, now), v) for a, b, v in data if a < now]; lo = min(v for *_, v in d); hi = max(v for *_, v in d); lo, hi = (lo, hi) if hi > lo else (lo - 1, hi + 1)
    X = lambda m: m / end * w; Y = lambda v: h - 8 - (v - lo) / (hi - lo) * (h - 28)
    q = f'M0 {Y(d[0][2]):.1f}' + ''.join(f'V{Y(v):.1f}H{X(b):.1f}' for a, b, v in d); xe = X(d[-1][1]); ye = Y(d[-1][2])
    lab = ''.join(f'<text x="{(X(a) + X(b)) / 2:.0f}" y="{Y(v) - 6:.0f}" text-anchor="middle" font-size="13" fill="{tx}">{nl14(v)}{unit}</text>' for a, b, v in d if X(b) - X(a) > 22 and not (cur is not None and a <= cur < b))
    rest = f'<path d="M{xe:.1f} {h - 1}H{w}" stroke="{track}" stroke-width="2"></path>' if end > now else ''
    c = ''
    if cur is not None:
        v = next(v for a, b, v in d if a <= cur < b); c = f'<path d="M{X(cur):.1f} 0V{h}" stroke="{tx}" stroke-width="1.500"></path><circle cx="{X(cur):.1f}" cy="{Y(v):.1f}" r="5" fill="{tx}"></circle>'
    return f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" role="img" aria-label="{name} over de tijd, nu {nl14(d[-1][2])}" style="display: block; overflow: visible"><path d="{q}V{h}H0Z" fill="{ac}" opacity=".16"></path><path d="{q}" fill="none" stroke="{ac}" stroke-width="2.5" stroke-linejoin="round"></path>{rest}{lab}{f"""<circle cx="{xe:.1f}" cy="{ye:.1f}" r="4.5" fill="{t["dot"]}"></circle>""" if dot else ""}{c}</svg>'
axis14 = lambda a, b, m='6px 0 0': f'<div style="display: flex; justify-content: space-between; margin: {m}; color: {mu}; font-size: 13px"><span>{a}</span><span>{b}</span></div>'
def live14(a, u, v, data, end, last='', ic=None): return f'<section style="{card} padding: 12px 14px 12px 18px"><div style="display: flex; align-items: center; gap: 10px"><button type="button" aria-label="{a} intypen" style="flex: 1; min-width: 0; min-height: 52px; padding: 0; border: 0; background: transparent; color: {tx}; text-align: left"><span style="display: flex; align-items: center; gap: 6px; color: {mu}; font-size: 14px">{icon(V14[ic or a], 18, 2)}{a}</span><span style="font-size: 28px; line-height: 1.1; font-weight: 500; letter-spacing: -.8px">{v}<span style="font-size: 16px; letter-spacing: 0; color: {mu}"> {u}</span></span></button>{round14(a + " lager", "M5 12h14")}{round14(a + " hoger", PLUS)}</div><button type="button" aria-label="Verloop van {a} groot openen" style="display: block; margin-top: 8px; padding: 0; border: 0; background: transparent">{course14(a, data, 21.67, end)}</button>{axis14("0:00", last) if last else ""}</section>'
def cards14(end, last, own=False): return f'<div style="padding: 0 12px; display: flex; flex-direction: column; gap: 8px">{live14("Snelheid", "km/u", "9,8", SP14, end)}{live14("Helling", "%", "6", HE14, end, "" if own else last)}{live14("Gewichtsvest", "kg", "5", VE14, end, last, "Gewicht") if own else ""}</div>'
lhead14 = lambda sub: f'<header style="padding: 38px 24px 0 4px; display: flex; align-items: center">{ib("Verbergen", "M7 10l5 5 5-5")}<div style="flex: 1"><h1 style="margin: 0; font-size: 26px; line-height: 1.15; font-weight: 500; letter-spacing: -.7px">Loopband</h1><span style="color: {mu}">{sub}</span></div></header>'
time14 = lambda v, sub, w, c=None: f'<div style="padding: 20px 24px 18px; text-align: center"><div style="font-size: 76px; line-height: 1; font-weight: 500; letter-spacing: -3.5px; color: {c or tx}">{v}</div><div style="margin: 12px auto 6px; width: 220px">{met(w)}</div><span style="color: {mu}">{sub}</span></div>'
bd14('CardioBezig', 'Bezig: de tijd loopt, jij past de standen aan', lhead14('Nog 8:20 tot je doel') + time14('21:40', 'van 30 minuten', 72) + cards14(30, '30:00') + foot14(quiet('Pauze', 'flex: 1; min-height: 56px; border-radius: 28px; font-size: 16px') + pill('Stop', False, 'flex: 1; min-height: 56px; border-radius: 28px')))
run14 = cards14(21.67, 'Nu')
stop14 = foot14(quiet('Pauze', 'flex: 1; min-height: 56px; border-radius: 28px; font-size: 16px') + pill('Stop', False, 'flex: 1; min-height: 56px; border-radius: 28px'))
bd14('CardioBezigVrij', 'Vrij: geen doel, dus geen balk', lhead14('Vrij') + f'<div style="padding: 20px 24px 18px; text-align: center"><div style="font-size: 76px; line-height: 1; font-weight: 500; letter-spacing: -3.5px">21:40</div><p style="margin: 23px 0 0; color: {mu}">Ongeveer 3,50 km</p></div>' + run14 + stop14)
bd14('CardioBezigAfstand', 'Afstand: berekend uit je snelheid', lhead14('Nog 1,50 km, ongeveer 9 min') + time14('21:40', 'Ongeveer 3,50 van 5 km', 70) + run14 + stop14)
bd14('CardioPauze', 'Pauze: de tijd staat stil', lhead14('Gepauzeerd') + time14('21:40', 'De tijd staat 1:12 stil', 72, mu) + cards14(30, '30:00') + foot14(quiet('Stop', 'flex: 1; min-height: 56px; border-radius: 28px; font-size: 16px') + pill('Verder', True, 'flex: 1; min-height: 56px; border-radius: 28px')))
bd14('CardioBezigEigen', 'Je eigen waarde loopt mee in haar eigen grafiek', lhead14('Nog 8:20 tot je doel') + time14('21:40', 'van 30 minuten', 72) + cards14(30, '30:00', True) + stop14, 850)
def big14(a, u, v, data, ic=None): return f'<section style="{card} margin: 0 12px 8px; padding: 14px 18px 14px"><div style="display: flex; align-items: center; gap: 8px; margin-bottom: 8px"><span style="display: flex; color: {mu}">{icon(V14[ic or a], 20, 2)}</span><span style="flex: 1; font-size: 16px">{a}</span><b style="font-size: 20px; font-weight: 500">{v}<span style="font-size: 14px; color: {mu}"> {u}</span></b></div>{course14(a, data, 21.67, 21.67, 300, 104, 14.33, False)}</section>'
bd14('CardioVerloop', 'Tik op een grafiek: groot, en je veegt terug in de tijd', f'<header style="padding: 38px 24px 0 8px; display: flex; align-items: center">{ib("Terug", BACK)}<div style="flex: 1"><h1 style="margin: 0; font-size: 26px; line-height: 1.15; font-weight: 500; letter-spacing: -.7px">Verloop</h1><span style="color: {mu}">Loopband, nu 21:40</span></div></header>'
   + f'<div style="padding: 18px 24px 14px; display: flex; align-items: baseline; gap: 10px"><b style="font-size: 40px; line-height: 1; font-weight: 500; letter-spacing: -1.5px">14:20</b><span style="color: {mu}">Veeg om terug te kijken</span></div>'
   + big14('Snelheid', 'km/u', '9,4', SP14) + big14('Helling', '%', '3', HE14) + big14('Gewichtsvest', 'kg', '5', VE14, 'Gewicht') + axis14('0:00', 'Nu', '0 30px 20px'))
fill14 = lambda a, u, v, sub, hot=False, last=False: f'<div style="min-height: 72px; padding: 0 12px 0 16px; display: flex; align-items: center; gap: 10px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="flex: 1; font-size: 16px">{a}<span style="display: block; color: {mu}; font-size: 14px">{sub}</span></span><span style="min-width: 92px; box-sizing: border-box; padding: 11px 12px; border-radius: 12px; background: {(t["tint"] if "tint" in t else s2) if hot else s2}; {f"box-shadow: inset 0 0 0 2px {ac};" if hot else ""} text-align: center; font-size: 20px; font-weight: 600">{v}</span><span style="width: 32px; color: {mu}; font-size: 14px">{u}</span></div>'
bd14('CardioEinde', 'Gestopt: lees het scherm van het toestel af', f'<header style="padding: 38px 24px 0 8px; display: flex; align-items: center">{ib("Terug", BACK)}<div style="flex: 1"><h1 style="margin: 0; font-size: 26px; line-height: 1.15; font-weight: 500; letter-spacing: -.7px">Einde</h1><span style="color: {mu}">Wat staat er op het scherm?</span></div></header>' + time14('32:10', 'Je doel van 30 minuten is gehaald', 100).replace('76px', '64px').replace('-3.5px', '-3px').replace('20px 24px 18px', '26px 24px 26px')
   + f'<section style="{card} margin: 0 12px">{fill14("Afstand", "km", "5,20", "Berekend uit je snelheid")}{fill14("Calorieën", "kcal", "410", "Dinsdag 372", True, True)}</section><p style="margin: 14px 24px 0; color: {mu}; font-size: 14px">Wat je leeg laat, wordt niet bewaard.</p>' + foot14(quiet('Verder trainen', 'min-height: 52px; border-radius: 26px') + wide14('Opslaan')))

# Na het opslaan: zoals na een workout
coach14 = coachcard.replace('Sterke sessie. Je drukte 90 kg voor 5 herhalingen, 2,5 kg meer dan je vorige beste. Ga volgende keer voor 90 kg × 6.', 'Sterke sessie. Je liep 400 meter verder dan dinsdag en hield 6 % helling zeven minuten vol. Begin volgende keer op 2 %.')
assert coach14 != coachcard
bd14('CardioNa', 'Na het opslaan, met de coach', f"""<header style="padding: 38px 10px 0 24px; display: flex; align-items: center; min-height: 48px"><span style="flex: 1; color: {mu}; font-size: 16px">Loopband, donderdag 24 december</span>{ib('Delen', 'M12 15V4M8 8l4-4 4 4M5 13v7h14v-7')}</header>
<h1 style="margin: 0; padding: 14px 24px 0; font-size: 40px; line-height: 1.06; font-weight: 500; letter-spacing: -1.5px">Je verste op de loopband</h1>
<div style="padding: 24px 24px 0; display: flex; flex-wrap: wrap; justify-content: space-between; gap: 8px 14px">{fact('32:10', 'Duur')}{fact('5,20 km', 'Afstand')}{fact('410', 'Kcal')}</div>
{coach14}
{h2('Nieuwe records', '26px 24px 0')}<div style="padding: 0 24px">{nr('Afstand', '4,80 km', '5,20 km')}{nr('Duur', '30:00', '32:10', True)}</div>
<section style="{card} margin: 22px 12px 0; padding: 16px 16px 14px">{felt}</section>
{after}
<div style="margin: 20px 24px 0; border-top: 1px solid {ln}">{row('Herstel', 'Je benen zijn morgen klaar', chev)}{row('Notitie', 'Hoe voelde het?', chev, True)}</div>
<div style="margin-top: auto; padding: 16px 12px 20px; display: flex">{pill('Klaar', False, 'flex: 1')}</div>""", 1290)
def ps14(a, b, on, last=False, p=''): return f'<div style="min-height: 72px; padding: 10px 10px 10px 16px; display: flex; align-items: center; gap: 12px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="flex: 1; min-width: 0; font-size: 16px">{a}<span style="display: block; color: {mu}; font-size: 14px">{b}</span>{f"""<span style="display: block; color: {mu}; font-size: 14px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap">{p}</span>""" if p else ""}</span>{sw(on, a)}</div>'
bd14('CardioPrompts', 'Coach, geplande prompts: Na je cardio', head('Geplande prompts', '', True) + f'<p style="margin: 10px 24px 0; color: {mu}; font-size: 14px">Op een vast moment vraagt FitLog de coach iets, in jouw woorden. Elke prompt is één vraag op je eigen sleutel, en telt mee op je daglimiet.</p>'
   + sec14('Rond een workout') + f'<section style="{card} margin: 0 12px">{ps14("Voor je workout", "Als je een workout start, bovenaan de workout", False)}{ps14("Na je workout", "Na elke workout, op de samenvatting", False)}{ps14("Na je cardio", "Na elke sessie, op de samenvatting", True, True, "Geef een eerlijke mening over deze sessie")}</section>'
   + sec14('Elke dag, week, maand en jaar') + f'<section style="{card} margin: 0 12px">{ps14("Ochtendrapport", "Elke ochtend, onder Herstel", True)}{ps14("Weekoverzicht", "Zondag om 20:00, op het weekoverzicht", True)}{ps14("Maandoverzicht", "De eerste van de maand, op het maandoverzicht", False, True)}</section>', 850)
li14 = lambda x: f'<li style="margin: 0 0 6px; padding-left: 2px">{x}</li>'
ex14 = lambda x: f'<button type="button" style="min-height: 48px; padding: 0 14px; border: 0; border-radius: 24px; background: {s2}; color: {tx}; font-weight: 600; white-space: nowrap">{x}</button>'
bd14('CardioPrompt', 'De prompt zelf, in je eigen woorden', head('Na je cardio', '', True)
   + f'<section style="{card} margin: 16px 12px 0">{ps14("Na elke sessie", "De coach antwoordt op de samenvatting. Eén vraag per sessie.", True, True)}</section>' + sec14('Je prompt')
   + f'<div style="margin: 0 12px; padding: 14px 18px; border-radius: 16px; background: {s2}; font-size: 16px; line-height: 1.45">Geef een eerlijke mening over deze sessie: ging ik vooruit op dit toestel, en waar begin ik volgende keer?</div><div style="padding: 10px 12px 0; display: flex; flex-wrap: wrap; gap: 8px">{ex14("Kritisch")}{ex14("Beter dan vorige keer?")}{ex14("Volgende keer")}</div>'
   + sec14('Lengte') + f'<div style="margin: 0 12px">{segs(("Kort", "Normaal", "Lang"), 0)}</div>'
   + sec14('Wat de coach krijgt') + f'<ul style="margin: 0; padding: 0 24px 0 40px">{li14("Het toestel, de tijd en je doel")}{li14("Je standen, en wanneer je ze veranderde")}{li14("De cijfers die je op het einde invulde")}{li14("De vorige keren op dit toestel, en je records")}{li14("Je notitie, en hoe zwaar het voelde als je dat invulde")}</ul>'
   + sec14('Uitproberen', 'Op je laatste sessie. Dat is één vraag.') + f'<div style="padding: 4px 24px 24px; display: flex">{quiet("Uitproberen", "flex: 1")}</div>', 1010)

# Achteraf
bd14('CardioKlaar', 'Later terugkijken op een sessie', head('Loopband', ib('Meer', MORE, 2.8), True) + f'<p style="margin: 0 24px; color: {mu}">Donderdag 24 december, 18:04</p>'
   + f'<div style="margin: 18px 24px 0; font-size: 56px; line-height: 1.1; font-weight: 500; letter-spacing: -2.5px">5,20<span style="font-size: 20px; letter-spacing: 0; color: {mu}"> km</span></div><p style="margin: 4px 24px 0; color: {ok}; font-weight: 500">Je verste op deze loopband</p>'
   + facts(('32:10', 'Tijd'), ('410', 'Kcal'), ('6:11', 'Per km')) + sec14('Snelheid', 'Gemiddeld 9,7 km/u', '26px 24px 12px') + f'<div style="padding: 0 24px">{course14("Snelheid", SP14, 32.17, 32.17, 312, 72, None, False)}</div>' + sec14('Helling', 'Gemiddeld 3 %', '22px 24px 12px') + f'<div style="padding: 0 24px">{course14("Helling", HE14, 32.17, 32.17, 312, 72, None, False)}{axis14("0:00", "32:10")}</div>'
   + f'<div style="margin: 24px 24px 0; border-top: 1px solid {ln}">{row("Hartslag", "Van je horloge", big("148"), True)}</div>' + nv('Trainen'), 830)
KV14 = [3.6, 3.9, 4.0, 4.2, 4.1, 4.5, 4.6, 4.8, 5.2]
def km14():
    p = series(KV14, 0, 336, 24, 130); x, y = p[-1]; i = f'c{sfx}'
    return f'<svg width="360" height="150" viewBox="0 0 360 150" role="img" aria-label="Afstand, van 3,6 naar 5,2 km" style="display: block; flex-shrink: 0">{grad(i, t["g"], t["go"])}<path d="{curve(p)} V150 H0 Z" fill="url(#{i})"></path><path d="{curve(p)}" fill="none" stroke="{ac}" stroke-width="2.5" stroke-linecap="round"></path><circle cx="{x:.0f}" cy="{y:.1f}" r="4.5" fill="{t["dot"]}"></circle></svg>'
bd14('CardioVoortgang', 'Per toestel zie je of je vooruitgaat', head('Loopband', ib('Aanpassen', EDIT9, 1.8), True) + f'<div style="margin: 10px 24px 0; color: {mu}; display: flex; align-items: center; gap: 4px">Afstand{icon(DOWN, 18)}</div><div style="margin: 2px 24px 8px; font-size: 56px; line-height: 1.1; font-weight: 500; letter-spacing: -2.5px">5,20<span style="font-size: 20px; letter-spacing: 0; color: {mu}"> km</span></div>' + km14()
   + h2('Eerdere keren', '26px 24px 0') + f'<div style="padding: 0 24px 16px">{row("Vandaag", "32:10, 410 kcal", big("5,20 km"))}{row("Dinsdag", "30:00, 372 kcal", big("4,80 km"))}{row("17 december", "30:00, 360 kcal", big("4,60 km"))}{row("12 december", "28:30, 338 kcal", big("4,50 km"), True)}</div>' + foot14(wide14('Start', True)), 830)
