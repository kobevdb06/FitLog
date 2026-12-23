# Round ten, one theme: the year in review. Runs with the helpers of gen4 to gen9.
import calendar as _cal
import datetime as _dt
pre10 = f'Tien{sfx}'

def bd10(k, name, html, h=800):
    NAMES10[k] = name
    pg(f'{pre10}{k}.dc.html', f'{name}, {label}', root, html, ac, h)

MND = ['jan', 'feb', 'mrt', 'apr', 'mei', 'jun', 'jul', 'aug', 'sep', 'okt', 'nov', 'dec']
# The example year: so many trainings a month, on the fixed training days. July has a holiday.
COUNT = [13, 12, 14, 13, 11, 14, 6, 12, 14, 13, 16, 11]
def days10(m, n):
    last = 23 if m == 12 else 11 if m == 7 else _cal.monthrange(2026, m)[1]
    fit = [d for d in range(1, last + 1) if _dt.date(2026, m, d).weekday() in (0, 1, 3, 5)]
    if len(fit) < n: fit = sorted(fit + [d for d in range(1, last + 1) if _dt.date(2026, m, d).weekday() == 2][:n - len(fit)])
    drop = len(fit) - n
    out = {fit[int((i + .5) * len(fit) / drop)] for i in range(drop)} if drop else set()
    return [d for d in fit if d not in out]
YEAR = [days10(m, n) for m, n in enumerate(COUNT, 1)]
FULL = YEAR[:11] + [YEAR[11] + [28, 29, 31]]
assert [len(x) for x in YEAR] == COUNT and sum(map(len, FULL)) == 152

# A month a row, a day a dot. `end` is the last day that has been, `start` the first with the app.
trained10 = ac
def year10(days, end=(12, 31), start=1):
    rows = ''
    for m, ds in enumerate(days, 1):
        if m < start: continue
        cells = ''
        for d in range(1, 32):
            real = d <= _cal.monthrange(2026, m)[1] and (m, d) <= end
            cells += f'<i style="width: 6px; height: 6px; border-radius: 3px; background: {(trained10 if d in ds else track) if real else "transparent"}"></i>'
        n = len(ds)
        rows += f'<div style="display: flex; align-items: center; height: 20px"><span style="width: 32px; color: {mu}; font-size: 13px">{MND[m-1]}</span><span style="flex: 1; display: flex; justify-content: space-between">{cells}</span><b style="width: 28px; text-align: right; font-size: 14px; font-weight: 500">{n}</b></div>'
    return f'<div role="img" aria-label="Je trainingsdagen per maand" style="margin-top: 8px">{rows}</div>'
box10 = lambda title, x, m='10px 12px 0': f'<section style="{card} margin: {m}; padding: 16px"><h2 style="margin: 0; font-size: 18px; font-weight: 600">{title}</h2>{x}</section>'
lifts10 = lambda *r: h2('Sterker geworden', '26px 24px 0', 'geschatte 1RM') + '<div style="padding: 0 24px">' + ''.join(lf(*x, i == len(r) - 1) for i, x in enumerate(r)) + '</div>'
best10 = lambda *r: h2('Hoogtepunten', '26px 24px 0') + '<div style="padding: 0 24px">' + ''.join(row(a, b, big(c), i == len(r) - 1) for i, (a, b, c) in enumerate(r)) + '</div>'
list10 = lambda *r: '<div style="margin: 14px 24px 8px">' + ''.join(row(a, b, big(c), i == len(r) - 1) for i, (a, b, c) in enumerate(r)) + '</div>'
mus10 = lambda r, foot='': box10('Sets per spiergroep', '<div style="height: 6px"></div>' + ''.join(mb(n, v, None, r[0][1], d) for n, v, d in r) + (note(foot, '8px 0 0') if foot else ''), '26px 12px 0')

