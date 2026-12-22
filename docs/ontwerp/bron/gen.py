"""Four looks for FitLog, three screens each -> project/*.dc.html, canvas.json and a local contact sheet."""
import json, os, sys
OUT = sys.argv[1]
P = os.path.join(OUT, 'project'); os.makedirs(P, exist_ok=True)
W, H = 360, 800
sheets = []

def font(q): return f'https://fonts.googleapis.com/css2?{q}&display=swap'

def page(file, title, fonts, root, html, link):
    body = f'<div style="width: {W}px; height: {H}px; box-sizing: border-box; position: relative; overflow: hidden; display: flex; flex-direction: column; {root}">{html}</div>'
    doc = f'''<!doctype html>
<html lang="nl">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="stylesheet" href="{fonts}">
<style>
body{{margin:0}}
a{{color:{link}}}a:hover{{color:{link}}}
button{{font:inherit;cursor:pointer}}
</style>
</helmet>
{body}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{W},"height":{H}}}}}'>
class Component extends DCLogic {{
renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
'''
    open(os.path.join(P, file), 'w', encoding='utf-8', newline='\n').write(doc)
    sheets.append((file, fonts, body))

ICON = {
 'Start': 'M4 11 12 4l8 7v9h-5v-6H9v6H4z',
 'Trainen': 'M3 9v6M6 6v12M18 6v12M21 9v6M6 12h12',
 'Voortgang': 'M4 18l5-6 4 3 7-9M15 6h5v5',
 'Profiel': 'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM4 21c1-5 4-7 8-7s7 2 8 7',
}
def icon(d, s=24, w=2, c='currentColor'):
    return f'<svg width="{s}" height="{s}" viewBox="0 0 24 24" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="{d}"></path></svg>'
CHECK = 'M5 12.5l4.5 4.5L19 7'

def nav(active, bar, on, off, on_extra=''):
    items = ''
    for k, d in ICON.items():
        a = k == active
        items += (f'<a href="#" style="flex: 1; min-height: 56px; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 3px; text-decoration: none; font-size: 13px; '
                  f'font-weight: {700 if a else 500}; color: {on if a else off}; {on_extra if a else ""}">{icon(d)}<span>{k}</span></a>')
    return f'<nav aria-label="Hoofdmenu" style="margin-top: auto; flex-shrink: 0; display: flex; {bar}">{items}</nav>'

# ---------------------------------------------------------------- A: Schijven
AF = font('family=Archivo:wdth,wght@75..125,400..900')
RED, BLUE, YEL, GRN, WHT, STEEL = '#DE3B30', '#3A74E0', '#F5BE1B', '#27A862', '#EEEDE8', '#A9ADB5'
PL = {25: (RED, 1, 26), 20: (BLUE, 1, 24), 15: (YEL, .84, 22), 10: (GRN, .7, 19), 5: (WHT, .5, 14), 2.5: ('#7C818B', .4, 11)}
AROOT = ("background-color: #25282E; background-image: radial-gradient(#3A6FD0 1px, transparent 1.4px), radial-gradient(#6A6F79 1px, transparent 1.3px), radial-gradient(#4A4E57 1px, transparent 1.5px); "
         "background-size: 61px 73px, 43px 37px, 29px 53px; background-position: 7px 11px, 23px 31px, 3px 19px; color: #F4F3EF; font-family: Archivo, sans-serif; font-size: 15px;")
def sleeve(plates, x, cy, big, flip=False, k=1.0):
    """Plates from the collar outward, starting at x."""
    s = ''; cur = x
    for p in plates:
        c, h, w = PL[p]; hh = big * h; w = w * k
        xx = cur - w if flip else cur
        s += f'<rect x="{xx:.1f}" y="{cy-hh/2:.1f}" width="{w:.1f}" height="{hh:.1f}" rx="{5*k:.1f}" fill="{c}"></rect>'
        s += f'<rect x="{xx+w*.28:.1f}" y="{cy-hh/2+6*k:.1f}" width="{w*.14:.1f}" height="{hh-12*k:.1f}" rx="1.5" fill="#000" opacity=".18"></rect>'
        cur += -(w + 3*k) if flip else w + 3*k
    return s, cur
def h_a(t, s=20): return f'<h2 style="margin: 0; font-size: {s}px; font-weight: 800; font-stretch: 118%; line-height: 1.15">{t}</h2>'
A_PANEL = 'background: #17191D; border-radius: 10px;'
def a_nav(x): return nav(x, 'background: #17191D; padding: 4px 8px 14px;', YEL, '#B4B8C0')
def a_btn(t): return f'<button type="button" style="width: 100%; min-height: 60px; border: 0; border-radius: 10px; background: {YEL}; color: #17191D; font-size: 19px; font-weight: 800; font-stretch: 112%">{t}</button>'

pl, end = sleeve([25, 10], 128, 100, 172, k=1.5)
hero = f'''<svg width="360" height="200" viewBox="0 0 360 200" role="img" aria-label="Een stang met per kant een schijf van 25 en een van 10 kilo" style="display: block">
<rect x="-10" y="94" width="126" height="12" fill="{STEEL}"></rect><rect x="112" y="80" width="14" height="40" rx="3" fill="#D5D8DD"></rect>
<rect x="124" y="89" width="250" height="22" fill="#C3C7CE"></rect><rect x="124" y="94" width="250" height="4" fill="#fff" opacity=".45"></rect>{pl}
<text x="{end+16:.0f}" y="66" fill="#F4F3EF" font-size="36" font-weight="900" font-stretch="125%" font-family="Archivo">90 kg</text>
<text x="{end+17:.0f}" y="142" fill="#D3D6DB" font-size="14" font-family="Archivo">je zwaarste set</text></svg>'''
week = ''
for i, (d, n, c, on) in enumerate([('ma', 'Pull', BLUE, 1), ('di', 'Benen', GRN, 1), ('do', 'Push', RED, 0), ('za', 'Boven', YEL, 0)]):
    x = 66 + i*68
    look = f'fill="{c}"' if on else f'fill="#17191D" stroke="{c}" stroke-width="2.5" stroke-dasharray="5 4"'
    week += f'<rect x="{x}" y="6" width="26" height="76" rx="6" {look}></rect><text x="{x+13}" y="104" text-anchor="middle" fill="#F4F3EF" font-size="14" font-weight="700" font-family="Archivo">{n}</text><text x="{x+13}" y="121" text-anchor="middle" fill="#B4B8C0" font-size="13" font-family="Archivo">{d}</text>'
