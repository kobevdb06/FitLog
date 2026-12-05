# Voeding: plan

Opgesteld op 5 december 2026, op vraag van de eigenaar. Herzien dezelfde dag
na twee reviews van Codex (`.kantoor/reviews/voeding-plan-review.md`): de
eerste vijf blokkerende punten zijn verwerkt, het laatste (voedingsantwoorden
in de uitgaande chatgeschiedenis, stap 5) ook. Status: plan, nog niets gebouwd. De
antwoorden op de open beslissingen staan onderaan.

## Wat het moet kunnen

- Bijhouden wat je eet: kcal, eiwit, koolhydraten en vet, per maaltijd en
  per dag.
- Producten toevoegen: zelf, door een barcode te scannen, door online te
  zoeken, of door een foto van je bord.
- Dagdoelen die je zelf instelt, en zien hoeveel er nog over is.
- De coach kijkt mee, stelt voor en vinkt af, zoals bij supplementen.
- Het hele onderdeel is verborgen tot je het aanzet. Wie het niet aanzet,
  ziet er niets van en er gaat geen byte extra het internet op.

## Twee schakelaars, en wat er waarheen gaat

1. **Voeding bijhouden** (Instellingen, standaard uit). Uit betekent: geen
   tegel bij Profiel, geen blok op Start, geen coachtools, geen regels in het
   ochtendrapport of het weekoverzicht, en `/voeding` stuurt terug naar
   Profiel. Een blok dat al op Start stond, blijft in de indeling bewaard
   maar tekent niets, zodat het na opnieuw aanzetten op zijn plek terugkomt.
   Je gegevens blijven bewaard.
2. **Producten online opzoeken** (alleen zichtbaar als 1 aanstaat, standaard
   uit). Aanzetten vraagt eerst toestemming, met wat er weggaat: de barcode of
   de zoekterm, je IP-adres en de naam en versie van de app, naar Open Food
   Facts. Geen account, geen gewicht, geen andere gegevens. De tekst zegt ook:
   "Scan je een barcode die niet in je eigen producten staat, dan zoekt FitLog
   hem meteen online op." Uitzetten vraagt niets.

Zonder schakelaar 2 gaat er voor voeding niets naar Open Food Facts: je voert
zelf producten in, voegt snel kcal toe, kiest uit recent en favorieten, en een
scan zoekt alleen in je eigen producten (de scanner zelf draait op het
toestel).

De **fotoschatting** is een apart pad. Ze hangt niet aan schakelaar 2 maar aan
de coach: de foto gaat met je eigen sleutel naar dezelfde dienst als de coach,
Google Gemini. Zonder coachsleutel van Gemini is de knop er niet. Wat er
gebeurt, staat vóór het versturen op het scherm (zie *De fotoschatting*).
De toestemming kan je intrekken in Instellingen → Voeding.

## Hoe ik het zie

Geen zesde tabblad. Je komt er:

1. Via een tegel **Voeding** bij Profiel → Meer van jou, met een ondertitel
   als "1.640 / 2.400 kcal · 112 g eiwit".
2. Via een blok **Voeding** op Start, standaard uit (zie *Het blok op Start*).

Instellingen krijgt onder *Herstel* een ingang **Voeding** met
`nutrition_settings_screen.dart`: de twee schakelaars, de fototoestemming
(intrekken), en de doelen.

### Het dagscherm

- Bovenaan de dag, met pijltjes naar gisteren en morgen.
- Een ring met de kcal die nog over zijn, en drie balkjes: eiwit,
  koolhydraten, vet. Zonder doel staan er alleen de totalen.
- Vier maaltijden: **Ontbijt**, **Middag**, **Avond**, **Tussendoor**, elk
  met hun totaal en een +.
- De dag wisselt om 04:00, met dezelfde helper als supplementen en trainingen
  (`trainingDay`, `kDayStartHour`): de snack van 01:00 telt bij de dag ervoor.
- Een regel tik je aan om de hoeveelheid of de maaltijd te veranderen; naar
  links vegen verwijdert, met *ongedaan maken*.
- **Onbekende waarden:** kcal is altijd bekend; eiwit, koolhydraten en vet
  mogen onbekend zijn (snel toevoegen zonder macro's, of een product van Open
  Food Facts waar een waarde ontbreekt). Een onbekende waarde telt niet als 0:
  een totaal met een onbekend deel staat er als "≥ 84 g eiwit", met een kleine
  uitleg "2 regels zonder eiwit".

