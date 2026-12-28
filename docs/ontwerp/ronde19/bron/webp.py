# Maakt van de beelden van render.py een geanimeerde webp, een stilstaand beeld en een klein plaatje.
#   python webp.py <map met beelden> <docs/ontwerp/ronde19> <squat of bench> <donker of licht>
import glob
import sys

from PIL import Image

VAN, DOEL, m, t = sys.argv[1:5]
im = [Image.open(x).convert('RGB') for x in sorted(glob.glob(f'{VAN}/{m}-{t}-*.png'))]
im[0].save(f'{DOEL}/{m}-{t}.webp', save_all=True, append_images=im[1:], duration=[34, 33, 33] * (len(im) // 3), loop=0, quality=80, method=4)
im[0].crop((90, 0, 630, 540)).resize((160, 160), Image.LANCZOS).save(f'{DOEL}/klein-{m}-{t}.webp', quality=85)
if m == 'squat':
    im[30].save(f'{DOEL}/stil-{m}-{t}.webp', quality=88)