def disc(c): return f'<svg width="34" height="34" viewBox="0 0 34 34" aria-hidden="true"><circle cx="17" cy="17" r="16" fill="{c}"></circle><circle cx="17" cy="17" r="10.5" fill="none" stroke="#000" stroke-opacity=".2" stroke-width="2"></circle><circle cx="17" cy="17" r="4" fill="#17191D"></circle></svg>'
def a_row(c, t, v): return f'<div style="display: flex; align-items: center; gap: 12px; min-height: 46px">{disc(c)}<span style="flex: 1; color: #D3D6DB">{t}</span><b style="font-size: 17px; font-weight: 800; font-stretch: 108%">{v}</b></div>'
page('Main.dc.html', 'Schijven, Start', AF, AROOT, f'''
<div style="padding: 40px 20px 0"><p style="margin: 0; color: #D3D6DB">Goedenavond, vandaag doe je</p>
<h1 style="margin: 2px 0 0; font-size: 72px; line-height: .95; font-weight: 900; font-stretch: 125%; letter-spacing: -2px">Push</h1></div>
{hero}
<div style="padding: 0 20px 18px">{a_btn('Start workout')}<p style="margin: 10px 0 0; color: #D3D6DB; text-align: center">5 oefeningen, ongeveer 55 minuten</p></div>
<section style="{A_PANEL} margin: 0 12px; padding: 14px 8px 8px"><div style="padding: 0 8px 8px">{h_a('Je week op de stang')}</div>
<svg width="320" height="126" viewBox="0 0 320 126" role="img" aria-label="Twee van de vier trainingen gedaan"><rect x="0" y="39" width="320" height="10" fill="#C3C7CE"></rect><rect x="44" y="26" width="10" height="36" rx="2" fill="#D5D8DD"></rect>{week}</svg></section>
<section style="padding: 8px 20px 0">{a_row(YEL, 'Bench Press, laatste record', '87,5 × 5')}</section>
{a_nav('Start')}''', YEL)

def a_set(n, kg, reps, state):
    done = state == 'done'
    box = f'background: {GRN}; color: #0F1512; border: 0' if done else 'background: transparent; color: #F4F3EF; border: 2px solid #7C818B'
    return (f'<div style="display: flex; align-items: center; min-height: 60px; gap: 12px; color: {"#B4B8C0" if done else "#F4F3EF"}"><span style="width: 18px; font-weight: 700">{n}</span>'
            f'<b style="flex: 1; font-size: 22px; font-weight: 800; font-stretch: 112%">{kg} kg</b><b style="font-size: 22px; font-weight: 800; font-stretch: 112%">× {reps}</b>'
            f'<button type="button" aria-label="Set {n} afvinken" style="width: 48px; height: 48px; border-radius: 24px; display: flex; align-items: center; justify-content: center; {box}">{icon(CHECK, 26, 3) if done else ""}</button></div>')
r, re_ = sleeve([25, 10], 226, 74, 124); l, le = sleeve([25, 10], 134, 74, 124, True)
bar = f'''<svg width="360" height="148" viewBox="0 0 360 148" role="img" aria-label="Links en rechts 25 en 10 kilo" style="display: block"><rect x="0" y="66" width="360" height="16" fill="#C3C7CE"></rect><rect x="146" y="70" width="68" height="8" fill="#8E939C"></rect><rect x="0" y="69" width="360" height="3" fill="#fff" opacity=".4"></rect>
<rect x="137" y="56" width="10" height="36" rx="2" fill="#D5D8DD"></rect><rect x="213" y="56" width="10" height="36" rx="2" fill="#D5D8DD"></rect>{l}{r}</svg>'''
page('SchijvenWorkout.dc.html', 'Schijven, Workout', AF, AROOT, f'''
<header style="padding: 36px 20px 0; display: flex; align-items: center; justify-content: space-between"><span style="color: #D3D6DB">Push, oefening 1 van 5</span><b style="font-weight: 700">18:42</b></header>
<div style="padding: 6px 20px 0"><h1 style="margin: 0; font-size: 30px; line-height: 1.05; font-weight: 900; font-stretch: 118%">Barbell Bench Press</h1></div>
<div style="padding: 18px 20px 2px; display: flex; align-items: baseline; justify-content: space-between"><span style="font-size: 64px; line-height: 1; font-weight: 900; font-stretch: 125%; letter-spacing: -2px">90 kg</span><span style="font-size: 34px; font-weight: 800; font-stretch: 118%">× 5</span></div>
{bar}
<p style="margin: 0; padding: 0 20px 14px; text-align: center; color: #D3D6DB">Per kant <b style="color: #FF8A80">25</b> en <b style="color: #6FD79C">10</b>, stang 20 kg</p>
<section style="{A_PANEL} margin: 0 12px; padding: 4px 14px">{a_set(1, '80', 8, 'done')}{a_set(2, '85', 6, 'done')}{a_set(3, '90', 5, 'now')}</section>
<p style="margin: 0; padding: 10px 20px 0; color: #D3D6DB">Vorige keer: 87,5 kg × 5</p>
<div style="margin-top: auto; background: #17191D; padding: 14px 20px 24px; display: flex; align-items: center; gap: 16px"><div><span style="color: #B4B8C0; font-size: 14px">Rust</span><div style="font-size: 32px; line-height: 1; font-weight: 900; font-stretch: 118%">1:24</div></div><div style="flex: 1">{a_btn('Set 3 klaar')}</div></div>''', YEL)

months = [('jul', 88), ('aug', 91), ('sep', 94), ('okt', 97.5), ('nov', 102), ('dec', 105)]
ps = ''
for i, (m, v) in enumerate(months):
    hh = 50 + (v-88)/17*98; x = 14 + i*52; last = i == 5
    ps += (f'<rect x="{x}" y="{160-hh:.0f}" width="36" height="{hh:.0f}" rx="7" fill="{RED if last else BLUE}"></rect><rect x="{x+9}" y="{168-hh:.0f}" width="5" height="{hh-16:.0f}" rx="2" fill="#000" opacity=".18"></rect>'
           f'<text x="{x+18}" y="184" text-anchor="middle" fill="#D3D6DB" font-size="13" font-family="Archivo">{m}</text>')
