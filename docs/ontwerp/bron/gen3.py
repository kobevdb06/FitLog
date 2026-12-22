"""Round three: A + B in one system, with C's days on Start. Dark and light."""
import sys, os, json, re
OUT = sys.argv[1]
exec(open(os.path.join(OUT, 'gen2.py'), encoding='utf-8').read())
sheets.clear()
F = font('family=Geist:wght@300..700')

DARK = dict(bg='#10141C', s='#1A202B', s2='#28303E', tx='#F1F3F7', mu='#A0A9B8', ln='#262D3A', ac='#8DB0FF', fill='#2F6BEB', ok='#5BC98C', oktx='#10141C',
            tint='#26385F', tinttx='#BFD2FF', off='#364052', edge='#6E7889', g='#5C8DFF', go=.34, dot='#fff', sh='')
LIGHT = dict(bg='#F4F5F8', s='#FFFFFF', s2='#EBEEF3', tx='#1B2130', mu='#5E6675', ln='#E1E4EA', ac='#2563EB', fill='#2563EB', ok='#1B7F49', oktx='#fff',
             tint='#DCE7FF', tinttx='#1F55CC', off='#D9DDE5', edge='#7D8696', g='#2563EB', go=.18, dot='#2563EB', sh='box-shadow: 0 1px 2px rgba(27,33,48,.05), 0 6px 20px rgba(27,33,48,.05);')
PLUS = 'M12 5v14M5 12h14'; MORE = 'M12 5v.01M12 12v.01M12 19v.01'; CHEV = 'M9 5l7 7-7 7'; FIND = 'M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14zM16 16l5 5'; SCAN = 'M4 8V4h4M16 4h4v4M20 16v4h-4M8 20H4v-4M8 9v6M12 9v6M16 9v6'
GEAR = 'M4 7h9M17 7h3M15 5v4M4 17h3M11 17h9M9 15v4'

