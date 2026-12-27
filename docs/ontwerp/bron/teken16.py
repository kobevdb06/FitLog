# Round sixteen: the history of one exercise. The columns of the training screen come back here, so a number is read where it was typed, and the RPE has a column instead of an @.
pre16 = f'Zestien{sfx}'

def bd16(k, name, html, h=800):
    NAMES16[k] = name
    pg(f'{pre16}{k}.dc.html', f'{name}, {label}', root, html, ac, h)

_on16 = lambda x: f'solid {tx}; background: transparent; color: {tx}; font-size: 14px; font-weight: 600">{x}'
_off16 = lambda x: f'solid transparent; background: transparent; color: {mu}; font-size: 14px; font-weight: 500">{x}'
tabs16 = tabs9.replace(_on16('Info'), _off16('Info')).replace(_off16('Geschiedenis'), _on16('Geschiedenis'))
assert tabs16 != tabs9 and tabs16.count(_on16('Geschiedenis')) == 1
top16 = lambda n: head(n, ib('Favoriet', STAR) + ib('Meer', MORE, 2.8), True) + tabs16

GRID16 = {'kg': '40px 1fr 1fr 1fr 58px', 'keer': '40px 1fr 1fr 58px', 'tijd': '40px 1fr 58px'}
g16 = lambda w: f'display: grid; grid-template-columns: {GRID16[w]}; align-items: center; padding: 0 16px 0 8px'
# The names of the columns stand once, under the tabs, and stay there while the list scrolls.
cols16 = lambda w, *names: f'<div style="{g16(w)}; margin: 0 12px; height: 40px; flex-shrink: 0; color: {mu}; font-size: 13px"><span style="text-align: center">Set</span>{"".join(f"<span style=text-align:center>{x}</span>" for x in names)}<span></span></div>'
month16 = lambda a, b: f'<div style="padding: 18px 24px 8px; display: flex; align-items: baseline"><h2 style="margin: 0; flex: 1; font-size: 17px; font-weight: 600">{a}</h2><span style="color: {mu}; font-size: 14px">{b}</span></div>'

def row16(w, n, vals, end='', good=False, c=None, quiet16=False):
    f = f'font-size: 16px; font-weight: 500; font-variant-numeric: tabular-nums; text-align: center'
    cells = ''.join(f'<span style="{f}; color: {ok if good and i == 0 else mu if quiet16 or v == "-" else tx}">{v}</span>' for i, v in enumerate(vals))
    return f'<div style="{g16(w)}; min-height: 34px"><span style="text-align: center; font-weight: 500; color: {c or mu}">{n}</span>{cells}<span style="text-align: right; font-size: 13px; color: {ok if good else mu}">{end}</span></div>'

def drop16(kg, rep):
    f = 'font-size: 16px; font-weight: 500; font-variant-numeric: tabular-nums; text-align: center'
    line = f'<svg width="40" height="46" viewBox="0 0 40 46" fill="none" stroke="{ac}" stroke-width="2" stroke-linecap="round" aria-hidden="true" style="position: absolute; left: 8px; top: -12px"><path d="M20 4V19q0 10 10 10h1"></path><circle cx="34" cy="29" r="3" fill="{ac}" stroke="none"></circle></svg>'
    return f'<div style="{g16("kg")}; position: relative; min-height: 34px">{line}<span></span><span style="{f}">{kg}</span><span style="{f}">{rep}</span><span></span><span style="text-align: right; font-size: 13px; color: {ac}">Drop</span></div>'

go16 = f'<span style="display: flex; color: {mu}">{icon("M9 6l6 6-6 6", 20)}</span>'
def day16(when, rows, sub='', note=''):
    s = f'<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">{sub}</span>' if sub else ''
    t = f'<p style="margin: 4px 16px 6px; color: {mu}; font-size: 14px; line-height: 1.4">{note}</p>' if note else ''
    return f'<section style="{card} padding: 0 0 8px"><button type="button" style="width: 100%; min-height: 46px; padding: 6px 12px 4px 16px; border: 0; background: transparent; color: {tx}; text-align: left; display: flex; align-items: center"><span style="flex: 1; font-size: 15px; font-weight: 600">{when}{s}</span>{go16}</button>{t}{rows}</section>'
fab16 = f'<div style="position: absolute; right: 16px; bottom: 18px"><button type="button" style="min-height: 54px; padding: 0 20px; border: 0; border-radius: 27px; background: {tx}; color: {bg}; font-size: 15px; font-weight: 600; display: flex; align-items: center; gap: 8px">PR-poging</button></div>'

