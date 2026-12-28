# Geeft de figuur ook een nekspier, voor de nekoefeningen. Past figuur.bin en figuur.json aan; na figuur_uit.py een keer draaien.
#   python nek.py
import json
import os
import struct

HIER = os.path.dirname(os.path.abspath(__file__))
bin_, js = os.path.join(HIER, 'figuur.bin'), os.path.join(HIER, 'figuur.json')
info = json.load(open(js, encoding='utf-8'))
assert 'nek' not in info['spieren'], 'de nekspier zit er al in'
b, st, nr = bytearray(open(bin_, 'rb').read()), info['stap'], len(info['spieren'])


def ss(a, c, x):
    t = min(1, max(0, (x - a) / (c - a)))
    return t * t * (3 - 2 * t)


n = 0
for k in range(info['punten']):
    o = k * st
    x, y, z = (c / 16000 for c in struct.unpack_from('<3h', b, o))
    # Alleen de hals: onder de kaak, boven de monnikskap, en niet het haar of de short (die hebben een andere stof).
    if b[o + 25] or abs(x) > .085:
        continue
    w = round(255 * ss(1.452, 1.478, y) * (1 - ss(1.545, 1.575, y)) * (1 - ss(.070, .095, z)))
    # Een punt hoort bij hoogstens twee spieren: de zwakste maakt plaats.
    zwak = 0 if b[o + 22] < b[o + 23] else 1
    if w > b[o + 22 + zwak]:
        b[o + 20 + zwak], b[o + 22 + zwak] = nr, w
        n += 1
info['spieren'].append('nek')
open(bin_, 'wb').write(b)
open(js, 'w', encoding='utf-8', newline='').write(json.dumps(info))
print(n, 'punten in de nek')
