# Plan: visuele update van heel de app

Status op 22 december 2026: **in aanbouw.** De eigenaar koos de stijl, liet vier
rondes schermen bijwerken en gaf op 22 december het sein om alles te bouwen.

## Begin hier (nieuwe sessie)

1. Lees dit bestand helemaal. Bekijk daarna de afbeeldingen in `docs/ontwerp/schermen/`: die zijn
   het voorbeeld, dit bestand legt uit wat je er niet aan ziet.
2. Heeft de eigenaar in deze chat nog niet gevraagd om te bouwen, vraag het dan eerst.
3. Zoek in *Bouwvolgorde* de eerste stap die niet is afgevinkt. Bouw en controleer één stap per
   keer en laat ze zien voor je aan de volgende begint.
4. Lees *Open punten* voor je aan de stap begint waar ze bij horen.
5. Vink de stap hier af als ze klaar is, met de datum en wat er anders werd dan hier staat.

## Waarom en voor wie

De eigenaar gebruikt FitLog zelf, in de gym. De app werkt goed, maar moet er rustiger en
verzorgder uitzien. In zijn woorden: "Het mag niet druk worden, het moet gewoon beter worden."

**Wel:** kleuren, letters, knoppen, kaarten, schakelaars, menu's en de indeling van de schermen.
**Niet:** nieuwe functies, andere berekeningen of een andere database.
**Mislukt als:** een functie van vandaag niet meer te vinden is, een scherm druk wordt, of iets
niet past op een scherm van 360dp breed met grote letters.

## Waar het ontwerp staat

| Wat | Waar |
|---|---|
| Afbeelding per scherm, donker en licht | `docs/ontwerp/schermen/NN-naam-donker.png` en `-licht.png` |
| Hetzelfde scherm als pagina, met exacte maten in de code | `docs/ontwerp/schermen/NN-naam-donker.html` |
| Alle schermen onder elkaar | `docs/ontwerp/index.html` (openen in een browser) |
| Scripts die de schermen tekenen | `docs/ontwerp/bron/` (uitleg bovenaan `export.py`) |
| Het online canvas van de eigenaar, privé | <https://claude.ai/artifact/U1xNLNyzu9KQcKhFGpXtix#page-ronde4> |

- De bestanden in `docs/ontwerp` zijn gelijk aan **ronde 4** op het canvas, versie
  `1797899525-2681`; alleen de naam in de begroeting is vervangen door `[naam]`. Is het canvas
  later gewijzigd, dan gaat het canvas voor.
- Rondes 1 tot 3 op het canvas zijn oude voorstellen. Niet bouwen.
- Alle cijfers, oefeningen en namen zijn voorbeelden. Een scherm toont in de app echte gegevens.
- De pagina's halen het lettertype van internet. Zonder verbinding zie je een ander lettertype;
  de png's kloppen altijd.
- De map `docs/` staat ook op de openbare website van het project zodra ze gepusht is. Zet hier
  dus niets persoonlijks in.

## Wat de eigenaar besliste

- De mix van stijl A en B uit de eerste rondes, met de rij dagen van stijl C bovenaan Start.
- Een begroeting met zijn naam op Start.
- Voeding en Profiel zijn goed zoals getekend.
- Schakelaars en schuifbalken in de nieuwe stijl, niet in het standaardblauw.
- Na de training: het coachvenster en de getrainde spieren horen erbij, en *Hoe zwaar was het?*
  is een schuifbalk.
- De coach krijgt een zijbalk, eigen instellingen en duidelijke stappen om hem aan te zetten.
- **Start wordt een vast scherm** (22 december 2026). Het indelen met blokken gaat weg: hij
  gebruikte het bijna niet. Zie *Start wordt vast*.
- De regel met weken op rij en laatste workout gaat weg op Start. Profiel toont de weken op rij.
- De balk van een lopende training toont naam, tijd en "2 van 15 sets". Past het niet, dan valt
  het aantal sets weg.
- Na de training blijven eiwit, mijlpaal en supplementen bestaan. Ze staan nu op tekening 06.
- Uit het laatste nazicht, op zijn vraag verwerkt: het tabblad Chat overal, alleen getrainde
  dagen gevuld, geen grafiek meer na de training, en een balk voor een lopende training.

De rest is een keuze van de ontwerper. Hij zag ze op het canvas en had er geen opmerking over.

## De stijl

### Kleuren