### Iets toevoegen (+)

Eén blad met bovenaan een zoekveld en vier knoppen: **Scannen**, **Foto**,
**Snel** en **Nieuw product**.

- **Zonder te typen:** je recente producten en je favorieten. Eén tik, dan de
  hoeveelheid in gram of in porties, en klaar.
- **Zoeken** doorzoekt je eigen producten terwijl je typt; dat gaat nooit
  online. Met schakelaar 2 aan staat eronder **Zoek online**: een knop, want
  Open Food Facts staat maar 10 zoekopdrachten per minuut toe.
- **Scannen** gebruikt de scanner die er al is voor routines (mobile_scanner,
  ML Kit in de app, telemetrie geblokkeerd volgens DECISIONS 266; die regel in
  het manifest en zijn test blijven), met EAN-13, EAN-8, UPC-A en UPC-E erbij.
  - Een barcode met een foute controlecijfer wordt genegeerd.
  - UPC-A wordt EAN-13 met een voorloopnul, UPC-E wordt eerst UPC-A: één
    sleutel per product. Voorloopnullen blijven, de barcode is tekst.
  - Zolang een opzoeking loopt, worden nieuwe scans genegeerd.
  - Eerst je eigen producten, ook gearchiveerde. Niets gevonden en
    schakelaar 2 aan: opzoeken bij Open Food Facts. Niets gevonden of
    schakelaar 2 uit: **Nieuw product** met de barcode al ingevuld.
- **Snel** is kcal, en desgewenst eiwit, koolhydraten en vet, met een
  optionele naam. Voor het restaurant of een stuk taart.
- **Nieuw product:** naam, merk, waarden per 100 g (kcal verplicht), en een
  portie ("1 boterham = 35 g").

### Open Food Facts

- **Barcode:** `GET https://world.openfoodfacts.org/api/v3/product/<code>?fields=code,product_name,product_name_nl,brands,nutriments`
  — alleen `energy-kcal_100g`, `proteins_100g`, `carbohydrates_100g`,
  `fat_100g` en `fiber_100g` worden gelezen. Ontbreekt kcal maar is er
  `energy-kj_100g`, dan kcal = kJ / 4,184. Geen kcal en geen kJ: het product
  opent als *Nieuw product* met de rest ingevuld.
- **Zoeken:** `GET https://world.openfoodfacts.org/cgi/search.pl?search_terms=<term>&json=1&page_size=20&fields=…`
  (zelfde velden). De exacte adressen staan één keer letterlijk in
  `ai_client.dart`; de barcode komt als padsegment achter het
  barcode-adres en de zoekterm als query-parameter achter het zoekadres,
  allebei gecodeerd, nooit als nieuw adres.
- Alleen HTTPS, **geen redirects** (`followRedirects = false`), geen
  productfoto's, en geen adressen uit een antwoord die verder gevolgd worden.
- **User-Agent:** `FitLog/<versie> (https://github.com/kobevdb06/FitLog)`.
  Geen naam, geen e-mail, geen toestel-id.
- Time-out 10 s. Een 429, 503 of time-out zegt "Open Food Facts is even niet
  bereikbaar, probeer het zo opnieuw" — iets anders dan "niet gevonden".
- **Lokaal bewaren:** een product van Open Food Facts komt pas in je eigen
  producten als je het **kiest** (een zoekresultaat dat je niet aantikt, wordt
  niet bewaard). Zolang het daar staat, ook gearchiveerd, wordt dezelfde
  barcode lokaal gevonden en niet opnieuw opgezocht. Je kunt de waarden
  aanpassen; de bron blijft `off`.
- **Bronvermelding** (ODbL): onder elk product en elk zoekresultaat van Open
  Food Facts, en in *Over FitLog*: "Gegevens van Open Food Facts, onder de
  Open Database License".

### De fotoschatting

1. **Foto** opent de camera (of de galerij). De foto wordt behandeld zoals bij
   de coach: rechtgezet volgens EXIF, verkleind tot 768 px, als JPEG zonder
   metadata, als `CoachImage`.
