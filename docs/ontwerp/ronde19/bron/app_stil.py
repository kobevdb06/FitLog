# Maakt de stilstaande beelden voor de app: de eerste stand van elke beweging, groot en klein, donker en licht.
#   python app_stil.py
#   python app_stil.py namen.txt      (alleen de bewegingen in dat bestand)
import json
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL = os.path.join(HIER, '..', '..', '..', '..', 'assets', 'figure')
THEMA = {'donker': 'dark', 'licht': 'light'}
NAMEN = open(sys.argv[1], encoding='utf-8').read().split() if len(sys.argv) > 1 else json.load(open(os.path.join(HIER, 'oefeningen.json'), encoding='utf-8'))
jobs = [dict(name=f'{m}_{THEMA[t]}', move=m, theme=t, s=0, w=1080, h=810) for m in NAMEN for t in THEMA]
with tempfile.TemporaryDirectory() as uit:
    lijst = os.path.join(uit, 'jobs.txt')
    with open(lijst, 'w', encoding='utf-8') as f:
        f.write('\n'.join(json.dumps(j) for j in jobs))
    subprocess.run([sys.executable, os.path.join(HIER, 'render.py'), uit, 'proef', lijst], check=True)

    def bewaar(j):
        im = Image.open(os.path.join(uit, j['name'] + '.png')).convert('RGB')
        im.save(os.path.join(DOEL, j['name'] + '.webp'), quality=82, method=5)
        im.crop((135, 0, 945, 810)).resize((160, 160), Image.LANCZOS).save(os.path.join(DOEL, j['name'] + '_thumb.webp'), quality=85, method=5)

    with ThreadPoolExecutor(6) as p:
        list(p.map(bewaar, jobs))
