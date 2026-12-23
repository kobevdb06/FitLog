# Round nine, one theme: the machines you do an exercise on. Runs with the helpers of gen4 to gen8.
pre9 = f'Negen{sfx}'

def bd9(k, name, html, h=800):
    NAMES9[k] = name
    pg(f'{pre9}{k}.dc.html', f'{name}, {label}', root, html, ac, h)

EDIT9 = 'M5 19l1-4L16 5l3 3L9 18zM14 7l3 3'
A9, B9 = 'Kabel bij het raam', 'Kabel bij de spiegel'
# The line of round eight, now with the machine's own name and how you set it up.
line9 = lambda a, b: f'<button type="button" style="width: 100%; min-height: 56px; margin-bottom: 6px; padding: 4px 12px 4px 16px; border: 0; background: transparent; color: {tx}; text-align: left; display: flex; align-items: center; gap: 12px"><span style="flex: 1; min-width: 0">{a}<span style="display: block; color: {mu}; font-size: 14px">{b}</span></span><span style="color: {mu}; display: flex">{icon(DOWN, 20)}</span></button>'
top9 = lambda n: f'<div style="padding: 0 2px 0 4px; display: flex; align-items: center">{grip(n)}<h2 style="margin: 0; flex: 1; font-size: 17px; font-weight: 600; letter-spacing: -.2px">{n}</h2>{ib(n + ", meer", MORE, 2.8)}</div>'
page9 = lambda n, x, sub='24:10, 5 van 10 sets', rows=rows8: whead6(sub) + stack6(f'<section style="{card} padding: 6px 0 2px">{top9(n)}{x}{add8}</section>' + ''.join(xr(*o) for o in rows)) + rest
def sets9(kg, prev, reps=(12, 10, 9)):
    return cols7() + ''.join(st(i + 1, f'{prev} × {r}', kg, r, k) for i, (r, k) in enumerate(zip(reps, ('done', 'now', 'todo'))))
raam9 = page9(EX8, line9(A9, 'Katrol 2:1, hoogte 12') + sets9('90', '90'))

def own9(a, b, on):
    tick = f'<span style="display: flex">{icon(CHECK, 22, 2.4)}</span>' if on else ''
    return f'<div style="min-height: 64px; border-radius: 16px; background: {s2 if on else "transparent"}; display: flex; align-items: center"><button type="button" aria-pressed="{str(on).lower()}" style="flex: 1; min-width: 0; min-height: 64px; padding: 8px 4px 8px 16px; border: 0; background: transparent; color: {tx}; text-align: left; display: flex; align-items: center; gap: 10px"><span style="flex: 1; min-width: 0; font-size: 16px; font-weight: 500">{a}<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">{b}</span></span>{tick}</button>{ib(a + " wijzigen", EDIT9, 1.8, mu)}</div>'
new9 = f'<button type="button" style="width: 100%; min-height: 56px; padding: 0 16px; border: 0; background: transparent; color: {ac}; font-size: 16px; font-weight: 600; text-align: left; display: flex; align-items: center; gap: 12px">{icon(PLUS, 22)}Nieuw toestel</button>'
field9 = lambda n, v, ph='': f'<label style="display: block; margin: 0 12px 10px; padding: 9px 16px 11px; border-radius: 16px; background: {s2}"><span style="display: block; color: {mu}; font-size: 14px">{n}</span><input type="text" value="{v}" placeholder="{ph}" style="width: 100%; box-sizing: border-box; padding: 2px 0 0; border: 0; outline: 0; background: transparent; color: {tx}; font: inherit; font-size: 16px; font-weight: 500"></label>'

# On a sheet the track would have the colour of the sheet itself.
segs9 = lambda items, on: segs(items, on).replace(f'background: {s};', f'background: {bg};', 1) if dark else segs(items, on)

