# Voeding, deel 2: plan

Opgesteld op 6 december 2026, op vraag van de eigenaar, na zijn test van
1.72.0 op zijn gsm. Hij vond het "een goede basis" en gaf vijf schermen van
een voedingsapp die hij een jaar geleden gebruikte, met de vraag de opbouw
zo goed mogelijk over te nemen in FitLog. Status: plan.

De eerste versie staat in `docs/VOEDING-PLAN.md` (DECISIONS 320-325). Alles
daarvan blijft gelden, tenzij hieronder anders staat.

## Antwoorden van de eigenaar (6 december 2026)

1. **Een ingebouwde lijst** met ongeveer 300 basisproducten, met Nederlandse
   namen en waarden uit USDA FoodData Central (publiek domein).
2. **Verbranding tonen, niet bijtellen:** het vlammetje toont wat je
   vandaag naar schatting verbrandde met workouts en stappen; je dagdoel
   blijft gelijk, want je trainingsfrequentie zit al in het doel.
3. **FitLog-stijl** met gekleurde ringen voor koolhydraten, eiwit en vet.
4. **De foto** gaat met de gratis sleutel; de eigenaar beslist daar zelf
   over. Open vraag 6 van het eerste plan is daarmee beantwoord. De
   toestemming blijft de EER noemen.
5. **Doelen:** "dit mag door een wiskundige formule bepaald worden maar mag
   ook met de ai coach. dit moet jij bepalen." Dat herziet DECISIONS 320
   ("FitLog rekent zelf geen doel uit").

## Wat er verandert

### 1. Het dagscherm, "Vandaag"

- Titel **Vandaag** (of de dag), rechtsboven twee iconen: **Scannen**
  (opent *Log voeding* op het tabblad Barcode) en **Kalender**.
- *Je mag nog eten: **2033** kcal*, een balk, en eronder *0 kcal gegeten*
  links en *Doel: 2033* rechts. Boven het doel: *2033 kcal te veel*.
- Een pil met een vlammetje: *≈ 310 kcal verbrand*, geschat uit de
  workouts van die dag en de stappen van Health Connect. Een tik zegt hoe
  het geschat is.
- Drie ringen: **Koolhydraten** (roze), **Eiwit** (blauw), **Vet** (oranje),
  elk met het percentage van het doel in het midden en *305 g over* (of
  *20 g te veel*) eronder. Zonder doel: de grammen, geen percentage. Een
  onbekende waarde blijft een ondergrens (≥).
- De maaltijden zoals nu. Leeg: een appeltje en *Je hebt niets ingevoerd
  vandaag*.
- Een ronde **+**-knop rechtsonder: *Log voeding* op het tabblad Zoek.
- De pijltjes voor een andere dag verdwijnen: de kalender doet dat.

### 2. De kalender

Een blad onderaan met de maand, *Ma* tot *Zo*, pijltjes naar een andere
maand, vandaag in de accentkleur, de gekozen dag gemarkeerd, en een stipje
onder elke dag waarop je iets invulde. **Bevestigen** opent die dag.

### 3. Log voeding

Eén scherm met bovenaan een kruisje en *Log voeding* (en de maaltijd als
keuze), en onderaan een zwevende balk met drie tabbladen:

- **AI-scan:** de uitleg van de fotoschatting en twee knoppen, *Foto
  maken* en *Uit je galerij*. Daarna het bestaande controlescherm. Zonder
  coachsleutel van Google: uitleg hoe je de coach aanzet. Geen "PRO".
- **Zoek:** een zoekveld, een hartje voor je favorieten, en chips *Alles*,
  *Mijn producten* en *Recent*. Zonder zoekterm staan je recente producten
  en daaronder de basislijst. Met een zoekterm: je eigen producten en de
  basislijst, terwijl je typt; met *Producten online opzoeken* aan zoekt
  Enter (of de knop *Zoek online*) bij Open Food Facts. Elke regel:
  naam, *69 kcal · 1 stuk (50 g)*.
- **Barcode:** de camera in het scherm, met een kader in het midden en
  *Scan de barcode binnen het kader*. Zelfde gedrag als nu.

### 4. De basislijst

- Ongeveer 300 gewone voedingsmiddelen (ei, kipfilet, rijst, brood,
  appel, melk, kaas...) met een Nederlandse naam, waarden per 100 g en een
  portie ("1 stuk (50 g)"), uit USDA FoodData Central (SR Legacy en
  Foundation Foods, publiek domein).
- Gegenereerd door een tool in `tool/`, zoals de oefeningencatalogus, naar
  `assets/data/foods.json`, met bron en datum erin.
- Bij het ontgrendelen in de tabel `foods` gezet met vaste id's (UUID v5)
  en bron `base`, alleen als ze er nog niet staan; een product dat je
  aanpast, blijft van jou. Archiveren kan, verwijderen niet.
