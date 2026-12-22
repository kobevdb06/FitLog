"""Round two: three calm, professional directions."""
import io, sys, os, json
OUT = sys.argv[1]
exec(open(os.path.join(OUT, 'gen.py'), encoding='utf-8').read())
sheets.clear()

def curve(pts, t=.35):
    s = f'M{pts[0][0]:.1f} {pts[0][1]:.1f}'
    for (a, b), (c, d) in zip(pts, pts[1:]):
        s += f' C{a+(c-a)*t:.1f} {b:.1f} {c-(c-a)*t:.1f} {d:.1f} {c:.1f} {d:.1f}'
    return s
VALS = [88, 89, 88.5, 91, 92, 94, 93.5, 96, 97.5, 99, 102, 101.5, 105]
def series(vals, x0, x1, y0, y1):
    lo, hi = min(vals), max(vals); n = len(vals) - 1
    return [(x0 + (x1-x0)*i/n, y1 - (v-lo)/(hi-lo)*(y1-y0)) for i, v in enumerate(vals)]
def straight(p): return 'M' + ' L'.join(f'{a:.1f} {b:.1f}' for a, b in p)

EX = [('Barbell Bench Press', '90 kg × 5'), ('Shoulder Press', '50 kg × 8'), ('Incline Dumbbell Press', '30 kg × 10'), ('Triceps Pushdown', '35 kg × 12'), ('Side Lateral Raise', '12 kg × 15')]

# ------------------------------------------------------------- A: one thing at a time
F = font('family=Geist:wght@300..700')
BG, TX, MU, LN, AC, FILL = '#10141C', '#F1F3F7', '#A0A9B8', '#262D3A', '#8DB0FF', '#2F6BEB'
R = f"background: {BG}; color: {TX}; font-family: Geist, sans-serif; font-size: 15px; line-height: 1.4;"
def n1(x): return nav(x, f'padding: 6px 8px 14px; border-top: 1px solid {LN}', TX, MU).replace('font-weight: 700', 'font-weight: 600')
def b1(t, x=''): return f'<button type="button" style="width: 100%; min-height: 56px; border: 0; border-radius: 16px; background: {FILL}; color: #fff; font-size: 17px; font-weight: 600; {x}">{t}</button>'
def grad(i, c, o): return f'<defs><linearGradient id="{i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c}" stop-opacity="{o}"></stop><stop offset="1" stop-color="{c}" stop-opacity="0"></stop></linearGradient></defs>'
def r1(t, sub, v, last=False): return f'<div style="display: flex; align-items: center; min-height: 58px; gap: 12px; {"" if last else f"border-bottom: 1px solid {LN}"}"><span style="flex: 1">{t}<span style="display: block; color: {MU}; font-size: 14px">{sub}</span></span>{v}</div>'
def dots(done, plan, on, off):
    return '<span role="img" aria-label="Twee van de vier trainingen gedaan" style="display: flex; gap: 7px">' + ''.join(f'<i style="width: 10px; height: 10px; box-sizing: border-box; border-radius: 5px; {"background: "+on if i in done else ("border: 1.5px solid "+on if i in plan else "background: "+off)}"></i>' for i in range(7)) + '</span>'