2. FitLog toont de foto met eronder: "Deze foto gaat naar Google Gemini, met
   jouw sleutel, en telt als een coachvraag. Met een gratis sleutel mag Google
   ze gebruiken om zijn diensten te verbeteren." en een knop **Schat met
   Gemini**. Pas die tik verstuurt iets. De eerste keer staat daar ook de
   toestemming (`nutrition_photo_ok`), met dezelfde voorwaardenlinks als de
   coachbanner.
3. Bij de tik wordt opnieuw gecontroleerd: voeding aan, toestemming gegeven,
   een Gemini-sleutel, en de daglimiet van de coach niet bereikt. De knop is
   uitgeschakeld zolang een vraag loopt (geen dubbele tik).
4. Eén vraag via `countedClient` (dezelfde telling, `usageSince` en
   `coachDayStart` als de coach; een verstuurde vraag die mislukt, telt ook):
   een vaste opdracht plus de foto. Geen chatgeschiedenis, geen profiel, geen
   tools. De vraag komt niet in de chatgeschiedenis en de foto niet in de
   foto-opslag van de coach.
5. **Antwoord:** alleen JSON, maximaal 8 kB, in de vorm
   `{"items":[{"name":"…","grams":180,"kcal":250,"protein":20,"carbs":12,"fat":14}],"confidence":"low|medium|high","note":"…"}`.
   Maximaal 12 onderdelen. Elke waarde moet eindig en niet negatief zijn,
   grams > 0, kcal ≤ 5000 per onderdeel; macro's mogen ontbreken (onbekend).
   Een leeg, afgebroken of ongeldig antwoord geeft "Gemini kon hier geen
   schatting van maken" en bewaart niets.
