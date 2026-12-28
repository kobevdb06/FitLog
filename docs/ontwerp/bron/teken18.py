# Round eighteen: choosing an exercise by looking at a body instead of reading two rows of words.
pre18 = f'Achttien{sfx}'

def bd18(k, name, html, h=800):
    NAMES18[k] = name
    pg(f'{pre18}{k}.dc.html', f'{name}, {label}', root, html, ac, h)

# ---------------------------------------------------------------- the body, cut to the part it is about
FR18, BK18 = dict(BODY18['FRONT']), dict(BODY18['BACK'])
FR18['adductoren'] = 'M102 213 C109 219 114 238 113 262 L108 272 C104 252 102 232 102 213 Z'
BK18['triceps'] = BK18.pop('biceps')
BK18['trapezius'] = BK18.pop('bovenrug')
BK18['bovenrug'] = 'M101 92 L112 78 C122 74 134 78 140 88 C144 96 145 104 144 112 C130 114 114 118 101 126 Z'
BK18['nek'] = 'M100 42 L108 42 L110 60 L116 66 L100 74 Z'
BK18['abductoren'] = 'M122 203 C130 199 136 197 140 198 C147 212 147 230 142 246 C134 236 126 220 122 203 Z'
FRONT18 = {'borst', 'schouders', 'biceps', 'onderarmen', 'buik', 'quadriceps', 'adductoren', 'armen', 'benen'}
MORE18 = {'armen': ('biceps', 'onderarmen'), 'benen': ('quadriceps', 'adductoren'), 'rug': ('trapezius', 'lats', 'bovenrug', 'onderrug')}
# Middle, width: how much of the body you see. The height follows from the picture.
CUT18 = {'borst': (98, 150), 'rug': (112, 168), 'schouders': (92, 172), 'armen': (134, 190), 'benen': (250, 150), 'buik': (164, 136),
         'lats': (124, 150), 'bovenrug': (100, 150), 'trapezius': (88, 150), 'onderrug': (164, 136), 'nek': (66, 120),
         'biceps': (124, 170), 'triceps': (124, 170), 'onderarmen': (186, 190), 'quadriceps': (250, 150), 'hamstrings': (276, 150),
         'bilspieren': (222, 140), 'kuiten': (350, 140), 'adductoren': (244, 130), 'abductoren': (222, 140)}
inv18 = {True: ('#C3CBD9', '#2A5BD7'), False: ('#4A5468', '#8DB0FF')}[dark]
def fig18(m, w, h, on=False):
    base, hot = inv18 if on else (('#3A4458' if dark else '#D5DBE6'), ac)
    front = m in FRONT18; parts = FR18 if front else BK18; lit = MORE18.get(m, (m,))
    cy, vw = CUT18[m]; vh = vw * h / w; N18[0] += 1; i = f'f18{sfx}{N18[0]}'
    late = ('bovenrug', 'nek', 'abductoren', 'adductoren')
    draw = [k for k in parts if k not in late] + [k for k in late if k in parts and k in lit and m != 'rug' and m != 'benen']
    half = ''.join(f'<path d="{parts[k]}" fill="{hot if k in lit else base}"></path>' for k in draw)
    abs18 = f'<path d="M103 142 H122 M103 160 H122 M103 178 H120" stroke="{(tx if on else s)}" stroke-width="2.500"></path>' if front else ''
    return (f'<svg width="{w}" height="{h}" viewBox="{100 - vw / 2:g} {cy - vh / 2:g} {vw:g} {vh:g}" aria-hidden="true" style="display: block; flex-shrink: 0"><defs><linearGradient id="{i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#000"></stop><stop offset=".14" stop-color="#fff"></stop><stop offset=".8" stop-color="#fff"></stop><stop offset="1" stop-color="#000"></stop></linearGradient>'
            f'<mask id="{i}m" maskUnits="userSpaceOnUse" x="0" y="{cy - vh / 2:g}" width="200" height="{vh:g}"><rect x="0" y="{cy - vh / 2:g}" width="200" height="{vh:g}" fill="url(#{i})"></rect></mask></defs>'
            f'<g mask="url(#{i}m)"><ellipse cx="100" cy="27" rx="16" ry="20" fill="{base}"></ellipse>{half}{abs18}<g transform="translate(200 0) scale(-1 1)">{half}{abs18}</g></g></svg>')

