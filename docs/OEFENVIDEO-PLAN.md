# Plan: video's bij de oefeningen (ronde 19)

*28 december 2026. Goedgekeurd als live 3D (weg B). De 100 bekendste oefeningen zijn in de app gebouwd (DECISIONS 393), daarna nog 29 bewegingen (DECISIONS 394).*

Bij het bekijken van een oefening wisselen nu twee foto's elkaar af, elk 0,7 seconde. In de plaats komt een korte 3D-video die
de hele beweging toont, met de werkende spieren in het blauw.

Bekijken: `docs/ontwerp/ronde19/index.html` (de 3D-omgeving om zelf rond te draaien, en tekening 174 tot 179).

Opnieuw maken, in `docs/ontwerp/ronde19/bron`: `meet.js` (narekenen), `app_uit.js` en `app_stil.py` (voor de app), `overzicht.py` en `teken19.py` (de tekeningen). Op het canvas: pagina `ronde19`.

## Hoe het nu werkt

- 876 oefeningen, 873 daarvan met twee foto's. Samen met de kleine plaatjes is dat ongeveer 16 MB.
- De app speelt ze zelf af (`exercise_image.dart`). Een tik zet ze stil. Vraagt je telefoon om minder beweging, dan staan ze stil.
- In lijsten staat altijd een stilstaand plaatje, zodat scrollen vlot blijft.
- Eigen oefeningen gebruiken je eigen twee foto's.

## De mogelijke wegen

| Weg | Voordeel | Nadeel |
|---|---|---|
| **A. Vooraf gemaakte video, in de app** | Werkt offline, ziet er overal hetzelfde uit, speelt op de videochip van de telefoon | Elke video neemt plaats in |
| B. 3D live in de app | Zelf ronddraaien, en één figuur voor alle oefeningen | De telefoon tekent elk beeld zelf. Vlot met driehoekjes, te traag met de scène van nu. Batterij niet gemeten |
| C. Video's los downloaden | De app blijft klein | Werkt niet meteen offline. FitLog gaat nu alleen voor een paar gekozen functies het internet op |
| D. Kant-en-klare video's kopen | Snel | Kost geld, andere stijl, en een licentie die je moet blijven volgen |

**Aanrader: B, met een figuur van driehoekjes.** Dat spaart veruit het meeste opslag (zie hieronder) en is op de reservetelefoon
vlot genoeg. Lukt het inbouwen niet of kost het te veel batterij, dan wordt het A. De bewegingen zijn voor allebei dezelfde.

Gemeten op 28 december 2026 op de reservetelefoon (Xiaomi 12T), beeld van 984 bij 738 pixels:

| Methode | Tijd per beeld | Op het scherm |
|---|---|---|
| De scène van nu, elk punt berekend, in Chrome | 123 ms (squat), 169 ms (bench press) | veel te traag |
| Dezelfde scène op driekwart scherpte, in een Flutter-proefje | 80 en 107 ms | 9 tot 12 beelden per seconde |
| Driehoekjes, 104.000 stuks, met schaduw, in Chrome | 14 ms | 60 beelden per seconde |
| Driehoekjes, 288.000 stuks, met schaduw, in Chrome | 15 ms | 60 beelden per seconde |

- Voor vlotte beweging mag een beeld hoogstens 33 ms duren (30 per seconde).
- In het Flutter-proefje bleef het beeld bovendien lang leeg bij het opstarten. In de eerste 40 seconden is geen enkel beeld geteld. De oorzaak is niet uitgezocht.
- De driehoekjes waren losse, eenvoudige vormen in de houding van de squat: genoeg om de snelheid te meten, nog geen echte figuur.
- Driehoekjes binnen Flutter zelf: bewezen, zie *De proef in Flutter*. Dat ging met eigen Android-code, dus `flutter_scene` (dat een nieuwere Flutter vraagt [1]) is niet nodig.

Ronddraaien kan bij B, maar hoeft niet. Het weglaten spaart geen opslag: bij A zit het er sowieso niet in, bij B kost het niets extra.

### Waarmee maken we de video's?

| Gereedschap | Licentie | Oordeel |
|---|---|---|
| **Onze eigen scène** | Alles zelf geschreven, geen model of beweging van een ander | De eerste versie. Vervangen door de rij hieronder, het bestand is weg |
| Blender met een figuur van MakeHuman (MPFB) | Wat je met Blender maakt is van jou [2]. De basisfiguur is CC0, dus vrij te gebruiken [3] | **Gekozen op 28 december 2026.** Blender 5.3.1 en MPFB 2.0.18 zijn geïnstalleerd |
| Mixamo (figuren en bewegingen van Adobe) | Volgens de FAQ gratis, ook commercieel, maar je mag de losse bestanden niet doorgeven [4] | Niet nodig. Die FAQ kon ik alleen via het forum van Adobe lezen |
| SMPL en AMASS (opgenomen bewegingen) | AMASS is alleen voor onderzoek, niet commercieel [5] | Niet gebruiken |
| Z-Anatomy (echte spieren in 3D) | CC BY-SA 4.0: naam vermelden en onder dezelfde licentie delen. Sommige stukken zijn niet commercieel [6] | Niet gebruiken |

### De nieuwe figuur

Gekozen op 28 december 2026. De squat en de bench press zijn goedgekeurd.

- Een volwassen, gespierd lichaam in één egale kleur, met zichtbare buikspieren, echte handen, een rustig gezicht en kort haar.
- Een losse sportbroek tot halverwege de dij en schoenen. Op de stof is het blauw zwakker.
- 80.765 driehoekjes, 1,6 MB en ongeveer 1 MB ingepakt.
- De bewegingen worden berekend in `bron/beweeg.js`, het tekenen in de browser gebeurt in `bron/figuur.js`, in de app in `FigureRenderer.kt`.

Voor de app: `node bron/app_uit.js ../../../../assets/figure` en `python bron/app_stil.py`, vanuit de map `bron`.

Opnieuw maken: in Blender eerst `bron/figuur_basis.py`, dan `bron/figuur_uit.py`, dan `bron/nek.py`. Daarna `render.py`, `webp.py` en `teken19.py`.
`node bron/meet.js` rekent de houdingen na.

Nagerekend op de figuur zelf:

| | Squat | Bench press |
|---|---|---|
| Buiging | knie 166 naar 53 graden, romp 9 naar 35 graden voorover | elleboog 166 naar 60 graden |
| Stang | blijft boven het midden van de voet | raakt onderaan bijna de borst (1 mm) |
| Raakt waar het moet | voeten op de vloer, stang op de rug | hoofd, rug en billen op de bank (hooguit 1,5 cm in het kussen), voeten op de vloer |
| Grootste sprong tussen twee beelden | 4,5 cm | 2,6 cm |

## Hoe groot wordt de app?

Gemeten op de twee voorbeelden, 720 bij 540 pixels, 30 beelden per seconde, ongeveer 3 seconden:

| Soort bestand | Per video |
|---|---|
| **MP4 (H.264)** | 100 tot 200 kB, naargelang de kwaliteit (gemeten op de donkere) |
| Geanimeerde webp, zoals nu | 440 tot 620 kB |

