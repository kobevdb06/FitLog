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