| Rol | Donker | Licht | Nu in `AppColors` |
|---|---|---|---|
| Achtergrond | `#10141C` | `#F4F5F8` | `darkBackground` / `lightBackground` |
| Kaart | `#1A202B` | `#FFFFFF` | `…Surface` |
| Verhoogd vlak, stille knop, invoer | `#28303E` | `#EBEEF3` | `…SurfaceHigh` |
| Tekst | `#F1F3F7` | `#1B2130` | `…OnSurface` |
| Zachte tekst | `#A0A9B8` | `#5E6675` | `…OnSurfaceMuted` |
| Dunne lijn | `#262D3A` | `#E1E4EA` | `…Outline` |
| Rand van een veld of vakje | `#6E7889` | `#7D8696` | `…Edge` |
| Accent: lijnen, balkjes, tekst | `#8DB0FF` | `#2563EB` | `accent` / `lightAccent` |
| Vol blauw: getrainde dag, wit erop | `#2F6BEB` | `#2563EB` | `accentFill` |
| Zacht blauw vlak | `#26385F` | `#DCE7FF` | `primaryContainer` |
| Tekst op zacht blauw | `#BFD2FF` | `#1F55CC` | `onPrimaryContainer` |
| Klaar of beter | `#5BC98C` | `#1B7F49` | `success` / `lightSuccess` |
| Vinkje op groen | `#10141C` | `#FFFFFF` | nieuw |
| Leeg deel van een balkje | `#28303E` | `#D9DDE5` | nieuw |
| Verwijderen | `#FF8A8A` | `#C4282E` | `danger` / `lightDanger` |

- **Blauw is schaars:** voortgang, getrainde dagen en kleine accenten. Nooit voor een grote knop.
- **Groen** is alleen voor klaar, hersteld of beter dan vroeger.
- De kleuren van spieren, routines en supersets blijven wat ze zijn: routines bewaren een
  plaats in die lijst.
- `AppColors` heeft nu `accent` als vaste kleur voor donker. Zoek waar die rechtstreeks gebruikt
  wordt; wit op het nieuwe `#8DB0FF` is niet leesbaar.

### Letters

Lettertype **Geist** (licentie OFL). Gewichten 400, 500 en 600. Cijfers altijd even breed
(`tabularFigures`, zoals nu).

| Gebruik | Grootte | Gewicht | Letterafstand |
|---|---|---|---|
| Titel van Start | 38 | 500 | -1,2 |
| Titel van een tabblad | 30 | 500 | -0,8 |
| Titel met terugpijl | 24 | 500 | -0,8 |
| Kop in een scherm | 18 | 600 | -0,2 |
| Belangrijk cijfer in een rij | 18 | 500 | 0 |
| Gewone tekst | 15 tot 16 | 400 | 0 |
| Zachte regel eronder | 14 | 400 | 0 |

Titels zijn dus niet meer vet (nu 700). De heel grote cijfers, zoals 105 kg en 760 kcal, staan
met hun maat in de html van dat scherm.

### Vormen

- **Kaart:** geen rand, hoeken 18. Licht krijgt een heel zachte schaduw
  (`0 1 2` en `0 6 20`, zwartblauw op 5%), donker geen.
- **Niet alles zit in een kaart.** Losse rijen staan op de achtergrond met een dunne lijn
  ertussen. Kaarten staan 12 van de schermrand, losse tekst 24.
- **Hoofdknop:** een pil in de tekstkleur met tekst in de achtergrondkleur, 52 hoog, hoeken 26.
  Hoogstens één per scherm.
- **Stille knop:** een pil in het verhoogde vlak, 48 hoog, hoeken 24.
- **Rij:** minstens 58 hoog; naam boven, zachte regel eronder, waarde of pijltje rechts.
- **Schakelaar aan:** de pil in de tekstkleur, het bolletje in de achtergrondkleur. Uit: grijs.
- **Schuifbalk:** lijn en knop in de tekstkleur. Vaste standen krijgen puntjes.
- **Keuze uit een lijst:** een stille pil met een pijltje. Het menu hangt eronder, met een
  vinkje bij wat nu gekozen is.
- **Menu:** verhoogd vlak, hoeken rond, icoon links. Verwijderen staat onderaan, in rood.
- **Balkje voor voortgang:** 5 hoog, volledig rond.
- Alles waar je op tikt is minstens 48 hoog. Het vakje van een set blijft zo ruim als nu
  (`AppSpacing.setCheckbox`).

### Tabbladen onderaan

- Zelfde achtergrond als het scherm, met een dunne lijn erboven. Geen gekleurd vlak achter het
  icoon. Actief is de tekstkleur (donker) of het accent (licht).
- Vijf tabbladen: Start, Trainen, Voortgang, Chat, Profiel. Chat blijft alleen zichtbaar als de
  coach een sleutel heeft, zoals nu. Zonder Chat zijn het er vier.
- De namen blijven op één regel en groeien maar een beetje mee met grote letters. Dat doet
  `_OneLineLabels` in `lib/routing/app_shell.dart` al.

## De schermen

De code staat onder `lib/features/` tenzij er iets anders staat.

