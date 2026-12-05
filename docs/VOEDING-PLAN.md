# Voeding: plan

Opgesteld op 5 december 2026, op vraag van de eigenaar. Status: plan, nog
niets gebouwd. De antwoorden op de open beslissingen staan onderaan.

## Wat het moet kunnen

- Bijhouden wat je eet: kcal, eiwit, koolhydraten en vet, per maaltijd en
  per dag.
- Producten toevoegen: zelf, door een barcode te scannen, door online te
  zoeken, of door een foto van je bord.
- Dagdoelen die je zelf instelt, en zien hoeveel er nog over is.
- De coach kijkt mee, stelt voor en vinkt af, zoals bij supplementen.
- Het hele onderdeel is verborgen tot je het aanzet. Wie het niet aanzet,
  ziet er niets van en er gaat geen byte extra het internet op.

## Twee schakelaars

1. **Voeding bijhouden** (Instellingen, standaard uit). Uit betekent: geen
   tegel bij Profiel, geen blok op Start, geen coachtools, geen regels in het
   ochtendrapport of het weekoverzicht. Zoals alcohol en Health Connect nu
   verdwijnen.
2. **Producten online opzoeken** (alleen zichtbaar als 1 aanstaat, standaard
   uit). Aanzetten vraagt eerst toestemming, met wat er weggaat: alleen de
   barcode of de zoekterm, en je IP-adres, naar Open Food Facts. Geen account,
   geen gewicht, geen andere gegevens.

Zonder schakelaar 2 werkt voeding volledig offline: eigen producten, snel
toevoegen, recent en favorieten.

De **fotoschatting** hangt niet aan schakelaar 2 maar aan de coach: ze gaat
met je eigen sleutel naar dezelfde dienst als de coach (Google Gemini). Zonder
coachsleutel is de knop er niet. De eerste keer vraagt FitLog toestemming:
"De foto gaat naar Google. Met een gratis sleutel mag Google ze gebruiken om
zijn modellen te verbeteren."

## Hoe ik het zie

Geen zesde tabblad. Je komt er:

1. Via een tegel **Voeding** bij Profiel → Meer van jou, met een ondertitel
   als "1.640 / 2.400 kcal · 112 g eiwit".
2. Via een blok **Voeding** op Start, standaard uit. Bij je eerste ingave
   vraagt FitLog "Ook op Start?", zoals bij supplementen.

### Het dagscherm

- Bovenaan de dag, met pijltjes naar gisteren en morgen.
- Een ring met de kcal die nog over zijn, en drie balkjes: eiwit,
  koolhydraten, vet. Zonder doel staan er alleen de totalen.
- Vier maaltijden: **Ontbijt**, **Middag**, **Avond**, **Tussendoor**, elk
  met hun totaal en een +.
- De dag wisselt om 04:00, net als bij supplementen en trainingen: de snack
  van 01:00 telt bij de dag ervoor.
- Een regel tik je aan om de hoeveelheid of de maaltijd te veranderen; naar
  links vegen verwijdert, met *ongedaan maken*.

### Iets toevoegen (+)

Eén blad met bovenaan een zoekveld en vier knoppen: **Scannen**, **Foto**,
**Snel** en **Nieuw product**.

- **Zonder te typen:** je recente producten en je favorieten. Eén tik, dan de
  hoeveelheid in gram of in porties, en klaar.
- **Zoeken** doorzoekt eerst je eigen producten, terwijl je typt. Met
  schakelaar 2 aan staat eronder **Zoek online**: een knop, geen
  zoek-terwijl-je-typt, want Open Food Facts staat maar 10 zoekopdrachten per
  minuut toe.
- **Scannen** gebruikt de scanner die er al is voor routines (mobile_scanner,
  ML Kit in de app, telemetrie geblokkeerd volgens DECISIONS 266), met EAN-13,
  EAN-8 en UPC erbij. Eerst wordt in je eigen producten gezocht. Niets
  gevonden en schakelaar 2 aan: opzoeken bij Open Food Facts. Niets gevonden
  of schakelaar 2 uit: **Nieuw product** met de barcode al ingevuld.
- **Snel** is alleen kcal, en desgewenst eiwit, koolhydraten en vet, met een
  optionele naam. Voor het restaurant of een stuk taart.
