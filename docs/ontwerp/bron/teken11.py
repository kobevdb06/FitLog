# Round eleven, one theme: an exercise that stands still or drops, and what to do about it. Runs with the helpers of gen4 to gen10.
pre11 = f'Elf{sfx}'

def bd11(k, name, html, h=800):
    NAMES11[k] = name
    pg(f'{pre11}{k}.dc.html', f'{name}, {label}', root, html, ac, h)

DOWN11 = 'M4 7l6 6 4-4 6 7M20 11v5h-5'
FLAT11 = 'M4 12h15M14 7l5 5-5 5'
tabs11 = tabs9.replace(f'border-bottom: 2.5px solid {tx}; background: transparent; color: {tx}; font-size: 14px; font-weight: 600">Info', f'border-bottom: 2.5px solid transparent; background: transparent; color: {mu}; font-size: 14px; font-weight: 500">Info').replace(f'border-bottom: 2.5px solid transparent; background: transparent; color: {mu}; font-size: 14px; font-weight: 500">Grafieken', f'border-bottom: 2.5px solid {tx}; background: transparent; color: {tx}; font-size: 14px; font-weight: 600">Grafieken').replace('aria-selected="true"', 'aria-selected="false"').replace('aria-selected="false" style="min-height: 48px; padding: 0; border: 0; border-bottom: 2.5px solid ' + tx, 'aria-selected="true" style="min-height: 48px; padding: 0; border: 0; border-bottom: 2.5px solid ' + tx)
assert tabs11.count('aria-selected="true"') == 1
top11 = lambda n: head(n, ib('Favoriet', STAR) + ib('Meer', MORE, 2.8), True) + tabs11

# What stands on the card: what was seen, one proposal with its reason, and the way out.
def link11(x, r=chev, last=False): return f'<button type="button" style="width: 100%; min-height: 50px; padding: 0 14px 0 16px; border: 0; border-top: 1px solid {ln}; background: transparent; color: {tx}; text-align: left; display: flex; align-items: center"><span style="flex: 1">{x}</span>{r}</button>'
open11 = f'<span style="display: flex; color: {mu}">{icon(DOWN, 20)}</span>'
seen11 = lambda d, a, b: f'<div style="padding: 16px 16px 14px"><h2 style="margin: 0; font-size: 18px; font-weight: 600; letter-spacing: -.2px; display: flex; align-items: center; gap: 10px"><span style="display: flex; color: {mu}">{icon(d, 21, 2)}</span>{a}</h2><p style="margin: 6px 0 0; color: {mu}">{b}</p></div>'
do11 = lambda a, b, btn: f'<div style="margin: 0 12px 12px; padding: 14px 16px 16px; border-radius: 14px; background: {s2}"><h3 style="margin: 0; font-size: 17px; font-weight: 600; letter-spacing: -.2px">{a}</h3><p style="margin: 4px 0 {14 if btn else 0}px; line-height: 1.45">{b}</p>{btn}</div>'
go11 = pill('Volgende keer doen', False, 'width: 100%; min-height: 48px')
box11 = lambda x, m='16px 12px 0': f'<section style="{card} margin: {m}; overflow: hidden; flex-shrink: 0">{x}</section>'
fact11 = lambda a, v, was='': f'<div style="min-height: 38px; padding: 0 16px; display: flex; align-items: center; gap: 12px"><span style="flex: 1">{a}</span><span style="text-align: right; white-space: nowrap">{f"""<span style="color: {mu}">{was} naar </span>""" if was else ""}<b style="font-weight: 500">{v}</b></span></div>'