def build(t, suffix, label):
    T = lambda k: t[k]
    bg, s, s2, tx, mu, ln, ac, ok = (t[k] for k in ('bg', 's', 's2', 'tx', 'mu', 'ln', 'ac', 'ok'))
    root = f"background: {bg}; color: {tx}; font-family: Geist, sans-serif; font-size: 15px; line-height: 1.38; font-variant-numeric: tabular-nums;"
    card = f"background: {s}; border-radius: 18px; {t['sh']}"
    def nv(x): return nav(x, f'padding: 6px 8px 14px; background: {bg}; border-top: 1px solid {ln}', tx if t is DARK else ac, mu).replace('font-weight: 700', 'font-weight: 600')
    def btn(x): return f'<button type="button" style="width: 100%; min-height: 56px; border: 0; border-radius: 16px; background: {t["fill"]}; color: #fff; font-size: 17px; font-weight: 600">{x}</button>'
    def ib(name, d, w=2): return f'<button type="button" aria-label="{name}" style="width: 48px; height: 48px; padding: 0; border: 0; background: transparent; color: {tx}; display: flex; align-items: center; justify-content: center">{icon(d, 23, w)}</button>'
    def head(x, acts=''): return f'<header style="padding: 38px 10px 6px 24px; min-height: 48px; display: flex; align-items: center"><h1 style="margin: 0; flex: 1; font-size: 30px; line-height: 1.15; font-weight: 500; letter-spacing: -.9px">{x}</h1>{acts}</header>'
    def row(a, sub, v, last=False): return f'<div style="display: flex; align-items: center; min-height: 58px; gap: 12px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="flex: 1; min-width: 0">{a}<span style="display: block; color: {mu}; font-size: 14px">{sub}</span></span>{v}</div>'
    def met(w, c=None): return f'<span style="display: block; height: 5px; border-radius: 3px; background: {t["off"] if t is LIGHT else s2}; overflow: hidden"><i style="display: block; width: {w}%; height: 5px; border-radius: 3px; background: {c or ac}"></i></span>'
    big = lambda v: f'<b style="font-weight: 500; font-size: 18px; white-space: nowrap">{v}</b>'
    def chart(i, h, y0, y1, xe, lab=''):
        p = series(VALS, 0, xe, y0, y1)
        return (f'<svg width="360" height="{h}" viewBox="0 0 360 {h}" role="img" aria-label="Je Bench Press stijgt van 88 naar 105 kilo sinds juli" style="display: block; flex-shrink: 0">{grad(i, t["g"], t["go"])}'
                f'<defs><linearGradient id="{i}h" gradientUnits="userSpaceOnUse" x1="{xe-120}" y1="0" x2="{xe}" y2="0"><stop offset="0" stop-color="#fff"></stop><stop offset="1" stop-color="#000"></stop></linearGradient><mask id="{i}m" maskUnits="userSpaceOnUse" x="0" y="0" width="360" height="{h}"><rect width="360" height="{h}" fill="url(#{i}h)"></rect></mask></defs>'
                f'<path d="{curve(p)} V{h} H0 Z" fill="url(#{i})" mask="url(#{i}m)"></path><path d="{curve(p)}" fill="none" stroke="{ac}" stroke-width="2.500" stroke-linecap="round"></path><circle cx="{xe}" cy="{y0}" r="9" fill="{ac}" opacity=".25"></circle><circle cx="{xe}" cy="{y0}" r="4.500" fill="{t["dot"]}"></circle>{lab}</svg>')

    # Start
    def dy(d, n, st, say):
        look = {'done': f'background: {t["tint"]}; color: {t["tinttx"]}; font-weight: 600', 'now': f'background: {t["fill"]}; color: #fff; font-weight: 600', 'plan': f'box-shadow: inset 0 0 0 1.5px {t["edge"]}; color: {tx}', '': f'color: {mu}'}[st]
        return f'<button type="button" aria-label="{say}" style="flex: 1; min-width: 0; padding: 0; border: 0; background: transparent; display: flex; flex-direction: column; align-items: center; gap: 6px"><span style="font-size: 13px; color: {mu}">{d}</span><span style="width: 38px; height: 38px; border-radius: 19px; display: flex; align-items: center; justify-content: center; font-size: 15px; {look}">{n}</span></button>'
    strip = ''.join(dy(*x) for x in [('ma', 14, 'done', 'Maandag 14, Pull gedaan'), ('di', 15, 'done', 'Dinsdag 15, Benen gedaan'), ('wo', 16, '', 'Woensdag 16, niet getraind'), ('do', 17, 'now', 'Vandaag, Push gepland'), ('vr', 18, '', 'Vrijdag 18'), ('za', 19, 'plan', 'Zaterdag 19, Boven gepland'), ('zo', 20, '', 'Zondag 20')])
    lab = f'<text x="340" y="16" text-anchor="end" fill="{tx}" font-size="15" font-family="Geist"><tspan fill="{mu}">Bench Press</tspan> <tspan font-weight="600">105 kg</tspan></text>'
    page(f'Mix{suffix}Start.dc.html', f'Start, {label}', F, root, f'''
<div style="display: flex; padding: 42px 14px 0">{strip}</div>
<div style="padding: 28px 24px 0"><h1 style="margin: 0; font-size: 38px; line-height: 1.1; font-weight: 500; letter-spacing: -1.2px">Klaar voor Push</h1>
<p style="margin: 10px 0 0; color: {mu}; font-size: 16px">Je borst en schouders zijn hersteld. Vorige keer deed je 87,5 kg op de Bench Press.</p></div>
<div style="margin-top: 22px">{chart('s'+suffix, 160, 34, 112, 318, lab)}</div>
<div style="padding: 0 24px">{btn('Start workout')}<p style="margin: 11px 0 0; text-align: center; color: {mu}">5 oefeningen, ongeveer 55 minuten</p></div>
<div style="padding: 12px 24px 0">{row('Voeding', 'Nog 760 kcal', big('1.840 kcal'))}{row('Stappen', 'Gemiddeld 8.120 deze week', big('7.412'), True)}</div>
{nv('Start')}''', ac)

    # Workout
    G = 'display: grid; grid-template-columns: 32px 1fr 76px 60px 52px; align-items: center'
    def st(n, prev, kg, rep, k):
        now = k == 'now'; dn = k == 'done'
        f = lambda v: f'<span style="text-align: center; font-size: 18px; font-weight: 600; margin-right: 6px; {"background: "+s2+"; border-radius: 10px; padding: 9px 0" if now else ""}">{v}</span>'
        ck = f'background: {ok}; color: {t["oktx"]}; border: 0' if dn else f'border: 2px solid {t["edge"]}'
        return f'<div style="{G}; min-height: 58px; padding: 0 4px 0 14px"><span style="font-weight: 600; color: {tx if now else mu}">{n}</span><span style="color: {mu}">{prev}</span>{f(kg)}{f(rep)}<button type="button" aria-label="Set {n} afvinken" style="width: 48px; height: 48px; padding: 0; border: 0; background: transparent; display: flex; align-items: center; justify-content: center"><span style="width: 32px; height: 32px; box-sizing: border-box; border-radius: 10px; display: flex; align-items: center; justify-content: center; {ck}">{icon(CHECK, 20, 2.8) if dn else ""}</span></button></div>'
    stat = lambda l, v: f'<div><span style="color: {mu}; font-size: 14px">{l}</span><div style="font-size: 20px; font-weight: 500; letter-spacing: -.4px">{v}</div></div>'
    nx = lambda a, b: f'<div style="display: flex; align-items: center; min-height: 54px; padding: 0 16px"><span style="flex: 1">{a}</span><span style="color: {mu}">{b}</span></div>'
    page(f'Mix{suffix}Workout.dc.html', f'Workout, {label}', F, root, f'''
<header style="padding: 38px 16px 0 24px; display: flex; align-items: center; justify-content: space-between"><h1 style="margin: 0; font-size: 30px; line-height: 1.15; font-weight: 500; letter-spacing: -.9px">Push</h1><button type="button" style="min-height: 48px; padding: 0 16px; border: 0; border-radius: 14px; background: {s2}; color: {tx}; font-weight: 600">Afronden</button></header>
<div style="display: flex; justify-content: space-between; padding: 14px 24px 18px">{stat('Tijd', '18:42')}{stat('Volume', '1.150 kg')}{stat('Sets', '2 van 15')}</div>
<section style="{card} margin: 0 12px; padding: 8px 0 4px"><div style="padding: 0 4px 0 16px; display: flex; justify-content: space-between; align-items: center"><h2 style="margin: 0; font-size: 18px; font-weight: 600; letter-spacing: -.2px">Barbell Bench Press</h2>{ib('Meer', MORE, 2.8)}</div>
<div style="{G}; padding: 0 4px 4px 14px; color: {mu}; font-size: 13px"><span>Set</span><span>Vorige</span><span style="text-align: center">Kg</span><span style="text-align: center">Keer</span><span></span></div>
{st(1, '77,5 × 8', '80', 8, 'done')}{st(2, '82,5 × 6', '85', 6, 'done')}{st(3, '87,5 × 5', '90', 5, 'now')}
<button type="button" style="width: 100%; min-height: 48px; border: 0; background: transparent; color: {ac}; font-weight: 600">Set toevoegen</button></section>
<section style="{card} margin: 10px 12px 0">{nx('Shoulder Press', '3 sets')}{nx('Incline Dumbbell Press', '3 sets')}{nx('Triceps Pushdown', '3 sets')}</section>
<div style="margin-top: auto; padding: 0 12px 20px"><div style="background: {s2 if t is DARK else tx}; color: #F1F3F7; border-radius: 18px; padding: 10px 10px 10px 16px; display: flex; align-items: center; gap: 14px"><svg width="40" height="40" viewBox="0 0 40 40" aria-hidden="true"><circle cx="20" cy="20" r="16" fill="none" stroke="#475063" stroke-width="4"></circle><circle cx="20" cy="20" r="16" fill="none" stroke="#8DB0FF" stroke-width="4" stroke-linecap="round" stroke-dasharray="62 101" transform="rotate(-90 20 20)"></circle></svg><div style="flex: 1"><span style="color: #B8C0CD; font-size: 14px">Rust</span><div style="font-size: 22px; line-height: 1.1; font-weight: 500">1:24</div></div><button type="button" style="min-height: 48px; padding: 0 18px; border: 0; border-radius: 13px; background: #3B4456; color: #F1F3F7; font-weight: 600">Overslaan</button></div></div>''', ac)

    # Voortgang
    page(f'Mix{suffix}Voortgang.dc.html', f'Voortgang, {label}', F, root, f'''
<div style="padding: 44px 24px 0"><h1 style="margin: 0; font-size: 16px; font-weight: 500; color: {mu}">Voortgang, Bench Press</h1>
<div style="margin-top: 8px; font-size: 76px; line-height: 1; font-weight: 400; letter-spacing: -3.500px">105<span style="font-size: 22px; letter-spacing: 0; color: {mu}; padding-left: 8px">kg</span></div>
<p style="margin: 10px 0 0; font-size: 16px; color: {mu}">Zoveel til je naar schatting één keer. Dat is <span style="color: {ok}; font-weight: 500">17 kg meer</span> dan in juli.</p></div>
<div style="margin-top: 20px">{chart('v'+suffix, 192, 16, 172, 336)}</div>
<div style="display: flex; justify-content: space-between; padding: 8px 24px 0; color: {mu}; font-size: 13px"><span>jul</span><span>aug</span><span>sep</span><span>okt</span><span>nov</span><span>dec</span></div>
<div style="padding: 12px 24px 0">{row('Squat', '+14 kg sinds juli', big('132 kg'))}{row('Deadlift', '+21 kg sinds juli', big('158 kg'))}{row('Shoulder Press', '+6 kg sinds juli', big('64 kg'), True)}</div>
{nv('Voortgang')}''', ac)

    # Trainen
    chev = f'<span style="color: {mu}; display: flex">{icon(CHEV, 20)}</span>'
    def rt(c, n, sub, last=False): return f'<div style="display: flex; align-items: center; gap: 14px; box-sizing: border-box; min-height: 64px; padding: 6px 14px 0 16px; {"" if last else f"border-bottom: 1px solid {ln}"}"><i style="width: 10px; height: 10px; border-radius: 5px; background: {c}; flex-shrink: 0"></i><span style="flex: 1; min-width: 0"><span style="font-size: 16px; font-weight: 500">{n}</span><span style="display: block; color: {mu}; font-size: 14px">{sub}</span></span>{chev}</div>'
    two = lambda x: f'<button type="button" style="flex: 1; min-height: 52px; border: 0; border-radius: 14px; background: {s2}; color: {tx}; font-weight: 600">{x}</button>'
    page(f'Mix{suffix}Trainen.dc.html', f'Trainen, {label}', F, root, f'''
{head('Trainen', ib('Routine zoeken', FIND) + ib('Routine maken', PLUS) + ib('Meer', MORE, 2.8))}
<section style="padding: 14px 24px 0"><p style="margin: 0; color: {mu}">Vandaag gepland</p><div style="display: flex; align-items: flex-end; justify-content: space-between; margin: 2px 0 16px"><h2 style="margin: 0; font-size: 34px; line-height: 1.1; font-weight: 500; letter-spacing: -1px">Push</h2><span style="color: {mu}">5 oefeningen, 55 min</span></div>{btn('Start workout')}</section>
<div style="display: flex; gap: 10px; padding: 10px 24px 0">{two('Lege training')}{two('Oefeningen')}</div>
<h2 style="margin: 20px 24px 8px; font-size: 18px; font-weight: 600">Vierdaags schema</h2>
<section style="{card} margin: 0 12px">{rt('#4C84F5', 'Push', 'Vorige donderdag, 5 oefeningen')}{rt('#00A9A5', 'Pull', 'Maandag, 6 oefeningen')}{rt('#7C5CFF', 'Benen', 'Dinsdag, 5 oefeningen')}{rt('#E0629B', 'Boven', 'Vorige zaterdag, 6 oefeningen', True)}</section>
<h2 style="margin: 16px 24px 0; font-size: 18px; font-weight: 600">Losse routines</h2><div style="padding: 0 24px">{row('Buik kort', '3 weken geleden, 3 oefeningen', chev, True)}</div>
{nv('Trainen')}''', ac)

    # Voeding
    def mac(n, a, b): return f'<div style="flex: 1"><span style="color: {mu}; font-size: 14px">{n}</span><div style="margin: 1px 0 8px; font-size: 17px; font-weight: 500; white-space: nowrap">{a}<span style="font-size: 14px; color: {mu}; font-weight: 400"> / {b}</span></div>{met(a/b*100)}</div>'
    def meal(n, k, items):
        it = ''.join(f'<div style="display: flex; gap: 12px; min-height: 34px; align-items: center"><span style="flex: 1; min-width: 0; color: {mu}">{a}</span><span style="color: {mu}">{b}</span></div>' for a, b in items)
        return f'<section style="{card} padding: 4px 4px {10 if items else 4}px 16px"><div style="display: flex; align-items: center"><h2 style="margin: 0; flex: 1; font-size: 16px; font-weight: 600">{n}</h2><span style="font-weight: 500">{k}</span><span style="color: {ac}">{ib(n + ", voeding toevoegen", PLUS).replace("color: "+tx, "color: "+ac)}</span></div><div style="padding-right: 12px">{it}</div></section>'
    page(f'Mix{suffix}Voeding.dc.html', f'Voeding, {label}', F, root, f'''
{head('Voeding', ib('Barcode scannen', SCAN) + ib('Doelen en instellingen', GEAR))}
<section style="padding: 12px 24px 0"><div style="display: flex; align-items: baseline; gap: 10px"><span style="font-size: 60px; line-height: 1; font-weight: 400; letter-spacing: -2.500px">760</span><span style="font-size: 16px; color: {mu}">kcal mag je nog eten</span></div>
<div style="margin: 16px 0 6px">{met(71)}</div><div style="display: flex; justify-content: space-between; color: {mu}; font-size: 14px"><span>1.840 gegeten</span><span>doel 2.600</span></div>
<div style="display: flex; gap: 16px; padding: 20px 0 20px">{mac('Eiwit, g', 118, 160)}{mac('Koolh., g', 205, 310)}{mac('Vet, g', 58, 80)}</div></section>
<div style="padding: 0 12px; display: flex; flex-direction: column; gap: 10px">{meal('Ontbijt', '520', [('Havermout met melk', '390'), ('Banaan', '130')])}{meal('Middageten', '740', [('Volkoren brood met kip', '560'), ('Magere kwark', '180')])}{meal('Avondeten', '580', [('Rijst met zalm', '580')])}</div>
{nv('Start')}''', ac)

    # Profiel
    tot = lambda v, l: f'<div style="flex: 1"><div style="font-size: 28px; line-height: 1.1; font-weight: 400; letter-spacing: -1px">{v}</div><span style="color: {mu}; font-size: 14px">{l}</span></div>'
    def pr(a, b, last=False): return f'<div style="display: flex; align-items: center; gap: 12px; min-height: 54px; padding: 0 14px 0 16px; {"" if last else f"border-bottom: 1px solid {ln}"}"><span style="flex: 1">{a}</span><span style="color: {mu}">{b}</span>{chev}</div>'
    page(f'Mix{suffix}Profiel.dc.html', f'Profiel, {label}', F, root, f'''
{head('Profiel', ib('Instellingen', GEAR))}
<section style="padding: 12px 24px 0"><p style="margin: 0; color: {mu}; font-size: 16px">Je traint 11 weken op rij.</p><div style="display: flex; row-gap: 18px; flex-wrap: wrap; padding: 18px 0 22px"><div style="display: flex; width: 100%">{tot('148', 'workouts')}{tot('412 ton', 'getild')}</div><div style="display: flex; width: 100%">{tot('136 uur', 'in de zaal')}{tot('37', 'records')}</div></div></section>
<h2 style="margin: 0 24px 10px; font-size: 18px; font-weight: 600">Meer van jou</h2>
<section style="{card} margin: 0 12px">{pr('Persoonlijke records', '87,5 × 5')}{pr('Gewicht en maten', '78,4 kg')}{pr('Voeding', '1.840 kcal')}{pr('Supplementen', '2 van 3', True)}</section>
<h2 style="margin: 22px 24px 10px; font-size: 18px; font-weight: 600">Gegevens</h2>
<section style="{card} margin: 0 12px">{pr('Lengte', '181 cm')}{pr('Waar je traint', 'Sportschool', True)}</section>
{nv('Profiel')}''', ac)