bd9('Training', 'Je toestel staat onder de naam', raam9)
bd9('Kiezen', 'Een tik: welk toestel heb je nu?', raam9 + scrim + sheet6(title8('Welk toestel?') + f'<div style="padding: 0 8px">{own9(A9, "Katrol 2:1, hoogte 12", True)}{own9(B9, "Gewoon 1:1, hoogte 9", False)}{new9}</div>'))
bd9('NieuwToestel', 'Een toestel toevoegen', raam9 + scrim + sheet6(title8('Nieuw toestel') + field9('Naam', B9) + field9('Zo stel je het in', 'Hoogte 9', 'Zadel, hoogte of handvat') + f'<p style="margin: 14px 28px 8px; color: {mu}; font-size: 14px">Katrol</p><div style="padding: 0 12px">{segs9(["Gewoon 1:1", "2:1", "Andere"], 0)}</div><p style="margin: 10px 28px 20px; color: {mu}; font-size: 14px">45 kg op het toestel telt als 45 kg.</p><div style="padding: 0 12px">{pill("Bewaren", False, "width: 100%")}</div>'))
bd9('AnderToestel', 'Gewisseld: de cijfers van dat toestel', page9(EX8, line9(B9, 'Gewoon 1:1, hoogte 9') + sets9('42,5', '42,5', (12, 11, 9))))
bd9('Machine', 'Een machine: hoe stond ze ook weer?', page9('Leg Extension', line9('Machine achteraan', 'Zadel 4, rol 2') + sets9('55', '55'), '31:52, 7 van 13 sets', [('Barbell Squat', '4 sets gedaan'), ('Lying Leg Curls', '3 sets, 40 kg')]).replace('>Push<', '>Benen<'))

tabs9 = f'<div role="tablist" style="display: flex; justify-content: space-between; padding: 2px 24px 0; border-bottom: 1px solid {ln}">' + ''.join(f'<button type="button" role="tab" aria-selected="{str(x == "Info").lower()}" style="min-height: 48px; padding: 0; border: 0; border-bottom: 2.5px solid {tx if x == "Info" else "transparent"}; background: transparent; color: {tx if x == "Info" else mu}; font-size: 14px; font-weight: {600 if x == "Info" else 500}">{x}</button>' for x in ('Info', 'Geschiedenis', 'Grafieken', 'Records')) + '</div>'
bd9('Oefening', 'Bij de oefening, al je toestellen', f'''{head(EX8, ib('Favoriet', STAR) + ib('Meer', MORE, 2.8), True)}{tabs9}
<div style="display: flex; align-items: center; gap: 14px; margin: 18px 24px 0">{thumb(56)}<span><b style="font-size: 17px; font-weight: 600">{EX8}</b><span style="display: block; color: {mu}">Kabel, triceps</span></span></div>
{h2('Toestellen', '26px 24px 8px')}<section style="{card} margin: 0 12px">{se(A9, 'Katrol 2:1, hoogte 12', chev)}{se(B9, 'Gewoon 1:1, hoogte 9', chev)}{new9}</section>
{h2('Uitvoering', '26px 24px 6px')}<p style="margin: 0 24px; font-size: 16px; line-height: 1.5">Attach a straight or angled bar to a high pulley and grab with an overhand grip (palms facing down) at shoulder width.</p>''', 760)
g9 = lambda a: f'<p style="margin: 0; padding: 2px 16px 6px; color: {mu}; font-size: 14px">{a}</p>'
bd9('Geschiedenis', 'Later, in je geschiedenis', f'''{head('Push', ib('Meer', MORE, 2.8), True)}
<p style="margin: 0 24px; color: {mu}">Woensdag 23 december, 18:04</p>{facts(('52 min', 'Duur'), ('4.155 kg', 'Volume'), ('7', 'Sets'))}
{gap(tx5(EX8, g9(A9 + ', katrol 2:1') + his8(1, '90 kg × 12', 'telt als 45 kg') + his8(2, '90 kg × 10', 'telt als 45 kg') + his8(3, '90 kg × 9', 'telt als 45 kg')) + tx5('Barbell Bench Press', ts(1, '85 kg × 8') + ts(2, '85 kg × 8') + ts(3, '85 kg × 8') + ts(4, '80 kg × 9')), '16px 12px 0')}{nv('Voortgang')}''', 860)