p = series(VALS, 0, 318, 34, 118)
hero = f'''<svg width="360" height="168" viewBox="0 0 360 168" role="img" aria-label="Je Bench Press stijgt van 88 naar 105 kilo" style="display: block">{grad('g1', '#5C8DFF', .34)}<defs><linearGradient id="m1g" gradientUnits="userSpaceOnUse" x1="200" y1="0" x2="318" y2="0"><stop offset="0" stop-color="#fff"></stop><stop offset="1" stop-color="#000"></stop></linearGradient><mask id="m1" maskUnits="userSpaceOnUse" x="0" y="0" width="360" height="200"><rect width="360" height="200" fill="url(#m1g)"></rect></mask></defs><path d="{curve(p)} V168 H0 Z" fill="url(#g1)" mask="url(#m1)"></path><path d="{curve(p)}" fill="none" stroke="{AC}" stroke-width="2.5" stroke-linecap="round"></path><circle cx="318" cy="34" r="9" fill="{AC}" opacity=".25"></circle><circle cx="318" cy="34" r="4.500" fill="#fff"></circle><text x="340" y="16" text-anchor="end" fill="{TX}" font-size="15" font-family="Geist"><tspan fill="{MU}">Bench Press</tspan> <tspan font-weight="600">105 kg</tspan></text></svg>'''
page('FocusStart.dc.html', 'Focus, Start', F, R, f'''
<div style="padding: 44px 24px 0"><p style="margin: 0; color: {MU}">Donderdag 17 december</p>
<h1 style="margin: 10px 0 0; font-size: 38px; line-height: 1.1; font-weight: 500; letter-spacing: -1.2px">Klaar voor Push</h1>
<p style="margin: 10px 0 0; color: {MU}; font-size: 16px">Je borst en schouders zijn hersteld. Vorige keer deed je 87,5 kg op de Bench Press.</p></div>
<div style="margin-top: 26px">{hero}</div>
<div style="padding: 0 24px">{b1('Start workout')}<p style="margin: 12px 0 0; text-align: center; color: {MU}">5 oefeningen, ongeveer 55 minuten</p></div>
<div style="padding: 20px 24px 0">{r1('Deze week', '2 van 4 trainingen', dots({0, 1}, {3, 5}, AC, '#364052'))}{r1('Voeding', 'Nog 760 kcal', '<b style="font-weight: 500; font-size: 17px">1.840 kcal</b>', True)}</div>
{n1('Start')}''', AC)

def step(l, v, u):
    sq = f'width: 52px; height: 52px; padding: 0; border: 0; border-radius: 16px; background: #1C2330; color: {TX}; display: flex; align-items: center; justify-content: center'
    return f'<div style="display: flex; align-items: center; justify-content: space-between"><button type="button" aria-label="{l} lager" style="{sq}">{icon("M6 12h12")}</button><div style="text-align: center"><span style="font-size: 68px; line-height: 1; font-weight: 400; letter-spacing: -3px">{v}</span><span style="font-size: 18px; color: {MU}; padding-left: 8px">{u}</span></div><button type="button" aria-label="{l} hoger" style="{sq}">{icon("M6 12h12M12 6v12")}</button></div>'
def done1(n, t): return f'<div style="display: flex; align-items: center; min-height: 48px; gap: 12px; border-bottom: 1px solid {LN}"><span style="color: #5BC98C; display: flex">{icon(CHECK, 20, 2.4)}</span><span style="flex: 1; color: {MU}">Set {n}</span><span>{t}</span></div>'
page('FocusWorkout.dc.html', 'Focus, Workout', F, R, f'''
<header style="padding: 40px 24px 0; display: flex; justify-content: space-between; color: {MU}"><span>Oefening 1 van 5</span><span>18:42</span></header>
<div role="img" aria-label="Eerste van vijf oefeningen" style="display: flex; gap: 5px; padding: 12px 24px 0"><i style="flex: 1; height: 3px; border-radius: 2px; background: linear-gradient(90deg, {AC} 66%, #364052 66%)"></i>{f'<i style="flex: 1; height: 3px; border-radius: 2px; background: #364052"></i>'*4}</div>
<div style="padding: 30px 24px 0"><h1 style="margin: 0; font-size: 28px; line-height: 1.15; font-weight: 500; letter-spacing: -.7px">Barbell Bench Press</h1><p style="margin: 6px 0 0; color: {MU}">Set 3 van 3. Vorige keer 87,5 kg × 5.</p></div>
<div style="padding: 44px 24px 0; display: flex; flex-direction: column; gap: 30px">{step('Gewicht', '90', 'kg')}{step('Herhalingen', '5', 'keer')}</div>
<div style="padding: 38px 24px 0"><div style="border-top: 1px solid {LN}">{done1(1, '80 kg × 8')}{done1(2, '85 kg × 6')}</div></div>
<div style="margin-top: auto; padding: 0 24px 26px"><div style="display: flex; justify-content: space-between; padding-bottom: 14px"><span style="color: {MU}">Nog 1:24 rust</span><button type="button" style="border: 0; background: transparent; color: {AC}; padding: 0; font-weight: 500">Overslaan</button></div>{b1('Set klaar')}</div>''', AC)

