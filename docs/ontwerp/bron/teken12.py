# Round twelve, one theme: today's training as a widget on the phone's own home screen. Runs with the helpers of gen4 to gen11.
pre12 = f'Twaalf{sfx}'
dk12 = sfx == 'Donker'

def bd12(k, name, html, h=800):
    NAMES12[k] = name
    pg(f'{pre12}{k}.dc.html', f'{name}, {label}', root, html, ac, h)

# The phone around it: a plain wallpaper and apps without a brand, so the widget is what you look at.
wall12 = 'linear-gradient(165deg, #22384A 0%, #1B2A3E 45%, #2B2740 100%)' if dk12 else 'linear-gradient(165deg, #BFD5DF 0%, #CBD6E6 45%, #DCD3E3 100%)'
on12 = '#F1F3F7' if dk12 else '#1B2130'
sf12 = '#1A202B' if dk12 else '#FFFFFF'
app12 = lambda d, n, c: f'<span style="width: 72px; display: flex; flex-direction: column; align-items: center; gap: 6px; font-size: 12px; color: {on12}"><span style="width: 54px; height: 54px; border-radius: 27px; background: {c}; color: #fff; display: flex; align-items: center; justify-content: center">{icon(d, 25, 1.9)}</span>{n}</span>'
A12 = [('M6 4h3l2 5-2.500 1.500a11 11 0 0 0 5 5L15 13l5 2v3a2 2 0 0 1-2 2A15 15 0 0 1 4 6a2 2 0 0 1 2-2z', 'Telefoon', '#3E8E63'),
       ('M4 5h16v11H9l-5 4z', 'Berichten', '#3F74C9'),
       ('M4 8h4l1.500-2.500h5L16 8h4v11H4zM12 10a3.200 3.200 0 1 0 0 6.400 3.200 3.200 0 0 0 0-6.400', 'Camera', '#5B6472'),
       ('M3 12h2M19 12h2M6.500 7.500v9M17.500 7.500v9M9.500 9.500v5M14.500 9.500v5M9.500 12h5', 'FitLog', '#2F6BEB')]
apps12 = f'<div style="margin-top: auto; padding: 0 20px 30px; display: flex; justify-content: space-between">{"".join(app12(d, n, c) for d, n, c in A12)}</div>'
bar12 = f'<div style="height: 32px; padding: 0 20px; display: flex; align-items: center; justify-content: space-between; font-size: 13px; font-weight: 500; color: {on12}; flex-shrink: 0"><span>17:32</span><span>84%</span></div>'
date12 = lambda d: f'<p style="margin: 22px 24px 20px; font-size: 20px; color: {on12}">{d}</p>'
home12 = lambda d, x: f'<main style="flex: 1; display: flex; flex-direction: column; background: {wall12}">{bar12}{date12(d)}{x}{apps12}</main>'

# The widget: four cells wide, two high, or a square of two by two.
sh12 = 'box-shadow: 0 6px 20px rgba(10,16,28,.18);'
wide12 = lambda x: f'<section style="margin: 0 16px; height: 156px; box-sizing: border-box; flex-shrink: 0; padding: 16px; border-radius: 24px; background: {sf12}; color: {tx}; {sh12} display: flex; flex-direction: column; justify-content: center">{x}</section>'
small12 = lambda x: f'<section style="width: 158px; height: 158px; box-sizing: border-box; padding: 14px; border-radius: 24px; background: {sf12}; color: {tx}; {sh12} display: flex; flex-direction: column">{x}</section>'
kop12 = lambda a, s=24: f'<h2 style="margin: 0; font-size: {s}px; font-weight: 600; letter-spacing: -.5px; line-height: 1.2">{a}</h2>'
sub12 = lambda a, m='3px 0 0', s=14: f'<p style="margin: {m}; color: {mu}; font-size: {s}px; line-height: 1.4">{a}</p>'
def knop12(a, play=False, stil=False):
    h = pill(a, play, 'min-height: 48px; padding: 0 20px;')
    return h.replace(f'background: {tx}', f'background: {s2}').replace(f'color: {bg}', f'color: {tx}') if stil else h
def groot12(a, b, btn='', onder=''):
    return wide12(f'<div style="display: flex; align-items: center; gap: 12px"><div style="flex: 1; min-width: 0">{kop12(a)}{sub12(b)}</div>{btn}</div>{onder}')
lijst12 = lambda x, s=15: f'<p style="font-size: {s}px; margin: 14px 0 0; padding-top: 12px; border-top: 1px solid {ln}; line-height: 1.5">{x}</p>'
balk12 = lambda n, van: f'<div role="img" aria-label="{n} van {van} sets gedaan" style="margin-top: 14px; height: 6px; border-radius: 3px; background: {s2}; overflow: hidden"><div style="width: {100*n/van:.0f}%; height: 6px; border-radius: 3px; background: {ac}"></div></div>'

