# Ronde 19: de oefenvideo op het scherm van een oefening.
#   python teken19.py <docs/ontwerp/ronde19>
# Staat los van gen.py tot gen18.py, met dezelfde kleuren, letters en maten.
import base64
import json
import os
import sys

DOEL = sys.argv[1]
DARK = dict(bg='#10141C', s='#1A202B', s2='#28303E', tx='#F1F3F7', mu='#A0A9B8', ln='#262D3A', ac='#8DB0FF', half='#5A6F9F', fill='#2F6BEB', sh='')
LIGHT = dict(bg='#F4F5F8', s='#FFFFFF', s2='#EBEEF3', tx='#1B2130', mu='#5E6675', ln='#E1E4EA', ac='#2563EB', half='#93B1F5', fill='#2563EB', sh='box-shadow: 0 1px 2px rgba(20,28,46,.06);')
HEAD = '<!doctype html><html lang="nl"><meta charset="utf-8"><link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Geist:wght@300..700&display=swap"><style>body{margin:0;background:#fff}button{font:inherit}</style>'

BACK, STAR, MORE = 'M15 5l-7 7 7 7', 'M12 4l2.5 5.2 5.5.8-4 3.9 1 5.6-5-2.7-5 2.7 1-5.6-4-3.9 5.5-.8z', 'M12 6h.01M12 12h.01M12 18h.01'
CUP = 'M8 4h8v6a4 4 0 0 1-8 0zM8 6H5a3 3 0 0 0 3 4M16 6h3a3 3 0 0 1-3 4M12 14v4M8.500 20h7'
FIND, TUNE = 'M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM20 20l-4-4', 'M4 7h10M18 7h2M4 17h2M10 17h10M16 5v4M8 15v4'
icon = lambda p, z=23, w=2: f'<svg width="{z}" height="{z}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="{p}"></path></svg>'