p = series(VALS, 0, 336, 16, 176)
def lift(n, v, d, last=False): return r1(n, f'{d} kg sinds juli', f'<b style="font-weight: 500; font-size: 19px">{v} kg</b>', last)
def seg(items, on, st_on, st_off): return ''.join(f'<button type="button" style="flex: 1; min-height: 44px; border: 0; {st_on if i == on else st_off}">{t}</button>' for i, t in enumerate(items))
page('FocusVoortgang.dc.html', 'Focus, Voortgang', F, R, f'''
<div style="padding: 44px 24px 0"><h1 style="margin: 0; font-size: 16px; font-weight: 500; color: {MU}">Voortgang, Bench Press</h1>
<div style="margin-top: 8px; font-size: 76px; line-height: 1; font-weight: 400; letter-spacing: -3.500px">105<span style="font-size: 22px; letter-spacing: 0; color: {MU}; padding-left: 8px">kg</span></div>
<p style="margin: 10px 0 0; font-size: 16px; color: {MU}">Zoveel til je naar schatting één keer. Dat is <span style="color: #5BC98C">17 kg meer</span> dan in juli.</p></div>
<svg width="360" height="196" viewBox="0 0 360 196" role="img" aria-label="Van 88 kilo in juli naar 105 kilo in december" style="display: block; margin-top: 20px; flex-shrink: 0">{grad('g2', '#5C8DFF', .34)}<defs><linearGradient id="m2g" gradientUnits="userSpaceOnUse" x1="210" y1="0" x2="336" y2="0"><stop offset="0" stop-color="#fff"></stop><stop offset="1" stop-color="#000"></stop></linearGradient><mask id="m2" maskUnits="userSpaceOnUse" x="0" y="0" width="360" height="200"><rect width="360" height="200" fill="url(#m2g)"></rect></mask></defs><path d="{curve(p)} V196 H0 Z" fill="url(#g2)" mask="url(#m2)"></path><path d="{curve(p)}" fill="none" stroke="{AC}" stroke-width="2.500" stroke-linecap="round"></path><circle cx="336" cy="16" r="9" fill="{AC}" opacity=".25"></circle><circle cx="336" cy="16" r="4.500" fill="#fff"></circle></svg>
<div style="display: flex; justify-content: space-between; padding: 8px 24px 0; color: {MU}; font-size: 13px"><span>jul</span><span>aug</span><span>sep</span><span>okt</span><span>nov</span><span>dec</span></div>
<div style="padding: 12px 24px 0">{lift('Squat', '132', '+14')}{lift('Deadlift', '158', '+21')}{lift('Shoulder Press', '64', '+6', True)}</div>
{n1('Voortgang')}''', AC)

