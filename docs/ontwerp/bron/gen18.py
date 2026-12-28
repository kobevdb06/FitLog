# Ronde 18: de filter bij het kiezen van een oefening, met een lichaam in plaats van woorden.
#   python gen18.py <map met gen.py tot gen17.py en teken5.py tot teken18.py>
# Draaien vanuit de hoofdmap van het project: de plaatjes komen uit assets/exercises.
import base64 as _b18
import os as _os18
import sys as _sys18

OUT18 = _sys18.argv[1]
# Round seventeen throws its helpers away; keep them, round eighteen draws with them.
HELP17 = {}
_x17 = "exec(compile(_src17, 'teken17.py', 'exec'), _ns)"
_g17 = open(_os18.path.join(OUT18, 'gen17.py'), encoding='utf-8').read()
assert _g17.count(_x17) == 1
exec(_g17.replace(_x17, _x17 + '; HELP17[_sfx] = _ns'))
sheets.clear()
NAMES18 = {}
N18 = [0]
# The body of round one: the later rounds gave its names to icons.
_g1 = open(_os18.path.join(OUT18, 'gen.py'), encoding='utf-8').read()
BODY18 = {}
exec(_g1[_g1.index('FRONT = {'):_g1.index('def body(parts')], BODY18)

EX18 = {
    'situp': ('3/4 Sit-Up', 'buik, lichaamsgewicht', '5f0611d0-5763-5e54-b2a9-518ab5f619a3'),
    'ham90': ('90/90 Hamstring', 'hamstrings, lichaamsgewicht', 'a37d45f4-d5e6-52d7-92e2-11c9d35374f7'),
    'roller': ('Ab Roller', 'buik, overig', 'fce70ab6-1d83-564e-a766-366efe547483'),
    'crunch': ('Ab Crunch Machine', 'buik, machine', '397448ec-a9fc-5372-93c2-07d27554d257'),
    'bike': ('Air Bike', 'buik, lichaamsgewicht', 'fe2bd77d-64b5-539b-ba8e-b5350eb9ac80'),
    'hammer': ('Alternate Hammer Curl', 'biceps, dumbbells', '68d289a4-8cdc-5471-823b-c2ca9fd61424'),
    'cableshoulder': ('Alternating Cable Shoulder Press', 'schouders, kabel', '3827e8d1-214c-5aa5-8e02-2ee5b6590d22'),
    'ketrow': ('Alternating Kettlebell Row', 'bovenrug, kettlebells', '5678659a-748f-53f9-bbf4-f60a6af43119'),
    'deadlift': ('Barbell Deadlift', 'onderrug, halterstang', 'da95aabe-f02f-5c8e-9c9e-892db5da3379'),
    'shrug': ('Barbell Shrug', 'trapezius, halterstang', '629cd12c-90cc-556e-b532-a5566288c189'),
    'row': ('Bent Over Barbell Row', 'bovenrug, halterstang', '4a8255e5-4222-555e-8e08-05b66471775a'),
    'pushdown': ('Cable Incline Pushdown', 'lats, kabel', '20a6b2e3-3fd7-5052-a0f4-c13791ced854'),
    'close': ('Close-Grip Front Lat Pulldown', 'lats, kabel', '39eeb68b-e938-547b-ae81-799676a2c920'),
    'elevated': ('Elevated Cable Rows', 'lats, kabel', 'a4ceb28a-55c8-5e07-9b05-5fae8d8b240e'),
    'kneel': ('Kneeling High Pulley Row', 'lats, kabel', '6f55f1c4-a563-5574-9e99-b38d28bbb3d4'),
    'onearm': ('One Arm Lat Pulldown', 'lats, kabel', 'eb2636e3-cfd8-5225-9b35-f9e3b0d1ad1c'),
    'rope': ('Rope Straight-Arm Pulldown', 'lats, kabel', 'f2b1d360-e5a1-55a5-acbd-8206c26291f0'),
    'pullup': ('Pullups', 'lats, lichaamsgewicht', 'd1a72e38-0193-5820-a682-c8cb03ee4541'),
    'seated': ('Seated Cable Rows', 'bovenrug, kabel', '7a528b1b-c6c6-5855-adb3-94a993bffc87'),
    'tbar': ('T-Bar Row with Handle', 'bovenrug, halterstang', 'ec3359e4-2107-56ea-b06e-44d0a6adc1b3'),
    'vbar': ('V-Bar Pulldown', 'lats, kabel', '495c4ada-b744-58ce-a8f1-58b017206ab5'),
    'wide': ('Wide-Grip Lat Pulldown', 'lats, kabel', 'cc65a996-46cc-53fa-9e18-17942879ee7f'),
    'lateral': ('Side Lateral Raise', 'schouders, dumbbells', '6023f492-a0e8-5a26-be59-fa7a8d18998f'),
    'arnold': ('Arnold Dumbbell Press', 'schouders, dumbbells', 'f572670f-2284-5682-b87d-2f88e43ed018'),
    'dbpress': ('Dumbbell Shoulder Press', 'schouders, dumbbells', 'f973f3f5-6650-54c3-a3d7-c025483a0aef'),
    'face': ('Face Pull', 'schouders, kabel', '4b693ef2-7805-5903-bf5a-6d2d29cdc15f'),
    'machpress': ('Machine Shoulder Press', 'schouders, machine', '10963814-fb3e-5050-8896-802963e59f76'),
    'bench': ('Barbell Bench Press', 'borst, halterstang', '06b653cb-e0ed-597f-9b1a-d7a95fe355e3'),
    'legpress': ('Leg Press', 'quadriceps, machine', '862ad7f5-2513-50c2-a73b-3d955286afc9'),
    'calf': ('Standing Calf Raises', 'kuiten, machine', '01068995-7eb6-5763-85cb-369d18f89b8a'),
    'squat': ('Barbell Squat', 'quadriceps, halterstang', '4ccd959a-eb77-57f5-81d1-6e7d73a2859c'),
}
THUMB18 = lambda uid: 'data:image/webp;base64,' + _b18.b64encode(open(f'assets/exercises/{uid}_thumb.webp', 'rb').read()).decode()

_src18 = open(_os18.path.join(OUT18, 'teken18.py'), encoding='utf-8').read()
for _sfx in ('Donker', 'Licht'):
    _ns = {**HELP17[_sfx], **globals(), **{k: v for k, v in HELP17[_sfx].items() if k != 'NAMES18'}}
    exec(compile(_src18, 'teken18.py', 'exec'), _ns)

GROEPEN18 = [
    ('De nieuwe filter', ['Alles', 'Rug', 'Lats', 'Benen', 'Materiaal', 'Gescrold']),
    ('Ook op deze schermen', ['Vervangen', 'Favorieten', 'Niets', 'Spier']),
]
BY18 = {f: b for f, _, b in sheets}
TALL18 = {f: TALL[f] for f in BY18}
