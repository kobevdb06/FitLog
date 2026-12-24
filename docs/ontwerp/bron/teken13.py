# Round thirteen, one theme: how things come on the screen and go off it, playing by themselves at the speed of the app.
pre13 = f'Dertien{sfx}'
R13 = 5000  # one round, in ms
IN13, UIT13, MV13 = 'cubic-bezier(.215,.61,.355,1)', 'cubic-bezier(.55,.055,.675,.19)', 'cubic-bezier(.645,.045,.355,1)'

def kf13(name, *steps):
    """steps: (at ms, css, curve to the next one). Names differ per theme: both stand on one page."""
    return f'@keyframes {name}{sfx}{{' + ''.join(f'{at * 100 / R13:.2f}%{{{css};animation-timing-function:{e}}}' for at, css, e in steps) + '}\n'

def bd13(k, name, html, css, h=800):
    NAMES13[k] = name
    pg(f'{pre13}{k}.dc.html', f'{name}, {label}', root, html, ac, h)
    STYLE13[f'{pre13}{k}.dc.html'] = css + '.m{animation-duration:5s;animation-iteration-count:infinite;animation-fill-mode:both}\n@media (prefers-reduced-motion: reduce){.m{animation:none !important}}\n'

mv13 = lambda n, x, st='': f'<div class="m" style="{st}animation-name: {n}{sfx}">{x}</div>'
kop13 = lambda a, sub='': f'<header style="padding: 44px 24px 0"><h1 style="margin: 0; font-size: 32px; line-height: 1.15; font-weight: 500; letter-spacing: -1px">{a}</h1>' + (f'<p style="margin: 6px 0 0; color: {mu}">{sub}</p>' if sub else '') + '</header>'
uit13 = lambda x: f'<p style="margin: auto 24px 28px; color: {mu}; font-size: 14px; line-height: 1.45">{x}</p>'
vak13 = lambda x, m='0 12px', p='16px': f'<section style="{card} margin: {m}; padding: {p}">{x}</section>'
regel13 = lambda a, b, last=False: f'<div style="display: flex; justify-content: space-between; align-items: center; min-height: 48px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span>{a}</span><b style="font-weight: 600">{b}</b></div>'

# A page: it slides in empty, stands still, and only then fades in.
css = kf13('blz', (0, 'transform:translateX(100%)', IN13), (300, 'transform:translateX(0)', 'linear'), (5000, 'transform:translateX(0)', 'linear'))
css += kf13('inh', (0, 'opacity:0', 'linear'), (380, 'opacity:0', IN13), (630, 'opacity:1', 'linear'), (5000, 'opacity:1', 'linear'))
inh13 = vak13(regel13('Trainingen', '3') + regel13('Sets', '48') + regel13('Volume', '18.420 kg', True), '20px 12px 0', '4px 16px') + vak13(f'<h2 style="margin: 0 0 6px; font-size: 16px; font-weight: 600">Sterker</h2><p style="margin: 0; color: {mu}">Bench Press, 82,5 kg</p>', '8px 12px 0')
bd13('Pagina', 'Een pagina komt binnen', f'<main style="flex: 1; position: relative; overflow: hidden; background: {s}">' + mv13('blz', kop13('Deze week', '21 tot 27 december') + mv13('inh', inh13) + uit13('De pagina schuift binnen, staat stil, en dan komt de inhoud zacht op. Laden toont pas na 0,3 seconde een cirkel.'), f'position: absolute; inset: 0; display: flex; flex-direction: column; background: {bg}; ') + '</main>', css)

# A part of a page: it grows open, and what is under it makes room.
OPEN13 = 90
css = kf13('vak', (0, 'height:0;opacity:0', 'linear'), (900, 'height:0;opacity:0', IN13), (1150, f'height:{OPEN13}px;opacity:1', 'linear'), (3400, f'height:{OPEN13}px;opacity:1', UIT13), (3600, 'height:0;opacity:0', 'linear'), (5000, 'height:0;opacity:0', 'linear'))
meld13 = vak13(f'<h2 style="margin: 0 0 4px; font-size: 16px; font-weight: 600">Tijd voor een lichtere week</h2><p style="margin: 0; color: {mu}">Je traint al 8 weken zwaar.</p>', '0 12px 8px', '16px 16px 18px')
bd13('Deel', 'Een deel komt erbij', kop13('Dag Sam', 'Donderdag 24 december') + '<div style="height: 20px"></div>' + mv13('vak', meld13, 'overflow: hidden; ') + vak13(f'<h2 style="margin: 0; font-size: 26px; font-weight: 600; letter-spacing: -.6px">Push</h2><p style="margin: 4px 0 16px; color: {mu}">5 oefeningen, 55 min</p>' + pill('Start', True, 'min-height: 48px; padding: 0 20px;')) + vak13(regel13('Herstel', 'Goed') + regel13('Stappen', '8.432', True), '8px 12px 0', '4px 16px') + uit13('Het groeit open in 0,25 seconde en wat eronder staat schuift mee. Weggaan duurt 0,2 seconde.'), css)