def schermen(t, thema):
    g = lambda k: t[k]
    root = f'width: 360px; box-sizing: border-box; position: relative; overflow: hidden; display: flex; flex-direction: column; background: {g("bg")}; color: {g("tx")}; font-family: Geist, sans-serif; font-size: 15px; line-height: 1.38; font-variant-numeric: tabular-nums;'
    ib = lambda n, p, w=2: f'<button type="button" aria-label="{n}" style="width: 48px; height: 48px; padding: 0; border: 0; flex-shrink: 0; background: transparent; color: {g("tx")}; display: flex; align-items: center; justify-content: center">{icon(p, 23, w)}</button>'
    head = lambda n: f'<header style="padding: 38px 6px 0 8px; display: flex; align-items: center; min-height: 48px; flex-shrink: 0">{ib("Terug", BACK)}<h1 style="margin: 0; flex: 1; min-width: 0; font-size: {17 if len(n) > 16 else 22}px; line-height: 1.2; font-weight: 500; letter-spacing: -.3px">{n}</h1>{ib("Favoriet", STAR)}{ib("Meer", MORE, 2.8)}</header>'
    tabs = f'<div role="tablist" style="display: flex; justify-content: space-between; padding: 2px 24px 0; border-bottom: 1px solid {g("ln")}">' + ''.join(f'<button type="button" role="tab" aria-selected="{str(x == "Info").lower()}" style="min-height: 48px; padding: 0; border: 0; border-bottom: 2.5px solid {g("tx") if x == "Info" else "transparent"}; background: transparent; color: {g("tx") if x == "Info" else g("mu")}; font-size: 14px; font-weight: {600 if x == "Info" else 500}">{x}</button>' for x in ('Info', 'Geschiedenis', 'Grafieken', 'Records')) + '</div>'
    h2 = lambda x: f'<h2 style="margin: 24px 24px 8px; font-size: 18px; font-weight: 600">{x}</h2>'
    kaart = f'margin: 14px 12px 0; border-radius: 24px; overflow: hidden; background: {g("s")}; {g("sh")} position: relative; flex-shrink: 0;'

    def video(beeld, naam, klaar=False):
        # Pauze: het beeld staat stil, met een afspeelknop rechts onder, naast de figuur.
        knop = f'<span style="position: absolute; right: 12px; bottom: 12px; width: 48px; height: 48px; border-radius: 24px; background: {g("tx")}; color: {g("bg")}; display: flex; align-items: center; justify-content: center"><svg width="24" height="24" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M8 5.500v13l10.500-6.500z"></path></svg></span>' if klaar else ''
        return f'<div role="img" aria-label="Zo doe je een {naam}" style="{kaart} aspect-ratio: 4 / 3"><img src="{beeld}" alt="" width="336" height="252" style="display: block; width: 100%; height: 100%; object-fit: cover">{knop}</div>'

    def wat(naam, soort):
        return f'<div style="margin: 16px 24px 0"><b style="font-size: 18px; font-weight: 600">{naam}</b><span style="display: block; color: {g("mu")}">{soort}</span></div>'

    def spier(n, vol):
        return f'<span style="display: inline-flex; align-items: center; gap: 8px; min-height: 36px; padding: 0 14px 0 12px; border-radius: 18px; background: {g("s2")}; font-size: 14px; font-weight: {600 if vol else 400}"><i style="width: 10px; height: 10px; border-radius: 5px; background: {g("ac") if vol else g("half")}"></i>{n}</span>'

    spieren = lambda hoofd, rest: h2('Spieren') + f'<div style="display: flex; flex-wrap: wrap; gap: 8px; margin: 0 24px">{spier(hoofd, True)}{"".join(spier(x, False) for x in rest)}</div>'
    uitleg = lambda x: h2('Uitvoering') + f'<p style="margin: 0 24px; font-size: 16px; line-height: 1.5">{x}</p><div style="height: 104px"></div>'
    pr = f'<button type="button" style="position: absolute; right: 16px; bottom: 20px; min-height: 56px; padding: 0 22px 0 18px; border: 0; border-radius: 28px; background: {g("fill")}; color: #fff; font-weight: 600; display: flex; align-items: center; gap: 10px">{icon(CUP, 22)}PR-poging</button>'
    blad = lambda h, x: f'<div style="{root} height: {h}px">{x}</div>'

    S = 'This exercise is best performed inside a squat rack for safety purposes. To begin, first set the bar on a rack to just below shoulder level.'
    B = 'Lie back on a flat bench. Using a medium width grip (a grip that creates a 90-degree angle in the middle of the movement between the forearms and the upper arms), lift the bar from the rack.'
    P = 'Hold the Ab Roller with both hands and kneel on the floor.'
    sq = lambda k=False: head('Barbell Squat') + tabs + video(f'stil-squat-{thema}.webp' if k else f'squat-{thema}.webp', 'Barbell Squat', k) + wat('Barbell Squat', 'Halterstang') + spieren('Quadriceps', ['Bilspieren', 'Hamstrings', 'Kuiten', 'Onderrug']) + uitleg(S) + pr

    # Een oefening zonder video: het vak is even groot, de beelden van nu erin.
    foto = lambda z: icon('M4 6h16v12H4zM4 15l4.500-4 4 3.500 3-2.500L20 16M15.500 9.500h.01', z, 1.6)
    # Hier geen foto: in de tekeningen staan geen echte personen.
    oud = f'<div role="img" aria-label="De twee foto\'s van nu" style="{kaart} aspect-ratio: 4 / 3; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px; background: {g("s2")}; color: {g("mu")}">{foto(44)}<span>De twee foto\'s van nu</span></div>'

    def rij(n, x, beeld, laatste=False):
        b = f'<img src="{beeld}" alt="" width="52" height="52" style="width: 52px; height: 52px; border-radius: 14px; object-fit: cover; flex-shrink: 0">' if beeld else f'<span style="width: 52px; height: 52px; border-radius: 14px; background: {g("s2")}; color: {g("mu")}; flex-shrink: 0; display: flex; align-items: center; justify-content: center">{foto(26)}</span>'
        return f'<button type="button" style="display: flex; align-items: center; gap: 14px; width: 100%; min-height: 72px; padding: 8px 14px; border: 0; {"" if laatste else "border-bottom: 1px solid " + g("ln")}; background: transparent; color: {g("tx")}; text-align: left">{b}<span style="flex: 1; min-width: 0; font-size: 16px; font-weight: 500">{n}<span style="display: block; color: {g("mu")}; font-size: 14px; font-weight: 400">{x}</span></span></button>'

    zoek = f'<div style="margin: 6px 12px 0; min-height: 52px; border-radius: 26px; background: {g("s")}; {g("sh")} display: flex; align-items: center; gap: 10px; padding: 0 16px; color: {g("mu")}; font-size: 16px">{icon(FIND, 21)}<span style="flex: 1">Zoek een oefening</span>{icon(TUNE, 21)}</div>'
    lijst = f'<header style="padding: 38px 6px 0 8px; display: flex; align-items: center; min-height: 48px">{ib("Terug", BACK)}<h1 style="margin: 0; flex: 1; font-size: 22px; font-weight: 500; letter-spacing: -.3px">Oefeningen</h1></header>' + zoek + f'<section style="margin: 16px 12px 0; border-radius: 24px; overflow: hidden; background: {g("s")}; {g("sh")}">' + rij('Barbell Bench Press', 'Borst, halterstang', f'klein-bench-{thema}.webp') + rij('Barbell Squat', 'Quadriceps, halterstang', f'klein-squat-{thema}.webp') + rij('Ab Roller', 'Buik, lichaamsgewicht', None, True) + '</section>'

    return [
        ('174', 'squat', 'Een oefening met video', 890, blad(890, sq())),
        ('175', 'bench-press', 'Hetzelfde bij een oefening op een bank', 860, blad(860, head('Barbell Bench Press') + tabs + video(f'bench-{thema}.webp', 'Barbell Bench Press') + wat('Barbell Bench Press', 'Halterstang') + spieren('Borst', ['Schouders', 'Triceps']) + uitleg(B) + pr)),
        ('176', 'gepauzeerd', 'Een tik zet hem stil', 890, blad(890, sq(True))),
        ('177', 'zonder-video', 'Een oefening zonder video: de foto\'s van nu', 800, blad(800, head('Ab Roller') + tabs + oud + wat('Ab Roller', 'Lichaamsgewicht') + spieren('Buik', ['Schouders']) + uitleg(P) + pr)),
        ('178', 'lijst', 'In de lijst: een stilstaand beeld uit de video', 420, blad(420, lijst)),
        # De beelden komen uit overzicht.py.
        ('179', 'de-honderd', 'Alle bewegingen', 18480, f'<div style="max-width: 1200px; background: {g("s")}">' + ''.join(f'<img src="honderd-{i}-{thema}.webp" alt="Twintig oefeningen die bewegen, deel {i} van 21" style="display: block; width: 100%">' for i in range(1, 22)) + '</div>'),
    ]