6. FitLog toont de onderdelen als een lijst die je aanpast: gram wijzigen
   (kcal en macro's schalen evenredig mee met de oorspronkelijke verhouding),
   een onderdeel schrappen of toevoegen. Bovenaan: "Schatting door AI, kan er
   flink naast zitten".
7. Pas **Toevoegen aan Middag** (of een andere maaltijd, op de gekozen dag)
   bewaart: alle overgebleven regels in één transactie, met bron `photo` en
   het label *AI-schatting*.
8. De foto wordt niet bewaard. Het tijdelijke camerabestand wordt opgeruimd
   na versturen, bij annuleren, bij een fout en bij het verlaten van het
   scherm, en de client wordt gesloten. Google heeft de foto wel ontvangen
   zodra je op **Schat met Gemini** tikte, ook als je daarna niets toevoegt;
   dat staat zo in de privacyteksten.

Op de emulator test ik dit alleen met een nep-client; de eerste echte
schatting doe jij op je gsm.

### Doelen

Kcal, eiwit, koolhydraten en vet, elk optioneel, door jou ingevuld. FitLog
rekent zelf geen doel uit (in de lijn van DECISIONS 160: geen verzonnen
getal). De coach mag er een voorstellen; zie hieronder. Doelen hebben geen
geschiedenis: rapporten over een vorige dag gebruiken de doelen van nu, en
zeggen dat niet anders.

### Het blok op Start

Zoals supplementen (DECISIONS 313, 314, 316, 318):

- `HomeBlock.nutrition` met sleutel `voeding`, standaard uit, ook in een
  opgeslagen indeling die het blok nog niet kent.
- `homeBlockFilled` is onwaar als voeding uit staat; het blok staat dan ook
  niet tussen de *Indelen*-chips.
- Bij je eerste bewaarde regel ooit, ook vanaf een coachkaart of foto, vraagt
  FitLog één keer "Ook op Start?". Nee is nee; daarna kan het via *Indelen*.
  De luisteraar zit op Start, die altijd leeft (313), net als bij supplementen.

### De coach

De drie tools bestaan alleen als **voeding aan** én **gezondheidsgegevens
delen** aan staan. Die twee voorwaarden gelden bij het aanbieden van de tools,
bij het uitvoeren ervan, en bij het toepassen van een kaart: een oude kaart
in de geschiedenis die je aantikt nadat een van beide uit ging, doet niets en
zegt waarom.

- **`nutrition`** (lezen): per dag de totalen en de doelen, voor ten hoogste
  14 dagen, en op vraag de regels per maaltijd voor ten hoogste 3 dagen en 60
  regels. Dagen, geen uren. Onder het antwoord staat wat hij las, zoals bij
  de andere opzoekingen (DECISIONS 125): "je voeding van de laatste 7 dagen".
- **`propose_food_log`**: "Zal ik 250 g magere kwark bij Ontbijt zetten?" als
  kaart met **Toevoegen**. Een tweede tik schrijft niets meer; de regel is
  ongedaan te maken.
- **`propose_nutrition_targets`**: een voorstel voor je doelen, als kaart met
  **Overnemen** en **Aanpassen**. Nooit vanzelf. De beschrijving van de tool
  draagt dezelfde grens als de prompt: geen doel voor iemand die tekenen van
  een eetstoornis laat zien.
- `kCoachLimits` wordt herschreven binnen de bestaande limiet van 4700
  tekens: de zin "je schrijft geen supplementen voor" volgt DECISIONS 317
  (voorstellen alleen op vraag, doorverwijzen bij medicatie, zwangerschap of
  klachten); medicatie blijft verboden; de eetstoornisregel blijft en geldt
  ook voor doelen.
- De validatie van een voorstel (eindige, niet-negatieve waarden, kcal
  verplicht) is dezelfde als die van de gewone bewerkschermen.

### Ochtendrapport en weekoverzicht

- **Wat je zelf ziet** (voeding aan, los van gezondheid delen): in het
  ochtendrapport "Gisteren: 2.180 / 2.400 kcal, 140 g eiwit"; in het
  weekoverzicht "Gemiddeld 2.250 kcal en 138 g eiwit, over 5 van de 7
  dagen" — het gemiddelde is over de dagen waarop je iets invulde, en de
  noemer staat erbij. Met ontbrekende macro's staat ook het gemiddelde als
  ondergrens ("≥ 138 g eiwit").
- **Wat de coach krijgt:** alleen met voeding aan én gezondheid delen. In
  `MorningFacts.forCoach` en `WeekFacts.forCoach` zijn de voedingsvelden
  standaard afwezig en worden ze alleen expliciet toegevoegd. Omdat
  `WeekFacts.forCoach()` nu `toJson()` overneemt en ook door commando's en
  geplande prompts gebruikt wordt, komt er een test die dat voor elk van die
  paden nakijkt.
- Coachtekst die al geschreven is, blijft op het scherm staan zoals ze
  geschreven is, ook als je voeding later uitzet: geschiedenis wordt niet
  herschreven.
- **Maar ze gaat niet opnieuw mee.** Een vervolgvraag stuurt de vorige
  beurten mee (`chat_providers.dart`, tot 20 beurten). Een antwoord dat
  steunde op de tool `nutrition`, of een voedingskaart droeg, is herkenbaar
  aan wat er bij het bericht bewaard wordt (`lookups`, de kaart). Een
  latere beurt kan die cijfers herhalen zonder zelf iets op te zoeken, dus
  de markering werkt door: vanaf de eerste vraag waarop zo'n antwoord kwam,
  telt **alles wat volgt in dat gesprek** als voedingsgeschiedenis. Staat
  voeding of gezondheid delen uit op het moment van een nieuwe vraag, dan
  gaan alleen de beurten vóór dat punt mee. Een test bouwt de keten
  (antwoord met voedingslookup, dan een vervolgantwoord zonder lookup), zet
  telkens één van beide schakelaars uit, en kijkt na dat geen van die
  beurten in de eerstvolgende uitgaande payload zit.

## Waar de code staat

`test/architecture_test.dart` verbiedt dat features elkaar wederzijds
importeren, en dat core een feature importeert. Daarom:

- **`lib/core/db/`**: de tabellen, `NutritionDao`, en de gedeelde types.
- **`lib/core/calc/nutrition.dart`**: de rekenregels (een regel uit een
  product en een hoeveelheid, dagtotalen met onbekende waarden, gemiddelden).
  Pure Dart, zodat chat, morning, review en dashboard ze gebruiken zonder de
  feature te importeren.
- **`lib/features/nutrition/`**: de schermen, providers, de scanner-flow en de
  fotoschatting. Mag `chat` importeren (`nutrition → chat`): de fotoschatting
  roept `countedClient` aan, de opzoeking `FoodLookup`.
- **`lib/features/chat/`**: de drie coachtools, hun kaarten, en `FoodLookup`
  in `ai_client.dart`. **Chat importeert nooit `nutrition`**; wat de kaarten
  nodig hebben, komt uit `core`.
- Morning, review en dashboard lezen via `core`; het dashboardblok mag
  `nutrition` importeren zoals het `supplements` importeert.

## Netwerk

De regel "precies één bestand in `lib/` mag het internet op" (DECISIONS 124,
127) blijft. Er komt een kleine `FoodLookup` bij in `ai_client.dart`, met de
twee adressen hierboven, zonder pakket `openfoodfacts`. Een nieuwe beslissing
vult 124 aan: Open Food Facts is de eerste dienst zonder sleutel, en de
schakelaar is daar *Producten online opzoeken* in plaats van de sleutel.

`test/security/offline_test.dart` gaat zo mee:

- de twee adressen in de lijst van toegelaten URL's;
- `world.openfoodfacts.org` in de lijst van toegelaten hosts;
- `openfoodfacts.org` in de lijst van hosts die geen ander bestand mag noemen;
- het manifestcommentaar noemt nog steeds "AI coach", en nu ook Open Food
  Facts;
- de ML Kit-regel blijft ongewijzigd.

Met een nep-HTTP-client komen er tests dat er **geen** verzoek naar Open Food
Facts vertrekt als voeding uit staat, als online opzoeken uit staat, als de
toestemming geweigerd werd, als je alleen typt, en als een scan lokaal
gevonden wordt.

De fotoschatting gebruikt de bestaande Gemini-client en voegt geen host toe.

### Teksten die eerst omgaan

Volgens DECISIONS 124 gaan de teksten om vóór de netwerkpaden aan kunnen, in
dezelfde stap, niet erna:

- In de app: onboarding (`onboarding_flow.dart`), *Over FitLog*
  (`about_screen.dart`, met de ODbL-vermelding), Instellingen
  (`settings_screen.dart`), de coachbanner `kCoachPrivacy` en de tekst bij
  *gezondheidsgegevens delen* (`coach_settings_screen.dart`), de uitgezette
  coach (`coach_screen.dart`), de sleutelwizard (`coach_key_screen.dart`) en
  de foutteksten in `ai_client.dart` die zeggen dat de coach het enige is.
- Buiten de app: `docs/index.html` (ook de beschrijving), `docs/privacy.html`
  (wat er naar Open Food Facts gaat, met de User-Agent; wat Google bij een
  foto en bij gedeelde voedingsgegevens ontvangt; dat wat verstuurd is onder
  de voorwaarden van de ontvanger valt), `docs/handleiding.html`, `README.md`,
  de beschrijving in `pubspec.yaml` en het commentaar in het manifest.
- Play *Data safety* volgt bij de lancering.

## Database (schema 68)

Conventies zoals in `docs/DATA_MODEL.md`: id's zijn UUID v4 als tekst,
tijdstippen zijn epoch-milliseconden in UTC, enums zijn Engelse tekst,
gewicht in gram, energie in kcal.

- **`foods`**: `id`, `name`, `brand` (leeg mag), `barcode` (tekst, leeg mag,
  uniek als ingevuld), `kcal_100g` (verplicht), `protein_100g`,
  `carbs_100g`, `fat_100g`, `fiber_100g` (leeg = onbekend), `serving_grams`
  en `serving_name` (leeg mag), `source` (`own` / `off`), `favorite`,
  `archived`, `created_at`, `updated_at`.
- **`food_entries`**: `id`, `day` (int `yyyymmdd`, trainingsdag; met index),
  `meal` (`breakfast` / `lunch` / `dinner` / `snack`), `food_id` (leeg mag,
  `ON DELETE SET NULL`), `name`, `source` (`food` / `quick` / `photo` /
  `coach`), `created_at`, en:
  - `grams` (leeg bij snel toevoegen),
  - `kcal_100g`, `protein_100g`, `carbs_100g`, `fat_100g`: een kopie van het
    product op het moment van loggen (leeg bij snel toevoegen), zodat je de
    hoeveelheid later kunt veranderen zonder het product te raadplegen, ook
    als het intussen veranderd of verwijderd is;
  - `kcal`, `protein`, `carbs`, `fat`: de waarden van deze regel (macro's
    leeg = onbekend). Bij een regel met `grams` worden ze herrekend als je
    de hoeveelheid verandert; bij snel toevoegen pas je ze rechtstreeks aan.
- **`app_settings`**: `track_nutrition` (uit), `nutrition_online` (uit),
  `nutrition_photo_ok` (uit), `nutrition_home_offered` (uit),
  `target_kcal`, `target_protein`, `target_carbs`, `target_fat` (leeg).

De versleutelde back-up kopieert het hele databasebestand en *alles wissen*
verwijdert het, dus beide nemen de nieuwe tabellen vanzelf mee. Kopieën die je
zelf ergens bewaarde, vallen daar buiten.

`migration_test`:

- een test 67 → 68 met bestaande gegevens: de nieuwe tabellen bestaan, de
  schakelaars staan uit, de doelen zijn leeg, `foreign_key_check` is leeg, en
  `ON DELETE SET NULL` werkt;
- elke test die van een huidige database een oudere maakt, laat
  `food_entries` en daarna `foods` vallen en haalt de nieuwe kolommen uit
  `app_settings`;
- de vaste `67` wordt `68`.

`docs/DATA_MODEL.md` krijgt de rijen voor schema 67 én 68.

## Stappen

Elke stap is een eigen commit, met de volledige suite groen.

1. **Basis.** Schema 68, de tabellen, `NutritionDao`, `core/calc/nutrition.dart`
   (regels, totalen met onbekend, gemiddelden, barcodes normaliseren en
   controleren), de migratietests, `DATA_MODEL.md`. DECISIONS 320 e.v.
2. **Schermen, offline.** Instellingen → Voeding met schakelaar 1 en de
   doelen, het dagscherm, het toevoegblad zonder internet (recent, favorieten,
   lokaal zoeken, snel, nieuw product, lokaal scannen), product bewerken, de
   tegel bij Profiel, `/voeding` afgeschermd. Getest op de emulator op 360 dp
   en tekstschaal 1.4.
3. **Online opzoeken.** Eerst alle teksten van *Teksten die eerst omgaan*.
   Daarna schakelaar 2 met zijn toestemming, `FoodLookup`, opzoeken na een
   scan en via **Zoek online**, lokaal bewaren bij kiezen, de bronvermelding,
   de deurtest en de tests met de nep-client.
4. **Fotoschatting.** De knop, de toestemming en het intrekken ervan, het
   controlescherm, de vraag via `countedClient`, het controleblad, en de
   tests: wat er verstuurd wordt, de limiet, annuleren, fouten, ongeldige
   JSON, en dat alleen bevestigen iets schrijft.
5. **Coach, rapporten en Start.** De drie coachtools en hun kaarten,
   `kCoachLimits`, voedingsantwoorden uit de uitgaande geschiedenis als de
   schakelaars uit staan, het ochtendrapport, het weekoverzicht, het blok op Start
   met "Ook op Start?", en de tests voor elke combinatie van de twee
   schakelaars bij tools, oude kaarten en rapporten.

## Bewust niet in de eerste versie

Recepten, een maaltijd of dag kopiëren, micronutriënten, een ingebouwde
voedingsdatabank (NEVO, CIQUAL), Health Connect-voeding, een CSV-export, een
melding om te loggen, een Android-widget, en een geschiedenis van doelen.

## Open beslissingen voor de eigenaar

1. Eén of twee schakelaars?
2. De netwerkcode in hetzelfde ene bestand, of een tweede bestand toelaten?
3. Een ingebouwde databank voor onverpakt eten, of volstaat Open Food Facts?
4. Mag de coach erbij?
5. Eerst 1.71.0 uitbrengen, of meteen beginnen?
6. **Voor de release met de fotoschatting, niet voor het bouwen:** de review
   wijst erop dat Google voor API-gebruik dat in de EER, Zwitserland of het VK
   beschikbaar gemaakt wordt, andere voorwaarden noemt (betaalde diensten,
   gekoppeld aan Cloud Billing) dan voor de gratis sleutel. Dat geldt nu al
   voor de coach. Hoe wil je bevestigen dat FitLog daaraan voldoet?

### Antwoorden (5 december 2026)

1. Twee schakelaars.
2. Hetzelfde bestand.
3. Open Food Facts is genoeg.
4. De coach mag er zeker bij. Er komt ook een fotoschatting bij: een foto
   van je eten, en een AI die de kcal schat.
5. 1.71.0 is eerst uitgebracht (5 december 2026).
6. Nog open. Bouwen gaat door met nep-clients; de vraag moet beantwoord zijn
   vóór de eerste echte foto-upload en vóór een release met de
   fotoschatting. De zin over de gratis sleutel op het controlescherm, en de
   coach- en privacyteksten, worden dan op dat antwoord afgestemd.