build(DARK, 'Donker', 'donker')
build(LIGHT, 'Licht', 'licht')

c = json.load(open(os.path.join(P, 'canvas.json'), encoding='utf-8'))
c['pages'].insert(0, {'id': 'ronde3', 'name': 'Ronde 3, de combinatie'})
c['launch'] = {'view': 'canvas', 'page': 'ronde3'}
TIT = ['Start', 'Workout', 'Voortgang', 'Trainen', 'Voeding', 'Profiel']
for i, (f, _, _) in enumerate(sheets):
    r, col = divmod(i, 6)
    c['boards'][f] = {'x': col*440, 'y': r*1240, 'w': W, 'h': H, 'title': TIT[col], 'page': 'ronde3'}
    c['order'].append(f)
    if col == 0: c['notes'][f'r3{r}'] = {'x': 0, 'y': r*1240-250, 'text': ['Donker', 'Licht'][r], 'kind': 'title1', 'maxW': 2560, 'page': 'ronde3'}
json.dump(c, open(os.path.join(P, 'canvas.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
def grow(b): return re.sub(r'font-size: ([\d.]+)px', lambda m: f'font-size: {float(m[1])*1.3:.1f}px', b).replace(f'height: {H}px', 'height: 1080px', 1)
HEAD = '<!doctype html><meta charset="utf-8"><link rel="stylesheet" href="' + F + '"><style>body{margin:0;display:flex;gap:20px;background:#888}button{font:inherit}</style>'
for n, part in enumerate([sheets[0:3], sheets[3:6], sheets[6:9], sheets[9:12]], 1):
    open(os.path.join(OUT, f'sheet{n}.html'), 'w', encoding='utf-8').write(HEAD + ''.join(b for _, _, b in part))
open(os.path.join(OUT, 'sheet5.html'), 'w', encoding='utf-8').write(HEAD + ''.join(grow(b) for _, _, b in sheets[0:6]))