# ------------------------------------------------------------- B: overview
F = font('family=Instrument+Sans:wght@400..700')
BG, S1, S2, TX, MU, AC, OK = '#0F1115', '#1A1D24', '#262B35', '#F0F1F4', '#9EA5B3', '#7EA6FF', '#4CC38A'
R = f"background: {BG}; color: {TX}; font-family: 'Instrument Sans', sans-serif; font-size: 15px; line-height: 1.35; font-variant-numeric: tabular-nums;"
def n2(x): return nav(x, 'padding: 6px 8px 14px; background: ' + BG, TX, MU).replace('font-weight: 700', 'font-weight: 600')
def b2(t): return f'<button type="button" style="width: 100%; min-height: 52px; border: 0; border-radius: 12px; background: {FILL}; color: #fff; font-size: 16px; font-weight: 600">{t}</button>'
SF = f'background: {S1}; border-radius: 18px;'
def meter(w, c): return f'<span style="display: block; height: 5px; border-radius: 3px; background: {S2}; overflow: hidden"><i style="display: block; width: {w}%; height: 5px; border-radius: 3px; background: {c}"></i></span>'
exl = ''.join(f'<div style="display: flex; align-items: center; min-height: 38px"><span style="flex: 1">{a}</span><span style="color: {MU}">{b}</span></div>' for a, b in EX)
def tile(t, v, sub, vis): return f'<div style="{SF} flex: 1; padding: 14px 16px 16px"><span style="color: {MU}">{t}</span><div style="font-size: 24px; font-weight: 600; letter-spacing: -.5px; margin: 2px 0 10px">{v}<span style="font-size: 14px; font-weight: 400; color: {MU}; letter-spacing: 0"> {sub}</span></div>{vis}</div>'
wk = '<span style="display: flex; gap: 5px">' + ''.join(f'<i style="flex: 1; height: 5px; border-radius: 3px; background: {c}"></i>' for c in (AC, AC, S2, S2)) + '</span>'
page('OverzichtStart.dc.html', 'Overzicht, Start', F, R, f'''
<header style="padding: 42px 20px 16px; display: flex; align-items: flex-end; justify-content: space-between"><h1 style="margin: 0; font-size: 28px; line-height: 1.1; font-weight: 600; letter-spacing: -.6px">Goedenavond</h1><span style="color: {MU}">do 17 dec</span></header>
<div style="padding: 0 12px; display: flex; flex-direction: column; gap: 10px">
<section style="{SF} padding: 18px 16px 16px"><div style="display: flex; align-items: baseline; justify-content: space-between"><h2 style="margin: 0; font-size: 22px; font-weight: 600; letter-spacing: -.4px">Push</h2><span style="color: {MU}">ongeveer 55 min</span></div><div style="padding: 8px 0 14px">{exl}</div>{b2('Start workout')}</section>
<div style="display: flex; gap: 10px">{tile('Deze week', '2', 'van 4', wk)}{tile('Stappen', '7.412', '', meter(74, AC))}</div>
<section style="{SF} padding: 14px 16px 16px"><div style="display: flex; justify-content: space-between; margin-bottom: 10px"><span style="color: {MU}">Voeding</span><span><b style="font-weight: 600">1.840</b> <span style="color: {MU}">van 2.600 kcal</span></span></div>{meter(71, AC)}</section></div>
{n2('Start')}''', AC)

GR = 'display: grid; grid-template-columns: 32px 1fr 76px 60px 52px; align-items: center'
def s2(n, prev, kg, rep, st):
    now = st == 'now'; dn = st == 'done'
    f = lambda v: f'<span style="text-align: center; font-size: 18px; font-weight: 600; {"background: "+S2+"; border-radius: 10px; padding: 9px 0; margin-right: 6px" if now else "margin-right: 6px"}">{v}</span>'
    ck = f'background: {OK}; color: #0F1115; border: 0' if dn else f'background: transparent; border: 2px solid {"#7C8596" if now else "#5A6272"}'
    return f'<div style="{GR}; min-height: 58px; padding: 0 4px 0 14px"><span style="font-weight: 600; color: {TX if now else MU}">{n}</span><span style="color: {MU}">{prev}</span>{f(kg)}{f(rep)}<button type="button" aria-label="Set {n} afvinken" style="width: 48px; height: 48px; padding: 0; border: 0; background: transparent; display: flex; align-items: center; justify-content: center"><span style="width: 32px; height: 32px; box-sizing: border-box; border-radius: 10px; display: flex; align-items: center; justify-content: center; {ck}">{icon(CHECK, 20, 2.8) if dn else ""}</span></button></div>'