bd12('Vandaag', 'Vandaag staat er een training', home12('Donderdag 24 december', groot12('Push', '5 oefeningen, 55 min', knop12('Start', True), lijst12('Bench Press, Shoulder Press, Cable Lateral Raise en nog 2'))))
bd12('Bezig', 'Je bent bezig', home12('Donderdag 24 december', groot12('Push', '6 van 16 sets gedaan', knop12('Verder'), balk12(6, 16) + sub12('Nu Shoulder Press', '10px 0 0', 15).replace(f'color: {mu}', f'color: {tx}'))))
bd12('Klaar', 'Je training is gedaan', home12('Donderdag 24 december', groot12('Push is gedaan', '52 min, 16 sets', f'<span style="width: 44px; height: 44px; border-radius: 22px; background: {t["ok"]}; color: {t["oktx"]}; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{icon(CHECK, 24, 2.4)}</span>', lijst12('Zaterdag Pull'))))
bd12('Rust', 'Rustdag', home12('Vrijdag 25 december', groot12('Rustdag', 'Je trainde al 3 keer deze week', '', lijst12('Morgen Pull, 6 oefeningen'))))

bd12('Pincode', 'Met een pincode op FitLog', home12('Donderdag 24 december', groot12('Trainingsdag', '5 oefeningen, 55 min', knop12('Start', True), lijst12('De oefeningen zie je in FitLog'))))

r12 = lambda a, b, n: f'<div style="display: flex; flex-direction: column; gap: 8px; align-items: center">{small12(a + b)}<span style="font-size: 13px; color: {on12}">{n}</span></div>'
onder12 = lambda x: f'<div style="margin-top: auto; display: flex">{x}</div>'
breed12 = lambda a, play=False, stil=False: onder12(knop12(a, play, stil).replace('flex-shrink: 0', 'flex: 1; white-space: nowrap'))
rij12 = lambda *x: f'<div style="padding: 0 16px 18px; display: flex; justify-content: space-between">{"".join(x)}</div>'
bd12('Klein', 'Het kleine formaat', home12('Het kleine formaat, twee bij twee',
     rij12(r12(kop12('Push', 22) + sub12('5 oefeningen'), breed12('Start', True), 'Training vandaag'), r12(kop12('Push', 22) + sub12('6 van 16 sets'), breed12('Verder'), 'Bezig'))
   + rij12(r12(kop12('Push is gedaan', 22) + sub12('52 min, 16 sets'), onder12(sub12('Zaterdag Pull', '0').replace(f'color: {mu}', f'color: {tx}')), 'Gedaan'), r12(kop12('Rustdag', 22) + sub12('Morgen Pull'), '', 'Rustdag'))))
wat12 = lambda x: f'<p style="margin: 0 24px 8px; font-size: 13px; color: {on12}">{x}</p>'
gat12 = '<div style="height: 20px; flex-shrink: 0"></div>'
bd12('Anders', 'Andere dagen', home12('Andere dagen',
     wat12('Twee trainingen op één dag') + groot12('Push', '5 oefeningen, 55 min', knop12('Start', True), lijst12('Daarna Core'))
   + gat12 + wat12('Je hebt niets gepland') + groot12('Niets gepland', 'Kies zelf een routine', knop12('Kies', stil=True), lijst12('Laatst Pull, dinsdag'))
   + gat12 + wat12('Je opende FitLog al meer dan een week niet') + groot12('FitLog', 'Open de app om bij te werken', knop12('Open', stil=True)) + gat12), 900)
# The largest text on the phone: the same height, so fewer names instead of a second line.
g12 = lambda a, b, btn, onder: wide12(f'<div style="display: flex; align-items: center; gap: 12px"><div style="flex: 1; min-width: 0">{kop12(a, 30)}{sub12(b, "2px 0 0", 18)}</div>{btn.replace("font-size: 16px", "font-size: 20px")}</div>{onder}')
bd12('Groot', 'Met grote letters', home12('Donderdag 24 december',
     g12('Push', '5 oefeningen', knop12('Start', True), lijst12('Bench Press en nog 4', 19).replace('margin: 14px', 'margin: 10px').replace('padding-top: 12px', 'padding-top: 8px'))
   + gat12 + g12('Push', '6 van 16 sets', knop12('Verder'), balk12(6, 16) + sub12('Nu Shoulder Press', '8px 0 0', 19).replace(f'color: {mu}', f'color: {tx}'))))