A, L = schermen(DARK, 'donker'), schermen(LIGHT, 'licht')
index = ''
for (nr, k, naam, h, d), (_, _, _, _, l) in zip(A, L):
    for th, html in (('donker', d), ('licht', l)):
        with open(os.path.join(DOEL, f'{nr}-{k}-{th}.html'), 'w', encoding='utf-8', newline='\n') as f:
            f.write(HEAD + f'<title>{nr}. {naam}</title>' + html + '\n')
    index += f'<section><h2>{nr}. {naam}</h2><div class="paar">{d}{l}</div></section>\n'

# De letters uit de app zelf, zodat de bladzijde ook zonder internet klopt.
letters = '<style>' + ''.join(f'@font-face{{font-family:Geist;font-weight:{g};src:url(../../../assets/fonts/Geist-{n}.ttf)}}' for g, n in ((400, 'Regular'), (500, 'Medium'), (600, 'SemiBold'), (700, 'Bold'))) + '</style>'
stijl = '''<style>body{background:#fff}main{padding:28px 24px 60px;font-family:Geist,sans-serif;color:#1B2130;max-width:1160px;margin:auto;font-size:16px;line-height:1.5}h1{font-size:30px;font-weight:600;margin:0 0 6px;letter-spacing:-.5px}main>p{margin:0 0 16px;max-width:680px;color:#5E6675}.paar{display:flex;flex-wrap:wrap;gap:24px;align-items:flex-start}section h2{}main>section>h2{margin:44px 0 12px;font-size:20px;font-weight:600}
#zaal{border-radius:24px;overflow:hidden;position:relative;aspect-ratio:4/3;max-width:760px;touch-action:none;cursor:grab;border:1px solid #E1E4EA}#zaal canvas{display:block;width:100%;height:100%}.knoppen{display:flex;flex-wrap:wrap;gap:8px;margin:14px 0 0}.knoppen button{min-height:44px;padding:0 18px;border:0;border-radius:22px;background:#EBEEF3;color:#1B2130;font-weight:600;cursor:pointer}.knoppen button[aria-pressed=true]{background:#1B2130;color:#fff}.knoppen i{width:12px}</style>'''
BRON = os.path.dirname(os.path.abspath(__file__))
lees = lambda n: open(os.path.join(BRON, n), encoding='utf-8').read()
scene = ''.join(lees(n + '.js') for n in ('beweeg', 'toestellen', 'houding', 'oefeningen', 'spieren', 'bewegingen', 'figuur')) + 'window.FitInfo=' + lees('figuur.json') + ';window.FitBuf=Uint8Array.from(atob("' + base64.b64encode(open(os.path.join(BRON, 'figuur.bin'), 'rb').read()).decode() + '"),(c)=>c.charCodeAt(0)).buffer;'
speler = '''
(function(){
  const box=document.getElementById('zaal'), c=box.querySelector('canvas'); let S=null;
  try{ S=FitFiguur.create(c,window.FitInfo,window.FitBuf); }catch(e){ console.error(e); }
  if(!S){ box.innerHTML='<img src="squat-donker.webp" alt="Barbell Squat" style="width:100%;height:100%">'; return; }
  let move='squat', theme='donker', play=!matchMedia('(prefers-reduced-motion: reduce)').matches, t=0, last=0, yaw=0, pitch=0, grab=null, dirty=true, scale=1, slow=0;
  const size=()=>{ const w=Math.max(240,Math.round(Math.min(760,box.clientWidth)*Math.min(2,devicePixelRatio||1)*scale)); c.width=w; c.height=Math.round(w*.75); dirty=true; };
  const mark=()=>document.querySelectorAll('.knoppen button[data-k]').forEach(b=>{ const [k,v]=b.dataset.k.split(':'); b.setAttribute('aria-pressed',String(({move,theme})[k]===v)); });
  document.querySelector('.knoppen').onclick=e=>{ const b=e.target.closest('button'); if(!b) return; if(b.id==='speel'){ play=!play; b.textContent=play?'Pauze':'Speel af'; } else if(b.id==='recht'){ yaw=pitch=0; } else { const [k,v]=b.dataset.k.split(':'); if(k==='move'){ move=v; t=0; } else theme=v; mark(); } dirty=true; };
  const kies=document.getElementById('welke'); kies.value=move; kies.onchange=()=>{ move=kies.value; t=0; dirty=true; };
  document.getElementById('speel').textContent=play?'Pauze':'Speel af';
  box.onpointerdown=e=>{ grab=[e.clientX,e.clientY,yaw,pitch]; box.setPointerCapture(e.pointerId); };
  box.onpointermove=e=>{ if(!grab) return; yaw=grab[2]-(e.clientX-grab[0])*.45; pitch=grab[3]+(e.clientY-grab[1])*.3; dirty=true; };
  box.onpointerup=box.onpointercancel=()=>{ grab=null; };
  let zicht=true; new IntersectionObserver(x=>{ zicht=x[0].isIntersecting; }).observe(box);
  // Trage videokaart: kleiner tekenen tot het weer vlot loopt.
  function tik(now){ const dt=Math.min(.1,(now-last)/1000||0); last=now; if(zicht&&(play||dirty)){ if(play) t+=dt; S.draw(move,theme,t,{yaw,pitch}); dirty=false; if(play&&dt>.045&&scale>.45){ if(++slow>8){ scale*=.8; slow=0; size(); } } else slow=0; } requestAnimationFrame(tik); }
  new ResizeObserver(size).observe(box); size(); mark(); requestAnimationFrame(tik);
})();'''
with open(os.path.join(DOEL, 'index.html'), 'w', encoding='utf-8', newline='\n') as f:
    f.write(HEAD + '<meta name="viewport" content="width=device-width,initial-scale=1"><title>FitLog, ronde 19</title>' + letters + stijl + '<main><h1>Ronde 19: bewegende oefeningen</h1><p>De nieuwe figuur. Sleep om rond de figuur te kijken. In de app blijft de camera stil.</p>'
            + '<div id="zaal"><canvas aria-label="De 3D-omgeving"></canvas></div><div class="knoppen"><select id="welke" aria-label="Oefening">' + ''.join(f'<option value="{k}">{n}</option>' for k, n in sorted(json.loads(lees('oefeningen.json')).items(), key=lambda x: x[1])) + '</select><i></i><button data-k="theme:donker">Donker</button><button data-k="theme:licht">Licht</button><i></i><button id="speel">Pauze</button><button id="recht">Vaste stand</button></div>'
            + index + '</main><script>' + scene + '</script><script>' + speler + '</script>\n')
print(', '.join(x[0] for x in A))