def st2(l, v): return f'<div style="flex: 1"><span style="color: {MU}; font-size: 14px">{l}</span><div style="font-size: 20px; font-weight: 600; letter-spacing: -.3px">{v}</div></div>'
def nxt(t, sub): return f'<div style="display: flex; align-items: center; min-height: 56px; padding: 0 16px"><span style="flex: 1">{t}</span><span style="color: {MU}">{sub}</span></div>'
page('OverzichtWorkout.dc.html', 'Overzicht, Workout', F, R, f'''
<header style="padding: 40px 20px 0; display: flex; align-items: center; justify-content: space-between"><h1 style="margin: 0; font-size: 24px; font-weight: 600; letter-spacing: -.5px">Push</h1><button type="button" style="min-height: 44px; padding: 0 16px; border: 0; border-radius: 12px; background: {S1}; color: {TX}; font-weight: 600">Afronden</button></header>
<div style="display: flex; padding: 12px 20px 16px">{st2('Tijd', '18:42')}{st2('Volume', '1.150 kg')}{st2('Sets', '2 van 15')}</div>
<section style="{SF} margin: 0 12px; padding: 16px 0 6px"><div style="padding: 0 16px 10px; display: flex; justify-content: space-between; align-items: center"><h2 style="margin: 0; font-size: 18px; font-weight: 600">Barbell Bench Press</h2><span style="color: {MU}">{icon('M12 5v.01M12 12v.01M12 19v.01', 22, 2.6)}</span></div>
<div style="{GR}; padding: 0 4px 4px 14px; color: {MU}; font-size: 13px"><span>Set</span><span>Vorige</span><span style="text-align: center">Kg</span><span style="text-align: center">Keer</span><span></span></div>
{s2(1, '77,5 × 8', '80', 8, 'done')}{s2(2, '82,5 × 6', '85', 6, 'done')}{s2(3, '87,5 × 5', '90', 5, 'now')}
<button type="button" style="width: 100%; min-height: 48px; border: 0; background: transparent; color: {AC}; font-weight: 600">Set toevoegen</button></section>
<section style="{SF} margin: 10px 12px 0">{nxt('Shoulder Press', '3 sets')}{nxt('Incline Dumbbell Press', '3 sets')}{nxt('Triceps Pushdown', '3 sets')}</section>
<div style="margin-top: auto; padding: 0 12px 20px"><div style="background: {S2}; border-radius: 18px; padding: 10px 10px 10px 18px; display: flex; align-items: center; gap: 14px"><svg width="40" height="40" viewBox="0 0 40 40" aria-hidden="true"><circle cx="20" cy="20" r="16" fill="none" stroke="#3D4554" stroke-width="4"></circle><circle cx="20" cy="20" r="16" fill="none" stroke="{AC}" stroke-width="4" stroke-linecap="round" stroke-dasharray="62 101" transform="rotate(-90 20 20)"></circle></svg><div style="flex: 1"><span style="color: #B4BBC8; font-size: 14px">Rust</span><div style="font-size: 22px; line-height: 1.1; font-weight: 600">1:24</div></div><button type="button" style="min-height: 48px; padding: 0 18px; border: 0; border-radius: 12px; background: #39404E; color: {TX}; font-weight: 600">Overslaan</button></div></div>''', AC)

def spark(vals):
    q = series(vals, 2, 74, 4, 24)
    return f'<svg width="80" height="28" viewBox="0 0 80 28" aria-hidden="true"><path d="{straight(q)}" fill="none" stroke="{AC}" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"></path><circle cx="{q[-1][0]:.0f}" cy="{q[-1][1]:.0f}" r="3" fill="{AC}"></circle></svg>'