UP = [('Bench Press', [91, 92, 94, 95, 94, 97, 99, 98, 101, 103, 105], '105', '+14 kg'), ('Squat', [112, 114, 117, 119, 118, 121, 124, 123, 127, 130, 132], '132', '+20 kg'), ('Deadlift', [135, 138, 140, 144, 143, 147, 150, 149, 153, 156, 158], '158', '+23 kg'), ('Shoulder Press', [59, 60, 62, 61, 63, 62, 63, 64, 63, 64, 64], '64', '+5 kg')]
HIGH = [('Drukste maand', '16 trainingen', 'November'), ('Langste reeks', 'Sinds 1 augustus', '22 weken'), ('Zwaarste training', 'Benen, 14 november', '9,4 ton'), ('Vaakst gedaan', '61 trainingen', 'Bench Press')]
# One page for the three overviews; the bar is the one of Voortgang.
def hd10(a, b, nxt=False, prev=True, on=2):
    was, then = (('Vorige week', 'Volgende week'), ('Vorige maand', 'Volgende maand'), ('Vorig jaar', 'Volgend jaar'))[on]
    return head('Overzicht', '', True) + f'<div style="margin: 12px 24px 0">{segs(["Week", "Maand", "Jaar"], on)}</div>' + f'<div style="margin: 8px 12px 0 24px; display: flex; align-items: center"><span style="flex: 1; font-size: 16px; font-weight: 600">{a}<span style="display: block; font-size: 14px; font-weight: 400; color: {mu}">{b}</span></span><span style="opacity: {1 if prev else .35}">{ib(was, BACK, 2)}</span><span style="opacity: {1 if nxt else .35}">{ib(then, CHEV, 2)}</span></div>'

bd10('Week', 'Week', hd10('21 tot 27 december', 'Deze week', on=0) + say('2 van je 4 trainingen gedaan', 'Push staat morgen gepland.') + facts(('31', 'Sets'), ('12,3 ton', 'Volume'), ('2', 'Records'))
   + coach5('De coach over je week', 'De coach schrijft zondag om 20:00 over deze week.', False)
   + box10('Sets per spiergroep', '<div style="height: 6px"></div>' + mb('Rug', 11, 14) + mb('Benen', 11, 12) + mb('Biceps', 5, 6) + mb('Borst', 4, 10)), 800)
bd10('Maand', 'Maand', hd10('November 2026', 'Vorige maand', True, on=1) + say('16 trainingen, 3 meer dan in oktober')
   + list10(('Sets', 'In oktober 201', '248'), ('Volume', 'In oktober 79,4 ton', '98 ton'), ('Records', 'In oktober 7', '11'))
   + coach5('De coach over je maand', 'Je sterkste maand tot nu. Je rug kreeg het meeste werk en je bench steeg 5 kg. Geef je benen in december wat meer sets.'), 800)
bd10('Jaar', 'Jaar', hd10('2026', 'Dit jaar') + say('149 trainingen tot nu toe', 'In heel 2025 waren het er 118.')
   + box10('Elke trainingsdag', year10(YEAR, (12, 23)), '18px 12px 0')
   + facts(('140 u', 'Getraind'), ('909 ton', 'Volume'), ('84', 'Records'))
   + lifts10(*UP) + best10(*HIGH)
   + mus10([('Rug', 604, ''), ('Borst', 492, ''), ('Benen', 455, ''), ('Schouders', 340, ''), ('Triceps', 229, ''), ('Biceps', 220, '')])
   + coach5('De coach over je jaar', 'De coach schrijft op 1 januari over je jaar.', False)
   + h2('Lichaam', '26px 24px 0') + f'<div style="padding: 0 24px 24px">{row("Gewicht", "Van 76,8 naar 80,1 kg", big("+3,3 kg"))}{row("Slaap per nacht", "Gemiddeld dit jaar", big("7 u 5"), True)}</div>', 1890)

bd10('JaarKlaar', 'Het jaar is om, naast het vorige', hd10('2026', 'Vorig jaar', True) + say('152 trainingen, 34 meer dan in 2025')
   + list10(('Getraind', 'In 2025 108 uur', '143 u'), ('Volume', 'In 2025 684 ton', '927 ton'), ('Records', 'In 2025 61', '86'))
   + coach5('De coach over je jaar', 'Je trainde 34 keer vaker dan in 2025 en dat zie je: je deadlift steeg 23 kg. Je schouders gingen het traagst vooruit. Geef ze in 2027 een extra set per week.')
   + box10('Elke trainingsdag', year10(FULL)) + lifts10(*UP)
   + best10(HIGH[0], ('Langste reeks', 'Sinds 1 augustus', '23 weken'), *HIGH[2:])
   + mus10([('Rug', 616, '+150'), ('Borst', 502, '+121'), ('Benen', 464, '+98'), ('Schouders', 347, '+92'), ('Triceps', 233, '+60'), ('Biceps', 225, '+56')], 'Rechts het verschil met 2025.')
   + h2('Lichaam', '26px 24px 0') + f'<div style="padding: 0 24px 24px">{row("Gewicht", "Van 76,8 naar 80,3 kg", big("+3,5 kg"))}{row("Slaap per nacht", "In 2025 6 u 51", big("7 u 5"), True)}</div>', 2210)

