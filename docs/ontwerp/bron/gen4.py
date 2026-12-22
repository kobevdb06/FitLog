"""Round four: the combination, adjusted, plus coach, schema's, settings, sliders and menus."""
import sys, os, json, re
OUT = sys.argv[1]
exec(open(os.path.join(OUT, 'gen3.py'), encoding='utf-8').read())
old = {f: b for f, _, b in sheets}
sheets.clear()
TALL = {}
HELP = {}
ICON = {k: ICON.get(k) or 'M4 5h16v11H9l-5 4z' for k in ('Start', 'Trainen', 'Voortgang', 'Chat', 'Profiel')}
SHORT = H
def pg(file, title, root, html, ac, h=SHORT):
    global H
    H = h; TALL[file] = h
    page(file, title, F, root, html, ac)
    H = SHORT
def reuse(src, dst, title, root, ac, sub=(), bar='', h=SHORT):
    inner = old[src]; inner = inner[inner.index('>')+1:-len('</div>')]
    for a, b in sub:
        assert inner.count(a) == 1, a
        inner = inner.replace(a, b)
    inner, n = re.subn(r'<nav aria-label="Hoofdmenu".*?</nav>', lambda m: bar, inner, flags=re.S); assert n == 1
    pg(dst, title, root, inner, ac, h)

GRIP = 'M9 6v.01M15 6v.01M9 12v.01M15 12v.01M9 18v.01M15 18v.01'
BACK = 'M15 5l-7 7 7 7'; UP = 'M12 19V5M6 11l6-6 6 6'; DOWN = 'M7 10l5 5 5-5'; LIST = 'M4 7h16M4 12h16M4 17h10'; PEN2 = 'M4 20h4L19 9l-4-4L4 16z'
M_ICONS = {'timer': 'M12 21a8 8 0 1 0 0-16 8 8 0 0 0 0 16zM12 9v4l2.500 2M9 2h6', 'copy': 'M9 9h11v11H9zM5 15H4V4h11v1', 'stairs': 'M4 20h4v-5h5v-5h5V5h2', 'note': 'M5 4h14v10l-5 6H5zM14 20v-6h5',
           'swap': 'M4 8h15l-4-4M20 16H5l4 4', 'link': 'M10 14a4 4 0 0 0 6 0l3-3a4 4 0 0 0-6-6l-1 1M14 10a4 4 0 0 0-6 0l-3 3a4 4 0 0 0 6 6l1-1', 'hand': 'M6 12v6M6 9v0M12 4v16M18 9v6M3 12h6M15 12h6', 'skip': 'M5 5l8 7-8 7zM18 5v14', 'cup': 'M7 4h10v5a5 5 0 0 1-10 0zM7 6H4c0 3 1 4 3 4M17 6h3c0 3-1 4-3 4M12 14v5M8 20h8', 'bin': 'M5 7h14M10 7V4h4v3M7 7l1 13h8l1-13'}