**Live 3D (weg B) tegenover video (weg A):**

| Hoeveel oefeningen | Video, donker en licht | Live 3D |
|---|---|---|
| 30 | ongeveer 9 MB | 1 tot 1,5 MB |
| 200 | ongeveer 60 MB | 2 tot 3 MB |
| Alle 876 | ongeveer 260 MB | 4 tot 9 MB |

De figuur met de stang en de bank is ongeveer 1,1 MB ingepakt, één keer voor alles samen. Een beweging is een klein bestand met
33 houdingen, 3 tot 9 kB ingepakt (gemeten: bench press 3, squat 9). De rest van de tabel is daaruit gerekend.

**Kleinere video's** (squat, gemeten, donker / licht):

| Beeld | 30 beelden per seconde | 15 beelden per seconde |
|---|---|---|
| 720 bij 540 | 121 / 172 kB | 78 / 106 kB |
| 560 bij 420 | 74 / 109 kB | 49 / 69 kB |

Kleiner beeld spaart ongeveer 40 procent, maar is minder scherp. 15 beelden per seconde beweegt zichtbaar minder vloeiend.

De foto's van nu nemen ongeveer 16 MB in, waarvan 2,5 MB kleine plaatjes voor de lijsten.

Bij video hebben donker en licht elk een eigen bestand, anders past de achtergrond niet bij het scherm. Reken dus op ongeveer 0,3 MB per
oefening met MP4:

| Hoeveel video's | Erbij in de app |
|---|---|
| 30, de eerste groep | ongeveer 9 MB |
| 100 | ongeveer 30 MB |
| 200 | ongeveer 60 MB |
| Alle 876 apart | ongeveer 260 MB, te veel |

De app is nu 67 MB. Google Play staat 500 MB toe voor de basis van een app, maar boven 200 MB
krijgt wie op mobiele data installeert een waarschuwing [7]. **Voorstel als het video wordt: niet boven 60 MB aan video's gaan, en
alles meeleveren.** Los downloaden is dan niet nodig. De twee grote foto's van een oefening kunnen weg zodra ze een video heeft.

## De proef in Flutter

Op 28 december 2026 getest met een los appje op de reservetelefoon (Xiaomi 12T, Android 15). De tekencode
van het appje zit nu in FitLog zelf (`FigureRenderer.kt`).

Hoe het werkt: ongeveer 270 regels eigen Android-code tekenen de figuur met OpenGL ES 3 in een gewoon Flutter-vak (`Texture`). Er is geen
extra pakket nodig. De app rekent geen oefening uit; ze leest de houdingen en vult de beelden ertussen in. Het grootste verschil met
de regels zelf is 2,5 mm.

| Gemeten bij 1148 beeldpunten breed | Squat | Bench press |
|---|---|---|
| Beelden per seconde, gevraagd 60 | 60 | 60 |
| Beelden te laat, in 7 seconden | 0 | 0 |
| Beelden per seconde, gevraagd 30 | 30 | niet gemeten |
| Rekentijd per beeld (processor, meestal) | 1,1 ms | 1,7 ms |
| Tijd als de app op de videochip wacht (meestal) | 17 ms | 19 ms |

- De figuur staat er in minder dan 0,1 seconde nadat het scherm opent (35 ms gemeten, 101 ms bij de allereerste keer).
- De laatste rij is een bovengrens: de videochip draait dan op een lage stand. Ze zegt wel dat een zwakkere telefoon geen 60 haalt. Daar is 30 beelden per seconde de veilige keuze.
- Acht keer weggaan en terugkomen: acht keer juist getekend. Op de emulator bleef het scherm toen soms zwart. In FitLog is dat opnieuw bekeken, zie *Gebouwd*.
- De hele proefapp gebruikte 276 MB geheugen. Hoeveel daarvan van de figuur komt, is niet apart gemeten.
- **Batterij: niet gemeten.** Kobe sloeg die test op 28 december 2026 over. Voorstel: standaard 30 beelden per seconde, want dan tekent de telefoon half zo vaak.

## Batterij en vlot spelen

- Er beweegt er nooit meer dan één, en alleen als je hem ziet. Ga je naar een ander tabblad of een andere app, dan stopt het tekenen.
- Geen geluid, dus muziek van een andere app speelt gewoon door.
- Elke lus begint en eindigt met de figuur die even stilstaat.
- Als het toch video wordt: H.264 is een vaste eis voor Android vanaf versie 6 [8], FitLog begint bij Android 8, en afspelen gaat met `video_player`, dat op Android ExoPlayer gebruikt [9].

## Het ontwerp van de 3D-omgeving

- **Figuur.** Een neutraal, gespierd lichaam in grijsblauw, met kort haar, een losse sportbroek en schoenen. Het is geen bestaand persoon.
- **Ruimte.** Geen zaal en geen decor. De achtergrond is precies de kleur van de kaart: `#1A202B` donker, `#FFFFFF` licht.
- **Vloer.** Eén rond podium, een tint anders dan de kaart, met een zachte schaduw.
- **Licht.** Eén groot, zacht licht van schuin boven. In het donker een dunne rand licht langs de figuur, zodat hij loskomt.
- **Spieren.** De hoofdspier is vol accentblauw (`#8DB0FF` donker, `#2563EB` licht). Spieren die meehelpen hebben dezelfde kleur, maar zwakker. De bolletjes bij *Spieren* onder de video krijgen dezelfde twee tinten.
- **Materiaal.** Lichte stalen stang, donkere schijven, donkere bank. Nooit blauw, geen merken. Dumbbells, kabelstation en machines komen in dezelfde drie materialen.
- **Camera.** Stil, schuin van voren. De hoek kies je per beweging zo dat de werkende spier zichtbaar is. Beeld 4:3.
- **Beweging.** Rustig zakken (1,5 s), even stil (0,2 s), vlotter omhoog (1,1 s), even stil (0,4 s).

| Nr | Tekening |
|---|---|
| 174 | Een oefening met video (squat) |
| 175 | Hetzelfde op een bank (bench press) |
| 176 | Een tik zet hem stil; de knop staat rechts onder, naast de figuur |
| 177 | Een oefening zonder video: het vak is even groot, met de foto's van nu |
| 178 | In de lijst: een stilstaand beeld uit de video |

De tekst *Tik om te pauzeren* verdwijnt. Voor wie een schermlezer gebruikt, blijft er een beschrijving.

## Juiste en veilige uitvoering

Een beweging wordt niet op het oog gemaakt, maar uit regels berekend: botten met een vaste lengte, en per oefening een paar
vaste punten. Bij de squat blijft de stang bijvoorbeeld boven het midden van de voet.

Per oefening, voor ze in de app komt:

1. **Regels opschrijven** uit de uitleg van de oefening en de twee foto's van nu.
2. **Narekenen**: hoeken van knie, heup en elleboog, en of er niets verspringt.
3. **Van voren, opzij en achteren bekijken**, naast de foto's.
4. **Jij keurt haar goed.** Bij twijfel blijft de foto staan.