def graph11(vals, v, line, y, name, h=150, since=None):
    p = series(vals, 0, 336, y[0], y[1]); x, yy = p[-1]
    mark = f'<line x1="{p[since][0]:.1f}" y1="6" x2="{p[since][0]:.1f}" y2="{h}" stroke="{edge}" stroke-width="1.5" stroke-dasharray="3 5"></line>' if since else ''
    i = f'e{sfx}{name}'
    return (f'<div style="margin: 18px 24px 0; color: {mu}; display: flex; align-items: center; gap: 4px">Geschatte 1RM{icon(DOWN, 18)}</div>'
            f'<div style="margin: 2px 24px 0; font-size: 56px; line-height: 1.1; letter-spacing: -2.5px">{v}<span style="font-size: 20px; letter-spacing: 0; color: {mu}"> kg</span></div><p style="margin: 4px 24px 8px; color: {mu}">{line}</p>'
            f'<svg width="360" height="{h}" viewBox="0 0 360 {h}" role="img" aria-label="{line}" style="display: block; flex-shrink: 0">{grad(i, t["g"], t["go"])}<path d="{curve(p)} V{h} H0 Z" fill="url(#{i})"></path>{mark}<path d="{curve(p)}" fill="none" stroke="{ac}" stroke-width="2.5" stroke-linecap="round"></path><circle cx="{x:.0f}" cy="{yy:.1f}" r="4.5" fill="{t["dot"]}"></circle></svg>'
            f'<div style="position: relative; height: 18px; flex-shrink: 0; margin: 8px 24px 24px; color: {mu}; font-size: 13px"><span>okt</span><span style="position: absolute; left: 34%">nov</span><span style="position: absolute; left: 72%">dec</span></div>')
BV, SV = [96, 97, 99, 100, 102, 103, 105, 104.5, 105, 104, 105, 104.5, 105], [58, 59, 60, 60, 61, 62, 62, 63, 63, 62, 61, 59, 58]
bench11 = graph11(BV, '105', 'Even hoog als op 14 november.', (22, 120), 'b', since=6)
seenb = seen11(FLAT11, 'Staat stil sinds 14 november', 'Je geschatte 1RM kwam in 5 weken niet boven 105 kg.')
setb = do11('Doe een set meer', 'Je deed 9 sets voor borst per week. Daarvoor waren het er 13.', go11)
out11 = link11('Vraag de coach') + link11('Dit is bewust', '')

bd11('Voortgang', 'Stil en achteruit uit elkaar', head('Voortgang') + f'<div style="padding: 12px 24px 0">{segs(["4 weken", "3 maanden", "1 jaar"], 1)}</div>'
   + say('Je werd sterker op 3 van je 4 hoofdoefeningen', m='22px 24px 0')
   + h2('Hoofdoefeningen', '22px 24px 0', 'geschatte 1RM') + f'<div style="padding: 0 24px">{lf("Bench Press", BV, "105", "+9 kg")}{lf("Squat", [123, 126, 125, 129, 132], "132", "+9 kg")}{lf("Deadlift", [146, 145, 150, 153, 158], "158", "+12 kg")}{lf("Shoulder Press", SV, "58", "-5 kg", True)}</div>'
   + h2('Vraagt aandacht', '24px 24px 0') + f'<div style="padding: 0 24px 16px">{row("Bench Press", "Staat 5 weken stil op 105 kg", chev)}{row("Shoulder Press", "Zakte in 4 weken van 63 naar 58 kg", chev, True)}</div>' + nv('Voortgang'), 830)
bd11('Stil', 'Staat stil, met één voorstel', top11('Bench Press') + box11(seenb + setb + link11('Bekijk de cijfers', open11) + out11) + bench11, 930)
bd11('Zakt', 'Gaat achteruit: een eigen tekst en voorstel', top11('Shoulder Press') + box11(seen11(DOWN11, 'Zakt sinds 25 november', 'Je geschatte 1RM ging van 63 naar 58 kg.')
   + do11('Ga terug naar 45 kg', 'Je tilde 50 kg eerst 8 keer en nu nog 5 keer. Doe 3 sets van 8 met 45 kg en bouw weer op.', go11) + link11('Bekijk de cijfers', open11) + out11)
   + graph11(SV, '58', 'Dat is 5 kg minder dan op 25 november.', (22, 120), 's', since=8), 930)