- Bronvermelding in *Over FitLog*: "Basisproducten: USDA FoodData Central".

### 5. De intake, en je doelen

De eerste keer dat je Voeding opent, een korte reeks schermen. Wat FitLog al
weet, staat ingevuld en kan je aanpassen:

1. **Geslacht** (uit je profiel).
2. **Leeftijd** (uit je geboortedatum).
3. **Lengte** (uit je profiel) en **gewicht** (je laatste weging).
4. **Training:** *1-3*, *3-5* of *5+* keer per week, voorgesteld uit het
   gemiddelde van je workouts van de laatste vier weken.
5. **Buiten de gym:** *vooral zittend*, *licht actief*, *actief*.
6. **Je doel:** *afvallen*, *op gewicht blijven*, *aankomen*.

Wat je hier verandert aan geslacht, lengte of gewicht, gaat naar je profiel
of je metingen, zoals daar zelf invullen.

**De berekening (FitLog zelf, offline):**

- Rustverbruik met Mifflin-St Jeor: 10 × kg + 6,25 × cm − 5 × leeftijd,
  + 5 voor een man, − 161 voor een vrouw (zonder geslacht: het gemiddelde).
- Maal een factor uit training en buiten de gym, van 1,3 tot 1,9.
- Doel: afvallen − 20 %, op gewicht 0, aankomen + 10 %.
- Eiwit 1,8 g per kg (2,0 bij afvallen), vet 25 % van de kcal,
  koolhydraten de rest.
- Nooit onder 1500 kcal voor een man of 1200 voor een vrouw.
- Afgerond op 10 kcal en op hele grammen.

Het scherm toont het resultaat met *Zo komen we eraan*, en twee knoppen:
**Overnemen** en **Vraag de coach** (alleen met coach én gezondheid delen
aan). De coach krijgt dan de intake en de berekening, en antwoordt met een
doelkaart (de bestaande `propose_nutrition_targets`), zodat jij beslist.
Daarna altijd aan te passen in Instellingen → Voeding, waar ook *Opnieuw
berekenen* staat.

De grens blijft: een getal is een schatting. Het scherm zegt dat, en de
coach blijft geen doel geven aan wie tekenen van een eetstoornis laat zien.

### 6. Database (schema 69)

`app_settings`: `nutrition_intake_done` (uit), `nutrition_goal`
(`lose` / `keep` / `gain`, leeg), `nutrition_training`
(`low` / `mid` / `high`, leeg), `nutrition_daily_activity`
(`sitting` / `light` / `active`, leeg). De basislijst staat in `foods` met
bron `base`: geen nieuwe tabel.

## Stappen

Elke stap een commit, met de volledige suite groen.

1. **Basislijst** (Codex, in een eigen worktree): de tool, `foods.json`,
   het zetten in `foods`, zoeken erin, de bronvermelding, en tests.
2. **Rekenregels voor doelen en verbranding** (`core/calc`), met tests.
3. **Intake** en schema 69.
4. **Vandaag**, de kalender en *Log voeding* met de drie tabbladen.
5. **Coach** voor de intake, de teksten, en DECISIONS 326 e.v.

## Bewust niet

Boodschappen (het karretje en het tabblad), maaltijden of recepten, en
foto's bij producten.

## Na de review (6 december 2026)

Codex (`.kantoor/reviews/voeding-2-plan-review.md`, AANPASSEN, zeven
punten). Wat hieronder staat, gaat voor op wat erboven staat.

### A. Wanneer FitLog géén doel uitrekent

Het logboek blijft altijd bruikbaar; alleen het automatische doel blijft
weg, met de zin waarom en de raad om met een arts of diëtist te praten:

- jonger dan 18 (de intake vraagt je geboortedatum als die ontbreekt);
- zwanger of borstvoeding (de intake vraagt het, behalve bij *man*);
- gewicht buiten 30-300 kg, lengte buiten 120-230 cm, leeftijd boven 100;
- *afvallen* met een BMI onder 18,5: dan wordt *afvallen* niet
  aangeboden, en zegt de intake waarom;
- *afvallen* waarbij de ondergrens op of boven het onderhoud uitkomt: dan
  is het doel *op gewicht blijven*, en zegt het scherm dat.

In die gevallen is ook **Vraag de coach** er niet: de coach is geen omweg.
*Anders* of *liever niet zeggen* als geslacht: het gemiddelde (−78), met de
hogere ondergrens van 1500 kcal.

### B. Het rekencontract

1. **Training:** afgewerkte workouts met een starttijd in de 28 volledige
   trainingsdagen vóór vandaag (vandaag telt niet), gedeeld door 4. Vanaf 5
   per week *5+*, vanaf 3 *3-5*, anders *1-3*; zonder geschiedenis *1-3*,
   als voorstel. Jij kiest.
