# Plan: visuele update van heel de app

Status op 22 december 2026: **gebouwd.** De acht stappen uit *Bouwvolgorde* zitten in de app,
elk in een eigen commit, en staan als 1.77.0 op de telefoon van de eigenaar. Een release op GitHub
gebeurt pas als hij erom vraagt.

**Ronde 5 is ook gebouwd** (22 december 2026), met het kleurenwiel, als versie 1.78.0.
Zie *Ronde 5*.

**Ronde 6 is goedgekeurd en gebouwd** (22 december 2026): toevoegen, afronden, verslepen en de
meldingen. Nog niet vastgelegd in een versie. Zie *Ronde 6*.

## Begin hier (nieuwe sessie)

1. Dit plan is gebouwd tot en met ronde 15, de meldingen (na versie 1.85.0). Bij elke stap in *Bouwvolgorde* en onderaan *Ronde 5* en
   *Ronde 6* staat wat er anders werd dan getekend; de beslissingen staan in `docs/DECISIONS.md`, tot en met 389.
2. Wil de eigenaar iets veranderen, pas het dan aan in de app en noteer het bij die stap.
3. Terug naar het uiterlijk van voor de update: commit `082eccb`.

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

## Ronde 5

*(22 december 2026, goedgekeurd: "de rest is in orde", met het kleurenwiel als toevoeging)* Na het eerste gebruik op zijn telefoon vond de
eigenaar het bewerken van een workout, een workout bekijken, de zoekbalk van de coach en de camera nog
de oude stijl. Onder *Voortgang*, *Meer* waren alleen de kleuren veranderd. Hij wil alles eerst op
tekening zien.

De tekeningen staan in `docs/ontwerp/ronde5/` (26 tot 51 en 27b, donker en licht, `index.html` toont alles) en
op het canvas, pagina `ronde5`, versie `1797940781-fe7a`. Opnieuw tekenen: `docs/ontwerp/bron/export5.py`.

| Nr | Scherm | Wat verandert |
|---|---|---|
| 26, 27 | Workout bewerken | Naam groot bovenaan, kleur, map en notitie in één kaart. De kleuren klappen open. Eén oefening open, de rest dicht. *Opslaan* is de donkere hoofdknop |
| 27b | Eigen kleur | Laatste bolletje bij de kleuren is een kleurenwiel. Het opent een venster met het wiel, een balk voor de helderheid en een voorbeeld |
| 28, 29 | Oefening verplaatsen | De kaart blijft recht, zonder blauwe rand, met een zachte schaduw. De plek waar ze landt is een rustig vlak. Overal waar je sleept, dus ook in een training van vroeger. Dit vervangt tekening 04 |
| 30 | Workout bekijken | Grote naam, één regel samenvatting, schema, oefeningen als rijen die openklappen, *Start workout* vast onderaan |
| 31, 32 | Gesprekken zoeken | Rond zoekveld zonder rand met een kruisje om te wissen, en de datum rechts. Elk zoekveld in de app wordt zo |
| 33, 34 | Camera | Beeld over heel het scherm, ronde knoppen erop, één grote ontspanner. In donker en licht gelijk |
| 35, 36 | Geschiedenis | Kalender met ronde dagen, trainingen per week, zoeken bovenaan |
| 37 | Een training van vroeger | Cijfers bovenaan, sets als rijen, een record in het groen |
| 38, 39 | Week- en maandoverzicht | Begint met één zin. Daarna cijfers, coach, spiergroepen en de rest |
| 40, 41 | Herstel | Begint met het oordeel. Balk per spiergroep, en het gevoel kies je in een venster onderaan |
| 42 tot 46 | Gezondheid, slaap, stappen, hartslag, rapporten | Dezelfde opbouw: week kiezen, één zin, cijfers, lijst |
| 47, 48 | Gewicht en maten | Groot gewicht met grafiek, maten links en rechts van het lichaam zonder lijntjes |
| 49 tot 51 | Foto's | Per maand, kiezen met een rondje, vergelijken met de cijfers eronder. De figuren zijn plaatshouders voor echte foto's |

Bij het bouwen:

- Geen functie verdwijnt. Wat er nu staat en niet getekend is, blijft in dezelfde stijl: rust, superset,
  type set, tijd en afstand bij het bewerken, de menu's, de uitleg achter *i*, de coachkaart bij een
  training, de deload-regel, zuurstof bij slaap, en het venster om een meting toe te voegen.
- Een dag aantikken in de kalender toont alleen die dag, met *Alles* om terug te gaan, zoals nu.
- De app bewaart een kleur nu als plaats in een vaste lijst (`AppColors.routinePalette`,
  `routines.colorIndex`). Een eigen kleur vraagt dus een manier om ook een vrije kleur te bewaren. Die moet
  mee in de geschiedenis, de back-up en het delen via QR, en de coach moet ermee overweg kunnen. Bestaande
  kleuren blijven zoals ze zijn. Leg de keuze vast in `docs/DECISIONS.md`.
- Een eigen kleur kan bijna wit of bijna zwart zijn: het bolletje krijgt dan een dunne rand, zodat het in
  donker en licht zichtbaar blijft. Tekst staat nooit in de gekozen kleur.
- Een foto van een oefening komt op de plek van het haltertje.
- Met grote letters mogen namen en datums over twee regels lopen; getallen blijven op één regel.

Zo gebouwd, en dit is anders dan getekend:

- Bij het bewerken staat geen foto van een oefening; het haltertje bleef.
- Op de pagina van een workout beginnen alle oefeningen dicht.
- Onder de grafieken staan datums, en *sinds* noemt de dag, niet alleen de maand.
- Een maand met foto's van meer dagen houdt een kop per dag.
- Een foto bij het vergelijken krijgt een kader zo groot als de foto zelf; ze wordt nooit afgesneden. De
  pose staat onder de datum.
- De helderheid van een eigen kleur gaat van 30% tot 100%.

## Ronde 6

*(22 december 2026, goedgekeurd en gebouwd)* Na het eerste gebruik van 1.78.0 wil de eigenaar drie
dingen anders: *Oefening toevoegen* en *Workout weggooien* tijdens een training, wat er gebeurt als je een
oefening verplaatst terwijl er een openstaat, en de meldingen in de app.

De tekeningen staan in `docs/ontwerp/ronde6/` (52 tot 65, donker en licht, `index.html` toont alles) en op het
canvas, pagina `ronde6`, versie `1797950110-f1ca`. Tekening 56 beweegt: open de html. Opnieuw tekenen:
`docs/ontwerp/bron/export6.py`.

| Nr | Scherm | Wat verandert |
|---|---|---|
| 52 | Oefening toevoegen | Geen stippellijn meer. De laatste rij van de lijst, met een rond plusje op de lijn van de grepen en de tekst op de lijn van de namen |
| 53 | Andere keuze | Een ronde plus naast *Afronden*. Altijd in beeld, maar de regel onder de naam breekt dan af. Niet het voorstel |
| 54 | Afronden | Een venster onderaan met drie knoppen in volle zin, in plaats van het kleine dialoogvenster |
| 55 | Afronden zonder iets te doen | Hier komt weggooien terecht: *Stoppen zonder bewaren*. *Workout weggooien* onderaan de lijst verdwijnt |
| 56 tot 59 | Een oefening verplaatsen | De open oefening klapt dicht en alles schuift samen naar boven, in 220 ms. De lijst begint dus altijd bovenaan. Bij het loslaten gaat alles in dezelfde tijd weer open |
| 60 tot 64 | Meldingen | Één ronde balk, in de vorm van de rustbalk, met een teken dat zegt wat voor melding het is. Altijd op één regel met de knop ernaast |
| 65 | Fout bij een veld | Een fout in wat je invult staat bij het veld, niet in een melding |