# ---------------------------------------------------------------- the filter
G18 = [('Borst', 'borst'), ('Rug', 'rug'), ('Schouders', 'schouders'), ('Armen', 'armen'), ('Benen', 'benen'), ('Buik', 'buik')]
def tile18(n, m, on):
    look = f'background: {tx}; color: {bg}' if on else f'background: {s}; {t["sh"]} color: {tx}'
    pic = fig18(m, 74, 50, on) if m else f'<span style="height: 50px; display: flex; align-items: center">{icon("M5 5h5v5H5zM14 5h5v5h-5zM5 14h5v5H5zM14 14h5v5h-5z", 26, 2)}</span>'
    return f'<button type="button" aria-pressed="{str(on).lower()}" style="min-width: {88 if m else 64}px; height: 88px; padding: 8px 6px 9px; box-sizing: border-box; border: 0; border-radius: 18px; {look}; display: flex; flex-direction: column; align-items: center; justify-content: space-between; font-size: 14px; font-weight: 600; flex-shrink: 0">{pic}<span>{n}</span></button>'
def strip18(x, m): return f'<div style="display: flex; gap: 8px; padding: {m}; margin-bottom: -14px; overflow: hidden; flex-shrink: 0">{x}</div>'
def tiles18(on='Alles', first=None):
    g = [('Alles', None)] + G18
    if first: g = g[first:]
    return strip18(''.join(tile18(n, m, n == on) for n, m in g), '14px 0 14px 12px')
def pills18(names, on=None):
    return strip18(''.join(f'<button type="button" aria-pressed="{str(n == on).lower()}" style="min-height: 48px; padding: 0 16px 0 8px; border: 0; border-radius: 24px; {f"background: {tx}; color: {bg}" if n == on else f"background: {s}; {t[chr(115) + chr(104)]} color: {tx}"}; display: flex; align-items: center; gap: 6px; font-weight: 600; white-space: nowrap; flex-shrink: 0">{fig18(n.lower(), 46, 34, n == on)}{n}</button>' for n in names), '8px 0 14px 12px')
RUG18 = ('Lats', 'Bovenrug', 'Trapezius', 'Onderrug', 'Nek')

tabs18 = lambda on='Alle': f'<div role="tablist" style="display: flex; gap: 24px; padding: 2px 24px 0; border-bottom: 1px solid {ln}; flex-shrink: 0">' + ''.join(f'<button type="button" role="tab" aria-selected="{str(x == on).lower()}" style="min-height: 48px; padding: 0; border: 0; border-bottom: 2.5px solid {tx if x == on else "transparent"}; background: transparent; color: {tx if x == on else mu}; font-size: 16px; font-weight: {600 if x == on else 500}">{x}</button>' for x in ('Alle', 'Recent', 'Favorieten', 'Eigen')) + '</div>'
TUNE18 = 'M4 7h9M19 7h1M4 17h1M11 17h9M16 4.500v5M8 14.500v5'
def find18(q='', kit=0):
    say = f'<span style="flex: 1; font-size: 16px; color: {tx if q else mu}">{q or "Zoek een oefening"}</span>' + (icon(CLOSE6, 20, 2) if q else '')
    badge = f'<i style="position: absolute; right: 2px; top: 2px; min-width: 18px; height: 18px; border-radius: 9px; background: {t["fill"]}; color: #fff; font-size: 12px; font-style: normal; font-weight: 600; line-height: 18px; text-align: center">{kit}</i>' if kit else ''
    return f'<div style="display: flex; gap: 8px; padding: 14px 12px 0; flex-shrink: 0"><div style="flex: 1; min-height: 48px; padding: 0 16px; border-radius: 24px; background: {s}; {t["sh"]} display: flex; align-items: center; gap: 12px; color: {mu}">{icon(FIND, 20, 2)}{say}</div><button type="button" aria-label="Materiaal" style="position: relative; width: 48px; height: 48px; padding: 0; border: 0; border-radius: 24px; background: {s}; {t["sh"]} color: {tx}; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{icon(TUNE18, 22, 2)}{badge}</button></div>'

