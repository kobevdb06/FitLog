# Voeding, deel 3: plan

Opgesteld op 7 december 2026. De eigenaar vroeg wat er nog bij kon en
antwoordde op de lijst met acht voorstellen: "maak alles". Status: gebouwd op 7 december 2026 (DECISIONS 330-337).

Deel 1 (`docs/VOEDING-PLAN.md`, DECISIONS 320-325) en deel 2
(`docs/VOEDING-2-PLAN.md`, 326-329) blijven gelden.

## De acht onderdelen

### 1. Maaltijden en kopiëren

- **Een maaltijd** is een bewaarde combinatie ("Mijn ontbijt": havermout
  60 g, melk 250 g, banaan 1 stuk). Je maakt er een van een maaltijd die je
  vandaag at (*Bewaar als maaltijd* in het menu van die maaltijd op
  Vandaag), of leeg vanuit Log voeding.
- **Loggen** gebeurt in *Log voeding → Zoek* met een chip *Maaltijden*. Eén tik zet alle
  onderdelen in één transactie bij de gekozen maaltijd, elk als eigen regel
  (bron `meal`), met de waarden per 100 g zoals ze bewaard zijn.
- **Aanpassen:** naam, onderdelen schrappen, grammen veranderen. Verwijderen
  raakt wat je al logde niet.
- **Zelfde als gisteren:** een lege maaltijd op Vandaag toont *Zelfde als
  gisteren* als gisteren die maaltijd iets had. **Dag kopiëren** staat in
  het menu van Vandaag: kies een dag in de kalender, bevestig, en alle
  regels komen bij de dag die openstaat. Alles in één transactie, met
  *Zet terug*.

### 2. Doelen die zich bijsturen

- **Wat FitLog uitrekent** (`core/calc/adaptive_energy.dart`, offline): over
  de laatste 21 trainingsdagen, met minstens 14 dagen met iets gelogd en
  minstens drie wegingen over minstens 14 dagen: de trend van je gewicht
  (lineaire regressie over de wegingen), de gemiddelde inname over de
  gelogde dagen, en het verbruik = inname − (kg per dag × 7700).
- **Het voorstel:** één keer per week (ISO-week), als kaart bovenaan
  Vandaag: *"Je kwam de laatste 3 weken 0,3 kg per week aan bij gemiddeld
  2.840 kcal. Je verbruik ligt rond 2.600 kcal. Doel bijstellen naar
  2.860?"*, met *Overnemen* en *Niet nu*. Het nieuwe doel is het verbruik
  met het doelpercentage van de intake (−20 / 0 / +10 %), hoogstens 200 kcal
  verschil met het huidige doel per week, en nooit onder de ondergrens van
  326. Eiwit blijft; vet en koolhydraten volgen zoals in 326.
- **Niet** zonder intake, zonder kcal-doel, als het verschil minder dan 100
  kcal is, of als de cijfers onbetrouwbaar zijn (een gewicht dat meer dan
  1 kg per week verandert). *Niet nu* en *Overnemen* houden het stil tot de
  volgende week.

### 3. Trainingsdagen

- **Instelling** in Instellingen → Voeding: *Meer op trainingsdagen*, uit of
  +100 / +200 / +300 kcal. Een trainingsdag is een dag met een afgewerkte
  workout of een geplande sessie in je schema. Op rustdagen gaat er zoveel af
  dat het weekgemiddelde gelijk blijft (een vaste verdeling van 3 trainings-
  op 4 rustdagen als er geen schema is). Het verschil zit in de
  koolhydraten (4 kcal per g).
- Vandaag zegt het: *Trainingsdag: +200 kcal* of *Rustdag: −150 kcal*.
- **Eiwit na je workout:** op het overzicht van een workout, met voeding aan:
  *Sinds je workout: 12 g eiwit* (regels van die trainingsdag gemaakt na het
  einde van de workout).
- **Ochtendrapport:** na een dag met een workout en minder dan 80 % van je
  eiwitdoel: *"Gisteren 98 g eiwit op een trainingsdag; je doel is 150 g."*
  Zonder medische claims.

### 4. Een grafiek op Voortgang

Een sectie **Voeding** op het tabblad Voortgang, alleen met voeding aan:
kcal per dag van de laatste 4 weken als staafjes met je doel als lijn, eiwit
per dag tegenover je doel, en je gewicht als lijn. Dagen zonder regels zijn
leeg, niet 0. In de bestaande stijl van de grafieken (fl_chart).

### 5. Water