Bij het bouwen:

- **Toevoegen.** Dezelfde rij komt in het bewerken van een workout en van een training van vroeger, zodat het
  overal hetzelfde is.
- **Afronden.** Heb je iets afgevinkt, dan zie je 54; staat alles afgevinkt, dan alleen *Afronden* en *Verder
  trainen*. Is er niets afgevinkt, dan 55. Een training waarin je al iets deed, gooi je weg door ze af te ronden en
  daarna in de geschiedenis te verwijderen.
- **Verplaatsen** (`ReorderableCards`). Nu komt er lege ruimte boven de lijst, zodat de kaart onder je vinger
  blijft. Die ruimte verdwijnt. De kaart schuift mee naar haar plaats en volgt vanaf daar je vinger, die dan lager
  staat. Zonder te bewegen verandert de volgorde nooit. Laat de lijst niet vanzelf naar het einde lopen, en kijk na of de onderste plaats bereikbaar is als je een lage kaart pakt: is er onder je vinger te weinig
  scherm, dan beweegt de kaart sneller dan je vinger. Een lijst langer dan het scherm begint bovenaan als de kaart
  dan in beeld blijft; anders zo hoog als kan.
- **Beweging.** 220 ms, snel weg en zacht tot stilstand. Met *minder beweging* aan gebeurt het meteen.
- **Meldingen.** Één gedeelde bouwsteen voor de 91 oproepen van `showSnack` en de vier plekken die nu zelf een
  `SnackBar` maken. Vijf soorten: weggehaald, gelukt, goed om te weten, mislukt, record. *Ongedaan maken* wordt overal
  *Zet terug*. De melding staat boven de rustbalk, de knop onderaan of het menu, nooit eroverheen. Je veegt ze weg.
  Een schermlezer leest ze voor, en met een schermlezer aan blijft een melding met een knop staan.
- **Mislukt** krijgt alleen *Opnieuw* waar dat kan. Het rode vlak over de hele breedte verdwijnt.
- **Andere vragen** (verwijderen, weggooien, stoppen) krijgen hetzelfde venster als 54.
- Met grote letters mag de tekst van een melding over twee regels lopen; de knop blijft ernaast.

Anders dan getekend of beschreven (DECISIONS 358 tot 361):

- Een mislukte melding zonder *Opnieuw* gaat na zes seconden weg; met *Opnieuw* blijft ze staan.
- De kaarten in de chat houden *Ongedaan maken*.
- Vensters waarin je typt, een code scant of je herstelzin leest, blijven dialoogvensters.
- Een fout over meer velden samen blijft een melding.
- Is de uitleg in een venster onderaan lang, dan schuift de tekst en blijven de knoppen in beeld.

## Ronde 7

*(22 december 2026, goedgekeurd, gebouwd, getest op 23 december)* De eigenaar deed een PR-poging en haalde ze niet. Hij vinkte
de set af, want hij had ze gedaan, en FitLog noteerde een record. *Poging niet gelukt* in het menu haalde dat niet weg. Daarna
wilde hij nog een set voor reps doen, en die moest in de poging.

De tekeningen staan in `docs/ontwerp/ronde7/` (66 tot 72, donker en licht) en op het canvas, pagina `ronde7`. Opnieuw tekenen:
`docs/ontwerp/bron/export7.py`.

Wat er nu misgaat:

- Afvinken van de poging betekent altijd *gelukt*, en het record wordt meteen bewaard.
- *Poging niet gelukt* verandert alleen het etiket van de oefening. De set blijft afgevinkt: ze blijft een record, en telt mee
  voor het volume en het geschatte maximum.
- Elke gewone set die je daarna in die oefening afvinkt, telt ook als poging en zet het etiket weer op *gelukt*.
- Een oefening kan maar één keer in een training, dus een aparte plek voor sets voor reps is er niet.
- De geschiedenis toont nergens dat iets een poging was of hoe ze afliep.

| Nr | Scherm | Wat verandert |
|---|---|---|
| 66 | Opwarmen | Zoals nu, met de poging eronder zodat je ziet waar je naartoe werkt |
| 67 | De poging | Geen vakje om af te vinken, maar twee knoppen: *Niet gehaald* en *Gehaald*. De opwarmsets klappen dicht |
| 68 | Niet gehaald | Bewaard als poging. Geen record, geen volume. Eronder: *Nog een poging* of *Sets voor reps* |
| 69 | Gehaald | Het record, met dezelfde twee keuzes. Het voorstel gaat één schijf per kant hoger |
| 70 | Sets voor reps | Gewone sets in dezelfde kaart, los van de poging |
| 71 | Wijzigen | Verkeerd getikt? Gehaald, niet gehaald, of nog niet gedaan. Het record volgt vanzelf |
| 72 | Geschiedenis | De poging staat er met een beker en haar uitkomst, en is daar ook te verbeteren |

Voor het bouwen:

- Het antwoord hoort bij de set, niet bij de oefening. Zo kan een oefening meer pogingen hebben, elk met een eigen gewicht en
  uitkomst, naast gewone sets. Daar is een nieuwe databaseversie voor nodig, met een test dat oude trainingen kloppen.
- Een niet gehaalde poging telt nergens mee als werk dat lukte: geen record, volume, geschat maximum of *Vorige*. De
  rusttimer start wel, en het herstel telt ze wel als zwaar.
- Zette de oude app een oefening op *niet gelukt*, dan wordt die set bij het bijwerken ook niet gehaald, en worden de records
  opnieuw berekend. Staat er al *gelukt* doordat er later een set bij kwam, dan is dat niet te zien; die verbeter je bij 72.
- *Omzetten naar PR-poging* houdt de sets die je al afvinkte (vervangt DECISIONS 281).
- Na sets voor reps staat *Nog een poging* in het menu van de oefening. *Poging niet gelukt* en *Poging afbreken* verdwijnen daar.
- *Extra pogingen bij succes* verdwijnt uit het instelscherm en de instellingen: je kiest het na elke poging.
- Doe je de poging niet, dan blijft ze gewoon open, zoals elke andere set.
- De coach krijgt de uitkomst van elke poging te zien.

Stand: de code en de tests zijn geschreven (DECISIONS 365, databaseversie 71). De tests zijn op vraag van de eigenaar **nog
niet gedraaid**, er is niets op de emulator bekeken en er is geen nieuwe versie gemaakt. Dat komt na zijn volgende aanpassing.

Anders dan getekend:

- 66: een tik op de rij van de poging opent de knoppen al, voor wie de rest van de opwarming overslaat.
- 71: is een ander gewicht nog altijd je record, dan staat er *Telt mee, je record blijft 105 kg*.
- 72: het blad heeft daar ook *Gewicht verbeteren*, en *Nog niet gedaan* heet er *Niet gedaan*.
- De export naar CSV heeft een kolom `poging`.

Daarna: elke grote paginatitel is 30, zoals *Trainen*, en de getrainde dagen op Start zijn lichtblauw
(DECISIONS 366). De tekeningen van Start en Chat tonen nog de oude maten en kleur. Ook de schuivende keuzebalk zonder
flikkeren (DECISIONS 367) en de acht verbeteringen van 23 december 2026 (DECISIONS 368) zijn gebouwd en getest.
In de nacht erna volgden herstelde fouten en een doel per oefening (DECISIONS 369 tot 371).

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

## Ronde 8