def l2(n, vals, v, d): return f'<div style="display: flex; align-items: center; gap: 14px; min-height: 58px"><span style="flex: 1">{n}</span>{spark(vals)}<span style="width: 64px; text-align: right"><b style="font-weight: 600; font-size: 16px">{v} kg</b><span style="display: block; color: {OK}; font-size: 13px">+{d}</span></span></div>'
def m2(n, v): return f'<div style="display: flex; align-items: center; gap: 12px; min-height: 33px"><span style="width: 80px">{n}</span><span style="flex: 1">{meter(v/20*100, AC)}</span><b style="width: 24px; text-align: right; font-weight: 600">{v}</b></div>'
page('OverzichtVoortgang.dc.html', 'Overzicht, Voortgang', F, R, f'''
<header style="padding: 42px 20px 14px"><h1 style="margin: 0; font-size: 28px; line-height: 1.1; font-weight: 600; letter-spacing: -.6px">Voortgang</h1></header>
<div style="padding: 0 12px; display: flex; flex-direction: column; gap: 10px"><div style="display: flex; background: {S1}; border-radius: 14px; padding: 3px">{seg(['Maand', '6 maanden', 'Jaar'], 1, f'background: {S2}; color: {TX}; border-radius: 11px; font-weight: 600', f'background: transparent; color: {MU}')}</div>
<section style="{SF} padding: 16px 16px 8px"><h2 style="margin: 0; font-size: 18px; font-weight: 600">Geschatte 1RM</h2><div style="padding-top: 4px">{l2('Bench Press', VALS, 105, 17)}{l2('Squat', [118, 120, 119, 123, 126, 125, 129, 132], 132, 14)}{l2('Deadlift', [137, 140, 146, 145, 150, 153, 158], 158, 21)}{l2('Shoulder Press', [58, 58, 59, 61, 60, 62, 64], 64, 6)}</div></section>
<section style="{SF} padding: 16px 16px 12px"><div style="display: flex; justify-content: space-between; align-items: baseline; padding-bottom: 6px"><h2 style="margin: 0; font-size: 18px; font-weight: 600">Sets deze week</h2><span style="color: {MU}">54</span></div>{m2('Rug', 16)}{m2('Borst', 14)}{m2('Benen', 12)}{m2('Schouders', 8)}{m2('Buik', 4)}</section></div>
{n2('Voortgang')}''', AC)

# ------------------------------------------------------------- C: light
F = font('family=Figtree:wght@400..700')
BG, WH, TX, MU, LN, AC, OK = '#F3F4F7', '#FFFFFF', '#1B2130', '#5E6675', '#E6E8ED', '#2563EB', '#1B7F49'
R = f"background: {BG}; color: {TX}; font-family: Figtree, sans-serif; font-size: 15px; line-height: 1.35;"
CARD = f'background: {WH}; border-radius: 20px; box-shadow: 0 1px 2px rgba(27,33,48,.05), 0 8px 24px rgba(27,33,48,.05);'
def n3(x): return nav(x, f'padding: 6px 8px 14px; background: {WH}; border-top: 1px solid {LN}', AC, MU).replace('font-weight: 700', 'font-weight: 600')
def b3(t): return f'<button type="button" style="width: 100%; min-height: 54px; border: 0; border-radius: 14px; background: {AC}; color: #fff; font-size: 17px; font-weight: 600">{t}</button>'
def day(d, n, st):
    look = {'done': f'background: #DCE7FF; color: {AC}', 'now': f'background: {AC}; color: #fff', 'plan': f'color: {TX}; box-shadow: inset 0 0 0 1.5px #B9C3D6', '': f'color: {MU}'}[st]
    return f'<div style="flex: 1; display: flex; flex-direction: column; align-items: center; gap: 6px"><span style="font-size: 13px; color: {MU}">{d}</span><span style="width: 38px; height: 38px; border-radius: 19px; display: flex; align-items: center; justify-content: center; font-weight: 600; {look}">{n}</span></div>'
strip = ''.join(day(*x) for x in [('ma', 14, 'done'), ('di', 15, 'done'), ('wo', 16, ''), ('do', 17, 'now'), ('vr', 18, ''), ('za', 19, 'plan'), ('zo', 20, '')])
exw = ''.join(f'<div style="display: flex; align-items: center; min-height: 45px; {"" if i == 4 else f"border-bottom: 1px solid {LN}"}"><span style="flex: 1; font-size: 16px">{a}</span><span style="color: {MU}">{b}</span></div>' for i, (a, b) in enumerate(EX))
page('LichtStart.dc.html', 'Licht, Start', F, R, f'''
<header style="padding: 44px 20px 14px"><h1 style="margin: 0; font-size: 32px; line-height: 1.1; font-weight: 700; letter-spacing: -.8px">Vandaag</h1></header>
<div style="display: flex; padding: 0 10px 18px">{strip}</div>
<section style="{CARD} margin: 0 14px; padding: 20px 18px 18px"><h2 style="margin: 0; font-size: 24px; line-height: 1.15; font-weight: 700; letter-spacing: -.5px">Push</h2><p style="margin: 3px 0 8px; color: {MU}">Ongeveer 55 minuten. Alles is hersteld.</p>{exw}<div style="padding-top: 12px">{b3('Start workout')}</div></section>
<section style="{CARD} margin: 12px 14px 0; padding: 15px 18px 17px"><div style="display: flex; justify-content: space-between; margin-bottom: 10px"><b style="font-weight: 600">Voeding</b><span style="color: {MU}">nog 760 kcal</span></div><span style="display: block; height: 6px; border-radius: 3px; background: {LN}"><i style="display: block; height: 6px; width: 71%; border-radius: 3px; background: {OK}"></i></span></section>
{n3('Start')}''', AC)