# ---------------------------------------------------------------- the list
def ex18(k, how='kijk', on=False, fav=False, last=False):
    n, sub, uid = EX18[k]
    if how == 'kijk':
        st = f'<svg width="22" height="22" viewBox="0 0 24 24" aria-hidden="true"><path d="{STAR}" fill="{"#F5B83D" if fav else "none"}" stroke="{"#F5B83D" if fav else mu}" stroke-width="1.800" stroke-linejoin="round"></path></svg>'
        end = f'<button type="button" aria-label="Favoriet" style="width: 48px; height: 48px; padding: 0; border: 0; background: transparent; display: flex; align-items: center; justify-content: center">{st}</button><span style="display: flex; color: {mu}; padding-right: 8px">{icon(CHEV, 20)}</span>'
    else:
        ring = f'background: {t["fill"]}; color: #fff' if on else f'border: 2px solid {edge}'
        end = ib('Bekijk de oefening', INFO, 1.8, mu, 44) + (f'<span role="checkbox" aria-checked="{str(on).lower()}" aria-label="{n}" style="width: 44px; display: flex; justify-content: center"><i style="width: 26px; height: 26px; box-sizing: border-box; border-radius: 13px; display: flex; align-items: center; justify-content: center; {ring}">{icon(CHECK, 16, 3) if on else ""}</i></span>' if how == 'kies' else '')
    return f'<div style="display: flex; align-items: center; min-height: 66px; padding: 7px 0; box-sizing: border-box; margin: 0 4px 0 20px; {"" if last else f"border-bottom: 1px solid {ln}"}; flex-shrink: 0"><img src="{THUMB18(uid)}" alt="" width="46" height="46" style="border-radius: 12px; object-fit: cover; margin-right: 14px; flex-shrink: 0"><span style="flex: 1; min-width: 0; font-size: 16px; font-weight: 500; line-height: 1.25">{n}<span style="display: block; color: {mu}; font-size: 14px; font-weight: 400">{sub}</span></span>{end}</div>'
exs18 = lambda ks, how='kijk', on=(), fav=(): ''.join(ex18(k, how, k in on, k in fav) for k in ks)
many18 = lambda x, chip='': f'<div style="display: flex; align-items: center; justify-content: space-between; min-height: 48px; padding: 6px 12px 0 24px; color: {mu}; flex-shrink: 0">{x}{chip}</div>'
off18 = lambda x: f'<button type="button" aria-label="{x} weghalen" style="min-height: 48px; padding: 0 12px; border: 0; background: transparent; color: {tx}; display: flex; align-items: center; gap: 6px; font-weight: 600">{x}{icon(CLOSE6, 16, 2.2)}</button>'
add18 = lambda x: f'<div style="position: absolute; left: 0; right: 0; bottom: 0; padding: 26px 12px 20px; background: linear-gradient(transparent, {bg} 34%); display: flex">{pill(x, False, "flex: 1")}</div>'
top18 = lambda x='Oefeningen': head(x, ib('Eigen oefening', PLUS, 2.2), True)

bd18('Alles', 'Alle oefeningen', top18() + tabs18() + find18() + tiles18() + many18('876 oefeningen') + exs18(('situp', 'ham90', 'roller', 'crunch', 'bike', 'hammer', 'cableshoulder'), fav=('roller',)))
bd18('Rug', 'Een oefening kiezen, Rug aangetikt', top18() + tabs18() + find18() + tiles18('Rug') + pills18(RUG18) + many18('122 oefeningen') + exs18(('ketrow', 'deadlift', 'shrug', 'row', 'pushdown', 'close'), 'kies', on=('deadlift', 'row')) + add18('2 toevoegen'))
bd18('Lats', 'Verfijnd: Lats, met kabel', top18() + tabs18() + find18(kit=1) + tiles18('Rug') + pills18(RUG18, 'Lats') + many18('14 oefeningen', off18('Kabel')) + exs18(('pushdown', 'close', 'elevated', 'kneel', 'onearm', 'rope'), 'kies', on=('close',)) + add18('1 toevoegen'))
bd18('Benen', 'De rij opgeschoven, Benen aangetikt', top18() + tabs18() + find18() + tiles18('Benen', 3) + pills18(('Quadriceps', 'Hamstrings', 'Bilspieren', 'Kuiten', 'Adductoren', 'Abductoren')) + many18('298 oefeningen') + exs18(('ham90', 'squat', 'legpress', 'calf'), 'kies', on=('squat',)) + add18('1 toevoegen'))

chip18 = lambda x, on=False: f'<button type="button" aria-pressed="{str(on).lower()}" style="min-height: 48px; padding: 0 16px; border: 0; border-radius: 24px; background: {tx if on else s2}; color: {bg if on else tx}; font-weight: 600; white-space: nowrap">{x}</button>'
wrap18 = lambda xs, on=(): '<div style="display: flex; flex-wrap: wrap; gap: 8px; padding: 0 24px">' + ''.join(chip18(x, x in on) for x in xs) + '</div>'
bd18('Materiaal', 'Het materiaal kiezen', top18() + tabs18() + find18(kit=1) + tiles18('Rug') + pills18(RUG18) + scrim + sheet6(title8('Waarmee train je?')
   + wrap18(('Halterstang', 'Dumbbells', 'Kabel', 'Machine', 'Lichaamsgewicht', 'Kettlebells', 'EZ-stang', 'Weerstandsbanden', 'Medicijnbal', 'Fitnessbal', 'Foamroller', 'Overig'), ('Kabel',))
   + h2('Soort', '22px 24px 10px') + wrap18(('Op tijd', 'Cardio', 'Geassisteerd'))
   + f'<div style="display: flex; gap: 8px; padding: 24px 12px 0">{quiet("Wissen", "min-height: 52px; border-radius: 26px")}{pill("Toon 18 oefeningen", False, "flex: 1")}</div>'))

