# Rendert beelden van de figuur met Chromium zonder venster.
#   python render.py <uitvoermap> proef <bestand>            enkele standen uit een bestand met een JSON-regel per beeld
#   python render.py <uitvoermap> lus <move> <thema> [fps] [w] [h]
import glob
import http.server
import json
import os
import subprocess
import sys
import tempfile
import threading
import time

HIER = os.path.dirname(os.path.abspath(__file__))
UIT = os.path.abspath(sys.argv[1])
os.makedirs(UIT, exist_ok=True)

wat = sys.argv[2]
jobs = []
if wat == 'proef':
    for j in open(sys.argv[3], encoding='utf-8').read().split('\n'):
        if j.strip():
            jobs.append(json.loads(j))
else:
    m, th = sys.argv[3:5]
    fps = int(sys.argv[5]) if len(sys.argv) > 5 else 30
    w = int(sys.argv[6]) if len(sys.argv) > 6 else 720
    h = int(sys.argv[7]) if len(sys.argv) > 7 else 540
    kop = open(os.path.join(HIER, '../../../../assets/figure', m + '.move'), 'rb').read()
    lengte = sum(json.loads(kop[4:4 + int.from_bytes(kop[:4], 'little')])['seconds'])
    for i in range(round(lengte * fps)):
        jobs.append(dict(name=f'{m}-{th}-{i:03d}', move=m, theme=th, s=i / fps, w=w, h=h))

klaar = threading.Event()


class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=HIER, **k)

    def log_message(self, *a):
        pass

    def do_GET(self):
        if self.path == '/jobs':
            b = json.dumps(jobs).encode()
            self.send_response(200)
            self.send_header('Content-Length', str(len(b)))
            self.end_headers()
            self.wfile.write(b)
        else:
            super().do_GET()

    def do_POST(self):
        b = self.rfile.read(int(self.headers.get('Content-Length', 0)))
        if self.path.startswith('/beeld/'):
            with open(os.path.join(UIT, os.path.basename(self.path) + '.png'), 'wb') as f:
                f.write(b)
        elif self.path == '/log':
            print(b.decode())
        elif self.path == '/klaar':
            klaar.set()
        self.send_response(200)
        self.send_header('Content-Length', '0')
        self.end_headers()


srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H)
threading.Thread(target=srv.serve_forever, daemon=True).start()
exe = sorted(glob.glob(os.path.expandvars(r'%LOCALAPPDATA%\ms-playwright\chromium_headless_shell-*\*\*headless*shell*.exe')))[-1]
t0 = time.time()
with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as prof:
    p = subprocess.Popen([exe, '--headless', '--use-angle=d3d11', '--enable-gpu', '--ignore-gpu-blocklist', '--no-first-run',
                          f'--user-data-dir={prof}', '--remote-debugging-port=0', f'http://127.0.0.1:{srv.server_port}/render.html'],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    ok = klaar.wait(280)
    p.terminate()
    p.wait()
print('klaar' if ok else 'TIJD OP', len(jobs), 'beelden in', round(time.time() - t0, 1), 's')