# A row: the same, in a list you change yourself.
css = kf13('rij', (0, 'height:0;opacity:0', 'linear'), (900, 'height:0;opacity:0', IN13), (1150, 'height:56px;opacity:1', 'linear'), (3400, 'height:56px;opacity:1', UIT13), (3600, 'height:0;opacity:0', 'linear'), (5000, 'height:0;opacity:0', 'linear'))
hok13 = lambda x: f'<span style="flex: 1; height: 40px; border-radius: 12px; background: {s2}; display: flex; align-items: center; justify-content: center; font-weight: 600">{x}</span>'
vink13 = lambda on: f'<span style="width: 36px; height: 36px; box-sizing: border-box; border-radius: 12px; display: flex; align-items: center; justify-content: center; {f"background: {ok}; color: " + t["oktx"] if on else f"border: 2px solid {edge}"}">{icon(CHECK, 20, 2.8) if on else ""}</span>'
set13 = lambda n, on: f'<div style="height: 56px; display: flex; align-items: center; gap: 10px"><span style="width: 24px; text-align: center; color: {mu}">{n}</span>{hok13("80")}{hok13("8")}{vink13(on)}</div>'
bd13('Rij', 'Een rij komt erbij of gaat weg', kop13('Push', '18:42, 2 van 15 sets') + vak13(f'<h2 style="margin: 0 0 8px; font-size: 18px; font-weight: 600">Bench Press</h2>' + set13(1, True) + set13(2, True) + set13(3, False) + mv13('rij', set13(4, False), 'overflow: hidden; ') + f'<p style="margin: 8px 0 0; min-height: 40px; display: flex; align-items: center; color: {ac}; font-weight: 600">Set toevoegen</p>', '20px 12px 0') + vak13(f'<b style="font-weight: 600">Shoulder Press</b><p style="margin: 2px 0 0; color: {mu}">3 sets, 50 kg</p>', '8px 12px 0', '10px 16px') + uit13('Sets, eten, notities, momenten en eigen vragen doen het allemaal zo.'), css)

# The small ones: a tick, a bar, a menu.
css = kf13('tik', (0, 'opacity:0;transform:scale(.6)', 'linear'), (900, 'opacity:0;transform:scale(.6)', IN13), (1050, 'opacity:1;transform:scale(1)', 'linear'), (4700, 'opacity:1;transform:scale(1)', UIT13), (4850, 'opacity:0;transform:scale(.6)', 'linear'), (5000, 'opacity:0;transform:scale(.6)', 'linear'))
css += kf13('balk', (0, 'width:40%', 'linear'), (900, 'width:40%', MV13), (1150, 'width:60%', 'linear'), (4700, 'width:60%', MV13), (4950, 'width:40%', 'linear'), (5000, 'width:40%', 'linear'))
css += kf13('menu', (0, 'opacity:0;transform:scale(.92)', 'linear'), (2000, 'opacity:0;transform:scale(.92)', IN13), (2250, 'opacity:1;transform:scale(1)', 'linear'), (3800, 'opacity:1;transform:scale(1)', UIT13), (4000, 'opacity:0;transform:scale(.98)', 'linear'), (5000, 'opacity:0;transform:scale(.98)', 'linear'))
tik13 = f'<span style="position: relative; width: 36px; height: 36px; display: block">{vink13(False)}{mv13("tik", vink13(True), "position: absolute; inset: 0; ")}</span>'
men13 = f'<div style="width: 200px; border-radius: 16px; background: {MB if dark else "#fff"}; color: {"#F1F3F7" if dark else tx}; box-shadow: 0 12px 32px rgba(0,0,0,.28); padding: 6px 0">' + ''.join(f'<div style="min-height: 48px; padding: 0 16px; display: flex; align-items: center">{x}</div>' for x in ('Vervangen', 'Notitie', 'Verwijderen')) + '</div>'
bd13('Klein', 'Een vinkje, een balk en een menu', kop13('Klein, maar hetzelfde') + vak13(f'<div style="display: flex; align-items: center; justify-content: space-between; min-height: 48px"><span>Vitamine D</span>{tik13}</div>', '20px 12px 0', '6px 16px') + vak13(f'<div style="display: flex; justify-content: space-between"><span>Eiwit</span><span style="color: {mu}">van 150 g</span></div><div style="margin-top: 12px; height: 8px; border-radius: 4px; background: {s2}; overflow: hidden">' + mv13('balk', '', f'height: 8px; border-radius: 4px; background: {ac}; ') + '</div>', '8px 12px 0') + f'<div style="position: relative; margin: 8px 12px 0">' + vak13(f'<div style="display: flex; align-items: center; justify-content: space-between; min-height: 48px"><b style="font-weight: 600">Bench Press</b>{icon("M12 5.500v.01M12 12v.01M12 18.500v.01", 22, 2.8)}</div>', '0', '6px 16px') + mv13('menu', men13, 'position: absolute; right: 8px; top: 48px; transform-origin: top right; ') + '</div>' + uit13('Een vinkje komt op, een balk schuift naar zijn nieuwe stand, en menu en vraag openen en sluiten overal even snel.'), css)