Ik ben geen kinesist. Voor de app in Google Play komt, is het verstandig dat een trainer of kinesist de video's één keer bekijkt.

## Een beweging delen

- De basis is een **beweging met instellingen**: breedte van de greep, stand van de voeten, hoek van de bank, stang of dumbbells. Een smalle bench press is dan een kleine aanpassing, geen nieuwe video vanaf nul.
- Twee oefeningen delen **dezelfde video** alleen als je precies hetzelfde zou zien. Dat zal zelden zijn. Anders krijgt elke oefening een eigen video of houdt ze haar foto's.
- In de app komt een klein lijstje dat zegt welke oefening welke video toont.

## Welke eerst

1. **Proef**: squat en bench press, in de app en gemeten op de reservetelefoon.
2. **Eerste groep, 30 oefeningen**:
   - Benen: squat, front squat, deadlift, Romanian deadlift, hip thrust, lunges, leg press, leg extension, leg curl, calf raise.
   - Duwen: bench press, incline en met dumbbells, shoulder press met stang en dumbbells, side lateral raise, cable crossover, push-up, dips, triceps pushdown.
   - Trekken en buik: barbell row, pull-up, chin-up, lat pulldown, seated cable row, face pull, biceps curl, hammer curl, plank, crunch.
3. **Daarna** wat jij het vaakst doet en varianten van wat er al is, tot ongeveer 200 oefeningen.
4. **Niet gepland**: de meeste rekoefeningen, foamroller, strongman en zeldzame oefeningen. Die houden hun foto's.

## Oefeningen zonder video en eigen oefeningen

- Zonder video blijft alles zoals nu: de twee foto's, in hetzelfde vak.
- Een eigen oefening houdt je eigen foto's. Die gaan altijd voor.
- Heeft een eigen oefening geen foto's, dan krijgt ze de figuur als haar naam bekend is (DECISIONS 394).

## Gebouwd