*(23 december 2026, goedgekeurd en gebouwd; DECISIONS 372)* Bij kabels en machines staat op het ene toestel 90 kg en op
het andere 45 kg, terwijl het even zwaar trekt. Dat komt door de katrol: bij 2:1 voel je de helft van wat er op het toestel staat.
Nu ziet FitLog dat als een ander gewicht, dus kloppen *Vorige*, records en volume niet als je van toestel wisselt.

De tekeningen staan in `docs/ontwerp/ronde8/` (73 tot 78, donker en licht) en op het canvas, pagina `ronde8`. Opnieuw tekenen:
`docs/ontwerp/bron/export8.py`.

| Nr | Scherm | Wat verandert |
|---|---|---|
| 73 | Een toestel met katrol | Je typt wat op het toestel staat. Een regel onder de naam zegt hoeveel dat telt |
| 74 | Kiezen | Een tik op die regel: gewoon 1:1, katrol 2:1 of een andere verhouding, met uitleg hoe je het ziet |
| 75 | Een ander toestel | Dezelfde oefening op 1:1: *Vorige* en het gewicht rekenen mee om |
| 76 | Eerdere trainingen | Eén keer per oefening: ook de vorige trainingen omrekenen, of pas vanaf vandaag |
| 77 | Instellingen, Training, Katrollen | De keuze voor een nieuwe oefening, waar de regel verschijnt, en je keuze per oefening |
| 78 | Geschiedenis | Wat op het toestel stond, met ernaast hoeveel het telt |

Zo is het gebouwd:

- De app blijft in `weight_kg` het gewicht bewaren dat je echt trekt. De verhouding komt bij de oefening in die training, en dient
  om te tonen en om in te typen. Zo hoeven records, volume, 1RM en grafieken niets nieuws te leren.
- De app onthoudt per oefening de laatste keuze en gebruikt die de volgende keer.
- Wissel je tijdens een training, dan blijft het getal van een afgevinkte set staan zoals je het typte en telt het anders mee.
  Open sets rekenen om, zodat ze even zwaar blijven.
- De stappen van plus en min, de opwarmsets en de deload gaan uit van wat op het toestel staat.
- Records en het doel per oefening tonen het gewicht dat telt.
- Wrijving in een kabel telt niet mee; 2:1 is dus een goede benadering, geen meting.
- Er kwam bij: de regel staat ook in *Training bewerken*, zodat je één oude training kan verbeteren. De vraag van 76 komt ook als je
  de katrol in de instellingen wijzigt.
- In de geschiedenis staat bij een record *Record* in plaats van hoeveel het telt: twee dingen naast elkaar passen niet op een smal scherm.

## Ronde 9

*(23 december 2026, goedgekeurd en gebouwd; DECISIONS 373)* In een zaal staat dezelfde oefening op meerdere toestellen,
elk met een eigen katrol en een eigen stand. Nu onthoudt FitLog per oefening alleen de laatste katrol, en hoort een notitie bij een
routine of een training. Je bewaart nu je toestellen bij de oefening.

De tekeningen staan in `docs/ontwerp/ronde9/` (79 tot 85, donker en licht) en op het canvas, pagina `ronde9`. Opnieuw tekenen:
`docs/ontwerp/bron/export9.py`.

| Nr | Scherm | Wat verandert |
|---|---|---|
| 79 | Tijdens de training | Onder de naam staat je toestel, met de katrol en hoe je het instelt |
| 80 | Kiezen | Een tik op die regel toont je toestellen; het potlood wijzigt er een |
| 81 | Nieuw toestel | Een naam, hoe je het instelt en de katrol. Alleen de naam moet |
| 82 | Gewisseld | *Vorige* en het gewicht komen van de vorige keer op dat toestel |
| 83 | Een machine | Hetzelfde voor het zadel en de rol, zonder dat er iets over een katrol staat |
| 84 | Bij de oefening | Al je toestellen onder *Info*, om te wijzigen of toe te voegen |
| 85 | Geschiedenis | Op welk toestel je stond |

Zo is het gebouwd:

- **Wie niets bewaart, merkt niets.** Zonder toestellen blijft de regel van ronde 8 zoals ze is, met *Nieuw toestel* erbij in de
  keuze. Bij een machine zonder toestel staat er geen regel; toevoegen kan dan onder het menu van de oefening of bij *Info*.
- *Vorige* en het voorstel komen van de laatste keer op hetzelfde toestel, want een ander toestel voelt anders, ook bij dezelfde
  katrol. Was je er nog nooit, dan rekent FitLog om vanaf je laatste training, zoals nu.
- Records, volume, grafieken en je doel blijven van de oefening, niet van het toestel.
- De app onthoudt je laatste toestel. De instelling is vrije tekst van één regel.
- Een toestel hoort bij één oefening. Verwijderen haalt het uit de keuze; oude trainingen houden de naam en de katrol.

Bijgekomen tijdens het bouwen: *Toestel verwijderen* staat onderaan bij het wijzigen, twee toestellen van één oefening kunnen niet
dezelfde naam hebben, en wijzig je de katrol van een toestel waarop je al trainde, dan vraagt FitLog of die trainingen meegaan.

## Ronde 10

*(23 december 2026, goedgekeurd en gebouwd; DECISIONS 374)* Het jaaroverzicht komt erbij, met je trainingsdagen als kaart van
het jaar. Week, maand en jaar krijgen samen één pagina, *Overzicht*, zodat er onder *Meer* één regel staat in plaats van drie.

De tekeningen staan in `docs/ontwerp/ronde10/` (86 tot 92, donker en licht) en op het canvas, pagina `ronde10`. Opnieuw tekenen:
`docs/ontwerp/bron/export10.py`.

| Nr | Scherm | Wat verandert |
|---|---|---|
| 86 | Voortgang, Meer | *Weekoverzicht* en *Maandoverzicht* worden één regel, *Overzicht* |
| 87 | Week | Het weekoverzicht van nu, met de keuze Week, Maand, Jaar erboven |
| 88 | Maand | Het maandoverzicht van nu, met dezelfde keuze |
| 89 | Jaar | Je trainingsdagen, uren, volume, records, hoofdoefeningen, hoogtepunten, spiergroepen en lichaam |
| 90 | Het jaar is om | Hetzelfde naast het jaar ervoor, met wat de coach ervan vindt |
| 91 | Je eerste jaar | Alleen de maanden sinds je begon, zonder vergelijking |
| 92 | Start, begin januari | Een regel naar je jaar |

Zo is het bedoeld:

- **De keuze is de schuifbalk van Voortgang**, geen uitklaplijst: alle drie de keuzes zijn meteen te zien en wisselen is één tik.
- *Overzicht* opent op de week. Een melding van de coach en de regel op Start openen meteen de juiste week, maand of het juiste jaar.
- **Een jaar dat nog loopt wordt niet naast een heel jaar gelegd**, zoals bij de maand. Er staat alleen hoeveel het er vorig jaar waren.
- Een rij is een maand, een bolletje een dag, en rechts staat het aantal trainingen. Dagen die nog moeten komen, blijven leeg.
- *Sterker geworden* toont je hoofdoefeningen van de eerste tot de laatste training van het jaar.
- De coach schrijft een keer per jaar, op 1 januari, en alleen als hij aanstaat.
- De regel op Start staat er van 1 tot en met 14 januari en verdwijnt zodra je het overzicht opende.
- Alles komt uit wat de app al bewaart. Alleen welk jaar je al bekeek, is nieuw.

Anders dan getekend:

- Onder de tekst van de coach staan *Verder vragen* en *Opnieuw*, zoals bij de maand, in plaats van *Laat het aanpassen*.
- De coach schrijft pas over je jaar als je dat aanzet, onder *Geplande prompts*. Tot dan staat zijn kaart er niet.
- Een heel jaar wordt ook niet vergeleken met het jaar waarin je halverwege begon.
- Maanden die nog moeten komen, krijgen geen lege rij.