2. **Factor** (een schatting van FitLog, naar de PAL-niveaus van de
   NIDDK): buiten de gym 1,30 / 1,45 / 1,60 (zittend, licht, actief), plus
   0,05 / 0,15 / 0,30 voor 1-3 / 3-5 / 5+, begrensd op 1,30-1,90. De negen
   waarden: 1,35 1,45 1,60 / 1,50 1,60 1,75 / 1,65 1,75 1,90.
3. **Volgorde:** onderhoud = rust × factor → doelpercentage (−20 / 0 / +10)
   → ondergrens (1500 man of onbekend, 1200 vrouw) → afronden op 10 kcal →
   eiwit → vet → koolhydraten.
4. **Eiwit:** 1,8 g/kg (2,0 bij afvallen), met bij een BMI boven 30 het
   gewicht bij BMI 27 als basis, en nooit meer dan 35 % van de kcal.
5. **Vet:** 25 % van de kcal, minstens 0,6 g/kg (ook dan het aangepaste
   gewicht).
6. **Koolhydraten:** de rest, à 4 kcal/g (eiwit 4, vet 9); nooit onder nul
   door de grens op eiwit.
7. **Voorbeelden**, met een tolerantie van 10 kcal en 1 g: man 80 kg,
   180 cm, 30 j, 3-5, zittend, op gewicht → 2580 kcal, 144 g eiwit, 72 g
   vet, 339 g koolhydraten; vrouw 45 kg, 150 cm, 60 j, afvallen, zittend,
   1-3 → BMI 20, ondergrens 1200 kcal; vrouw 100 kg, 160 cm, 60 j,
   afvallen, zittend → eiwit begrensd op 35 %.

### C. Het vlammetje

- **Wat het is:** actief verbruik bovenop rust, een schatting, nooit in een
  doel, rapport of op Start.
- **Workouts:** afgewerkte workouts die binnen de trainingsdag (04.00-04.00)
  begonnen, (5 − 1) MET × kg × uren - netto, zonder de rust die al in je
  rustverbruik zit.
- **Stappen:** het dagtotaal van Health Connect voor de kalenderdag van die
  trainingsdag (een 04.00-totaal bestaat niet), × 0,0005 × kg. Stappen
  tijdens een workout kunnen dubbel tellen; de uitleg zegt het.
- Zonder gewicht: geen vlammetje, maar *Gewicht nodig*. Voor een dag in de
  toekomst: niets.

### D. De intake bij een upgrade, overslaan en opslaan

- Ze verschijnt bij het openen van Voeding als ze nog niet gedaan is **en**
  er nog geen enkel doel staat. Wie al doelen heeft (handmatig of van de
  coach), krijgt ze niet opgedrongen, maar ziet in Instellingen → Voeding
  *Doelen berekenen*.
- **Overslaan** zet ze op gedaan, zonder iets anders te schrijven.
  Terugkeren of afbreken schrijft niets.
- Pas **Overnemen** schrijft, in één transactie: geslacht, lengte en
  geboortedatum naar het profiel (alleen wat veranderde); een weging alleen
  als het gewicht meer dan 0,05 kg verschilt van je laatste; de keuzes; de
  vier doelen; en *gedaan*. De knop werkt één keer. Lengte en gewicht
  volgen je eenheden (cm/inch, kg/lb) met de bestaande omrekening.
- Een teruggezette back-up neemt alles mee zoals het was.

### E. Vraag de coach, bij de intake

- Alleen met voeding én gezondheid delen aan, een sleutel, en de daglimiet
  niet bereikt, alles nagekeken op het moment van versturen.
- Het maakt een nieuw gesprek *Je voedingsdoelen* met één vraag: de
  intakewaarden en de berekening, als tekst. Die vraag wordt bewaard met de
  markering van voeding (`je voeding: je intake`), zodat ze nooit meer
  meegaat met een schakelaar uit, ook als het antwoord mislukt.
- De coach antwoordt met de bestaande doelkaart (DECISIONS 325): jij
  beslist, de kaart neemt over wat ze noemt.

### F. De basislijst, reproduceerbaar

- **Bron:** USDA FoodData Central, SR Legacy (april 2018) en Foundation
  Foods (de release die de tool gebruikt, met datum in `foods.json`).
- **Sleutel:** een eigen catalogussleutel per product (`ei`, `kipfilet`),
  het id is UUID v5 van `fitlog-food:<sleutel>` in een vaste namespace; het
  `fdcId` staat apart als herkomst. Geen barcode.
- **Waarden:** kcal uit nutriënt 1008, anders 2047, anders 2048, anders
  kJ (1062) / 4,184; zonder kcal valt het product weg. Eiwit 1003, vet
  1004, vezels 1079, koolhydraten 1005 *min* vezels (zoals op een Europees
  etiket), niet onder nul. Een ontbrekende macro blijft leeg.
