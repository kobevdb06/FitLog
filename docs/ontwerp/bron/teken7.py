# Round seven, one theme: an attempt at a record. Runs with the helpers of gen4 to gen6.
pre7 = f'Zeven{sfx}'

def bd7(k, name, html, h=800):
    NAMES7[k] = name
    pg(f'{pre7}{k}.dc.html', f'{name}, {label}', root, html, ac, h)

EX7 = 'Barbell Bench Press'
rows7 = [('Shoulder Press', '3 sets, 50 kg'), ('Triceps Pushdown', '3 sets, 35 kg')]
line7 = f'border-top: 1px solid {ln}'
top7 = f'<div style="padding: 0 2px 0 4px; display: flex; align-items: center">{grip(EX7)}<h2 style="margin: 0; flex: 1; font-size: 17px; font-weight: 600; letter-spacing: -.2px">{EX7}</h2>{ib(EX7 + ", meer", MORE, 2.8)}</div>'
cols7 = lambda prev='Vorige': f'<div style="{G}; padding: 0 4px 2px 0; color: {mu}; font-size: 13px"><span style="text-align: center">Set</span><span>{prev}</span><span style="text-align: center">Kg</span><span style="text-align: center">Keer</span><span></span></div>'
card7 = lambda x: f'<section style="{card} padding: 6px 0 2px">{top7}{x}</section>'
page7 = lambda sub, x, foot=rest: whead6(sub) + stack6(card7(x) + ''.join(xr(*o) for o in rows7)) + foot
dot7 = lambda c, d, fg: f'<span style="width: 32px; height: 32px; border-radius: 16px; background: {c}; color: {fg}; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{icon(d, 18, 2.6)}</span>'
yes7 = dot7(ok, CHECK, t['oktx'])
no7 = dot7(s2, CLOSE6, tx)

# The warm-ups once they are done: one line, a tap opens them again.
warm7 = f'<button type="button" style="width: 100%; min-height: 52px; padding: 0 12px 0 16px; border: 0; background: transparent; color: {tx}; text-align: left; display: flex; align-items: center; gap: 12px"><span style="flex: 1">Opwarmen<span style="color: {mu}">, 4 sets gedaan</span></span><span style="color: {mu}; display: flex">{icon(DOWN, 20)}</span></button>'
# An attempt that has its answer. A tap changes it.
done7 = lambda kg, won, sub: f'<button type="button" style="width: 100%; min-height: 64px; padding: 8px 16px; border: 0; {line7}; background: transparent; color: {tx}; text-align: left; display: flex; align-items: center; gap: 14px">{yes7 if won else no7}<span style="flex: 1; min-width: 0"><b style="font-size: 18px; font-weight: 600">{kg} kg</b><span style="display: block; color: {ok if won else mu}; font-size: 14px">{sub}</span></span><span style="color: {ac}; font-weight: 600">Wijzig</span></button>'
next7 = lambda a, b, d, last=False: f'<button type="button" style="width: 100%; min-height: 60px; padding: 8px 12px 8px 16px; border: 0; {"" if last else f"border-bottom: 1px solid {ln}"}; background: transparent; color: {tx}; text-align: left; display: flex; align-items: center; gap: 14px"><span style="width: 32px; display: flex; justify-content: center; color: {ac}">{icon(d, 22, 2)}</span><span style="flex: 1; font-weight: 500">{a}<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">{b}</span></span>{chev}</button>'
then7 = lambda again: f'<div style="{line7}">{next7("Nog een poging", again, M_ICONS["cup"])}{next7("Sets voor reps", "Gewone sets, onder je poging", PLUS, True)}</div>'
ask7 = lambda kg, n='Poging': f'<div style="{line7}; padding: 16px"><div style="display: flex; align-items: baseline; justify-content: space-between"><span style="color: {mu}">{n}</span><span style="color: {mu}">Record 100 kg</span></div><button type="button" aria-label="Gewicht aanpassen" style="min-height: 56px; padding: 0; border: 0; background: transparent; color: {tx}; font-size: 40px; line-height: 1.2; font-weight: 500; letter-spacing: -1.2px">{kg} <span style="font-size: 20px; letter-spacing: 0; color: {mu}">kg × 1</span></button><div style="display: flex; gap: 8px; margin-top: 12px">{quiet("Niet gehaald", "flex: 1; min-height: 52px; border-radius: 26px; font-size: 16px; padding: 0 8px")}{pill("Gehaald", False, "flex: 1; padding: 0 8px")}</div></div>'

