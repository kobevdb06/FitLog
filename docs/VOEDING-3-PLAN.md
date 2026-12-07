# Voeding, deel 3: plan

Opgesteld op 7 december 2026. De eigenaar vroeg wat er nog bij kon en
antwoordde op de lijst met acht voorstellen: "maak alles". Status: plan.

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