## Ronde 11

*(23 december 2026, goedgekeurd en gebouwd; DECISIONS 375)* FitLog herkent al een oefening die stilstaat (DECISIONS 173),
maar slaat soms onterecht alarm en zegt niet wat je eraan kunt doen. Het herkennen wordt eerlijker en de kaart krijgt een voorstel.

De tekeningen staan in `docs/ontwerp/ronde11/` (93 tot 101, donker en licht) en op het canvas, pagina `ronde11`. Opnieuw tekenen:
`docs/ontwerp/bron/export11.py`.

| Nr | Scherm | Wat verandert |
|---|---|---|
| 93 | Voortgang | *Staat stil* wordt *Vraagt aandacht*, met stilstaan en zakken uit elkaar |
| 94 | Staat stil | De kaart bij de oefening doet één voorstel; de cijfers zitten eronder |
| 95 | Zakt | Een eigen tekst en een eigen voorstel |
| 96 | De cijfers open | De cijfers van nu, met wat het ervoor was |
| 97 | Andere voorstellen | Geen scherm in de app: de teksten die op de kaart kunnen staan |
| 98 | Je koos het voorstel | De kaart toont wat je doet, tot FitLog weet of het hielp |
| 99 | Tijdens de training | Het voorstel staat klaar op de plaats van de hint |
| 100 | Dit is bewust | Geen melding meer, tot je de oefening weer laat volgen |
| 101 | Het voorstel hielp | Bij het bouwen erbij gekomen: twee weken te zien, of tot je op *Sluiten* tikt |

Zo is het bedoeld:

- **Na een deload begint het tellen opnieuw.** Nu komt het voorstel voor een deload terug na de eerste gewone training.
- **Meer herhalingen over al je sets op hetzelfde gewicht is vooruitgang.** Nu telt alleen de beste set: van 8, 5, 4 naar 8, 8, 8 heet stil.
- **Elk toestel telt apart.** Nu lijkt een toestel waarop je minder gewicht haalt een oefening die stilstaat.
- **Zakken is iets anders dan stilstaan** en krijgt een eigen tekst.
- **Altijd één voorstel, uit je eigen cijfers**, zonder coach en zonder internet. De eerste die past: zakken (lichter en weer opbouwen),
  te weinig hersteld (een dag meer rust), minder sets dan ervoor (een set meer), duidelijk minder slaap, al die tijd dezelfde
  herhalingen (minder herhalingen met meer gewicht), en anders even lichter.
- Bij rust en slaap staat er geen knop, want dat kan FitLog niet klaarzetten in een training.
- Hielp het voorstel na drie weken niet, dan doet FitLog het volgende dat past.
- *Dit is bewust* haalt de oefening uit de lijst, en ze telt niet mee voor het voorstel van een deload.

Zo is het gebouwd:

- Zoals getekend, op dit na. **Een voorstel dat hielp** krijgt nog twee weken een kleine kaart *Dat hielp*, met wat je won en
  *Sluiten*. Dat was eerst niet getekend; nu is het tekening 101.
- **Kies je een voorstel, dan staat de oefening niet meer onder *Vraagt aandacht*.** Op haar pagina staat bij *Info* dan *Je pakt
  het aan*.
- Deed je de oefening al sinds je koos, dan staat er *Sinds 3 december. Op 24 december kijkt FitLog of het hielp.*
- De stippellijn in de grafiek staat bij de laatste stap vooruit, of waar ze begon te zakken.
- Het weekoverzicht zegt ook *Vraagt aandacht* en *Zakt al 3 weken*.
- *Een dag meer rust* kan ook zonder cijfers over herstel komen, als er niets anders past; dan staat er een andere reden bij.

Niet in deze ronde: een tikfout die maanden blijft tellen (te verbeteren in de training zelf), en sets van meer dan 12 herhalingen
(daar is de geschatte 1RM niet betrouwbaar).

## Ronde 12

*(24 december 2026, getekend, goedgekeurd en gebouwd)* De training van vandaag als widget op het startscherm van
Android, naast de widget van de supplementen (DECISIONS 319). Je ziet wat er vandaag staat en begint met één tik.

De tekeningen staan in `docs/ontwerp/ronde12/` (102 tot 109, donker en licht) en op het canvas, pagina `ronde12`. Opnieuw tekenen:
`docs/ontwerp/bron/export12.py`.

| Nr | Geval | Wat erop staat |
|---|---|---|
| 102 | Vandaag een training | De naam, hoeveel oefeningen, hoe lang ongeveer, de eerste oefeningen en *Start* |
| 103 | Je bent bezig | Hoeveel sets gedaan zijn, de oefening van nu en *Verder* |
| 104 | Gedaan | Hoe lang en hoeveel sets, en wanneer de volgende training is |
| 105 | Rustdag | Hoe vaak je deze week trainde en wat er daarna komt |
| 106 | Met een pincode | *Trainingsdag*, zonder naam en zonder oefeningen |
| 107 | Klein formaat | Twee bij twee cellen: de naam, één regel en de knop |
| 108 | Grote letters | Even hoog, met minder oefeningen |
| 109 | Andere dagen | Twee trainingen op een dag, niets gepland, en FitLog een week niet geopend |

Zo is het bedoeld:

- **Breed is vier bij twee cellen, klein twee bij twee.** De widget past zich aan als je hem groter of kleiner sleept.
- ***Start* opent FitLog en begint die training meteen.** *Verder* gaat naar de lopende training. Een tik ernaast opent FitLog.
- **Met een pincode** staat er in geen enkel geval een naam van een training of oefening op, want het startscherm valt buiten je
  pincode. *Start* vraagt eerst je pincode.
- **De widget opent het logboek nooit.** FitLog geeft een plan door voor vandaag en de week erna, zoals bij de supplementen. Is dat
  plan te oud, dan vraagt de widget om FitLog te openen.
- Een dag begint om vier uur, zoals overal in FitLog.
- Is er niets gepland, dan kiest de widget niets voor je; *Kies* opent *Trainen*.
- Licht of donker volgt de telefoon.

Zo is het gebouwd (DECISIONS 377), anders dan of naast de tekening:

- Op een echt startscherm is vier bij twee cellen hoger dan getekend. De inhoud staat dan in het midden.
- Past *Push is gedaan* niet naast het vinkje, dan staat er alleen de naam. Past de grijze regel niet naast de knop, dan komt de
  korte versie.
- Met grote letters krijgt een widget van drie cellen breed de opbouw van de kleine. Op de kleine krimpt een titel tot het langste
  woord past, en valt de grijze regel weg als de knop anders geen plaats heeft.
- Niet getekend: *Nog geen routine* met *Open*, *Deze week is klaar* bij een schema, en *Hierna Pull* na een sessie van een schema.
- *Kies* laat een pagina die nog open staat staan.

## Ronde 13

*(24 december 2026, gebouwd en getest op de emulator)* Alles in FitLog verschijnt en verdwijnt op dezelfde manier (DECISIONS 378). Tegelijk
werden de zware delen lichter (DECISIONS 379); daar zie je niets van, dus daar is geen tekening van.

De tekeningen staan in `docs/ontwerp/ronde13/` (110 tot 113, donker en licht) en op het canvas, pagina `ronde13`. Ze spelen vanzelf af,
in de snelheid van de app. Opnieuw tekenen: `docs/ontwerp/bron/export13.py`.