def s3(n, t, prev, st):
    dn = st == 'done'
    ck = f'background: {OK}; color: #fff; border: 0' if dn else 'background: #fff; border: 2px solid #8791A3'
    return f'<div style="display: flex; align-items: center; gap: 12px; min-height: 70px; padding: 0 10px 0 18px; {"border-bottom: 1px solid "+LN if n < 3 else ""}"><span style="flex: 1"><span style="font-size: 21px; font-weight: 600; letter-spacing: -.3px; color: {MU if dn else TX}">{t}</span><span style="display: block; color: {MU}; font-size: 14px">Vorige keer {prev}</span></span><button type="button" aria-label="Set {n} afvinken" style="width: 52px; height: 52px; padding: 0; border: 0; background: transparent; display: flex; align-items: center; justify-content: center"><span style="width: 36px; height: 36px; box-sizing: border-box; border-radius: 18px; display: flex; align-items: center; justify-content: center; {ck}">{icon(CHECK, 22, 2.8) if dn else ""}</span></button></div>'
def n3x(t, s, last=False): return f'<div style="display: flex; min-height: 48px; align-items: center; {"" if last else "border-bottom: 1px solid "+LN}"><span style="flex: 1">{t}</span><span style="color: {MU}">{s}</span></div>'
page('LichtWorkout.dc.html', 'Licht, Workout', F, R, f'''
<header style="padding: 42px 20px 0; display: flex; justify-content: space-between; color: {MU}"><span>Push, 18:42</span><button type="button" style="border: 0; padding: 0; background: transparent; color: {AC}; font-weight: 600">Afronden</button></header>
<div style="padding: 16px 20px 16px"><h1 style="margin: 0; font-size: 28px; line-height: 1.1; font-weight: 700; letter-spacing: -.7px">Barbell Bench Press</h1></div>
<section style="{CARD} margin: 0 14px">{s3(1, '80 kg × 8', '77,5 kg × 8', 'done')}{s3(2, '85 kg × 6', '82,5 kg × 6', 'done')}{s3(3, '90 kg × 5', '87,5 kg × 5', 'now')}</section>
<button type="button" style="align-self: flex-start; min-height: 48px; margin: 4px 0 0 12px; padding: 0 8px; border: 0; background: transparent; color: {AC}; font-weight: 600">Set toevoegen</button>
<section style="padding: 14px 20px 0"><h2 style="margin: 0 0 4px; font-size: 17px; font-weight: 600">Hierna</h2>{n3x('Shoulder Press', '3 sets')}{n3x('Incline Dumbbell Press', '3 sets')}{n3x('Triceps Pushdown', '3 sets', True)}</section>
<div style="margin-top: auto; background: {WH}; border-top: 1px solid {LN}; padding: 14px 20px 22px; display: flex; align-items: center; gap: 18px"><div><span style="color: {MU}; font-size: 14px">Rust</span><div style="font-size: 26px; line-height: 1.1; font-weight: 600; letter-spacing: -.5px">1:24</div></div><div style="flex: 1">{b3('Set 3 klaar')}</div></div>''', AC)

