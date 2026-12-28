# Alle bewegingen naast elkaar, per twintig: bewegend in een geanimeerde webp.
#   python overzicht.py <map voor losse beelden> <uitvoermap> [donker licht]      (VAN=100 slaat de eerste honderd over)
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageDraw, ImageFont

HIER = os.path.dirname(os.path.abspath(__file__))
WORTEL = os.path.abspath(os.path.join(HIER, '..', '..', '..', '..'))
LOS, UIT = sys.argv[1:3]
THEMA = {'donker': ('#1A202B', '#F1F3F7'), 'licht': ('#FFFFFF', '#1B2130')}
N, W, H, TEKST, KOL, PER = 30, 240, 180, 40, 5, 20
os.makedirs(LOS, exist_ok=True)
os.makedirs(UIT, exist_ok=True)
NAAM = json.load(open(os.path.join(HIER, 'oefeningen.json'), encoding='utf-8'))


def duur(m):
    b = open(os.path.join(WORTEL, 'assets', 'figure', m + '.move'), 'rb').read()
    return sum(json.loads(b[4:4 + int.from_bytes(b[:4], 'little')])['seconds'])


def regels(naam, f):
    r = ['']
    for woord in naam.split():
        if f.getlength((r[-1] + ' ' + woord).strip()) > W - 16 and r[-1]:
            r.append('')
        r[-1] = (r[-1] + ' ' + woord).strip()
    return r[:2]


def blad(t, nr, ids):
    grond, inkt = THEMA[t]
    f = ImageFont.truetype(os.path.join(WORTEL, 'assets', 'fonts', 'Geist-Medium.ttf'), 15)
    leeg = Image.new('RGB', (KOL * W, -(-len(ids) // KOL) * (H + TEKST)), grond)
    d = ImageDraw.Draw(leeg)
    for i, m in enumerate(ids):
        for j, x in enumerate(regels(NAAM[m], f)):
            d.text((i % KOL * W + W / 2, i // KOL * (H + TEKST) + H + 2 + j * 17), x, inkt, f, anchor='ma')
    beelden = []
    for k in range(N):
        b = leeg.copy()
        for i, m in enumerate(ids):
            b.paste(Image.open(f'{LOS}/{m}-{t}-{k}.png').convert('RGB'), (i % KOL * W, i // KOL * (H + TEKST)))
        beelden.append(b)
    beelden[0].save(f'{UIT}/honderd-{nr}-{t}.webp', save_all=True, append_images=beelden[1:], duration=100, loop=0, quality=62, method=3)


if __name__ == '__main__':
    van = int(os.environ.get('VAN', 0))
    ids = list(NAAM)[van:]
    themas = sys.argv[3:] or list(THEMA)
    jobs = [dict(name=f'{m}-{t}-{k}', move=m, theme=t, s=duur(m) * k / N, w=W, h=H) for m in ids for t in themas for k in range(N)]
    lijst = os.path.join(LOS, 'jobs.txt')
    open(lijst, 'w', encoding='utf-8').write('\n'.join(map(json.dumps, jobs)))
    print(subprocess.run([sys.executable, os.path.join(HIER, 'render.py'), LOS, 'proef', lijst], capture_output=True, text=True).stdout)
    with ThreadPoolExecutor(5) as p:
        list(p.map(lambda a: blad(*a), [(t, (van + i) // PER + 1, ids[i:i + PER]) for t in themas for i in range(0, len(ids), PER)]))