bd18('Vervangen', 'Een oefening vervangen', head('Vervangen door', ib('Eigen oefening', PLUS, 2.2), True) + f'<p style="margin: -4px 24px 4px 56px; color: {mu}">In plaats van Shoulder Press</p>' + tabs18() + find18() + tiles18('Schouders', 1) + h2('Deed je al eens', '20px 24px 2px') + exs18(('lateral', 'arnold'), 'een') + h2('Alle voor schouders', '20px 24px 2px') + exs18(('cableshoulder', 'dbpress', 'face', 'machpress'), 'een'))
words18 = strip18(''.join(f'<button type="button" aria-pressed="{str(x == "Rug").lower()}" style="min-height: 48px; padding: 0 16px; border: 0; border-radius: 24px; {f"background: {tx}; color: {bg}" if x == "Rug" else f"background: {s}; {t[chr(115) + chr(104)]} color: {tx}"}; font-weight: 600; flex-shrink: 0">{x}</button>' for x in ('Alles', 'Borst', 'Rug', 'Schouders', 'Armen', 'Benen')), '8px 0 24px 12px')
bd18('Gescrold', 'Naar beneden gescrold', top18() + find18().replace('padding: 14px 12px 0', 'padding: 8px 12px 0') + words18 + f'<div style="border-top: 1px solid {ln}"></div>' + exs18(('kneel', 'onearm', 'pullup', 'rope', 'seated', 'tbar', 'vbar', 'wide'), 'kies', on=('seated',)) + add18('3 toevoegen'))
bd18('Favorieten', 'Je favorieten', top18() + tabs18('Favorieten') + find18() + tiles18() + many18('5 oefeningen') + exs18(('roller', 'bench', 'squat', 'deadlift', 'pullup'), fav=('roller', 'bench', 'squat', 'deadlift', 'pullup')))
bd18('Niets', 'Niets gevonden bij deze spier', top18() + tabs18() + find18('curl') + tiles18('Rug') + pills18(RUG18) + f'<div style="padding: 64px 24px 0; display: flex; flex-direction: column; align-items: center; text-align: center"><h2 style="margin: 0; font-size: 20px; font-weight: 600">Geen curl bij Rug</h2><p style="margin: 6px 0 20px; color: {mu}; font-size: 16px">Bij alle spieren samen zijn er wel oefeningen met die naam.</p>{pill("Zoek bij alle spieren", False)}</div>')

pick18 = lambda n, last=False: f'<button type="button" style="display: flex; align-items: center; gap: 14px; width: 100%; min-height: 58px; padding: 0 24px 0 16px; border: 0; background: transparent; color: {tx}; font-size: 16px; text-align: left"><span style="width: 60px; height: 44px; border-radius: 12px; background: {s2}; display: flex; align-items: center; justify-content: center; overflow: hidden">{fig18(n.lower(), 56, 42)}</span>{n}</button>'
group18 = lambda g, ns: f'<h3 style="margin: 12px 24px 2px; font-size: 14px; font-weight: 500; color: {mu}">{g}</h3>' + ''.join(pick18(n) for n in ns)
bd18('Spier', 'Eigen oefening, de spier kiezen', head('Nieuwe oefening', '', True) + scrim + sheet6(title8('Welke spier werkt het hardst?').replace('0 24px 14px', '0 24px 4px') + group18('Borst en schouders', ('Borst', 'Schouders')) + group18('Rug', RUG18) + group18('Armen', ('Biceps', 'Triceps', 'Onderarmen')) + group18('Benen', ('Quadriceps', 'Hamstrings', 'Bilspieren', 'Kuiten', 'Adductoren', 'Abductoren')) + group18('Buik', ('Buik',)) + f'<div style="margin-top: 8px; border-top: 1px solid {ln}"></div><button type="button" style="display: flex; align-items: center; gap: 14px; width: 100%; min-height: 58px; padding: 0 24px 0 16px; border: 0; background: transparent; color: {tx}; font-size: 16px"><span style="width: 60px; display: flex; justify-content: center">{icon(PLUS, 22, 2.2)}</span>Nieuwe spiergroep</button>'), 1370)