p = series(VALS, 4, 288, 12, 112)
trained = {1, 3, 5, 7, 8, 10, 12, 14, 15}
cal = ''.join(f'<span style="height: 34px; display: flex; align-items: center; justify-content: center"><span style="width: 32px; height: 32px; border-radius: 16px; display: flex; align-items: center; justify-content: center; font-size: 14px; {f"background: #DCE7FF; color: {AC}; font-weight: 600" if d in trained else (f"background: {AC}; color: #fff; font-weight: 600" if d == 17 else f"color: {MU}")}">{d if d else ""}</span></span>' for d in [0] + list(range(1, 32)))
page('LichtVoortgang.dc.html', 'Licht, Voortgang', F, R, f'''
<header style="padding: 44px 20px 14px"><h1 style="margin: 0; font-size: 32px; line-height: 1.1; font-weight: 700; letter-spacing: -.8px">Voortgang</h1></header>
<section style="{CARD} margin: 0 14px; padding: 18px 20px 14px"><div style="display: flex; justify-content: space-between; align-items: flex-start"><div><h2 style="margin: 0; font-size: 17px; font-weight: 600">Bench Press</h2><span style="color: {MU}">Geschatte 1RM</span></div><div style="text-align: right"><b style="font-size: 26px; line-height: 1; font-weight: 700; letter-spacing: -.6px">105 kg</b><span style="display: block; color: {OK}; font-weight: 600">+17 sinds juli</span></div></div>
<svg width="292" height="124" viewBox="0 0 292 124" role="img" aria-label="Van 88 kilo in juli naar 105 kilo in december" style="display: block; margin-top: 10px">{grad('g3', AC, .14)}<path d="M0 62 H292 M0 112 H292" stroke="{LN}" stroke-width="1"></path><path d="{curve(p)} V112 H4 Z" fill="url(#g3)"></path><path d="{curve(p)}" fill="none" stroke="{AC}" stroke-width="2.500" stroke-linecap="round"></path><circle cx="286" cy="12" r="5" fill="{AC}" stroke="#fff" stroke-width="2"></circle></svg>
<div style="display: flex; justify-content: space-between; color: {MU}; font-size: 13px"><span>jul</span><span>aug</span><span>sep</span><span>okt</span><span>nov</span><span>dec</span></div></section>
<section style="{CARD} margin: 12px 14px 0; padding: 18px 16px 12px"><div style="display: flex; justify-content: space-between; padding: 0 4px 10px"><h2 style="margin: 0; font-size: 17px; font-weight: 600">December</h2><span style="color: {MU}">9 trainingen</span></div><div style="display: grid; grid-template-columns: repeat(7, minmax(0, 1fr)); row-gap: 5px">{cal}</div></section>
{n3('Voortgang')}''', AC)

# ------------------------------------------------------------- canvas
c = json.load(open(os.path.join(P, 'canvas.json'), encoding='utf-8'))
c['title'] = 'FitLog: visuele update'
c['pages'] = [{'id': 'ronde2', 'name': 'Ronde 2, rustig'}, {'id': 'ronde1', 'name': 'Ronde 1'}]
c['launch'] = {'view': 'canvas', 'page': 'ronde2'}
for v in list(c['boards'].values()) + list(c['notes'].values()): v['page'] = 'ronde1'
for i, (f, _, _) in enumerate(sheets):
    row, col = divmod(i, 3)
    c['boards'][f] = {'x': col*440, 'y': row*1240, 'w': W, 'h': H, 'title': ['Start', 'Workout', 'Voortgang'][col], 'page': 'ronde2'}
    c['order'].append(f)
    if col == 0: c['notes'][f'r2{row}'] = {'x': 0, 'y': row*1240-250, 'text': ['A. Focus', 'B. Overzicht', 'C. Licht'][row], 'kind': 'title1', 'maxW': 1240, 'page': 'ronde2'}
json.dump(c, open(os.path.join(P, 'canvas.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
for r in range(3):
    part = sheets[r*3:r*3+3]
    open(os.path.join(OUT, f'sheet{r+1}.html'), 'w', encoding='utf-8').write('<!doctype html><meta charset="utf-8"><link rel="stylesheet" href="' + part[0][1] + '"><style>body{margin:0;display:flex;gap:20px;background:#888}button{font:inherit}</style>' + ''.join(b for _, _, b in part))