bd11('Cijfers', 'De cijfers open', top11('Bench Press') + box11(seenb + setb + link11('Verberg de cijfers', f'<span style="display: flex; color: {mu}">{icon("M7 14l5-5 5 5", 20)}</span>')
   + '<div style="padding: 0 0 12px">' + fact11('Sets voor borst per week', '9', '13') + fact11('Keer per week', '2') + fact11('Sets per keer', '3') + fact11('Herhalingen', 'meestal 7') + fact11('Slaap per nacht', '7 u 5', '7 u 10') + fact11('Nog niet hersteld', '1 van 10 keer') + '</div>' + out11) + bench11, 1170)
p11 = lambda why, a, b: f'<p style="margin: 22px 24px 8px; color: {mu}">{why}</p>' + box11(f'<div style="padding: 14px 16px 16px"><h3 style="margin: 0; font-size: 17px; font-weight: 600; letter-spacing: -.2px">{a}</h3><p style="margin: 4px 0 0; line-height: 1.45">{b}</p></div>', '0 12px')
bd11('Voorstellen', 'De andere voorstellen die FitLog kan doen', head('Bench Press', '', True)
   + p11('Je begon vaak terwijl de spier nog niet hersteld was', 'Geef je borst een dag meer rust', 'Bij 6 van je 10 trainingen was je borst nog niet hersteld.')
   + p11('Je sliep duidelijk minder dan ervoor', 'Slaap eerst weer wat langer', 'Je sliep 6 u 5 per nacht. Daarvoor was dat 7 u 10.')
   + p11('Je doet al die tijd hetzelfde', 'Doe minder herhalingen, met meer gewicht', 'Je deed 5 weken lang sets van 7. Doe er 4 van 5 met 90 kg.')
   + p11('Niets valt op', 'Ga even terug naar 77,5 kg', 'Doe 3 sets van 8 en bouw weer op naar 85 kg.'), 800)

bd11('Bezig', 'Je koos het voorstel', top11('Bench Press') + box11(seen11(CHECK, 'Je doet een set meer', 'Vanaf je volgende training. Na 3 weken kijkt FitLog of het hielp.') + link11('Bekijk de cijfers', open11) + link11('Toch niet doen', '')) + bench11, 800)
hint11 = f'<div style="padding: 0 16px 12px 44px"><div style="display: flex; align-items: center; min-height: 40px"><b style="flex: 1; color: {ac}; font-weight: 600">Vandaag een set meer</b><button type="button" style="min-height: 40px; padding: 0 0 0 12px; border: 0; background: transparent; color: {mu}; font-weight: 600">Niet vandaag</button></div><span style="color: {mu}; font-size: 14px">Vorige keer 3 × 7 met 85 kg</span></div>'
bd11('Training', 'Tijdens je training staat het klaar', whead6('6:20, 1 van 16 sets') + stack6(f'<section style="{card} padding: 6px 0 2px">{top9("Bench Press")}{hint11}{cols7()}{st(1, "85 × 7", "85", 7, "done")}{st(2, "85 × 7", "85", 7, "now")}{st(3, "85 × 7", "85", 7, "todo")}{st(4, "nieuw", "85", 7, "todo")}{add8}</section>' + xr('Shoulder Press', '4 sets, 45 kg') + xr('Cable Lateral Raise', '3 sets, 10 kg')) + rest, 800)
bd11('Gelijk', 'Dit is bewust: geen melding meer', top11('Bench Press') + box11(f'<div style="padding: 14px 12px 14px 16px; display: flex; align-items: center; gap: 12px"><span style="flex: 1">Dit is bewust zo<span style="display: block; color: {mu}; font-size: 14px">FitLog meldt niets meer</span></span>{quiet("Weer volgen")}</div>') + bench11, 800)
bd11('Hielp', 'Het voorstel hielp', top11('Bench Press') + box11(seen11(CHECK, 'Dat hielp', 'Je ging van 105 naar 110 kg sinds 3 december.') + link11('Sluiten', '')) + graph11([96, 97, 99, 100, 102, 103, 105, 104.5, 105, 105, 107, 109, 110], '110', 'Dat is 14 kg meer dan op 3 oktober.', (22, 120), 'h'), 800)
