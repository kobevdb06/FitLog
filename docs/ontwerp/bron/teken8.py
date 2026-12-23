# Round eight, one theme: a pulley that makes the stack weigh less. Runs with the helpers of gen4 to gen7.
pre8 = f'Acht{sfx}'

def bd8(k, name, html, h=800):
    NAMES8[k] = name
    pg(f'{pre8}{k}.dc.html', f'{name}, {label}', root, html, ac, h)

EX8 = 'Triceps Pushdown'
rows8 = [('Barbell Bench Press', '4 sets gedaan'), ('Cable Lateral Raise', '3 sets, 10 kg')]
top8 = f'<div style="padding: 0 2px 0 4px; display: flex; align-items: center">{grip(EX8)}<h2 style="margin: 0; flex: 1; font-size: 17px; font-weight: 600; letter-spacing: -.2px">{EX8}</h2>{ib(EX8 + ", meer", MORE, 2.8)}</div>'
# One line under the name: which pulley, and what the weight really is. A tap changes it.
line8 = lambda a, b: f'<button type="button" style="width: 100%; min-height: 48px; margin-bottom: 6px; padding: 0 12px 0 16px; border: 0; background: transparent; color: {tx}; text-align: left; display: flex; align-items: center; gap: 12px"><span style="flex: 1">{a}<span style="color: {mu}">{b}</span></span><span style="color: {mu}; display: flex">{icon(DOWN, 20)}</span></button>'
add8 = f'<button type="button" style="width: 100%; min-height: 48px; border: 0; background: transparent; color: {ac}; font-weight: 600">Set toevoegen</button>'
card8 = lambda x: f'<section style="{card} padding: 6px 0 2px">{top8}{x}{add8}</section>'
page8 = lambda x: whead6('24:10, 5 van 10 sets') + stack6(card8(x) + ''.join(xr(*o) for o in rows8)) + rest
sets8 = lambda kg: cols7() + st(1, f'{kg} × 12', kg, 12, 'done') + st(2, f'{kg} × 10', kg, 10, 'now') + st(3, f'{kg} × 9', kg, 9, 'todo')
half8 = page8(line8('Katrol 2:1', ', 90 kg telt als 45 kg') + sets8('90'))
full8 = page8(line8('Gewoon 1:1', ', gewicht telt volledig') + sets8('45'))

title8 = lambda x: f'<h2 style="margin: 0 24px 14px; font-size: 24px; line-height: 1.2; font-weight: 500; letter-spacing: -.6px">{x}</h2>'
pick8 = lambda a, b, on: f'<button type="button" aria-pressed="{str(on).lower()}" style="width: 100%; min-height: 64px; padding: 8px 16px; border: 0; border-radius: 16px; background: {s2 if on else "transparent"}; color: {tx}; text-align: left; display: flex; align-items: center; gap: 14px"><span style="flex: 1; font-size: 16px; font-weight: 500">{a}<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">{b}</span></span>{f"""<span style="display: flex">{icon(CHECK, 22, 2.4)}</span>""" if on else ""}</button>'
tip8 = f'<p style="margin: 14px 24px 0; padding-top: 14px; {line7}; color: {mu}; font-size: 14px; line-height: 1.45"><b style="color: {tx}; font-weight: 600">Weet je het niet?</b> Trek het handvat uit. Gaan de gewichten maar half zo ver omhoog als je hand beweegt, dan is het 2:1.</p>'

bd8('Training', 'Een toestel met katrol', half8)
bd8('Kiezen', 'Kiezen welk toestel het is', full8 + scrim + sheet6(title8('Welk toestel is het?') + f'<div style="padding: 0 8px">{pick8("Gewoon 1:1", "45 kg telt als 45 kg", True)}{pick8("Katrol 2:1", "90 kg telt als 45 kg", False)}{pick8("Andere verhouding", "Bijvoorbeeld 3:1 of 4:1", False)}</div>' + tip8))
bd8('AnderToestel', 'Dezelfde oefening, een ander toestel', full8)
bd8('Eerdere', 'De eerste keer: en je vorige trainingen?', half8 + scrim + ask6('Ook je vorige trainingen?', 'Je deed Triceps Pushdown al 14 keer. Stond je toen aan een toestel met katrol 2:1, dan telt FitLog die gewichten ook voor de helft.', pill('Ja, alles omrekenen', False, 'width: 100%') + quiet('Nee, vanaf vandaag', 'width: 100%; min-height: 52px; border-radius: 26px; font-size: 16px')))
own8 = lambda n, v, last=False: se(n, v, chev, last)
bd8('Instellingen', 'Instellingen, Training, Katrollen', f'''{head('Katrollen', '', True)}
{note('Sommige kabels trekken via een katrol. Dan voelt 90 kg op het toestel als 45 kg.', '4px 24px 0')}
{h2('Nieuwe oefening', '22px 24px 8px')}<div style="padding: 0 12px">{segs(['Gewoon 1:1', '2:1', 'Andere'], 0)}</div>
<section style="{card} margin: 14px 12px 0">{se('Bij kabels', 'Toon de keuze onder de naam', sw(True, 'Bij kabels'))}{se('Bij machines', 'Met een gewichtenblok', sw(False, 'Bij machines'), True)}</section>
{h2('Jouw oefeningen', '22px 24px 8px')}<section style="{card} margin: 0 12px">{own8('Triceps Pushdown', 'Katrol 2:1')}{own8('Cable Lateral Raise', 'Katrol 2:1')}{own8('Cable Row', 'Gewoon 1:1', True)}</section>''', 760)
his8 = lambda n, a, b: f'<div style="min-height: 44px; padding: 0 16px; display: flex; align-items: center"><span style="width: 34px; color: {mu}">{n}</span><span style="flex: 1; font-size: 16px; font-weight: 500">{a}</span><span style="color: {mu}; font-size: 14px">{b}</span></div>'
bd8('Geschiedenis', 'Later, in je geschiedenis', f'''{head('Push', ib('Meer', MORE, 2.8), True)}
<p style="margin: 0 24px; color: {mu}">Woensdag 23 december, 18:04</p>{facts(('52 min', 'Duur'), ('4.155 kg', 'Volume'), ('7', 'Sets'))}
{gap(tx5(EX8, f'<p style="margin: 0; padding: 2px 16px 6px; color: {mu}; font-size: 14px">Katrol 2:1</p>' + his8(1, '90 kg × 12', 'telt als 45 kg') + his8(2, '90 kg × 10', 'telt als 45 kg') + his8(3, '90 kg × 9', 'telt als 45 kg')) + tx5('Barbell Bench Press', ts(1, '85 kg × 8') + ts(2, '85 kg × 8') + ts(3, '85 kg × 8') + ts(4, '80 kg × 9')), '16px 12px 0')}{nv('Voortgang')}''', 860)