Op 28 december 2026, voor de **100 bekendste oefeningen** (Kobe's vraag, na de proef met squat en bench press). De figuur, de toestellen, de bewegingen en de stilstaande beelden zitten in `assets/figure/`.

- Elke beweging is **nagerekend** met `node meet.js` in `docs/ontwerp/ronde19/bron`: handen op de greep, niets door de vloer of de kussens, geen schokken. En ze is op drie momenten **naast de twee foto's** gelegd.
- Dumbbells, kabels en toestellen zijn 51 losse vormen. Een beweging zegt welke vorm waar staat, ook als die mee beweegt.
- De spieren die oplichten, komen uit de lijst van de oefening zelf. Een test bewaakt dat ze gelijk blijven.
- **Goedgekeurd door Kobe op 28 december 2026** (*ziet er goed uit*). Een beweging die niet goed is, gaat eruit door haar regel in `lib/core/widgets/exercise_movements.dart` te schrappen; dan staan de foto's er weer.

- **Tests**: alles goed. In de volle ronde, 's nachts, viel één test om (`coach_deload_test.dart`, *weken zonder pauze*); die hangt af van het uur en slaagt overdag. `flutter analyze` is schoon.
- **Op de emulator bekeken**, 360 dp breed met grote letters: leg press, cable crossover, deadlift, pull-up en bench press, in donker of licht. Pauzeren, naar het beginscherm en terug, en het beeld in de lijst werken. Niet bekeken: het kleine venster met de uitleg tijdens een workout, en de andere 95 oefeningen in de app zelf.
- **Op een echte telefoon** is de proef met squat en bench press gemeten. Deze versie staat sinds 28 december op de Xiaomi 12T; Kobe bekeek ze: *ziet er goed uit*.

### De 100

Air Bike, Arnold Dumbbell Press, Barbell Bench Press - Medium Grip, Barbell Curl, Barbell Deadlift, Barbell Hip Thrust, Barbell Incline Bench Press - Medium Grip, Barbell Lunge, Barbell Shoulder Press, Barbell Shrug, Barbell Squat, Bench Dips, Bent Over Barbell Row, Bent Over Two-Dumbbell Row, Bent-Arm Dumbbell Pullover, Bodyweight Squat, Butt Lift (Bridge), Butterfly, Cable Crossover, Cable Crunch, Cable Hammer Curls - Rope Attachment, Chin-Up, Close-Grip Barbell Bench Press, Close-Grip Standing Barbell Curl, Concentration Curls, Crunches, Decline Barbell Bench Press, Decline Push-Up, Dips - Chest Version, Dips - Triceps Version, Dumbbell Bench Press, Dumbbell Bicep Curl, Dumbbell Flyes, Dumbbell Lunges, Dumbbell Rear Lunge, Dumbbell Shoulder Press, Dumbbell Shrug, Dumbbell Side Bend, Dumbbell Squat, EZ-Bar Curl, EZ-Bar Skullcrusher, Face Pull, Floor Press, Front Barbell Squat, Front Two-Dumbbell Raise, Goblet Squat, Good Morning, Hack Squat, Hammer Curls, Hanging Leg Raise, Hyperextensions (Back Extensions), Incline Dumbbell Curl, Incline Dumbbell Flyes, Incline Dumbbell Press, Incline Push-Up, Leg Extensions, Leg Press, Low Cable Crossover, Lying Leg Curls, Mountain Climbers, One-Arm Dumbbell Row, Plank, Preacher Curl, Pullups, Push Press, Push-Ups - Close Triceps Position, Pushups, Reverse Crunch, Reverse Flyes, Reverse Grip Bent-Over Rows, Romanian Deadlift, Russian Twist, Seated Cable Rows, Seated Calf Raise, Seated Leg Curl, Side Bridge, Side Lateral Raise, Sit-Up, Split Squat with Dumbbells, Standing Barbell Calf Raise, Standing Biceps Cable Curl, Standing Calf Raises, Standing Dumbbell Press, Standing Dumbbell Triceps Extension, Standing Military Press, Stiff-Legged Barbell Deadlift, Stiff-Legged Dumbbell Deadlift, Straight-Arm Pulldown, Sumo Deadlift, Thigh Abductor, Thigh Adductor, Tricep Dumbbell Kickback, Triceps Overhead Extension with Rope, Triceps Pushdown, Triceps Pushdown - Rope Attachment, Underhand Cable Pulldowns, Upright Barbell Row, V-Bar Pulldown, Wide-Grip Barbell Bench Press, Wide-Grip Lat Pulldown.

### Nog 29 bewegingen

Ook op 28 december 2026. Drie ervan zijn in de app zelf bekeken, op de emulator; de andere als losse beelden.

- **21 oefeningen van de app**: Ab Crunch Machine, Alternate Hammer Curl, Barbell Full Squat, Cable One Arm Tricep Extension, Cable Preacher Curl, Cable Rear Delt Fly, Cable Rope Overhead Triceps Extension, Full Range-Of-Motion Lat Pulldown, Incline Cable Flye, Kneeling Single-Arm High Pulley Row, Leverage Incline Chest Press, One Arm Dumbbell Preacher Curl, Palms-Up Barbell Wrist Curl Over A Bench, Reverse Barbell Curl, Rope Straight-Arm Pulldown, Seated Dumbbell Curl, Smith Machine Close-Grip Bench Press, Smith Machine Overhead Shoulder Press, Standing One-Arm Cable Curl, Walking, Treadmill, Weighted Pull Ups.
- **8 die niet in de lijst van de app staan** en mensen zelf toevoegen: Cable Chest Fly, Cable Lateral Raise, Cable Overhead Triceps Extension with V-Bar, Diverging Seated Row, Larsen Press, Plate Loaded Seated Row, Rear Delt Machine Fly, Seated Cable Face Pull on Floor. Ze zijn te vinden op naam, net als gewone namen voor bewegingen die er al waren (pec fly, triceps pushdown).
- Nieuw materiaal: Smith-machine, loopband, hefboomtoestellen met schijven, gordel met gewicht.
- Wandelen en om de beurt curlen lopen rond, zonder begin of einde. De andere gaan heen en terug.

### Nog 200 oefeningen

Ook op 28 december 2026 (Kobe's vraag, twee keer 100). Samen tonen nu **321 oefeningen van de app** een beweging, plus de 8 hierboven die op naam gevonden worden. Er zijn **316 bewegingen**.

- **187 nieuwe bewegingen**. De andere **13 oefeningen delen** een beweging die precies hetzelfde toont, zoals *Neck Press* met *Barbell Guillotine Bench Press*.
- Elke nieuwe beweging is nagerekend met `meet.js` en op drie momenten bekeken naast de twee foto's. Wat er nog opvalt: de pols buigt bij een paar trekbewegingen wat ver (tot 67 graden), en bij *Leg Press* zit het bekken aan het begin een paar centimeter in het kussen.
- Bij oefeningen die een beweging delen, lichten soms andere hulpspieren op dan in de lijst van de oefening staan. De hoofdspier klopt altijd.
- Nieuw materiaal: fitnessbal, buikwiel, trapstang, weerstandsband, stang op een scharnier, rek, roeitoestel, hometrainer, kniehefstation en meer.
- **Tests**: alle 4642 slagen, `flutter analyze` is schoon.
- **Op de emulator bekeken**, 360 dp breed met grote letters: 9 oefeningen in donker en 3 in licht, waaronder Power Clean, Zercher Squats, Alternating Renegade Row en Ball Leg Curl. De andere zijn alleen als losse beelden bekeken, niet in de app zelf. Deze 200 stonden nog niet op een echte telefoon.

**De eerste 100**: Ab Roller, Band Pull Apart, Barbell Glute Bridge, Barbell Rear Delt Row, Barbell Shrug Behind The Back, Barbell Step Ups, Bent Over Two-Dumbbell Row With Palms In, Bicycling, Stationary, Box Squat, Cable Shoulder Press, Cable Shrugs, Calf Press On The Leg Press Machine, Close-Grip Front Lat Pulldown, Cross Body Hammer Curl, Dead Bug, Decline Crunch, Decline Dumbbell Bench Press, Decline Dumbbell Flyes, Deficit Deadlift, Dip Machine, Dumbbell Alternate Bicep Curl, Dumbbell Bench Press with Neutral Grip, Dumbbell Incline Row, Dumbbell One-Arm Shoulder Press, Dumbbell One-Arm Triceps Extension, Dumbbell Step Ups, External Rotation with Cable, Farmer's Walk, Flat Bench Cable Flyes, Flat Bench Lying Leg Raise, Freehand Jump Squat, Front Cable Raise, Front Plate Raise, Glute Kickback, Hammer Grip Incline DB Bench Press, Handstand Push-Ups, High Cable Curls, Incline Hammer Curls, Inverted Row, Kettlebell Thruster, Knee/Hip Raise On Parallel Bars, Kneeling High Pulley Row, Leverage Chest Press, Leverage High Row, Leverage Iso Row, Leverage Shoulder Press, Lying Dumbbell Tricep Extension, Lying T-Bar Row, Machine Bench Press, Machine Preacher Curls, Machine Shoulder (Military) Press, One Arm Lat Pulldown, One-Arm Kettlebell Swings, One-Legged Cable Kickback, Overhead Squat, Pallof Press, Palms-Down Wrist Curl Over A Bench, Plie Dumbbell Squat, Pull Through, Push-Up Wide, Rack Pulls, Reverse Cable Curl, Reverse Grip Triceps Pushdown, Rowing, Stationary, Running, Treadmill, Seated Barbell Military Press, Seated Bent-Over Rear Delt Raise, Seated Dumbbell Press, Seated One-arm Cable Pulley Rows, Seated Side Lateral Raise, Seated Triceps Press, Single Leg Glute Bridge, Single-Arm Cable Crossover, Single-Leg Leg Extension, Smith Machine Bench Press, Smith Machine Bent Over Row, Smith Machine Calf Raise, Smith Machine Decline Press, Smith Machine Incline Bench Press, Smith Machine Squat, Spider Curl, Standing Alternating Dumbbell Press, Standing Barbell Press Behind Neck, Standing Cable Chest Press, Standing Cable Wood Chop, Standing Dumbbell Calf Raise, Standing Dumbbell Upright Row, Standing Overhead Barbell Triceps Extension, Standing Palms-In Dumbbell Press, Straight-Arm Dumbbell Pullover, Superman, T-Bar Row with Handle, Tate Press, Trap Bar Deadlift, Triceps Pushdown - V-Bar Attachment, Two-Arm Dumbbell Preacher Curl, Upright Cable Row, Wide-Grip Pulldown Behind The Neck, Wide-Grip Standing Barbell Curl, Zottman Curl.

**De tweede 100**: 3/4 Sit-Up, Alternate Heel Touchers, Alternate Incline Dumbbell Curl, Alternating Cable Shoulder Press, Alternating Deltoid Raise, Alternating Renegade Row, Ball Leg Curl, Barbell Ab Rollout - On Knees, Barbell Guillotine Bench Press, Barbell Hack Squat, Barbell Seated Calf Raise, Barbell Side Bend, Bent Over Two-Arm Long Bar Row, Bent-Arm Barbell Pullover, Cable Chest Press, Cable Incline Triceps Extension, Cable Internal Rotation, Cable Lying Triceps Extension, Cable Rope Rear-Delt Rows, Cable Seated Crunch, Cable Seated Lateral Raise, Calf-Machine Shoulder Shrug, Close-Grip Dumbbell Press, Close-Grip EZ Bar Curl, Cross-Body Crunch, Crunch - Hands Overhead, Cuban Press, Decline EZ Bar Triceps Extension, Decline Oblique Crunch, Decline Smith Press, Dumbbell Floor Press, Dumbbell Scaption, Dumbbell Squat To A Bench, Exercise Ball Crunch, Exercise Ball Pull-In, Flat Bench Leg Pull-In, Flutter Kicks, Front Incline Dumbbell Raise, Front Squats With Two Kettlebells, Hang Clean, Hanging Pike, Incline Barbell Triceps Extension, Incline Cable Chest Press, Incline Dumbbell Bench With Palms Facing In, Incline Push-Up Close-Grip, Incline Push-Up Medium, Incline Push-Up Wide, Inverted Row with Straps, JM Press, Jackknife Sit-Up, Jogging, Treadmill, Kettlebell One-Legged Deadlift, Leverage Decline Chest Press, Lying Cable Curl, Machine Bicep Curl, Machine Triceps Extension, Mixed Grip Chin, Narrow Stance Leg Press, Narrow Stance Squats, Neck Press, One Arm Dumbbell Bench Press, One-Arm Side Laterals, Overhead Cable Curl, Physioball Hip Bridge, Plyo Push-up, Power Clean, Preacher Hammer Dumbbell Curl, Push Press - Behind the Neck, Push-Ups With Feet Elevated, Push-Ups With Feet On An Exercise Ball, Reverse Barbell Preacher Curls, Reverse Machine Flyes, Reverse Triceps Bench Press, Scapular Pull-Up, Scissor Kick, Seated Barbell Twist, Seated Cable Shoulder Press, Seated Dumbbell Inner Biceps Curl, Seated Good Mornings, Seated Leg Tucks, Side Laterals to Front Raise, Single-Arm Push-Up, Smith Machine Behind the Back Shrug, Smith Machine Stiff-Legged Deadlift, Smith Machine Upright Row, Smith Single-Leg Split Squat, Standing Bent-Over Two-Arm Dumbbell Triceps Extension, Standing Concentration Curl, Standing Dumbbell Reverse Curl, Standing Low-Pulley Deltoid Raise, Standing Rope Crunch, Toe Touchers, Two-Arm Kettlebell Military Press, Two-Arm Kettlebell Row, V-Bar Pullup, Weighted Bench Dip, Weighted Jump Squat, Wide Stance Barbell Squat, Wide-Grip Rear Pull-Up, Zercher Squats.

### Nog 100 oefeningen

Ook op 28 december 2026, na versie 1.87.0 (Kobe's vraag). Samen tonen nu **421 oefeningen van de app** een beweging, plus de 8 die op naam gevonden worden. Er zijn **412 bewegingen**.

- **96 nieuwe bewegingen**. De andere **4 delen** er een: *Rope Crunch* met *Cable Crunch*, *Parallel Bar Dip* met de dip voor triceps, *Suspended Row* met *Inverted Row with Straps*, en *Seated Flat Bench Leg Pull-In* met *Seated Leg Tucks*.
- Vooral gewichtheffen (snatch, clean, jerk), kettlebells, weerstandsbanden, polsoefeningen en buikoefeningen. Nieuw materiaal: springtouw.
- Elke nieuwe beweging is nagerekend met `meet.js` en op drie momenten bekeken; de lastigste op acht momenten.
- **Wat er nog opvalt**: bij *Front Squat (Clean Grip)* buigt de pols veel te ver (112 graden) onder de stang, en bij *Kettlebell Sumo High Pull* en *Landmine 180's* wat ver (rond 70). Bij *Clean and Jerk* gaat het omklappen van de ellebogen erg snel. Bij *Oblique Crunches* en *Tuck Crunch* komt het bekken even ruim een centimeter van de mat. Bij *One-Arm Long Bar Row* schuift de schijf bovenaan voor het gezicht.
- **Tests**: alle 5122 slagen, `flutter analyze` is schoon.
- **Op de emulator bekeken**: 360 dp breed met grote letters: 12 oefeningen in donker en 4 in licht, waaronder *Clean and Jerk*, *Rope Jumping* en *Split Jerk*. De andere zijn alleen als losse beelden bekeken. Deze 100 stonden nog niet op een echte telefoon.

**De 100**: Alternating Floor Press, Alternating Kettlebell Row, Around The Worlds, Band Assisted Pull-Up, Band Good Morning, Band Skull Crusher, Barbell Side Split Squat, Barbell Squat To A Bench, Barbell Walking Lunge, Bent Over Low-Pulley Side Lateral, Bent-Knee Hip Raise, Bodyweight Walking Lunge, Cable Hip Adduction, Cable Iron Cross, Cable Reverse Crunch, Cable Wrist Curl, Clean, Clean Pull, Clean and Jerk, Clean and Press, Close-Grip EZ-Bar Press, Cross Over - With Bands, Crunch - Legs On Exercise Ball, Decline Dumbbell Triceps Extension, Drag Curl, Dumbbell Clean, Dumbbell One-Arm Upright Row, Dumbbell Prone Incline Curl, Dumbbell Raise, Elbow to Knee, External Rotation with Band, Front Barbell Squat To A Bench, Front Dumbbell Raise, Front Squat (Clean Grip), Hang Snatch, Incline Bench Pull, Incline Dumbbell Flyes - With A Twist, Incline Inner Biceps Curl, Kettlebell Arnold Press, Kettlebell Pistol Squat, Kettlebell Seated Press, Kettlebell Seesaw Press, Kettlebell Sumo High Pull, Kneeling Cable Crunch With Alternating Oblique Twists, Landmine 180's, Lateral Raise - With Bands, Leg Pull-In, Lying Supine Dumbbell Curl, Natural Glute Ham Raise, Oblique Crunches, One Leg Barbell Squat, One-Arm Flat Bench Dumbbell Flye, One-Arm Kettlebell Clean, One-Arm Kettlebell Floor Press, One-Arm Kettlebell Push Press, One-Arm Kettlebell Row, One-Arm Kettlebell Snatch, One-Arm Long Bar Row, Palms-Down Dumbbell Wrist Curl Over A Bench, Palms-Up Dumbbell Wrist Curl Over A Bench, Parallel Bar Dip, Plate Twist, Power Jerk, Power Snatch, Romanian Deadlift from Deficit, Rope Crunch, Rope Jumping, Seated Bent-Over Two-Arm Dumbbell Triceps Extension, Seated Dumbbell Palms-Down Wrist Curl, Seated Dumbbell Palms-Up Wrist Curl, Seated Flat Bench Leg Pull-In, Seated Palm-Up Barbell Wrist Curl, Seated Palms-Down Barbell Wrist Curl, Shotgun Row, Shoulder Press - With Bands, Single Dumbbell Raise, Single-Arm Linear Jammer, Snatch, Snatch Deadlift, Snatch Pull, Snatch Shrug, Split Jerk, Squats - With Bands, Standing Bent-Over One-Arm Dumbbell Triceps Extension, Standing Bradford Press, Standing Cable Lift, Standing Front Barbell Raise Over Head, Standing Inner-Biceps Curl, Standing Low-Pulley One-Arm Triceps Extension, Standing Palm-In One-Arm Dumbbell Press, Standing Palms-Up Barbell Behind The Back Wrist Curl, Star Jump, Stiff Leg Barbell Good Morning, Suspended Row, Tuck Crunch, Upright Row - With Bands, Weighted Crunches, Wide Stance Stiff Legs, Wide-Grip Decline Barbell Bench Press, Zottman Preacher Curl.

### De vierde keer 100 erbij

Ook op 28 december 2026 (Kobe's vraag), nog niet in een uitgebrachte versie. Samen tonen nu **521 oefeningen van de app** een beweging, plus de 8 die op naam gevonden worden. Er zijn **500 bewegingen**.

- **88 nieuwe bewegingen**. De andere **12 delen** er een met een oefening die hetzelfde doet, bijvoorbeeld *Speed Squats* met de squat en *Flexor Incline Dumbbell Curls* met de incline curl.
- Vooral powerlifting met banden en kettingen, gewichtheffen (split, vanaf blokken, jerk) en kettlebells. Nieuw materiaal: kettingen en een hoge bank.
- Elke nieuwe beweging is nagerekend met `meet.js` en als reeks beelden bekeken; ruim dertig ook groot.
- **Wat er nog opvalt**: bij de snelle bewegingen (*Alternating Hang Clean*, *One-Arm Kettlebell Clean and Jerk*) gaan de handen even erg vlug. Bij *Dumbbell Seated One-Leg Calf Raise* kleuren beide kuiten, terwijl er maar een werkt. Bij *Middle Back Shrug* en de schouderheffen op de schuine bank is de beweging klein; dat hoort zo.
- **Opslag**: de map met figuren is nu 34 MB (was 29).
- **Tests**: alle 5562 slagen, `flutter analyze` is schoon.
- **Op de emulator bekeken**: 360 dp breed met grote letters: 15 oefeningen in donker en 3 in licht. De andere zijn alleen als losse beelden bekeken. Deze 100 stonden nog niet op een echte telefoon.

**De 100**: Alternating Hang Clean, Alternating Kettlebell Press, Back Flyes - With Bands, Barbell Curls Lying Against An Incline, Barbell Incline Shoulder Raise, Bench Press - Powerlifting, Bench Press - With Bands, Bench Press with Chains, Box Squat with Bands, Box Squat with Chains, Bradford/Rocky Presses, Cable Deadlifts, Cable Incline Pushdown, Calf Raises - With Bands, Chain Press, Clean Deadlift, Clean Shrug, Clean from Blocks, Deadlift with Bands, Deadlift with Chains, Double Kettlebell Alternating Hang Clean, Double Kettlebell Jerk, Double Kettlebell Push Press, Double Kettlebell Snatch, Dumbbell Incline Shoulder Raise, Dumbbell Lying Rear Lateral Raise, Dumbbell Seated One-Leg Calf Raise, Elevated Back Lunge, Flexor Incline Dumbbell Curls, Floor Press with Chains, Front Raise And Pullover, Hang Clean - Below the Knees, Hang Snatch - Below Knees, Heaving Snatch Balance, Hip Extension with Bands, Internal Rotation with Band, Iron Cross, Jerk Balance, Jerk Dip Squat, Kettlebell Dead Clean, Kettlebell Hang Clean, Kettlebell Windmill, Knee Tuck Jump, Kneeling Squat, Landmine Linear Jammer, Low Cable Triceps Extension, Lying Cambered Barbell Row, Lying Close-Grip Barbell Triceps Extension Behind The Head, Lying Close-Grip Barbell Triceps Press To Chin, Lying High Bench Barbell Curl, Lying Triceps Press, Middle Back Shrug, Muscle Snatch, Narrow Stance Hack Squats, Olympic Squat, One Arm Floor Press, One-Arm High-Pulley Cable Side Bends, One-Arm Kettlebell Clean and Jerk, One-Arm Kettlebell Jerk, One-Arm Kettlebell Military Press To The Side, One-Arm Kettlebell Split Jerk, One-Arm Overhead Kettlebell Squats, Pallof Press With Rotation, Pin Presses, Power Clean from Blocks, Power Partials, Power Snatch from Blocks, Rack Pull with Bands, Reverse Band Bench Press, Reverse Band Box Squat, Reverse Band Deadlift, Reverse Band Power Squat, Reverse Band Sumo Deadlift, Rocket Jump, Seated Bent-Over One-Arm Dumbbell Triceps Extension, Seated One-Arm Dumbbell Palms-Down Wrist Curl, Seated One-Arm Dumbbell Palms-Up Wrist Curl, Seated Two-Arm Palms-Up Low-Pulley Wrist Curl, See-Saw Press (Alternating Side Press), Smith Incline Shoulder Raise, Smith Machine Reverse Calf Raises, Snatch Balance, Snatch from Blocks, Speed Box Squat, Speed Squats, Split Clean, Split Snatch, Squat Jerk, Squat with Bands, Squat with Chains, Standing Dumbbell Straight-Arm Front Delt Raise Above Head, Standing One-Arm Dumbbell Triceps Extension, Straight Raises on Incline Bench, Sumo Deadlift with Bands, Sumo Deadlift with Chains, Svend Press, Two-Arm Kettlebell Clean, Two-Arm Kettlebell Jerk, Vertical Swing, Wide-Grip Decline Barbell Pullover.

### De krachtoefeningen

Ook op 28 december 2026 (Kobe's vraag: de krachtoefeningen die nog foto's hadden), nog niet in een uitgebrachte versie. Samen tonen nu **649 oefeningen van de app** een beweging, plus de 8 die op naam gevonden worden. Er zijn **620 bewegingen**. Nog 227 oefeningen tonen foto's: vooral rekken, springen, cardio en strongman, en de overgeslagen hieronder.

- **120 nieuwe bewegingen** voor 128 oefeningen; 8 delen er een met een oefening die hetzelfde doet.
- **Nieuw: de nekspier.** De figuur kon de nek nog niet laten oplichten, en drie oefeningen trainen net die. `bron/nek.py` zet ze op het lichaam (na `figuur_uit.py` een keer draaien). De andere bewegingen en hun beelden zijn niet veranderd.
- Elke nieuwe beweging is nagerekend met `meet.js` en als reeks beelden bekeken; de moeilijkste ook groot.
- **Wat er nog opvalt**: bij *Muscle Up* en de *Kettlebell Halo* buigen de polsen ver. Bij *Kettlebell Figure 8* wisselt de kettlebell erg vlug van hand, en bij *Spider Crawl* gaat het been snel.
- **Overgeslagen**, want te snel, met een partner, stilstaand of te ingewikkeld om goed te tonen: Incline Push-Up Depth Jump, Plyo Kettlebell Pushups, Drop Push, Kipping Muscle Up, Bodyweight Mid Row, Clock Push-Up, Split Squats, de crunch op de Bosu-bal, de twee Turkish Get-Ups, de twee Open Palm Kettlebell Cleans, Finger Curls, Crucifix, Olympic Plate Hand Squeeze, Plate Pinch, de twee isometrische nekoefeningen, Isometric Chest Squeezes en Standing Towel Triceps Extension. Die houden hun foto's.
- **Opslag**: de map met figuren is nu 41 MB (was 34).
- **Tests**: alle 6163 slagen, `flutter analyze` is schoon.
- **Op de emulator bekeken**: 360 dp breed met grote letters: 11 oefeningen in donker en 5 in licht. De andere zijn alleen als losse beelden bekeken. Deze oefeningen stonden nog niet op een echte telefoon.

**De 128**: Advanced Kettlebell Windmill, Anti-Gravity Press, Axle Deadlift, Band Good Morning (Pull Through), Band Hip Adductions, Barbell Ab Rollout, Barbell Rollout from Bench, Bent Over Dumbbell Rear Delt Raise With Head On Bench, Bent Over One-Arm Long Bar Row, Bent Press, Board Press, Body Tricep Press, Body-Up, Bodyweight Flyes, Bottoms Up, Bottoms-Up Clean From The Hang Position, Butt-Ups, Cable Judo Flip, Cable Russian Twists, Calf Press, Calf Raise On A Dumbbell, Car Drivers, Chain Handle Extension, Chair Squat, Close-Grip EZ-Bar Curl with Band, Close-Grip Push-Up off of a Dumbbell, Cocoons, Crossover Reverse Lunge, Decline Close-Grip Bench To Skull Crusher, Decline Reverse Crunch, Donkey Calf Raises, Double Kettlebell Windmill, Dumbbell Lying One-Arm Rear Lateral Raise, Dumbbell Lying Pronation, Dumbbell Lying Supination, Dumbbell Tricep Extension -Pronated Grip, Elevated Cable Rows, Extended Range One-Arm Kettlebell Floor Press, External Rotation, Floor Glute-Ham Raise, Frankenstein Squat, Frog Sit-Ups, Front Leg Raises, Gironda Sternum Chins, Glute Ham Raise, Good Morning off Pins, Gorilla Chin/Crunch, Hanging Bar Good Morning, Hip Flexion with Band, Hip Lift with Band, Hyperextensions With No Hyperextension Bench, Incline Push-Up Reverse Grip, Isometric Wipers, Janda Sit-Up, Jefferson Squats, Kettlebell Figure 8, Kettlebell Halo, Kettlebell Halo with Overhead Extension, Kettlebell Overhead Triceps Extension, Kettlebell Pirate Ships, Kneeling Cable Triceps Extension, Leg Lift, Leg-Over Floor Press, Leverage Deadlift, Leverage Shrug, Low Pulley Row To Neck, Lower Back Curl, Lying Close-Grip Bar Curl On High Pulley, Lying Face Down Plate Neck Resistance, Lying Face Up Plate Neck Resistance, Lying Machine Squat, Lying One-Arm Lateral Raise, Lying Rear Delt Raise, Monster Walk, Muscle Up, Oblique Crunches - On The Floor, One Arm Chin-Up, One Arm Pronated Dumbbell Triceps Extension, One Arm Supinated Dumbbell Triceps Extension, One-Arm Incline Lateral Raise, One-Arm Kettlebell Para Press, One-Arm Kettlebell Split Snatch, One-Arm Side Deadlift, Otis-Up, Pelvic Tilt Into Bridge, Press Sit-Up, Push Up to Side Plank, Pushups (Close and Wide Hand Positions), Rear Leg Raises, Reverse Flyes With External Rotation, Reverse Hyperextension, Reverse Plate Curls, Ring Dips, Rocking Standing Calf Raise, Rocky Pull-Ups/Pulldowns, Seated Band Hamstring Curl, Seated Close-Grip Concentration Barbell Curl, Seated Head Harness Neck Resistance, Shoulder Raise, Side Jackknife, Side Leg Raises, Side To Side Chins, Single-Leg High Box Squat, Sit Squats, Smith Machine Hang Power Clean, Smith Machine Hip Raise, Smith Machine Leg Press, Smith Machine One-Arm Upright Row, Smith Machine Pistol Squat, Speed Band Overhead Triceps, Spider Crawl, Squat with Plate Movers, Standing Leg Curl, Standing One-Arm Dumbbell Curl Over Incline Bench, Step-up with Knee Raise, Straight Bar Bench Mid Rows, Suspended Fallout, Suspended Push-Up, Suspended Reverse Crunch, Suspended Split Squat, Torso Rotation, Weighted Ball Hyperextension, Weighted Ball Side Bend, Weighted Sissy Squat, Weighted Sit-Ups - With Bands, Weighted Squat, Wrist Roller, Wrist Rotations with Straight Bar.

### De laatste 227

Ook op 28 december 2026 (Kobe's vraag: ook de rest, zodat alle foto's vervangen zijn), nog niet in een uitgebrachte versie. **Alle 876 oefeningen van de app** tonen nu een beweging, plus de 8 die op naam gevonden worden. Er zijn **846 bewegingen**. Ook wat bij de krachtoefeningen nog overgeslagen was, zit erbij.

- **226 nieuwe bewegingen**: rekken, foamroller, springen, cardiotoestellen, medicijnbal, strongman, slee en de losse restjes. *Chest Push (multiple response)* deelt er een met de enkele stoot.
- **Nieuw materiaal**, onder meer foamroller, medicijnbal, pionnen en horde, autoband, steen, vat, zandzak, slee, juk, boomstam, hamer, bokszak, fiets, loopband, bosubal en dikke touwen. Daardoor telt het materiaal meer dan 65.536 punten; de app en de webversie nummeren ze nu met 32 bits in plaats van 16.
- **Snelle sprongen en wissels** hebben 64 standen in plaats van 32, anders gingen handen en voeten er merkbaar naast (de lijst `FIJN` in `bron/app_uit.js`).
- Bij oefeningen met een partner staat er maar een figuur; de helper is weggelaten.
- Elke nieuwe beweging is nagerekend met `meet.js` en als reeks beelden bekeken.
- **Wat er nog opvalt**: bij de hordesprongen klappen de benen erg vlug in. Bij *Looking At Ceiling*, *Lunge Pass Through* en een paar stretches zit een hand even tot 5 cm naast haar plek. Bij *Tire Flip* staan de vingers bovenaan wat los van de band.
- **Opslag**: de map met figuren is nu 55 MB (was 41).
- **Tests**: alle 7293 slagen, `flutter analyze` is schoon. Een test bewaakt nu dat elke oefening van de app een beweging heeft.
- **Op de emulator bekeken**: 360 dp breed met grote letters: 13 oefeningen in donker en 2 in licht, en de squat als controle van het oude werk. De andere zijn alleen als losse beelden bekeken. Deze oefeningen stonden nog niet op een echte telefoon.

**De 227**: 90/90 Hamstring, Adductor, Adductor/Groin, All Fours Quad Stretch, Alternate Leg Diagonal Bound, Ankle Circles, Ankle On The Knee, Anterior Tibialis-SMR, Arm Circles, Atlas Stone Trainer, Atlas Stones, Backward Drag, Backward Medicine Ball Throw, Balance Board, Battling Ropes, Bear Crawl Sled Drags, Behind Head Chest Stretch, Bench Jump, Bench Sprint, Bicycling, Bodyweight Mid Row, Bosu Ball Cable Crunch With Side Bends, Box Jump (Multiple Response), Box Skip, Brachialis-SMR, Calf Stretch Elbows Against Wall, Calf Stretch Hands Against Wall, Calves-SMR, Car Deadlift, Carioca Quick Step, Cat Stretch, Catch and Overhead Throw, Chair Leg Extended Stretch, Chair Lower Back Stretch, Chair Upper Body Stretch, Chest And Front Of Shoulder Stretch, Chest Push (multiple response), Chest Push (single response), Chest Push from 3 point stance, Chest Push with Run Release, Chest Stretch on Stability Ball, Child's Pose, Chin To Chest Stretch, Circus Bell, Clock Push-Up, Conan's Wheel, Crucifix, Dancer's Stretch, Depth Jump Leap, Double Leg Butt Kick, Downward Facing Balance, Drop Push, Dumbbell Seated Box Jump, Dynamic Back Stretch, Dynamic Chest Stretch, Elbow Circles, Elbows Back, Elliptical Trainer, Fast Skipping, Finger Curls, Foot-SMR, Forward Drag with Press, Frog Hops, Front Box Jump, Front Cone Hops (or hurdle hops), Groin and Back Stretch, Groiners, Hamstring Stretch, Hamstring-SMR, Heavy Bag Thrust, Hip Circles (prone), Hug A Ball, Hug Knees To Chest, Hurdle Hops, IT Band and Glute Stretch, Iliotibial Tract-SMR, Inchworm, Incline Push-Up Depth Jump, Intermediate Groin Stretch, Intermediate Hip Flexor and Quad Stretch, Iron Crosses (stretch), Isometric Chest Squeezes, Isometric Neck Exercise - Front And Back, Isometric Neck Exercise - Sides, Keg Load, Kettlebell Pass Between The Legs, Kettlebell Turkish Get-Up (Lunge style), Kettlebell Turkish Get-Up (Squat style), Kipping Muscle Up, Knee Across The Body, Knee Circles, Kneeling Arm Drill, Kneeling Forearm Stretch, Kneeling Hip Flexor, Kneeling Jump Squat, Lateral Bound, Lateral Box Jump, Lateral Cone Hops, Latissimus Dorsi-SMR, Leg-Up Hamstring Stretch, Linear 3-Part Start Technique, Linear Acceleration Wall Drill, Linear Depth Jump, Log Lift, London Bridges, Looking At Ceiling, Lower Back-SMR, Lunge Pass Through, Lunge Sprint, Lying Bent Leg Groin, Lying Crossover, Lying Glute, Lying Hamstring, Lying Prone Quadriceps, Medicine Ball Chest Pass, Medicine Ball Full Twist, Medicine Ball Scoop Throw, Middle Back Stretch, Moving Claw Series, Neck-SMR, On Your Side Quad Stretch, On-Your-Back Quad Stretch, One Arm Against Wall, One Half Locust, One Handed Hang, One Knee To Chest, One-Arm Medicine Ball Slam, One-Arm Open Palm Kettlebell Clean, Open Palm Kettlebell Clean, Overhead Lat, Overhead Slam, Overhead Stretch, Overhead Triceps, Peroneals Stretch, Peroneals-SMR, Piriformis-SMR, Plate Pinch, Platform Hamstring Slides, Plyo Kettlebell Pushups, Posterior Tibialis Stretch, Power Stairs, Prone Manual Hamstring, Prowler Sprint, Pyramid, Quad Stretch, Quadriceps-SMR, Quick Leap, Rack Delivery, Recumbent Bike, Return Push from Stance, Rhomboids-SMR, Rickshaw Carry, Rickshaw Deadlift, Rope Climb, Round The World Shoulder Stretch, Runner's Stretch, Sandbag Load, Scissors Jump, Seated Biceps, Seated Calf Stretch, Seated Floor Hamstring Stretch, Seated Front Deltoid, Seated Glute, Seated Hamstring, Seated Hamstring and Calf Stretch, Seated Overhead Stretch, Shoulder Circles, Shoulder Stretch, Side Hop-Sprint, Side Lying Groin Stretch, Side Neck Stretch, Side Standing Long Jump, Side Wrist Pull, Side to Side Box Shuffle, Side-Lying Floor Stretch, Single Leg Butt Kick, Single Leg Push-off, Single-Cone Sprint Drill, Single-Leg Hop Progression, Single-Leg Lateral Hop, Single-Leg Stride Jump, Skating, Sled Drag - Harness, Sled Overhead Backward Walk, Sled Overhead Triceps Extension, Sled Push, Sled Reverse Flye, Sled Row, Sledgehammer Swings, Spell Caster, Spinal Stretch, Split Jump, Split Squats, Stairmaster, Standing Biceps Stretch, Standing Elevated Quad Stretch, Standing Gastrocnemius Calf Stretch, Standing Hamstring and Calf Stretch, Standing Hip Circles, Standing Hip Flexors, Standing Lateral Stretch, Standing Long Jump, Standing Olympic Plate Hand Squeeze, Standing Pelvic Tilt, Standing Soleus And Achilles Stretch, Standing Toe Touches, Standing Towel Triceps Extension, Standing Two-Arm Overhead Throw, Step Mill, Stomach Vacuum, Stride Jump Crossover, Supine Chest Throw, Supine One-Arm Overhead Throw, Supine Two-Arm Overhead Throw, The Straddle, Tire Flip, Trail Running/Walking, Tricep Side Stretch, Triceps Stretch, Upper Back Stretch, Upper Back-Leg Grab, Upward Stretch, Wind Sprints, Windmills, World's Greatest Stretch, Wrist Circles, Yoke Walk.

## Hierna

1. Een trainer of kinesist laten kijken of de techniek klopt.
2. De foto's (ongeveer 20 MB) worden alleen nog getoond op een telefoon die niet kan tekenen. Daar kan ook het stilstaande beeld van de figuur komen; dan kunnen de foto's uit de app. Nog niet beslist.

## Wat nog niet zeker is

- Wat live 3D met de batterij doet, is niet gemeten (test overgeslagen). Ook niet hoe het gaat op een zwakkere telefoon dan de Xiaomi 12T.
- Oefeningen die van kant wisselen (lunges, één arm) tonen één kant. Air bike, russian twist en mountain climbers doen wel beide.
- De toestellen lijken op gewone toestellen, niet op één merk. In je eigen zaal kan het er anders uitzien.

## Bronnen

Bekeken op 27 december 2026.

1. [flutter_scene op pub.dev](https://pub.dev/packages/flutter_scene)
2. [Blender, handleiding over de licentie](https://docs.blender.org/manual/en/latest/getting_started/about/license.html)
3. [MakeHuman, licentie](https://static.makehumancommunity.org/about/license.html) en [MPFB in een gesloten app](https://static.makehumancommunity.org/mpfb/faq/use_in_closed_source.html)
4. [Mixamo-FAQ, geciteerd op het forum van Adobe](https://community.adobe.com/questions-696/mixamo-faq-licensing-royalties-ownership-eula-and-tos-589400)
5. [AMASS, licentie](https://amass.is.tue.mpg.de/license.html)
6. [Z-Anatomy, modellen en licentie](https://github.com/Z-Anatomy/Models-of-human-anatomy)
7. [Google Play, grootte van een app](https://support.google.com/googleplay/android-developer/answer/9859372?hl=en)
8. [Android, ondersteunde videoformaten](https://developer.android.com/media/platform/supported-formats)
9. [video_player op pub.dev](https://pub.dev/packages/video_player)