def build4(t, sfx, label):
    bg, s, s2, tx, mu, ln, ac, ok = (t[k] for k in ('bg', 's', 's2', 'tx', 'mu', 'ln', 'ac', 'ok'))
    dark = t is DARK; edge = t['edge']
    red = '#FF8A8A' if dark else '#C4282E'
    track = s2 if dark else t['off']
    root = f"background: {bg}; color: {tx}; font-family: Geist, sans-serif; font-size: 15px; line-height: 1.38; font-variant-numeric: tabular-nums;"
    card = f"background: {s}; border-radius: 18px; {t['sh']}"
    pre = f'Rond{sfx}'
    def nv(x): return nav(x, f'padding: 6px 4px 14px; background: {bg}; border-top: 1px solid {ln}', tx if dark else ac, mu).replace('font-weight: 700', 'font-weight: 600')
    def ib(name, d, w=2, c=None, sz=48): return f'<button type="button" aria-label="{name}" style="width: {sz}px; height: 48px; padding: 0; border: 0; flex-shrink: 0; background: transparent; color: {c or tx}; display: flex; align-items: center; justify-content: center">{icon(d, 23, w)}</button>'
    def head(x, acts='', back=False):
        return f'<header style="padding: 38px 10px 0 {8 if back else 24}px; display: flex; align-items: center; min-height: 48px; flex-shrink: 0">{ib("Terug", BACK) if back else ""}<h1 style="margin: 0; flex: 1; min-width: 0; font-size: {24 if back else 30}px; line-height: 1.15; font-weight: 500; letter-spacing: -.8px">{x}</h1>{acts}</header>'
    # The one main action: a compact pill in the text colour, not a blue slab.
    def pill(x, play=True, extra=''):
        pl = f'<svg width="13" height="15" viewBox="0 0 13 15" aria-hidden="true"><path d="M1.500 1.200v12.600L12 7.500z" fill="currentColor" stroke="currentColor" stroke-width="1.500" stroke-linejoin="round"></path></svg>' if play else ''
        return f'<button type="button" style="min-height: 52px; padding: 0 {22 if play else 20}px; border: 0; border-radius: 26px; background: {tx}; color: {bg}; font-size: 16px; font-weight: 600; display: flex; align-items: center; justify-content: center; gap: 10px; flex-shrink: 0; {extra}">{pl}{x}</button>'
    def quiet(x, extra=''): return f'<button type="button" style="min-height: 48px; padding: 0 18px; border: 0; border-radius: 24px; background: {s2}; color: {tx}; font-weight: 600; white-space: nowrap; {extra}">{x}</button>'
    def met(w, c=None): return f'<span style="display: block; height: 5px; border-radius: 3px; background: {track}; overflow: hidden"><i style="display: block; width: {w}%; height: 5px; border-radius: 3px; background: {c or ac}"></i></span>'
    big = lambda v: f'<b style="font-weight: 500; font-size: 18px; white-space: nowrap">{v}</b>'
    chev = f'<span style="color: {mu}; display: flex">{icon(CHEV, 20)}</span>'
    def row(a, sub, v, last=False): return f'<div style="display: flex; align-items: center; min-height: 58px; gap: 12px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="flex: 1; min-width: 0">{a}<span style="display: block; color: {mu}; font-size: 14px">{sub}</span></span>{v}</div>'
    h2 = lambda x, m='24px 24px 10px', r='': f'<div style="margin: {m}; display: flex; align-items: baseline; justify-content: space-between; flex-wrap: wrap; column-gap: 12px"><h2 style="margin: 0; font-size: 18px; font-weight: 600; letter-spacing: -.2px">{x}</h2><span style="color: {mu}">{r}</span></div>'
    def chart(i, h, y0, y1, xe, lab=''):
        p = series(VALS, 0, xe, y0, y1)
        return (f'<svg width="360" height="{h}" viewBox="0 0 360 {h}" role="img" aria-label="Je Bench Press stijgt van 88 naar 105 kilo sinds juli" style="display: block; flex-shrink: 0">{grad(i, t["g"], t["go"])}'
                f'<defs><linearGradient id="{i}h" gradientUnits="userSpaceOnUse" x1="{xe-120}" y1="0" x2="{xe}" y2="0"><stop offset="0" stop-color="#fff"></stop><stop offset="1" stop-color="#000"></stop></linearGradient><mask id="{i}m" maskUnits="userSpaceOnUse" x="0" y="0" width="360" height="{h}"><rect width="360" height="{h}" fill="url(#{i}h)"></rect></mask></defs>'
                f'<path d="{curve(p)} V{h} H0 Z" fill="url(#{i})" mask="url(#{i}m)"></path><path d="{curve(p)}" fill="none" stroke="{ac}" stroke-width="2.500" stroke-linecap="round"></path><circle cx="{xe}" cy="{y0}" r="9" fill="{ac}" opacity=".25"></circle><circle cx="{xe}" cy="{y0}" r="4.500" fill="{t["dot"]}"></circle>{lab}</svg>')

    # ---- Start
    def dy(d, n, st, say, today=False):
        look = {'done': f'background: {t["fill"]}; color: #fff; font-weight: 600', 'plan': f'box-shadow: inset 0 0 0 1.5px {edge}; color: {tx}', '': f'color: {tx if today else mu}'}[st] + ('; font-weight: 600' if today else '')
        return f'<button type="button" aria-label="{say}" {f"aria-current={chr(34)}date{chr(34)}" if today else ""} style="flex: 1; min-width: 0; padding: 0; border: 0; background: transparent; display: flex; flex-direction: column; align-items: center; gap: 6px"><span style="font-size: 13px; color: {tx if today else mu}; font-weight: {600 if today else 400}">{d}</span><span style="width: 38px; height: 38px; border-radius: 19px; display: flex; align-items: center; justify-content: center; font-size: 15px; {look}">{n}</span><i style="width: 18px; height: 3px; border-radius: 2px; background: {tx if today else "transparent"}"></i></button>'
    strip = ''.join(dy(*x) for x in [('ma', 14, 'done', 'Maandag 14, Pull gedaan'), ('di', 15, 'done', 'Dinsdag 15, Benen gedaan'), ('wo', 16, '', 'Woensdag 16, niet getraind'), ('do', 17, 'plan', 'Vandaag, Push gepland', True), ('vr', 18, '', 'Vrijdag 18'), ('za', 19, 'plan', 'Zaterdag 19, Boven gepland'), ('zo', 20, '', 'Zondag 20')])
    lab = f'<text x="340" y="16" text-anchor="end" fill="{tx}" font-size="15" font-family="Geist"><tspan fill="{mu}">Bench Press</tspan> <tspan font-weight="600">105 kg</tspan></text>'
    pg(f'{pre}Start.dc.html', f'Start, {label}', root, f'''
<p style="margin: 0; padding: 42px 24px 0; font-size: 20px; line-height: 1.25; font-weight: 500; letter-spacing: -.3px">Goedemorgen, [naam]</p>
<div style="display: flex; padding: 16px 14px 0">{strip}</div>
<div style="padding: 26px 24px 0"><h1 style="margin: 0; font-size: 38px; line-height: 1.1; font-weight: 500; letter-spacing: -1.2px">Klaar voor Push</h1>
<p style="margin: 8px 0 0; color: {mu}; font-size: 16px">Je borst en schouders zijn hersteld. Vorige keer deed je 87,5 kg op de Bench Press.</p></div>
<div style="margin-top: 20px">{chart('s4'+sfx, 146, 34, 106, 318, lab)}</div>
<div style="padding: 8px 24px 14px; display: flex; align-items: center; justify-content: space-between; gap: 12px"><span>5 oefeningen<span style="display: block; color: {mu}; font-size: 14px">Ongeveer 55 minuten</span></span>{pill('Start')}</div>
<div style="margin: 0 24px; border-top: 1px solid {ln}">{row('Voeding', 'Nog 760 kcal', big('1.840 kcal'))}{row('Supplementen', 'Nog magnesium', big('2 van 3'))}{row('Stappen', 'Gemiddeld 8.120 deze week', big('7.412'), True)}</div>
{nv('Start')}''', ac)

    strip2 = ''.join(dy(*x) for x in [('ma', 14, 'done', 'Maandag 14, Pull gedaan'), ('di', 15, 'done', 'Dinsdag 15, Benen gedaan'), ('wo', 16, '', 'Woensdag 16, niet getraind'), ('do', 17, 'done', 'Donderdag 17, Push gedaan'), ('vr', 18, '', 'Vandaag, rustdag', True), ('za', 19, 'plan', 'Zaterdag 19, Boven gepland'), ('zo', 20, '', 'Zondag 20')])
    def rec(n, w, v, last=False): return f'<div style="display: flex; align-items: center; gap: 12px; min-height: 46px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="min-width: 84px">{n}</span><span style="flex: 1">{met(w, ok if w == 100 else ac)}</span><span style="min-width: 74px; text-align: right; color: {ok if w == 100 else mu}">{v}</span></div>'
    pg(f'{pre}StartRust.dc.html', f'Start op een rustdag, {label}', root, f'''
<p style="margin: 0; padding: 42px 24px 0; font-size: 20px; line-height: 1.25; font-weight: 500; letter-spacing: -.3px">Goedemorgen, [naam]</p>
<div style="display: flex; padding: 16px 14px 0">{strip2}</div>
<div style="padding: 26px 24px 0"><h1 style="margin: 0; font-size: 38px; line-height: 1.1; font-weight: 500; letter-spacing: -1.2px">Rustdag</h1>
<p style="margin: 8px 0 0; color: {mu}; font-size: 16px">Je trainde al drie keer deze week. Morgen zijn je borst en schouders klaar voor Boven.</p></div>
{h2('Herstel', '24px 24px 4px')}<div style="padding: 0 24px">{rec('Benen', 100, 'Hersteld')}{rec('Rug', 100, 'Hersteld')}{rec('Schouders', 62, 'Morgen')}{rec('Borst', 55, 'Morgen', True)}</div>
<div style="margin: 14px 24px 0; padding: 12px 0; border-top: 1px solid {ln}; display: flex; align-items: center; justify-content: space-between; gap: 12px"><span>Morgen Boven<span style="display: block; color: {mu}; font-size: 14px">6 oefeningen, 60 min</span></span>{quiet('Toch trainen')}</div>
<div style="margin: 0 24px; border-top: 1px solid {ln}">{row('Voeding', 'Nog 1.980 kcal', big('620 kcal'))}{row('Supplementen', 'Nog creatine en magnesium', big('1 van 3'))}{row('Stappen', 'Gemiddeld 8.120 deze week', big('2.306'), True)}</div>
{nv('Start')}''', ac, 908)

    # ---- Workout
    G = 'display: grid; grid-template-columns: 40px 1fr 74px 58px 52px; align-items: center'
    def st(n, prev, kg, rep, k):
        now = k == 'now'; dn = k == 'done'
        f = lambda v: f'<span style="text-align: center; font-size: 18px; font-weight: 600; margin-right: 6px; {"background: "+s2+"; border-radius: 10px; padding: 9px 0" if now else ""}">{v}</span>'
        ck = f'background: {ok}; color: {t["oktx"]}; border: 0' if dn else f'border: 2px solid {edge}'
        return f'<div style="{G}; min-height: 54px; padding: 0 4px 0 0"><span style="text-align: center; font-weight: 600; color: {tx if now else mu}">{n}</span><span style="color: {mu}">{prev}</span>{f(kg)}{f(rep)}<button type="button" aria-label="Set {n} afvinken" style="width: 48px; height: 48px; padding: 0; border: 0; background: transparent; display: flex; align-items: center; justify-content: center"><span style="width: 32px; height: 32px; box-sizing: border-box; border-radius: 10px; display: flex; align-items: center; justify-content: center; {ck}">{icon(CHECK, 20, 2.8) if dn else ""}</span></button></div>'
    grip = lambda n, c=None: f'<button type="button" aria-label="{n} verslepen" style="width: 40px; height: 48px; padding: 0; border: 0; background: transparent; color: {c or mu}; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{icon(GRIP, 22, 3)}</button>'
    def xr(n, sub, extra='', gc=None): return f'<div style="{card} display: flex; align-items: center; min-height: 58px; padding: 0 2px 0 4px; {extra}">{grip(n, gc)}<span style="flex: 1; min-width: 0; font-weight: 500">{n}<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">{sub}</span></span>{ib(n + ", meer", MORE, 2.8, mu)}</div>'
    addb = f'<button type="button" style="min-height: 54px; border: 1.5px dashed {edge}; border-radius: 18px; background: transparent; color: {tx}; font-weight: 600; display: flex; align-items: center; justify-content: center; gap: 8px">{icon(PLUS, 20, 2.2)}Oefening toevoegen</button>'
    whead = f'<header style="padding: 38px 16px 0 24px; display: flex; align-items: center; justify-content: space-between"><div><h1 style="margin: 0; font-size: 30px; line-height: 1.15; font-weight: 500; letter-spacing: -.9px">Push</h1><span style="color: {mu}">18:42, 2 van 15 sets</span></div>{quiet("Afronden")}</header>'
    rest = f'<div style="margin-top: auto; padding: 14px 12px 20px"><div style="background: {s2 if dark else tx}; color: #F1F3F7; border-radius: 26px; padding: 10px 10px 10px 16px; display: flex; align-items: center; gap: 14px"><svg width="40" height="40" viewBox="0 0 40 40" aria-hidden="true"><circle cx="20" cy="20" r="16" fill="none" stroke="#475063" stroke-width="4"></circle><circle cx="20" cy="20" r="16" fill="none" stroke="#8DB0FF" stroke-width="4" stroke-linecap="round" stroke-dasharray="62 101" transform="rotate(-90 20 20)"></circle></svg><div style="flex: 1"><span style="color: #B8C0CD; font-size: 14px">Rust</span><div style="font-size: 22px; line-height: 1.1; font-weight: 500">1:24</div></div><button type="button" style="min-height: 48px; padding: 0 18px; border: 0; border-radius: 24px; background: #3B4456; color: #F1F3F7; font-weight: 600">Overslaan</button></div></div>'
    opencard = f'''<section style="{card} padding: 6px 0 2px"><div style="padding: 0 2px 0 4px; display: flex; align-items: center">{grip('Barbell Bench Press')}<h2 style="margin: 0; flex: 1; font-size: 17px; font-weight: 600; letter-spacing: -.2px">Barbell Bench Press</h2>{ib('Barbell Bench Press, meer', MORE, 2.8)}</div>
<div style="{G}; padding: 0 4px 2px 0; color: {mu}; font-size: 13px"><span style="text-align: center">Set</span><span>Vorige</span><span style="text-align: center">Kg</span><span style="text-align: center">Keer</span><span></span></div>
{st(1, '77,5 × 8', '80', 8, 'done')}{st(2, '82,5 × 6', '85', 6, 'done')}{st(3, '87,5 × 5', '90', 5, 'now')}
<button type="button" style="width: 100%; min-height: 48px; border: 0; background: transparent; color: {ac}; font-weight: 600">Set toevoegen</button></section>'''
    others = [('Shoulder Press', '3 sets, 50 kg'), ('Incline Dumbbell Press', '3 sets, 30 kg'), ('Triceps Pushdown', '3 sets, 35 kg'), ('Side Lateral Raise', '3 sets, 12 kg')]
    pg(f'{pre}Workout.dc.html', f'Workout, {label}', root, f'''{whead}
<div style="padding: 16px 12px 0; display: flex; flex-direction: column; gap: 8px">{opencard}{''.join(xr(*o) for o in others)}{addb}</div>{rest}''', ac, 880)
    lift4 = f'box-shadow: 0 0 0 2px {ac}, 0 14px 34px rgba(0,0,0,{.5 if dark else .18}); background: {s2 if dark else s}; position: relative; margin: -4px -4px -4px 4px; transform: rotate(-.6deg);'
    slot = f'<div style="height: 58px; box-sizing: border-box; border-radius: 18px; border: 1.5px dashed {ac}; background: {t["tint"]}55"></div>'
    pg(f'{pre}Verslepen.dc.html', f'Workout, oefening verslepen, {label}', root, f'''{whead}
<div style="padding: 16px 12px 0; display: flex; flex-direction: column; gap: 8px">{xr('Barbell Bench Press', '2 van 3 sets gedaan')}{slot}<div style="margin-top: -40px; display: flex; flex-direction: column">{xr('Triceps Pushdown', '3 sets, 35 kg', lift4, ac)}</div>{xr('Shoulder Press', '3 sets, 50 kg')}{xr('Incline Dumbbell Press', '3 sets, 30 kg')}{xr('Side Lateral Raise', '3 sets, 12 kg')}{addb}</div>{rest}''', ac)

    # ---- Na de training
    def nr(n, a, b, last=False): return f'<div style="display: flex; align-items: center; gap: 12px; min-height: 62px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="flex: 1; min-width: 0; font-size: 16px; font-weight: 500">{n}<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">Vorige beste <span style="white-space: nowrap">{a}</span></span></span><b style="font-weight: 500; font-size: 20px; color: {ok}; white-space: nowrap">{b}</b></div>'
    fact = lambda a, b: f'<span><b style="display: block; font-size: 21px; font-weight: 500; letter-spacing: -.4px; white-space: nowrap">{a}</b><span style="color: {mu}">{b}</span></span>'
    dots = ''.join(f'<i style="position: absolute; left: calc(16px + (100% - 32px) * {i/4}); top: 21px; width: 6px; height: 6px; margin-left: -3px; border-radius: 3px; background: {bg if i < 2 else mu}"></i>' for i in range(5) if i != 2)
    felt = f'<div style="display: flex; align-items: baseline; justify-content: space-between; flex-wrap: wrap; gap: 0 12px"><h2 style="margin: 0; font-size: 16px; font-weight: 600">Hoe zwaar was het?</h2><b style="font-size: 18px; font-weight: 600">Normaal</b></div><div role="slider" tabindex="0" aria-label="Hoe zwaar was het?" aria-valuemin="1" aria-valuemax="5" aria-valuenow="3" aria-valuetext="Normaal" style="position: relative; height: 48px; margin-top: 6px"><i style="position: absolute; left: 0; right: 0; top: 19px; height: 10px; border-radius: 5px; background: {track}"></i><i style="position: absolute; left: 0; width: 50%; top: 19px; height: 10px; border-radius: 5px; background: {tx}"></i>{dots}<i style="position: absolute; left: calc(50% - 16px); top: 8px; width: 24px; height: 24px; border-radius: 16px; background: {tx}; border: 4px solid {s}"></i></div><div style="display: flex; justify-content: space-between; color: {mu}; font-size: 14px"><span>Heel licht</span><span>Alles gegeven</span></div>'
    # A calm body, front and back: one hue, stronger where more sets went.
    def body(shapes):
        half = ''.join(f'<path d="{d}" fill="{ac if o else track}" {f"fill-opacity={chr(34)}{o}{chr(34)}" if o else ""}></path>' for d, o in shapes)
        return f'<ellipse cx="50" cy="14" rx="9" ry="11" fill="{track}"></ellipse><rect x="45" y="24" width="10" height="7" rx="3" fill="{track}"></rect>{half}<g transform="translate(100 0) scale(-1 1)">{half}</g>'
    SH = 'M40 34 C31 33 25 38 24 47 C24 51 28 52 31 49 L37 40 Z'; UA = 'M24 53 C21 59 20 66 21 72 C24 76 28 74 29 70 L32 55 C30 51 26 50 24 53 Z'; FA = 'M20 77 C17 84 15 92 15 100 C16 104 19 104 20 101 L27 80 C27 76 22 75 20 77 Z'; CA = 'M37 149 C35 160 37 174 40 186 C42 188 45 188 45 185 L47 150 C44 147 40 147 37 149 Z'
    front = body([('M49 37 V57 C44 61 35 60 33 53 C32 46 36 39 42 36 Z', 1), (SH, 1), (UA, 0), (FA, 0), ('M49 61 V97 C43 96 38 91 37 84 L36 63 C40 64 45 63 49 61 Z', 0), ('M36 95 C33 108 33 126 37 142 C40 145 45 145 46 141 L49 103 C44 102 39 99 36 95 Z', 0), (CA, 0)])
    back = body([('M49 32 C46 34 43 35 41 36 L49 55 Z', 0), (SH, 1), ('M38 41 L49 59 V82 C42 80 36 70 35 58 C34 51 35 45 38 41 Z', 0), (UA, .5), (FA, 0), ('M49 86 V97 H39 C38 92 38 85 40 80 C43 84 46 86 49 86 Z', 0), ('M49 100 V116 C44 120 36 118 35 111 C34 106 36 101 39 100 Z', 0), ('M36 121 C34 129 35 138 38 145 C41 147 45 146 46 143 L49 121 C45 123 40 123 36 121 Z', 0), (CA, 0)])
    fig = f'<svg width="176" height="196" viewBox="8 0 180 192" role="img" aria-label="Getraind: borst en schouders het meest, triceps minder" style="flex-shrink: 0">{front}<g transform="translate(96 0)">{back}</g></svg>'
    mg = lambda n, v, o: f'<div style="display: flex; align-items: center; gap: 10px; min-height: 48px"><i style="width: 12px; height: 12px; border-radius: 6px; background: {ac}; opacity: {o}; flex-shrink: 0"></i><span>{n}<span style="display: block; color: {mu}; font-size: 14px">{v}</span></span></div>'
    spark4 = f'<span style="width: 30px; height: 30px; border-radius: 15px; background: {t["tint"]}; color: {t["tinttx"]}; display: flex; align-items: center; justify-content: center">{icon("M4 5h16v11H9l-5 4z", 17, 2)}</span>'
    coachcard = f'<section style="{card} margin: 22px 12px 0; padding: 16px 16px 14px"><div style="display: flex; align-items: center; gap: 10px"><h2 style="margin: 0; font-size: 16px; font-weight: 600; display: flex; align-items: center; gap: 10px">{spark4}Coach</h2></div><p style="margin: 12px 0 14px; font-size: 16px; line-height: 1.5">Sterke sessie. Je drukte 90 kg voor 5 herhalingen, 2,5 kg meer dan je vorige beste. Ga volgende keer voor 90 kg × 6.</p><div style="display: flex; flex-wrap: wrap; gap: 8px">{quiet("Verder vragen")}<button type="button" style="min-height: 48px; padding: 0 14px; border: 0; background: transparent; color: {mu}; font-weight: 600">Opnieuw</button></div></section>'
    # Only there when there is something to say: a milestone, what you ate, what you still take.
    milestone = f'<section style="{card} margin: 10px 12px 0; padding: 14px 16px; display: flex; align-items: flex-start; gap: 12px"><span style="width: 30px; height: 30px; border-radius: 15px; background: {t["tint"]}; color: {t["tinttx"]}; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{icon(M_ICONS["cup"], 18, 2)}</span><span style="flex: 1; min-width: 0; font-size: 16px; font-weight: 600; line-height: 30px">Mijlpaal: 150 workouts<span style="display: block; margin-top: 2px; font-size: 15px; font-weight: 400; line-height: 1.45; color: {mu}">Je begon in januari. Dat zijn er gemiddeld drie per week.</span></span></section>'
    def dose(n, sub, on, last=False):
        box = f'background: {ok}; color: {t["oktx"]}' if on else f'border: 2px solid {edge}'
        return f'<div style="display: flex; align-items: center; gap: 12px; min-height: 60px; padding: 4px 8px 4px 16px; box-sizing: border-box; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="flex: 1; min-width: 0">{n}<span style="display: block; color: {mu}; font-size: 14px">{sub}</span></span><button type="button" role="checkbox" aria-checked="{"true" if on else "false"}" aria-label="{n} afvinken" style="width: 48px; height: 48px; padding: 0; border: 0; background: transparent; display: flex; align-items: center; justify-content: center; flex-shrink: 0"><span style="width: 32px; height: 32px; box-sizing: border-box; border-radius: 10px; display: flex; align-items: center; justify-content: center; {box}">{icon(CHECK, 20, 2.8) if on else ""}</span></button></div>'
    eaten = f'<div style="display: flex; align-items: center; gap: 12px; min-height: 60px; padding: 4px 16px; box-sizing: border-box; border-bottom: 1px solid {ln}"><span style="flex: 1; min-width: 0">Eiwit<span style="display: block; color: {mu}; font-size: 14px">Sinds je training</span></span>{big("32 g")}</div>'
    after = h2('Eten en supplementen', '26px 24px 10px') + f'<section style="{card} margin: 0 12px">{eaten}{dose("Creatine", "5 g", True)}{dose("Magnesium", "2 capsules", False, True)}</section>'
    lab2 = f'<text x="340" y="16" text-anchor="end" fill="{tx}" font-size="15" font-family="Geist"><tspan fill="{mu}">Bench Press</tspan> <tspan font-weight="600" fill="{ok}">105 kg</tspan></text>'
    pg(f'{pre}Klaar.dc.html', f'Na de training, {label}', root, f'''
<header style="padding: 38px 10px 0 24px; display: flex; align-items: center; min-height: 48px"><span style="flex: 1; color: {mu}; font-size: 16px">Push, donderdag 17 december</span>{ib('Delen', 'M12 15V4M8 8l4-4 4 4M5 13v7h14v-7')}</header>
<h1 style="margin: 0; padding: 14px 24px 0; font-size: 40px; line-height: 1.06; font-weight: 500; letter-spacing: -1.5px">Sterker op <span style="white-space: nowrap">2 oefeningen</span></h1>
<div style="padding: 24px 24px 0; display: flex; flex-wrap: wrap; justify-content: space-between; gap: 8px 14px">{fact('54 min', 'Duur')}{fact('6.120 kg', 'Volume')}{fact('15', 'Sets')}</div>
{coachcard}{milestone}
{h2('Nieuwe records', '26px 24px 0')}<div style="padding: 0 24px">{nr('Bench Press', '87,5 kg × 5', '90 kg × 5')}{nr('Triceps Pushdown', '32,5 kg × 12', '35 kg × 12', True)}</div>
{h2('Getrainde spieren', '26px 24px 10px')}<section style="{card} margin: 0 12px; padding: 16px 12px 14px; display: flex; align-items: center; justify-content: center; flex-wrap: wrap; gap: 6px 18px">{fig}<div>{mg('Borst', '6 sets', 1)}{mg('Schouders', '6 sets', 1)}{mg('Triceps', '3 sets', .5)}</div></section>
<section style="{card} margin: 10px 12px 0; padding: 16px 16px 14px">{felt}</section>
{after}
<div style="margin: 20px 24px 0; border-top: 1px solid {ln}">{row('Herstel', 'Borst en schouders zijn zaterdag klaar', chev)}{row('Notitie', 'Hoe voelde het?', chev)}{row('Opslaan als routine', 'Met de oefeningen van vandaag', chev, True)}</div>
<div style="margin-top: auto; padding: 16px 12px 20px; display: flex">{pill('Klaar', False, 'flex: 1')}</div>''', ac, 1728)

    # ---- Voortgang
    def spark(vals):
        q = series(vals, 2, 74, 4, 24)
        return f'<svg width="80" height="28" viewBox="0 0 80 28" aria-hidden="true"><path d="{curve(q)}" fill="none" stroke="{ac}" stroke-width="2" stroke-linecap="round"></path><circle cx="{q[-1][0]:.0f}" cy="{q[-1][1]:.0f}" r="3" fill="{ac}"></circle></svg>'
    def lf(n, vals, v, d, last=False): return f'<div style="display: flex; align-items: center; gap: 12px; min-height: 60px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="flex: 1">{n}</span>{spark(vals)}<span style="min-width: 66px; white-space: nowrap; text-align: right"><b style="font-weight: 500; font-size: 17px">{v} kg</b><span style="display: block; color: {ok if d[0] == "+" else mu}; font-size: 13px">{d}</span></span></div>'
    def mus(n, v): return f'<div style="display: flex; align-items: center; gap: 12px; min-height: 34px"><span style="min-width: 84px">{n}</span><span style="flex: 1">{met(v/20*100)}</span><b style="width: 24px; text-align: right; font-weight: 500">{v}</b></div>'
    weeks = [9.2, 10.4, 8.8, 11.1, 11.6, 6.2, 10.9, 12.0, 12.4, 11.8, 13.1, 7.4]
    bars = ''.join(f'<i style="flex: 1; height: {v/13.1*64:.0f}px; border-radius: 4px; background: {ac if i == 11 else ("#40598F" if dark else "#B9CEFB")}"></i>' for i, v in enumerate(weeks))
    segs = lambda items, on: f'<div style="display: flex; background: {s if dark else s2}; border-radius: 24px; padding: 3px">' + ''.join(f'<button type="button" style="flex: 1; min-height: 44px; padding: 0 2px; white-space: nowrap; border: 0; border-radius: 22px; {f"background: {s2 if dark else s}; color: {tx}; font-weight: 600" if i == on else f"background: transparent; color: {mu}"}">{x}</button>' for i, x in enumerate(items)) + '</div>'
    def pr(a, b, last=False): return f'<div style="display: flex; align-items: center; gap: 12px; min-height: 60px; padding: 4px 14px 4px 16px; box-sizing: border-box; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="flex: 1; min-width: 0">{a}<span style="display: block; color: {mu}; font-size: 14px">{b}</span></span>{chev}</div>'
    pg(f'{pre}Voortgang.dc.html', f'Voortgang, {label}', root, f'''
{head('Voortgang')}
<div style="padding: 12px 24px 0">{segs(['4 weken', '3 maanden', '1 jaar'], 1)}</div>
<section style="padding: 26px 24px 0"><p style="margin: 0; font-size: 26px; line-height: 1.2; font-weight: 500; letter-spacing: -.6px">Je werd sterker op 3 van je 4 hoofdoefeningen</p></section>
{h2('Hoofdoefeningen', '22px 24px 0', 'geschatte 1RM')}
<div style="padding: 0 24px">{lf('Bench Press', VALS[5:], 105, '+11 kg')}{lf('Squat', [123, 126, 125, 129, 132], 132, '+9 kg')}{lf('Deadlift', [146, 145, 150, 153, 158], 158, '+12 kg')}{lf('Shoulder Press', [64, 63, 64, 65, 64], 64, 'gelijk', True)}</div>
<section style="{card} margin: 14px 12px 0; padding: 16px"><div style="display: flex; justify-content: space-between; align-items: flex-start"><div><h2 style="margin: 0; font-size: 18px; font-weight: 600">Training</h2><span style="color: {mu}">Volume per week</span></div><div style="text-align: right"><b style="font-weight: 500; font-size: 18px">43 workouts</b><span style="display: block; color: {mu}">124,9 ton</span></div></div><div role="img" aria-label="Volume per week, twaalf weken" style="display: flex; align-items: flex-end; gap: 6px; height: 64px; margin-top: 16px">{bars}</div></section>
<section style="{card} margin: 10px 12px 0; padding: 16px 16px 12px"><div style="display: flex; justify-content: space-between; align-items: baseline; flex-wrap: wrap; column-gap: 12px; padding-bottom: 6px"><h2 style="margin: 0; font-size: 18px; font-weight: 600">Sets per spiergroep</h2><span style="color: {mu}">per week</span></div>{mus('Rug', 16)}{mus('Borst', 14)}{mus('Benen', 12)}{mus('Schouders', 8)}{mus('Buik', 4)}</section>
{h2('Meer')}<section style="{card} margin: 0 12px 18px">{pr('Geschiedenis', '148 workouts')}{pr('Herstel', 'Benen nog niet hersteld')}{pr('Weekoverzicht', '2 workouts deze week')}{pr('Maandoverzicht', 'Je maand naast de maand ervoor', True)}</section>
{nv('Voortgang')}''', ac, 1350)
    subs = [(f'<div style="padding: 44px 24px 0"><h1 style="margin: 0; font-size: 16px; font-weight: 500; color: {mu}">Voortgang, Bench Press</h1>', head('Bench Press', '', True) + '<div style="padding: 8px 24px 0">'),
           ('Squat', 'Beste set'), ('+14 kg sinds juli', '10 december'), ('132 kg', '87,5 × 5'), ('Deadlift', 'Volume'), ('+21 kg sinds juli', 'Deze maand'), ('158 kg', '6.240 kg'), ('Shoulder Press', 'Keer gedaan'), ('+6 kg sinds juli', 'Sinds juli'), ('64 kg', '24')]
    reuse(f'Mix{sfx}Voortgang.dc.html', f'{pre}Oefening.dc.html', f'Voortgang van één oefening, {label}', root, ac, subs, nv('Voortgang'))
    runbar = f'<div style="margin-top: auto; padding: 10px 12px 10px"><button type="button" aria-label="Terug naar Push" style="width: 100%; min-height: 60px; padding: 8px 14px 8px 20px; border: 0; border-radius: 26px; background: {s2 if dark else tx}; color: #F1F3F7; text-align: left; display: flex; align-items: center; gap: 14px"><i style="width: 10px; height: 10px; border-radius: 5px; background: #8DB0FF; box-shadow: 0 0 0 5px rgba(141,176,255,.22); flex-shrink: 0"></i><span style="flex: 1; min-width: 0; font-size: 16px; font-weight: 600">Push<span style="display: block; color: #B8C0CD; font-size: 14px; font-weight: 400">2 van 15 sets</span></span><span style="font-size: 20px; font-weight: 500">18:42</span><span style="display: flex; color: #B8C0CD">{icon('M7 14l5-5 5 5', 22)}</span></button></div>'
    reuse(f'Mix{sfx}Voortgang.dc.html', f'{pre}Lopend.dc.html', f'Balk van een lopende training, {label}', root, ac, subs, runbar + nv('Voortgang').replace('margin-top: auto; ', '').replace(f'border-top: 1px solid {ln}', 'border-top: 0'), 830)

    # ---- Trainen
    tabs = lambda on: f'<div role="tablist" style="display: flex; gap: 24px; padding: 2px 24px 0; border-bottom: 1px solid {ln}">' + ''.join(f'<button type="button" role="tab" aria-selected="{"true" if x == on else "false"}" style="min-height: 48px; padding: 0; border: 0; border-bottom: 2.5px solid {tx if x == on else "transparent"}; background: transparent; color: {tx if x == on else mu}; font-size: 16px; font-weight: {600 if x == on else 500}">{x}</button>' for x in ('Workouts', "Schema's")) + '</div>'
    def rt(c, n, sub, last=False): return f'<div style="display: flex; align-items: center; gap: 14px; box-sizing: border-box; min-height: 62px; padding: 6px 14px 6px 16px; {"" if last else f"border-bottom: 1px solid {ln}"}"><i style="width: 10px; height: 10px; border-radius: 5px; background: {c}; flex-shrink: 0"></i><span style="flex: 1; min-width: 0"><span style="font-size: 16px; font-weight: 500">{n}</span><span style="display: block; color: {mu}; font-size: 14px">{sub}</span></span>{chev}</div>'
    def lk(d, a, last=False): return f'<div style="display: flex; align-items: center; gap: 14px; min-height: 52px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="color: {mu}; display: flex">{icon(d, 22)}</span><span style="flex: 1; font-size: 16px">{a}</span>{chev}</div>'
    pg(f'{pre}Trainen.dc.html', f'Trainen, {label}', root, f'''
{head('Trainen', ib('Routine zoeken', FIND) + ib('Routine maken', PLUS) + ib('Meer', MORE, 2.8))}{tabs('Workouts')}
<section style="padding: 20px 24px 14px; display: flex; align-items: center; justify-content: space-between; gap: 12px"><div><span style="color: {mu}">Vandaag gepland</span><h2 style="margin: 0; font-size: 32px; line-height: 1.15; font-weight: 500; letter-spacing: -1px">Push</h2><span style="color: {mu}">5 oefeningen, 55 min</span></div>{pill('Start')}</section>
<div style="margin: 0 24px; border-top: 1px solid {ln}">{lk(PLUS, 'Lege training starten')}{lk(ICON['Trainen'], 'Alle oefeningen', True)}</div>
{h2('Vierdaags schema', '18px 24px 8px')}
<section style="{card} margin: 0 12px">{rt('#4C84F5', 'Push', 'Vandaag, 5 oefeningen')}{rt('#00A9A5', 'Pull', 'Maandag, 6 oefeningen')}{rt('#7C5CFF', 'Benen', 'Dinsdag, 5 oefeningen')}{rt('#E0629B', 'Boven', 'Vorige zaterdag, 6 oefeningen', True)}</section>
<div style="margin: 0; padding: 6px 24px 0">{row('Buik kort', 'Losse routine, 3 oefeningen', chev, True)}</div>
{nv('Trainen')}''', ac)
    reuse(f'Mix{sfx}Voeding.dc.html', f'{pre}Voeding.dc.html', f'Voeding, {label}', root, ac, bar=nv('Start'))
    reuse(f'Mix{sfx}Profiel.dc.html', f'{pre}Profiel.dc.html', f'Profiel, {label}', root, ac, bar=nv('Profiel'))

    # ---- Coach
    me = lambda x: f'<div style="align-self: flex-end; max-width: 268px; background: {s2}; border-radius: 20px 20px 6px 20px; padding: 11px 16px; font-size: 16px">{x}</div>'
    pg(f'{pre}Coach.dc.html', f'Coach, {label}', root, f'''
<header style="padding: 38px 6px 6px 8px; display: flex; align-items: center; border-bottom: 1px solid {ln}">{ib('Gesprekken', LIST)}<h1 style="margin: 0; flex: 1; font-size: 18px; font-weight: 600; padding-left: 4px">Stijve schouder</h1>{ib('Nieuw gesprek', PEN2)}{ib('Meer', MORE, 2.8)}</header>
<div style="padding: 22px 20px 0; display: flex; flex-direction: column; gap: 20px; font-size: 16px; line-height: 1.5">{me('Mijn schouder voelt wat stijf. Kan ik vandaag wel Push doen?')}
<div><p style="margin: 0 0 10px">Ja, als het alleen stijf is en geen pijn doet. Je schouders kregen zaterdag nog 6 sets, dus ik zou ze vandaag ontlasten.</p><p style="margin: 0">Vervang de Shoulder Press door een oefening met minder druk boven je hoofd. De Bench Press kan gewoon blijven.</p></div>
<section style="{card} padding: 16px; line-height: 1.38; font-size: 15px"><span style="color: {mu}">Voorstel voor Push</span><div style="display: flex; align-items: center; gap: 12px; margin: 10px 0 16px"><span style="flex: 1"><span style="display: block; color: {mu}; text-decoration: line-through">Shoulder Press</span><b style="font-size: 17px; font-weight: 600">Face Pull</b></span><span style="text-align: right">3 × 15<span style="display: block; color: {mu}; font-size: 14px">20 kg</span></span></div><div style="display: flex; gap: 8px">{pill('Toepassen', False, 'flex: 1; min-height: 48px')}{quiet('Niet nu', 'flex: 1')}</div></section>
{me('En hoe warm ik best op?')}
<p style="margin: 0; color: {mu}">De coach schrijft…</p></div>
<div style="margin-top: auto; padding: 10px 12px 12px"><div style="background: {s}; {t['sh']} border-radius: 28px; padding: 4px 4px 4px 6px; display: flex; align-items: center">{ib('Foto toevoegen', PLUS, 2, mu, 44)}<label style="flex: 1; min-width: 0"><span style="position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%)">Vraag je coach</span><input type="text" placeholder="Vraag je coach" style="width: 100%; box-sizing: border-box; border: 0; outline-offset: 4px; background: transparent; color: {tx}; font: inherit; font-size: 16px"></label><button type="button" aria-label="Versturen" style="width: 48px; height: 48px; border: 0; border-radius: 24px; background: {tx}; color: {bg}; display: flex; align-items: center; justify-content: center">{icon(UP, 22, 2.4)}</button></div></div>{nv('Chat')}''', ac, 870)

    # ---- Schema's
    wks = ''.join(f'<div style="flex: 1; text-align: center"><i style="display: block; height: 6px; border-radius: 3px; background: {ac if i < 4 else (f"linear-gradient(90deg, {ac} 50%, {track} 50%)" if i == 4 else track)}"></i><span style="display: block; margin-top: 7px; font-size: 13px; {"color: "+tx+"; font-weight: 600" if i == 4 else "color: "+mu}">{i+1}</span></div>' for i in range(8))
    def ses(d, n, sub, r, last=False): return f'<div style="display: flex; align-items: center; gap: 14px; min-height: 66px; padding: 0 12px 0 16px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="width: 24px; color: {mu}">{d}</span><span style="flex: 1; min-width: 0"><span style="font-size: 16px; font-weight: 500">{n}</span><span style="display: block; color: {mu}; font-size: 14px">{sub}</span></span>{r}</div>'
    dn = f'<span style="color: {ok}; display: flex; align-items: center; gap: 6px; font-weight: 500">{icon(CHECK, 20, 2.6)}Gedaan</span>'
    pg(f'{pre}Schemas.dc.html', f"Schema's, {label}", root, f'''
{head('Trainen', ib('Gesprek met de coach', 'M4 5h16v11H9l-5 4z') + ib('Meer', MORE, 2.8))}{tabs("Schema's")}
<section style="padding: 22px 24px 0"><h2 style="margin: 0; font-size: 28px; line-height: 1.15; font-weight: 500; letter-spacing: -.8px">Sterker in 8 weken</h2><p style="margin: 6px 0 18px; color: {mu}; font-size: 16px">Week 5 van 8. Nog 2 sessies deze week.</p><div role="img" aria-label="Week 5 van 8" style="display: flex; gap: 6px">{wks}</div></section>
{h2('Deze week', '24px 24px 10px')}
<section style="{card} margin: 0 12px">{ses('ma', 'Pull', '6 oefeningen', dn)}{ses('di', 'Benen', '5 oefeningen', dn)}{ses('do', 'Push', '5 oefeningen, 55 min', pill('Start', True, 'min-height: 48px; padding: 0 18px'))}{ses('za', 'Boven', '6 oefeningen', chev, True)}</section>
{h2('Over dit schema', '24px 24px 0')}
<div style="padding: 0 24px">{row('Doel', 'Sterker op bench en squat', chev)}{row('Trainingsdagen', 'ma, di, do en za', chev)}{row('Cijfers', 'FitLog stelt ze elke week bij', chev, True)}</div>
{nv('Trainen')}''', ac, 920)

    # ---- Instellingen met schakelaars
    def sw(on, name): return f'<button type="button" role="switch" aria-checked="{"true" if on else "false"}" aria-label="{name}" style="width: 60px; height: 48px; padding: 0; border: 0; background: transparent; display: flex; align-items: center; justify-content: flex-end; flex-shrink: 0"><span style="width: 52px; height: 30px; box-sizing: border-box; border-radius: 15px; padding: 5px; display: flex; justify-content: {"flex-end" if on else "flex-start"}; background: {tx if on else track}"><i style="width: 20px; height: 20px; border-radius: 10px; background: {bg if on else mu}"></i></span></button>'
    def se(a, b, r, last=False): return f'<div style="display: flex; align-items: center; gap: 10px; box-sizing: border-box; min-height: 60px; padding: 9px 14px 9px 16px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="flex: 1; min-width: 0">{a}{f"<span style=&quot;&quot;></span>" if False else ""}<span style="display: block; color: {mu}; font-size: 14px">{b}</span></span>{r}</div>'
    def dd(v, on=False): return f'<button type="button" aria-haspopup="listbox" aria-expanded="{"true" if on else "false"}" style="min-height: 44px; padding: 0 10px 0 16px; border: 0; border-radius: 22px; background: {s2}; color: {tx}; font-weight: 500; display: flex; align-items: center; gap: 4px; flex-shrink: 0; {f"box-shadow: inset 0 0 0 2px {ac}" if on else ""}">{v}<span style="display: flex; color: {mu}">{icon(DOWN, 20)}</span></button>'
    def setbody(op=False): return f'''{head('Training', '', True)}
{h2('Rusttimer', '16px 24px 8px')}<section style="{card} margin: 0 12px">{se('Standaard rusttijd', 'Tussen twee sets', dd('90 sec', op), True)}</section>
{h2('Tijdens een training', '22px 24px 8px')}<section style="{card} margin: 0 12px">{se('Warming-up sets', 'Bij een nieuwe oefening', dd('2 sets'))}{se('RPE bijhouden', 'Een extra kolom: hoe zwaar een set aanvoelde, van 1 tot 10', sw(False, 'RPE bijhouden'))}{se('Hint per oefening', 'Wat je vandaag probeert, op basis van je vorige keer', sw(True, 'Hint per oefening'))}{se('Deload', 'Hoeveel lichter, hoe lang en wanneer', chev, True)}</section>
{h2('PR-pogingen', '22px 24px 8px')}<section style="{card} margin: 0 12px">{se('Extra pogingen bij succes', 'Aanbod na een geslaagde poging', sw(True, 'Extra pogingen bij succes'), True)}</section>
{h2('Stang en schijven', '22px 24px 8px')}<section style="{card} margin: 0 12px">{se('Gewicht van de stang', 'Voor de schijvenberekening', dd('20 kg'), True)}</section>'''
    pg(f'{pre}Instellingen.dc.html', f'Instellingen, {label}', root, setbody(), ac)

    # ---- Schuifbalken
    def sl(n, v, pct, ticks): return f'<div style="padding: 12px 16px 8px"><div style="display: flex; justify-content: space-between"><span>{n}</span><b style="font-weight: 600; {f"color: {mu}" if v == "gelijk" else ""}">{v}</b></div><div role="slider" tabindex="0" aria-label="{n}" aria-valuetext="{v}" aria-valuenow="{pct}" aria-valuemin="0" aria-valuemax="100" style="position: relative; height: 48px"><i style="position: absolute; left: 0; right: 0; top: 19px; height: 10px; border-radius: 5px; background: {track}"></i><i style="position: absolute; left: 0; width: {pct}%; top: 19px; height: 10px; border-radius: 5px; background: {tx}"></i><i style="position: absolute; left: calc({pct}% - 16px); top: 8px; width: 24px; height: 24px; border-radius: 16px; background: {tx}; border: 4px solid {s}"></i></div></div>'
    pg(f'{pre}Deload.dc.html', f'Deload, schuifbalken en schakelaars, {label}', root, f'''{head('Deload', '', True)}
<p style="margin: 0; padding: 8px 24px 0; color: {mu}">Een lichtere week om te herstellen.</p>
{h2('Hoe licht', '18px 24px 8px')}<section style="{card} margin: 0 12px; padding: 4px 0">{sl('Minder werksets', '−40%', 57, 0)}{sl('Lichter gewicht', '−10%', 25, 0)}{sl('Minder herhalingen', 'gelijk', 4, 0)}</section>
<section style="{card} margin: 10px 12px 0">{se('Dropsets weglaten', 'Je gaat niet tot het uiterste', sw(True, 'Dropsets weglaten'))}{se('Recordpogingen toestaan', 'Tijdens een deload', sw(False, 'Recordpogingen toestaan'), True)}</section>
{h2('Standaard starten', '22px 24px 8px')}<div style="padding: 0 12px">{segs(['Vandaag', 'Maandag'], 1)}</div>
<section style="{card} margin: 14px 12px 0">{se('Deload voorstellen', 'Een kaart op Start als het tijd is', sw(True, 'Deload voorstellen'), True)}</section>''', ac)

    # ---- Coach: zijbalk, instellingen, aanzetten
    scrim0 = f'<div aria-hidden="true" style="position: absolute; inset: 0; background: rgba(6,9,15,{.6 if dark else .34})"></div>'
    ci = [b for f, _, b in sheets if f == f'{pre}Coach.dc.html'][0]; ci = ci[ci.index('>')+1:-len('</div>')]
    hd = lambda x: f'<h2 style="margin: 0; padding: 14px 10px 4px; font-size: 14px; font-weight: 500; color: {mu}">{x}</h2>'
    FOLD = 'M3 7h6l2 2h10v10H3z'; PIN = 'M9 4h6l-1 6 3 3H7l3-3zM12 13v7'; BUB = 'M4 5h16v11H9l-5 4z'; GEAR = 'M4 7h9M17 7h3M4 17h3M11 17h9M15 5v4M9 15v4'
    def th(d, x, on=False, end='', ind=0): return f'<div style="display: flex; align-items: center; min-height: 48px; border-radius: 14px; padding-left: {10+ind}px; {f"background: {s2}" if on else ""}"><span style="display: flex; color: {tx if on else mu}">{icon(d, 19, 1.9)}</span><span style="flex: 1; min-width: 0; padding-left: 12px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; {"font-weight: 600" if on else ""}">{x}</span>{end or ib(x + ", meer", MORE, 2.6, mu, 44)}</div>'
    cnt = lambda n: f'<span style="padding: 0 16px; color: {mu}">{n}</span>'
    pg(f'{pre}CoachBalk.dc.html', f'Coach, zijbalk, {label}', root, ci + scrim0 + f'''<nav aria-label="Gesprekken" style="position: absolute; left: 0; top: 0; bottom: 0; width: 306px; box-sizing: border-box; background: {s if dark else "#fff"}; border-radius: 0 26px 26px 0; box-shadow: 0 0 50px rgba(0,0,0,{.5 if dark else .2}); padding: 40px 12px 14px; display: flex; flex-direction: column">
{segs(['Chats', "Schema's"], 0).replace(f'background: {s if dark else s2}; border-radius: 24px; padding: 3px', f'background: {bg if dark else s2}; border-radius: 24px; padding: 3px')}
<label style="margin-top: 10px; display: flex; align-items: center; gap: 10px; min-height: 48px; padding: 0 14px; border-radius: 24px; background: {bg if dark else s2}; color: {mu}">{icon(FIND, 19)}<input type="search" aria-label="Zoek in gesprekken" placeholder="Zoek in gesprekken" style="flex: 1; min-width: 0; border: 0; background: transparent; color: {tx}; font: inherit"></label>
<button type="button" style="margin-top: 4px; min-height: 48px; padding: 0 10px; border: 0; background: transparent; color: {tx}; font-size: 15px; font-weight: 600; display: flex; align-items: center; gap: 12px">{icon(PLUS, 20, 2.2)}Nieuw gesprek</button>
{hd('Vastgepind')}{th(PIN, 'Bench Press vooruit')}{th(FOLD, 'Techniek', False, cnt(3))}
{hd('Vandaag')}{th(BUB, 'Stijve schouder', True)}
{hd('Afgelopen week')}{th(ICON['Trainen'], 'Benen, dinsdag')}{th(BUB, 'Genoeg eiwit op rustdagen')}
<div style="margin-top: auto; border-top: 1px solid {ln}; padding-top: 6px">{th(M_ICONS['note'], 'Wat de coach onthoudt', False, cnt(4))}{th(GEAR, 'Instellingen', False, f'<span style="padding-right: 12px; display: flex; color: {mu}">{icon(CHEV, 20)}</span>')}</div></nav>''', ac, 870)
    pg(f'{pre}CoachInst.dc.html', f'Coach, instellingen, {label}', root, f'''{head('AI-coach', '', True)}
<section style="{card} margin: 16px 12px 0; padding: 16px"><div style="display: flex; align-items: center; gap: 12px"><i style="width: 10px; height: 10px; border-radius: 5px; background: {ok}"></i><span style="flex: 1; font-size: 18px; font-weight: 600">De coach staat aan</span></div><p style="margin: 6px 0 14px; color: {mu}">Je sleutel is versleuteld bewaard, achter je pincode.</p><div style="display: flex; flex-wrap: wrap; gap: 8px">{quiet('Sleutel testen')}{quiet('Vervangen')}</div></section>
{h2('Verbruik vandaag', '24px 24px 8px')}<section style="{card} margin: 0 12px"><div style="padding: 14px 16px; border-bottom: 1px solid {ln}"><div style="display: flex; justify-content: space-between; padding-bottom: 10px"><span>Vragen</span><b style="font-weight: 600">18 van 200</b></div>{met(9)}</div>{se('Daglimiet', 'Je eigen plafond', dd('200'), True)}</section>
{h2('Wat de coach over je weet', '24px 24px 8px')}<section style="{card} margin: 0 12px">{se('Geheugen', 'Aan, 4 dingen onthouden', chev)}{se('Je profiel delen', 'Gaat mee met elke vraag', sw(True, 'Je profiel delen'))}{se('Gezondheidsgegevens delen', 'Uit. Slaap, HRV en stappen ziet de coach niet', sw(False, 'Gezondheidsgegevens delen'), True)}</section>
{h2('Werking', '24px 24px 8px')}<section style="{card} margin: 0 12px">{se('Geplande prompts', 'Aan: na elke training', chev)}{se('Model', 'Aanbevolen', chev)}{se('Afbeeldingen', 'Oefeningen laten tekenen', chev, True)}</section>
{h2('Privacy', '24px 24px 8px')}<section style="{card} margin: 0 12px">{se('Wat gaat er naar Google?', 'Je vraag en wat de coach opzoekt', chev)}{se('Gesprekken', '12, bewaard op dit toestel', chev, True)}</section>
<div style="padding: 14px 12px 24px; display: flex; flex-direction: column"><button type="button" style="min-height: 48px; border: 0; background: transparent; color: {red}; font-weight: 600">Alle gesprekken wissen</button><button type="button" style="min-height: 48px; border: 0; background: transparent; color: {red}; font-weight: 600">Sleutel verwijderen</button></div>''', ac, 1260)
    stp = lambda n: f'<div style="padding: 10px 24px 0"><div role="img" aria-label="Stap {n} van 3" style="display: flex; gap: 6px">' + ''.join(f'<i style="flex: 1; height: 5px; border-radius: 3px; background: {tx if i < n else track}"></i>' for i in range(3)) + f'</div><span style="display: block; margin-top: 10px; color: {mu}">Stap {n} van 3</span></div>'
    big1 = lambda x, p: f'<h2 style="margin: 0; padding: 20px 24px 0; font-size: 34px; line-height: 1.1; font-weight: 500; letter-spacing: -1.1px">{x}</h2><p style="margin: 12px 24px 0; font-size: 16px; line-height: 1.5; color: {mu}">{p}</p>'
    foot = lambda a, b='': f'<div style="margin-top: auto; padding: 16px 12px 20px; display: flex; flex-direction: column; gap: 4px">{pill(a, False)}' + (f'<button type="button" style="min-height: 48px; border: 0; background: transparent; color: {tx}; font-size: 16px; font-weight: 600">{b}</button>' if b else '') + '</div>'
    on = lambda n: head('Coach aanzetten', '', True).replace('font-size: 24px', 'font-size: 18px').replace('letter-spacing: -.8px', 'letter-spacing: -.2px') + stp(n)
    pt = lambda d, x, y, last=False: f'<div style="display: flex; gap: 14px; padding: 14px 16px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="display: flex; color: {mu}; padding-top: 1px">{icon(d, 21, 1.9)}</span><span style="flex: 1"><b style="font-weight: 600">{x}</b><span style="display: block; color: {mu}">{y}</span></span></div>'
    pg(f'{pre}CoachAan1.dc.html', f'Coach aanzetten, stap 1, {label}', root, on(1) + big1('Je eigen, gratis coach', 'De coach praat met Gemini van Google, met een gratis sleutel van jezelf. Die maak je in een paar tikken.') + f'''<section style="{card} margin: 22px 12px 0">{pt('M5 12l4 4 10-10', 'Geen abonnement', 'FitLog heeft geen account en geen server.')}{pt('M4 12h15M13 6l6 6-6 6', 'Wat naar Google gaat', 'Je vraag, en wat de coach in je logboek opzoekt om te antwoorden.')}{pt('M12 3l8 4v5c0 5-3 8-8 9-5-1-8-4-8-9V7zM12 9v4M12 16v.01', 'Goed om te weten', 'Met een gratis sleutel mag Google dit gebruiken om zijn producten te verbeteren. Mensen kunnen het daarvoor lezen.', True)}</section><button type="button" style="align-self: flex-start; margin: 6px 12px 0; min-height: 48px; padding: 0 12px; border: 0; background: transparent; color: {ac}; font-weight: 600">Voorwaarden van Google</button>''' + foot('Volgende'), ac)
    nm = lambda n, x, last=False: f'<li style="display: flex; align-items: center; gap: 14px; min-height: 68px; padding: 8px 16px; box-sizing: border-box; {"" if last else f"border-bottom: 1px solid {ln}"}"><span aria-hidden="true" style="width: 34px; height: 34px; border-radius: 17px; background: {s2}; font-weight: 600; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{n}</span><span style="font-size: 16px">{x}</span></li>'
    pg(f'{pre}CoachAan2.dc.html', f'Coach aanzetten, stap 2, {label}', root, on(2) + big1('Haal je sleutel', 'De knop opent Google AI Studio. Daar doe je dit:') + f'<ol style="{card} list-style: none; margin: 22px 12px 0; padding: 0">{nm(1, "Log in met je Google-account.")}{nm(2, "Meestal staat er al een sleutel klaar. Zo niet, maak er een aan.")}{nm(3, "Kopieer de sleutel en kom terug naar FitLog.", True)}</ol>' + foot('Haal mijn gratis sleutel', 'Ik heb al een sleutel'), ac)
    pg(f'{pre}CoachAan3.dc.html', f'Coach aanzetten, stap 3, {label}', root, on(3) + big1('Plak je sleutel', 'FitLog test hem meteen en bewaart hem pas als hij werkt, versleuteld achter je pincode.') + f'''<div style="padding: 24px 12px 0"><label style="{card} display: flex; align-items: center; padding: 8px 4px 8px 16px"><span style="flex: 1; min-width: 0"><span style="display: block; color: {mu}; font-size: 14px">API-sleutel</span><input type="password" value="voorbeeldsleutel" style="width: 100%; box-sizing: border-box; padding: 4px 0; border: 0; background: transparent; color: {tx}; font: inherit; font-size: 18px"></span>{ib('Tonen', 'M2 12c3-5 6-7 10-7s7 2 10 7c-3 5-6 7-10 7s-7-2-10-7zM12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6z', 1.9, mu)}</label><div style="display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 14px 0 0 12px"><span style="color: {mu}">Er staat iets op je klembord</span>{quiet('Plakken')}</div></div>''' + foot('Testen en bewaren'), ac)
    pg(f'{pre}CoachAan4.dc.html', f'Coach staat aan, {label}', root, f'''<div style="margin: auto 0; padding: 40px 0 0"><span style="margin: 0 24px; width: 64px; height: 64px; border-radius: 32px; background: {ok}; color: {t["oktx"]}; display: flex; align-items: center; justify-content: center">{icon(CHECK, 34, 2.8)}</span>{big1('Je coach staat aan', 'Vraag hem alles over trainen, herstel en deze app. Onder elk antwoord staat wat hij in je logboek bekeek.')}</div>''' + foot('Stel je eerste vraag', 'Klaar').replace('margin-top: auto; ', ''), ac)

    # ---- Menu's
    scrim = f'<div aria-hidden="true" style="position: absolute; inset: 0; background: rgba(6,9,15,{.55 if dark else .28})"></div>'
    msh = f'background: {"#232B39" if dark else "#fff"}; border-radius: 20px; box-shadow: 0 18px 50px rgba(0,0,0,{.5 if dark else .22}); position: absolute; padding: 6px 0;'
    mi = lambda d, x, c=None, sep=False: f'<button type="button" role="menuitem" style="width: 100%; min-height: 48px; padding: 0 18px; border: 0; {f"border-top: 1px solid {"#384255" if dark else ln}; " if sep else ""}background: transparent; color: {c or tx}; text-align: left; font-size: 16px; display: flex; align-items: center; gap: 14px"><span style="display: flex; color: {c or mu}">{icon(M_ICONS.get(d, d), 21, 1.9)}</span>{x}</button>'
    under = f'''{whead}
<div style="padding: 16px 12px 0; display: flex; flex-direction: column; gap: 8px">{opencard}{''.join(xr(*o) for o in others[:3])}</div>{scrim}'''
    menu = lambda body: f'<div role="menu" aria-label="Barbell Bench Press" style="{msh} right: 14px; top: 164px; width: 284px">{body}</div>'
    more = mi(MORE, 'Meer opties').replace('</button>', f'<span style="margin-left: auto; display: flex; color: {mu}">{icon(CHEV, 20)}</span></button>')
    backrow = mi(BACK, 'Meer opties').replace('font-size: 16px', 'font-size: 16px; font-weight: 600')
    pg(f'{pre}MenuOefening.dc.html', f'Menu van een oefening, {label}', root, under + menu(mi('swap', 'Oefening vervangen') + mi('note', 'Notitie') + mi('timer', 'Rusttimer instellen') + mi('skip', 'Oefening overslaan') + more + mi('bin', 'Verwijderen', red, True)), ac)
    pg(f'{pre}MenuMeer.dc.html', f'Meer opties van een oefening, {label}', root, under + menu(backrow + mi('stairs', 'Warming-up berekenen', None, True) + mi('copy', 'Sets overnemen') + mi('link', 'Superset maken') + mi('hand', 'Eén arm per keer') + mi('cup', 'Omzetten naar PR-poging')), ac)
    opt = lambda x, on=False: f'<button type="button" role="option" aria-selected="{"true" if on else "false"}" style="width: 100%; min-height: 48px; padding: 0 14px 0 18px; border: 0; background: transparent; color: {tx}; font-size: 16px; font-weight: {600 if on else 400}; display: flex; align-items: center; justify-content: space-between"><span>{x}</span>{f"<span style=\'display: flex; color: {ac}\'>{icon(CHECK, 21, 2.6)}</span>" if on else ""}</button>'
    pg(f'{pre}Keuzelijst.dc.html', f'Keuzelijst, {label}', root, f'''{setbody(True)}
<div role="listbox" aria-label="Standaard rusttijd" style="{msh} right: 26px; top: 186px; width: 190px">{opt('Geen rust')}{opt('30 sec')}{opt('60 sec')}{opt('90 sec', True)}{opt('120 sec')}{opt('180 sec')}{opt('240 sec')}</div>''', ac)
    trow = lambda: ''.join(rt(*r) for r in [('#4C84F5', 'Push', 'Vorige donderdag, 5 oefeningen'), ('#00A9A5', 'Pull', 'Maandag, 6 oefeningen'), ('#7C5CFF', 'Benen', 'Dinsdag, 5 oefeningen')]) + rt('#E0629B', 'Boven', 'Vorige zaterdag, 6 oefeningen', True)
    trainen = [b for f, _, b in sheets if f == f'{pre}Trainen.dc.html'][0]
    inner = trainen[trainen.index('>')+1:-len('</div>')]
    pg(f'{pre}MenuTrainen.dc.html', f'Menu op Trainen, {label}', root, inner + scrim + f'<div role="menu" aria-label="Meer" style="{msh} right: 12px; top: 84px; width: 228px">{mi("M3 7h6l2 2h10v10H3zM12 12v5M9.5 14.500h5", "Nieuwe map")}{mi(SCAN, "Routine scannen")}{mi("M4 8h14v9H4zM21 11v3M7 11v3M10 11v3", "Deload")}</div>', ac)
    HELP[sfx] = dict(locals())