FIRST = [[]] * 9 + YEAR[9:]
bd10('EersteJaar', 'Je eerste jaar', hd10('2026', 'Dit jaar', prev=False) + say('40 trainingen sinds oktober', 'Je eerste jaar met FitLog.')
   + box10('Elke trainingsdag', year10(FIRST, (12, 23), 10), '18px 12px 0')
   + facts(('37 u', 'Getraind'), ('244 ton', 'Volume'), ('19', 'Records'))
   + lifts10(('Bench Press', [98, 99, 101, 102, 105], '105', '+7 kg'), ('Squat', [123, 125, 128, 130, 132], '132', '+9 kg')), 800)

more10 = [('Geschiedenis', '267 trainingen'), ('Overzicht', 'Je week, maand en jaar'), ('Herstel', 'Benen nog niet hersteld'), ('Gezondheid', 'Slaap, stappen en hartslag')]
bd10('Voortgang', 'Eén regel onder Voortgang, Meer', head('Voortgang') + box10('Sets per spiergroep', '<div style="height: 6px"></div>' + mb('Rug', 16) + mb('Borst', 14) + mb('Benen', 12) + mb('Schouders', 8), '14px 12px 0')
   + h2('Meer', '24px 24px 8px') + f'<section style="{card} margin: 0 12px 18px">' + ''.join(se(a, b, chev, i == len(more10) - 1) for i, (a, b) in enumerate(more10)) + '</section>' + '<div style="flex: 1"></div>' + nv('Voortgang'), 800)

strip10 = ''.join(dy(*x) for x in [('ma', 28, 'done', 'Maandag 28, Pull gedaan'), ('di', 29, 'done', 'Dinsdag 29, Benen gedaan'), ('wo', 30, '', 'Woensdag 30, niet getraind'), ('do', 31, 'done', 'Donderdag 31, Push gedaan'), ('vr', 1, '', 'Vandaag, rustdag', True), ('za', 2, 'plan', 'Zaterdag 2, Boven gepland'), ('zo', 3, '', 'Zondag 3')])
if dark: strip10 = strip10.replace(f'background: {t["fill"]}; color: #fff', f'background: {ac}; color: {bg}')
bd10('Start', 'Begin januari op Start', f'''<p style="margin: 0; padding: 42px 24px 0; color: {mu}; font-size: 16px">Goedemorgen</p>
<div style="display: flex; padding: 16px 14px 0">{strip10}</div>
<div style="padding: 26px 24px 0"><h1 style="margin: 0; font-size: 30px; line-height: 1.15; font-weight: 500; letter-spacing: -.8px">Rustdag</h1>
<p style="margin: 8px 0 0; color: {mu}; font-size: 16px">Je trainde al drie keer deze week. Morgen zijn je borst en schouders klaar voor Boven.</p></div>
<section style="{card} margin: 22px 12px 0">{se('Je jaar 2026', '152 trainingen en 86 records', chev, True)}</section>
<div style="margin: 18px 24px 0; padding: 0 0 12px; display: flex; align-items: center; justify-content: space-between; gap: 12px"><span>Morgen Boven<span style="display: block; color: {mu}; font-size: 14px">6 oefeningen, 60 min</span></span>{quiet('Toch trainen')}</div>
<div style="margin: 0 24px; border-top: 1px solid {ln}">{row('Voeding', 'Nog 1.980 kcal', big('620 kcal'))}{row('Supplementen', 'Nog creatine en magnesium', big('1 van 3'))}{row('Stappen', 'Gemiddeld 8.120 deze week', big('2.306'), True)}</div>
{nv('Start')}''', 800)