def a_mus(n, v, p):
    s, e = sleeve([p]*(v//2), 6, 17, 30/PL[p][1], k=13/PL[p][2])
    return f'<div style="display: flex; align-items: center; gap: 10px; min-height: 40px"><span style="width: 88px">{n}</span><svg width="180" height="34" viewBox="0 0 180 34" aria-hidden="true"><rect x="0" y="14" width="180" height="6" fill="#7C818B"></rect>{s}</svg><b style="flex: 1; text-align: right; font-weight: 800; font-size: 17px">{v}</b></div>'
page('SchijvenVoortgang.dc.html', 'Schijven, Voortgang', AF, AROOT, f'''
<div style="padding: 40px 20px 0"><h1 style="margin: 0; font-size: 36px; line-height: 1; font-weight: 900; font-stretch: 122%">Voortgang</h1></div>
<section style="padding: 22px 20px 0"><div style="display: flex; align-items: flex-end; justify-content: space-between"><div><p style="margin: 0; color: #D3D6DB">Bench Press, geschatte 1RM</p><div style="font-size: 52px; line-height: 1.05; font-weight: 900; font-stretch: 125%; letter-spacing: -1.5px">105 kg</div></div><p style="margin: 0 0 8px; color: #6FD79C; font-weight: 700">+17 kg</p></div>
<svg width="320" height="192" viewBox="0 0 320 192" role="img" aria-label="Van 88 kilo in juli naar 105 kilo in december"><rect x="0" y="160" width="320" height="6" fill="#C3C7CE"></rect>{ps}</svg></section>
<section style="{A_PANEL} margin: 16px 12px 0; padding: 16px 14px 10px">{h_a('Sets deze week')}
<p style="margin: 2px 0 6px; color: #B4B8C0; font-size: 13px">Elke schijf telt voor 2 sets</p>
{a_mus('Borst', 14, 25)}{a_mus('Rug', 16, 20)}{a_mus('Benen', 12, 10)}{a_mus('Schouders', 8, 15)}{a_mus('Buik', 4, 5)}</section>
{a_nav('Voortgang')}''', YEL)

# ---------------------------------------------------------------- B: Schrift
BF = font('family=Caveat:wght@600;700&family=Familjen+Grotesk:wght@400;500;600;700')
INK, PEN, PENCIL, GREY = '#1B2559', '#2440C4', '#C92A1E', '#4C5678'
BROOT = (f"background-color: #F7FAFC; background-image: linear-gradient(#D5E2EE 1px, transparent 1px), linear-gradient(90deg, #D5E2EE 1px, transparent 1px); background-size: 20px 20px; color: {INK}; font-family: 'Familjen Grotesk', sans-serif; font-size: 15px;")
def hand(t, s=30, c=PEN, x=''): return f'<span style="font-family: Caveat, cursive; font-weight: 700; font-size: {s}px; line-height: 1; color: {c}; {x}">{t}</span>'
def turf(n, c=PEN):
    s = ''; x = 4
    for i in range(n):
        if i % 5 == 4: s += f'<path d="M{x-29} 22 L{x-3} 7"></path>'; x += 9
        else: s += f'<path d="M{x} 5 q1.5 9 {-1 if i%2 else 1} 19"></path>'; x += 7
    return f'<svg width="{x+4}" height="29" viewBox="0 0 {x+4} 29" fill="none" stroke="{c}" stroke-width="2.4" stroke-linecap="round" aria-hidden="true">{s}</svg>'
def b_nav(active):
    items = ''
    for k, d in ICON.items():
        a = k == active
        look = f'background: {INK}; color: #fff; padding-bottom: 14px; margin-top: 0' if a else f'background: #DCE7F1; color: {INK}; padding-bottom: 8px; margin-top: 8px'
        items += f'<a href="#" style="flex: 1; min-height: 58px; box-sizing: border-box; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 2px; text-decoration: none; font-size: 13px; font-weight: 600; border-radius: 10px 10px 0 0; {look}">{icon(d, 22)}<span>{k}</span></a>'
    return f'<nav aria-label="Hoofdmenu" style="margin-top: auto; flex-shrink: 0; display: flex; gap: 4px; padding: 0 10px; border-bottom: 10px solid {INK}">{items}</nav>'
def b_btn(t): return f'<button type="button" style="width: 100%; min-height: 58px; border: 0; border-radius: 6px; background: {PEN}; color: #fff; font-size: 18px; font-weight: 700">{t}</button>'
CIRC = lambda w, h: f'<svg width="{w}" height="{h}" viewBox="0 0 100 50" preserveAspectRatio="none" fill="none" stroke="{PENCIL}" stroke-width="2.5" stroke-linecap="round" aria-hidden="true" style="position: absolute; inset: 0"><path vector-effect="non-scaling-stroke" d="M22 7 C50 -1 97 4 97 25 C97 46 60 49 40 48 C12 47 2 38 3 24 C4 10 30 3 66 5"></path></svg>'
def circled(t, w, h, s): return f'<span style="position: relative; display: inline-flex; width: {w}px; height: {h}px; align-items: center; justify-content: center">{CIRC(w, h)}{hand(t, s)}</span>'
def plan(n, t, v): return f'<li style="display: flex; align-items: center; gap: 10px; height: 40px"><span style="flex: 1; font-size: 16px; font-weight: 500">{t}</span>{hand(v, 25)}</li>'
days = ''
for d, n, on in [('ma', 'Pull', 1), ('di', 'Benen', 1), ('wo', '', 0), ('do', 'Push', 2), ('vr', '', 0), ('za', 'Boven', 0), ('zo', '', 0)]:
    mark = f'<svg width="32" height="32" viewBox="0 0 32 32" fill="none" stroke="{PEN}" stroke-width="3" stroke-linecap="round" aria-label="gedaan" role="img"><path d="M6 7 C13 13 20 20 26 27"></path><path d="M26 5 C19 13 12 20 5 26"></path></svg>' if on == 1 else ''
    bd = f'2.5px solid {PENCIL}' if on == 2 else '1.5px solid #8FA3BC'
    days += f'<div style="flex: 1; display: flex; flex-direction: column; align-items: center; gap: 3px"><span style="font-size: 13px; color: {GREY}">{d}</span><div style="width: 40px; height: 40px; box-sizing: border-box; border: {bd}; background: #fff; display: flex; align-items: center; justify-content: center">{mark}</div><span style="font-size: 13px; font-weight: 600; min-height: 18px">{n}</span></div>'
page('SchriftStart.dc.html', 'Schrift, Start', BF, BROOT, f'''
<div style="padding: 38px 20px 0; display: flex; justify-content: space-between; align-items: baseline"><span style="font-size: 16px">Goedenavond</span>{hand('do 17 dec', 25)}</div>
<div style="padding: 8px 20px 0"><h1 style="margin: 0; font-size: 58px; line-height: 1; font-weight: 700; letter-spacing: -2px">Push</h1>
<svg width="140" height="12" viewBox="0 0 140 12" fill="none" stroke="{PENCIL}" stroke-width="3" stroke-linecap="round" aria-hidden="true"><path d="M3 7 C30 2 50 10 78 6 S120 4 137 7"></path></svg></div>
<ul style="margin: 6px 0 0; padding: 0 20px; list-style: none">{plan(1, 'Barbell Bench Press', '90 × 5')}{plan(2, 'Shoulder Press', '50 × 8')}{plan(3, 'Incline Dumbbell Press', '30 × 10')}{plan(4, 'Triceps Pushdown', '35 × 12')}{plan(5, 'Side Lateral Raise', '12 × 15')}</ul>
<div style="padding: 14px 20px 0">{b_btn('Start workout')}</div>
<section style="padding: 24px 12px 0"><h2 style="margin: 0 8px 8px; font-size: 19px; font-weight: 700">Deze week</h2><div style="display: flex">{days}</div></section>
<section style="padding: 16px 20px 0; display: flex; align-items: center; justify-content: space-between"><div><h2 style="margin: 0; font-size: 19px; font-weight: 700">Laatste record</h2><span style="color: {GREY}">Bench Press, 10 dec</span></div>{circled('87,5 × 5', 128, 56, 32)}</section>
{b_nav('Start')}''', PEN)

def b_set(n, prev, kg, reps, state):
    done = state == 'done'; now = state == 'now'
    chk = f'<svg width="34" height="34" viewBox="0 0 34 34" fill="none" stroke="{PEN}" stroke-width="4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 18 C9 21 11 25 13 28 C17 17 23 9 31 3"></path></svg>' if done else ''
    val = lambda v: hand(v, 34) if not now else hand(v, 34, '#7384B8')
    return (f'<div style="display: grid; grid-template-columns: 34px 1fr 64px 52px 52px; align-items: center; height: 60px; border-top: 1.5px solid #8FA3BC; background: {"#FFF6C9" if now else "#fff"}"><span style="text-align: center; font-weight: 700">{n}</span><span style="color: {GREY}">{prev}</span>{val(kg)}{val(reps)}'
            f'<button type="button" aria-label="Set {n} afvinken" style="width: 44px; height: 44px; padding: 0; background: #fff; border: 2px solid {INK}; border-radius: 3px; display: flex; align-items: center; justify-content: center">{chk}</button></div>')
page('SchriftWorkout.dc.html', 'Schrift, Workout', BF, BROOT, f'''
<header style="padding: 38px 20px 0; display: flex; justify-content: space-between; align-items: baseline"><span>Push, oefening 1 van 5</span><b>18:42</b></header>
<div style="padding: 12px 20px 16px"><h1 style="margin: 0; font-size: 33px; line-height: 1.05; font-weight: 700; letter-spacing: -.8px">Barbell Bench Press</h1></div>
<section style="margin: 0 12px; border: 1.5px solid #8FA3BC; border-top: 0; background: #fff"><div style="display: grid; grid-template-columns: 34px 1fr 64px 52px 52px; align-items: center; height: 34px; border-top: 1.5px solid #8FA3BC; font-size: 14px; color: {GREY}"><span style="text-align: center">Set</span><span>Vorige</span><span>Kg</span><span>Keer</span><span></span></div>
{b_set(1, '77,5 × 8', '80', '8', 'done')}{b_set(2, '82,5 × 6', '85', '6', 'done')}{b_set(3, '87,5 × 5', '90', '5', 'now')}</section>
<div style="padding: 4px 12px 0"><button type="button" style="min-height: 48px; border: 0; background: transparent; color: {PEN}; font-weight: 700; font-size: 16px; padding: 0 8px">Set toevoegen</button></div>
<section style="margin: 10px 20px 0; position: relative; background: #FFE98A; padding: 14px 16px 16px; transform: rotate(-1.2deg)"><b style="font-size: 15px">Notitie van vorige keer</b><div style="margin-top: 4px">{hand('Ellebogen iets dichter, laatste herhaling was zwaar.', 25, INK, 'line-height: 1.05')}</div></section>
<div style="padding: 24px 20px 0; display: flex; justify-content: space-between; align-items: center"><span style="color: {GREY}">Hierna</span><b style="font-size: 16px">Shoulder Press</b></div>
<div style="margin-top: auto; background: {INK}; color: #fff; padding: 16px 20px 24px; display: flex; align-items: center; gap: 18px"><div><span style="font-size: 14px">Rust</span><div>{hand('1:24', 42, '#fff')}</div></div><div style="flex: 1"><button type="button" style="width: 100%; min-height: 58px; border: 0; border-radius: 6px; background: #FFE98A; color: {INK}; font-size: 18px; font-weight: 700">Set 3 klaar</button></div></div>''', PEN)

pts = [(24, 150), (78, 132), (132, 113), (186, 92), (240, 64), (292, 44)]
dots = ''.join(f'<path d="M{x-5} {y-5} l10 10 M{x+5} {y-5} l-10 10"></path>' for x, y in pts)
labs = ''.join(f'<text x="{x}" y="196" text-anchor="middle" font-size="13" fill="{GREY}" font-family="Familjen Grotesk">{m}</text>' for (x, _), (m, _) in zip(pts, months))
def b_mus(n, v): return f'<div style="display: flex; align-items: center; gap: 10px; height: 40px"><span style="width: 88px; font-size: 16px; font-weight: 500">{n}</span><span style="flex: 1; display: flex">{turf(v)}</span>{hand(v, 28)}</div>'
page('SchriftVoortgang.dc.html', 'Schrift, Voortgang', BF, BROOT, f'''
<div style="padding: 38px 20px 0"><h1 style="margin: 0; font-size: 38px; line-height: 1; font-weight: 700; letter-spacing: -1px">Voortgang</h1></div>
<section style="padding: 22px 20px 0"><h2 style="margin: 0; font-size: 19px; font-weight: 700">Bench Press</h2><span style="color: {GREY}">Geschatte 1RM, van 88 naar 105 kg</span>
<div style="position: relative; margin-top: 4px"><svg width="320" height="204" viewBox="0 0 320 204" role="img" aria-label="Van 88 kilo in juli naar 105 kilo in december" style="display: block"><path d="M4 6 V176 H318" fill="none" stroke="{INK}" stroke-width="2"></path>
<path d="M24 150 C42 146 60 138 78 132 S114 120 132 113 S168 100 186 92 S222 74 240 64 S276 50 292 44" fill="none" stroke="{PEN}" stroke-width="3" stroke-linecap="round"></path><g stroke="{PEN}" stroke-width="3" stroke-linecap="round">{dots}</g>
<path d="M276 34 C288 24 312 30 311 46 C310 62 284 66 275 54 C268 44 278 30 296 28" fill="none" stroke="{PENCIL}" stroke-width="3" stroke-linecap="round"></path>{labs}</svg><span style="position: absolute; left: 168px; top: 8px">{hand('105 kg!', 36, PENCIL)}</span></div></section>
<section style="padding: 20px 20px 0"><h2 style="margin: 0 0 6px; font-size: 19px; font-weight: 700">Sets deze week</h2>{b_mus('Borst', 14)}{b_mus('Rug', 16)}{b_mus('Benen', 12)}{b_mus('Schouders', 8)}{b_mus('Buik', 4)}</section>
{b_nav('Voortgang')}''', PEN)

# ---------------------------------------------------------------- C: Lichaam
CF = font('family=Bricolage+Grotesque:opsz,wght@12..96,400..800')
CBG, CMID, REST, HOT, WARM, PALE, CTXT = '#2B1530', '#3D2143', '#66406B', '#FF6B4A', '#FFA36B', '#F9DCCB', '#DDBFD2'
FRONT = {
 'neck': 'M100 50 L109 48 L112 63 L133 71 L100 76 Z',
 'schouders': 'M133 72 C150 72 161 86 160 105 C156 112 150 114 147 110 C146 96 140 84 126 76 Z',
 'borst': 'M101.500 79 C112 75 126 76 134 83 C142 92 145 104 143 111 C134 124 114 126 101.500 118 Z',
 'biceps': 'M147 114 C152 118 158 115 161 109 C168 122 171 140 168 155 C162 161 154 159 151 153 C147 142 145 126 147 114 Z',
 'onderarmen': 'M151 158 C156 163 163 163 168 159 C176 176 181 196 181 213 C178 217 173 217 170 214 C161 198 152 180 151 158 Z',
 'hand': 'M171 218 C175 220 180 220 182 217 C188 228 187 240 181 248 C175 245 171 234 171 218 Z',
 'buik': 'M101.500 122 C110 126 118 125 123 122 C125 144 124 170 120 189 C114 200 107 205 101.500 207 Z',
 'zij': 'M126 122 C134 121 140 117 142 114 C142 136 134 152 136 172 C137 182 138 188 139 194 L124 199 C128 176 128 146 126 122 Z',
 'quadriceps': 'M102 212 C112 208 130 202 140 198 C149 222 149 262 139 296 C131 302 120 302 115 296 C107 268 102 240 102 212 Z',
 'knie': 'M117 304 C124 307 132 307 138 303 C140 308 139 312 137 314 C131 317 123 317 117 314 Z',
 'kuiten': 'M115 319 C124 321 134 320 140 315 C147 334 144 360 135 390 L121 390 C116 366 111 342 115 319 Z',
 'voet': 'M120 394 L136 394 C140 404 147 410 145 415 L120 415 Z',
}
BACK = dict(FRONT)
for k in ('neck', 'borst', 'buik', 'zij', 'quadriceps', 'knie'): BACK.pop(k)
BACK.update({
 'bovenrug': 'M101 50 L109 48 L112 63 L133 72 C122 84 111 100 101 126 Z',
 'lats': 'M103 128 C112 104 124 88 136 84 C143 94 146 106 144 113 C143 136 134 152 131 168 C118 162 108 148 103 128 Z',
 'onderrug': 'M101 136 C108 154 118 166 131 172 L134 191 L101 201 Z',
 'bilspieren': 'M101.500 206 C114 198 130 194 140 198 C148 214 146 234 138 244 C124 250 108 248 102 240 Z',
 'hamstrings': 'M103 250 C114 254 128 253 140 248 C146 268 144 288 138 306 C130 312 121 312 115 306 C108 288 104 268 103 250 Z',
})
def body(parts, col, dx=0):
    half = ''.join(f'<path d="{d}" fill="{col.get(k, REST)}"></path>' for k, d in parts.items())
    lines = f'<path d="M103 142 H122 M103 160 H122 M103 178 H120" stroke="{CBG}" stroke-width="2.5"></path>' if 'buik' in parts else ''
    return f'<g transform="translate({dx} 0)"><ellipse cx="100" cy="27" rx="16" ry="20" fill="{REST}"></ellipse>{half}{lines}<g transform="translate(200 0) scale(-1 1)">{half}{lines}</g></g>'
CROOT = f"background: {CBG}; color: #FFF3EC; font-family: 'Bricolage Grotesque', sans-serif; font-size: 15px;"
def c_nav(x): return nav(x, f'margin-left: 12px; margin-right: 12px; margin-bottom: 14px; background: {CMID}; border-radius: 30px; padding: 4px 8px;', '#FFB08A', CTXT)
def c_btn(t): return f'<button type="button" style="width: 100%; min-height: 62px; border: 0; border-radius: 31px; background: {HOT}; color: #2B1530; font-size: 19px; font-weight: 700">{t}</button>'
def key(c, t): return f'<span style="display: flex; align-items: center; gap: 7px"><span style="width: 14px; height: 14px; border-radius: 7px; background: {c}"></span>{t}</span>'
page('LichaamStart.dc.html', 'Lichaam, Start', CF, CROOT, f'''
<svg width="238" height="520" viewBox="16 0 168 367" preserveAspectRatio="xMidYMin meet" role="img" aria-label="Borst, schouders en armen zijn vandaag aan de beurt" style="position: absolute; left: 118px; top: 40px">{body(FRONT, {'borst': HOT, 'schouders': HOT, 'biceps': WARM})}</svg>
<div style="position: relative; padding: 40px 20px 0"><p style="margin: 0; color: {CTXT}">Goedenavond</p><h1 style="margin: 0; font-size: 60px; line-height: 1; font-weight: 800; letter-spacing: -2.5px">Push</h1></div>
<div style="position: relative; padding: 24px 0 0 20px; width: 118px; display: flex; flex-direction: column; gap: 18px">
<div><b style="font-size: 32px; line-height: 1; font-weight: 700">5</b><div style="color: {CTXT}">oefeningen</div></div><div><b style="font-size: 32px; line-height: 1; font-weight: 700">55</b><div style="color: {CTXT}">minuten</div></div>
<div style="display: flex; flex-direction: column; gap: 8px; margin-top: 4px">{key(HOT, 'Vandaag')}{key(WARM, 'Doet mee')}{key(REST, 'Rust')}</div></div>
<div style="position: relative; margin-top: auto; background: {CBG}; border-radius: 34px 34px 0 0; padding: 22px 20px 14px"><div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 16px"><div><h2 style="margin: 0; font-size: 20px; font-weight: 700">Alles hersteld voor Push</h2><span style="color: {CTXT}">Je benen rusten nog tot morgen</span></div></div>{c_btn('Start workout')}
<div style="display: flex; justify-content: space-between; align-items: center; padding-top: 18px"><span style="color: {CTXT}">Deze week</span><span style="display: flex; gap: 6px" role="img" aria-label="Twee van de vier trainingen gedaan"><i style="width: 40px; height: 12px; border-radius: 6px; background: {HOT}"></i><i style="width: 40px; height: 12px; border-radius: 6px; background: {HOT}"></i><i style="width: 40px; height: 12px; border-radius: 6px; background: {REST}"></i><i style="width: 40px; height: 12px; border-radius: 6px; background: {REST}"></i></span><b>2 van 4</b></div></div>
<div style="position: relative; display: flex; flex-direction: column">{c_nav('Start')}</div>''', '#FFB08A')

def c_set(n, kg, reps, state):
    done = state == 'done'; now = state == 'now'
    bg = HOT if done else (CMID if now else 'transparent'); fg = '#2B1530' if done else '#FFF3EC'
    btn = 'border: 0; background: #2B1530; color: #FFB08A' if done else 'border: 2.5px solid #FFB08A; background: transparent; color: #FFB08A'
    return (f'<div style="display: flex; align-items: center; gap: 12px; min-height: 64px; padding: 0 8px 0 20px; border-radius: 32px; background: {bg}; color: {fg}"><span style="width: 44px; font-size: 14px">Set {n}</span><b style="flex: 1; font-size: 25px; font-weight: 700; letter-spacing: -.5px">{kg} kg × {reps}</b>'
            f'<button type="button" aria-label="Set {n} afvinken" style="width: 48px; height: 48px; border-radius: 24px; padding: 0; display: flex; align-items: center; justify-content: center; {btn}">{icon(CHECK, 26, 3) if done else ""}</button></div>')
page('LichaamWorkout.dc.html', 'Lichaam, Workout', CF, CROOT, f'''
<svg width="360" height="306" viewBox="32 44 136 115.600" preserveAspectRatio="xMidYMin slice" role="img" aria-label="Je borst, voor twee derde gevuld" style="display: block; flex-shrink: 0"><defs><linearGradient id="fill" x1="0" y1="1" x2="0" y2="0"><stop offset=".62" stop-color="{HOT}"></stop><stop offset=".64" stop-color="#A24B5B"></stop></linearGradient></defs>{body(FRONT, {'borst': 'url(#fill)', 'schouders': '#85495F'})}</svg>
<header style="position: absolute; left: 20px; right: 20px; top: 36px; display: flex; justify-content: space-between"><span>1 van 5</span><b>18:42</b></header>
<div style="position: relative; margin-top: -34px; background: {CBG}; border-radius: 34px 34px 0 0; padding: 22px 16px 0; flex: 1; display: flex; flex-direction: column">
<div style="padding: 0 6px"><h1 style="margin: 0; font-size: 31px; line-height: 1.02; font-weight: 800; letter-spacing: -1px">Barbell Bench Press</h1><p style="margin: 6px 0 16px; color: {CTXT}">Vorige keer 87,5 kg × 5. Nog één set en je borst is klaar.</p></div>
<div style="display: flex; flex-direction: column; gap: 8px">{c_set(1, '80', 8, 'done')}{c_set(2, '85', 6, 'done')}{c_set(3, '90', 5, 'now')}</div>
<div style="margin-top: auto; padding: 14px 4px 24px; display: flex; align-items: center; gap: 18px"><div><span style="color: {CTXT}; font-size: 14px">Rust</span><div style="font-size: 34px; line-height: 1; font-weight: 700">1:24</div></div><div style="flex: 1">{c_btn('Set 3 klaar')}</div></div></div>''', '#FFB08A')

T = {16: '#FF6B4A', 14: '#FF7F5C', 12: '#F08A72', 8: '#C4707A', 4: '#94567A'}
def lead(x1, y1, x2, y2, tx, name, v, anchor, ty=None):
    ty = y2 if ty is None else ty
    return f'<path d="M{x1} {y1} L{x2} {y2}" stroke="{PALE}" stroke-width="1.5"></path><circle cx="{x1}" cy="{y1}" r="3.500" fill="{PALE}"></circle><text x="{tx}" y="{ty-3}" text-anchor="{anchor}" fill="#FFF3EC" font-size="26" font-weight="700" font-family="Bricolage Grotesque">{v}</text><text x="{tx}" y="{ty+13}" text-anchor="{anchor}" fill="{CTXT}" font-size="13" font-family="Bricolage Grotesque">{name}</text>'
S = .80
def lp(px, py, off): return off + px*S, 8 + py*S
f1 = 10; f2 = 170
x, y = lp(82, 100, f1); L = lead(round(x), round(y), 42, 58, 4, 'borst', 14, 'start')
x, y = lp(92, 160, f1); L += lead(round(x), round(y), 38, 214, 4, 'buik', 4, 'start')
x, y = lp(152, 92, f1); L += lead(round(x), round(y), 158, 48, 180, 'schouders', 8, 'middle', 26)
x, y = lp(126, 120, f2); L += lead(round(x), round(y), 326, 62, 356, 'rug', 16, 'end')
x, y = lp(126, 275, f2); L += lead(round(x), round(y), 314, 258, 356, 'benen', 12, 'end')
line = 'M8 82 C28 80 50 74 68 70 S108 60 128 56 S168 46 188 40 S230 22 248 16'
page('LichaamVoortgang.dc.html', 'Lichaam, Voortgang', CF, CROOT, f'''
<div style="padding: 40px 20px 0"><h1 style="margin: 0; font-size: 40px; line-height: 1; font-weight: 800; letter-spacing: -1.500px">Voortgang</h1><p style="margin: 6px 0 0; color: {CTXT}">Je sets van deze week. Hoe feller, hoe meer.</p></div>
<svg width="360" height="352" viewBox="0 0 360 352" role="img" aria-label="Rug 16, borst 14, benen 12, schouders 8 en buik 4 sets" style="display: block; margin-top: 10px; flex-shrink: 0"><g transform="translate({f1} 8) scale({S})">{body(FRONT, {'borst': T[14], 'buik': T[4], 'schouders': T[8], 'biceps': T[8], 'quadriceps': T[12], 'kuiten': T[4]})}</g><g transform="translate({f2} 8) scale({S})">{body(BACK, {'bovenrug': T[16], 'lats': T[16], 'onderrug': T[4], 'schouders': T[8], 'biceps': T[8], 'hamstrings': T[12], 'bilspieren': T[12], 'kuiten': T[4]})}</g>{L}</svg>
<section style="margin: 14px 12px 0; background: {CMID}; border-radius: 28px; padding: 18px 20px 16px"><div style="display: flex; justify-content: space-between; align-items: flex-end"><div><h2 style="margin: 0; font-size: 18px; font-weight: 700">Bench Press</h2><span style="color: {CTXT}">Geschatte 1RM</span></div><b style="font-size: 36px; line-height: 1; font-weight: 800; letter-spacing: -1px">105 kg</b></div>
<svg width="296" height="96" viewBox="0 0 258 92" preserveAspectRatio="none" role="img" aria-label="Van 88 kilo in juli naar 105 kilo in december" style="display: block; margin-top: 8px"><path d="{line} V92 H8 Z" fill="#8C4560"></path><path d="{line}" fill="none" stroke="{HOT}" stroke-width="5" stroke-linecap="round"></path></svg>
<div style="display: flex; justify-content: space-between; color: {CTXT}; font-size: 13px; padding-top: 6px"><span>juli, 88 kg</span><span>nu, 17 kg meer</span></div></section>
<div style="margin-top: auto; display: flex; flex-direction: column">{c_nav('Voortgang')}</div>''', '#FFB08A')

# ---------------------------------------------------------------- D: Affiche
DF = font('family=Big+Shoulders:opsz,wght@10..72,700..900&family=Instrument+Sans:wght@400;500;600;700')
DI, TOM, COB, SUN, PNK = '#1D1147', '#FF6B45', '#2B45F0', '#FFCF2D', '#FFB0DC'
DROOT = f"background: {DI}; color: {DI}; font-family: 'Instrument Sans', sans-serif; font-size: 15px;"
BIG = "font-family: 'Big Shoulders', sans-serif; font-weight: 900;"
def d_nav(x, bg=DI, on=SUN, off='#D6CFF2'): return nav(x, f'background: {bg}; padding: 6px 8px 14px;', on, off)
def band(c, fg, name, day, right): return f'<div style="background: {c}; color: {fg}; height: 58px; padding: 0 20px; display: flex; align-items: center; gap: 12px; flex-shrink: 0"><span style="{BIG} font-size: 38px; line-height: 1; flex: 1">{name}</span><span style="font-weight: 600">{day}</span>{right}</div>'
ok = icon(CHECK, 26, 3.5)
page('AfficheStart.dc.html', 'Affiche, Start', DF, DROOT, f'''
<div style="background: {COB}; padding-top: 34px">{band(COB, '#fff', 'Pull', 'maandag', ok)}</div>{band(SUN, DI, 'Benen', 'dinsdag', ok)}
<section style="background: {TOM}; flex: 1; position: relative; overflow: hidden; padding: 20px; display: flex; flex-direction: column"><p style="margin: 0; font-size: 17px; font-weight: 600">Vandaag, donderdag</p>
<h1 style="margin: 6px 0 0 -6px; {BIG} font-size: 186px; line-height: .8; letter-spacing: -5px; white-space: nowrap">Push</h1>
<div style="display: flex; gap: 26px; margin-top: 26px"><div><span style="{BIG} font-size: 50px; line-height: .9; display: block">5</span>oefeningen</div><div><span style="{BIG} font-size: 50px; line-height: .9; display: block">55</span>minuten</div><div><span style="{BIG} font-size: 50px; line-height: .9; display: block">90</span>kg als top</div></div>
<p style="margin: 22px 0 0; font-size: 16px; line-height: 1.4; font-weight: 500">Bench Press, Shoulder Press, Incline Dumbbell Press, Triceps Pushdown, Side Lateral Raise</p>
<button type="button" style="margin-top: auto; min-height: 66px; border: 0; border-radius: 0; background: {DI}; color: #fff; font-size: 20px; font-weight: 700">Start workout</button></section>
{band(PNK, DI, 'Boven', 'zaterdag', '')}
{d_nav('Start').replace('margin-top: auto; ', '')}''', SUN)

def d_set(n, kg, reps, state):
    done = state == 'done'
    st = f'background: {DI}; color: #fff' if done else f'background: #fff; color: {DI}'
    return f'<div style="flex: 1; {st}; padding: 12px 12px 14px"><span style="display: flex; justify-content: space-between; align-items: center; height: 24px; font-weight: 600">Set {n}{icon(CHECK, 22, 3.5) if done else ""}</span><span style="{BIG} font-size: 46px; line-height: 1; display: block; margin-top: 4px">{kg}</span><span style="font-weight: 600">× {reps}</span></div>'
page('AfficheWorkout.dc.html', 'Affiche, Workout', DF, DROOT.replace(f'background: {DI}', f'background: {TOM}'), f'''
<header style="padding: 36px 20px 0; display: flex; justify-content: space-between; font-weight: 600"><span>Push, oefening 1 van 5</span><span>18:42</span></header>
<div style="padding: 10px 20px 0"><h1 style="margin: 0; {BIG} font-size: 46px; line-height: .92">Barbell Bench Press</h1></div>
<div style="padding: 0 20px; margin-top: 14px; display: flex; align-items: flex-end; gap: 10px"><span style="{BIG} font-size: 256px; line-height: .78; letter-spacing: -7px; margin-left: -6px">90</span><span style="padding-bottom: 4px"><span style="{BIG} font-size: 44px; line-height: 1; display: block">kg</span><span style="{BIG} font-size: 64px; line-height: .9; display: block; white-space: nowrap">× 5</span></span></div>
<p style="margin: 20px 20px 14px; font-size: 16px; font-weight: 500">Vorige keer 87,5 kg × 5</p>
<div style="display: flex; gap: 4px; padding: 0 20px">{d_set(1, 80, 8, 'done')}{d_set(2, 85, 6, 'done')}{d_set(3, 90, 5, 'now')}</div>
<div style="display: flex; justify-content: space-between; padding: 20px 20px 0; font-size: 16px"><span>Hierna</span><b style="font-weight: 700">Shoulder Press</b></div>
<div style="margin-top: auto; background: {DI}; color: #fff; position: relative; padding: 16px 20px 24px"><div aria-hidden="true" style="position: absolute; left: 0; top: 0; height: 8px; width: 62%; background: {SUN}"></div><div style="display: flex; align-items: center; gap: 18px; padding-top: 6px"><div><span>Rust</span><div style="{BIG} font-size: 52px; line-height: .9">1:24</div></div><button type="button" style="flex: 1; min-height: 66px; border: 0; background: {SUN}; color: {DI}; font-size: 20px; font-weight: 700">Set 3 klaar</button></div></div>''', DI)

cols = ''
for i, (m, v) in enumerate(months):
    hh = 60 + (v-88)/17*150; last = i == 5
    cols += f'<div style="flex: 1; height: {hh:.0f}px; background: {SUN if last else "#fff"}; color: {DI}; padding: 8px 0 0 7px; box-sizing: border-box"><span style="{BIG} font-size: 27px; line-height: 1; display: block">{str(round(v))}</span><span style="font-size: 13px; font-weight: 600">{m}</span></div>'
def d_mus(n, v, c): return f'<div style="flex: {v} 1 0; min-width: 0; background: {c}; padding: 8px 0 0 8px; box-sizing: border-box; overflow: hidden"><span style="{BIG} font-size: 40px; line-height: 1; display: block">{v}</span><span style="font-size: 14px; font-weight: 600">{n}</span></div>'
page('AfficheVoortgang.dc.html', 'Affiche, Voortgang', DF, DROOT.replace(f'background: {DI}', f'background: {COB}'), f'''
<div style="padding: 38px 20px 0; color: #fff"><h1 style="margin: 0; {BIG} font-size: 40px; line-height: 1">Voortgang</h1>
<div style="display: flex; align-items: flex-end; gap: 12px; margin-top: 12px"><span style="{BIG} font-size: 172px; line-height: .78; letter-spacing: -5px; margin-left: -4px">105</span><span style="font-size: 15px; font-weight: 600; line-height: 1.3; padding-bottom: 2px; white-space: nowrap">kg geschat<br>Bench Press<br>+17 sinds juli</span></div></div>
<div role="img" aria-label="Geschatte 1RM van 88 kilo in juli naar 105 kilo in december" style="display: flex; align-items: flex-end; gap: 4px; padding: 0 20px; margin-top: 16px; height: 212px">{cols}</div>
<section style="background: {PNK}; flex: 1; padding: 16px 20px 18px; display: flex; flex-direction: column; gap: 10px"><h2 style="margin: 0; font-size: 19px; font-weight: 700">54 sets deze week</h2><div style="display: flex; flex-direction: column; gap: 4px; flex: 1"><div style="flex: 1; display: flex; gap: 4px">{d_mus('Rug', 16, '#fff')}{d_mus('Borst', 14, TOM)}</div><div style="flex: 1; display: flex; gap: 4px">{d_mus('Benen', 12, SUN)}{d_mus('Schouders', 8, '#fff')}{d_mus('Buik', 4, TOM)}</div></div></section>
{d_nav('Voortgang').replace('margin-top: auto; ', '')}''', SUN)

# ---------------------------------------------------------------- canvas + sheet
names = ['1. Schijven', '2. Schrift', '3. Lichaam', '4. Affiche']
boards, notes, order = {}, {}, []
for i, (f, fo, b) in enumerate(sheets):
    row, col = divmod(i, 3)
    boards[f] = {'x': col*440, 'y': row*1240, 'w': W, 'h': H, 'title': ['Start', 'Workout', 'Voortgang'][col]}
    order.append(f)
    if col == 0: notes[f'stijl{row+1}'] = {'x': 0, 'y': row*1240-250, 'text': names[row], 'kind': 'title1', 'maxW': 1240}
json.dump({'v': 3, 'createdOnFiles': {'v': 1, 'at': '2026-12-21T23:14:00Z'}, 'title': 'FitLog: vier stijlen om uit te kiezen', 'launch': {'view': 'canvas'}, 'pages': [], 'boards': boards, 'order': order, 'notes': notes, 'designSystems': []},
          open(os.path.join(P, 'canvas.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
for r in range(4):
    part = sheets[r*3:r*3+3]
    open(os.path.join(OUT, f'sheet{r+1}.html'), 'w', encoding='utf-8').write('<!doctype html><meta charset="utf-8"><link rel="stylesheet" href="' + part[0][1] + '"><style>body{margin:0;display:flex;gap:20px;background:#888}button{font:inherit}</style>' + ''.join(b for _, _, b in part))