| Nr. | Scherm | Code | Let op |
|---|---|---|---|
| 01 | Start | `dashboard/presentation/dashboard_screen.dart` | Zie *Start wordt vast* |
| 02 | Start op een rustdag | idem, `_RestCard` | Herstel per spier, *Toch trainen* als stille knop |
| 03 | Workout | `workout/presentation/active_workout_screen.dart` | Huidige oefening open, de rest ingeklapt met een greep om te slepen |
| 04 | Oefening verslepen | idem | Alles ingeklapt, stippelrand op de plek waar ze landt |
| 05 | Balk van een lopende training | `lib/routing/app_shell.dart`, `_ActiveWorkoutBar` | Boven de tabbladen; tik om terug te gaan |
| 06 | Na de training | `workout/presentation/workout_summary_screen.dart` | Extra's alleen als ze iets te zeggen hebben, zie hieronder |
| 07 | Voortgang | `progress/presentation/progress_screen.dart` | Gaat over heel je training, niet over één oefening |
| 08 | Eén oefening | `exercises/presentation/exercise_detail_screen.dart` | Groot cijfer, dan de grafiek |
| 09 | Trainen, Workouts | `routines/presentation/routines_screen.dart` | |
| 10 | Voeding | `nutrition/presentation/intake_screen.dart` | |
| 11 | Profiel | `settings/presentation/profile_screen.dart` | |
| 12 | Coach, gesprek | `chat/presentation/coach_screen.dart` | |
| 13 | Coach, zijbalk | `chat/presentation/coach_drawer.dart` | |
| 14 | Coach, instellingen | `chat/presentation/coach_settings_screen.dart` | |
| 15–18 | Coach aanzetten | `chat/presentation/coach_key_screen.dart` | Drie stappen en een slot |
| 19 | Trainen, Schema's | `plans/presentation/plans_view.dart` | |
| 20 | Instellingen, Training | `settings/presentation/training_settings_screen.dart` | Voorbeeld voor alle instellingen |
| 21 | Deload | `deload/presentation/deload_settings_screen.dart` | Voorbeeld voor schuifbalken |
| 22–23 | Menu van een oefening | in 03 | Kort menu; de rest onder *Meer opties* |
| 24 | Menu van Trainen | in 09 | |
| 25 | Keuzelijst | in 20 | |

**De rij dagen (01 en 02):** een volle blauwe cirkel is getraind, een open cirkel is gepland, geen
cirkel is niets. Vandaag is vet met een streepje eronder, los van getraind of niet.

**Hoe zwaar was het (06):** vijf vaste standen, dezelfde als nu in `PerceivedEffort`: Heel licht,
Licht, Normaal, Zwaar, Alles gegeven. Wat er bewaard wordt, verandert niet.

**De extra's na de training (06):** de tekening toont ze allemaal tegelijk; op een gewone dag is het
scherm korter. *(de plaats is een keuze van de ontwerper)*
- *Mijlpaal* onder de coach, alleen als je er net een haalde. Nu is dat een kaart van de coach
  (`MomentAnswerCard`); haar acties blijven bereikbaar, bijvoorbeeld door op de kaart te tikken.
- *Eten en supplementen* onder *Hoe zwaar was het?*: het eiwit alleen als voeding aanstaat
  (`ProteinSinceWorkout`), de supplementen alleen als je er na je training neemt
  (`AfterWorkoutSupplements`). Is er geen van beide, dan is er ook geen kop.
- *Hoe zwaar was het?* blijft weg als je RPE per set bijhoudt, zoals nu.

**Niet getekend:** alle andere schermen, zoals Geschiedenis, Herstel, de catalogus, de pincode,
de kennismaking en lege of mislukte toestanden. Die krijgen kleuren, letters en knoppen vanzelf
uit het thema. Pas er verder dezelfde regels toe en laat ze zien. Staat een functie niet op een
tekening, dan **blijft** ze bestaan: een tekening is geen lijst van wat er weg mag.

## Start wordt vast

De eigenaar koos op 22 december 2026 voor één vast scherm, zoals tekening 01 en 02. Dit vervangt
het raster uit DECISIONS 118, 122, 219 en 290 en de vraag *Ook op Start?* uit 318 en 325.

**Van boven naar onder:** begroeting, dagen, wat er vandaag is (training of rustdag), Voeding,
Supplementen, Stappen. Voeding staat er alleen als voeding aanstaat, Supplementen alleen als je er
hebt, Stappen alleen met een horloge. De rij Supplementen toont wat je vandaag nog neemt en hoeveel
er al af zijn; tik erop om de lijst te openen en daar af te vinken.

