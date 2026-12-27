# Round fifteen: what FitLog says outside the app. Android draws the shade; what is ours in it is the words, the buttons and the bar.
pre15 = f'Vijftien{sfx}'

def bd15(k, name, html, h=800):
    NAMES15[k] = name
    pg(f'{pre15}{k}.dc.html', f'{name}, {label}', root, html, ac, h)

DUMB15 = 'M6 7v10M3 9.5v5M18 7v10M21 9.5v5M6 12h12'
shade15 = lambda x, clock='18:42': f'<div style="flex: 1; padding: 20px 12px; background: {bg}; display: flex; flex-direction: column; gap: 8px"><div style="padding: 0 12px 14px; display: flex; justify-content: space-between; align-items: baseline"><b style="font-size: 32px; font-weight: 500; letter-spacing: -1px">{clock}</b><span style="color: {mu}">zo 27 december</span></div>{x}</div>'
btn15 = lambda x: f'<button type="button" style="min-height: 48px; padding: 0 14px; border: 0; background: transparent; color: {ac}; font-weight: 600; font-size: 15px">{x}</button>'

# One notification: the small icon, who and when, two lines, and what you can do.
def note15(when, a, b, acts=(), bar=None, app='FitLog'):
    b15 = ''
    if bar is not None:
        b15 = f'<div role="img" aria-label="{bar} procent van je doel" style="margin: 10px 0 2px; height: 6px; border-radius: 3px; background: {s2}; overflow: hidden"><i style="display: block; width: {bar}%; height: 100%; border-radius: 3px; background: {ac}"></i></div>'
    f15 = f'<div style="margin: 4px 0 0 -14px; display: flex; flex-wrap: wrap">{"".join(btn15(x) for x in acts)}</div>' if acts else ''
    return f'<section style="{card} padding: 14px 16px {4 if acts else 16}px; display: flex; gap: 12px"><span style="width: 32px; height: 32px; border-radius: 16px; background: #3D7DFF; color: #fff; display: flex; align-items: center; justify-content: center; flex-shrink: 0">{icon(DUMB15, 18, 2)}</span><div style="flex: 1; min-width: 0"><p style="margin: 0; color: {mu}; font-size: 13px">{app}, <span style="font-variant-numeric: tabular-nums">{when}</span></p><h2 style="margin: 2px 0 0; font-size: 16px; font-weight: 600">{a}</h2><p style="margin: 1px 0 0; font-size: 15px">{b}</p>{b15}{f15}</div></section>'

why15 = lambda x: f'<p style="margin: 10px 12px 0; color: {mu}; font-size: 14px">{x}</p>'
push15 = note15('23:10', 'Bench Press', 'Set 3 van 4 · 80 kg × 8', ('Wijzig', 'Klaar', 'Coach'), 50, 'Push')

bd15('Rust', 'Rust voorbij: meteen wat je moet tillen', shade15(note15('nu', 'Rust voorbij', 'Bench Press · Set 3 van 4 · 80 kg × 8', ('Klaar',))
   + why15('Een tik op Klaar vinkt de set af en start je volgende rust. Je hoeft FitLog niet te openen.')), 420)
bd15('RustSlot', 'Er staat er maar één die blijft', shade15(push15
   + why15('Na twee minuten, of zodra je iets afvinkt, verdwijnt Rust voorbij vanzelf. Je lopende training blijft staan en zegt hetzelfde.')), 420)
bd15('RustGeen', 'Je laatste set: geen rust meer', shade15(note15('41:05', 'Push', 'Alle sets gedaan', app='Push')
   + why15('Na de allerlaatste set telt niets meer af. Begin je aan een warming-up, dan stopt de rust van de vorige oefening.')), 420)

bd15('Cardio', 'Cardio met een tijd als doel', shade15(note15('21:40', 'Loopband', 'Doel 30 min, klaar om 18:50', ('Pauze', 'Stop'), 72)), 420)
bd15('CardioAfstand', 'Cardio met een afstand als doel', shade15(note15('21:40', 'Loopband', 'Doel 5 km, klaar rond 18:53', ('Pauze', 'Stop'), 66)
   + why15('Bij een afstand rekent FitLog met de snelheid die je instelde.')), 420)
bd15('CardioPauze', 'Pauze: de tijd staat stil', shade15(note15('gepauzeerd', 'Loopband', 'Gepauzeerd op 21:40', ('Verder', 'Stop'), 72)), 420)
bd15('CardioDoel', 'Een seintje als je doel gehaald is', shade15(note15('nu', 'Doel gehaald', '30 min op de loopband', ('Stop',))
   + note15('30:02', 'Loopband', 'Doel van 30 min gehaald', ('Pauze', 'Stop'), 100), '18:50'), 420)

go15 = f'<span style="color: {mu}">{icon("M9 6l6 6-6 6", 20)}</span>'
to15 = lambda a, b, last=False: cr(a, b, go15, last)
box15 = lambda x: f'<section style="{card} margin: 0 12px">{x}</section>'
rest15 = (sec14('Tijdens een training')
   + box15(ps14('Geluid bij einde rust en cardiodoel', 'Uit: alleen trillen', True) + ps14('Klik bij het afvinken van een set', '', True) + ps14('Melding bij een nieuw record', '', True) + to15('Training in het eiland', 'Aan, ook je cardio', True))
   + sec14('Op vaste tijden')
   + box15(to15('Meldingen op tijd', 'Uit: ze komen soms een tijd later. Tik om op tijd toe te staan.') + ps14('Ochtendrapport', 'Elke ochtend vanaf 07:00: je nacht en wat er nog herstelt.', True) + to15('Uur', '07:00') + ps14('Weekoverzicht', 'Zondag vanaf 20:00, met je week op een rij', True) + ps14('Supplementen', 'Op het uur, met Genomen en Over 30 min', True) + to15('Voeding', 'Vanaf 20:00, als je nog niets invulde') + to15('Coach', '2 geplande prompts met een melding', True)))
bd15('Meldingen', 'Alle meldingen op één plek', head('Meldingen', '', True) + rest15 + '<div style="height: 24px"></div>', 1190)
bd15('MeldingenUit', 'Android houdt ze tegen', head('Meldingen', '', True)
   + f'<section style="{card} margin: 14px 12px 0; padding: 16px"><h2 style="margin: 0; font-size: 18px; font-weight: 600">Meldingen staan uit</h2><p style="margin: 4px 0 14px; color: {mu}">Android houdt alles van FitLog tegen: je rust, je lopende training en je herinneringen.</p>{pill("Aanzetten", False)}</section>' + rest15 + '<div style="height: 24px"></div>', 1370)