- Op Vandaag een rij **Water**: hoeveel ml, een balk tegenover je doel, en
  knoppen *+ 250 ml* en *−*. Instelbaar doel in Instellingen → Voeding (leeg
  = geen doel; voorstel 2000 ml).
- Per trainingsdag één getal (tabel `water_days`). Water telt niet in kcal.

### 6. Een herinnering om te loggen

Instellingen → Voeding: *Herinnering*, standaard uit, met een uur (standaard
21.00). Op dat uur een melding *"Nog niets ingevuld vandaag"*, alleen als er
die trainingsdag nog geen regel is. Ingepland vanuit de app: bij openen, bij
de dagwissel en na elke regel; een regel haalt de melding van vandaag weg.
Eigen kanaal en eigen ID's in `notification_service.dart`, zoals de
supplementen.

### 7. Health Connect

Instellingen → Voeding: *Naar Health Connect schrijven*, standaard uit,
alleen met Health Connect verbonden. Elke regel gaat als voedingsrecord
(energie, eiwit, koolhydraten, vet, maaltijdtype) naar Health Connect; een
regel die verandert of weggaat, verandert of gaat daar ook. Eén
synchronisatie die de regels van de laatste 30 dagen gelijk trekt (bij
openen en na een wijziging), met het id van Health Connect per regel
bewaard. Alleen schrijven, niet lezen: wat een andere app logt, zou dubbel
tellen. Nieuwe permissie `WRITE_NUTRITION`, met een regel in het
privacybeleid (de test daarop moet blijven slagen).

### 8. Producten delen met een QR-code

Op het scherm van een product *Delen*: een QR-code met het product (naam,
merk, barcode, waarden per 100 g, portie), in hetzelfde soort code als een
gedeelde routine maar met een eigen soort. Scannen gebeurt in het tabblad
Barcode van Log voeding (dat leest dan ook QR) en in de bestaande
routinescanner; een gescand product komt bij je producten (bron `own`) en
opent het formulier om na te kijken. Geen internet.

## Database (schema 70)

- `food_meals`: `id`, `name`, `created_at`, `updated_at`.
- `food_meal_items`: `id`, `meal_id` (→ `food_meals`, `ON DELETE CASCADE`),
  `food_id` (→ `foods`, `ON DELETE SET NULL`), `name`, `grams`, `kcal`,
  `protein`, `carbs`, `fat` (zoals een regel), `kcal_100g`,
  `protein_100g`, `carbs_100g`, `fat_100g`, `sort_order`.
- `water_days`: `day` (int `yyyymmdd`, sleutel), `ml`, `updated_at`.
- `food_entries`: `health_id` (tekst, leeg).
- `app_settings`: `nutrition_adapt_week` (int, leeg), `nutrition_train_extra`
  (int kcal, 0 = uit), `water_target_ml` (int, leeg), `nutrition_reminder`
  (uit), `nutrition_reminder_minute` (1260), `nutrition_health_write` (uit).

## Wie bouwt wat

Eerst legt de developer schema 70 vast (één commit). Daarna, elk in een
eigen worktree vanaf die commit:

- **Codex A:** 1, maaltijden en kopiëren.
- **Codex B:** 4, de grafiek op Voortgang.
- **Codex C:** 7, Health Connect.
- **Codex D:** 8, QR-code.
- **Developer:** 2, 3, 5 en 6, en het samenvoegen.

Elk onderdeel met tests, de volledige suite groen, een beslissing in
DECISIONS (330 e.v., de developer nummert bij het samenvoegen) en de
handleiding bijgewerkt.

## Bewust niet

Micronutriënten, boodschappen, voeding inlezen uit Health Connect, en
recepten met bereiding.

## Na de review (7 december 2026)

Codex (`.kantoor/reviews/voeding-3-plan-review.md`, AANPASSEN, zeven
punten). Wat hieronder staat, gaat voor.

### A. Bijsturende doelen, precies

1. **Venster:** de 21 trainingsdagen (04.00-04.00) tot en met gisteren;
   vandaag telt niet.
2. **Een dag telt** als er minstens 50 % van het huidige kcal-doel gelogd
   is (een dag met één snack is geen meting). Minstens 14 zulke dagen.
3. **Gewicht:** per dag de laatste weging; minstens drie dagen met een
   weging, de eerste en de laatste minstens 14 dagen uit elkaar.
   Regressie van kg op het dagnummer: de helling is kg per dag. Verandert
   ze meer dan 1 kg per week, geen voorstel.