k16 = lambda n, kg, rep, rpe='-', **a: row16('kg', n, (kg, rep, rpe), **a)
def four16(kg, rpe=('7', '8', '8,5', '9'), best=False):
    return ''.join(k16(i + 1, kg, r, p, good=best and i == 0, end='Record' if best and i == 0 else '') for i, (r, p) in enumerate(zip((9, 8, 7, 6), rpe)))

bd16('Lijst', 'Elke keer op een rij, in vaste kolommen', top16('Bench Press') + cols16('kg', 'Kg', 'Keer', 'RPE')
   + month16('December', '3 keer').replace('18px 24px 8px', '6px 24px 8px') + gap(day16('Donderdag 17', four16('82,5', best=True)) + day16('Vrijdag 11', four16('80')) + day16('Zaterdag 5', four16('77,5')))
   + month16('November', '5 keer') + gap(day16('Zondag 29', four16('77,5'))) + '<div style="height: 96px; flex-shrink: 0"></div>' + fab16, 1160)

bd16('Alles', 'Met alles erop: opwarmen, falen, drop en een poging', top16('Bench Press') + cols16('kg', 'Kg', 'Keer', 'RPE')
   + month16('December', '2 keer').replace('18px 24px 8px', '6px 24px 8px')
   + gap(day16('Donderdag 17', k16('W', '40', 10, quiet16=True) + k16('W', '60', 6, quiet16=True) + k16(1, '82,5', 8, '8') + k16(2, '82,5', 7, '9') + k16('F', '82,5', 6, '10', c='#F5A623' if dark else '#8A5700') + drop16('60', 9), 'Schuin toestel, katrol dubbel', 'Schouders laag houden, dan voelt het goed.')
     + day16('Vrijdag 11', k16(1, '80', 9, '8') + k16('PR', '100', 1, end='Gelukt', c=tx) + k16('PR', '105', 1, end='Niet gelukt', c=tx).replace('font-size: 13px; color', 'font-size: 13px; line-height: 1.15; color')))
   + fab16, 800)

bd16('ZonderRpe', 'Geen RPE ingevuld: dan ook geen kolom', top16('Pull-up') + cols16('keer', 'Kg erbij', 'Keer')
   + month16('December', '2 keer').replace('18px 24px 8px', '6px 24px 8px')
   + gap(day16('Woensdag 16', row16('keer', 1, ('10', 8), 'Record', True) + row16('keer', 2, ('10', 7)) + row16('keer', 3, ('-', 10))) + day16('Woensdag 9', row16('keer', 1, ('7,5', 8)) + row16('keer', 2, ('7,5', 7)) + row16('keer', 3, ('-', 9)))) + fab16)
bd16('Tijd', 'Een oefening op tijd', top16('Plank') + cols16('tijd', 'Tijd')
   + month16('December', '2 keer').replace('18px 24px 8px', '6px 24px 8px')
   + gap(day16('Dinsdag 15', row16('tijd', 1, ('1:30',), 'Record', True) + row16('tijd', 2, ('1:15',)) + row16('tijd', 3, ('1:00',))) + day16('Dinsdag 8', row16('tijd', 1, ('1:20',)) + row16('tijd', 2, ('1:10',)) + row16('tijd', 3, ('1:00',)))) + fab16)

# The training itself, looked back on: the same columns, so the @ is gone there too.
def ex16(n, rows):
    return f'<section style="{card} padding: 8px 0 8px"><div style="display: flex; align-items: center; gap: 12px; padding: 4px 16px 6px 12px">{thumb(40)}<h3 style="margin: 0; flex: 1; font-size: 16px; font-weight: 600">{n}</h3></div>{rows}</section>'
bd16('Training', 'Een oude training: dezelfde kolommen', head('Push', ib('Meer', MORE, 2.8), True)
   + f'<p style="margin: 0 24px; color: {mu}">Donderdag 17 december, 18:04</p>' + facts(('41 min', 'Duur'), ('3.380 kg', 'Volume'), ('7', 'Sets')) + '<div style="height: 10px"></div>'
   + cols16('kg', 'Kg', 'Keer', 'RPE') + gap(ex16('Bench Press', four16('82,5', best=True)) + ex16('Shoulder Press', k16(1, '50', 8) + k16(2, '50', 8) + k16(3, '50', 7))))