- **Nieuw product:** naam, merk, waarden per 100 g, en een portie ("1 boterham
  = 35 g").

Een product van Open Food Facts wordt lokaal bewaard: dezelfde barcode gaat
nooit twee keer het internet op. Je kunt de waarden aanpassen, want de
gegevens zijn door vrijwilligers ingevoerd en niet altijd juist. Onder elk
product van Open Food Facts en in *Over FitLog* staat "Gegevens van Open Food
Facts, onder de ODbL" (verplicht).

### De fotoschatting

1. **Foto** opent de camera. De foto wordt verkleind zoals bij de coach.
2. Eén vraag aan Gemini, met een vaste opdracht: benoem wat je ziet, schat per
   onderdeel het gewicht in gram en de kcal, eiwit, koolhydraten en vet, en
   zeg hoe zeker je bent. Het antwoord is JSON, geen chat.
3. FitLog toont de onderdelen als een lijst die je aanpast: gram wijzigen,
   een onderdeel schrappen of toevoegen. Bovenaan staat "Schatting door AI,
   kan er flink naast zitten".
4. Pas met **Toevoegen aan Middag** (of een andere maaltijd) wordt er iets
   bewaard. Elke regel draagt dan het label *AI-schatting*.

De foto zelf wordt niet bewaard. Een fotoschatting telt mee in de daglimiet
van de coach. Op de emulator test ik ze alleen met een nep-client; de eerste
echte schatting doe jij op je gsm.

### Doelen

Kcal, eiwit, koolhydraten en vet, elk optioneel, door jou ingevuld. FitLog
rekent zelf geen doel uit (in de lijn van DECISIONS 160: geen verzonnen
getal). De coach mag er wel een voorstellen; zie hieronder.

### De coach

Alleen als **Gezondheidsgegevens delen** aanstaat, zoals bij supplementen.

- **`nutrition`** (lezen): per dag de totalen, de doelen en, voor een korte
  periode, de regels per maaltijd. Dagen, geen uren.
- **`propose_food_log`**: "Zal ik 250 g kwark bij Ontbijt zetten?" als kaart
  met **Toevoegen**, en ongedaan maken.
- **`propose_nutrition_targets`**: een voorstel voor je doelen, als kaart met
  **Overnemen** en **Aanpassen**. Nooit vanzelf.
- In het ochtendrapport: de totalen van gisteren tegenover je doel. In het
  weekoverzicht: het gemiddelde per dag en het aantal dagen dat je iets
  invulde.

De grens in `kCoachLimits` gaat mee: "geen supplementen voorschrijven" klopt
al sinds de supplementen niet meer en wordt herschreven. De regel over een
eetstoornis blijft, en geldt ook voor de doelkaart.

## Netwerk

De regel "precies één bestand in `lib/` mag het internet op" (DECISIONS 124,
127) blijft. Er komt een kleine `FoodLookup` bij in `ai_client.dart`: een
gewone GET met alleen de velden die we nodig hebben (`fields=`), een algemene
User-Agent zonder naam of e-mail, een time-out, en geen pakket
`openfoodfacts`. `test/security/offline_test.dart` krijgt de host
`world.openfoodfacts.org` erbij. De fotoschatting gebruikt de bestaande
Gemini-client en voegt geen host toe.

Volgens DECISIONS 124 gaan de teksten die nog "de coach is het enige deel dat
internet gebruikt" zeggen eerst om, niet erna: onboarding, *Over FitLog*,
Instellingen, de coachbanner, `docs/index.html`, `docs/privacy.html`,
`docs/handleiding.html`, de README, de beschrijving in `pubspec.yaml` en het
commentaar in het manifest. Het formulier *Data safety* in Play volgt bij de
lancering.

## Database (schema 68)

- **`foods`**: `id` (uuid), `name`, `brand`, `barcode` (uniek, mag leeg),
  `kcal`, `protein`, `carbs`, `fat`, `fiber` (per 100 g, vezels mag leeg),
  `serving_grams` en `serving_name` (mogen leeg), `source` (`own` / `off`),
  `favorite`, `archived`, `created_at`, `updated_at`.
- **`food_entries`**: `id` (uuid), `day` (int `yyyymmdd`, trainingsdag),
  `meal` (`breakfast` / `lunch` / `dinner` / `snack`), `food_id` (mag leeg,
  `ON DELETE SET NULL`), `grams` (mag leeg bij snel toevoegen), `name`,
  `kcal`, `protein`, `carbs`, `fat` (berekend en bewaard, zodat een latere
  aanpassing aan een product je geschiedenis niet verandert), `source`
  (`food` / `quick` / `photo` / `coach`), `created_at`.
- **`app_settings`**: `track_nutrition` (uit), `nutrition_online` (uit),
  `nutrition_photo_ok` (uit), `target_kcal`, `target_protein`,
  `target_carbs`, `target_fat` (mogen leeg).

De versleutelde back-up en *alles wissen* nemen nieuwe tabellen vanzelf mee.
`migration_test` krijgt een test 67 → 68 en de nieuwe `DROP TABLE`-regels in
elke oudere test. `docs/DATA_MODEL.md` wordt bijgewerkt (staat nog op 66).

## Stappen

Elke stap is een eigen commit, met de volledige suite groen.

1. **Basis.** Schema 68, de tabellen, `NutritionDao`, de rekenregels
   (porties, dagtotalen, wat er over is), tests. DECISIONS 320 e.v.
2. **Schermen, offline.** Schakelaar 1 in Instellingen, het dagscherm, het
   toevoegblad zonder internet, product maken en bewerken, doelen, de tegel
   bij Profiel. Getest op de emulator op 360 dp en tekstschaal 1.4.
3. **Online opzoeken.** De teksten eerst. Daarna schakelaar 2 met zijn
   toestemming, `FoodLookup`, de barcodescan, het lokaal bewaren, de
   bronvermelding en de aangepaste deurtest.
4. **Fotoschatting.** De knop, de toestemming, de vraag aan Gemini, het
   controleblad.
5. **Coach en Start.** De drie coachtools en hun kaarten, de grens in de
   prompt, het ochtendrapport, het weekoverzicht, en het blok op Start met
   "Ook op Start?".

## Bewust niet in de eerste versie

Recepten, een maaltijd of dag kopiëren, micronutriënten, een ingebouwde
voedingsdatabank (NEVO, CIQUAL), Health Connect-voeding, een CSV-export, en
een melding om te loggen.

## Open beslissingen voor de eigenaar

1. Eén of twee schakelaars?
2. De netwerkcode in hetzelfde ene bestand, of een tweede bestand toelaten?
3. Een ingebouwde databank voor onverpakt eten, of volstaat Open Food Facts?
4. Mag de coach erbij?
5. Eerst 1.71.0 uitbrengen, of meteen beginnen?

### Antwoorden (5 december 2026)

1. Twee schakelaars.
2. Hetzelfde bestand.
3. Open Food Facts is genoeg.
4. De coach mag er zeker bij. Er komt ook een fotoschatting bij: een foto
   van je eten, en een AI die de kcal schat.
5. 1.71.0 is eerst uitgebracht (5 december 2026).