4. **Verbruik** = gemiddelde inname over de dagen die tellen − helling ×
   7700. (Voorbeeld: 2840 kcal en +0,3 kg per week geeft ongeveer 2510.)
5. **Volgorde:** doelpercentage van de intake (−20 / 0 / +10 %) → afronden
   op 10 → hoogstens 200 kcal verschil met het huidige doel → de
   veiligheid van 326 (ondergrens alleen bij afvallen, met de zin dat het
   laag is; afvallen onder een BMI van 18,5 wordt op gewicht blijven) →
   minder dan 100 kcal verschil: geen voorstel. Eiwit blijft, maar nooit
   boven 35 % van de kcal; vet en koolhydraten volgen 326.
6. **Alleen** met `nutrition_intake_safe` (de intake werd met doelen
   afgerond: beide veiligheidsvragen nee, alle waarden geldig) en met
   geldige actuele gegevens (`noTargetReason` geeft niets).
7. **Week:** ISO-week met het ISO-weekjaar, als `jjjjww`. *Overnemen*
   rekent opnieuw en kijkt alles opnieuw na voor het schrijft.

### B. Trainingsdagen, precies

- **Week** maandag tot zondag. `T` = het aantal unieke dagen met een
  afgewerkte workout (voor vandaag en eerder) of een geplande sessie (voor
  vandaag en later); een dag telt één keer.
- Op een trainingsdag `+extra`, op een rustdag `−extra × T / (7 − T)`,
  afgerond op 10. Bij `T = 0` of `T = 7` geen verschuiving.
- Zou een rustdag onder de ondergrens of onder 0 g koolhydraten zakken,
  dan geldt die week geen verschuiving, en Vandaag zegt het niet.

### C. Health Connect, precies

- Het id van de regel is de `clientRecordId`; de versie telt op bij elke
  wijziging. Verwijderen met `deleteByClientRecordId`.
- Een wijziging of verwijdering gaat eerst in `nutrition_health_queue`, in
  dezelfde transactie als de regel zelf; een synchronisatie werkt de
  wachtrij één voor één af, met een nieuwe poging bij de volgende keer.
- **Aanzetten** vraagt `WRITE_NUTRITION`; dan gaan de regels van de laatste
  30 dagen mee, en daarna alles wat verandert. **Uitzetten**, intrekken of
  Health Connect loskoppelen stopt het schrijven; wat er al staat, blijft
  in Health Connect (dat zegt de schakelaar).
- Tijd: het tijdstip waarop de regel gemaakt werd, of 12.00 als die dag
  later ingevuld werd. Een onbekende macro gaat niet mee.
- Manifest, `docs/privacy.html` en `test/security/privacy_policy_test.dart`
  gaan mee.

### D. De herinnering, precies

- Zeven dagen vooruit, één melding per dag. Vandaag alleen als er nog niets
  gelogd is. Een uur voor 04.00 hoort bij de dag ervoor.
- Opnieuw ingepland bij openen en hervatten, bij de dagwissel, bij een
  andere instelling of voeding uit, en bij elke wijziging aan vandaag
  (ook kopiëren, verwijderen en *Zet terug*).
- Staan meldingen uit in Android, dan zegt de instelling dat. Zonder de app
  te openen stopt het na zeven dagen; ook dat staat erbij.

### E. QR, precies

- Eén uitkomst voor beide scanners: een routine (de bestaande `FL`
  v1-codes blijven werken) of een product (een eigen soort, versie 1).
- Begrensd en nagekeken: hoogstens 2 kB, geldige barcode of geen,
  eindige waarden, kcal verplicht.
- Een gescand product opent het formulier met de waarden ingevuld; pas
  *Opslaan* bewaart. Bestaat de barcode al, dan zegt het formulier bij welk
  product.

### F. Schema en eigenaarschap

- Erbij in 70: `nutrition_intake_safe` (uit) en de tabel
  `nutrition_health_queue` (`entry_id` sleutel, `op`, `created_at`).
  `health_id` komt alleen bij een database vanaf 68: een oudere krijgt de
  tabel al met de kolom.
- **Wie raakt wat:** gedeelde bestanden (`nutrition_dao.dart`,
  `nutrition_screen.dart`, `nutrition_settings_screen.dart`, `router.dart`,
  `routes.dart`, `docs/DECISIONS.md`, `docs/handleiding.html`) mogen de
  workers aanraken, maar kort en op een eigen plek; DECISIONS en handleiding
  schrijft alleen de developer bij het samenvoegen, uit hun verslag.