| Nr | Wat | Hoe het beweegt |
|---|---|---|
| 110 | Een pagina komt binnen | Schuift binnen, staat stil, en dan komt de inhoud zacht op |
| 111 | Een deel komt erbij | Groeit open, en wat eronder staat schuift mee |
| 112 | Een rij komt erbij of gaat weg | Hetzelfde, in een lijst die je zelf aanpast |
| 113 | Klein | Een vinkje, een balk, en een menu |

Een nieuw scherm gebruikt de bouwstenen uit `lib/core/widgets/appear.dart`.

## Ronde 14

*(24 december 2026: de drop en de faalset zijn goedgekeurd, van cardio zijn de eerste keer en het overzicht goedgekeurd, de rest is op vraag van de eigenaar aangepast en wacht op goedkeuring; nog niets gebouwd)* Een dropset is geen extra set maar een aftakking van de set
erboven, zoals een branch in git. En een set tot falen krijgt vanzelf RPE 10.

De tekeningen staan in `docs/ontwerp/ronde14/` (114 tot 142, donker en licht) en op het canvas, pagina `ronde14`. Opnieuw tekenen:
`docs/ontwerp/bron/export14.py`.

| Nr | Geval | Wat erop staat |
|---|---|---|
| 114 | Tijdens de training | Een lijn van de set naar de drop, die geen nummer en geen vakje heeft |
| 115 | Afgevinkt | Eén tik op de set, en de drop is mee gedaan |
| 116 | Twee keer zakken | Twee drops aan dezelfde set |
| 117 | Tik op het nummer | Gewone set, warming-up, tot falen, en apart *Drop toevoegen* |
| 118 | Tot falen | De RPE staat op 10, zonder veld |
| 119 | Tot falen met een drop | Beide samen |
| 120 | Geschiedenis | De drop onder zijn set, met dezelfde lijn |

Zo is het bedoeld:

- **Een drop telt niet mee in het aantal sets**, wel in het volume.
- **De set en zijn drops worden samen afgevinkt.** De rust begint pas daarna.
- Een drop heeft geen RPE. Verwijder of verplaats je de set, dan gaat de drop mee.
- **Tot falen is altijd RPE 10** en je kan die niet aanpassen. Wordt het weer een gewone set, dan is de RPE weer leeg.
- In een routine werkt het hetzelfde. Dropsets die er al zijn, komen aan de set erboven te hangen.

### Cardio

*Trainen* krijgt een derde keuze naast *Workouts* en *Schema's*. Elk toestel heeft zijn eigen waarden; de app houdt de tijd bij.

| Nr | Scherm | Wat erop staat |
|---|---|---|
| 121 | Cardio, leeg | De uitnodiging om je toestellen in te stellen |
| 122 | Wizard, stap 1 | Aantikken welke toestellen er staan, of een eigen toestel |
| 123 | Wizard, per toestel | Welke waarden het toestel toont, in twee groepen |
| 124 | Eigen waarde | Naam, eenheid, icoon, en of je hem onderweg of op het einde invult |
| 125 | Icoon kiezen | Een lijst van twintig icoontjes voor een eigen waarde |
| 126 | Cardio | Je toestellen, de vorige sessie om te herhalen, en deze week |
| 127, 128, 129 | Voor de start | Een slider met *Vrij*, *Tijd* en *Afstand*, zoals bij Voortgang, en de standen van de vorige keer met hun icoon |
| 130 | Voor de start, eigen waarde | Een eigen waarde staat erbij met haar eigen icoon |
| 131, 132, 133 | Bezig | Per doel: zonder balk, naar de tijd, of naar de afstand. Elke stand heeft haar grafiek op de tijd |
| 134 | Pauze | De tijd en de grafieken staan stil |
| 135 | Bezig, eigen waarde | De eigen waarde heeft een eigen grafiek |
| 136 | Verloop | Alle grafieken groot onder elkaar; vegen leest elk moment af |
| 137 | Einde | Klein eronder *Wat staat er op het scherm?*, en de cijfers van het toestel overnemen |
| 138 | Na het opslaan | De samenvatting zoals na een workout, met de coach, records, hoe zwaar het was, en eten en supplementen |
| 139 | Geplande prompts | *Na je cardio* staat onder *Rond een workout* |
| 140 | Na je cardio | De prompt zelf, de lengte, en wat de coach krijgt |
| 141 | Later terugkijken | Het resultaat, en dezelfde grafieken |
| 142 | Per toestel | Vooruitgang en eerdere keren |

Zo is de logica bedoeld:

- **Een toestel** heeft een naam, een icoon en een lijst waarden. **Een waarde** heeft een naam, een eenheid die leeg mag zijn, en een
  soort: *onderweg* (een stand, zoals helling) of *op het einde* (een cijfer dat je afleest, zoals calorieën). De app stelt per toestel
  gewone waarden voor; alles kan uit, erbij of anders heten.
- **De tijd** komt uit begin, einde en pauzes als tijdstippen, niet uit een teller. Zo klopt ze ook als het scherm uit is of de app sluit.
- **Onderweg** bewaart de app elke verandering met haar tijdstip. Het gemiddelde telt mee hoe lang een stand aanstond. Veranderingen
  vlak na elkaar tellen als één.
- **De grafiek** groeit elke seconde mee en springt meteen als je een stand verandert. Ze tekent trappen, geen schuine lijnen, want een
  toestel springt van stand naar stand. Elke waarde heeft een eigen grafiek met een eigen schaal, onder elkaar op dezelfde tijd: zo
  hoeven km/u en % niet op één as. Met een tijdsdoel loopt de as tot het doel, anders vult de lijn de hele breedte. Cijfers staan bij
  een trap als er plaats is. Er is geen grafiek voor waarden die je pas op het einde afleest. Bij drie standen of meer kan je scrollen;
  *Pauze* en *Stop* blijven staan.
- **Een icoon** hoort bij de waarde. De gewone waarden hebben er een vast, een eigen waarde begint met een neutraal icoon.
- **De afstand** wordt uit snelheid en tijd voorgerekend als beide er zijn. Wat jij intypt, gaat voor.
- **Een doel** in afstand kan alleen als de snelheid bekend is. Een caloriedoel kan niet: dat meet de app onderweg niet.
- **Een waarde weghalen** verbergt ze voor later. Oude sessies houden hun cijfers.
- **Een lopende sessie** krijgt dezelfde balk en melding als een training. Cardio en een krachttraining lopen niet tegelijk.
- **Vergelijken** gebeurt per toestel, nooit tussen toestellen: de cijfers van een fiets en een loopband zeggen niet hetzelfde.
- **Herstel** kent al loop- en fietssessies uit Health Connect (tabel `cardio_sessions`). Eigen sessies krijgen eigen tabellen. Een
  sessie die ook van je horloge komt en in tijd overlapt, telt één keer; je horloge vult dan de hartslag aan.
- **Na je cardio** is een nieuw moment bij de geplande prompts (`CoachMoment`), apart van *Na je workout*. Zoals elk nieuw moment staat
  het uit tot je het aanzet. Het is één vraag per sessie, kort van lengte, en het antwoord staat op de samenvatting. Staat het uit, dan
  is er geen coachkaart. De coach krijgt het toestel, de tijd, het doel, de standen met hun tijdstip, de eindcijfers, de vorige keren
  op dat toestel, je notitie en hoe zwaar het voelde.
- Geschiedenis en de coach kennen de sessies. Ze tellen niet mee in sets of volume.

Uit het voorbeeld is niet overgenomen: de kaart met gps, muziek, tussentijden per kilometer, en buiten lopen. Dit gaat over toestellen
in de fitness.

### Gebouwd, en wat anders is dan getekend

Ronde 14 is gebouwd (DECISIONS 382 tot 384, schema 77). Verschillen met de tekeningen:

- Houd je *−* of *+* bij een stand ingedrukt, dan loopt hij door. Snelheid gaat per 0,1 en helling per 0,5; een eigen waarde per 1.
- Op *Einde* staat bovenaan een vuilbakje om de sessie weg te gooien.
- Tik je op een toestel, dan kom je op het scherm voor de start. De regel *Dinsdag 30 min, 4,80 km* daar opent je vooruitgang.
- Later terugkijken heeft een menu: cijfers aanpassen, notitie, delen en verwijderen.
- Een gewone waarde kan je hernoemen, maar haar eenheid ligt vast: de app rekent ermee.
- Afstand staat altijd in km, ook als je in de instellingen mi koos: je leest over wat het toestel toont.
- Je sessies staan ook in *Geschiedenis*, tussen je workouts.

## Ronde 15

*(27 december 2026: getekend en gebouwd, na versie 1.85.0.)* De meldingen buiten de app. Android tekent de balk; van FitLog zijn de
woorden, de knoppen en de voortgang.

De tekeningen staan in `docs/ontwerp/ronde15/` (143 tot 151, donker en licht) en op het canvas, pagina `ronde15`. Opnieuw tekenen:
`docs/ontwerp/bron/export15.py`.

| Nr | Geval | Wat erop staat |
|---|---|---|
| 143 | Rust voorbij | De set die volgt, en *Klaar* |
| 144 | Daarna | Alleen de lopende training blijft staan |
| 145 | De laatste set | Geen rust meer |
| 146 | Cardio, tijd als doel | De balk, het uur waarop je klaar bent, *Pauze* en *Stop* |
| 147 | Cardio, afstand als doel | Hetzelfde, gerekend met je snelheid |
| 148 | Cardio, pauze | De tijd staat stil |
| 149 | Doel gehaald | Een seintje |
| 150 | Instellingen, Meldingen | Alles op één plek |
| 151 | Meldingen staan uit | Een kaart met *Aanzetten* |

De beslissingen staan in `docs/DECISIONS.md`, 385 tot 389. Anders dan getekend: bij *Ochtendrapport* staat het uur eronder als het
aan is, om het te kunnen kiezen.

## Ronde 16

*(27 december 2026: getekend en gebouwd.)* De tab *Geschiedenis* van een oefening. Daar stond elke set als een zin in een kaart
(*82,5 kg × 9 @8*): de getallen staan niet onder elkaar en de @ zegt niet wat hij is.

De tekeningen staan in `docs/ontwerp/ronde16/` (152 tot 156, donker en licht) en op het canvas, pagina `ronde16`. Opnieuw tekenen:
`docs/ontwerp/bron/export16.py`.

| Nr | Geval | Wat erop staat |
|---|---|---|
| 152 | De lijst | Dagen per maand, met de kolommen van de training: *Set*, *Kg*, *Keer*, *RPE* |
| 153 | Alles erop | Opwarmsets grijs, tot falen, een drop aan de set erboven, een PR-poging, het toestel en je notitie |
| 154 | Geen RPE | Een kolom die nergens ingevuld is, staat er niet |
| 155 | Op tijd | Alleen *Tijd*; bij afstand komt *Afstand* erbij |
| 156 | Een oude training | Dezelfde kolommen in de training zelf |

- De namen van de kolommen staan één keer, onder de tabs, en blijven staan bij het scrollen.
- Een tik op een dag opent die training.
- Het record is groen, met het woord erbij.
- De @ verdwijnt overal. Waar een set in een zin staat (delen, het weekoverzicht) wordt het *100 kg × 5, RPE 8*.

De beslissing staat in `docs/DECISIONS.md`, 390. Anders dan getekend: in een oude training staan de kolomnamen in elke kaart, want
een plank en een bankdruk hebben andere kolommen, en de rijen zijn er hoger omdat je erop tikt om ze te verbeteren.

## Ronde 17

*(27 december 2026: getekend en gebouwd.)* De overige schermen waar getallen nog in een zin stonden, in de kolommen van ronde 16.

De tekeningen staan in `docs/ontwerp/ronde17/` (157 tot 163, donker en licht) en op het canvas, pagina `ronde17`. Opnieuw tekenen:
`docs/ontwerp/bron/export17.py`.

| Nr | Scherm | Was | Wordt |
|---|---|---|---|
| 157 | Routine, een oefening opengeklapt | *70 kg × 8* per set | *Set*, *Kg*, *Keer*; de rust staat eronder, naast *Bekijk de oefening* |
| 158 | Warming-up berekenen | *9,5 kg × 5* | *Zwaarte*, *Kg*, *Keer* |
| 159 | De coach bouwt een sessie | *4×6 @ 100 kg, rust 2 min* | *Sets*, *Keer*, *Kg*, *Rust*; de warming-ups naast de naam |
| 160 | Schema, een sessie opengeklapt | Alle oefeningen in één zin | Elke oefening op een rij, met *Sets* en *Keer* |
| 161 | Records, alle soorten | Per oefening een rij voor elke soort | Eén rij per oefening: *Kg*, *1RM*, *Volume*, *Keer* |
| 162 | Records, één soort gekozen | Rijen zonder kaart | Dezelfde rijen, in een kaart |
| 163 | Cardiotoestel, eerdere keren | *32:10, 410 kcal* onder de dag | Per maand, met *Km*, *Tijd*, *Kcal*; de verste keer is groen |

- De namen van de kolommen staan één keer boven de lijst. Een kolom die nergens ingevuld is, staat er niet.
- Bij de records staan oefeningen zonder gewicht apart, met *Keer*, *Tijd* en *Afstand*. De datum is die van het nieuwste record.
- Bij de records sorteert *hoogste* op de eerste kolom als alle soorten getoond worden.
- De geschiedenis van een supplement hoort hier niet bij; die is klein en kan later.

Bij het bouwen anders geworden dan de tekening, of erbij gekomen:

- Een routine zonder rusttijd toont alleen *Bekijk de oefening*. Drops hangen er net als tijdens de training aan hun set.
- De coachkaart en de schemasessie krijgen er een kolom *Tijd* bij als er een oefening op tijd in zit.
- Bij één soort records blijft het plaatje van de oefening staan. Bij *Alle* is er geen plaats voor.
- Is er maar één cardiokeer, dan is er geen verste en dus ook geen groen.

Gedeeld in de code: `lib/core/widgets/number_columns.dart`. Ook de geschiedenis van ronde 16 gebruikt het nu.

## Ronde 18

*(27 december 2026: getekend, goedgekeurd en gebouwd, DECISIONS 392.)* De filter bij het kiezen van een oefening, naar een
voorbeeld van de eigenaar. Nu staan er achter een knop twee rijen woorden om door te vegen, met spieren en materiaal door elkaar
en *Barbell* naast *halterstang*.

De tekeningen staan in `docs/ontwerp/ronde18/` (164 tot 173, donker en licht) en op het canvas, pagina `ronde18`. Opnieuw tekenen:
`docs/ontwerp/bron/export18.py`, vanuit de hoofdmap van het project.

| Nr | Geval | Wat erop staat |
|---|---|---|
| 164 | Alle oefeningen | Tabs *Alle*, *Recent*, *Favorieten*, *Eigen*; zoeken; een rij tegels met een lichaam per spiergroep |
| 165 | Rug aangetikt | Een tweede rij met de spieren van de rug, en hoeveel oefeningen er zijn |
| 166 | Lats, met kabel | Het gekozen materiaal staat boven de lijst en gaat daar ook weer weg |
| 167 | Benen aangetikt | De rij opgeschoven, met *Armen*, *Benen* en *Buik* |
| 168 | Materiaal | Eén lijst achter de knop naast het zoekveld, meer dan één mag |
| 169 | Naar beneden gescrold | De tegels worden een smalle rij woorden, de tabs gaan mee naar boven |
| 170 | Vervangen door | De spier van de oude oefening staat al aan; wat je al eens deed staat eerst |
| 171 | Favorieten | De sterren als tab |
| 172 | Niets gevonden | Zegt bij welke spier je zocht, met *Zoek bij alle spieren* |
| 173 | Eigen oefening, spier kiezen | Voorstel: dezelfde plaatjes in plaats van de letters |