**Weg:** het vasthouden en slepen, de regel *Startscherm* in Instellingen, de vraag *Ook op Start?*
en `home_grid.dart`. Ruim ook de tests op die alleen daarover gaan. De kolom `homeLayout` in de
database blijft staan: weghalen vraagt een migratie en levert niets op. Zijn back-ups moeten
blijven werken.

**Waar de andere blokken heen gaan** *(voorstel)*:

| Blok | Waar je het vindt |
|---|---|
| Favorieten | Trainen, met de ster |
| Deze week | De dagen bovenaan, en Weekoverzicht in Voortgang |
| Laatste records | Profiel, Persoonlijke records |
| Volume | Voortgang |
| Coach | Het tabblad Chat |
| Herstel | Op een rustdag op Start, en altijd in Voortgang |
| Supplementen | De rij op Start |

**Blijft op Start, ook al staat het niet op de tekening:** de herinnering aan een back-up, de
melding en het voorstel van een deload, en wat het blok Vandaag vandaag kan: geen routine, geen
schema, een training die beter wacht, en een andere routine kiezen. Alleen in de nieuwe stijl.

## Bouwvolgorde

Elke stap is op zichzelf af. *(voorstel: de volgorde is van de ontwerper)*

- [x] **1. Het thema.** *(22 december 2026)* Geist als lokaal bestand in de app (de app werkt offline, dus geen
  `google_fonts` dat downloadt), met de licentie erbij in `LicenseRegistry`. Kleuren, letters,
  vormen, knoppen, schakelaars, schuifbalken en menu's in `lib/core/theme/`, daarna de gedeelde
  bouwstenen in `lib/core/widgets/` (`common.dart`, `charts.dart`).
  *Klaar als:* heel de app de nieuwe kleuren en letters heeft en geen scherm stuk is.
- [x] **2. De schil.** *(22 december 2026)* Tabbladen onderaan en de balk van een lopende training (05).
- [x] **3. Start** *(22 december 2026)* (01, 02) als vast scherm, zie *Start wordt vast*.
- [x] **4. De workout** (03, 04, 22, 23) en **na de training** (06). *(22 december 2026)* Afwijkingen: het
  pijltje naar beneden bleef in de kop, slepen toont geen gestippelde plek, en −15/+15 staat alleen op het grote
  scherm van de rusttimer.
- [x] **5. Voortgang** (07, 08) en **Trainen** (09, 19, 24). *(22 december 2026)* Afwijkingen: de keuze
  van maat en periode en de vier tabbladen op de pagina van een oefening zijn gebleven, *Staat stil* staat
  onder de hoofdoefeningen, en elke routine houdt haar startknop.
- [x] **6. Voeding, Profiel en instellingen** (10, 11, 20, 21, 25). *(22 december 2026)* Afwijkingen:
  *Voeding toevoegen* is een knop onder de maaltijden in plaats van zwevend; de mijlpalen blijven,
  onderaan Profiel; de getallen van de deload kies je uit een lijst in plaats van met − en +.
- [x] **7. De coach** (12 tot 18). *(22 december 2026)* Afwijkingen: *Gezondheidsgegevens delen met de
  coach* houdt haar volle naam; de daglimiet kies je uit 100, 250, 500 en 1000, of je typt een ander aantal.
- [x] **8. De rest nalopen:** elk scherm dat niet getekend is, in donker en licht. *(22 december 2026)*
  Afwijkingen: *PR-poging* op de pagina van een oefening is de enige zwevende knop die bleef; tekstvelden
  houden hun rand, anders zie je in het licht niet waar ze zijn.

## Open punten

Geen. De vijf punten van 22 december 2026 zijn beslist en hierboven verwerkt. Komt er tijdens het
bouwen een nieuw punt bij, zet het dan hier met een voorstel en vraag het aan de eigenaar.

## Regels bij het bouwen

- **Past op 360dp breed met tekst op 1,4** (`kTextScaleLimit`). Ook in een widgettest.
- **Leesbaar:** tekst minstens 4,5:1, randen en iconen 3:1. `test/widget/contrast_test.dart`
  bewaakt dat en moet mee met de nieuwe kleuren; de grens zelf gaat niet omlaag (DECISIONS 305).
- Met minder beweging in Android aan, beweegt er niets extra (DECISIONS 293).
- Tekst in de app in het Nederlands, code en commentaar in het Engels.
- Testen op de **emulator**, nooit op de telefoon van de eigenaar.
- Een keuze die iets verandert voor de gebruiker komt in `docs/DECISIONS.md`, en in
  `docs/handleiding.html` als de uitleg daar niet meer klopt.
- Na elke stap: `flutter analyze` en alle tests, en in donker en licht op de emulator kijken.
- Committen, pushen, een nieuwe versie of installeren op de telefoon alleen als de eigenaar
  erom vraagt.