- **Portie:** een vaste FitLog-portie in de lijst (*1 stuk (50 g)*), anders
  geen portie (dan per 100 g).
- **Zetten:** bij het ontgrendelen, in één transactie, alleen wat er nog niet
  staat (`insertOrIgnore` op het vaste id): een gearchiveerd of aangepast
  basisproduct blijft zoals het is. Aangepast blijft het bron `base`.

### G. Loggen, filters en onvolledige cijfers

- **Snel** en **Nieuw product** staan bovenaan het tabblad Zoek, altijd,
  ook zonder zoekterm, resultaten of internet.
- **Alles:** zonder zoekterm eerst *Recent*, dan de basislijst op naam; met
  zoekterm je producten, dan de basislijst, elk hoogstens 30, favorieten
  eerst. **Mijn producten:** bron `own` en `off`. **Recent:** wat je laatst
  at. **Hartje:** je favorieten.
- **Ringen:** het percentage is van het doel; met een onbekende waarde staat
  er *≥ 42 %* en *≤ 120 g over*. Zonder doel, of een doel van 0: alleen
  de grammen, geen percentage, geen deling.
- De kalenderstipjes en elke ingave gebruiken de dagsleutel van 04.00.

### H. Stappen, herzien

1. Basislijst (Codex, eigen worktree). 2. Rekenregels doelen en vlammetje
(gedeeltelijk gebouwd). 3. Intake en schema 69. 4. Vandaag, kalender en
Log voeding. 5. Coach bij de intake, teksten, DECISIONS 326 e.v.

### Tweede ronde (6 december 2026)

Na de tweede review (AANPASSEN, zeven kleinere punten):

1. **Veiligheid.** De intake vraagt iedereen (ook bij *man*): *zwanger of
   borstvoeding?* en *heb je nu of vroeger een eetstoornis, of maak je je
   zorgen over wat je eet?*. Ja op een van beide: geen doel en geen
   *Vraag de coach*, wel het logboek en de raad om met een arts of diëtist
   te praten. **Volgende** werkt pas met een geldig antwoord; overslaan kan
   altijd. Een afvaldoel dat op de ondergrens (1200/1500) uitkomt, wordt
   voorgesteld met de zin *Dat is laag: houd het niet langer dan een paar
   weken vol zonder begeleiding.* De ondergrens geldt **alleen bij
   afvallen**; komt ze op of boven het onderhoud, dan is het voorstel *op
   gewicht blijven* met het onderhoud zelf.
2. **Voorbeeld voor de grens op eiwit:** vrouw 55 kg, 150 cm, 60 j, 1-3,
   zittend, afvallen → 1200 kcal, eiwit 105 g in plaats van 110. Eiwit
   wordt naar beneden afgerond op hele grammen, zodat ook het opgeslagen
   getal onder de 35 % blijft; koolhydraten worden berekend uit de
   afgeronde eiwit en vet.
3. **Het vlammetje** maakt onderscheid tussen 0 stappen en geen stappen: zonder
   stapgegevens alleen de workouts met *Stappen niet beschikbaar*; zonder
   workouts en stappen geen schatting. De uitleg noemt beide vensters
   (workouts vanaf 04.00, stappen per kalenderdag).
4. **De intake en de coach.** *Vraag de coach* bewaart eerst je keuzes en
   correcties zoals *Overnemen* (zonder doelen) en zet de intake op gedaan;
   de doelkaart verandert daarna alleen de doelen die ze noemt. *Opnieuw
   berekenen* opent de intake opnieuw, ingevuld, en houdt je doelen tot je
   *Overnemen* tikt.
5. **Privacy van de coachintake.** De vraag gaat naar de dienst van de coach
   (nu alleen Gemini), met deze velden: leeftijd, geslacht, lengte, gewicht,
   trainingsband, activiteit, doel en de berekende waarden. Ze wordt
   bewaard met de voedingsmarkering op de vraag zelf, en de filter knipt
   vanaf een gemarkeerde vraag van de gebruiker even goed als vanaf een
   antwoord; opnieuw versturen kijkt beide schakelaars na. Voor een
   uitrol in Play blijven de voorwaarden van Google in de EER een open
   punt; voor eigen gebruik heeft de eigenaar beslist (antwoord 4).
6. **USDA:** koolhydraten blijven leeg als de koolhydraatwaarde of de vezels
   ontbreken. De Foundation-release staat vast in de tool, en elk item in
   de catalogus noemt zijn bereiding (rauw, gekookt, droog...) en het
   gekozen bronrecord.
7. **Ringen:** ligt het bekende deel al boven het doel, dan staat er *≥ X g
   te veel*; anders bij een onbekend deel *≤ Y g over*.