- De groepen: *Borst* (borst), *Rug* (lats, bovenrug, trapezius, onderrug, nek), *Schouders* (schouders), *Armen* (biceps, triceps,
  onderarmen), *Benen* (quadriceps, hamstrings, bilspieren, kuiten, adductoren, abductoren), *Buik* (buik). Een groep met één spier
  krijgt geen tweede rij. Eigen spiergroepen komen in een laatste tegel *Andere*, die er alleen staat als je er hebt.
- Er is één groep tegelijk aan. Nog eens tikken zet hem uit.
- Het gaat om hetzelfde scherm bij het bladeren, een routine, een lopende workout, een oude training en het vervangen.
- *Barbell*, *Dumbbell*, *Machine*, *Kabel* en *Lichaamsgewicht* bestonden als categorie en als materiaal. Dat wordt één keuze.
  *Op tijd*, *Cardio*, *Geassisteerd* en je eigen categorieën staan eronder, bij *Soort*.
- De lijst zelf verandert niet: geen varianten onder één naam zoals in het voorbeeld.
- Bij grote letters worden de tegels hoger en breder, en schuiven de tabs.

Anders dan getekend, of erbij gekomen:

- **Een spiergroep toont de oefeningen waarvan dat de hoofdspier is.** De oude filter nam ook alles mee waar de spier maar
  meehielp; zo stond bij *Rug* ook een halve benentraining.
- Tijdens het typen, met het toetsenbord open, is er alleen de rij woorden: anders blijft er geen plaats voor wat je vindt.
- Stop je halverwege met scrollen, dan schuift de kop door naar tegels of naar woorden.
- De knop bij *Niets gevonden* heet *Zoek in alle oefeningen*. Hij zet ook het materiaal en de tab terug, want ook daar kan het
  aan liggen. Of er elders echt iets is, zegt de tekst niet.
- Bij het vervangen heet de tweede kop *Andere voor borst*. Deed je er nog geen, dan staan er geen koppen.
- *Favorieten*, *Recent* en *Eigen* staan er altijd, en zeggen als ze leeg zijn hoe er iets in komt.

## Ronde 20

*(28 december 2026: getekend, goedgekeurd en gebouwd, DECISIONS 395.)* De uitleg van de oefeningen in het Nederlands. Aan het
scherm zelf verandert niets.

De tekeningen staan in `docs/ontwerp/ronde20/` (180 tot 182, donker en licht) en op het canvas, pagina `ronde20`. Opnieuw tekenen:
`docs/ontwerp/ronde20/teken20.py`.

| Nr | Geval | Wat erop staat |
|---|---|---|
| 180 | Zoals het was | De uitleg in het Engels |
| 181 | In het Nederlands | Hetzelfde scherm met de vertaling |
| 182 | Tien voorbeelden | Om de toon te keuren, voor de rest vertaald werd |

- De namen van de oefeningen blijven Engels.
- Wie de app al heeft, krijgt de vertaling bij de eerste start na de update. Eigen oefeningen en zelf aangepaste teksten blijven.

## Ronde 21

*(28 december 2026: getekend, goedgekeurd en gebouwd, uitgebracht in 1.89.1, DECISIONS 396.)* Het menu *Waarmee train je?* bij het kiezen van een
oefening, in de stijl van de spiertegels uit ronde 18. Het waren nog losse woorden.

De tekeningen staan in `docs/ontwerp/ronde21/` (183 tot 185, donker en licht) en op het canvas, pagina `ronde21`. Opnieuw tekenen:
`docs/ontwerp/ronde21/teken21.py`.

| Nr | Geval | Wat erop staat |
|---|---|---|
| 183 | Een gekozen | Drie tegels naast elkaar, met een plaatje per materiaal; daaronder *Soort* met dezelfde tegels |
| 184 | Meer dan een gekozen | Dumbbells, kabel en *Op tijd* samen aan |
| 185 | Met grote letters | Twee tegels naast elkaar; de lijst schuift, de knoppen onderaan blijven staan |

- Blauw is waar je mee traint, grijs is wat erbij hoort. Aangetikt draait de tegel om, zoals bij de spieren.
- Op de tegel heet *Lichaamsgewicht* *Eigen gewicht* en *Weerstandsbanden* *Banden*: de lange namen passen niet.
- Wat je kiest en wat het filter ermee doet, verandert niet.
- Anders dan getekend: de koppen staan iets verder naar binnen, zoals op elk ander groot blad. Een eigen soort, of materiaal dat je
  zelf een naam gaf, krijgt drie puntjes als plaatje.

## Ronde 22

*(29 december 2026: getekend, goedgekeurd en gebouwd, uitgebracht in 1.90.0; DECISIONS 397.)* Een eigen oefening maken met plaatjes, een vinkje in het menu van de grafiek,
en namen die niets dubbel zeggen.

De tekeningen staan in `docs/ontwerp/ronde22/` (186 tot 201, donker en licht) en op het canvas, pagina `ronde22`. Opnieuw tekenen:
`docs/ontwerp/ronde22/teken22.py`.

| Nr | Geval | Wat erop staat |
|---|---|---|
| 186, 187 | Eigen oefening, leeg en ingevuld | Spieren en materiaal als rijen met een plaatje; *Opslaan* als pil |
| 188 | Hoofdspier | De spiertegels; één aantikken sluit het menu |
| 189 | Werken mee | Dezelfde tegels, meer dan één mag; de hoofdspier staat uit |
| 190 | Hoe doe je ze | Categorie en materiaal in één menu, met eronder wat je per set invult. Ook achter *Type wijzigen* |
| 191, 192 | Grafiek | Een vinkje bij de keuze (ook bij Voortgang); *PR-poging* ligt niet meer over een getal |
| 193, 194 | Namen | *Halterstang* in plaats van *Barbell, halterstang* |
| 195, 196 | Grote letters | Twee tegels naast elkaar, de knop blijft staan |
| 197 tot 201 | Invulvelden, in de hele app | Geen rand meer: een vlak zoals een kaart, met de naam klein erboven. De naam wordt blauw als je typt, rood bij een fout. Getallen staan samen in één kaart, met het getal rechts |

De rand van een veld kwam er bij DECISIONS 305 en bleef bij de visuele update, omdat je in het licht niet zag waar een veld was.
Nu heeft een veld het witte vlak en de schaduw van een kaart, en in een blad het verhoogde vlak. *Nieuw toestel* zag er al zo uit.
Het zoekveld en de vakjes van een set veranderen niet.

## Ronde 23

*(30 december 2026: getekend, goedgekeurd en gebouwd, uitgebracht in 1.91.0; DECISIONS 398.)* De laatste stukken in de oude stijl, na een ronde langs alle schermen.

De tekeningen staan in `docs/ontwerp/ronde23/` (202 tot 230, donker en licht) en op het canvas, pagina `ronde23`. Opnieuw tekenen:
`docs/ontwerp/ronde23/teken23.py`.