# ---------------------------------------------------------------- tijdens de training
ahead7 = f'<div style="{line7}; min-height: 60px; padding: 8px 16px; box-sizing: border-box; display: flex; align-items: center; gap: 14px"><span style="width: 32px; display: flex; justify-content: center; color: {mu}">{icon(M_ICONS["cup"], 22, 2)}</span><span style="flex: 1"><b style="font-size: 18px; font-weight: 600">102,5 kg</b><span style="display: block; color: {mu}; font-size: 14px">Je poging, na nog 2 opwarmsets</span></span></div>'
bd7('Opwarmen', 'Opwarmen', page7('12:10, 2 van 11 sets', cols7('') + st('W', '', '40', 8, 'done') + st('W', '', '60', 5, 'done') + st('W', '', '80', 3, 'now') + st('W', '', '92,5', 1, 'todo') + ahead7), 800)
bd7('Poging', 'De poging: je kiest zelf hoe het ging', page7('21:35, 4 van 11 sets', warm7 + ask7('102,5')), 760)
bd7('NietGehaald', 'Niet gehaald', page7('22:20, 5 van 11 sets', warm7 + done7('102,5', False, 'Niet gehaald') + then7('Kies zelf het gewicht')), 760)
bd7('Gehaald', 'Gehaald', page7('22:20, 5 van 11 sets', warm7 + done7('102,5', True, 'Gehaald, nieuw record') + then7('Voorstel: 105 kg')), 760)
add7 = f'<button type="button" style="width: 100%; min-height: 48px; border: 0; background: transparent; color: {ac}; font-weight: 600">Set toevoegen</button>'
reps7 = f'<div style="{line7}; padding-top: 10px">{cols7()}{st(1, "80 × 8", "80", 8, "done")}{st(2, "80 × 7", "80", 8, "now")}{add7}</div>'
bd7('SetsVoorReps', 'Daarna sets voor reps', page7('27:40, 6 van 13 sets', warm7 + done7('102,5', False, 'Niet gehaald') + reps7), 800)

# ---------------------------------------------------------------- achteraf
pick7 = lambda a, b, d, on, last=False: f'<button type="button" aria-pressed="{str(on).lower()}" style="width: 100%; min-height: 64px; padding: 8px 16px; border: 0; border-radius: 16px; background: {s2 if on else "transparent"}; color: {tx}; text-align: left; display: flex; align-items: center; gap: 14px">{d}<span style="flex: 1; font-size: 16px; font-weight: 500">{a}<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">{b}</span></span></button>'
open7 = f'<span style="width: 32px; height: 32px; box-sizing: border-box; border-radius: 16px; border: 2px solid {edge}; flex-shrink: 0"></span>'
bd7('Wijzigen', 'Je antwoord wijzigen', page7('22:20, 5 van 11 sets', warm7 + done7('102,5', True, 'Gehaald, nieuw record') + then7('Voorstel: 105 kg')) + scrim + sheet6(f'<h2 style="margin: 0 24px 14px; font-size: 24px; line-height: 1.2; font-weight: 500; letter-spacing: -.6px">Hoe ging 102,5 kg?</h2><div style="padding: 0 8px">{pick7("Gehaald", "Telt als record", yes7, True)}{pick7("Niet gehaald", "Je record blijft 100 kg", no7, False)}{pick7("Nog niet gedaan", "Zet de poging weer open", open7, False)}</div>'), 760)
his7 = lambda n, v, tag, c: f'<button type="button" style="width: 100%; min-height: 44px; padding: 0 16px; border: 0; background: transparent; color: {tx}; text-align: left; display: flex; align-items: center"><span style="width: 34px; color: {mu}; display: flex">{n}</span><span style="flex: 1; font-size: 16px; font-weight: 500; color: {c}">{v}</span><span style="color: {mu}; font-size: 14px">{tag}</span></button>'
cup7 = icon(M_ICONS['cup'], 18, 2)
bd7('Geschiedenis', 'Later, in je geschiedenis', f'''{head('Push', ib('Meer', MORE, 2.8), True)}
<p style="margin: 0 24px; color: {mu}">Dinsdag 22 december, 18:04</p>{facts(('58 min', 'Duur'), ('3.690 kg', 'Volume'), ('8', 'Sets'))}
{gap(tx5(EX7, ts('W', '40 kg × 8') + ts('W', '60 kg × 5') + ts('W', '80 kg × 3') + ts('W', '92,5 kg × 1') + his7(cup7, '102,5 kg', 'Niet gehaald', tx) + ts(1, '80 kg × 8') + ts(2, '80 kg × 8')) + tx5('Shoulder Press', ts(1, '50 kg × 8') + ts(2, '50 kg × 8') + ts(3, '50 kg × 7')), '16px 12px 0')}
{note('Tik op een set om ze te verbeteren. Bij een poging kies je daar gehaald of niet gehaald.', '12px 24px 18px')}{nv('Voortgang')}''', 910)