build4(DARK, 'Donker', 'donker')
build4(LIGHT, 'Licht', 'licht')

ORDER = [['Start', 'StartRust', 'Workout', 'Verslepen', 'Lopend', 'Klaar', 'Voortgang', 'Oefening', 'Trainen', 'Voeding', 'Profiel'], ['Coach', 'CoachBalk', 'CoachInst', 'CoachAan1', 'CoachAan2', 'CoachAan3', 'CoachAan4'], ['Schemas', 'Instellingen', 'Deload', 'MenuOefening', 'MenuMeer', 'MenuTrainen', 'Keuzelijst']]
NAMES = dict(Lopend='Balk van een lopende training', CoachBalk='Coach, zijbalk', CoachInst='Coach, instellingen', CoachAan1='Coach aanzetten, stap 1', CoachAan2='Stap 2', CoachAan3='Stap 3', CoachAan4='De coach staat aan', StartRust='Start op een rustdag', Klaar='Na de training', MenuMeer='Meer opties', Verslepen='Workout, oefening verslepen', Oefening='Voortgang, één oefening', Schemas="Schema's", Instellingen='Instelling met schakelaars', Deload='Schuifbalken', MenuOefening='Menu bij een oefening', MenuTrainen='Menu op Trainen', Coach='Coach')
c = json.load(open(os.path.join(P, 'canvas.json'), encoding='utf-8'))
c['pages'].insert(0, {'id': 'ronde4', 'name': 'Ronde 4, aangepast'})
c['launch'] = {'view': 'canvas', 'page': 'ronde4'}
y = 0
for sfx, nm in (('Donker', 'donker'), ('Licht', 'licht')):
    for r, ks in enumerate(ORDER):
        for i, k in enumerate(ks):
            f = f'Rond{sfx}{k}.dc.html'
            c['boards'][f] = {'x': i*440, 'y': y, 'w': W, 'h': TALL[f], 'title': NAMES.get(k, k), 'page': 'ronde4'}
            c['order'].append(f)
        c['notes'][f'r4{sfx}{r}'] = {'x': 0, 'y': y-250, 'text': ['Hoofdschermen, ', 'Coach, ', 'Extra schermen, '][r] + nm, 'kind': 'title1', 'maxW': len(ks)*440-80, 'page': 'ronde4'}
        y += max(TALL[f'Rond{sfx}{k}.dc.html'] for k in ks) + 440
json.dump(c, open(os.path.join(P, 'canvas.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
by = {f: b for f, _, b in sheets}
def out(n, b): open(os.path.join(OUT, f'sheet{n}.html'), 'w', encoding='utf-8').write(HEAD + ''.join(b))
g = lambda x, ks: [by[f'Rond{x}{k}.dc.html'] for k in ks]
grow4 = lambda b: re.sub(r'(<div style="width: 360px; )height: \d+px', r'\1height: 1500px', re.sub(r'font-size: ([\d.]+)px', lambda m: f'font-size: {float(m[1])*1.3:.1f}px', b), count=1)
AAN = ['CoachAan1', 'CoachAan2', 'CoachAan3', 'CoachAan4']
grow5 = lambda b: re.sub(r'height: 1500px', 'height: 1900px', grow4(b), count=1).replace('font-size: 16.9px; font-weight', 'font-size: 14px; font-weight')
A = ['Start', 'StartRust', 'Lopend', 'Klaar', 'Coach', 'CoachBalk']
out(1, g('Donker', A)); out(2, g('Licht', A)); out(3, g('Donker', ['Voeding', 'Profiel', 'Trainen', 'Schemas', 'Voortgang', 'Oefening'])); out(4, [grow5(b) for b in g('Donker', A)])