| Nr | Geval | Wat erop staat |
|---|---|---|
| 202 tot 207 | Log voeding | Het moment is de titel; tabbladen in plaats van rijen knopjes; Snel, Nieuw product en Nieuwe maaltijd achter de plus; het potlood zit in *Hoeveel*; verwijderen is rood |
| 208 tot 210 | Supplement | Voorbeelden op één rij tot er een naam staat; een moment is één regel met een eigen blad; dagen als ma di wo |
| 211 tot 214 | Datum en uur | De kalender van de app; eerst het jaar bij een geboortedatum; een uur met het cijfertoetsenbord |
| 215 tot 218 | Kiezen | Overal hetzelfde: een vlak over de rij en een vinkje rechts |
| 219 tot 222 | Naam, notitie, getal | Van onderaan in plaats van een venster in het midden; getallen met het cijfertoetsenbord |
| 223, 224 | Eigen keuzelijsten | Rijen met een plaatje; materiaal en categorie samen; één zin uitleg |
| 225 tot 227 | Foutjes | Een lege week met icoon en uitleg; *Over FitLog* noemt de 3D-figuren |
| 228 tot 230 | Grote letters | Log voeding, datum en rusttijd |

## Ronde 24

*(30 december 2026: getekend, goedgekeurd en gebouwd, uitgebracht in 1.91.0; DECISIONS 399 tot 404.)* De coach past de
lopende training aan en geeft gesprekken een naam, en een tabblad heeft geen grijs vlak meer bij het drukken.

De tekeningen staan in `docs/ontwerp/ronde24/` (231 tot 241, donker en licht) en op het canvas, pagina `ronde24`.
Opnieuw tekenen: `docs/ontwerp/ronde24/teken24.py`.

| Nr | Geval | Wat erop staat |
|---|---|---|
| 231 tot 233 | Voorstel van de coach | Per set wat het wordt en wat het was, met *Toepassen*; daarna *Toegepast*; en met grote letters |
| 234 | Gesprekken | Elk gesprek een korte naam |
| 235 tot 237 | Drukken op een tabblad | Eerst een grijs vlak achter het woord; nu geen vlak, maar een woord dat meteen oplicht |
| 238, 239 | De coach loopt door | Eerst stopt het gesprek boven het veld; nu loopt het erachter door, en is het veld heel licht doorschijnend |
| 240, 241 | De ronde schakelaar | Eerst een grijs vlak bij het drukken; nu licht het woord op |

## Ronde 25

*(31 december 2026: getekend, goedgekeurd en gebouwd, uitgebracht in 1.92.0; DECISIONS 405.)* Je nacht vult zich vanzelf in,
uit hoelang het scherm van je gsm uit bleef.

De tekeningen staan in `docs/ontwerp/ronde25/` (242 tot 249, donker en licht) en op het canvas, pagina `ronde25`.
Opnieuw tekenen: `docs/ontwerp/ronde25/teken25.py`.

| Nr | Geval | Wat erop staat |
|---|---|---|
| 242 | Herstel zonder nacht | Een rij *Vanzelf, met je gsm* tussen zelf invullen en je horloge |
| 243, 249 | Slaap met je gsm | Wat FitLog leest en wat niet, en de knop naar Android; ook met grote letters |
| 244 | Houdt Android het tegen? | Drie stappen voor een app van buiten de Play Store |
| 245 | Het staat aan | De schakelaar, de laatste gevonden nachten en wat een gsm niet weet |
| 246 | Herstel met een nacht | *Geschat met je gsm* onder de uren |
| 247 | De nacht aanpassen | Later in slaap met één tik, en wanneer je even keek |
| 248 | Geen nacht herkend | Waarom niet, en zelf invullen kan nog |

## Ronde 26

*(2 januari 2027: getekend, goedgekeurd en gebouwd, nog niet in een versie; DECISIONS 406.)* Na een update een rondleiding langs wat er nieuw is, op de echte schermen.

De tekeningen staan in `docs/ontwerp/ronde26/` (250 tot 271, donker en licht) en op het canvas, pagina `ronde26`.
Opnieuw tekenen: `docs/ontwerp/ronde26/teken26.py`.

| Nr | Geval | Wat erop staat |
|---|---|---|
| 250 | Eén keer, na de update | Een blad op Start met de 3D-figuur: *Start de rondleiding* of *Niet nu* |
| 251, 252 | Zoek op je lichaam | Alles donker behalve *Borst*; je tikt zelf, en het lukt |
| 253 | Oefeningen in 3D | Alleen kijken |
| 254 | De coach past je training aan | Een voorbeeld, want niet iedereen heeft een sleutel of een lopende training |
| 255 | Je nacht vult zich vanzelf in | Meteen aanzetten, of verder gaan |
| 256 | Cardio | De laatste halte |
| 257 | Klaar | De haltes op een rij; een tik brengt je er terug |
| 258 | Halverwege gestopt | Bij de volgende start één keer: *Verder* of *Laat maar* |
| 259, 260 | Terugkijken | *Instellingen, Wat is er nieuw*: per versie, en de rondleiding opnieuw |
| 261 tot 264 | Grote letters | Begin, zelf proberen, klaar en per versie, op tekstschaal 1.4 |
| 265, 270 | Veel versies gemist | *14 nieuwe dingen* sinds je vorige versie, en eerst de vijf grootste; ook met grote letters |
| 266, 271 | Na de eerste vijf | *Nog 9 bekijken* of *Aan de slag*; ook met grote letters |
| 267 | Aan het eind | De kleine dingen zonder halte, als lijst |
| 268, 269 | Per versie | Een punt bij alles wat nieuw is voor jou, en een streep tot waar |

- Vijf haltes per keer, de grootste eerst. Sloeg je versies over, dan kun je daarna verder met de rest, in groepjes van vijf. Zo zie je alles, maar moet je niets.
- Een versie zonder grote verandering zegt niets; ze staat alleen bij *Wat is er nieuw*.
- Wie FitLog net installeert of een back-up terugzet, ziet geen rondleiding. Loopt er een training of cardio, dan wacht ze tot die klaar is.
- De rondleiding verandert niets in het logboek. Wat je al aanzette, slaat ze over.
- Staat een plek niet op het scherm, dan blijft de kaart staan zonder licht, met *Volgende*. Ze loopt nooit vast.
- Met *Minder beweging* in Android schuift of klopt er niets.
- Alles zit in de app zelf; er wordt niets opgehaald. Bij elke nieuwe versie schrijven we de haltes mee.
- De eerste keer weet FitLog niet van welke versie je komt. Dan toont ze de vijf haltes hierboven.

Hoe het werkt:

- **Eén lijst in de code** met alles wat nieuw is: een vast id, de versie, titel en zin, groot of klein, en de halte (scherm, plek, wat je zelf probeert, of een voorbeeld). De rondleiding en *Wat is er nieuw* lezen dezelfde lijst. FitLog merkt niet zelf dat iets nieuw is: wie iets bouwt, schrijft de regel mee.
- **Een plek krijgt een vast id** in de code, los van waar ze op het scherm staat. De rondleiding zoekt dat id en meet waar het staat.
- **In de database** komen alleen: tot welke versie je het nieuws kreeg, vanaf welke versie de punten tellen, welke id's je al zag, en of de rondleiding nog loopt. Geen teksten.
- **Tests** lopen alle haltes af en falen als een plek niet meer bestaat, als een id dubbel is, of als een nieuwe versie niet in de lijst staat.

Anders dan getekend, of niet apart getekend:

- De voorbeelden voor de melding, de dropset, de widget en de stilstand hadden geen eigen tekening. Ze zijn gemaakt zoals het voorbeeld van de coach.
- *Rustigere invulvelden* stond op 259 maar niet op 265 tot 268, waar 14 nieuwe dingen geteld zijn. Het staat niet in de lijst.
