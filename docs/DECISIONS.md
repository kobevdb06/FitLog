# Afwijkingen van de opdracht, en waarom

Elke plek waar deze build afwijkt van de bouwopdracht, met de reden. Alles wat
hier niet staat, is gebouwd zoals gevraagd.

## Stack

### 1. `sqlcipher_flutter_libs` en `sqlite3_flutter_libs` zijn vervangen

De opdracht vraagt om `sqlcipher_flutter_libs`. Dat pakket is inmiddels
end-of-life: de laatste versie op pub.dev heet letterlijk `0.7.0+eol` met de
beschrijving *"Not used anymore, update to version 3.x of package:sqlite3
instead"*. Hetzelfde geldt voor `sqlite3_flutter_libs` (`0.6.0+eol`).

Sinds `package:sqlite3` 3.x bundelt dat pakket zijn eigen SQLite via Dart build
hooks, en kan je de SQLCipher-build kiezen. Dat staat in `pubspec.yaml`:

```yaml
hooks:
  user_defines:
    sqlite3:
      source: sqlcipher
```

Dit is de door de auteur van drift én sqlite3 aangewezen opvolger, dus geen
afwijking van de bedoeling, alleen van de pakketnaam. `PRAGMA cipher_version`
geeft `4.18.0 community`; `test/db/encryption_test.dart` controleert dat, en de
app weigert te starten als het leeg is.

### 2. `build.yaml` is nodig om drift en riverpod samen te laten werken

drift en riverpod leveren allebei een `SharedPartBuilder`. Die draaien in
dezelfde fase en zien elkaars output niet. Omdat een aantal providers
drift-rijtypes in hun signatuur hebben (`Stream<AppSettingsRow> settings(...)`),
loste `riverpod_generator` die types op als `InvalidType` en faalde met
`InvalidTypeException`.

De oplossing die drift daarvoor documenteert is de `not_shared` builder, die een
echt `.drift.dart` part-bestand schrijft. Samen met een expliciete
`runs_before` staat die output klaar voor `riverpod_generator` draait. Vandaar
`build.yaml`, en vandaar dat de drift-output `*.drift.dart` heet in plaats van
`*.g.dart`.

### 3. `riverpod_lint` en `custom_lint` zitten er niet in

Ze zijn niet oplosbaar naast riverpod 3 en `uuid` 4: `riverpod_lint` trekt een
`analyzer 6`-keten mee die `_macros` uit de SDK verwacht, en die bestaat niet
meer. Ze stonden ook niet in de gevraagde pakkettentabel. `flutter analyze`
draait schoon zonder.

### 4. Actie-only controllers zijn gewone klassen achter een `Provider`

`riverpod_generator` 4 kan geen `Notifier` met `void build()` genereren
(`InvalidTypeException`). `WorkoutController`, `RoutineActions`,
`HistoryActions`, `ExerciseEditor` en `PhotoActions` houden geen state, dus ze
zijn gewone klassen die via een `@riverpod`-functie geleverd worden. Providers
die wél state hebben (`RestTimer`, `ExerciseFilterController`, `AppController`)
zijn gewone Notifiers met codegen.

### 5. Riverpod 3 start providers pas als er naar geluisterd wordt

`WorkoutController.completeSet` las de lopende workout eerst via
`activeWorkoutProvider`. In Riverpod 3 blijft een `StreamProvider` hangen tot er
een luisteraar is, waardoor die read nooit terugkwam als het scherm de provider
toevallig niet volgde. De controller leest nu rechtstreeks uit de DAO. Dat is
ook los van riverpod het juiste niveau: een schrijfactie hoort niet van de
UI-laag af te hangen.

## Platform

### 6. iOS deployment target is 15.0, niet 14.0

Flutter 3.47 ondersteunt iOS 14 niet meer; `flutter create` zet zelf 15.0. Naar
14.0 verlagen zou niet compileren.

### 7. Er is geen Podfile en geen geverifieerde iOS-build

De hele build is op Windows gemaakt. `flutter build ios --no-codesign` vereist
macOS en Xcode; `ios/Podfile` wordt pas door `pod install` op macOS aangemaakt.
De iOS-map is verder wel volledig geconfigureerd (bundle id `be.fitlog.app`,
Nederlandse `NSFaceIDUsageDescription`, `NSCameraUsageDescription`,
`NSPhotoLibraryUsageDescription` en `NSPhotoLibraryAddUsageDescription`), maar
**of de iOS-build slaagt is niet aangetoond**. Zie ook `NOT_VERIFIED.md`.

### 8. De `INTERNET`-permissie staat wel in de debug- en profile-manifesten

`android/app/src/main/AndroidManifest.xml` heeft geen `INTERNET`-permissie: dat
is het manifest dat in de release-APK terechtkomt. Flutter genereert daarnaast
`src/debug/AndroidManifest.xml` en `src/profile/AndroidManifest.xml` met die
permissie, omdat de hot reload-verbinding van de tooling er anders niet bij kan.
Die manifesten worden niet in een release samengevoegd. Ze weghalen zou debuggen
onmogelijk maken zonder de release-app veiliger te maken.

### 9. Toolchain die geïnstalleerd moest worden

De map was leeg en er stond geen Flutter op de machine. Geïnstalleerd:

- Flutter 3.47.2 stable, via `git clone -b stable` naar `C:\flutter`, met
  `C:\flutter\bin` in de gebruikers-PATH.
- Android `cmdline-tools` (build 16111833), die ontbraken in de bestaande SDK.
- NDK `28.2.13676358` en `platforms;android-37`; die eerste eist de Flutter
  Gradle-plugin, die tweede eist `flutter_secure_storage` 11.
- Als JDK is de JBR van de bestaande Android Studio gebruikt (OpenJDK 21),
  vastgelegd met `flutter config --jdk-dir`.

## Beveiliging

### 10. `flutter_secure_storage` heeft `encryptedSharedPreferences` niet meer

De opdracht vraagt `AndroidOptions(encryptedSharedPreferences: true)`. Vanaf
versie 10 gebruikt het pakket altijd Keystore-gebaseerde versleutelde
preferences; die vlag bestaat niet meer. Op iOS is de gevraagde accessibility
`first_unlock_this_device` wel expliciet gezet.

### 11. Er is altijd een herstelzin, ook als de pincode wordt overgeslagen

De opdracht toont de twaalf woorden na het instellen van de pincode. Maar §39
maakt de herstelzin ook de sleutel van de back-up, en iemand die de pincode
overslaat moet nog steeds een back-up kunnen maken en terugzetten. De herstelzin
wordt daarom in beide paden gegenereerd, getoond en geverifieerd.

### 12. Een kopie van de herstelzin staat versleuteld onder de DEK

Scherm 38 vraagt "herstelzin opnieuw tonen". Met alleen de gewrapte DEK is dat
onmogelijk: uit `Argon2id(zin) → DEK` valt de zin niet terug te rekenen. Er
staat daarom een tweede kopie in de sleutelopslag: de zin zelf, versleuteld met
AES-GCM onder de DEK. Die is dus alleen leesbaar wanneer de database al open is,
en dat is precies wanneer het scherm hem mag tonen. Het maakt de zin niet
zwakker: wie de DEK heeft, heeft de data al.

### 13. Na het terugzetten van een back-up staat er geen pincode meer

De herstelde database is versleuteld met de DEK uit het archief, niet met de DEK
van dit toestel. Alle gewrapte kopieën hier zijn dan waardeloos en worden
gewist. De nieuwe DEK wordt onder de herstelzin gewrapt en rechtstreeks in de
Keystore gezet; het herstelscherm zegt erbij dat je een nieuwe pincode moet
instellen. Het alternatief - tijdens het herstellen ook nog om de huidige
pincode vragen - voegt een stap toe aan een flow die al twee bevestigingen
heeft.

## Data

### 14. De gezaaide oefeningen hebben een UUID v5, geen v4

`tool/build_exercise_seed.dart` leidt het id deterministisch af uit de slug van
free-exercise-db. Zo levert een herbouw van de seed dezelfde id's op en blijven
gelogde workouts naar dezelfde oefening wijzen. Zelfgemaakte oefeningen krijgen
gewoon een v4.

### 15. `assets/data/muscles/` met SVG's bestaat niet

De mappenstructuur in §4 noemt SVG's per spiergroep, maar §8 zegt "toon een
gekleurd icoon per spiergroep" en de pakkettentabel bevat geen SVG-renderer
(`flutter_svg` staat er niet in). De spiergroepen worden daarom weergegeven met
een kleurtoken per groep (`AppColors.muscleColors`), een gekleurde
`MuscleAvatar` in lijsten, en een met `CustomPainter` getekende voor- en
achterkant-silhouet op de workout-samenvatting
(`lib/core/widgets/muscle_map.dart`).

### 16. Geluiden zijn haptiek plus systeemgeluiden

§9 vraagt een klik bij het afvinken, een andere toon bij een PR en een aflopende
toon aan het einde van de rusttimer. In de toegestane pakkettenlijst zit geen
audiospeler, en er is bewust geen extra pakket toegevoegd. De feedback is
opgebouwd uit wat het platform zelf biedt: `HapticFeedback.mediumImpact` plus
`SystemSound.click` bij een set, een drievoudige `heavyImpact` bij een PR, en de
geplande lokale melding (met het systeemalarmgeluid) aan het einde van de rust.

### 17. Feedback blokkeert de flow nooit

Haptiek en geluid worden niet meer afgewacht voordat de rusttimer start. Op een
toestel zonder trilmotor of zonder die platform channel bleef de timer anders
uit. `FeedbackService` vangt bovendien zijn eigen fouten op.

### 18. Records worden opnieuw opgebouwd bij bewerken of verwijderen

Als een gelogde set achteraf verandert of een workout verwijderd wordt, kan een
bestaand record ongeldig worden en is er geen goedkope manier om te weten welk.
`RecordsDao.rebuildAllRecords()` speelt de hele geschiedenis opnieuw af. Bij een
paar duizend sets is dat een kwestie van milliseconden, en het resultaat is
exact in plaats van benaderend.

### 19. De warming-up rondt bij gelijkspel naar beneden af

87,5 kg × 90 % is 78,75, precies tussen 77,5 en 80. De calculator kiest dan het
lagere gewicht. Willekeurig, maar deterministisch en conservatief voor een
opwarmset.

## UI

### 20. De geschiedenis zit onder het tabblad Voortgang

De opdracht schrijft vier tabbladen voor (Start, Trainen, Voortgang, Profiel) en
beschrijft daarnaast een geschiedenisgedeelte. Kalender, sessielijst en
sessiedetail zitten onder Voortgang, met een snelkoppeling vanaf het overzicht,
zoals §10F ("snelkoppelingen naar de rest") suggereert.

### 21. Het eigen keypad wordt overal gebruikt, niet alleen in de sessie

§9 vraagt het eigen keypad voor het loggen. Omdat het systeemtoetsenbord voor
een getal nergens beter is, opent hetzelfde keypad ook als bottom sheet bij
routinedoelen, lichaamsmetingen, het stanggewicht en de rusttijd
(`lib/core/widgets/keypad_sheet.dart`). Vrije tekst (namen, notities) gebruikt
uiteraard wel gewoon een tekstveld.

### 22. `exercise_folders` is niet gebouwd

De opdracht markeert die tabel zelf als *niet in MVP*. Mappen bestaan alleen
voor routines.

## Proces

### 23. De git-historiek is per fase; de tussenliggende commits zijn geen
build-punten

`git init` kon pas na `flutter create`, en dat kon pas nadat Flutter zelf
geïnstalleerd was. Er is één commit per fase, in volgorde.

Voor fase 0 tot en met 2 (project, database, beveiliging) was de boom op elk van
die commits ook echt groen: `flutter analyze` schoon, de bijhorende tests
draaiend.

Voor fase 3 tot en met 10 gaat dat niet op. `lib/routing/router.dart` verwijst
naar alle schermen tegelijk, en de schermen verwijzen terug naar de router. Elke
knip daartussen levert een boom op die niet compileert. Die commits zijn dus wel
per fase gegroepeerd, maar de router, `app.dart` en `main.dart` zitten in de
laatste; de boom compileert vanaf dat punt. Elke fase is tijdens het bouwen wel
apart afgerond en gecontroleerd - alleen niet als los build-baar commit
vastgelegd. Wie de historiek gebruikt om te lezen wat er per fase bijkwam, heeft
er niets aan verloren; wie hem gebruikt om te bisecten, wel.


---

# Ronde 2

## 24. libwebp wordt als build-tool opgehaald in plaats van terug te vallen op GIF

De opdracht zegt: gebruik `img2webp` als het beschikbaar is, val anders terug op
GIF. Op deze machine stond libwebp er niet, en `package:image` kan wel WebP
lezen maar niet schrijven.

Terugvallen op GIF haalt het budget niet. Een GIF is palletgebaseerd met
maximaal 256 kleuren, wat op foto's van mensen in een zaal zichtbaar slecht
oogt, en de bestanden zijn een veelvoud groter: een ruwe schatting op basis van
de eerste tientallen oefeningen kwam op 60 MB en meer voor de animaties alleen,
tegen een budget van 35 MB. De opdracht noemt "WebP in plaats van GIF" zelf als
de eerste knop om onder dat budget te blijven.

De officiële libwebp-binaries van Google (1.6.0) worden daarom in
`.build_cache/tools/` gezet en van daaruit gebruikt. Dat is een
build-tijd-afhankelijkheid in dezelfde categorie als de Flutter SDK of de NDK,
en de tool zoekt eerst op PATH, zodat `brew install webp` of
`apt install webp` net zo goed werkt. Zonder libwebp doet de tool nog steeds
wat de opdracht voorschrijft: 2-frame GIF's, met een waarschuwing.

**Uiteindelijk resultaat: WebP, 873 van de 876 oefeningen geanimeerd, 15,0 MB
totaal.** Geen van de andere knoppen (280 px, 64 kleuren, alleen de top 300)
was nodig.

## 25. De ladderpercentages voor twee opwarmsets zijn een expliciete uitzondering

De opdracht beschrijft de percentages als "lineair verdeeld tussen 40% en 90%",
maar geeft voor twee sets expliciet 50% en 80%. Dat is geen lineaire verdeling
tussen dezelfde uiteinden. Voor acht sets zegt de opdracht juist wel "dezelfde
uiteinden".

`buildPrRamp` volgt daarom de lineaire regel van 40% tot 90% voor drie sets en
meer, en gebruikt 50% tot 80% als er maar twee zijn. Dat is ook inhoudelijk het
juiste gedrag: met maar twee opwarmers is 40% naar 90% een sprong waar je niets
aan hebt.

## 26. De rusttijden volgen de reps, niet het percentage

De opdracht zegt "rusttijden lopen op van 90 s naar 240 s, lineair verdeeld", en
geeft voor vier sets de tabel 90 / 120 / 180 / 240. Lineair verdelen over vier
sets geeft 90 / 140 / 190 / 240, dus de regel en de tabel spreken elkaar tegen.

`restForReps` leidt de rust af uit de reps: 5 of 4 reps → 90 s, 3 → 120 s,
2 → 180 s, 1 → 240 s. Dat reproduceert de tabel van de opdracht exact, loopt
netjes op van 90 naar 240 voor elke ladderlengte, en sluit aan bij hoe rust in
de praktijk gekozen wordt: naar de zwaarte van de set, niet naar een lineaire
interpolatie.

## 27. De ladder wordt niet apart opgeslagen

De opwarmrungen zijn gewone `workout_sets` van het type `warmup` en de poging is
de enige werkset. Daardoor gelden alle regels uit feature A automatisch: de
opwarmers tellen niet mee voor volume, niet voor records en niet voor de kolom
VORIGE. De rusttijden worden bij het afvinken opnieuw uit de reps afgeleid met
dezelfde functie die de ladder gebruikte, zodat er geen rust-per-set-kolom nodig
is.

Eén afwijking van het normale gedrag: opwarmsets binnen een PR-poging starten
wél een rusttimer. Een gewone warming-up doet dat niet, maar een ladder zonder
rust tussen 90% en de poging is nutteloos.

## 28. Schemaversies: de bugfix nam versie 2, dus PR-pogingen staan op 4

De opdracht schrijft voor feature B `schemaVersion = 2` voor. Die versie was op
dat moment al vergeven: bug 3 had een migratie nodig om de ontbrekende
`ON DELETE SET NULL` op `personal_records.workout_set_id` toe te voegen, en
feature A had er een nodig voor `default_warmup_sets`.

De volgorde uit de opdracht is leidend, dus: v2 voor de bugfix, v3 voor feature
A, v4 voor feature B. Een al vrijgegeven migratiestap achteraf uitbreiden zou
een database die v2 al gedraaid heeft stilzwijgend overslaan.

## 29. Nummering: drop- en failure-sets houden hun plaats in de reeks

De opdracht zegt dat werksets 1, 2, 3 genummerd worden met de warming-ups
overgeslagen, en dat dropsets `D` tonen en failure-sets `F`. Wat er niet staat,
is of een `D` een nummer opgebruikt.

`labelSets` laat ze hun plaats houden: `[normaal, normaal, drop, normaal]` wordt
`1, 2, D, 4`. Ze zijn werksets, ze tellen mee voor volume en records, dus ze
horen in de reeks; alleen de weergave is een letter. Alleen warming-ups worden
echt overgeslagen.

## 30. Een niet-leesbaar beeldbestand wordt omgezet, niet doorgeslikt

`package:image` probeert formaten af en laat op onzin-invoer een `RangeError`
ontsnappen uit het PSD-pad, nog voor `decodeImage` null kan teruggeven. Dat is
geen fout waar een aanroeper iets mee kan.

`PhotoStore.processBytes` vangt hem en gooit één getypeerde
`UnreadableImageException`. Dat is geen wegslikken: de import faalt nog steeds,
alleen met een fout die het scherm kan uitleggen. De originele fout blijft als
`cause` behouden.

## 31. Het app-icoon wordt getekend, niet als bitmap bijgehouden

Het icoon op het beginscherm was tot nu toe het standaard Flutter-logo uit
`flutter create`: het handelsmerk van een ander project, en niet dat van deze
app. In de app stond daarnaast een materiaal-halter in een gekleurd vierkant.
Twee verschillende tekens, geen van beide van FitLog.

Er is nu één `FitLogMarkPainter`. `FitLogLogo` tekent hem live, en
`tool/render_app_icon.dart` tekent hem in de platformbestanden. Een bitmap als
bron zou betekenen dat het logo in de app en het icoon op het beginscherm los
van elkaar bijgewerkt kunnen worden; nu komt het uit dezelfde meetkunde en
bewaakt `test/widget/branding_test.dart` dat de uitgerenderde bestanden er nog
mee overeenkomen.

Het merkteken is een F die uit één lint gevouwen is: platte vlakken, geen
omlijning, alles op 45 graden, één kleur in drie tinten. Een eerdere versie
zette gewichtsschijven op de armen; op 48 px werd dat een vlek en op 512 px las
het als `F!`.

Elke schuine rand loopt dezelfde kant op - zowel de afgesneden uiteinden van de
armen als de vouwen waar ze uit de stam komen. Toen de vouwen er haaks op
stonden, stak de vouw van de korte arm zes eenheden voorbij de onderrand
daarvan uit; met alle diagonalen evenwijdig past een vouw per definitie binnen
zijn arm, ongeacht hoe lang die arm is.

De L van FitLog erin verwerken is geprobeerd en losgelaten. Een voetje aan de
stam maakt er onvermijdelijk een E van: drie evenwijdige armen op één stam
lezen als een E, welke tint de onderste ook krijgt. Een monogram waarin de F in
de hoek van een grote L zit werkt wel als vorm, maar leest LF in plaats van FL,
en twee letters naast elkaar worden op 48 px te druk. Het icoon is de plek waar
één herkenbare vorm meer waard is dan een volledige naam.

De achtergrond is wit: de drie tinten van het merkteken dragen de kleur, dus
een gekleurde laag erachter zou ze doodslaan. Het adaptive-icoon schaalt de F
tot zijn hoeken binnen de 72dp-cirkel vallen die een ronde launcher overhoudt,
niet binnen de striktere 66dp-veilige zone. Die
laatste zou het icoon zichtbaar kleiner maken dan alle andere op het
beginscherm, terwijl alleen de lege hoeken van het omhullende vierkant
erbuiten vallen.

## 32. De illustratie hoort bij de oefening, niet bij de catalogus

`ExerciseThumb` krijgt het manifest aangereikt. Dat is juist voor de catalogus,
die honderden rijen lang wordt en er beter één keer bovenaan naar kijkt, maar
het betekende ook dat elk ander scherm het manifest door drie widgets heen moest
doorgeven om bij de afbeelding te komen. Geen van die schermen deed dat: de
routine-editor, het routinedetail, de afgewerkte workout, de recordlijst en het
dashboard toonden allemaal de terugvalbadge met de beginletters.

`ExerciseAvatar` leest het manifest zelf, zodat een aanroepplek alleen de
oefening nodig heeft. De catalogus blijft het manifest expliciet doorgeven.

## 33. Een eigen oefening animeert in Dart, niet als bestand

De gevraagde uitkomst is dat twee foto's van een eigen oefening net zo bewegen
als de illustraties uit de catalogus. Die catalogusbeelden zijn geanimeerde
WebP's, gebouwd door `tool/build_exercise_images.dart` met libwebp - een
programma dat op de buildmachine draait en niet op de telefoon.

Er wordt dus geen bestand gemaakt. De twee foto's blijven twee JPEG's en
`ExerciseAnimation` wisselt ze af op dezelfde 700 ms als de gebouwde
animaties, met dezelfde tik-om-te-pauzeren. Het alternatief was op het toestel
een GIF encoderen; dat kan met `package:image`, maar een GIF is beperkt tot 256
kleuren en dat is op een foto direct zichtbaar. Beide beelden blijven gebouwd
in een `IndexedStack`, zodat het wisselen een hertekening is en geen decode -
decoderen op de tel zou als een hapering te zien zijn.

## 34. De beelden van een oefening staan bij de voortgangsfoto's

Ze hadden een eigen map kunnen krijgen. Dan had ook de back-up een tweede map
moeten inpakken en uitpakken, en had de opstartcontrole die wezen opruimt een
tweede keer geschreven moeten worden. Beide zijn dingen die je één keer goed
doet en daarna vergeet bij te werken.

In dezelfde map reizen ze mee in de back-up zonder extra code. De prijs is dat
`PhotoLibrary.cleanup` nu twee tabellen moet bevragen voor het antwoord op de
vraag welk bestand nog ergens bij hoort; staat een van de twee er niet bij, dan
verwijdert de opruiming het bestand van de ander. Dat is precies wat
`test/photos/exercise_frames_test.dart` vastlegt.

Verdwijnt het bestand toch, dan wordt alleen de verwijzing leeggemaakt. De
oefening zelf blijft staan: er kunnen workouts aan hangen, en die zijn meer
waard dan een plaatje.

## 35. Een afgebroken bewerking laat een bestand achter, en dat mag

De gekozen foto wordt meteen gekopieerd en verkleind, nog voor er iets in de
database staat: wat het scherm toont is dan het bestand dat bewaard wordt, en
niet het tijdelijke bestand van de kiezer, dat het systeem op elk moment mag
weggooien.

Sluit de gebruiker het scherm daarna zonder op te slaan, dan ligt dat bestand er
zonder rij. Het opruimen ervan bij het verlaten van het scherm zou vragen dat
het scherm overleeft dat Android het proces tijdens het kiezen afsluit, en dat
is precies het geval dat je niet kunt afvangen. De opstartcontrole ruimt zulke
wezen al op; dit is er een van.

Andersom wordt een vervangen foto pas bij het opslaan verwijderd. Tot dat moment
wijst de rij er nog naar, en kan de gebruiker de bewerking nog laten varen.

## 36. De herstelschatting vergelijkt je met jezelf, niet met een tabel

Absolute kilo's zeggen niets over herstel. Een squatsessie is tien keer het
volume van een sessie zijwaartse heffingen zonder dat schouders tien keer
sneller herstellen, en wat voor de een een zware dag is, is voor de ander een
warming-up.

Daarom wordt de belasting van een sessie voor een spiergroep afgezet tegen de
mediaan van wat diezelfde spiergroep bij deze gebruiker de laatste acht weken
kreeg. Die verhouding, begrensd tussen 0,6 en 1,5, schaalt een basistijd per
spiergroep. Eén uitschieter mag de schatting oprekken, niet verdrievoudigen.

Zolang een spiergroep minder dan drie eerdere sessies heeft, is er niets om mee
te vergelijken en is de schatting de basistijd. Dat wordt getoond als
*voorlopig* in plaats van weggelaten: iets tonen met een voorbehoud is
bruikbaarder dan een leeg vak.

De basistijden zelf komen uit vuistregels en zijn geen fysiologische claim. Ze
staan als één tabel bovenin `lib/core/calc/recovery.dart`, zodat ze te vinden en
te veranderen zijn zonder de rest te lezen.

## 37. De gebruiker beoordeelt de zwaarte, niet de kwaliteit

Gevraagd was een manier om na de workout te zeggen hoe goed de training was.
Wat de schatting kan gebruiken is hoe **zwaar** hij was; dat zijn twee
verschillende dingen. Een technisch uitstekende sessie kan licht zijn, en een
sessie waarin alles tegenzat kan slopend zijn. Alleen het tweede zegt iets over
herstel.

De vraag luidt daarom "Hoe zwaar was het?", met vijf antwoorden van *Heel
licht* tot *Alles gegeven*, die de geschatte tijd met 0,75 tot 1,3
vermenigvuldigen. Nog een keer op hetzelfde antwoord tikken maakt de sessie
weer onbeoordeeld, en onbeoordeeld telt als neutraal - niet als licht.

Dit is bewust het enige subjectieve dat meeweegt: het is ook het enige aan een
sessie dat de app onmogelijk kan meten.

## 38. Lichaamsgewicht telt mee, want anders telt een dip voor niets

Bij een lichaamsgewichtoefening staat er geen gewicht in het logboek. Volume is
dan nul, en een sessie van veertig dips zou net zoveel herstel vragen als geen
sessie. Het laatst gelogde lichaamsgewicht vult dat gat; bij een geassisteerde
machine wordt het gelogde gewicht er juist afgetrokken, want dat is wat de
machine overneemt.

Heeft de gebruiker nooit een gewicht gelogd, dan valt een vast getal in. Dat is
minder juist dan meten, maar veel minder verkeerd dan nul.

Sets zonder reps - cardio, een plank op tijd - leveren geen bruikbaar getal en
worden overgeslagen in plaats van als nul geteld. Een spiergroep die niets
meetbaars kreeg, hoort geen korte hersteltijd te krijgen maar helemaal geen.

## 39. De schatting adviseert niets

Ze staat op het samenvattingsscherm en op het dashboard, en verder nergens. Er
wordt niet gewaarschuwd bij het starten van een routine en er wordt geen
trainingsdag voorgesteld. Slaap, eten, stress, leeftijd en ziekte wegen
zwaarder dan het volume dat de app ziet, en van geen daarvan weet ze iets.

Onder elke schatting staat wat ze wel en niet meeweegt. Dat is geen sierlijke
disclaimer maar de reden dat het getal er mag staan.

## 40. Het back-upmoment staat in de back-up zelf

`last_backup_at` wordt weggeschreven voordat de databasesnapshot gemaakt wordt,
niet erna. Daardoor draagt een archief zijn eigen moment: zet je het terug op
een nieuw toestel, dan klopt de herinnering meteen, zonder dat de herstelcode
er iets extra's voor hoeft te doen.

De prijs is dat een mislukte back-up de tijd al aangepast zou hebben. Daarom
wordt de vorige waarde teruggezet als er daarna iets misgaat, en gaat de fout
gewoon door naar de aanroeper. Een back-up die niet gelukt is mag de
herinnering niet het zwijgen opleggen.

De herinnering zwijgt op een lege installatie. Zonder gelogde workouts valt er
niets te verliezen, en een app die zeurt voordat je iets gedaan hebt, leer je
negeren.

## 41. Een onderbroken fotokeuze laat eerst een briefje achter

`retrieveLostData` geeft na een herstart het bestand terug dat Android kwijtraakte
toen het de app uit het geheugen gooide. Wat het niet teruggeeft, is waar dat
bestand heen moest: bij welke pose, of bij welke oefening en welk vakje.

Daarom wordt dat vóór het openen van de camera in `app_settings` gezet en in een
`finally` weer weggehaald - of de keuze nu lukt, geannuleerd wordt of gooit. Het
alternatief was de gebruiker bij de volgende start vragen waar de foto hoorde,
maar dat is een vraag over iets wat hij misschien dagen eerder deed.

Het ophalen gebeurt nadat de database open is, want het briefje staat erin. Twee
gevallen blijven onherstelbaar en zeggen dat ook: een bestand zonder briefje, en
een beeld voor een oefening die nog niet opgeslagen was. Dat laatste is geen
onmacht maar een feit - het half ingevulde formulier is met het proces
meegegaan, dus er is geen rij om het beeld aan te hangen.

`PickRecovery` krijgt de lezer van het verloren bestand als argument. Dat is wat
het geheel testbaar maakt zonder platformkanaal; de echte lezer controleert
eerst of hij op Android draait, want elders gooit `retrieveLostData`.

## 42. Een routine past in één QR-code, mits gecomprimeerd

Een QR-code houdt 2.331 bytes bij middelmatige foutcorrectie. Rauwe JSON van een
routine van twaalf oefeningen is ruim 2,8 kB en past dus niet. Diezelfde JSON
met sleutels van één letter, door deflate gehaald, komt uit rond de 700 bytes -
herhaalde sleutels en gedeelde woordstukken in namen comprimeren hard.

De inhoud gaat als base64 de code in, wat een derde kost aan omvang. Rauwe
bytes zouden compacter zijn, maar dan hangt het ervan af of de scanner de bytes
teruggeeft in plaats van een string, en dat is niets om in de zaal achter te
komen. Zekerheid weegt hier zwaarder dan dichtheid; blijkt de code in de
praktijk te dicht om te scannen, dan is base45 met alfanumerieke modus de
volgende stap.

De uitleg van een catalogusoefening gaat niet mee. Die staat al in de
catalogus van de ontvanger, en het is precies wat de code liet klappen: de
mediane oefening uit de dataset draagt zo'n 600 tekens uitleg, en acht daarvan
zijn in hun eentje groter dan een QR-code. Alleen bij een oefening die de
ontvanger niet kan opzoeken reist de uitleg mee, en dan afgekapt.

Past het dan nog niet, dan valt de tekst helemaal weg en gaat de code er zonder
doorheen. Wat overblijft is waar het om gaat: oefeningen, sets en rusttijden.
Een routine helemaal weigeren omdat er te veel over de uitvoering geschreven
is, zou de verkeerde kant op falen.

Gewichten gaan niet mee. De ontvanger tilt zijn eigen getallen, en de
VORIGE-kolom vult zich vanzelf zodra hij de oefening een keer gedaan heeft -
dezelfde redenering als bij *Opnieuw doen*.

Catalogusoefeningen reizen als id, met hun naam ernaast. Die naam is geen
verspilling: staat het id niet in de catalogus van de ontvanger, bijvoorbeeld
omdat zijn versie een oudere seed heeft, dan is de naam het enige waarop nog te
matchen valt, en anders de beschrijving waarmee de oefening alsnog aangemaakt
kan worden.

## 43. Een gescande code is invoer van buiten

Alles wat uit een QR komt, wordt gecontroleerd in plaats van geloofd: een
maximum aan oefeningen, sets en tekstlengte, getallen die begrensd worden,
een terugval voor elk veld dat het verkeerde type heeft, en één getypeerde fout
voor de rest. Een code van een andere versie wordt geweigerd met een zin die
uitlegt waarom, niet met een ontleedfout.

Dat is geen achterdocht jegens je vriend. Het is dat de app niet kan weten van
wie de code komt.

## 44. De app koppelt zelf, en laat zien wat ze koppelde

Bij het importeren wordt per oefening in vier stappen bepaald of de ontvanger
hem al heeft: hetzelfde id, dezelfde naam nadat hoofdletters, accenten en
leestekens genegeerd zijn, voldoende gelijkend van naam mét dezelfde primaire
spiergroep en categorie, of echt nieuw.

De derde stap koppelt ook, in plaats van te vragen. Acht oefeningen zouden acht
vragen worden voordat er iets mag gebeuren, en de kosten van een verkeerde
koppeling zijn laag: het voorbeeldscherm toont per oefening wat er gaat
gebeuren, en één tik draait het terug.

Dezelfde naam telt zwaarder dan een afwijkende categorie: dat veld vullen twee
mensen verschillend in. Een afwijkende categorie bij een *gelijkende* naam telt
wel: een bench press met halters is een andere oefening dan een met een stang.

## 45. De scanner brengt twee permissies mee, en geen internet

De QR-scanner gebruikt de gebundelde barcode-bibliotheek van Google, niet de
variant die haar model via Play Services ophaalt - die zou bij eerste gebruik
downloaden en daarmee de belofte breken. De prijs is zo'n 8 MB APK.

Er komen twee permissies bij. `CAMERA` spreekt voor zich. `ACCESS_NETWORK_STATE`
komt uit die bibliotheek en laat alleen zien *of* er een verbinding is; zonder
`INTERNET` kan er niets overheen. Die laatste weghalen zou kunnen, maar als de
bibliotheek de status opvraagt zonder de permissie volgt een SecurityException
in een pad dat hier niet te testen is. Hem laten staan en erover vertellen is
eerlijker dan hem stiekem strippen en hopen.

Het release-manifest haalt `INTERNET` er wél weg met `tools:node="remove"`,
zodat een volgende afhankelijkheid die hem meebrengt de belofte niet stil kan
breken. `test/security/offline_test.dart` bewaakt beide manifesten en zoekt in
`lib/` naar netwerkcode.

## 46. De release-sleutel staat niet in de repository, en de debugsleutel telt niet

Tot nu toe werd een release-build ondertekend met de debugsleutel, met een
opmerking erbij dat dat vóór publicatie vervangen moest worden. Voor bouwen op
één machine werkt dat; weggeven mag het niet. De Android-debugsleutel is
publiek bekend met een vast wachtwoord, dus iedereen kan een APK bouwen die
zich `be.fitlog.app` noemt, en Android laat die er overheen installeren - bij
de versleutelde database.

De sleutel wordt nu gelezen uit `android/key.properties`, dat git negeert,
net als elke `.jks` en `.keystore`. Ontbreekt dat bestand, dan valt de build
terug op de debugsleutel zodat een verse checkout gewoon bouwt, maar hij zegt
er tijdens het bouwen bij dat de uitkomst niet weggegeven mag worden. Een
waarschuwing die je alleen in een logbestand ziet, is geen waarschuwing.

Die sleutel is onvervangbaar op een manier die de meeste projecten niet kennen:
Android weigert een APK waarvan de handtekening veranderde, en opnieuw
installeren kost hier álle gegevens, want er staat niets op een server. De
sleutel is daarmee even kostbaar als de herstelzin van een gebruiker.

## 47. Eén APK voor iedereen, zonder de emulator-architectuur

Voor de downloadknop wordt niet met `--split-per-abi` gebouwd maar met
`--target-platform android-arm,android-arm64`. Drie bestanden waarvan de
bezoeker de juiste moet raden is een keuze die je aan niemand hoort te vragen;
de verkeerde keuze eindigt in een installatie die weigert zonder uit te leggen
waarom.

`x86_64` blijft eruit. Dat is de architectuur van emulators, en hij doet 30 MB
bij een bestand dat toch al groot is. Wat overblijft, 88 MB, draait op elk
Android-toestel dat er in het wild is.

## 48. Een sessie bewaart de kleur waarin ze gedaan is

De kleur hoort bij de routine, niet bij de losse sessie: je wil hem één keer
kiezen, niet na elke training. Maar een workout bewaart wél een kopie, precies
zoals ze de naam van de routine kopieert.

Zou de geschiedenis de kleur live opzoeken bij de routine, dan verandert je
kalender met terugwerkende kracht zodra je een routine hernoemt of een andere
kleur geeft, en verliest ze hem helemaal als je de routine weggooit. De naam
werkte al zo; de kleur volgt die keuze.

Opgeslagen als plaats in een vast palet, niet als kleurwaarde. Zo kan er niets
in de database staan wat de app niet kan tekenen, blijft het werken als het
palet ooit verandert, en past de kleur zich aan het thema aan.

Staan er twee sessies op één dag met verschillende kleuren, dan wint de eerste.
Mengen zou een kleur opleveren die bij geen van beide hoort.

## 49. Links en rechts zijn twee sets, geen set met een vinkje

Een oefening één arm per keer doen kon op twee manieren gemodelleerd worden:
één set met een markering erop, of twee sets naast elkaar. Het zijn er twee
geworden, want de twee kanten halen zelden hetzelfde: links tien herhalingen,
rechts acht is de regel en niet de uitzondering. Met één rij was dat niet op te
schrijven.

Het gevolg is dat het volume vanzelf klopt. Beide kanten zijn echt gedaan en
worden allebei één keer geteld; er hoeft nergens met twee vermenigvuldigd te
worden, en de herstelschatting en de grafieken hoefden er niets voor te weten.

De schakelaar zit op de sessie, niet op de routine. Je zet hem aan wanneer je er
zin in hebt, en de volgende keer staat de routine weer op twee handen - precies
zoals gevraagd.

Een warming-up blijft één set. Een arm opwarmen is nog steeds één warming-up.

## 50. Twee handen en één hand hebben elk hun eigen verleden

De VORIGE-kolom kijkt naar de laatste sessie waarin de oefening in *dezelfde*
stand gedaan werd. Zet je hem om, dan verspringt de kolom mee.

Anders zou hij 30 kg tonen boven een set die je met één hand gaat doen, en dat
is geen richtlijn maar een valstrik. Dezelfde reden waarom een eenhandige set
geen persoonlijk record kan zetten of breken: 15 kg in één hand is geen mindere
dag dan 30 kg in twee, en in dezelfde lijst zou het zo lezen. `records_dao`
laat sets met een kant er daarom helemaal buiten, ook bij het herbouwen van de
records na het verwijderen van een workout.

## 51. Omschakelen laat staan wat al gelogd is

Wisselen van stand bouwt de sets opnieuw op, maar alleen de sets die nog leeg
zijn. Wat je al afgevinkt hebt blijft precies zoals je het gedaan hebt, met de
kant die het toen had.

De gewichten reizen niet mee. Wat je met twee handen tilde zegt niets over wat
je met één hand tilt, dus de nieuwe rijen beginnen leeg en de VORIGE-kolom vult
ze uit de juiste geschiedenis.

## 52. Een overgeslagen set is een eigen toestand, geen settype

De setknop kent er nu drie: leeg, gedaan, overgeslagen. Dat laatste staat in
een eigen kolom `is_skipped`, niet in `set_type`.

Overslaan is namelijk geen soort set. Een warming-up die je overslaat is nog
steeds een warming-up, en zou ik het in `set_type` proppen dan verlies ik het
type dat de set had én verspringt de nummering eronder - `labelSets` telt op
type. Twee losse velden houden de twee vragen uit elkaar: wát voor set is dit,
en wat is ermee gebeurd.

Het onderscheid dat het oplevert: leeg betekent "hier ben ik niet aan
toegekomen", overgeslagen betekent "die heb ik bewust laten staan". Alleen het
tweede is de moeite waard om mee te nemen, en daarom zegt de VORIGE-kolom de
volgende keer "Geskipt" in plaats van een streepje.

## 53. De tweede tik skipt, de lange druk wist

Vroeger was de tweede tik "toch niet gedaan". Dat is nu de derde. Wie zich
vergist heeft moet dus twee keer tikken in plaats van één, en dat is een echte
verslechtering voor de meest voorkomende correctie.

Daarom zit er een lange druk op de knop die in één gebaar terug naar leeg gaat,
vanuit beide andere toestanden. De cyclus blijft daarmee te doorlopen met één
vinger, en het ongeluk blijft één gebaar om terug te draaien.

De rusttimer blijft ongemoeid bij het skippen. Hij kan van een héél andere set
lopen, en die stilzetten omdat je elders een set wegstreept zou een timer
afbreken waar niets mis mee is.

## 54. Afronden mag een overgeslagen set nooit weggooien

"Verwijderen" bij het afronden wist elke set die niet is afgevinkt. Een
overgeslagen set is niet afgevinkt, dus die viel daar precies onder - en
daarmee zou het hele idee in rook opgaan voordat het ooit in de geschiedenis
belandde. De DELETE kijkt nu ook naar `is_skipped = 0`.

Om dezelfde reden telt hij niet mee in de vraag "x sets zijn niet ingevuld":
je hebt er al iets over gezegd, dus er valt niets meer over te vragen. En het
omschakelen naar één arm per keer laat hem staan, net als een afgevinkte set.

## 55. De settabel volgt de oefening, niet één vaste vorm

De kolommen waren altijd KG en REPS, wat je ook deed. Voor **137 van de 876**
oefeningen in de catalogus (123 op tijd, 14 cardio) betekende dat niets: een
plank log je in seconden, een loop in afstand en tijd. Die waarden stonden al
in de database (`duration_seconds`, `distance_m`) en de keypad kende ze al,
maar er was geen veld om ze in te tikken.

Nu bepaalt de categorie de kolommen: alles wat je in reps telt krijgt gewicht
en reps, iets op tijd krijgt TIJD, cardio krijgt AFSTAND en TIJD.

Gewicht hangt bewust aan `hasReps` en niet aan `hasWeight`. Op papier heeft een
lichaamsgewichtoefening geen gewicht, maar in de praktijk hang je een riem aan
een dip en een schijf op een push-up, en dat loggen mensen. Die kolom weghalen
zou 205 oefeningen iets afnemen dat vandaag werkt. Waar gewicht écht niets
betekent is het werk op tijd en op afstand - precies de categorieën die om iets
anders vragen.

Een kolom blijft ook staan zodra één set er al een waarde in heeft. Sessies van
vóór deze verandering zetten gewichten op van alles; die kolom verbergen zou
het getal onzichtbaar maken terwijl het in de database blijft staan, zonder
manier om het te corrigeren.

## 56. Een set wegvegen verwijdert meteen

Er heeft kort een undo-venster van vijf seconden op gezeten. Dat is er op
verzoek weer uit: een set terugzetten is één druk op "Set toevoegen", dus de
balk onderaan het scherm koste meer aandacht dan hij waard was.

Voor een sessie in je geschiedenis blijft de undo wél staan. Daar is het
verschil groot: een weggegooide workout is een uur werk en tientallen rijen,
een set is één regel.

## 57. Een houding wordt in seconden gelogd, niet in reps

De plank stond in de catalogus als lichaamsgewichtoefening en vroeg dus om
kilo's en herhalingen. Een plank heeft geen herhalingen.

De bron (free-exercise-db) markeert zulke oefeningen met `force: static`. Die
worden nu allemaal `duration`. Het raakt tien oefeningen: plank, side bridge,
de twee isometrische nekoefeningen, isometric chest squeezes, plate pinch,
standing olympic plate hand squeeze, crucifix, downward facing balance en prone
manual hamstring. De rest van de catalogus verandert geen letter, en de ids
blijven gelijk omdat ze uit een vaste namespace komen.

Bij drie ervan houd je ook gewicht vast (plate pinch, crucifix). Die krijgen nu
alleen een tijdkolom. Tijd is voor alledrie meer waar dan reps, maar
"gewicht én tijd" bestaat niet in het model; dat zou een vijfde categorie
vragen.

## 58. Een correctie aan de catalogus moet ook bestaande installaties bereiken

De catalogus wordt één keer geïmporteerd, bij de allereerste start, bewaakt
door `exercises_seeded`. Het asset repareren bereikt daardoor alleen nieuwe
installaties - iedereen die de app al had zou de plank in kilo's blijven
loggen.

`app_settings.seed_version` houdt daarom bij op welke bouw van de catalogus een
database staat. Staat hij achter, dan wordt bij het opstarten alléén het
*type* van catalogusoefeningen bijgewerkt. Zo smal gehouden met opzet: die ene
kolom is het enige dat ooit gecorrigeerd moest worden, en de pas kan zo geen
naam, uitleg, foto of zelfgemaakte oefening raken.

## 59. De tabbladen liggen naast elkaar, niet op elkaar

`StatefulShellRoute.indexedStack` zet een `IndexedStack` om de vier
taknavigators: eentje zichtbaar, drie achter een `Offstage`. Daar valt niet
tussen te vegen - je kan hoogstens een gebaar herkennen en dan springen, en dat
voelt als een schok.

De algemene `StatefulShellRoute` laat je die container zelf opmaken via
`navigatorContainerBuilder`. De vier takken liggen nu in een `PageView`, dus de
pagina volgt je vinger en valt op zijn plaats waar je loslaat. De router hoort
het pas als de pagina stil ligt: een veeg die je halverwege terugtrekt laat geen
spoor van takwissels achter.

Het loopt niet rond. Voorbij het laatste tabblad zit niets, en van het laatste
naar het eerste glijden zou aanvoelen als een fout.

Wat zelf zijwaarts scrollt - een grafiek, een rij chips, een sessie die je
wegveegt in je geschiedenis - pakt het gebaar eerst, omdat het dieper in de
boom zit. Die blijven werken zoals ze werkten.

## 60. Wat de pager loslaat, en wat hij vasthoudt

Twee dingen die ik gemeten heb in plaats van aangenomen, want ze bepalen of dit
een verbetering of een verslechtering is.

Een tabblad dat je verlaat verdwijnt uit de widgetboom - niet verstopt, weg. Ik
had er eerst een `TickerMode` omheen gezet om de animaties van verborgen
tabbladen stil te leggen, zoals de `IndexedStack` deed. Die laag deed niets:
wat er niet is, animeert ook niet. Eruit gehaald.

Je plek blijft wél bewaard. go_router bewaart de navigator van elke tak over
loslaten en weer oppakken heen, dus je scrollpositie en je half getypte notitie
staan er nog als je terugkomt. Dat had ik ook eerst zelf willen regelen met een
keep-alive; ook overbodig, en om het te bewijzen heb ik geteld hoe vaak een
tabblad opnieuw wordt opgebouwd. Eén keer.

Beide eigenschappen staan vast in `tab_pager_test.dart`, want ze leunen op
gedrag van go_router dat een volgende versie kan veranderen.

## 61. Een routine mag alleen mikken op wat je kan loggen

De routine-editor bood altijd gewicht en reps, ook voor een plank. De settabel
in je sessie volgt sinds versie 1.14 de oefening; de editor doet dat nu ook, met
letterlijk dezelfde regel - `setColumnsFor` staat op één plek en beide schermen
lezen eruit.

De kolom `target_duration_seconds` bestond al, werd al opgeslagen én al
gekopieerd naar je sessie. Alleen het invoerveld ontbrak. Er is nu ook een
`target_distance_m` bij gekomen, want zonder dat kon je voor cardio maar de helft
vastleggen.

Om die regel te kunnen delen leest hij niet langer een drift-rij maar vier losse
waarden. Een set in een sessie en een set in een sjabloon staan in verschillende
tabellen en betekenen hetzelfde; nu krijgen ze ook hetzelfde antwoord.

## 62. Je kan zelf zeggen hoe een oefening gedaan wordt

Bij de 876 oefeningen uit de catalogus stond geen manier om iets te wijzigen.
Toen de plank verkeerd getypeerd bleek kon de gebruiker niets: wachten tot ik
het asset repareerde én een correctiepas bouwde die bestaande databases
bereikt.

"Type wijzigen" staat nu in het menu van elke oefening, ook die uit de
catalogus. Er zullen meer van die gevallen zijn die ik niet ken, en dit is de
noodrem.

`exercises.category_overridden` onthoudt dat de keuze van jou was. De
cataloguscorrectie slaat zo'n oefening over - anders zou de volgende correctie
jouw keuze stilletjes terugdraaien, wat erger is dan het probleem dat de
correctie oplost.

## 63. Het workoutscherm luistert nu ook naar de oefeningentabel

Gevonden door de test die het typewijzigen moest bewijzen: hij faalde, en
terecht. De stream achter de lopende sessie keek alleen naar `workouts`,
`workout_exercises` en `workout_sets`. Het type van de oefening zelf staat in
`exercises`, en dat bepaalt sinds 1.14 welke kolommen de settabel toont.

Zonder deze regel kwam een typewijziging pas door bij de eerstvolgende
schrijfactie op een van de andere drie tabellen - dus meestal pas nadat je iets
anders had aangeraakt. Precies het soort bug dat je niet vindt door te kijken.

## 64. Zoeken vindt ook het materiaal en het type

Typ "barbell" en je krijgt alles wat je met een halterstang doet, niet alleen
wat het woord toevallig in zijn naam heeft.

De term wordt tegen drie dingen gehouden: de naam, het opgeslagen materiaal
(Nederlands: "halterstang", "kabel") en het type (Engels opgeslagen: `barbell`,
`cable`, `duration`). Dat laatste ook tegen het Nederlandse label dat de
filterchips tonen, zodat "tijd" de oefeningen op tijd vindt.

Twee namen voor hetzelfde is hier geen slordigheid maar de reden dat het werkt:
de gebruiker weet niet of hij "barbell" of "halterstang" moet typen, en met
allebei de kanten erin hoeft hij dat ook niet te weten.

De filterchips blijven bestaan. Zoeken is voor als je weet wat je zoekt;
filteren is voor als je aan het rondkijken bent.

## 65. Een snelle blik terwijl je een routine bouwt

Bij het kiezen van oefeningen kon je alleen aan- of afvinken. Welke van de vier
"row"-varianten je voor je had, zei de naam niet.

Elke rij heeft in de kiezer nu een ⓘ-knop: naam, bewegende afbeelding,
spiergroepen en uitvoering, in een blad over de lijst heen. Geen records, geen
grafieken, geen geschiedenis - je bent aan het kiezen, niet aan het studeren,
en alles meer is weer een scherm om van terug te komen.

De vraag was om op de *naam* te kunnen drukken. Dat heb ik niet gedaan, en dat
is een afweging waard: de naam is precies wat je aantikt als je een oefening
wíl kiezen. Dan zou de meest voorkomende handeling de zeldzame openen. Een
eigen knop is ondubbelzinnig en zichtbaar, en de rij blijft doen wat hij deed.

In de bibliotheek zelf staat de knop er niet. Daar is de volledige
oefeningpagina al één tik weg, en een tweede ingang zou alleen in de weg zitten.

## 66. Corrigeren vraagt wat de oefening kent

De bewerkdialoog in je geschiedenis vroeg altijd om gewicht en reps, wat de
oefening ook was. Voor een plank betekende dat: je kon de tijd - het enige
waarin hij gemeten wordt - helemaal niet corrigeren, en typte je toch iets in
die twee vragen, dan verdween de gelogde tijd achter een gewicht dat niets
betekent.

De oorzaak was van mezelf. In 1.14 heb ik het *loggen* per oefeningtype gemaakt
en het *corrigeren* laten staan. De dialoog loopt nu langs dezelfde
`setColumnsFor`-kolommen als de settabel.

Twee dingen die daarbij horen: `HistoryActions.updateSet` neemt nu per veld een
`Value`, zodat een veld dat niet gevraagd werd ook niet geschreven wordt. En
halverwege afbreken laat de hele set ongemoeid - een half doorgevoerde
correctie is erger dan geen.

## 67. Tijd en afstand tellen mee

Een plank loggen kon sinds 1.14, maar liep dood: geen record, geen lijn, niets
om te verslaan. Er zijn twee recordsoorten bij: **langste tijd** en **verste
afstand**.

Welke een set kan zetten hangt af van wat erin staat, niet van hoe de oefening
heet. Een tijd geeft een langste hold. Een afstand geeft een verste afstand -
en dan telt de tijd níét mee, want dezelfde afstand trager lopen is geen betere
loop. Een gewichtshold (plate pinch) zet allebei: het gewicht én de tijd.

De grafieken volgen nu de oefening, net als de settabel. Een plank krijgt één
lijn (langste tijd), cardio krijgt afstand en tijd, en alles wat je tilt houdt
de vier die het had. Vier lege grafieken tonen is erger dan er geen aanbieden:
je kan er niet aan zien of "geen data" betekent dat je het nog niet deed of dat
het niet bestaat voor deze oefening.

De vier `switch`-en die een recordwaarde opmaken waren exhaustief zonder
`default`. Daardoor wees de compiler precies de vier plekken aan die de nieuwe
soorten moesten leren opmaken, in plaats van dat ze stilletjes als kilo's op
het scherm waren gekomen.

## 68. Een ster bepaalt wat op je startscherm komt

Hou het app-icoon ingedrukt en je meest gedane routines staan er, klaar om te
starten. Welke dat zijn kies je niet apart: je zet een ster op de routines die
je echt doet, en het toestel neemt daaruit de drie die je het vaakst hebt
gedaan.

Dat aantal is Android, niet een keuze van mij: drie snelkoppelingen zijn
gegarandeerd, meer mag op papier en verdwijnt in de praktijk. Sterren mag je er
zoveel zetten als je wil; de volgorde erbinnen is het aantal sessies dat je
vanuit die routine hebt afgerond. Dat is de eerlijke maat voor "mijn gewone
workout" en de app heeft hem al, zonder ernaar te vragen. Gelijkspel gaat naar
de laatst gedane.

Een lopende sessie telt niet mee - die heb je nog niet gedaan.

## 69. Een tik op een snelkoppeling wacht netjes

Android geeft de tik door voordat de database open is, soms voordat je je
pincode hebt ingetikt. Hij wordt dus alleen genoteerd en pas uitgevoerd zodra
er iets is om mee uit te voeren.

Twee dingen die hij nooit doet. Een lopende sessie wordt niet weggegooid: je
komt in die sessie terecht, want dat is vrijwel zeker wat je bedoelde. En een
routine die je gesterd en daarna verwijderd hebt doet stilletjes niets - een
foutmelding over een snelkoppeling is erger dan er geen te krijgen.

De platformlaag vangt alleen `MissingPluginException` en `PlatformException`:
geen kanaal (een testmachine) en een launcher die weigert. Alles daarbuiten is
een fout van mij en komt gewoon naar boven.

## 70. De navigatiebalk beweegt mee met je vinger

De balk las tot nu toe de router, en die hoort het pas als de pagina geland is.
Je sleepte dus een tabblad in beeld terwijl de markering achterbleef, en dan
sprong hij.

Hij leest nu de positie van de pager: een breuk, waar 1,5 halverwege het tweede
en het derde tabblad is. Halverwege gaat de markering over, en trek je terug
voordat je daar bent dan is hij nooit verschoven.

Het is de markering die verspringt, niet die meeglijdt. Meeglijden vraagt een
eigen indicator in plaats van Material's `NavigationBar`, en dat is veel werk
voor een paar pixels. Tikken verandert niet: de positie springt, en de balk
speelt zijn eigen korte animatie af zoals altijd.

Die breuk staat bewust buiten de routerstate: hij verandert elk frame van een
sleepbeweging, en verder mag daar niets voor herbouwen.

## 71. De snelle blik hoort ook in de sessie

Het ⓘ-blad met de bewegende afbeelding en de uitvoering bestond alleen in de
oefeningkiezer. Tikte je tijdens een workout op de naam van een oefening, dan
kreeg je de volledige oefeningpagina: vier tabbladen met records, grafieken en
geschiedenis, en dan de weg terug zoeken.

Midden in een set wil je de foto en de uitvoering, niet je 1RM-verloop. Diezelfde
blad opent nu over de sessie heen. Onderin staat één regel naar de volledige
pagina voor wanneer je die wél wil - in de kiezer staat die er bewust niet,
want daar zou weglopen je selectie kosten.

## 72. De VORIGE-kolom doet nu iets

Hij stond er alleen maar te staan. Je las 80 kg × 8, en typte die 80 over om er
82,5 van te maken - terwijl het getal voor je neus stond.

Aantikken vult de rij. Geen knop: het blijft gewone tekst, want de kolom is in
de eerste plaats om naar te kíjken en een knop zou dat drukker maken dan nodig.
Aantikken vult alleen in; afvinken doe je zelf, want meestal wil je het getal
eerst nog bijstellen.

Alleen de kolommen die de oefening toont worden geschreven. Een verborgen
waarde overzetten zou erger zijn dan nutteloos: een opgeslagen gewicht laat de
gewichtskolom verschijnen, dus een vergeten kilogram op een plank zou die plank
een kolom geven die er niet hoort.

Is er niets te halen - geen vorige sessie, of een set die je toen oversloeg -
dan is er ook niets aan te tikken. Een tik die niets doet is erger dan geen
tik.

## 73. Terug met de keypad open sluit de keypad

De Android-terugknop en het terugveeggebaar liepen met de keypad in beeld
rechtstreeks de lopende sessie uit. Dat is ver van wat er gevraagd werd, en
makkelijk per ongeluk te doen terwijl je aan het loggen bent.

De keypad is het ding dat vóór je staat, dus terug betekent: leg dat weg. Een
tweede keer terug doet weer wat het altijd deed.

Geen extra sluitknop erbij. Het blauwe vinkje rechtsonder sluit de keypad al -
de waarden worden bij elke toets al weggeschreven, dus dat vinkje is niets
anders dan "klaar". Een derde manier zou de vraag "wat doet welke knop dan"
alleen maar oproepen.

## 74. De keypad komt op en gaat weer onder

Hij verscheen en verdween in één frame. Nu schuift hij op en neer, met een
sleepgreep bovenaan zoals elk ander blad in de app - en een veeg omlaag legt
hem weg, zonder dat je een klein knopje in de hoek hoeft te raken.

Niet de hoogte alleen en niet de positie alleen: allebei. De rusttimerbalk die
de keypad vervangt is veel lager, dus zonder de hoogte mee te animeren springt
het scherm op het moment dat de beweging begint - en dan is de animatie erger
dan geen.

De `AnimatedSwitcher` toont alleen het paneel dat aankomt. Ze overlappen laten
zou de doos voor de duur van de beweging op de hoogte van de langste zetten, en
dat is precies de sprong die we wilden wegwerken.

De veeg werkt alleen naar beneden. Omhoog vegen zou hier niets kunnen
betekenen - er is geen groter toetsenblok om uit te trekken - en er toch iets
mee doen voelt als een misser.

Wat de keypad níét wordt, is een echt `showModalBottomSheet`. Zo'n blad dimt
wat erachter ligt en vangt alle tikken op, terwijl je juist blijft tikken op de
setrijen erachter om van veld te wisselen. Hij ziet eruit als een blad en
beweegt als een blad, maar hij blokkeert niets.

## 75. Schermen met een pijltje omlaag komen ook van onderaf

De lopende sessie en de rusttimer sluit je met een pijltje omlaag in de hoek,
niet met een terugpijl. Ze gedragen zich als iets dat je over de app heen
trekt, dus bewegen ze nu ook zo.

De standaardovergang van Android is een zoom, bedoeld voor pagina's waar je
naartoe navigeert. Tegenover een pijltje-omlaag leest die als helemaal geen
animatie - wat precies de melding was.

## 76. De blauwe balk komt laat en gaat vroeg

Een sessie starten duwt haar eigen scherm omhoog over de schil. De blauwe balk
verscheen precies op dat moment, onder dat scherm - en omdat het scherm van
onderaf komt, is de strook waar die balk staat als laatste bedekt. Je zag hem
dus in beeld ploffen in de kier die er nog was.

Nu wacht hij tot dat scherm boven is. Tegen die tijd kan niemand hem zien
aankomen.

Stoppen is precies andersom: de balk gaat meteen, vóór het scherm wegzakt, dus
de strook die daaronder tevoorschijn komt toont nooit nog een balk voor een
sessie die er niet meer is.

Twee gevallen die het in de gaten hield. Gooi je de sessie weg tijdens dat
wachten, dan gaat de aankomst mee weg - anders zou er 260 ms later een balk
verschijnen voor iets dat al weg was. En de eerste waarde die de stream ooit
geeft is geen aankomst maar gewoon wat al waar was: open je de app op een
lopende sessie, dan staat de balk er direct.

De duur staat op één plek. De schil moet weten hoe lang dat scherm erover
doet, dus `kSheetRise` woont bij de paginaovergang en wordt daar gelezen - twee
losse getallen die toevallig gelijk moeten zijn, is een fout die pas opvalt als
iemand er één verandert.

## 77. Weggaan gaat eerst, opruimen daarna

Een sessie weggooien wachtte op de database en navigeerde daarna pas. Tussen
het sluiten van de bevestigingsdialoog en het bewegen van de pagina zat dus een
pauze van onbekende lengte - twee animaties met een gat ertussen, en dat is wat
als hakkelen leest. Het pijltje in de hoek had dat nooit, want daar gebeurt
niets in de database.

Nu vertrekt de pagina meteen en wordt er tijdens het wegschuiven opgeruimd. De
controller leeft langer dan het scherm, dus het verwijderen loopt netjes door
nadat het scherm weg is.

Daarmee wordt wél iets anders waar: de sessie verdwijnt uit de provider terwijl
het scherm nog in beeld schuift. De vertrekkende pagina bouwt dan opnieuw op en
zou "Geen lopende workout" tonen - een flits van het verkeerde ding, precies
waar je naar kijkt. Daarom houdt het scherm vast hoe de sessie er het laatst
uitzag zolang het aan het vertrekken is.

Die flits kostte moeite om vast te leggen. De eerste test slaagde ook zónder de
bewaking, omdat de pagina in die test geen tijd nodig had om te vertrekken en
het venster er dus niet was. Met een echte vertrekanimatie in de test faalt hij
op frame 0. Een test die niet kan falen bewijst niets, en deze bewees eerst
niets.

## 78. De samenvatting komt op dezelfde manier binnen

De sessie kwam van onderaf; de samenvatting nam haar plaats in met de zoom van
Android. Twee verschillende bewegingen in één stap, en de tweede begint voordat
de eerste is uitgewerkt. Nu rijst de samenvatting net zo.

## 79. Een pijltje naar rechts opent iets dat van rechts komt

Rijen die eindigen in een chevron - een routine, een oefening in de catalogus,
een sessie in je geschiedenis, een instelling - openen nu iets dat van rechts
binnenschuift, met de lijst die er een stukje onder wegschuift. Terug is
hetzelfde andersom.

De standaard van Android is een zoom. Die zegt niets over richting, en naast
een pijltje dat wél een richting aanwijst betekent dat pijltje dan niets meer.

Op één plek geregeld, in het thema, niet per route. Elke lijst in de app is
hetzelfde gebaar; lieten we elke route het zelf beslissen, dan lopen ze uit
elkaar zodra er één bijkomt. De schermen die van onderaf komen dragen hun eigen
pagina en blijven daarbuiten - die beweging betekent iets anders en moet anders
blijven.

Wat dit niet meebrengt is het terugveeggebaar vanaf de rand. Dat zit aan
`CupertinoPageRoute` vast, niet aan de animatie, en de rest van de app is
Material. De beweging alleen is wat gevraagd werd.

## 80. Elke route zegt zelf welke pagina hij gebruikt

Hier lag de echte oorzaak, en hij was groter dan de animatie waarvoor ik hem
zocht.

go_router leidt af of dit een Material- of een Cupertino-app is door de
widgetboom omhoog te kijken, en onthoudt wat het de eerste keer vindt. Hier
landt die gok op "geen van beide", en dan valt hij terug op een pagina **zonder
enige overgang** - voor de rest van de looptijd van de app. Elk scherm in
FitLog verscheen en verdween dus ogenblikkelijk.

Dat verklaart met terugwerkende kracht een eerdere melding: dat het pijltje
omlaag op de lopende sessie "meteen terug gaat zonder animatie of niets". Dat
was letterlijk waar. De schermen die ik daarna een eigen `CustomTransitionPage`
gaf bewogen wél, en dat maakte het verschil des te zichtbaarder.

Alle 27 gewone routes noemen nu hun eigen `MaterialPage`, met dezelfde velden
die go_router zelf invulde - paginasleutel, naam, herstel-id - zodat er niets
verandert behalve dat de gok weg is.

Een test leest `router.dart` en faalt zodra er weer een route in staat die het
aan de gok overlaat. Dat is de enige manier waarop dit terugkomt, en een
animatie die er niet is valt bij het lezen van code niet op.

## 81. De paginahelpers staan apart van de routetabel

`appPage` en `risingPage` wonen in `routing/pages.dart`, niet tussen de routes.
De schil leest `kSheetRise` daar ook uit. Een bestand dat alleen zegt "zo zien
pagina's eruit en zo bewegen ze" is makkelijker te controleren dan hetzelfde
verstopt boven een tabel van dertig routes.

## 82. De knop moet er al zijn om in de andere te kunnen veranderen

Het tabblad Trainen heeft "Routine toevoegen", een routine heeft "Start
workout", allebei zwevend in dezelfde hoek. Flutter laat de ene dan in de
andere overvloeien als je ertussen beweegt.

Dat lukt alleen als ze allebei bestaan op het moment dat de beweging begint. De
startknop wachtte tot de routine uit de database gelezen was, en tegen die tijd
had de binnenkomende pagina de andere knop al bedekt. Terugkomen zag er altijd
goed uit, want dan waren ze er allebei wel.

Hij staat er nu vanaf het eerste frame, ook terwijl er nog geladen wordt.
Starten heeft niets nodig behalve het id dat het scherm al had, dus vroeg tonen
belooft niets wat hij niet kan. Alleen als de routine er echt niet is - verwijderd,
of een fout - blijft hij weg, want dan valt er niets te starten.

De test moest het laadmoment vasthouden met een stream die nooit iets geeft. In
een test antwoordt de database sneller dan de eerste assertie, en de eerste
versie van de test slaagde daardoor ook met de fout er nog in.

## 83. Een hele oefening in één keer overslaan

Vier sets overslaan was vier keer dubbeltikken. Er staat nu "Oefening
overslaan" in het ⋮-menu, en als alles al overgeslagen is heet dezelfde regel
"Oefening toch doen".

Alleen de sets die nog openstaan bewegen mee. Een set die je al afgevinkt hebt
heb je gedaan, en de oefening achteraf overslaan maakt dat niet ongedaan.

De actie geeft terug hoeveel sets er bewogen. Was er niets te doen, dan zegt de
app ook niets - een bevestiging voor iets dat niet gebeurde is erger dan stilte.

## 84. De schijvenberekening zit waar je staat

Hij stond drie tikken ver in het ⋮-menu en ráádde je doelgewicht uit de
zwaarste set van de oefening. Op het moment dat je hem nodig hebt sta je met de
keypad open op een gewichtsveld, en dan weet de app precies welk gewicht je
bedoelt.

Er staat nu een knopje in de keypad, naast het wisknopje, dat het blad opent op
het getal dat je net getikt hebt. Alleen bij halterstang-oefeningen: bij
dumbbells, machines en kabels trekt de berekening een stanggewicht af dat er
niet is, en dan belooft de knop iets wat hij niet waarmaakt.

Het oude menu-item blijft staan voor wie er al aan gewend is.

## 85. RPE is een keuze, en vervangt de sessiebeoordeling

RPE lag half in de app: de kolom in de database, de keypadmodus, het
wegschrijven - alleen geen veld om hem in te tikken. Hij staat nu achter een
schakelaar in de workout-voorkeuren, uit als standaard. Het is een extra getal
per set en niet iedereen wil alles scoren.

Aan gezet verschijnt er een RPE-kolom, achteraan: het is een aantekening over
de set, niet een van de getallen die de set maken. Een set die er al een draagt
houdt de kolom ook als je de schakelaar weer uitzet, anders staat het getal
ergens waar je het niet kan zien of verbeteren.

Wat het doet met de hersteltijd:

Per spiergroep wordt het gemiddelde genomen van de sets die haar belastten,
**gewogen naar die belasting**. Een zware set op 9 zegt meer over wat de spier
doorstond dan een lichte op 6. Sets zonder score tellen niet mee in plaats van
als nul: de helft scoren middelt die helft.

RPE 8 is een gewone zware dag en verandert niets. Elk punt erboven of eronder
verschuift de schatting met 5%. Alles op 10 rekt hem dus met een tiende - zo'n
drie uur op een beendag. Bewust klein: een RPE is één indruk van één set,
gegeven terwijl je buiten adem bent. Dat verdient een duwtje, geen oordeel.

En het **vervangt** de beoordeling die je na de sessie geeft, in plaats van er
bovenop te komen. Allebei beantwoorden ze dezelfde vraag. Ze vermenigvuldigen
zou dezelfde indruk twee keer tellen; de RPE wint waar hij er is, want die is
per set en per spier, terwijl de sessiebeoordeling een hele avond dekt waarin
je benen zwaar waren en je armen een bijzaak.

## 86. RPE wordt gekozen, niet getikt

De invoer was een kaal cijferblok met het label "RPE": een getal op een schaal
die je nooit is uitgelegd. Dat is de slechtst denkbare invoer voor het cijfer
waar alle afgeleide berekeningen op leunen.

De vraag is nu "hoeveel had je er nog gekund?" met vijf antwoorden. Dat is iets
wat je telde terwijl je bezig was; "hoe zwaar voelde dat" is dat niet. Wat er
opgeslagen wordt is nog steeds de RPE, dus niets stroomafwaarts hoeft te weten
dat de vraag andersom gesteld werd.

Alles op of onder 6 is bewust één keuze. Het verschil tussen vier en zes reps
in reserve kan niemand inschatten; die twee apart aanbieden verzint data.

De bijschriften gaan over inspanning en noemen nooit "zwaar" of "pijnlijk".
Mensen halen die twee al door elkaar, en een label dat over zwaar spreekt
nodigt uit om een zere elleboog te scoren.

Eén ding dat de "volgende"-toets nu overslaat: RPE. Doorlopen naar een veld dat
een blad opent in plaats van cijfers aanneemt, is halverwege een rij van modus
wisselen.

## 87. Een 1RM uit hoe de set voelde

`estimatedOneRm` gebruikt Epley en gaat ervan uit dat élke set tot falen ging.
Bijna geen enkele set doet dat, dus 100 kg voor 5 levert hetzelfde getal of het
nu comfortabel was of je laatste rep. Dat is de reden dat die lijn heen en weer
springt.

`lib/core/calc/rpe.dart` leest in plaats daarvan een percentage van je maximum
af uit de tabel van Tuchscherer. Als aparte grafieklijn, niet als vervanging:
je hele bestaande geschiedenis heeft geen RPE, en aangepaste naast
onaangepaste waarden in één lijn is gewoon fout. Ook bewust geen recordsoort -
records zijn permanent en je eerste weken RPE zijn ongeijkt.

Wat er buiten blijft, en waarom niet geklampt wordt: reps boven 12 en RPE onder
6 vallen buiten de tabel. Daar de dichtstbijzijnde waarde pakken zou
zelfverzekerd antwoorden waar de tabel niets te zeggen heeft. Dus geen
schatting. Ook buiten: eenarmige sets, om dezelfde reden als bij de records, en
lichaamsgewichtoefeningen, die geen absolute belasting hebben om een percentage
van te nemen.

Per sessie een **gewogen gemiddelde** van de bruikbare sets, niet de beste.
Bij Epley zegt alleen de zwaarste set iets - een makkelijke set draagt geen
informatie over een maximum. Hier is elke gescoorde set al een schatting van
hetzelfde getal, dus luister je naar alle, en naar de betrouwbaarste het meest.
Sets ver van falen en lange sets wegen minder, want daar schat men slechter.

De lijn wordt pas aangeboden als er iets te tekenen valt. Vier lege grafieken
tonen is erger dan er geen aanbieden: aan een lege grafiek zie je niet of dat
"nog niet gedaan" of "bestaat niet" betekent.

## 88. Niet elke kolom is even breed

De RPE-kolom kreeg evenveel ruimte als KG en REPS, en die ruimte ging van de
VORIGE-kolom af - tot die "100 kg ..." toonde in plaats van wat je vorige keer
deed, het enige waar die kolom voor bestaat.

Een RPE is één of twee tekens en nooit meer; een gewicht kan er vier zijn. Dus
krijgt RPE een vaste 46 pixels en verdelen de andere de rest. Daarmee heeft
VORIGE met RPE aan ongeveer evenveel ruimte als zonder.

En de RPE-cel toont niets meer uit je vorige sessie. Dat grijze cijfer zag
eruit als een waarde die je zou overnemen door de set af te vinken - en
`completeSet` neemt gewicht, reps, tijd en afstand over, maar geen RPE. Precies
dezelfde leugen die de grijze gewichten ooit waren, voordat die wél gebruikt
gingen worden. Hoe zwaar een set voelde gaat bovendien over díe set, niet over
de vorige.

## 89. De overloopmenu's zijn kaarten geworden

Ze droegen als enige oppervlak nog de standaardstijl van Material: bijna
vierkant, getint in een kleur die verder nergens in de app voorkomt, en
uitgespreid alsof er een tablet onder lag.

Nu staan ze in het thema, één keer, met dezelfde rand en ronding als elke
andere verhoogde kaart. De regels zitten dichter op elkaar en hebben een
pictogram. Dat pictogram is geen versiering: tien regels die allemaal met een
werkwoord beginnen lees je woord voor woord, een kolom pictogrammen lees je in
één blik.

Verwijderen staat overal onder een scheidingslijn en in rood - het is de enige
regel in die menu's die je niet zomaar ongedaan maakt.

## 90. Twee keer dezelfde vraag stellen en er één gebruiken

Zet je RPE aan, dan vervalt "Hoe zwaar was het?" in de samenvatting.

Allebei vragen ze hetzelfde, en de herstelschatting luistert naar het cijfer
per set: in `lib/core/calc/recovery.dart` vervángt een RPE die beoordeling in
plaats van er bovenop te komen. Ze allebei blijven vragen betekent dus twee
keer vragen en er één gebruiken.

## 91. De app wist niet wat "vandaag" was

Bovenaan het startscherm stond "Workout van vandaag" boven de routine die je
het langst niet gedaan had. Dat is geen dagplanning, dat is een sortering - de
app had geen enkele manier om te weten dat jij op maandag borst doet.

Nu draagt elke routine zelf de dagen waarop ze staat, als zeven bits in
`routines.scheduled_days` (schema v16). Geen eigen tabel: zeven vaste waarden
zijn geen relatie, elke routine die haar eigen dagen draagt betekent dat één
dag vanzelf meerdere routines kan dragen, en één routine kan op meerdere dagen
staan.

Bewust géén veld op `RoutineDraft`. De editor schrijft de hele routine opnieuw,
dus een planning die in de draft zit zou verdwijnen zodra je een oefening
wijzigt. En een routine die je via QR van iemand krijgt hoort niet met diens
maandag aan te komen. Het is een eigen schrijfactie, net als de ster.

## 92. De ladder onder de kaart van vandaag

`buildTodayPlan` leest vijf sporten van boven naar beneden en stopt bij de
eerste die iets te zeggen heeft: wat vandaag gepland staat, anders "rustdag"
als er wél een schema is, anders je favorieten, anders de routine die je het
langst hebt laten liggen.

Die laatste sport is er met opzet. Zonder die zou iemand met routines maar
zonder sterren en zonder schema van een gevulde kaart naar een lege gaan - het
gedrag dat de app altijd had, weggehaald door een functie die alleen maar iets
toevoegde. Elke sport heeft een eigen kop, zodat de kaart nooit meer beweert
dan ze weet.

Een rustdag krijgt niets aangeboden. Een rustdag ís een antwoord, en er alsnog
een workout op duwen maakt het plan dat je zelf maakte ongedaan. Wat er wel
staat is wanneer de volgende dag is, plus een knop voor als je toch wil.

## 93. Een trainingsdag begint om vier uur, niet om middernacht

De kalender slaat om om twaalf uur; een trainingsdag niet. Wie om half één
's nachts nog in de sportschool staat bedoelt de sessie van vrijdag, en de app
was het daar al mee eens: de begroeting zegt tot zes uur "Goedenacht".

`kDayStartHour` staat op 4. Laat genoeg voor de late avond, vroeg genoeg dat
niemand er overheen traint. Het bepaalt welke dag van het schema gelezen wordt
én of een routine "vandaag al gedaan" is.

## 94. Het startscherm is een lijst geworden, geen vaste volgorde

De blokken op Start waren altijd al losse widgets; wat vastlag was de volgorde
waarin ze opgeschreven stonden. Die lijst zit nu in `app_settings.home_layout`
(schema v17), en daarmee kan iedereen zijn eigen eerste scherm hebben.

Alleen de begroeting en de back-upwaarschuwing staan vast, en die tweede is
daarmee naar boven verhuisd, direct onder de begroeting. Een waarschuwing die
je niet kunt uitzetten hoort een vaste plek te hebben, en als alles eronder kan
schuiven is halverwege geen plek meer.

Zet je alles uit, dan staat er geen leeg scherm maar één regel die zegt wat er
gebeurd is en waar je het terugdraait. De app die je keuze stilletjes overrulet
zou makkelijker zijn en minder eerlijk.

## 95. Verbergen is een naam op een lijst, geen afwezigheid

`home_layout` bewaart twee lijsten: `order` met alle blokken in jouw volgorde,
en `hidden` met wat uit staat.

Dat had korter gekund - alleen de zichtbare blokken opslaan - maar dan kan de
app niet zien of een blok uit staat of nog niet bestond toen je je scherm
indeelde. Een blok dat ik in een latere versie toevoeg zou dan onzichtbaar
blijven voor precies de mensen die ooit iets verzet hebben. Nu komt zo'n blok
achteraan en staat het aan, zonder migratie.

De hidden-blokken blijven ook op hun plek in `order` staan: zet je er een weer
aan, dan komt hij terug waar hij stond in plaats van onderaan.

Een waarde die stuk is levert de standaardindeling op, niet een uitzondering.
Het eerste scherm van de app is de slechtste plek om te falen.

## 96. Geen aparte instelling voor "schema of favorieten"

De vraag was: als ik én een weekschema én favorieten heb, wat komt er bovenaan?
Een schakelaar met drie standen zou dat oplossen, en zou daarna naast een
indeelbaar startscherm staan dat hetzelfde nog eens kan.

Dus is er geen schakelaar. "Favorieten" is gewoon een blok: zet je het aan, dan
staat het naast je planning; laat je het uit, dan zie je alleen je planning. Het
blok houdt zich stil wanneer "Vandaag" al op je favorieten is teruggevallen -
dezelfde drie routines twee keer is geen indeling die iemand kiest.

## 97. De PR-knop stond achter de data, en kon dus niet meevliegen

Een routine heeft "Start workout" en een oefening heeft "PR-poging", allebei
zwevend in dezelfde hoek, dus Flutter laat de ene in de andere overgaan als je
ertussen beweegt. Dat werkt alleen als beide er zijn op het moment dat de
beweging begint.

Op de oefeningpagina zat de knop binnen `exercise.when(data: ...)`, dus de
aankomende pagina landde zónder knop en die verscheen een frame later. Precies
dezelfde fout als op de routinepagina (beslissing over `routine_fab_test`), op
een andere plek.

Nu staat de hele Scaffold buiten `when` en is alleen de body nog afhankelijk
van de data. Zolang de oefening nog gelezen wordt is de knop er wel maar niet
aantikbaar: er valt nog niets aan te vallen. Is de oefening er niet meer, dan
is de knop er ook niet - er valt geen record te vestigen op iets dat niet
bestaat.

## 98. De dropdown bij een nieuwe meting is een sheet geworden

Bij een nieuwe meting koos je het type via een `DropdownButtonFormField`: een
grijze plaat met twaalf namen over de pagina, in een stijl die verder nergens
in de app voorkomt. Hij stond bovendien pal boven "Waarde" en "Datum", die
allebei wél een sheet openen als je erop tikt.

Nu is het hetzelfde veld met dezelfde sheet eronder, met de eenheid rechts op
elke regel - want de eenheid volgt je instellingen, en dezelfde meting is kg
voor de een en lb voor de ander.

Van type wisselen maakt het ingevulde getal leeg. 82 kg wordt geen 82 cm omdat
je van gedachten verandert over wat je aan het meten was.

Er staan er nog vijf elders: het type en de spiergroep van een eigen oefening,
je geslacht bij de eerste start, de map in de routine-editor, en de fotokiezer
bij het vergelijken. Die zijn hier bewust niet meegenomen - er is om deze
gevraagd - maar ze staan er nog, en dit is de plek waar dat opgeschreven
hoort. (Ze zijn intussen allemaal gedaan, zie 99 en 100.)

## 99. Een eigen oefening kiest nu met plaatjes

Categorie en primaire spiergroep waren de laatste twee dropdowns die je
tegenkomt als je iets nieuws maakt. Nu zijn het dezelfde velden met dezelfde
sheets als elders, via een gedeelde `PickerField` die ook de metingensheet
gebruikt - anders stonden er drie bijna-gelijke velden in drie bestanden.

Bij de categorie staat een pictogram. Material heeft precies één sportglyph en
dat is een dumbbell, dus de helft is geen portret van het materiaal maar zegt
wat het ding doet: iets dat je ondersteunt, een klok, een loper. De barbell
krijgt `linear_scale` - een staaf met gewicht erlangs, wat het dichtst in de
buurt komt.

Bij de spiergroep kan dat niet: die namen komen uit de catalogus, niet uit een
enum, dus er is geen tekening om naast te zetten. Wel heeft elke spier in deze
app al een kleur en twee letters - `MuscleAvatar`, te zien op elke oefeningrij.
Dezelfde markering in de kiezer betekent dat wat je kiest eruitziet als wat je
daarna overal terugziet.

## 100. En nu is er echt geen dropdown meer

De laatste drie: je geslacht bij de eerste start, de map in de routine-editor,
en de fotokiezer bij het vergelijken. Alle drie dezelfde `PickerField` met
dezelfde sheet eronder.

Twee dingen kwamen er anders uit dan de rest.

De map moest een wrapper terugkrijgen in plaats van een `String?`. "Geen map"
is een antwoord, de sheet wegklikken is dat niet, en allebei zijn ze null. Met
een kale `String?` kon de editor die twee niet uit elkaar houden en kon je een
routine nooit meer uit een map halen. De test daarvoor faalt ook echt als je
`pop()` in plaats van `pop((id: null))` schrijft.

De fotokiezer kreeg geen `PickerField` maar een compacte regel onder de foto -
een omkaderd formulierveld is te zwaar voor iets dat onder een afbeelding
hangt. In de sheet staat wel een miniatuur per regel. Een datum en een houding
vertellen je niet welke foto je gaat krijgen, en dat scherm bestaat om ernaar
te kijken.

Er staat nu ook een test die heel `lib/` afgaat op `DropdownButton`. Ze kwamen
één voor één terug en elke keer zag dat er los onschuldig uit; dit zegt het één
keer, voor alle schermen tegelijk - ook die waar je een hele flow voor moet
doorlopen om er te komen.

## 101. Op een foto tikken deed niets

Letterlijk niets. Alleen lang indrukken deed iets, en dat verwijderde hem. Een
raster van foto's waar je niet op kunt tikken is geen raster van foto's.

Een tik opent nu een sheet in de vorm van de oefeningvoorbeschouwing: de foto
op 42% van de schermhoogte, daaronder pose, datum, je notitie en de sessie
waar hij bij hoort. Een tik op de foto zelf gaat schermvullend, met knijpen om
in te zoomen, op zwart - een voortgangsfoto is grotendeels huid tegen een muur,
en het oppervlak van de app zit daar precies tussenin en laat allebei er
verkeerd uitzien.

De sheet leest de rij via `progressPhotoProvider` in plaats van hem doorgegeven
te krijgen. De bewerkpagina schrijft naar de database en deze sheet staat er op
dat moment nog onder.

## 102. Een foto bewaart nu ook wat je die dag deed

`note` bestond al als kolom maar was nergens in te vullen of te lezen. Nu wel,
samen met een koppeling naar een sessie: `progress_photos.workout_id`, schema
v18.

`ON DELETE SET NULL`, geen cascade. Je geschiedenis opruimen hoort je foto's
niet mee te nemen. De foto overleeft de sessie en vergeet alleen nog welke het
was. Er staat een test die faalt als iemand er ooit een cascade van maakt.

`updatePhoto` geeft alle vier de velden door bij elke aanroep, ook de lege. Met
een gedeeltelijke companion zouden "niet genoemd" en "leeggemaakt" hetzelfde
betekenen, en dan kon je een notitie nooit meer weghalen.

De sessies die de bewerkpagina aanbiedt komen van de dag zelf plus de dag
ervoor en erna. Je fotografeert jezelf voor of na het trainen, niet twee weken
later; een breder net zou vooral sessies aanbieden die niets met de foto te
maken hebben, en dat is erger dan er geen aanbieden.

## 103. Een maand was te grof

Vier foto's onder één kop "SEPTEMBER 2026", met de datum op elke tegel. Dat is
het raster dat vier keer hetzelfde zegt en je nog steeds laat uitzoeken welke
bij elkaar horen.

Nu is de maand de grote kop en de dag een regel daarboven: `zondag 13
september`. De datum is daarmee van de tegel verdwenen - de kop erboven zegt
het al, voor elke tegel eronder. Er staat nog wel "vandaag" of "3 dagen
geleden" naast de dag, maar alleen zolang dat iets toevoegt: verder terug valt
`relativeDay` terug op de datum, en de datum naast de datum zegt niets.

De tegel heeft er twee kleine tekens bij gekregen: een halter als er een sessie
aan hangt, een notitieblaadje als je iets geschreven hebt. Anders is wat je
opschreef onzichtbaar tot je hem opent.

## 104. Een voorkant tegen een achterkant is geen vergelijking

Het vergelijkscherm liet je elke twee foto's naast elkaar zetten. In de praktijk
leverde dat dit op: 7 september voorkant naast 7 september achterkant, met
"0 dagen ertussen" en "0 kg". De app hielp je daar actief bij.

De pose is nu de vergelijking, niet een van de twee helften. Bovenaan kies je
er een - met erachter hoeveel foto's je ervan hebt, zodat je vooraf ziet waar
iets te vergelijken valt - en daaronder kies je twee momenten van díe pose.
Standaard de oudste en de nieuwste, en het scherm opent op de pose waar je er
het meest van hebt. De pose staat daarmee niet meer onder beide foto's: de balk
erboven zegt het één keer en het is per definitie voor allebei hetzelfde.

Heb je van een pose minder dan twee foto's, dan zegt het scherm dat, met hoeveel
je er hebt. Een kapotte vergelijking aanbieden is slechter dan er geen
aanbieden.

Dat kost één ding: twee verschillende poses naast elkaar kan niet meer. Dat is
de bedoeling.

## 105. De posebalk liep van het scherm, en de foto's waren gesnoeid

Twee dingen die pas op een telefoon zichtbaar werden.

De drie posekeuzes stonden in een `Row` en die knipte de derde af tegen de
rechterrand. Nu is het een `Wrap`: past het niet, dan zakt er een naar de
volgende regel in plaats van te verdwijnen. Dat blijft ook kloppen bij een
grotere tekstgrootte, wat een `Row` nooit doet.

De foto's stonden op `BoxFit.cover`. Dat oogt netter en snijdt stilletjes de
zijkanten eraf - een halve telefoonbreedte is een smal raampje op een staande
foto, en sta je niet precies in het midden, dan vergelijk je twee muren. Nu is
het `contain`: de hele foto, kleiner. En een tik erop opent hem apart, waar wel
ruimte is.

## 106. Je kiest de foto's zelf

De posebalk is weg. Hij bestond om te voorkomen dat de app je een voorkant
tegen een achterkant liet zetten - maar dat probleem was dat de app die
combinatie *voorstelde*, niet dat je hem kon maken.

Nu ga je vanuit het raster in keuzestand: tegels krijgen een vinkje, onderaan
staat "Vergelijk (n)". Het begint niet leeg - de twee nieuwste van de pose waar
je er het meest van hebt staan al aan, precies de vergelijking die het scherm
vroeger voor je maakte. Alleen is het nu een startpunt in plaats van het enige
antwoord.

Kies je poses door elkaar, dan zegt het scherm dat bovenaan en verder niets.
Jouw vergelijking, jouw keuze.

Het maximum is vier. Daarboven is elke foto een postzegel en is het geen
vergelijking meer; dan kan je beter door het raster scrollen. Bij drie of vier
scrollt de rij zijwaarts in plaats van de breedte verder te delen.

Lang indrukken blijft verwijderen, ook al zit verwijderen nu ook in Bewerken.
Je hebt er spiergeheugen voor. Tijdens het kiezen doet het gebaar niets: één
vinkje naast een bevestiging om te verwijderen is te dichtbij.

De gekozen ids staan in het adres (`?fotos=...`), niet in een meegegeven
object. Android mag de app onder je vandaan opnieuw opbouwen; met een object
was de vergelijking dan weg.

## 107. Twee staande foto's naast elkaar blijven klein

Ook zonder bijsnijden. Daarom is er bij precies twee foto's een tweede
weergave: beide op volle breedte over elkaar, met een naad die je versleept.
Geen halvering en geen bijsnijden - maar het werkt alleen als de twee vanaf
ongeveer dezelfde plek genomen zijn, en dat kan de app niet weten. Dus is het
een knop en geen automatische keuze.

Bij drie of meer is er geen knop: een naad tussen drie foto's bestaat niet.

## 108. Het workoutscherm bouwde zichzelf te vaak opnieuw

Gemeten op het toestel, niet geraden: elke volledige build van dit scherm kost
17 tot 27 ms, en je budget is 16,7 ms per frame. Eén herbouw op het verkeerde
moment is genoeg om een animatie te laten haperen. Er waren er meer dan één.

**De vorige sessie.** `previousSets` en `previousNote` waren twee providers per
oefening per kant, en allebei deden ze `await ref.watch(activeWorkoutProvider
.future)` terwijl ze er alleen het id uit nodig hadden. Elke set die je afvinkte
draaide dus zes query's naar een sessie die onmogelijk veranderd kan zijn, en
elk antwoord bouwde het scherm opnieuw op.

Nu is het één `previousSession` voor de hele sessie, gesleuteld op welke
oefeningen erin zitten en hoe ze gedaan worden. Die bezetting is het enige dat
de geschiedenis kan veranderen: een oefening toevoegen moet haar verleden
meebrengen, en verder kan niets tijdens een sessie iets aan de vorige sessie
veranderen. Het is een string en geen lijst, want een lijst is nooit gelijk aan
de volgende lijst.

Gemeten effect: de builds bij het binnenkomen gingen van 14-31 ms naar 7-10 ms.

**De klok.** `Timer.periodic(1 seconde)` riep `setState(() {})` aan op het hele
scherm, en het enige dat veranderde was één regel tekst met de verstreken tijd.
Elke seconde werden dus alle zichtbare oefeningen en al hun setregels opnieuw
opgebouwd voor een klok - 17 tot 27 ms per seconde, de hele sessie lang, met
één kans op drie dat het midden in een paginaovergang valt. De klok heeft nu
haar eigen widget met haar eigen timer.

**Wat de kaarten niet meer doen.** Ze keken zelf naar vier tot vijf providers.
Nu krijgen ze alles doorgegeven. Een kaart die zelf kijkt is een kaart die op
haar eigen moment herbouwt, en er zijn er net zoveel als je oefeningen hebt.

## 109. Over meten

Twee instrumenten die ik onderweg heb weggegooid, opgeschreven zodat ik ze niet
opnieuw pak:

`dumpsys gfxinfo` en Choreographer meten de Android-viewpijplijn. Flutter tekent
naar zijn eigen Surface, dus die tellers rapporteren nul terwijl de app zichtbaar
hapert.

`debugPrint` is gesmoord: regels worden gebufferd en in bursts weggeschreven. De
duur die je zelf met een `Stopwatch` meet klopt, maar de tijdstempels in het
logboek zeggen niets over wanneer iets gebeurde. Ik heb daar een keer een
conclusie op gebaseerd die ik niet kon trekken. Wie het clusteren van gebeurte-
nissen wil meten moet ze in het proces verzamelen en in één keer wegschrijven.

## 110. Haperingen meet je op een toestel, niet in een widgettest

Er staat nu een `integration_test` die het workoutscherm op een emulator of
telefoon opent en telt hoeveel frames over hun budget gingen. Draaien:

```
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/workout_perf_test.dart -d <toestel> --profile
```

Waarom dit en niet iets eenvoudigers: een widgettest heeft geen rasterthread,
dus die kan per definitie niets over vloeiendheid zeggen. En de app echt
opstarten betekent door de onboarding heen, met een herstelzin die per
installatie verschilt - dus de test zet het scherm rechtstreeks neer met een
eigen database in het geheugen. Wat gemeten wordt is het scherm en zijn
overgang, niet het opstarten van de app.

Profielmodus is niet optioneel. Een debugbuild is niet AOT-gecompileerd en
bouwt widgets veelvouden trager; getallen daaruit zeggen niets.

Wat het opleverde, met een opwarmronde vooraf zodat eenmalige kosten er niet
doorheen lopen:

| oefeningen | frames te traag | ergste build |
|---|---|---|
| 4, koud   | 1 | 24,2 ms |
| 0, warm   | 0 |  3,4 ms |
| 1, warm   | 0 |  4,9 ms |
| 4, warm   | 1 |  9,2 ms |

Twee kosten die los van elkaar staan: een vaste koude start van ongeveer 24 ms
de allereerste keer dat het scherm getoond wordt, en daarbovenop zo'n 1,5 ms
per oefening. Op een telefoon is dat ruwweg het dubbele, wat overeenkomt met de
17 tot 27 ms die daar gemeten is.

## 111. Een dubbele layout die alleen een superset nodig had

Elke oefeningkaart zat in een `IntrinsicHeight`. Dat legt de hele inhoud van de
kaart twee keer door de layout - de kop, de notitie, elke setregel - en het was
er alleen voor het gekleurde streepje links van een superset, dat er bij de
meeste mensen nooit is.

Nu krijgt een kaart zonder streepje ook de `Row` niet meer. Dat moest samen: die
`Row` staat op `CrossAxisAlignment.stretch` en haalt zijn hoogte uit de
`IntrinsicHeight`. Alleen die laatste weghalen geeft een `Row` met onbegrensde
hoogte. In profielmodus staan asserties uit, dus dat leek in eerste instantie
een prachtige versnelling - het was een kapotte layout. De widgettest die erbij
hoort ving het meteen.

**Eerlijk over de winst: die heb ik niet kunnen meten.** Tien metingen met en
tien zonder, op de emulator, met vier oefeningen:

| | mediaan build | frames te traag |
|---|---|---|
| zonder | 9,0 ms | 1 van 108 |
| met    | 8,5 ms | 2 van 108 |

Dat valt binnen de ruis. De wijziging blijft omdat ze aantoonbaar minder werk
doet en het `IntrinsicHeight` nu staat waar het nodig is, niet omdat ze het
haperen oplost.

Wat op de emulator wél elke keer over het budget gaat is de allereerste keer dat
het scherm getoond wordt: 24 tot 27 ms build. Alles daarna is er ruim onder. Op
een telefoon is dat ruwweg het dubbele, en dat is precies één hapering per keer
dat je de app opent en je eerste workout start.

## 112. Gemeten op de telefoon zelf, en wat dat leerde

Hetzelfde harnas, ander toestel: `flutter drive ... -d <telefoon> --profile`.
Dat installeert tijdelijk een profielbuild over de release heen, wat alleen kan
als beide met dezelfde sleutel ondertekend zijn - anders weigert Android, en de
app verwijderen zou de database meenemen.

| oefeningen | frames te traag (van 12) | ergste build |
|---|---|---|
| 0 | 1 | 18,3 ms |
| 1 | 1 | 44,2 ms |
| 4 | 3 | 53,3 ms |
| 8 | 4 | 54,3 ms |

Drie tot vier van de twaalf frames van de overgang vallen weg. Dat is wat er te
zien is. De emulator liet daar één van de honderdacht zien: vijf keer sneller,
en dus geen vervanging voor de echte hardware.

De tijdlijn op de telefoon wijst niet naar onze widgets. Grootste posten:
afval ophalen (`ConcurrentMark` 68 ms, `Scavenge` 48 ms), Vulkan-pijplijnen
aanmaken (41 ms) en de glyph-atlas (23 ms) - dat laatste twee zijn eenmalige
grafische kosten. `ActiveWorkoutScreen` zelf staat op 12 ms over drie builds.

En de belangrijkste les: **de ruis is even groot als het signaal.** Drie
identieke metingen met één oefening gaven 39,5 / 18,4 / 32,9 ms. Op de emulator
was het niet beter. Een winst van vijf milliseconden is in deze opstelling niet
aan te tonen, hoe vaak je ook meet.

Dat sluit een hele aanpak uit: stukje bij beetje optimaliseren en per stap
meten of het hielp. Wat wel te bewijzen valt is een verandering die het werk
buiten de animatie legt in plaats van het goedkoper maakt - dan hoort het aantal
te trage frames tijdens de overgang naar nul te gaan, en dat is een verschil dat
boven de ruis uitkomt.

## 113. De lijst wacht tot de pagina stilstaat

Het bouwen van de oefeningenlijst kost op de telefoon 36 tot 44 ms, en een
frame is 16,7 ms. Gebeurt dat terwijl de pagina naar binnen schuift, dan gaan er
twee frames van de overgang verloren - elke keer opnieuw.

`_AfterTheSlide` wacht op `ModalRoute.of(context)?.animation` en bouwt de lijst
pas als die klaar is. Niets wordt goedkoper; het gebeurt alleen niet meer
terwijl er iets beweegt. De balken boven- en onderaan staan er vanaf het eerste
frame, alleen de lijst komt na.

Alleen voorwaarts. Dezelfde animatie loopt achteruit als je de pagina verlaat,
en de lijst dan leeghalen zou een flits van niets zijn. En zonder route - in een
widgettest, of ingebed in een ander scherm - is er geen animatie om op te
wachten en verschijnt de lijst meteen; wachten zou daar eeuwig duren.

Gemeten op de telefoon, vier herhalingen met vier oefeningen, alleen de frames
van de overgang zelf:

| | frames te traag | ergste build |
|---|---|---|
| zonder | 2, 2, 2, 2 | 35,8 / 40,8 / 44,4 / 38,0 ms |
| met    | 0, 0, 0, 0 |  7,6 /  9,5 / 12,0 /  6,3 ms |

Vier van de vier keer nul. Dit is precies het soort verschil dat wél boven de
ruis uitkomt, en het is waarom deze aanpak gekozen is boven het goedkoper maken
van de build: dat laatste bleek niet aantoonbaar (zie 111).

De prijs is zichtbaar: de oefeningen verschijnen een fractie na de rest van het
scherm.

## 114. Android maakte een back-up van de database naar Google

Het manifest zei niets over `android:allowBackup`, en dat staat standaard op
`true`. Android zette de hele app-map dus in het Google-account van de
gebruiker - inclusief de versleutelde database. De app belooft bij de eerste
start letterlijk: "Je gegevens blijven op dit toestel en worden nergens naartoe
gestuurd." Dat was niet waar.

Nu staat er `allowBackup="false"`, met `backup_rules.xml` voor Android 11 en
ouder en `data_extraction_rules.xml` voor nieuwere versies, allebei met alles
uitgesloten - ook overdracht naar een nieuw toestel.

Er is nog een tweede reden. De sleutel zit in de Android Keystore en gaat nooit
mee in een back-up. Een teruggezette database is dus per definitie niet te
openen, en dat is precies wat er gebeurde: na een herinstallatie zette Android
gegevens terug, de sleutel paste er niet bij, en de app bleef hangen op
`WrongDatabaseKeyException` met `hmac check failed for pgno=1` in het logboek.
Een back-up die niet te herstellen valt is alleen een kopie op een plek waar de
gebruiker hem niet wilde hebben.

## 115. Uit het foutscherm kwam je niet meer weg

Het scherm bood alleen "Opnieuw proberen". Een database waar de sleutel niet op
past gaat nooit open, hoe vaak je het ook vraagt, dus wie daar belandde zat er
voorgoed. De enige uitweg was de app verwijderen - wat alles weggooit, alleen
zonder het te zeggen.

Er staat nu "Opnieuw beginnen" naast, in rood, met dezelfde twee bevestigingen
als het wissen in de instellingen: eerst een vraag, dan het woord WISSEN
uittypen. Ook als opnieuw proberen niet eens aangeboden wordt, want juist dan is
er geen andere weg.

## 116. Spiergroepen en materiaal die de app niet kende

De kiezers boden alleen wat de meegeleverde catalogus toevallig bevatte:
`distinctPrimaryMuscles()` is een `SELECT DISTINCT` over de oefeningen. Een
spiergroep die nergens in voorkwam kon je dus niet kiezen, en eentje die je
zelf verzon bij een oefening verdween weer zodra die oefening gearchiveerd werd.

Nu is het de vereniging van twee bronnen: wat de catalogus gebruikt plus twee
kleine tabellen met wat je zelf toevoegt (schema v19). Die laatste blijven
bestaan zonder dat iets ze gebruikt - dat is precies waar ze voor zijn.

Weghalen mag alleen als niets het meer gebruikt. Een oefening die naar een naam
wijst die verder nergens bestaat is erger dan een lijst met één regel te veel.

Toevoegen kan ook vanuit de kiezer zelf, niet alleen via de instellingen: je
merkt dat er iets ontbreekt terwijl je de oefening aan het maken bent die het
nodig heeft.

## 117. Een eigen spiergroep is niet grijs

`AppColors.forMuscle` gaf alles wat niet in de vaste lijst stond dezelfde grijze
kleur - dezelfde die "geen spier" betekent. Met eigen spiergroepen erbij zouden
die allemaal op elkaar en op niets lijken.

De naam kiest nu zelf een kleur: een simpele som over de lettertekens, modulo
een palet. Dezelfde naam geeft overal en altijd dezelfde kleur.

Bewust niet `hashCode`: Dart belooft niet dat die tussen twee keer starten
hetzelfde is, en een spier die van kleur verschiet als je de app heropent is
slechter dan grijs.

Het palet is dat van de routines mín het grijs, want daar landen zou precies de
verwarring opleveren die dit moest oplossen.

Wat een eigen spiergroep niet krijgt: een plek op het lichaamsmodel, want dat
tekent vaste vormen. En de herstelschatting rekent met de standaardwaarde van
48 uur. Allebei staan ze in het scherm zelf, zodat je het weet voor je er een
toevoegt in plaats van erna.

## 118. Het startscherm indeel je op het startscherm

De indeling zat in een instellingenscherm: een lijst met schakelaars waar je de
tekst "Deze week" boven de tekst "Herstel" sleepte en pas daarna zag wat dat
opleverde. Je deelde iets in dat je niet kon zien.

Nu houd je een blok vast op Start zelf - hetzelfde gebaar als op je
telefoonstartscherm. De blokken gaan schuin staan, je sleept ze op hun plek en
je ziet het resultaat terwijl je bezig bent, want het zijn de echte blokken.

Twee maten: breed is de volle breedte, klein de helft, en twee kleine passen
naast elkaar. Tikken wisselt. Meer maten zouden op een telefoon nauwelijks van
elkaar te onderscheiden zijn, en elk blok moet elke maat kunnen tekenen.

Want dat is de andere helft: een klein blok is niet hetzelfde blok
uitgeknepen. "Deze week" laat breed drie cijfers zien en klein alleen je
volume; "Herstel" wordt "3 spieren herstellen"; bij "Volume" vallen de datums
onder de grafiek weg omdat die op halve breedte over elkaar zouden vallen.

De kop van een blok is verhuisd van een `SectionHeader` over de hele breedte
naar een regel binnen de kaart. Dat moest wel: twee blokken naast elkaar kunnen
hun naam niet boven zich delen.

Een blok dat je wegklikt heeft geen plek meer op het raster om het vandaan te
slepen, dus verborgen blokken wachten als chips bovenin, in de balk waar de
begroeting stond.

De opgeslagen indeling kreeg er één lijst bij: `small`. Een indeling van voor
de maten kent die sleutel niet en leest als alles breed - precies hoe het
scherm er stond. Niemands scherm verandert van vorm door een update.

## 119. Een kruisje dat buiten zijn blok hangt kan je niet aanraken

De wegklikknop stond op `top: -6, left: -6`, half buiten de kaart. Dat ziet er
goed uit en werkt niet: een `Stack` doet geen hit-test buiten zijn eigen grenzen,
dus de bovenste hoek van die knop was dood. De widgettest zag het meteen - een
tik die "miste" terwijl hij toevallig nog wel iets raakte - en nu staat het
kruisje binnen de kaart.

## 120. Het instellingenscherm voor de startpagina is weg

Er waren even twee manieren om de startpagina in te delen: het raster op de
startpagina zelf, en de oude lijst met schakelaars onder Instellingen. Die
lijst kon niet wat het raster wel kan (maten), en toonde nooit wat het scherm
ervan werd - precies de klacht die tot het raster leidde. Twee plekken met
verschillende mogelijkheden voor hetzelfde is erger dan één.

De rij *Instellingen → Startscherm* is gebleven, want zonder die rij moet je
weten dat lang indrukken bestaat. Hij brengt je nu naar het starttabblad in de
indeelstand. Dat gaat via een kleine provider (`homeArrangeRequest`) die het
tabblad afluistert: het tabblad staat al in de pager, dus het hoort het en zet
zichzelf aan. `Standaard` verhuisde mee naar de indeelbalk.

## 121. Een leeg blok krijgt geen plek op het raster

`Herstel`, `Records` en `Favorieten` tekenen niets als er nog niets is. In een
lijst viel dat niet op; in een `Wrap` wel, want een kind van nul hoog krijgt
nog altijd zijn rij en zijn tussenruimte. Op een verse installatie stond er
een gat tussen *Deze week* en *Volume*.

Of een blok gevuld is, is nu één provider (`homeBlockFilled`). Het raster
vraagt het voor het ruimte maakt, en het blok zelf vraagt het voor het tekent,
zodat de regel op één plek staat. In de indeelstand blijft elk blok staan - je
kan niets verslepen dat er niet is - met zijn naam en "Nog niets te tonen".

## 122. Het raster is een kolom met rijen, geen `Wrap`

Een `Wrap` zet twee halve blokken naast elkaar met hun bovenkanten gelijk en
hun onderkanten waar ze uitkomen. Dat is precies hoe je ziet dat iets een
lijst is die toevallig omslaat, en niet een raster. Nu bouwt het scherm de
rijen zelf - een breed blok krijgt een eigen rij, twee smalle delen er een -
en een rij met twee blokken staat in een `IntrinsicHeight`, zodat ze even hoog
zijn.

De breedtes komen daarmee uit `Expanded` in plaats van uit een berekening op
`MediaQuery`. Een half blok dat alleen in zijn rij staat blijft half: het
groeit niet stiekem de lege plek in.

## 123. Een eigen categorie leent een van de acht

Spiergroepen en materiaal zijn namen: je zet er een bij en er verandert verder
niets. Een categorie is dat niet. De acht ingebouwde zijn gedragingen - ze
bepalen welke kolommen een set heeft, welke records kunnen bestaan, en of de
schijvenberekening iets te zeggen heeft. Een categorie die de gebruiker
verzint kan onmogelijk een negende gedrag meebrengen.

Dus vraagt het toevoegen twee dingen: een naam, en welke van de acht ze
meerekent. In de database staat dat als `custom_categories(name, base)`, en op
de oefening blijft `category` de ingebouwde waarde terwijl de nieuwe kolom
`custom_category` de naam draagt. Alles wat over sets, records, delen en
matchen redeneert leest nog altijd `category` en merkt niets van dit hele
scherm. Alleen wat een label toont, toont de naam.

Filteren op een eigen categorie zoekt op die naam, niet op de basis: wie op
*Slee* filtert wil geen planken erbij. Filteren op *Tijd* geeft ze wel
allebei, want zo worden ze allebei gelogd.

Wat een routine deelt via QR draagt de ingebouwde categorie, niet de naam. Een
telefoon die *Slee* niet kent kan er ook niets mee; de oefening komt daar
binnen zoals ze gemeten wordt, en dat is het enige wat aan de overkant klopt.

Het scherm heet daarom niet langer "Eigen spieren en materiaal" maar "Eigen
keuzelijsten": het gaat over alles wat in een keuzelijst terechtkomt.

## 124. De app mag nu wél het internet op, en dat kost de belofte

FitLog kon niet online. Dat was geen instelling maar een eigenschap: de
release-build haalde de `INTERNET`-permissie uit het manifest, dus er viel
niets te versturen, ook niet per ongeluk.

De AI-coach breekt dat. Een Android-permissie wordt vastgelegd wanneer de app
gebouwd wordt, niet wanneer een gebruiker beslist dat hij een coach wil, dus
de permissie staat er voor iedereen — ook voor wie nooit een sleutel invult.
De harde garantie is weg en er is geen manier om ze te houden en de functie
te hebben.

Wat ervoor in de plaats komt is smaller en controleerbaar: precies één bestand
in `lib/` mag een HTTP-client importeren of `api.anthropic.com` noemen, en
`test/security/offline_test.dart` faalt zodra er een tweede bijkomt. De
sleutel van de gebruiker is de schakelaar: zonder sleutel wordt er geen client
gebouwd, bestaat het coach-blok op het startscherm niet, en gaat er geen byte
weg.

Twee schermen beloofden het oude verhaal letterlijk — de onboarding en het
Over-scherm. Die zijn herschreven vóór de permissie erin ging, niet erna. Een
app die op haar eigen beginscherm iets belooft dat niet meer waar is, is erger
dan een app zonder coach.

## 125. Wat de coach over je mag weten, vraagt hij zelf

De vraag was: sturen we een samenvatting van iemands training mee met elke
vraag? Dat geeft betere antwoorden en stuurt ook gegevens mee als de vraag
"hoeveel rust tussen sets" is.

Het is een tussenweg geworden. De coach krijgt niets mee; hij kan zeven
read-only opzoekingen doen (catalogus, laatste sessies, geschiedenis van één
oefening, records, routines, weekcijfers, lichaamsmetingen), elk met een
plafond op het aantal rijen. Alleen wat een vraag nodig heeft, vertrekt.

Elke opzoeking laat een zin Nederlands achter — "je laatste 5 sessies" — die
onder het antwoord staat én bij het bericht bewaard wordt. "Wat heeft dat ding
over mij gezien" is daarmee ook volgende maand nog te beantwoorden.

Datums gaan als dag de deur uit, nooit als tijdstip: het uur waarop iemand
traint zegt meer over die persoon dan over zijn training, en beantwoordt geen
enkele fitnessvraag.

De lus is begrensd: maximaal vier rondes opzoeken voor er geantwoord moet
worden, en maximaal twintig eerdere beurten die meegaan met een nieuwe vraag.
Allebei gaan ze over geld — het is de sleutel van de gebruiker.

## 126. De sleutel staat in de database, niet in de Keystore

De Keystore is de plek voor sleutels, maar deze sleutel is van Anthropic en
niet van het toestel: hij moet een herstel overleven, anders mag de gebruiker
hem gaan terughalen bij een dienst waar hij misschien niet meer bij kan. In de
versleutelde database staat hij achter dezelfde pincode als de rest, en hij
gaat mee in de back-up die de gebruiker zelf bewaart.

`setApiKey` is de enige plek die hem aanraakt, en de fouten van de client
gaan door een redactor: een API die je verzoek terugkaatst zou de sleutel
anders op het scherm zetten.

## 127. Twee diensten, herkend aan de sleutel

De coach was op Anthropic gebouwd; de eerste gebruiker had een sleutel van
Google. Een dienst schrappen die werkt en getest is, is waarde weggooien, dus
kan de client nu allebei.

Niet twee clients: één bestand, twee vormen. De deurtest zou anders zijn punt
verliezen — "precies één bestand in `lib/` mag netwerken" is controleerbaar,
"twee bestanden" is het begin van een lijst. Het bestand noemt beide adressen
letterlijk, één keer elk, en de test leest ze eruit.

Welke dienst een sleutel hoort, wordt van de sleutel afgelezen: `sk-ant-` is
Anthropic, `AIza` is Google. Niemand hoeft twee keer te zeggen wat hij al weet.
Iets onherkenbaars wordt Anthropic, en het instellingenscherm toont wat er
herkend is, zodat een verkeerde gok zichtbaar is vóór de eerste vraag in plaats
van erna.

Het gesprek staat nu in de vorm van de app zelf (`CoachMessage`), niet in die
van Anthropic. De lus die opzoekingen draait weet niet meer met wie ze praat;
de client vertaalt op de drempel. Dat is ook waar de verschillen zitten:
Anthropic koppelt een resultaat aan zijn vraag met een id, Google op naam;
Google wil `contents` met `parts` en een aparte `systemInstruction`, en weigert
een functiebeschrijving met een leeg `parameters`-object.

Modellen horen bij een dienst. Wie zijn sleutel vervangt, houdt een
modelkeuze die niet meer bestaat — `CoachModel.resolve` valt dan terug op de
standaard van de nieuwe dienst in plaats van een 404 te laten ophalen.

## 128. De dienst raden mag, beslissen niet

De eerste echte sleutel was er een van Google die begon met `AQ.`, en die
herkende de app als Anthropic: ik kende alleen `AIza`. De vraag was niet
alleen "welk prefix vergeten we nog" maar "wat doen we als een dienst morgen
weer iets nieuws uitdeelt".

Twee dingen veranderd. Het raden zelf is omgedraaid: alleen `sk-ant-` is
onmiskenbaar, dus dat beslist, en al de rest wordt Google — dat is de dienst
waarvan de sleutelvormen variëren. En er is een instelling bijgekomen
(`app_settings.chat_provider`, schema 22) waarmee de gebruiker het rechtzet.
Null blijft "leid het af uit de sleutel", wat elke bestaande installatie krijgt
en wat in bijna alle gevallen klopt.

Het scherm zegt nu welke van de twee het is: "Afgeleid uit je sleutel. Klopt
dat niet, tik hier" tegenover "Door jou gekozen". Een gok die zich voordoet als
een feit is het probleem; een gok die zegt dat hij er een is, niet.

## 129. Een foto bij je vraag, en wat dat kost

De coach kan nu een foto krijgen: meestal een toestel in de zaal waarvan je
niet weet hoe het heet. Hij zegt wat hij ziet en zoekt er met `search_exercises`
oefeningen uit de catalogus bij, zodat de naam die hij noemt ook echt in de app
bestaat.

Drie afwegingen.

De foto wordt kleiner bewaard dan een voortgangsfoto: 768 pixels in plaats van
1440. Dit is de enige foto in de app waar per token voor betaald wordt, en een
hometrainer is bij 768 nog altijd een hometrainer.

Ze gaat maar één keer de deur uit. Alleen de nieuwste foto van een gesprek gaat
mee met een vervolgvraag; oudere niet. Elke foto opnieuw meesturen bij elke
beurt is precies wat een lang gesprek stil duur maakt, en de vraag gaat bijna
altijd over de laatste.

En ze staat in dezelfde fotomap als de rest, met dezelfde opruiming. Dat is
geen detail: die opruiming gooit bij het opstarten weg waar niets naar wijst,
dus zonder deze regel was een foto uit een gesprek de volgende ochtend
verdwenen. `PhotoLibrary.cleanup` kent nu drie soorten verwijzing in plaats van
twee.

Onder het antwoord staat "de foto die je meestuurde" bij de opzoekingen. Het is
het meest persoonlijke dat vertrekt; dan hoort het ook in dat lijstje.

De coach mag wel iets zeggen over houding en uitvoering, en niets over lichamen
of uiterlijk - ook niet als erom gevraagd wordt.

## 130. Een stream lezen waar niemand naar luistert geeft niets terug

Twee keer nu dezelfde fout gemaakt. Eerst met de API-sleutel, en daarna met de
lijst gesprekken: `ref.read(ietsStreamProvider).value` op een provider waar op
dat moment niemand op geabonneerd is, geeft niet de inhoud maar "nog aan het
laden" — en dat las ik als leeg. Het instellingenscherm toonde "1 gesprek",
want dat scherm keek wél naar diezelfde lijst; het chatscherm bood alleen
"Nieuw gesprek" aan.

`.future` erbij halen lost het niet op: zonder luisteraar wordt de provider
weggegooid terwijl hij nog laadt, en dan gooit hij.

De regel is dus: wat een scherm nodig heeft, kijkt dat scherm in `build` aan,
en een callback krijgt die waarde mee in plaats van er zelf naar te grijpen.
Waar dat niet kan, gaat de vraag rechtstreeks naar de DAO — zoals de sleutel
nu uit `settingsDao.apiKey()` komt.

## 131. De balk telt wat de app verstuurde, niet wat je nog over hebt

De vraag was een balk met je dagelijkse tegoed. Het eerlijke antwoord: dat
tegoed is niet op te vragen. Noch Google noch Anthropic geeft een client een
endpoint dat zegt hoeveel er van een gratis laag over is; je merkt het pas aan
een 429. Een balk die doet alsof hij het weet, is erger dan geen balk.

Wat er wél is, is een telling van wat deze app zelf deed: het aantal calls en
de tokens komen met elk antwoord mee terug van de dienst. De balk zet dat af
tegen een getal dat de gebruiker zelf instelt (250 om mee te beginnen), en het
scherm zegt met zoveel woorden dat dit de eigen telling is.

Twee dingen die het verschil maken tussen een nuttige en een misleidende balk.

Hij telt **calls**, geen vragen. Een vraag waarbij de coach eerst iets in je
logboek opzoekt is er minstens twee, en een gratis laag telt ook calls. Daarom
staat er nu bij elk antwoord hoeveel calls het kostte (schema 24); een antwoord
van voor die kolom telt als één, het minimum dat het geweest kan zijn.

En de dag begint waar de dienst hem laat beginnen. De gratis laag van Google
springt terug om middernacht in Californië — hier rond negen uur 's ochtends.
Per lokale kalenderdag tellen zou om acht uur 's ochtends "3 vandaag" tonen
terwijl Google nog tweehonderd van gisteren op de teller had staan, precies op
het moment dat iemand hierop kijkt. Voor Anthropic, waar geen daglimiet
bestaat, is het een budget van jezelf en dus je eigen middernacht.

## 132. De coach stelt voor, de gebruiker maakt aan

De vraag was of de coach zelf oefeningen kan aanmaken. Technisch: ja, een
schrijftool erbij en klaar. Maar een model dat in je logboek mag schrijven kan
het ook stilletjes vervuilen - een oefening met de verkeerde spiergroep, een
dubbel van iets dat al bestond - en dat vind je pas maanden later terug in je
eigen cijfers.

Dus schrijft de coach niets. `propose_exercise` en `propose_routine` maken een
kaart in het gesprek met de details en een knop. Tik je, dan wordt het
aangemaakt; tik je niet, dan is er niets gebeurd. Dezelfde regel als bij de
foto: alles wat het logboek in gaat of de deur uit, is een handeling van jou.

Drie dingen die dat werkbaar houden:

Een routine mag alleen oefeningen bevatten die echt bestaan. Een naam die de
app niet kent komt terug als fout met de lijst erbij, zodat het model het kan
rechtzetten in plaats van een routine voor te stellen die half uit verzinsels
bestaat.

Een oefening die al bestaat wordt geen tweede: de tool antwoordt met de naam
die er al staat.

En als je een voorstel aanneemt met een spiergroep of materiaal dat de app nog
niet kende, worden die er meteen bij gezet - anders wijst de nieuwe oefening
naar een naam die nergens anders in de app bestaat.

Wat je aannam blijft op de kaart staan ("Toegevoegd", met een knop om het te
bekijken). Tweemaal tikken maakt geen twee.

*Later bijgesteld:* de coach maakt en past routines aan in zijn eigen map
(176), en houdt zijn eigen notities bij (218). Voor oefeningen en je logboek
blijft het voorstellen.

## 133. De lijst met modellen komt van de dienst, niet uit deze app

De vraag was om Gemini 3 te kunnen kiezen. De eerste neiging is een naam
bijzetten in de enum — en dat is precies de verkeerde oplossing: modelnamen
veranderen sneller dan deze app uitkomt, en een naam die ik hier gok en die
niet blijkt te bestaan is een 404 die de gebruiker op zijn scherm krijgt voor
iets dat hij nooit gekozen heeft.

Dus vraagt de app het. `GET /v1beta/models` bij Google en `GET /v1/models` bij
Anthropic, met dezelfde sleutel als de vragen zelf, en de kiezer toont wat er
terugkomt: precies de modellen die die sleutel mag gebruiken, vandaag. Van
Google's lijst valt weg wat deze app toch niet kan gebruiken — embeddings,
beeld, spraak, de live-modellen — en de rest staat nieuwste eerst, voor zover
een naam dat kan zeggen.

Het gekozen model is daarom geen enum-waarde meer maar een tekst. De enum
blijft bestaan voor twee dingen: het standaardmodel per dienst, en de
terugvallijst wanneer er geen verbinding is — met de reden erbij op het scherm.

Dat zijn twee adressen erbij, allebei op hosts die al toegestaan waren en
allebei in hetzelfde ene bestand. De deurtest leest ze nu alle vier uit dat
bestand en controleert dat er geen derde host tussen staat.

## 134. De handtekening van Google gaat onveranderd terug

Met een Gemini 3-model brak elke vraag waarvoor de coach iets moest opzoeken:
"Function call is missing a thought_signature in functionCall parts."

Die modellen sturen bij een `functionCall` een `thoughtSignature` mee, en die
hoort er onveranderd bij te zitten wanneer je die beurt terugstuurt met het
resultaat. Wij gooiden ze weg, dus kwam de tweede ronde zonder terug en werd
ze geweigerd — precies de rondes waar deze app op draait, want elke vraag over
het eigen logboek is er twee.

De handtekening hoort bij het deel waarop ze binnenkwam, dus zo wordt ze ook
bewaard: eentje per `functionCall` en eentje voor het tekstdeel. Verder doet
de app er niets mee — niet lezen, niet interpreteren, alleen dragen. Bij
Anthropic bestaat ze niet en blijft het veld weg.

Het viel pas op met een echte sleutel en een echt model. De namaak-API in de
tests antwoordde netjes zonder handtekening, want ik wist niet dat ze bestond.
Nu staat ze in de testantwoorden, en een test faalt zodra ze onderweg
verdwijnt.

## 135. Eén dienst tegelijk: Anthropic staat uit als keuze

Twee diensten ondersteunen betekent twee vormen, twee foutafhandelingen en
twee manieren waarop iets stuk kan zijn dat je niet allebei kan uitproberen.
Met een gratis Gemini-sleutel in de hand is Google de dienst die er werkelijk
toe doet, dus staat Anthropic uit als keuze.

Niet weg: `kOfferedProviders` is één lijst met één element, en die regel
uitbreiden brengt hem terug. De client, de vormen en hun tests blijven staan;
wat weg is, is de mogelijkheid om er een sleutel voor in te vullen.

Twee dingen volgen daaruit.

Een sleutel die onmiskenbaar van een andere dienst is (`sk-ant-`) wordt
geweigerd bij het invullen, met de reden. Anders mislukt pas je eerste vraag,
met een foutmelding van een server die niets weet van deze keuze.

En de client krijgt de dienst nu mee in plaats van hem uit de sleutel af te
leiden. De app beslist wat ze aanbiedt; de client hoort daar niet stilletjes
van te mogen afwijken.

De schermtests praten nu ook Gemini: de namaak-API antwoordt in Google's vorm,
want dat is de enige vorm die de app nog spreekt.

## 136. Aanbevolen is een regel, geen lijstje namen

De lichte Gemini 3-modellen staan bovenaan in de modelkiezer, onder
"Aanbevolen". Niet omdat ze de slimste zijn, maar omdat ze in de gratis laag
veruit de meeste ruimte per dag hebben — en dat telt hier zwaarder dan elders,
want één vraag waarbij de coach iets opzoekt kost twee of drie aanvragen.

Welke dat zijn, staat niet als namenlijst in de app. Dat zou dezelfde fout zijn
als de modellenlijst zelf hardcoderen: `gemini-3.5-flash-lite` en
`gemini-3.1-flash-lite` zijn de twee die bestaan terwijl ik dit schrijf, en er
komen er meer. De regel is daarom "een gemini-3-model met flash-lite in de
naam", wat ook een `-preview`- of `-001`-variant vangt.

Ze verschijnen alleen als de sleutel ze werkelijk kan gebruiken, want de lijst
komt van Google. Heeft de sleutel er geen, dan staat er ook geen kopje
"Aanbevolen" boven een lijst waarin niets aanbevolen is - dan is het gewoon één
lijst.

## 137. Een beeldmodel is geen coach, ook al praat het hetzelfde

"Nano Banana 2 Lite" stond in de lijst, en zelfs onder Aanbevolen: het heet
iets met flash-lite, het is een gemini-3-model, en het antwoordt op
`generateContent` — alleen antwoordt het met een plaatje.

Het filter keek naar losse woorden in de id (`imagen`, `veo`, `tts`) en miste
zowel `image` als de naam waaronder Google die modellen uitbrengt. Nu kijkt het
naar de id én de weergavenaam, en vallen `image`, `banana` en `audio` er ook
onder. De aanbevelingsregel bouwt daarop voort in plaats van ernaast te staan:
wat geen chatmodel is, kan nooit aanbevolen zijn.

Het blijft raden op namen, en dat is eerlijk gezegd broos — Google zegt in die
lijst niet met zoveel woorden "dit levert beeld op". Beter dan het alternatief:
een model aanbevelen dat op elke vraag een plaatje terugstuurt.

## 138. Tekenen mag, maar alleen waar het iets kost dat je zelf koos

De coach kan nu een illustratie laten tekenen bij een oefening die je maakt.
Dat is de eerste functie in deze app die geld uitgeeft bij één tik, en dat
bepaalt de hele vorm ervan.

Drie grenzen, en ze zitten alle drie in de code, niet in een goede gewoonte:

Zonder token gebeurt er niets. Het is een eigen sleutel (`image_api_key`),
los van de Gemini-sleutel, en zonder die sleutel bestaat de knop niet en wordt
er geen client gebouwd. Wie de coach gebruikt maar dit niet wil, heeft het
vanzelf niet.

Alleen bij het maken van een oefening. Niet in de chat, waar één zin "teken
eens" een tekening zou kosten, maar in het scherm waar je een eigen oefening
invult - daar heeft een plaatje een plek om te landen.

En de tekening ging eerst over het materiaal, uitdrukkelijk zonder mensen -
omdat een model juist daar het overtuigendst fout is. Dat was verkeerd gedacht:
de twee afbeeldingen bij een oefening zijn een begin- en een eindpositie, en
zonder iemand die de beweging uitvoert tonen ze niets. Er staat nu dus wel een
persoon in, en het waarschuwingslabel doet het werk dat het weglaten van mensen
moest doen.

Wat er getekend is, wordt onthouden (`exercises.images_generated`) en het
detailscherm zegt het: "getekend door AI, geen foto van de uitvoering". Bij het
proberen kwam er een keurige machine uit die niet bestaat - een bench, een
staander en losse schijven door elkaar. Dat is precies waarom die regel er moet
staan.

Technisch: derde host in het ene netwerkbestand, met zijn eigen adres in de
deurtest. Hugging Face stuurt de call door naar wie het model nog draait
(nscale, fal, wavespeed) en rekent af op het token. Google's eigen
beeldgeneratie viel af: die is in België niet beschikbaar via de API, wat de
test met een echte sleutel uitwees - `FAILED_PRECONDITION: Image generation is
not available in your country`.

## 139. De coach schrijft de beschrijving van zijn eigen tekeningen

Twee plaatjes bij een oefening zijn geen twee plaatjes: het zijn een begin- en
een eindpositie, en het verschil tussen die twee is de hele inhoud. Een
sjabloon in de app weet dat verschil niet. Het model dat de oefening zonet
bedacht, weet het wel.

`propose_exercise` geeft daarom `start_image_prompt` en `end_image_prompt` mee,
in het Engels, en die woorden leiden de tekening. De app hangt er alleen een
vaste staart aan: één persoon, sportkleding, hele lichaam in beeld, zelfde
achtergrond. Dat is wat een paar tot een paar maakt - zonder die staart krijg
je twee tekeningen in twee stijlen en zie je het verschil in de stijl in plaats
van in de houding.

Op de kaart staat daarvoor een tweede knop, niet een schakelaar: "Toevoegen"
en "Toevoegen mét tekeningen" met eronder wat het kost. Het verschil tussen de
twee knoppen is precies waar je ja tegen zegt. De knop verschijnt alleen met
een token, en alleen als de coach ook echt beschrijvingen meestuurde.

De systeemprompt groeide hierdoor over zijn budget van 4000 tekens. Die grens
is opgehoogd naar 4300 én de tekst is ingekort: hij rijdt mee met elke vraag en
de gebruiker betaalt hem per keer, dus dat moet een beslissing zijn en geen
ongeluk.

## 140. Het merkteken "getekend door AI" hangt aan de foto, niet aan de oefening

De oefening onthield dat ze ooit getekend was en bleef dat zeggen, ook nadat de
tekeningen eruit gehaald waren. Dan staat er een waarschuwing onder een naam
waar niets meer bij hoort - of erger: onder een echte foto die je er zelf bij
gezet hebt.

Het scherm houdt nu per vak bij of wat er hangt getekend is. Een vak leegmaken
of er een foto in zetten haalt dat weg; laten tekenen zet het terug. Wat er
bewaard wordt is "er hangt nog minstens één tekening". Zo praat het merkteken
altijd over iets wat er ook echt staat.

## 141. Een korte zin tekent beter dan een goede beschrijving

De tekeningen bij een machine-oefening klopten niet: bij "Diverging seated
row" kwam er een man op een krukje uit die zijn biceps spande, zonder machine.
De eerste verdenking was het model - `FLUX.1-schnell` is de uitgeklede versie
die in vier stappen tekent - dus is het uitgezocht in plaats van aangenomen,
met een echte sleutel.

Wat de test uitwees, in deze volgorde:

`size` wordt aanvaard. De tekening komt nu staand binnen (768x1024), de vorm
van het vak waar ze in hangt, dus er wordt niets meer weggesneden.

Het zwaardere model is niet de oplossing. `FLUX.1-dev` bestaat wel bij fal-ai,
maar alleen via hun eigen adresvorm, en het antwoord is een link naar
`v3b.fal.media` - een tweede vreemde host, waar nscale de afbeelding zelf
meestuurt. En met onze lange prompt tekende dat duurdere model iets dat er
nog minder op leek: een zijwaartse heffing met twee dumbbells.

De lengte van de prompt was het probleem. Dezelfde `schnell`, met één zin van
92 tekens - "A man seated at a rowing machine pulls two handles back to his
ribs, elbows behind his body" - tekende wel iemand op een roeitoestel met de
ellebogen naar achter. Vier stappen zijn te weinig om veel details tegen
elkaar af te wegen; wat zo'n model niet kan wegen, middelt het weg.

Dus: de coach wordt om één korte zin gevraagd in plaats van om een volledige
beschrijving, en de app knipt wat er binnenkomt af op 160 tekens, op een zin
of anders op een woord. Het sjabloon voor een oefening die je zelf maakt is
even kort geworden. Wat de app erachter hangt blijft staan - die staart zat
ook in de geslaagde test.

Tegen de verleiding in om dit "op te lossen" met een duurder model: het model
was niet stuk, de vraag was te lang.

## 142. Twee tekeningen van één oefening horen dezelfde persoon te zijn

Bij een overhead triceps extension kwamen er twee tekeningen terug: links een
man met een wit hemd en een pet in een squatrek, rechts een man in een grijs
hemd bij een kabelmachine. Allebei met de armen gestrekt. Wat je eruit zou
moeten lezen - het verschil tussen begin en eind - was het verschil tussen
twee vreemden in twee zalen.

Twee oorzaken, allebei van ons.

Het waren twee losse opdrachten, elk met hun eigen toevalsgetal. Die krijgen
nu hetzelfde `seed` mee, en de kleding staat in de staart ("a grey tank top
and black shorts"). Met een echte sleutel getest: dezelfde persoon, dezelfde
schoenen, dezelfde achtergrond, en alleen de armen bewegen. Precies wat een
paar moet zijn.

En de coach beschreef tweemaal dezelfde houding, omdat er "beschrijf de
startpositie" gevraagd werd en een model dan de oefening beschrijft in plaats
van de houding. De opdracht vraagt nu naar de stand van armen en benen, met de
eis dat de twee zinnen van elkaar verschillen en met dit geval als voorbeeld:
begin met gebogen ellebogen, eind met gestrekte armen.

Het zaad zit per bewerkscherm en per voorstel, niet in de database. Teken je
een vak opnieuw dat er al een had, dan rolt er een nieuw getal: je tikte een
tweede keer omdat je iets anders wou zien. Daarmee valt het paar uit elkaar
tot je het andere vak ook opnieuw laat tekenen - dat is de prijs van opnieuw
mogen proberen, en die is het waard.

## 143. De zin die getekend wordt is van de gebruiker, niet van de app

Een overhead triceps extension kwam er als een optrekbeweging uit. Vier keer
dezelfde oefening gevraagd, met een echte sleutel en hetzelfde toevalsgetal,
alleen de woorden anders:

- van achteren, "elbows bent, holding a bar behind his head" -> een man die
  een barbell boven zijn hoofd houdt;
- van opzij, met boven- en onderarm netjes beschreven -> iemand die zijn
  biceps spant;
- van opzij, "arms straight above his head, holding a bar" -> het negeerde
  "van opzij" en tekende weer een optrekbeweging;
- van opzij, mét de naam van de beweging en zonder stang -> klopt.

Twee dingen staan daarmee vast. De naam van een beweging stuurt beter dan een
beschrijving van gewrichten. En het woord "bar" boven een hoofd roept een
optrekbeweging op die sterker is dan de rest van de zin.

Allebei zijn ze nu in de opdracht aan de coach verwerkt. Maar dat is niet de
echte les. De echte les is dat geen enkele vaste formulering elke oefening
goed krijgt, en dat wie de oefening kent - de gebruiker - het woord dat in de
weg staat er zo uit haalt. Bij "Laten tekenen" verschijnt daarom eerst de zin
zelf, in te vullen zoals je wil, met "Tekenen" eronder. Het sjabloon is nog
altijd het voorstel; alleen is het nu een voorstel en geen besluit.

Daarom ook `describe()` naast `promptFor()`: wat de gebruiker te zien krijgt
is de zin zonder de staart van de app. Die staart is een besluit van de app
over hoe een paar eruitziet, geen tekst om aan te rommelen.

## 144. Ook bij de coach lees je eerst wat er getekend wordt

De oefening die de coach aanmaakte heette "Triceps Overhead Extension - V-Bar
Attachment", en die naam gaat mee in de tekenopdracht. Het woord waarvan in
143 vaststond dat het een optrekbeweging oproept, stond dus in de naam die de
coach zelf koos - geen instructie aan het model haalt dat er nog uit.

De knop "Toevoegen mét tekeningen" opent daarom nu hetzelfde vakje als het
eigen scherm, maar dan met de twee zinnen van de coach erin: start en eind
naast elkaar, in te vullen, met "Tekenen" eronder. Pas daarna gaat er tegoed
op.

Dat is dezelfde keuze als 143, doorgetrokken naar de plek waar ze het hardst
nodig was: het model is niet bij te sturen met nog een regel in de
systeemprompt, wie de oefening kent wel. En het scheelt ook geld - je ziet nu
waar je voor betaalt voor het betaald is.

## 145. Dezelfde coach, maar met maar één ding voor zijn neus

De twee zinnen onder "Wat moeten de tekeningen tonen?" komen van de coach,
maar hij schrijft ze terloops: hij is op dat moment een oefening aan het
bedenken, met negen tools en een systeemprompt vol andere regels. De regels
die we uit mislukte tekeningen geleerd hebben - noem de beweging, geen stang
boven het hoofd, laat de twee houdingen verschillen - leest hij dan voorbij.
Dat is precies wat er gebeurde: hij noemde de oefening zelf "Triceps Overhead
Extension - V-Bar Attachment".

Er staat nu een knop in dat vakje die hem opnieuw vraagt, met alleen die ene
opdracht ervoor (`kFramePromptSystem`) en zonder tools. Hij krijgt de naam,
het materiaal en de uitvoering, en antwoordt met twee zinnen in JSON.

Wat het kost wordt bijgeschreven op het antwoord waar het voorstel in stond.
Anders zou de dagbalk in de instellingen minder tonen dan er werkelijk de deur
uitging, en die balk bestaat juist om dat te weten.

Het blijft een voorstel: het vult de twee velden in, het tekent niets. Tekenen
doe je pas als er staat wat jij wil.

## 146. Een grens uit twee metingen is een gok met cijfers erbij

De beschrijving werd afgekapt op 160 tekens. Dat getal kwam uit 141: een zin
van 92 tekens tekende goed, een opsomming van 450 tekende niets bruikbaars.
Tussen die twee is nooit gekeken, en het plafond is op het lage punt gelegd.

Twee dingen mankeerden eraan. De zin die in de test het beste werkte - de
beweging bij naam, dan hoe de gewrichten staan - loopt tot een stuk of 140
tekens, dus er was nauwelijks ruimte om die gewrichten er nog bij te zetten.
En wat er niet in paste werd stil weggeknipt: in het vakje stond iets anders
dan wat er verstuurd werd.

De grens staat nu op 320 - ruimte voor de gewrichten, niet voor een lijst - en
beide vakjes tellen mee terwijl je typt, zodat je ziet wanneer je eraan komt.
De coach mag 45 woorden gebruiken in plaats van 25, met erbij waarvoor die
ruimte bedoeld is.

Wat overeind blijft uit 141: meer woorden maken de tekening niet beter. Ruimte
om precies te zijn is iets anders dan ruimte om alles te zeggen.

## 147. Waar de tekeningen voor bedoeld zijn, en waar niet

Na zes rondes staat vast wat dit model kan: het tekent een houding die je
beschrijft, herkenbaar en in een vaste stijl, en het kent geen enkel echt
apparaat. Voor een stang-, dumbbell- of lichaamsgewichtoefening levert dat
iets bruikbaars op; voor een kabel- of machineoefening een aannemelijke
benadering met het verkeerde apparaat erbij.

Daarmee is de plek van deze functie afgesproken: een tijdelijke invulling voor
wie op dat moment geen foto kan nemen in de zaal. Niet de eindfoto, wel beter
dan een leeg vak. Het label "getekend door AI, geen foto van de uitvoering"
zegt precies dat, en de twee vakjes blijven vervangbaar door een echte foto
met één tik.

Dat bepaalt ook wat er níet meer moet gebeuren: nog een ronde prompts
bijschaven om een machine kloppend te krijgen. Het model is niet stuk en de
zin is niet fout - het weet gewoon niet hoe jouw toestel eruitziet.

## 148. Een tweede tekenaar naast de eerste, niet in de plaats ervan

Cloudflare draait FLUX.2 Klein 9B, en dat model tekent wel wat de zin zegt.
Met een echte sleutel naast elkaar gezet, dezelfde woorden, hetzelfde zaad:
schnell maakte er een optrekbeweging van, Klein zette bij de start de
ellebogen omhoog naast de oren met de onderarmen achter het hoofd, en bij het
eind de armen gestrekt. Dat is het paar waar zes rondes prompts bijschaven
niet in slaagden. Leonardo Lucid Origin tekent mooier maar deed dezelfde fout
als schnell: twee keer een gestrekte arm.

Wat het gratis maakt is ook anders van vorm. Hugging Face geeft een gratis
gebruiker $0,10 per maand - een stuk of dertig tekeningen, en dan is het op.
Cloudflare geeft 10.000 neurons per dag, die elke dag terugkomen: met Klein 9B
ongeveer zeven tekeningen per dag, drie oefeningen.

Het is een toevoeging geworden, geen vervanging: `image_provider` staat naast
`image_api_key` en null blijft Hugging Face, dus wie al een token had merkt
niets. In de instellingen kies je eerst wie er tekent en pas daarna wordt
gevraagd wat die dienst nodig heeft - één token bij de een, een token en een
account-ID bij de ander. Vragen voor de keuze gemaakt is naar het verkeerde
vragen.

Overstappen wist de sleutel van de vorige. Een token van Hugging Face is bij
Cloudflare niets waard, en laten staan zou de app laten tekenen met iets dat
daar geweigerd wordt - een mislukking die op niets lijkt behalve op een bug.

Technisch: FLUX.2 neemt geen JSON aan ("required properties at '/' are
'multipart'"), dus dat is een multipart-verzoek met velden; het antwoord zit
in `result.image` waar Hugging Face `data[0].b64_json` zegt. Allebei base64 in
het antwoord zelf, allebei in hetzelfde ene netwerkbestand, en de deurtest
kent nu twee tekenadressen.

## 149. Een opgebruikte dagportie is geen geweigerde sleutel

Bij een 429 zei de app "je tegoed is op" en zette ze de sleutel als geweigerd
weg. Allebei mis. Het gaat om de portie van die dag, die om middernacht UTC
terugkomt, en het token mankeerde niets - wie die melding leest gaat zoeken in
zijn instellingen naar een fout die er niet is, terwijl hij alleen moest
wachten.

402 blijft wat het was: tegoed dat echt op is. 429 zegt nu wat het is, per
dienst, en laat de sleutel met rust.

Hoe het gevonden is: het dagpotje van 10.000 neurons ging op aan het
vergelijken zelf - drie tekeningen van Leonardo (elk ~1.900) en vier van
Klein 9B (elk ~1.364) is al meer dan tienduizend. Dat is geen fout in de
schatting maar wel het bewijs dat 9B er zeven per dag zijn en niet honderd.

## 150. De dienst mag zelf zeggen wat er mis is

Cloudflare weigerde met code 4006 - "you have used up your daily free
allocation of 10.000 neurons" - terwijl het dashboard "0/10k gebruikt vandaag"
toonde. Die twee tellers lopen niet gelijk; bij Cloudflare zelf staan daar
meldingen over. Niets van dat alles kwam op het scherm: de app gokte "je
tegoed is op" omdat ze de vorm van dat antwoord niet kende, en dan sta je je
eigen instellingen te controleren terwijl er niets aan mankeert.

Twee dingen daarom veranderd. De foutlezer kent nu ook de lijstvorm met een
nummer erin, en dat nummer gaat mee naar het scherm - het scheidt "wacht tot
morgen" (4006, 3036) van "probeer het zo opnieuw" (3040). En de boodschap
wordt eerst ontdaan van wat er niet voor de lezer bij staat: het label
"AiError:" dat er tweemaal voor stond, en het tracenummer erachter.

Wat overeind blijft: wat de dienst zegt is waar, ook als het dashboard iets
anders zegt. De app geeft het door in plaats van het te vervangen door een
gok.

## 151. Materiaal in de tekening is een keuze, geen aanname

Met Cloudflare erbij tekent het model de houdingen wel goed, en dan valt op
waar het nog misgaat: het materiaal. Een machine die het niet kent wordt er
een die niet bestaat, en de armen volgen dan die verzonnen machine in plaats
van de beweging.

Daar valt geen goed antwoord voor iedereen op te geven. Een tekening zonder
stang laat een deadlift op een rekoefening lijken; een tekening met een
verkeerde stang is gewoon fout. Dus is het een schakelaar geworden in
Instellingen - Afbeeldingen, niet een regel van ons.

Staat hij uit, dan wordt er niet alleen gezwegen over het materiaal: er staat
uitdrukkelijk bij dat er geen is ("No gym equipment, no weights, no machine,
empty hands"). Zwijgen is niet genoeg - gevraagd om een triceps extension
pakt het model uit zichzelf een stang, en dat is precies hoe die optrekbeweging
ontstond.

De schakelaar geldt overal waar getekend wordt: in het sjabloon van de app, in
een zin die jij zelf typt, en in de zinnen die de coach schrijft - die krijgt
er een regel bij zodat zijn zin niet vecht met de staart die erachter hangt.
Uit twee helften van één prompt die elkaar tegenspreken komt een warboel.

Standaard staat hij aan, want dat is wat elke tekening tot nu toe probeerde.

## 152. Een RPE die opgeslagen wordt maar nergens te zien is

RPE per set bestond al: een kolom in `workout_sets`, een vak op het toetsenpaneel,
en een schakelaar "RPE bijhouden" in de workout-instellingen die standaard uit
staat. Dat laatste is nog altijd juist - het is een extra getal bij elke set en
niet iedereen wil elke set een cijfer geven.

Wat niet klopte: als je hem aanzet en je scoort je sets, staat dat cijfer
daarna nergens waar je terugkijkt. Het detailscherm van een oefening en dat van
een workout tonen per set alleen gewicht, reps, tijd of afstand. De ene
aantekening die zegt of die 100 kg × 5 een opwarmer of je laatste rep was,
zat in de database en nergens anders.

`setSummary` schrijft de RPE er nu achter zoals ze uitgesproken wordt:
100 kg × 5 @8. Dat is één regel per set in beide terugkijkschermen en in de
tekst die je deelt. Een set zonder getallen maar mét een RPE toont "@9" in
plaats van een streepje: dat je hem zwaar vond is ook iets.

Niet gedaan: de kolom "vorige" tijdens een workout. Daar past het niet zonder
de rest af te kappen, en een afgekapt gewicht is erger dan een ontbrekende RPE.

## 153. Vermoeidheid van gisteren verdwijnt niet omdat je vandaag weer traint

De schatting keek per spier alleen naar de laatste sessie. Train je maandag en
woensdag benen, dan was maandag op woensdag nog niet verwerkt - er stond nog
een dag open - en de schatting van woensdag wist daar niets van. Ze rekende
alsof je fris begon.

Nu wordt elke sessie van die spier op volgorde berekend, en neemt elke sessie
mee wat de vorige nog niet af had: de helft van wat er openstond
(`kCarryoverShare`). Niet het geheel, want twee herstelperiodes die elkaar
overlappen lopen deels samen op; niet niets, want dat was de fout. De helft is
een beginpunt, geen meting.

Het plafond van 96 uur blijft staan. Drie zware dagen na elkaar mogen de
schatting rekken, niet laten weglopen. Wat er door de opstapeling bijkwam
staat als `carryover` bij de schatting, zodat het scherm kan zeggen waarom het
langer duurt.

## 154. Het herstelscherm, en het enige wat de app echt meet

Alles in de herstelschatting was afgeleid: volume, RPE, falen, een nieuwe
oefening. Allemaal redenen om spierpijn te verwachten, niets over of die er
ook was. Het herstelscherm vraagt het: per spiergroep die je de laatste vier
dagen trainde drie knoppen, Fris, Stijf en Pijnlijk. Eén antwoord per spier
per dag; een tweede antwoord die dag vervangt het eerste, nog eens tikken
neemt het terug.

Een antwoord gaat voor op de rekensom, in beide richtingen. Pijnlijk houdt de
spier nog minstens 24 uur tegen, stijf 12, wat de tabel ook zei. Fris zet ze
op klaar - maar pas een dag na de sessie, want iedereen voelt zich fris op
de avond zelf en spierpijn komt meestal de dag erna. Een antwoord mag
buiten de 24-96 uur van de rekensom vallen: dat is een grens voor
rekenwerk, niet voor wat je zelf voelt.

En de app leert eruit. Elk antwoord wordt naast de voorspelling gelegd van de
sessie ervoor, en alleen gelezen in de richting waarin het iets kan zeggen:
na het voorspelde moment bevestigt fris, en zeggen stijf of pijnlijk dat het
te kort was; ervoor zeggen stijf of pijnlijk niets (dat verwachtte de tabel
al) en zegt fris dat je sneller was - weer pas na een dag. Het midden van de
laatste acht antwoorden wordt een factor per spier, tussen 0,75 en 1,5, en
pas vanaf drie antwoorden. Eén slechte nacht mag niet herschrijven hoe de app
naar je benen kijkt.

Waarom het een eigen scherm is en geen instelling: je beantwoordt het naast
de schatting die het verandert. Het opent vanaf het blok op het startscherm
(beide maten) en vanaf een rij in Voortgang, en staat daarom op de wortel van
de router - vanuit twee takken pushen is precies hoe er ooit een wit scherm
ontstond. Een test via de echte router loopt beide wegen af.

## 155. Slaap: twee tijden die je weet, en fasen die je mag bewaren

Wanneer je in slaap viel en wanneer je wakker werd weet iedereen, zonder
toestel. Dat zijn de twee dingen die de app vraagt, per ochtend één nacht;
dezelfde ochtend opnieuw invullen verbetert hem. Welke datum bij "half
twaalf" hoort rekent de app zelf uit: in slaap later op de dag dan wakker is
de avond ervoor.

Wat het met de schatting doet: het gemiddelde van de nachten na een sessie
(tot drie, tot de volgende sessie). Onder zeven uur rekt het de schatting met
6% per uur tekort, hooguit 25%. Vijf uur per nacht maakt van 72 uur ongeveer
81. Boven zeven uur doet het niets: dat korte nachten herstel vertragen is
goed onderbouwd, dat extra slaap het versnelt veel minder. Een nacht vóór de
training telt niet mee voor die training.

De fasen - licht, REM, diep - kunnen erbij, met een schakelaar onder
Workout-voorkeuren, uit tot je ze aanzet. Ze worden bewaard en naast de
nacht getoond, maar de schatting leest ze niet. Horloges schatten slaap zelf
redelijk, maar hoe die slaap over de fasen verdeeld is aanzienlijk minder
betrouwbaar dan in een slaaplabo; een herstelschatting die daarop leunt,
leunt op een gok over een gok. Wie wil dat ze meetellen: het is één regel in
`sleepFactor`, maar dan wel een bewuste.

Invoer die niet kan kloppen wordt geweigerd met uitleg in plaats van
bewaard: een nacht korter dan een uur of langer dan zestien (bijna altijd een
tijd aan de verkeerde kant van middernacht), en fasen die samen meer dan een
kwartier langer zijn dan de nacht zelf.

## 156. Alcohol: de moeite, maar alleen boven een drempel

Gevraagd was of alcohol bijhouden zin heeft, voor een dag waarop je traint en
drinkt. Het onderzoek geeft een duidelijk antwoord met een drempel erin.
Ongeveer 1,5 gram alcohol per kilo lichaamsgewicht na een training remde de
aanmaak van spiereiwit met zo'n kwart tot een derde, ook met eiwit erbij. Een
gram per kilo na zware, excentrische training liet in de dagen erna meer
krachtverlies achter. Een halve gram per kilo gaf geen meetbaar verschil.

Dus telt het pas boven die halve gram, en in verhouding tot je gewicht - voor
iemand van 75 kilo drie à vier standaardglazen. Van daar loopt het op tot een
vijfde langer bij anderhalve gram per kilo, en verder niet. Je gewicht komt
uit je laatste meting; zonder meting staat er 75 kilo voor in, zoals bij
lichaamsgewichtoefeningen.

Het telt voor de dag waarop je trainde en niet voor de dag ervoor: dat is de
situatie waar het onderzoek over gaat, en de situatie waarnaar gevraagd werd.
Glazen worden per dag bewaard; nul is geen rij, want niets ingevuld en niets
gedronken zeggen hetzelfde tegen de schatting.

Het staat achter een schakelaar, standaard uit, net als RPE en de slaapfasen.
Voor herstel maakt het alleen bij grotere hoeveelheden uit, en een teller voor
glazen is niet iets om zonder vragen voor iedereen neer te zetten die zijn
trainingen bijhoudt. Het herstelscherm toont twee tellers - vandaag en
gisteren - omdat de trainingsdag de enige is die telt en de ochtend erna het
moment is waarop je hem invult.

## 157. Een ster op een oefening, en een filter dat pas verschijnt als het iets doet

De catalogus heeft honderden oefeningen en de meeste mensen doen er een
dozijn. Een ster (`exercises.is_favourite`) markeert dat dozijn, en het filter
*Favoriet* toont alleen dat.

De ster staat op elke rij als je door de catalogus bladert, en bovenaan de
pagina van een oefening. Niet op de rijen als je oefeningen kiest voor een
routine: die rij heeft daar al twee knoppen (bekijken en aanvinken), en daar
is het filter de weg naar je favorieten - dat werkt in beide standen.

Het filter staat vooraan en verschijnt pas zodra er een ster is: een knop die
alleen een lege lijst kan opleveren is rommel. Een verborgen oefening (een
verwijderde die in je geschiedenis staat) telt daarvoor niet mee. En staat
het filter aan terwijl je de laatste ster weghaalt, dan blijft de knop staan
tot je hem uitzet - anders zat je in een lege lijst zonder weg terug.

Een catalogus-update neemt geen sterren af: de seeder schrijft een oefening
alleen in een lege database, en past daarna nooit meer dan de categorie aan.

## 158. Health Connect: lezen naar de eigen database, en wat je zelf invult gaat voor

Health Connect is de plek op Android waar horloges, weegschalen en apps als
Samsung Health hun gegevens delen. FitLog leest er vijf dingen uit: nachten
(met de fasen), HRV, rusthartslag, gewicht en loop- en fietssessies. Het is
een verbinding tussen apps op dezelfde gsm; er gaat niets over het internet,
en de enige deur naar buiten blijft `ai_client.dart`.

**Kopiëren, niet telkens opvragen.** Wat binnenkomt wordt in FitLog's eigen,
versleutelde database gezet, en de rest van de app leest alleen die. Zo werkt
alles - de herstelschatting, de grafieken, een back-up - hetzelfde met of
zonder Health Connect, en blijft het werken als de verbinding er later af
gaat. Een nacht of gewicht draagt in `source` de app waar hij vandaan kwam;
leeg betekent: zelf ingevuld. HRV en rusthartslag komen per dag in
`daily_vitals` (HRV het daggemiddelde, rusthartslag de laagste van de dag),
cardio in `cardio_sessions`.

**Wat je zelf invult, gaat voor.** Een nacht die je zelf ingaf, wordt nooit
overschreven door die van een horloge, en een gewicht dat je zelf in FitLog
noteerde houdt een geïmporteerd gewicht van dezelfde dag buiten. Pas je een
geïmporteerde nacht aan, dan wordt hij de jouwe (`source` gaat leeg) en laat
een volgende import hem staan.

**Twee keer ophalen verandert niets.** Elke rij heeft een sleutel die uit
de bron volgt - de ochtend voor een nacht, de dag voor HRV en hartslag, het
id uit Health Connect voor een gewicht of sessie - zodat een import die
overlapt bijwerkt in plaats van verdubbelt. Dat maakt het ophalen eenvoudig:
de eerste keer een maand terug (verder geeft Health Connect een app niet
zonder extra toestemming), daarna vanaf twee dagen vóór de vorige keer,
omdat een horloge zijn nacht soms pas uren later doorgeeft.

**Wanneer.** Bij verbinden, bij het openen of ontgrendelen van de app, en
met de knop *Nu ophalen*. Vanzelf hooguit om het kwartier; de knop altijd.
Geen achtergrondtaak: die zou een extra toestemming en een wekker vragen voor
gegevens die pas iets betekenen als je de app opent.

**Wat niet meekomt.** Een nacht korter dan drie uur (een dutje zegt niets over
herstel en zou de nacht van die ochtend verdringen), en een sessie korter dan
tien minuten. Van meerdere nachten die op dezelfde ochtend eindigen, telt de
langste. Workouts die FitLog zelf in Health Connect zou zetten, worden bij het
lezen overgeslagen, zodat een training later niet als cardio terugkomt.

**Ontkoppelen** geeft de toestemmingen terug en stopt het ophalen. Wat al
binnenkwam kan je houden of wissen; wissen raakt alleen rijen met een bron,
nooit iets wat je zelf invulde.

**minSdk 26.** De clientbibliotheek van Health Connect draait niet op
Android 7 (API 24-25). FitLog ondersteunt daarom vanaf nu Android 8. Dat
treft een verwaarloosbaar deel van de toestellen, en wie op Android 7 zit
kan de vorige versie blijven gebruiken: Android weigert daar de nieuwe APK
te installeren, en raakt de geïnstalleerde app en zijn gegevens niet aan.

## 159. HRV, rusthartslag en cardio in de herstelschatting

**HRV en rusthartslag, tegenover jezelf.** Een rusthartslag van 48 is
gewoon voor de ene en een waarschuwing voor de andere, dus vergelijkt de
schatting alleen met je eigen gewone: de mediaan van de vier weken vóór de
training, en pas als daar minstens zeven metingen in zitten. Daartegenover
staat het gemiddelde van de (hooguit drie) ochtenden na de training, tot de
volgende training van die spier - wiens ochtenden het dan zijn. De ochtend
van de trainingsdag zelf telt niet: die nacht ging eraan vooraf.

Onder een tiende HRV-daling of drie slagen erbij gebeurt niets: zoveel
schommelt het van dag tot dag zonder dat er iets aan de hand is. Van daar
loopt het op tot een vijfde langer bij een kwart HRV-daling of tien slagen
erbij, en verder niet. Het grootste van de twee telt.

Het rekt alleen, het kort nooit in. HRV leest het zenuwstelsel en niet de
quadriceps: een goede ochtend bewijst niet dat een spier hersteld is, een
slechte is wel een redelijk teken dat het lichaam nog bezig is. Hetzelfde
principe als bij slaap.

**Niet bovenop korte nachten.** Een korte nacht is de volgende ochtend in de
HRV te zien; beide laten meetellen, telt die nacht twee keer. Van de twee
telt daarom alleen het grootste, en het scherm noemt ook alleen dat. Alcohol
blijft er wel naast staan: dat gaat over de aanmaak van spiereiwit, niet over
hoe je nacht was.

**Lopen en fietsen als ondergrens.** Een loop of rit na een training houdt
de spieren die hij raakt minstens een tijd tegen, gerekend vanaf het einde:
lopen 24 uur (36 boven het uur) voor quadriceps, hamstrings, bilspieren en
kuiten; fietsen 12 uur (24 boven het uur) voor quadriceps en bilspieren. Een
ondergrens en geen optelling, zoals *stijf* en *pijnlijk*: een ochtendjog
twee dagen na een legday maakt die niet langer, een lange loop de avond voor
je weer squat wel. Het zijn vertrekpunten, lichter dan een krachttraining
voor dezelfde benen.

Een loop op zichzelf maakt geen schatting: zonder krachttraining van die
spier staat hij niet op het herstelscherm. De schatting gaat over wat je in
FitLog logt, en een loop verschuift ze alleen.

**De volgorde** is de volgorde waarin het gebeurde: eerst de rekensom, dan
de lopen tot je laatste antwoord over de spier, dan dat antwoord - dat alles
ervoor overstemt - en dan de lopen daarna. Wie na een loop zegt dat zijn
benen fris zijn, is fris; wie daarna nog eens gaat lopen, niet meer.

## 160. Trainingen terugschrijven naar Health Connect: alleen het omhulsel

Met een schakelaar op het Health Connect-scherm, standaard uit, schrijft
FitLog afgewerkte trainingen ook naar Health Connect, zodat apps als Google
Health en Samsung Health ze zien. De toestemming om te schrijven wordt pas
gevraagd bij het aanzetten, niet bij het verbinden: wie alleen wil lezen,
krijgt die vraag nooit.

**Alleen naam, begin en einde, als krachttraining.** Geen oefeningen, sets
of gewichten. Health Connect heeft geen plek voor sets en gewichten, en een
calorie-inschatting zou een verzonnen getal zijn dat in andere apps als een
meting verschijnt. Het wordt geschreven als handmatige invoer: de sets zijn
ingetikt, niet gemeten.

**Eén keer, en weg als je hem hier wist.** De id die Health Connect
teruggeeft, komt op de training (`workouts.health_connect_id`, schema 34).
Een training met een id wordt nooit opnieuw geschreven, ook niet als je hem
in Health Connect zelf verwijdert - dat is dan jouw keuze daar. Wis je een
training in FitLog, dan haalt FitLog hem ook uit Health Connect. Een
naamswijziging achteraf gaat niet mee: de titel is die van het moment van
schrijven.

**Wanneer.** Meteen bij het afwerken, en daarna bij elke import voor wat
toen niet lukte. Bij het aanzetten gaat de laatste maand mee - dezelfde
maand die de eerste import terug reikt - en niets ouder: honderden oude
trainingen in één keer in andere apps laten opduiken is geen vraag die een
schakelaar zou moeten beantwoorden. Het afwerken wacht hooguit vijf
seconden op Health Connect en faalt nooit door een schrijffout; die
verschijnt op het Health Connect-scherm.

**Uitzetten en ontkoppelen** stoppen het schrijven. Wat al geschreven is,
blijft in Health Connect staan: het zijn jouw trainingen, waar je ze ook
bekijkt. FitLog leest zijn eigen trainingen nooit terug als cardio (DECISIONS
158).

## 161. De rootwidget kijkt pas naar de database als die open is

Elke koude start logde een onafgehandelde "De database is nog niet geopend".
`FitLogApp` keek in `build` naar de lopende training (voor de melding), de
favoriete routines (voor de snelkoppelingen) en de instellingen (voor het
thema), ook op het laadscherm en het slot. Alle drie hangen aan
`databaseProvider`, die dan bleef hangen in zijn foutstand. Die fout zelf was
onschuldig. Wat misging, was het moment van openen: de Health Connect-import,
gestart vanuit een `ref.listen` in dezelfde `build`, vroeg de database op in
hetzelfde ogenblik dat de staat `AppReady` werd, nog voor de provider wist dat
hij opnieuw moest. Hij kreeg de oude fout terug, en omdat de import niet
afgewacht wordt, kwam die als onafgehandelde uitzondering in de log.

Die drie kijken nu pas mee zodra de staat `AppReady` is. Wordt de app opnieuw
op slot gezet, dan houdt de rootwidget op met kijken, en bij het ontgrendelen
wordt de database-provider vers opgebouwd in plaats van een oude fout terug te
geven. De import zelf is niet aangepast: hij vraagt de database pas als de app
open is, en dat is ook juist.

**Het thema overleeft het slot.** Zonder de instellingen te lezen zou het
slotscherm na een automatische vergrendeling terugvallen op donker, ook voor
wie licht koos. De widget onthoudt daarom de laatste keuze. Voor het eerste
ontgrendelen blijft het donker, zoals voorheen.

## 162. Een eigen slaapscore, uit de delen die de app kent

Health Connect geeft de nacht en de fasen door, maar geen score van het
merk van je horloge: die houden Samsung, Fitbit en co voor zichzelf. FitLog
rekent daarom een eigen slaapscore, van 0 tot 100, uit hoogstens drie delen.

- **Duur**, de helft: niets onder vier uur, alles vanaf acht, en daartussen
  naar verhouding. Zeven uur - wat de herstelschatting "genoeg" noemt - is
  zo 75: genoeg om niet trager te herstellen, niet de beste nacht.
- **Diepe en REM-slaap**, een kwart, alleen als de fasen er zijn. Samen zijn
  ze meestal 35 à 45 procent van een nacht; niets onder 15, alles vanaf 40.
  Een kwart en niet meer, om dezelfde reden waarom ze in de
  herstelschatting helemaal niet meetellen (DECISIONS 155): horloges meten
  ze slecht. In een score die je leest, mogen ze meepraten; in een
  schatting die je trainingen verschuift, niet.
- **Herstel**, een kwart, alleen met een horloge dat HRV of rusthartslag
  doorgeeft en genoeg ochtenden om je gewone te kennen: HRV tot een kwart
  onder je gewone en rusthartslag tot tien slagen erboven lopen van alles
  naar niets. De slechtste van de twee telt.

Een deel dat de app niet kent, wordt weggelaten en niet ingevuld: de score
is dan het gewogen gemiddelde van wat er wel is. Wie alleen zijn uren
intypt, krijgt dus een score die alleen over de duur gaat - eerlijk, en
vergelijkbaar met zichzelf. Het getal staat bij elke nacht, en komt terug in
het ochtendrapport.

## 163. De coach mag alles zien wat de herstelschatting ziet

Gevraagd: de coach mag alles zien. Hij krijgt daarvoor vijf opzoekingen
bij: je nachten (met fasen, slaapscore en of ze van een horloge kwamen),
HRV en rusthartslag per dag met je gewone niveau, je loop- en fietssessies,
de herstelschatting per spiergroep met wat haar verschoof, en je glazen per
dag. Dezelfde regels als voor de rest: niets gaat vooraf mee, alleen wat hij
opvraagt; elke opzoeking laat een regel in gewone taal achter onder het
antwoord; hoogstens veertig rijen per keer.

Eén uitzondering op "datums als dag": bij een nacht gaan het uur van inslapen
en wakker worden mee. Slaapadvies gaat daar precies over, en "ga vroeger
slapen" zonder te weten wanneer iemand slaapt, is gokken - wat de coach
uitdrukkelijk niet mag.

Gewichten uit Health Connect stonden al tussen de lichaamsmetingen en waren
dus al zichtbaar; nu is de rest dat ook. Health Connect zelf zegt daar niets
over bij de toestemming, dus zegt FitLog het: het Health Connect-scherm en
de handleiding noemen het, in plaats van "hier gaat niets over het
internet", wat met de coach aan niet meer klopt. Zonder coach blijft het
waar.

De systeemprompt blijft zoals hij was: hij gaat mee met elke vraag en heeft
een budget (coach_test). De beschrijvingen van de opzoekingen zeggen zelf wat
er te halen valt.

De herstelschatting in één keer inlezen - wat de opzoeking nodig heeft, en
straks het ochtendrapport - gebeurt in `recovery_loader.dart`, met dezelfde
omzettingen als het scherm, zodat de coach en het scherm nooit een andere
schatting zien.

## 164. Het ochtendrapport: de app rekent, de coach verwoordt

Gevraagd: een kort rapport met je slaap (een slaapscore), hoeveel spieren
nog herstellen en dergelijke, opgesteld met de coach, onder Herstel.

**De cijfers zijn van de app.** Nacht, slaapscore (DECISIONS 162), HRV en
rusthartslag tegenover je gewone, en welke spiergroepen nog herstellen of
klaar zijn, rekent FitLog uit - met dezelfde schatting als het scherm
(`recovery_loader.dart`). De coach krijgt die feiten in één bericht en
schrijft er hoogstens drie zinnen van, met een eigen, korte opdracht zonder
tools: hij hoeft niets op te zoeken, en elke ochtend een reeks opzoekingen
zou elke ochtend geld kosten. Hij mag niets verzinnen wat er niet in staat.

**Zonder coach is er ook een rapport.** Zonder sleutel, aan de daglimiet of
als de coach faalt, schrijft FitLog het zelf in gewone zinnen, en staat
erbij waarom de coach het niet deed. Het rapport is er dus altijd; de coach
maakt het alleen menselijker.

**De coachvraag telt mee op de dagteller.** Rapporten bewaren wat ze kostten
(`morning_reports.requests` en tokens) en de teller telt ze op bij de chat,
zodat de balk in de instellingen de waarheid blijft zeggen.

**Eén rapport per dag, bewaard zoals het toen was.** Opnieuw opstellen
vervangt dat van vandaag. De feiten worden als JSON bewaard en niet later
opnieuw berekend: een rapport is een notitie van wat die ochtend bekend
was, niet van wat er achteraf bijkwam.

**Eerst ophalen.** Opstellen haalt eerst op wat het horloge vannacht aan
Health Connect gaf (en schrijft wachtende trainingen weg), zodat het rapport
over de nacht van vannacht gaat. Lukt dat niet, dan wordt het rapport toch
gemaakt uit wat er al was, en staat erbij waarom de nacht kan ontbreken.

**Het herstelscherm** begint nu met het rapport (*Vandaag*), daarna de
spiergroepen, slaap en alcohol; de vorige rapporten staan ingeklapt
onderaan. Het rapport is het antwoord op "kan ik vandaag trainen", de rest
is de uitleg erachter.

## 165. Het ochtendrapport op een vast uur, ook met de app dicht

Gevraagd: elke ochtend op een instelbaar uur zelf ophalen uit Health
Connect, het rapport opstellen, en een melding sturen waarin het staat.

**Een exacte wekker.** `android_alarm_manager_plus` zet een exacte
AlarmManager-wekker die ook in Doze afgaat, en maakt op dat moment een
achtergrond-isolate aan die zelf de database opent, ophaalt, het rapport
maakt en de melding toont. WorkManager was eenvoudiger maar niet op tijd:
"rond zevenen, als het toestel er zin in heeft" is niet wat gevraagd werd.
De toestemming voor exacte wekkers stond er al voor de rusttimer. De
volgende wekker wordt als eerste gezet, met het uur als parameter, zodat
een fout verderop de ochtenden niet stopt en er geen database voor nodig is.

De plugin start bij `initialize()` meteen een tweede Flutter-engine die op
de wekker wacht. Daarom gebeurt dat pas als iemand het rapport aanzet, niet
bij elke start: wie het niet gebruikt, betaalt dat geheugen niet.

**Lezen op de achtergrond.** Health Connect geeft sinds Android 14 alleen
gegevens aan een app die je bekijkt, tenzij die `READ_HEALTH_DATA_IN_
BACKGROUND` heeft. Die wordt gevraagd bij het aanzetten, niet bij het
verbinden. Geweigerd: het rapport komt er toch, uit wat er binnen was, en
het scherm zegt dat.

**Met een pincode blijft de database dicht.** De sleutel bestaat dan alleen
in het geheugen zolang de app ontgrendeld is (`KeyManager`), en het
ochtendrapport verandert daar niets aan. Ook met
biometrie niet: die bewaart een kopie van de sleutel, maar voor na een
vingerafdruk, niet om 's ochtends buiten je om de database te openen. Wie
een pincode heeft, krijgt op het uur een melding dat het rapport op het
ontgrendelen wacht; bij het ontgrendelen wordt het gemaakt en neemt het de
plaats in van die melding. Hetzelfde inhalen gebeurt als de gsm op het uur
uitstond.

**Nooit twee schrijvers.** Draait de app al, dan geeft de wekker het werk
aan haar door via `IsolateNameServer`, zodat niet twee isolates tegelijk
in dezelfde database schrijven. Antwoordt de app niet binnen drie seconden
(een naam die bleef liggen van een app die weg is), dan ruimt de wekker
de naam op en doet hij het zelf.

**De melding** is privé op een vergrendeld scherm - ze gaat over je slaap
- en een tik opent *Herstel*. Met de coach aan staan zijn woorden erin; de
vraag is één verzoek op je eigen sleutel en telt op de dagteller
(DECISIONS 164), ook als ze op de achtergrond gebeurt.

**Het uur** kies je onder Health Connect, standaard zeven uur. De
tijdkiezer is voortaan overal 24 uur: Flutter tekende de klok in 24 uur
maar weigerde een getypt "19" op een gsm die op AM en PM staat.

## 166. Hartslag tijdens een training: alleen die minuten, en alleen de samenvatting

De coach wist niets van je hartslag tijdens een training, terwijl je
horloge die had gemeten: FitLog las wel HRV en rusthartslag (één waarde per
dag), maar niet de hartslag zelf. Nu wel, op één plek: bij je trainingen in
FitLog.

**Alleen de minuten van je trainingen.** Een horloge bewaart tijdens een
workout tot een meting per seconde; een maand daarvan is tienduizenden
punten die voor niets nodig zijn. Daarom vraagt FitLog de hartslag niet mee
met de rest, maar per afgewerkte training, voor precies het begin tot het
einde ervan, en houdt het alleen het gemiddelde en het hoogste bij
(`workouts.avg_heart_rate`, `max_heart_rate`, schema 37). Metingen buiten
die minuten tellen niet, ook als ze in hetzelfde record zitten.

**Opnieuw bij elke import.** Een horloge geeft zijn metingen vaak pas door
als het de gsm weer ziet. Elke import vraagt daarom opnieuw voor de
trainingen in zijn stuk (dat al twee dagen overlapt), zodat de hartslag er
achteraf bijkomt en een latere, vollere doorgave de eerste vervangt.

**Wat het horloge zelf als workout opnam** ("Overige training") wordt niet
als tweede training ingelezen: het is dezelfde sessie als die in FitLog, en
twee keer tellen zou je geschiedenis en je herstel vertekenen. De hartslag
ervan komt via de minuten van je FitLog-training toch binnen.

**Wie al verbonden was,** zag de vraag naar de hartslag nooit op het scherm
van Health Connect. Het Health Connect-scherm toont daarom wat FitLog nog
niet mag lezen, met een knop die dat scherm opnieuw opent. Wie iets bewust
weigert, ziet het daar staan, en de rest werkt gewoon zonder.

"Vergeten wat binnenkwam" wist ook de hartslag op je trainingen; de
trainingen zelf zijn van jou en blijven. De coach ziet de hartslag bij
`recent_workouts`; de workoutdetails tonen hem onder de duur, het volume en
de sets.

## 167. Gezondheid in de plaats van "Grafiek per oefening"

Gevraagd: een scherm waar je hartslag en de andere gezondheidsgegevens te
zien zijn, in de plaats van "Grafiek per oefening" onder Voortgang - dat
werd niet gebruikt, en dezelfde grafieken staan op de pagina van elke
oefening, waar mensen ze ook openen. Het scherm en zijn route zijn weg; de
grafieken op de oefeningpagina blijven.

**Gezondheid, niet "Health".** Gevraagd was "health" met het icoontje van
health. De rest van de app is Nederlands (Voortgang, Herstel, Trainen), dus
heet de knop *Gezondheid*, met een hartje als icoon.

**Wat erop staat,** over de laatste 30 dagen: de laatste nacht met zijn
slaapscore, het gemiddelde en een staaf per nacht (twee weken, meer is op
een gsm niet leesbaar); HRV en rusthartslag met de laatste waarde, het
midden van de maand als "gewoonlijk" en een lijn; de hartslag bij je
laatste trainingen, met een tik naar die training; je gewicht; en je lopen
en ritten. De getallen komen uit dezelfde berekeningen als de rest - de
slaapscore van DECISIONS 162, de gegevens van Health Connect uit de eigen
database - zodat dit scherm nooit iets anders zegt dan Herstel of de coach.

**Wat alleen een horloge meet,** staat er alleen als Health Connect
verbonden is of er al gegevens zijn: zonder horloge zou het een rij lege
kaarten zijn. Het scherm zegt dan bovenaan hoe je ze krijgt; slaap en
gewicht, die je ook zelf invult, staan er altijd.

Naar beneden trekken of het pijltje haalt meteen op; het tandwiel gaat naar
de instellingen van Health Connect.

## 168. Nachten en rapporten per week, op hun eigen scherm

Het herstelscherm toonde de laatste drie nachten en klapte de vorige
rapporten uit onderaan. Dat gaat goed zolang er weinig is; na een paar
maanden is het een lijst die alleen langer wordt, op een scherm dat over
vandaag gaat.

**Op Herstel alleen vandaag.** De slaapkaart toont afgelopen nacht - of de
knop om ze in te vullen - en de rapportkaart het rapport van vandaag. Elk
heeft een knop naar de rest: *Eerdere nachten* en *Eerdere rapporten*.

**Een week per keer.** Die schermen tonen één week, van maandag tot zondag
zoals een Belgische kalender, met de week bovenaan (`28/9 – 4/10`) en
pijltjes naar de week ervoor en erna. Ze openen op de huidige week en gaan
niet verder dan die: in de toekomst staat niets. Een week is lang genoeg
om iets te zien en kort genoeg om op één scherm te passen, hoeveel jaren
er ook achter zitten. De weekgrenzen komen uit de kalender en niet uit
blokken van 24 uur, zodat de week van een klokwissel om middernacht begint.

Het weekscherm voor nachten toont per nacht alles: tijden, lengte,
slaapscore, of ze van een horloge kwam, en de fasen als balk met legende
(en, als de fasen samen ruim korter zijn dan de nacht, wat er overblijft als
"wakker of niet ingedeeld" - anders lijkt een nacht met zes ingedeelde uren
van acht een volle). Bovenaan het gemiddelde van die week. Een tik op een
nacht opent dezelfde invulkaart als op Herstel.

De balk, de week en het schuiven zijn gedeeld (`SleepStagesBar`,
`WeekPager`), zodat het scherm met trainingen per week (gevraagd voor
Gezondheid) er hetzelfde uitziet. Beide routes staan aan de wortel, omdat
Herstel en Gezondheid ze openen.

## 169. Gezondheid: de fasen van afgelopen nacht, en trainingen per week

Op Gezondheid stond onder de slaapscore een staaf per nacht voor twee
weken, met alleen een dag eronder. Dat zei weinig: hoe lang je sliep, stond
er al in cijfers boven, en welke staaf welke nacht was, las je niet af.

**De fasen van afgelopen nacht.** In de plaats komt de nacht zelf: licht,
REM en diep als één balk, met eronder per kleur wat het is, hoe lang het
duurde en welk deel van de nacht. Dezelfde balk als op het slaapscherm per
week (DECISIONS 168). Heeft de nacht geen fasen, dan staat er waarom: het
horloge gaf ze niet door, of je vulde ze niet in. De kaart opent het
slaapscherm per week, niet langer Herstel: wie op een nacht tikt, wil
nachten zien.

**Trainingen per week.** Onder *Hartslag tijdens trainingen* staan de
trainingen van deze week, ook die zonder gemeten hartslag ("geen hartslag
gemeten"): zo zie je ook welke training je horloge miste. *Eerdere
trainingen* opent ze een week per keer, met bovenaan het gemiddelde en het
hoogste van die week - alleen over wat gemeten werd. Dat scherm hangt onder
Gezondheid in de tak van Voortgang, zodat een tik op een training de
details opent zonder van tak te springen.

## 170. Een rusthartslag uit de nacht, voor een horloge dat er geen deelt

Niet elk horloge geeft Health Connect een rusthartslag of HRV; dat van de
gebruiker deelt hartslag, slaap, zuurstof, stappen en training, en verder
niets. Zonder rusthartslag stonden de rusthartslag in de herstelschatting
(DECISIONS 159) en het herstel-deel van de slaapscore (DECISIONS 162) stil.

**Uit de nacht.** FitLog vraagt bij elk ophalen de hartslag van elke nacht
in het stuk op en neemt het laagste halfuur terwijl je slaapt - wat
Oura en Garmin intern ook ongeveer doen. Elk halfuur telt met zijn
middelste meting, niet met zijn gemiddelde: met een meting om de tien
minuten weegt één uitschieter anders voor een derde, en een "38" van het
horloge tussen twee keer 56 is geen hart in rust. Een halfuur telt pas met
drie metingen. Ook nachten die je zelf invulde, tellen: het horloge mat je
hart toch.

**Het horloge gaat voor.** Een rusthartslag van het horloge wordt nooit
overschreven door een berekende, en een berekende maakt plaats als het
horloge er later toch een geeft (`daily_vitals.resting_hr_derived`,
schema 38). Gezondheid en de coach zeggen erbij wanneer FitLog ze
berekende.

**HRV niet.** HRV vraagt de tijd tussen elke slag; Health Connect geeft
alleen slagen per minuut. Daar valt niets betrouwbaars uit te halen, dus
doet FitLog het niet. Zonder HRV staat er op Gezondheid geen lege kaart
meer, wel één regel waarom.

Een valkuil die de tests vonden: wie van vóór v33 migreert, krijgt
`daily_vitals` aangemaakt met de nieuwe kolom er al in, en mag ze dan niet
nog eens toevoegen. De migratietest vertrekt nu ook van een echte v37.

## 171. Zuurstof tijdens de nacht en stappen per dag

Het horloge van de gebruiker deelt ook zuurstofsaturatie en stappen, en
Gezondheid moest "alles" tonen. Beide doen niets voor de herstelschatting;
ze staan erbij omdat ze bij je gezondheid horen, en worden nergens
meegerekend.

**Zuurstof per nacht.** Per nacht in het stuk dat opgehaald wordt, de
metingen van precies die nacht: het gemiddelde en het laagste, bij de
ochtend waarop de nacht eindigde (`daily_vitals.spo2_avg`, `spo2_min`,
schema 39). Pas vanaf drie metingen: één controle overdag is geen nacht.
Op Gezondheid staat het onder de fasen van afgelopen nacht.

**Stappen zoals Health Connect ze telt.** Niet de records optellen: een gsm
en een horloge die dezelfde wandeling opnemen, staan er allebei in. Health
Connect heeft een eigen totaal per tijdvak dat dubbels wegfiltert, en dat
gebruikt FitLog, per kalenderdag - vandaag tot nu. Elke dag in het stuk
wordt opnieuw gevraagd, omdat een horloge zijn stappen in pakketjes
doorgeeft en het totaal van gisteren 's ochtends nog kan groeien.

**Een blok op het startscherm.** Gevraagd, als leuke statistiek: *Stappen*,
met wat je vandaag zette en op een breed blok je gemiddelde deze week. Het
staat er alleen met Health Connect verbonden - zonder is er niets te tellen
- en is zoals elk blok te verplaatsen, te verkleinen en te verbergen. Het
blok en de kaart op Gezondheid openen hetzelfde scherm: de stappen per dag,
een week per keer (DECISIONS 168), met het totaal, het gemiddelde en de
beste dag, een staaf per dag en een rij per dag tot vandaag. De route staat
aan de wortel, omdat Start en Voortgang hem openen.

De coach kan ze opzoeken (`steps`). Ook hier de valkuil van DECISIONS 170:
de kolommen gaan er alleen bij voor een `daily_vitals` die al bestond.

## 172. Eén manier om naar "alles" te gaan, en getallen op één lijn

Uit het eerste gebruik op een echte gsm (412 punten breed, iets grotere
tekst):

**Eén link.** Herstel had "Eerdere nachten" en "Eerdere rapporten" als
knoppen met een icoon, Gezondheid "Alle nachten" als stille link rechts in
de kaart. De gebruiker koos de stille: `MoreLink` ("Alle nachten ›") staat
nu overal waar een kaart naar een weekscherm leidt - nachten, rapporten,
trainingen, en "Per dag" bij de stappen. Op een kaart die zelf al tikbaar
is, zijn het alleen de woorden; anders is de link zelf tikbaar, minstens
48 punten hoog.

**Getallen op één lijn.** Een rij tegels stond verticaal gecentreerd: een
tegel met een label van twee regels werd hoger, en zijn getal zakte onder
dat van de buren. `StatRow` lijnt ze bovenaan uit en laat ruimte tussen de
kolommen, zodat twee lange labels niet tegen elkaar lopen ("Gemiddeld per
dagBeste dag"). Een getal dat niet past, krimpt in plaats van afgekapt te
worden: "150 bpm" met drie puntjes is een ander getal.

**Opnieuw opstellen** liep van het scherm, naast "Eerdere rapporten" in
één rij. De twee staan nu in een `Wrap`: naast elkaar als ze passen, onder
elkaar als niet.

De tests hiervoor draaien op die breedte en die tekstgrootte, en falen op
de code van daarvoor.

## 173. Stilstand herkennen

Gevraagd: een stille markering voor een oefening die drie à vier weken niet
meer vooruitkomt, met wat je er in die tijd aan deed, en een coach die dat
ziet.

**Wat vooruitgang is.** Elke sessie van een oefening wordt één getal: de
geschatte 1RM van de beste set (Epley, zoals de grafiek), zonder gewicht de
meeste herhalingen in één set, bij een houding de langste tijd. Een stap
vooruit is minstens 1% boven *het niveau van de vorige stap*, niet boven het
beste tot dan: wie elke week een half procent stijgt, gaat vooruit, en
gemeten tegen de week ervoor zou dat nooit tellen. Minder dan een procent is
welke set die dag toevallig de beste was - 97,5 kg voor zes tegen 100 voor
vijf.

**Wanneer het stilstaat.** Minstens 28 dagen en minstens drie sessies na de
laatste stap vooruit. Een pauze van 21 dagen of meer begint de oefening
opnieuw: wie na de zomer opbouwt, zou gemeten tegen zijn oude beste altijd
stilstaan. Om dezelfde reden krijgt een oefening die 21 dagen niet gedaan
is geen oordeel: niet doen is niet vastzitten. FitLog kijkt een half jaar
terug.

**Wat niet beoordeeld wordt.** Geassisteerd: minder hulp is daar de
vooruitgang, en een 1RM uit de hulp zou achteruit lopen. Cardio: dat staat
onder Gezondheid. Sets met één arm tellen naast sessies met twee niet mee -
15 kg in één hand is geen slechtere dag dan 30 in twee. Alleen sessies op
dezelfde manier als de laatste worden vergeleken; wie het altijd met één arm
doet, krijgt die.

**Wat erbij staat.** Sinds de laatste stap vooruit: keer per week, werksets
per keer, de mediaan van de herhalingen, werksets per week voor de primaire
spiergroep (alle oefeningen samen), slaap per nacht, en hoe vaak de oefening
begon terwijl de spier volgens de herstelschatting nog niet hersteld was.
Voor dat laatste rekent de schatting zich sessie per sessie door
(`recoveryHistory`, uit `estimateRecovery` gehaald zonder het gedrag te
veranderen), met dezelfde nachten, glazen, HRV en antwoorden als het
Herstel-scherm. Sets en slaap staan naast de even lange periode ervoor
(hoogstens acht weken, nooit voor een pauze, minstens een week, anders
niets). Geen eigen oordeel of advies in de app: de cijfers staan er, het
advies is aan de coach.

**Waar.** Bovenaan Voortgang onder "Staat stil", alleen als er iets
stilstaat. De kaart staat bovenaan de grafieken van de oefening; de link
op Voortgang opent de oefening meteen op dat tabblad (`?tab=grafieken`).
Op het Info-tabblad staat onder het type een stille regel die erheen
leidt. Niets in de actieve training: daar is het geen moment voor.

**De coach.** Een tool `plateaus` met dezelfde cijfers. "Vraag de coach"
op de kaart zet de vraag klaar in een nieuw gesprek, maar verstuurt ze
niet: een vraag kost de gebruiker geld, dus de gebruiker drukt op
verzenden.

Er wordt niets opgeslagen: het wordt berekend uit de sets, bij elke
wijziging opnieuw. Geen schemawijziging, en daarom ook (nog) geen "niet
meer melden" per oefening - wie bewust onderhoudt, bijvoorbeeld tijdens
het afvallen, ziet de markering staan.

## 174. De grafieken van een oefening op een gsm

Van de gsm van de gebruiker (412 punten breed, grote tekst):

**De PR-knop blijft, de inhoud schuift eronderuit.** Met de kaart van een
oefening die stilstaat werd het tabblad langer dan het scherm, en het
laatste - de getallen onder de grafiek - lag onder de PR-knop. De knop
blijft zoals hij is (de gebruiker wil hem altijd kunnen gebruiken); elk van
de vier tabbladen kreeg onderaan 96 punten ruimte, zoals de andere
schermen met zo'n knop, zodat je het laatste erboven schuift.

**Getallen houden afstand, ook als ze krimpen.** Onder de grafiek stonden
drie tegels in een gewone rij zonder tussenruimte ("136,75 kg136,75 kg4");
ze staan nu in een `StatRow`. En een getal dat moest krimpen
(DECISIONS 172) werd ook minder hoog, waardoor zijn label hoger kwam dan
dat van de buren. Een getal houdt nu de hoogte van een volle regel en
staat, gekrompen, onderaan die regel: op dezelfde lijn als de andere, zoals
een kleiner woord in een zin, met zijn label op gelijke hoogte.

**"3 maanden" op één regel.** De keuze van de periode heeft vier
segmenten in de breedte van een gsm, en met grote tekst brak "3 maanden"
over drie regels. Het vinkje in het gekozen segment gaat weg - de vulling
zegt al wat gekozen is - en waar dat niet volstaat krimpt het woord, zoals
een getal in een tegel.

**Datums die niet door elkaar lopen.** fl_chart zet de datums onder een
lijngrafiek op veelvouden van de stap, geteld vanaf 1970, en tekent de
eerste en laatste datum er altijd bij. Viel een veelvoud twee dagen na de
eerste sessie, dan stonden "29 aug" en "31 aug" over elkaar. De stappen
tellen nu vanaf het eerste punt (`baselineX`), en een stap die op een
afronding na op de laatste datum valt, wordt niet nog eens getekend.

## 175. Wat de coach meer mag zien

Gevraagd na een overzicht van wat de coach wel en niet kan opzoeken. Drie
gaten waren geen keuze maar vergetelheid:

**Notities en RPE.** `recent_workouts` geeft nu de notitie bij de sessie en
bij elke oefening; `exercise_history` per set de RPE en de kant (alleen als
ze er zijn, geen lege velden), en per keer de notitie en een PR-poging met
doel en uitkomst. "Schouder trok wat" is precies wat een coach moet weten.
De geschiedenis groepeert voortaan per keer in plaats van per dag: twee keer
op één dag zijn twee keer, elk met hun eigen notitie.

**De training van nu.** Een nieuwe opzoeking `current_workout`: de
training die bezig is, per oefening de sets met hun status (afgevinkt,
overgeslagen, open), de notities, rusttijd, supersets, per kant en
PR-poging. Wat je in een set typt, staat meteen in de database, dus een
open set met cijfers erin ziet de coach ook. Een set uit een routine
begint wel met het doel van die routine ingevuld, en dat is in de
database niet te onderscheiden van wat je zelf typte; de beschrijving van
de opzoeking zegt dat eerlijk, zodat de coach er niet "al gedaan" van
maakt.

**Leeftijd, geslacht en lengte, als je dat wil.** Een schakelaar in de
instellingen van de coach, standaard uit (schema v40,
`app_settings.coach_sees_profile`). Aan gaat er één regel mee met elke
vraag - "Over de gebruiker: 23 jaar, man, 182 cm." - zo ver als je profiel
is ingevuld; "liever niet zeggen" wordt niet gezegd. De schakelaar toont
wat er precies mee zou gaan, zodat aanzetten een keuze is over die drie
gegevens en niet over iets vaags dat "profiel" heet. Of hij aan staat,
leest de vraag rechtstreeks uit de database en niet uit een stream: bij een
koude start mag een gedeeld profiel niet wegvallen, en een niet-gedeeld
niet meegaan, omdat een stream te laat was.

## 176. Routines van de coach

Gevraagd: de coach maakt zelf een routine op maat ("chest day"), past ze
aan op wat je in het gesprek zegt, en weet in welke zaal je traint.
Afgewogen in het gesprek en goedgekeurd met twee toevoegingen: elke vorige
versie blijft bewaard, en de zaal is een tekstveld.

**Waar je traint.** Eén tekstveld in de instellingen van de coach (schema
v41, `app_settings.coach_gym`), in je eigen woorden: "Basic-Fit Gent, geen
smith machine, dumbbells tot 40 kg". Een lijst met vinkjes per toestel is
meer werk en minder precies dan één zin, en een taalmodel leest die zin
beter dan een lijst. De opzoeking `gym` geeft die zin, en wat je de laatste
acht weken echt deed - welke oefeningen, met welk materiaal, hoe vaak -
want wat je al deed, staat er in elk geval.

**De map Coach.** Eén map, gemarkeerd met `routine_folders.is_coach`
(schema v42) en niet herkend aan haar naam: je mag ze hernoemen, en een
eigen map die toevallig "Coach" heet is niet van de coach. Alleen routines
daarin mag de coach aanpassen. Een routine van jou komt er alleen in na
een vraag met een vinkje - "Ik weet dat de coach deze routine kan
aanpassen, en ook kan verknoeien" - en de knop blijft uit tot dat vinkje
staat; zowel bij Verplaatsen naar map als in de editor. Zonder sleutel is
de map verborgen in Trainen en in de keuzes, niet verwijderd: met de
sleutel komt ze terug. Wie de map verwijdert, zet de routines erin op het
hoofdniveau, buiten bereik van de coach. Een kopie van een routine uit de
map blijft in de map, zoals elke kopie in de map van het origineel blijft.

**Vorige versies.** Voor elke wijziging door de coach, en voor elk
terugzetten, wordt de routine bewaard in `routine_versions` (naam, notitie,
oefeningen en sets als JSON; niet de map en de kleur, want terugzetten
verandert wat erin zit, niet waar ze staat). Twintig per routine, de
oudste gaan eerst; ze gaan mee weg met de routine. Terugzetten bewaart
eerst de routine zoals ze nu is, dus ook dat is ongedaan te maken. Een
oefening die intussen verwijderd is, valt eruit in plaats van het hele
terugzetten te laten mislukken, en de melding zegt hoeveel.

**Wat de coach zelf doet.** Twee nieuwe opzoekingen. `coach_routines` leest
de routines in de map, set per set. `save_coach_routine` maakt er een, of
vervangt de inhoud van een die er staat - het enige in de coach dat
schrijft. Het weigert, met een fout die het model kan rechtzetten:
- een routine buiten de map, ook als de naam klopt: alleen wat in de map
  staat, en dat wordt gecontroleerd in de code, niet gevraagd aan het model;
- een oefening die niet exact zo heet (hoofdletters niet meegerekend):
  "bench" is geen naam als er drie bench presses zijn, en een verkeerde
  oefening in een routine valt pas op in de zaal;
- onmogelijke waarden (meer dan 100 herhalingen, meer dan 500 kg), meer
  dan 20 oefeningen of 12 sets per oefening;
- een nieuwe routine met de naam van een die er al staat.
Het model geeft altijd de hele routine zoals ze moet worden: een lijst
wijzigingen toepassen op een routine die het niet ziet, is vragen om
fouten. Voor elke aanpassing wordt de vorige versie bewaard, met als
notitie de zin waarin de coach zegt wat hij deed.

In het gesprek staat een kaart "Gemaakt door de coach" of "Aangepast door
de coach", met die zin, de oefeningen en een knop naar de routine - geen
knop om toe te voegen, want het staat er al. `propose_routine`, de kaart
met een knop, is weg: twee manieren om een routine te maken, waarvan de
ene niet aan te passen is, maakt het model onzeker over welke het moet
nemen. Kaarten van toen blijven gewoon werken. Een oefening voorstellen
blijft wel een kaart met een knop: een nieuwe oefening komt in de
catalogus, en daar heeft de coach niets te schrijven.

De vaste instructies werden er korter van (4150 tekens zonder naam), niet
langer: dezelfde regels, in minder woorden.

## 177. Een hint per oefening

Gevraagd na een voorbeeld: bij elke oefening in een lopende training wat je
vandaag probeert, op basis van de vorige keer, met een schakelaar om het uit
te zetten.

**De regel: dubbele progressie.** Gemeten aan de afgevinkte werksets van de
vorige keer, op het zwaarste gewicht (een lichtere set erna - een back-off,
een piramide - is niet waar de volgende stap aan gemeten wordt):
- elke set haalde het doel, RPE hoogstens 8,5 of niet ingevuld: een stap
  zwaarder, zelfde doel;
- niet elke set haalde het: zelfde gewicht, mik op het doel;
- elke set haalde het, maar RPE 9 of hoger: nog eens hetzelfde. In het
  voorbeeld stond "9,5 of 10"; een 9 laat ook maar één herhaling over, en
  dan meteen zwaarder is de stap die een plateau maakt;
- zonder gewicht: één herhaling meer als alle sets even goed waren, anders
  eerst alle sets naar de beste; een houding: vijf seconden langer;
- geen hint de eerste keer, bij een PR-poging (die heeft haar eigen
  ladder), voor geassisteerd en cardio, en zodra er geen open werkset meer
  is.
Het doel is het hoogste aantal herhalingen van de werksets in de routine
van de training; zonder routine of zonder doel het beste van de vorige keer.

**De stap.** Wat je bij die oefening gewoonlijk bijlegt: het kleinste
verschil tussen de gewichten die je er het afgelopen jaar op gebruikte,
vanaf drie verschillende (één verschil is nog geen gewoonte), en gewichten
minder dan een halve kilo uit elkaar tellen als één - 60,25 naast 60 is een
afronding of een tikfout. Anders: twee keer je kleinste schijf op een
stang, 2 kg bij dumbbells, 2,5 kg bij machines en kabels. Wie in pond
traint, krijgt zo vanzelf zijn eigen stap.

**Invullen, niet afvinken.** De knop zet het gewicht en de herhalingen in
de open werksets, zoals sets overnemen dat doet; de opwarming blijft zoals
ze was, en afvinken blijft van jou. Zonder tik verandert de hint niets.

**Uit te zetten** in de workout-voorkeuren, onder Tijdens een training
(schema v43, `app_settings.progression_hints`, standaard aan - ook voor wie
al een database had).

## 178. De geschiedenis van een oefening: de nieuwste 200

Gevonden tijdens het werk aan stilstand herkennen, niet door een melding:
`exerciseSessions`, wat de tabbladen Geschiedenis en Grafieken van een
oefening lezen, nam hoogstens 200 keren - maar zette die limiet op de
`workout_exercises` vóór er op datum gesorteerd werd. De database gaf dan
de eerste 200 rijen die ze tegenkwam, in de praktijk de oudste, en de
nieuwste keren vielen weg zodra een oefening meer dan 200 keer gedaan was
(twee keer per week: na een jaar of twee). Een training die nog bezig was,
nam ook een plaats in. Sorteren, alleen afgewerkte trainingen nemen en
afkappen gebeurt nu in de query zelf. De test voert 205 keer in, oudste
eerst zoals een echt logboek groeit, en faalde op de code van daarvoor.

## 179. De namen van de metingen, voor de coach

De beschrijving van `body_measurements` vertelde de coach dat de soorten
`arm_left`, `thigh_left`, `calf_left` (en rechts) en `height` heetten. Bewaard
worden ze als `left_arm`, `left_thigh`, `left_calf`, en lengte staat niet
bij de metingen maar in het profiel. Vroeg de coach gericht naar een
armomtrek, dan vond `WHERE type = ?` niets en zei hij dat er geen metingen
waren. De lijst komt nu uit `MeasurementType` zelf, zodat ze niet meer kan
afdrijven, en de oude schrijfwijze wordt nog omgezet: een eerder gesprek
kan het model die geleerd hebben.

## 180. De indexen die een migratie nooit maakte

Gevonden bij het bijwerken van DATA_MODEL.md: drift's `createTable` maakt een
tabel zonder haar indexen, alleen `createAll` bij een nieuwe installatie maakt
ze. De migraties van v29 (`soreness_checks`), v30 (`sleep_entries`) en v33
(`cardio_sessions`) riepen alleen `createTable` aan, dus elke database die van
daarvoor migreerde - die op de gsm van de gebruiker - miste drie indexen. Het
kostte alleen snelheid op kleine tabellen, vandaar dat niemand het merkte.

Schema v44 maakt elke index die het schema declareert aan met
`CREATE INDEX IF NOT EXISTS`, en laat staan wat er al is: ook een index die in
de toekomst op dezelfde manier vergeten wordt, is dan op één plek op te
lossen. Een nieuwe test vergelijkt de indexen van een gemigreerde
v1-database met die van een verse; die faalde op de code van daarvoor en
laat zo'n vergetelheid voortaan meteen zien.

## 181. Een weekoverzicht

Gevraagd na een voorbeeld: elke zondagavond je week op een rij, met een
melding (aan, met een schakelaar), en een voorstel van de coach dat hij
klaarzet maar niet zelf doorvoert. In drie stappen; dit is de eerste: het
scherm.

**Waar.** Onder Voortgang, *Weekoverzicht*, een week per keer zoals de andere
weekschermen. Wordt telkens uit het logboek berekend, zodat een training op
zondagavond er nog in staat.

**Gepland tegenover gedaan.** Per routine met weekdagen: zoveel keer gepland,
zoveel keer gedaan (trainingen uit die routine, op welke dag ook). Een dag
telt pas als gemist als hij voorbij is - vandaag nog niet. Kwam de routine
die week helemaal niet, dan staan de dagen erbij ("Pull van vrijdag niet
gedaan"); kwam ze minder vaak dan gepland, dan alleen het aantal, want welke
dag er dan ontbrak is niet te zeggen. De planning is die van nu: hoe een
routine vorige maand gepland stond, wordt nergens bewaard.

**Sets per spiergroep** tellen de afgevinkte werksets per primaire spier,
tegenover het gemiddelde van de vier weken ervoor. Achter blijft een spier
onder 70% van haar gewoonte, en alleen vanaf vier sets per week gewoonlijk.

**Records** zijn de records uit die week die nog altijd staan: de tabel
bewaart per oefening en soort alleen het beste, dus een record dat dezelfde
week verbeterd werd, staat er één keer. Per oefening het record dat het meest
zegt: geschatte 1RM, dan zwaarste gewicht, dan herhalingen.

**Stilstand** zijn de oefeningen die aan het einde van de week stilstonden,
en de oefeningen die er bij het begin stilstonden, die week gedaan werden en
niet meer stilstaan: "weer vooruit". Daarvoor rekent `findPlateaus` nu alleen
met sessies tot het gevraagde moment; gevraagd naar de maandag, telde een
latere sessie van die week anders al mee.

**Herstel**: de gemiddelde nacht en slaapscore, HRV, rusthartslag en stappen
van die week, tegenover de vier weken ervoor (de nachten als gemiddelde,
HRV en rusthartslag als mediaan, zoals overal).

**De coach over je week** (stap twee). Met een sleutel staat er een kaart op
het weekoverzicht. De coach schrijft in hoogstens vier zinnen wat goed ging,
wat achterbleef - alleen als het in de feiten staat - en eindigt met één
zin die begint met "Volgende week:". Hij krijgt de feiten van de week als
JSON en geen tools, zoals bij het ochtendrapport: één aanvraag per week, die
meetelt in de daglimiet en de balk van vandaag. Zijn tekst wordt bewaard
(schema v45, `week_reviews`, één rij per week, met wat hij te zien kreeg);
de cijfers op het scherm worden telkens opnieuw berekend.
*Laat de coach het aanpassen* zet zijn voorstel klaar in een nieuw gesprek
- de zin met "Volgende week:", of zijn hele tekst als die er niet is -
met de vraag het in de routines van de map Coach te verwerken. Versturen
doet de gebruiker; aanpassen doet de coach in het gesprek, met de vorige
versie bewaard. Een week die nog loopt, krijgt pas een tekst vanaf
zondag 20:00.

**Zondagavond om acht** (stap drie). Een wekker zoals die van het
ochtendrapport (`AndroidWeekAlarm`, id 7302, exact), die elke zondag om 20:00
het weekoverzicht maakt en meldt: met de tekst van de coach als die er is,
anders de cijfers ("64 sets · 2 records · 7 u 5 slaap per nacht"). Een tik
opent de week waarover het ging, ook als je pas maandag tikt. Het loopt
zoals het ochtendrapport: eerst de wekker van volgende zondag, dan aan de
open app overgeven als die er is, met een pincode alleen een melding dat het
klaarstaat, en anders de database zelf openen. Elke week krijgt een rij in
`week_reviews`, ook zonder coach - dat is wat voorkomt dat het na een
ontgrendeling nog eens gemaakt wordt.

Standaard aan, met een schakelaar in de workout-voorkeuren (schema v46,
`app_settings.week_review_notify`). Omdat het voor iedereen aan staat, zet
de eerste ontgrendeling na de update de wekker; aan het toestemmen van
meldingen raakt dat niet - wie ze nooit toeliet, ziet het overzicht onder
Voortgang. Na een ontgrendeling wordt de week van de laatste zondagavond nog
gemaakt als dat niet gebeurde, tot twee dagen erna; de wachtende melding
wordt dan vervangen, en zonder wachtende melding komt er geen nieuwe. De
open app luistert op een eigen naam (`fitlog.week`); `handOffToOpenApp`
neemt de naam nu als argument.

Geen import uit Health Connect vlak ervoor, anders dan bij het ochtendrapport:
de nachten van de week kwamen al binnen, en de stappen van zondag zijn om acht
uur 's avonds toch nog niet af.

## 182. Een routine als kaart, met een startknop

De lijst onder Trainen telde oefeningen en sets, en dat zegt weinig als je
kiest wat je vandaag doet. Elke routine is nu een kaart met haar kleur als
streep langs de kant (in plaats van een bolletje), de spiergroepen die ze
traint ("Borst · Schouders · Triceps", hoogstens drie, die met de meeste
sets eerst; bij gelijkstand de volgorde waarin de routine ze tegenkomt), en
daaronder de dagen, het aantal oefeningen, een geschatte duur en wanneer je
ze laatst deed. Het aantal sets staat alleen nog op de pagina van de routine.

**De duur** (`estimatedRoutineMinutes`, `lib/core/calc/routine_time.dart`)
is een schatting om tussen routines te kiezen, geen belofte: 40 seconden per
set, of de duur die een set zelf heeft (een plank, een hold); daarna de rust
die de oefening in de routine heeft, anders je eigen standaardrust; een
minuut om naar de volgende oefening te gaan; geen rust na de allerlaatste
set. Afgerond op vijf minuten en minstens vijf, en getoond als "±20 min",
zodat niemand er een stopwatch naast legt. Opwarmsets tellen mee, want ze
staan in de routine en je doet ze.

`watchRoutines` haalt daarvoor in één tweede query elke geplande set op met
haar spier en rust, en kijkt nu ook naar `exercises`: wie de spiergroep van
een oefening verandert, ziet de kaart meteen mee veranderen.

**De ▶-knop** start de routine zonder ze eerst te openen. Een tik op de
kaart opent ze nog steeds. Het starten zelf (`startRoutine`,
`routine_start.dart`) is wat de pagina van de routine al deed en deelt die
nu: loopt er al een workout, dan vraagt het of je daarmee verder wilt in
plaats van een tweede te beginnen. Een routine zonder oefeningen heeft een
uitgeschakelde knop.

## 183. De bovenkant van Trainen, en zoeken

Bovenaan stonden vier losse icoontjes (nieuwe map, scannen, oefeningen) en
een knop "Lege workout starten". Nu:

- **Eén kaart bovenaan**, alleen als er iets te zeggen is. Loopt er een
  workout, dan die ("Workout loopt", met "Ga verder"): er kan er maar één
  lopen en het is die waar je middenin zat. Anders de routine die je schema
  vandaag heeft en die je nog niet deed ("Vandaag gepland", met haar
  spiergroepen, de geschatte duur en "Start"), en de andere van vandaag op
  één regel eronder. Het plan is dat van het Start-tabblad
  (`todayPlanProvider`), zodat de twee nooit iets anders zeggen. Zonder
  schema geen kaart: de favorieten en de suggestie van het Start-tabblad
  horen hier niet, want hieronder staan ze al allemaal.
- **Twee knoppen met tekst**: "Lege training" en "Oefeningen". Een lege
  training starten met een lopende workout vraagt nu ook of je daarmee verder
  wilt (`startSession`), in plaats van dat de knop een tweede probeert te
  starten.
- **Nieuwe map en Routine scannen** onder ⋮: allebei zelden gebruikt.
- **Zoeken** (het vergrootglas): op de naam van een routine, van de map
  waarin ze staat, of een spiergroep die ze traint, zonder op hoofdletters te
  letten. Het is een filter op dezelfde lijst, geen platte lijst met
  resultaten: de map blijft boven haar routines staan, zodat twee routines
  met dezelfde naam (de Push met Jan en die met Piet) uit elkaar te houden
  blijven. Wie de naam van een map typt, ziet alles wat erin zit; mappen
  zonder treffer verdwijnen zolang je zoekt. De kaart en de knoppen bovenaan
  maken plaats voor het zoekveld.

## 184. Mappen die dichtklappen

Wie met verschillende mensen traint, heeft al snel een map per maat, en die
van wie je deze maand niet ziet, staat in de weg. Een tik op de naam van een
map klapt ze dicht of open; ernaast staat hoeveel routines erin zitten, zodat
een dichte map nog zegt wat ze bevat.

Dat het dicht blijft, ook na het afsluiten van de app, kost één kolom:
`routine_folders.is_collapsed` (schema v47, standaard open, zodat elke map
er na de update bij staat zoals voorheen). Bij het voorstel stond dat er
geen databasewijziging nodig was; dat klopte voor alles behalve dit. Een map
die bij elke start weer openklapt, is geen map die je dicht kunt doen, en de
app bewaart niets buiten de versleutelde database.

Zoeken kijkt ook in dichte mappen en toont wat het vindt, zonder de map
daarvoor open te zetten: na het zoeken staat ze nog zoals je haar liet.

De map van de coach heeft het robotje ervoor, zoals de coach overal elders
in de app. De regel "De coach mag deze routines aanpassen" onder de map
staat nu bovenaan haar menu, met waar je een wijziging terugzet; alleen een
lege map van de coach zegt onder de naam nog wat je ermee kunt.

## 185. Een tekstveld loslaten

Op Android houdt Flutter een tekstveld vast tot iets anders de focus vraagt.
Een tik ernaast, of de terug-veeg die alleen het toetsenbord sluit, liet de
cursor knipperen, en een pagina waar je naar terugkeerde gaf de focus terug
aan dat veld - met het toetsenbord erbij. Nu laten twee dingen het veld los,
voor de hele app op één plek (`ReleaseFieldFocus`, in `appBuilder`):

- **Een tik buiten het veld.** Een tik, geen veeg: een vinger die beweegt
  (verder dan `kTouchSlop`) leest de pagina, en dan blijft het veld. Dit is
  het patroon dat Flutter zelf aanraadt, via `EditableTextTapOutsideIntent`
  en `EditableTextTapUpOutsideIntent`; standaard doet Flutter dit alleen op
  desktop en het web. Een tik in een ander veld geeft dat de focus, zoals
  het hoort.
- **Het toetsenbord dat sluit terwijl een veld de focus heeft.** Gezien aan
  de onderrand van het scherm (`viewInsets`) die terug naar nul gaat.

Wat bij een veld hoort, telt mee als het veld: de verstuurknop van de coach
staat in een `TextFieldTapRegion`, zodat het toetsenbord na een vraag open
blijft voor de volgende, zoals in elke chat. De knoppen in een veld zelf (het
kruisje om te wissen) horen er al bij.

Er bewaart geen enkel veld iets bij het verliezen van de focus; loslaten kan
dus niets kwijtmaken. De widgettests draaien nu in dezelfde `appBuilder` als
de app, zodat ze dit gedrag ook hebben.

## 186. Oefeningen verslepen: eerst inklappen

Een oefening oppakken om de volgorde te wijzigen, liet ze meteen helemaal
naar onderen schieten, tijdens een workout en in de routine-editor. Een
herschikbare lijst scrolt vanzelf zolang wat je vasthoudt over de rand van
het scherm steekt; een kaart met al haar sets is hoger dan wat er onder je
vinger nog van het scherm over is, dus de lijst scrolde door tot het einde,
en de oefening viel daar neer.

Nu klappen alle kaarten in tot één regel (foto, naam, aantal sets) zodra je
er een oppakt, voor beide schermen hetzelfde (`ReorderableCards`):

- **De regel die je vasthoudt, blijft onder je vinger.** De andere schuiven
  rond haar dicht. Pas als ze ingeklapt op haar plaats staat, begint het
  slepen: de lijst neemt de grootte van wat je vasthoudt op dat moment, en
  dat moet de ingeklapte zijn. Daarvoor is er een eigen sleepherkenner die
  pas aan de lijst doorgeeft dat het slepen begint als het inklappen klaar
  is (`_FoldFirstDrag`).
- **De hele volgorde past op het scherm**, dus scrollen hoeft bijna nooit.
  Gebeurt het toch, dan alleen aan de rand, zoals het hoort.
- **Loslaten klapt alles weer open**, met de oefening die je verplaatste op
  de plek waar je haar losliet.
- **Wat in een kaart staat, blijft staan.** Ingeklapt is een kaart verborgen,
  niet weg: een half getypte notitie is er nog als ze openklapt.

Daarbij zijn de twee schermen gelijkgetrokken: dezelfde greep (⠿, de editor
had ≡), en de opgepakte oefening is in beide een kaart met een schaduw. In de
editor werd ze een witte balk over de hele breedte, de standaard van een
`ReorderableListView`. De sleutel van een oefening in de editor is nu de
oefening zelf en niet haar plaats, zodat ze bij het verslepen dezelfde blijft.

## 187. Instellingen, geordend

*Workout-voorkeuren* was een rommelzak geworden: twaalf onderwerpen op één
lange pagina, van de rusttimer tot het thema, met opwarmen en RPE onder het
kopje *Rusttimer*. De omschrijving in het overzicht noemde er vier, dus wat
er nog meer stond, vond je alleen door te scrollen. Het ochtendrapport stond
dan weer bij Health Connect, terwijl het weekoverzicht bij de
workout-voorkeuren stond.

De regel is nu: één scherm, één onderwerp, en een instelling staat waar je
ze zoekt. Het overzicht is gegroepeerd naar wat je aan het doen bent:

- **Trainen**: *Training* (rusttijd; tijdens een training opwarmen, RPE en de
  hint; PR-pogingen; stang en schijven) en *Eigen keuzelijsten*.
- **Herstel**: *Herstel* (slaapfasen, alcohol) en *Health Connect*.
- **App**: *Meldingen* (alles wat piept of meldt: einde rust, het klikje bij
  een set, records, het ochtendrapport, het weekoverzicht), *Weergave en
  eenheden*, *Startscherm*, *AI-coach* en *Beveiliging*.
- **Gegevens** en **Over** zoals voorheen.

Het ochtendrapport werkt zonder Health Connect (het gebruikt het alleen als
het er is), dus het staat nu bij de meldingen; Health Connect wijst ernaar.
Het thema en de eenheden kies je met een rij knoppen die de hele breedte
deelt, zoals de andere keuzes, in plaats van in een blad of naast de titel.
*Startscherm* zegt nu dat het het Start-tabblad opent, want dat doet het.

Geen databasewijziging: alleen waar de schakelaars staan, is veranderd.

## 188. Wissen in een gevarenzone

*Alle gegevens wissen* stond in het overzicht van de instellingen, tussen
*Back-up en export* en *Over FitLog*. Het was goed beveiligd (twee keer
bevestigen, WISSEN typen), maar wat niet terug te draaien is, hoort niet
tussen wat je vaak gebruikt. Het staat nu helemaal onderaan *Back-up en
export*, onder *Gevarenzone*, met de raad om eerst een back-up te maken. De
bevestigingen zijn dezelfde. De omschrijving in het overzicht zegt dat
wissen daar staat.

## 189. Profiel is wie je bent

Wat de app over jou weet, stond op twee plaatsen: leeftijd, geslacht en
lengte op Profiel, maar hoe je je zaal beschrijft bij de instellingen van de
coach, en je lichaamsgewicht alleen onder Voortgang → Metingen. De regel is
nu één plek per gegeven, en voor wie je bent is dat Profiel → Gegevens:

- **Lichaamsgewicht**: de laatste meting met haar dag; een tik voegt er een
  toe. Het is geen tweede plek waar een gewicht staat, maar de laatste van je
  metingen.
- **Waar je traint**: dezelfde beschrijving in je eigen woorden, nu hier.
  Het veld in de database heet nog `coach_gym` (v41); een kolom hernoemen
  voor een label is het risico van een migratie niet waard.

De coach-instelling beslist alleen nog of de coach dit mag zien. De
schakelaar heet nu *Je profiel delen* en zegt wat er mee zou gaan. Dat
betekent één verandering in gedrag: de coach leest hoe je je zaal beschreef
alleen nog als je je profiel deelt. Welke oefeningen en welk materiaal je de
laatste weken echt gebruikte, blijft hij zien - dat is je training, en die
ziet hij altijd.

## 190. Onderaan Profiel: wat nog meer van jou is

Het blok *Meer* onderaan Profiel bevatte alleen *Instellingen*, een tweede
weg naar wat het tandwiel rechtsboven al opent. Het heet nu *Meer van jou*
en brengt je naar je persoonlijke records, je lichaamsmetingen en je
voortgangsfoto's: wat over jou gaat, op de plek waar je jezelf bekijkt. Die
schermen horen bij Voortgang; ze openen er zoals vanaf het Start-tabblad.

## 191. Mijlpalen in plaats van badges

Profiel had vijf vaste badges, aan of uit: je zag niet hoe ver de volgende
was, *10 workouts* had als icoon een "2" (`Icons.looks_two`), en *4 weken op
rij* keek naar de reeks die nu loopt - de badge verdween weer de week dat een
reeks brak.

Nu zijn het vier mijlpalen met stappen (`lib/core/calc/milestones.dart`):

- **Workouts**: 1, 10, 25, 50, 100, 250, 500.
- **Langste reeks**, in weken op rij: 4, 12, 26, 52. Het is de langste reeks
  ooit (`longestStreakWeeks`), niet de huidige: wat je haalde, blijft van jou.
- **Getild**: 10, 100, 500 en 1000 ton, in je eigen eenheid getoond.
- **Records**: 1, 10, 25, 50, 100, geteld als de records die nu op je naam
  staan, zoals het recordscherm ze toont.

Bij elk staat hoeveel stappen je haalde ("3 van 7"), een balk naar de
volgende en wat er nog ontbreekt ("37 workouts · nog 13 tot 50 workouts").
De balk loopt van nul tot de volgende stap, niet van de vorige: 37 van 50 is
dan een balk die voor driekwart vol is, zoals de woorden eronder.

## 192. Eigen schijven, en lb-schijven

De schijven kon je alleen aanvinken uit een vaste lijst van 25 tot 1,25 kg.
Een microschijf van 0,5 kg kon er niet bij, en wie in lb traint, zag
omgerekende kilo's ("44 lb" voor een schijf van 20 kg) in plaats van de 45 lb
die in zijn zaal liggen.

Nu toont de lijst de standaardset van je eenheid (`standardPlatesKg`): in kg
25 tot 1,25 kg, in lb 45, 35, 25, 10, 5 en 2,5 lb. Met *Schijf toevoegen*
zet je er een eigen schijf bij; die staat er tot je ze weghaalt. Wijkt je
set af van de standaard, dan zet *Standaardset terugzetten* die terug - wat
je nodig hebt na het wisselen van eenheid.

Alles blijft in kilogram bewaard, ook een lb-schijf (45 lb is 20,4117 kg).
De schijvenberekening rekent met een marge van een gram, dus 135 lb op een
stang van 45 lb komt nog altijd uit op één 45 per kant. Twee schijven zijn
dezelfde als ze minder dan een gram verschillen (`samePlate`), wat de afronding
van een omrekening opvangt.

## 193. Een automatische back-up, elke week

Een back-up maakte je alleen met de hand. Gegevens die maar op één toestel
staan, zijn één ongeluk van weg - en dat ongeluk is al eens gebeurd.

Nu kies je onder *Back-up en export* één keer een map, en zet FitLog er elke
week een versleutelde back-up in (`AutoBackup`):

- **Een map die jij kiest**, via het opslagkader van Android
  (`ACTION_OPEN_DOCUMENT_TREE`). FitLog krijgt alleen toegang tot die ene map,
  heeft geen opslagtoestemming nodig, en de map staat buiten de app: na het
  verwijderen of wissen van de app is de back-up er nog. Een map die je gsm
  naar de cloud kopieert, brengt ze ook van de gsm af - zonder dat FitLog zelf
  iets verstuurt. De Kotlin-kant staat in `MainActivity` (kanaal
  `be.fitlog.app/folders`): kiezen, schrijven, oplijsten, verwijderen en de
  toegang teruggeven, het werk met bestanden buiten de hoofdthread.
- **Als de app open is en ontgrendeld**, twintig seconden na het ontgrendelen,
  wanneer de laatste back-up een week oud is - ook een die je zelf maakte.
  Niet op de achtergrond: met een pincode is de database dan dicht, en de
  back-up heeft de sleutel en de herstelzin nodig. Twintig seconden, omdat
  ze de database en alle foto's inpakt, en de eerste ogenblikken na het
  openen van jou zijn.
- **De laatste drie** automatische back-ups (`FitLog-auto-JJJJ-MM-DD.fitlog`)
  blijven; oudere gaan weg. Wat er verder in de map staat, ook je eigen
  back-ups, blijft onaangeroerd.
- **Lukt het niet** (map weg, toegang ingetrokken), dan wordt het tijdstip
  van de laatste back-up teruggezet: een back-up die niet in de map kwam, is
  geen back-up, en de herinnering op het Start-tabblad blijft tellen. Het
  scherm zegt dat de map niet meer bereikbaar is.
- **De eerste komt meteen** als je de map kiest: zo zie je dat het werkt.

De map staat in `app_settings.auto_backup_folder` (v48), als de content-URI
die Android gaf. Uitzetten maakt die leeg en geeft de toegang terug. De
handmatige back-up en de automatische maken het bestand op dezelfde manier
(`backupMakerProvider`).


## 194. Eén plek voor records, metingen en foto's

Na beslissing 190 stonden je records, metingen en foto's twee keer: onder
*Profiel → Meer van jou* en onder *Voortgang → Meer*. Twee wegen naar
hetzelfde maken een app groter zonder dat je er iets mee wint.

Nu heeft elk één plek. Je **persoonlijke records** en je
**lichaamsmetingen** gaan over jou en staan op Profiel; je
**voortgangsfoto's** staan onder Voortgang, waar je je verandering bekijkt.
De gewichtsgrafiek op Voortgang blijft naar je metingen wijzen: dat is geen
tweede lijst, maar wat er gebeurt als je op de grafiek tikt. De records op het
Start-tabblad blijven ook naar het recordscherm leiden, om dezelfde reden.

## 195. Een nieuw merkteken: een stang met oplopende schijven

De F uit één lint (31) was een letter: herkenbaar als de F van FitLog, maar
zonder iets van wat de app doet. Het nieuwe merkteken is een stang van opzij,
met drie schijven die van klein naar groot oplopen, een kraag, en naast de
grootste schijf een amber vonkje. De stang en de schijven zijn de zaal, het
oplopen is het logboek - wat je heft, gaat omhoog - en het vonkje is de coach.
Een versie met een hartslaglijn voor gezondheid is geprobeerd en weggelaten.

Van opzij, omdat een schijf van voren een ring is, en een ring op zich voor
alles kan staan wat rond is. Een eerdere poging met een ring op een streep
werd ook niet als schijf op een stang gelezen.

Wat er verder mee veranderde:

- **Twee tonen.** In de app tekent `FitLogMark` zonder tegel op het oppervlak
  eronder, en kiest de tonen bij het thema: op donker een lichte stang
  (`#7BA9FF`) en het record-amber, op licht een diepere stang (`#2A5BD7`) en
  een diepere amber (`#E8940A`). De lichte stang en het felle amber
  verdwijnen op wit; de diepere tonen zakken weg op zwart. De schijven blijven
  het accent.
- **Een donkere tegel op het beginscherm.** Een launcher heeft één icoon voor
  een licht en een donker beginscherm samen; Android kent geen donkere variant
  van een app-icoon. Het icoon staat op `#10141C`, met de tonen voor donker:
  daar staan stang, schijven en vonkje het duidelijkst los van elkaar en van
  de ondergrond. De F stond op wit.
- **De veilige zone van 66dp.** De F werd geschaald tot de hoeken van zijn
  omhullende vierkant binnen de cirkel van 72dp vielen (31), omdat die hoeken
  leeg waren. Het verste punt van dit teken is de punt van het vonkje, en die
  is inkt: de launcher zou hem als eerste afknippen. Het teken past nu binnen
  de 66dp die elke vorm van launcher heel laat (`FitLogMarkPainter.glyphReach`).

De werkwijze uit 31 blijft: één painter, en `tool/render_app_icon.dart` tekent
er de iconen mee. De website (`docs/index.html`) tekent hetzelfde teken in SVG,
met de tonen van het thema van de bezoeker.

## 196. Eén periode voor heel Voortgang

Voortgang toonde het volume en de workouts van de laatste acht weken, en je
gewicht van altijd: drie grafieken, elk met een eigen bereik, en geen manier om
verder terug te kijken. Nu kies je bovenaan *4 weken*, *3 maanden* of *1 jaar*,
en volgt alles eronder die ene keuze (`ProgressPeriod`).

- **Een jaar in maanden.** Tweeënvijftig weekbalken passen niet op een
  telefoon van 360dp breed, twaalf maandbalken wel, en ze zeggen hetzelfde.
  Bij dertien weken staat er een datum onder elke derde balk, bij een jaar
  onder elke tweede, geteld vanaf de nieuwste: die heeft er altijd een.
  Dertien datums naast elkaar schoven over elkaar heen.
- **Eerst de totalen.** Workouts, sets en volume van de periode staan boven
  de balken waaruit ze opgeteld zijn: de keuze moet iets zichtbaar
  veranderen, ook zonder balken te vergelijken.
- **Het gewicht.** De laatste meting blijft de laatste, ook als ze van voor
  de periode is. Het verschil en de lijn gaan over de periode, en het
  verschil zegt waarvandaan: *Sinds 18 sep*. Staat er in de periode geen
  meting, dan zegt de grafiek dat, in plaats van *Nog geen gegevens*.
- **Geen instelling.** De keuze blijft zolang de app open is, ook als je van
  tabblad wisselt, en begint op drie maanden. Het is een manier van kijken,
  geen voorkeur om in de database te bewaren. Drie maanden: lang genoeg voor
  een lijn die iets zegt, kort genoeg dat vorige winter haar niet platdrukt.
- **Staat stil volgt de periode niet.** Of een oefening stilstaat, meet de
  app over zijn eigen weken (173). De kaart staat daarom boven de keuze.

Het volumeblok op het Start-tabblad blijft acht weken: het is een blik, geen
plek om rond te kijken.

## 197. Je hoofdoefeningen bovenaan Voortgang

Voortgang zei hoeveel je deed, niet of je sterker werd: dat stond per
oefening op haar eigen pagina, een tik dieper, voor wie wist waar te kijken.
Nu staan onder *Hoofdoefeningen*, meteen onder de keuze van de periode, de
vier oefeningen die je in die periode het vaakst deed (`liftTrends`).

- **Hetzelfde getal als Staat stil.** Elke sessie wordt één getal zoals bij
  het stilstaan (173): het geschatte 1RM van de beste set, zonder gewicht de
  meeste herhalingen, bij een plank de langste tijd, en met één arm alleen
  vergeleken met één arm. Twee plekken die elk iets anders vooruitgang
  noemen, zouden elkaar tegenspreken.
- **Het vaakst gedaan, niet het zwaarst.** Wat je vaak doet, is waar je op
  traint. Bij een gelijk aantal gaat de laatst gedane voor, daarna het id,
  zodat de volgorde niet verspringt. Minstens twee sessies: één sessie is
  een getal, geen richting. Geassisteerd werk en cardio vallen weg zoals bij
  het stilstaan; een gearchiveerde oefening ook, en dan schuift de volgende
  op.
- **Het beste van twee tegen het beste van twee.** De vooruitgang is het
  beste van de laatste twee sessies tegenover het beste van de eerste twee,
  pas vanaf vier sessies, zodat beide kanten nooit dezelfde sessie zijn. Eén
  lichte dag aan het eind of een uitschieter aan het begin beslist zo niet
  over de hele periode. Wat na afronding nul is, heet *Gelijk*. Achteruit
  staat in grijs en niet in rood: een periode van herstel is geen fout, en
  het rood is in de app voor wat niet ongedaan kan.
- **Een lijntje, geen grafiek.** Per oefening een lijn door elke sessie, een
  stap per sessie, zonder assen: de vorm zegt genoeg, het getal staat ernaast,
  en de echte grafiek is een tik verder (op het tabblad *Grafieken*).

Een oefening die stilstaat en die je vaak doet, staat zowel onder *Staat
stil* als onder *Hoofdoefeningen*. Dat is zo bedoeld: het ene is wat er te
doen valt, het andere het overzicht.

## 198. Sets per spiergroep over de periode

Of je benen of je rug achterbleven, zag je alleen in het weekoverzicht, een
week per keer. Onder *Sets per spiergroep* staan nu je werksets per week per
spiergroep over de gekozen periode (`muscleSetsPerWeek`), met een streepje
voor de even lange periode ervoor.

- **Geteld zoals in het weekoverzicht.** Elke afgewerkte set die geen
  opwarmset is, op de primaire spiergroep van de oefening. Secundaire
  spieren tellen niet mee: een halve set triceps bij elke bankdruk maakt de
  lijst langer, niet duidelijker, en het weekoverzicht en de coach tellen ook
  zo. Twee schermen die verschillend tellen, spreken elkaar tegen.
- **Per week, en door dezelfde weken gedeeld.** Zo zijn vier weken en een
  jaar met elkaar te vergelijken, en met wat je ergens leest over sets per
  week. Ook de periode ervoor wordt gedeeld door de weken van deze periode
  tot nu: anders zou een periode die maandag begon altijd achterlopen op de
  vorige.
- **Wat je niet meer deed, staat er ook.** Elke spiergroep uit de periode of
  de periode ervoor staat erin, met 0 als je ze niet meer trainde. Dat is
  precies de spiergroep die je moet zien, en ze zou ontbreken als alleen de
  periode telde.
- **Dezelfde regel voor achterblijven.** Onder zeven tiende van een gewoonte
  van minstens vier sets per week, zoals in het weekoverzicht. De regel
  (`laggingBehind`) en de balken (`MuscleBars`) staan nu in `core`, en het
  weekoverzicht gebruikt dezelfde.
- **Op een halve set.** Een tiende van een set per week zegt niets.

## 199. Meer, opgeruimd

Onderaan Voortgang stonden vijf ingangen in de volgorde waarin ze er
bijkwamen, en alleen *Herstel* zei iets over hoe het ervoor stond. Nu staat
wat je deed eerst - *Geschiedenis*, dan het *Weekoverzicht* - en wat over je
lichaam gaat erna: *Herstel*, *Voortgangsfoto's*, *Gezondheid*.

Elke ingang zegt in één regel hoe het ervoor staat, zoals *Herstel* al deed:
hoeveel workouts en wanneer de laatste, hoeveel deze week, hoeveel foto's en
wanneer de laatste. Een rij die alleen een naam heeft, moet je openen om te
weten of er iets nieuws is. *Gezondheid* houdt zijn beschrijving: wat er
staat, hangt af van wat Health Connect levert, en daar is geen kort getal
voor. Zolang de getallen laden, staat er een lege regel, zodat de rijen niet
verspringen als ze binnenkomen.

## 200. Een app-icoon naar keuze, los van het thema

De vraag was of het icoon op het beginscherm het thema van de app kan volgen.
Niet goed: Android kent geen app-icoon dat zelf meewisselt met donker en
licht, en een app kan alleen van icoon wisselen terwijl ze draait. Bij
*Systeem* zou het icoon achterlopen tot je de app opent, en elke wissel sluit
de app (zie verder). Daarom een aparte keuze onder *Weergave en eenheden*:
*App-icoon*, donker of licht, die je één keer maakt.

- **Twee ingangen.** De ingangen in de launcher zijn twee `activity-alias`-en
  van `FitLogActivity`, elk met een eigen icoon. De app zet er één aan en de
  andere uit (`setComponentEnabledSetting`, `DONT_KILL_APP`). Welke aan
  staat, vraagt de app aan Android en staat niet in de database: Android is
  wat het toont, en een back-up op een andere telefoon zou een icoon beweren
  dat die telefoon nooit kreeg.
- **De oude naam blijft.** De activiteit heette `MainActivity`, en een icoon
  op een beginscherm wijst naar die naam. De activiteit heet nu
  `FitLogActivity`, en de donkere ingang draagt de oude naam. Zo blijft het
  icoon bij de update op ieders beginscherm staan; op de emulator nagekeken.
  Een test bewaakt de twee namen in het manifest en in de Kotlin-code.
- **De app start opnieuw op.** Android sluit het venster dat via de
  uitgezette ingang geopend werd. FitLog sluit daarom zelf zijn venster en
  opent zich opnieuw via de nieuwe ingang zodra het oude weg is
  (`onDestroy`). Eerder werkt niet: zolang het oude venster er is, geeft
  Android de start aan dat venster, en sluit het daarna allebei - zo ging het
  twee keer mis op de emulator. De nieuwe ingang gaat aan voor de oude uit,
  zodat er nooit een moment is zonder ingang. Het is een nieuwe start: heb je
  een pincode, dan vraagt FitLog die opnieuw, en de snelkoppelingen onder het
  icoon komen er weer op zoals bij elke start.
- **Wat de launcher doet.** Op de Pixel-launcher bleef het icoon op dezelfde
  plek en kreeg het de nieuwe tekening. Een andere launcher kan het
  weghalen; de vraag vooraf zegt dat, en waar je de app dan terugvindt.
- **Alleen Android.** Op iOS kan een app ook van icoon wisselen, maar met een
  systeemmelding elke keer, en FitLog wordt daar niet gebouwd. Daar staat de
  keuze er niet.

Het lichte icoon is de lichte versie uit 195: de diepere stang en het diepere
amber op een lichte tegel (`#EEF2FA`), getekend door dezelfde painter.

## 201. Tekenen staat uit, en blijft in de code

Een maand lang kon FitLog de begin- en eindpositie van een oefening laten
tekenen, via Hugging Face of Cloudflare (138 tot 151). Bijna elke tekening
moest daarna toch met de hand vervangen worden. Het tekenen staat nu uit voor
de hele app, met één schakelaar (`kImageGeneration`).

- **Niets meer te zien.** Geen sectie *Afbeeldingen* in de instellingen van de
  coach, geen knop *Toevoegen mét tekeningen* op een voorstel, geen *Laten
  tekenen* bij een foto - ook niet voor wie nog een token heeft staan.
- **Niets meer getekend.** De controller en de editor tekenen niet zolang de
  schakelaar uit staat, wie het ook vraagt. Een knop die ergens toch
  opduikt, kan zo geen tegoed kosten.
- **De code blijft.** De twee diensten, de tokens in de database, de stijl
  en de tests: een betalende laag kan het later terugzetten. De tests zetten
  het voor zichzelf aan, zodat de logica niet ongemerkt verroest terwijl
  niemand ze gebruikt.
- **Wat getekend is, blijft getekend.** Een oefening met een getekende
  afbeelding houdt haar regel *Afbeelding getekend door AI* (140): die is nog
  altijd waar.
- **Een opgeslagen token blijft staan**, onzichtbaar. Het weghalen zou iets
  ongedaan maken dat de gebruiker zelf instelde, en het is alleen weer nodig
  als het tekenen terugkomt.

## 202. De foto's maak je in Gemini, met de woorden van de coach

In de plaats van het tekenen (201) komt een knop die het werk deelt: de coach
schrijft wat er op de foto's moet, de gebruiker maakt ze met een beeldmodel
naar keuze. Op een voorstel voor een oefening staat onder *Oefening
toevoegen* nu *Toevoegen met foto's*. Die voegt de oefening toe en toont de
twee prompts, elk met *Kopiëren*, en *Open Gemini*.

- **In het Nederlands.** De gebruiker leest de prompts en past ze aan voor
  hij ze plakt, en Gemini begrijpt Nederlands. De korte Engelse zinnen van
  vroeger waren geschreven voor een tekenmodel dat lange zinnen slecht
  verdroeg.
- **De tweede voor hetzelfde gesprek.** De eerste prompt beschrijft de hele
  foto; de tweede begint met *Dezelfde persoon, op dezelfde plek en vanuit
  dezelfde hoek* en zegt alleen wat er aan het eind anders staat. In één
  gesprek houdt Gemini de persoon en de plek vast - wat het tekenen met een
  gedeeld toevalsgetal probeerde (142).
- **Openen, niet praten.** *Open Gemini* geeft het adres aan Android, dat
  Gemini of de browser opent (kanaal `be.fitlog.app/links`). FitLog maakt
  daarvoor geen verbinding, en de test die bewaakt dat alleen de coach het
  internet op kan, blijft waar. De prompt komt er omdat de gebruiker ze
  plakt; een link die een prompt meegeeft, kent Gemini niet.
- **Op het kaartje blijven ze.** Na het toevoegen staat er *Prompts voor de
  foto's*: de tweede foto komt vaak later dan de eerste, en de coach schreef
  ze daar.
- **Gekopieerd staat op de knop zelf**, niet in een melding onderaan: die
  zou achter het blad vallen.

Bij het tekenen gebruikte de app dezelfde twee velden. Komt het tekenen ooit
terug, dan krijgt het deze Nederlandse prompts te lezen; dat is dan het
eerste om na te kijken.

## 203. Tot vier foto's bij een vraag, naast de ene van vroeger

Eén foto per vraag was genoeg om een toestel te laten herkennen, niet om de
coach de begin- en de eindfoto van een oefening te geven (202). Een vraag
draagt er nu tot vier: begin en eind, en een foto van het toestel of een
tweede poging erbij. Meer gaat er niet mee; elke foto kost tokens.

- **Een kolom erbij, geen kolom herschreven.** `chat_messages.image_files`
  (v49) houdt de foto's als JSON-lijst. De ene foto van een oudere vraag
  blijft in `image_file`, waar ze stond, en wordt daar gelezen
  (`ChatMessagePhotos.photos`). Ze verhuizen zou een kolom met gegevens van
  de gebruiker herschrijven, en dat doet een migratie hier niet (DATA_MODEL).
  Een eerste versie bouwde de tabel om; die is teruggedraaid voor ze werd
  vastgelegd.
- **Genummerd.** Met meer dan één foto gaat elke foto naar de dienst onder
  *Foto 1*, *Foto 2*: zo kan de coach zeggen welke hij bedoelt, en straks
  welke op de oefening komt. Eén foto krijgt geen nummer; dat zou alleen
  tokens kosten.
- **Wat er meegaat bij een vervolgvraag**: de foto's van het laatste bericht
  dat er had, allemaal - zoals eerder de ene. Die van verder terug niet.
- **Kiezen**: uit de galerij meerdere tegelijk, nooit meer dan er nog plaats
  is; de camera één per keer. De knop gaat uit bij vier.
- **De opruiming** bij het opstarten kent beide kolommen, zodat geen
  meegestuurde foto als wees wordt weggegooid.

## 204. De coach past je eigen oefeningen aan, met een kaart

De coach kon een oefening voorstellen, niet een bestaande verbeteren - ook
niet de foto's erop zetten die de gebruiker in Gemini maakte (202). Nu kan
dat, met `propose_exercise_change`.

- **Een kaart, geen daad.** Zoals bij een nieuwe oefening: de coach
  beschrijft, de kaart zegt wat er verandert, en pas *Toepassen* verandert
  het. Bij het toepassen kijkt de app opnieuw of de oefening nog bestaat en
  van de gebruiker is: een kaart kan dagen later aangetikt worden.
- **Alleen eigen oefeningen** (`is_custom`): die de gebruiker of de coach
  maakte. De catalogus is voor iedereen dezelfde, met haar animaties; een
  variant daarvan is een nieuwe oefening, en die stelt de coach voor met
  `propose_exercise`.
- **Alleen wat verandert.** Wat de coach niet noemt, blijft zoals het was. Een
  voorstel dat niets verandert, of een naam die al bestaat, is geen kaart.
- **Foto's bij nummer, op de kaart bij naam.** De coach noemt het nummer uit
  het laatste bericht met foto's (*Foto 1*, *Foto 2*; 203). Op de kaart
  staat de bestandsnaam, zodat een kaart die later wordt aangetikt naar
  dezelfde foto's wijst. De kaart toont ze met *Start* en *Eind* eronder:
  een verwisseling zie je voor je tikt.
- **Een kopie.** De oefening krijgt een eigen kopie op framegrootte; het
  gesprek houdt de zijne. Wie het gesprek wist, houdt de foto's op de
  oefening. De frames die vervangen werden, worden opgeruimd, en de regel
  *getekend door AI* verdwijnt zodra er geen getekend beeld meer staat.
- **Ook bij een nieuwe oefening.** Stuurt de gebruiker de foto's mee met de
  vraag om een oefening, dan geeft de coach ze mee in `propose_exercise`.
  Op die kaart staat dan geen *Toevoegen met foto's*: de foto's zijn er al.

## 205. Wat Google met een gratis sleutel mag, staat erbij

De uitleg bij de coach zei wat er naar Google gaat - je vraag, en wat de coach
in je logboek opzoekt - maar niet wat Google ermee mag. Volgens zijn
voorwaarden voor de Gemini API gebruikt Google bij een gratis sleutel wat je
stuurt en wat terugkomt om zijn producten te verbeteren, en kunnen mensen het
daarvoor lezen. Met een betaalde sleutel niet.

Dat staat nu in de uitleg bij *Instellingen → AI-coach* (`kCoachPrivacy`), met
een link naar Googles eigen woorden, en in de handleiding en op de website.
Een app die belooft dat je gegevens op je toestel blijven, en dan de coach
gratis aanbiedt zonder dit te zeggen, zou die belofte stilletjes breken. De
link opent de pagina in de browser; FitLog zelf maakt daarvoor geen
verbinding (202).

## 206. Een sleutel testen kost geen vraag

*Sleutel testen* stelde de coach een vraag van één woord. Dat werkte, maar
het kostte een van de paar honderd vragen die een gratis sleutel per dag
heeft, en wie twijfelt, tikt er drie keer op. Nu vraagt de test de lijst met
modellen op (`checkKey`): die telt niet mee voor de daglimiet, en een
geweigerde sleutel zegt daar net zo duidelijk dat ze geweigerd is. De sleutel
gaat mee in de header, zoals bij elke vraag, nooit in het adres.

## 207. De coach aanzetten in drie stappen

Een sleutel invullen was een kaal tekstveld met "AIza... of AQ...." erin: voor
wie niet wist wat een API-sleutel is of waar die vandaan komt, een muur.
Een sleutel kan niet zonder de gebruiker naar de app: Google geeft hem aan
een mens, niet aan een app. Dus gaat het om de paar tikken daartussen, en
die zijn nu een flow, *Coach aanzetten* (`CoachKeyScreen`), vanuit
*Instellingen → AI-coach*.

1. **Waarom.** Een eigen gratis sleutel, geen account of server bij FitLog,
   en wat er meegaat en wat Google ermee mag (205).
2. **Haal mijn gratis sleutel.** Opent AI Studio in een Chrome Custom Tab,
   over de app, met de weg terug op één tik (`androidx.browser`, de enige
   nieuwe bibliotheek). Drie stapjes zeggen wat daar te doen is, getekend in
   de stijl van de app en zonder de namen van Googles knoppen: die
   veranderen, en schermafbeeldingen van een andermans scherm verouderen
   bij elke update. Wie al een sleutel heeft, slaat de stap over.
3. **Plakken en testen.** Een knop *Plak sleutel* en een veld. Komt de
   gebruiker terug, dan kijkt de app alleen *of* er tekst op het klembord
   staat (`Clipboard.hasStrings`), zonder ze te lezen: lezen laat Android
   een melding tonen, en dat hoort na een tik, niet ervoor. Spaties en
   regeleinden worden weggehaald; een sleutel heeft er nooit. De vorm wordt
   niet streng gecontroleerd - Google geeft sleutels met `AIza` en met
   `AQ.` - alleen een sleutel die duidelijk van een andere dienst is, wordt
   geweigerd zonder iets te versturen. Dan test de app de sleutel (206) en
   bewaart hem pas als hij werkt.

Daarna: *Stel je eerste vraag*. Een sleutel vervangen gaat via dezelfde
regel, meteen naar de derde stap. De sleutel blijft in de versleutelde
database en in de eigen, versleutelde back-up: zo werkt de coach meteen na
het terugzetten op een nieuwe gsm. De Android-back-up staat al uit.

## 208. Een limiet zegt welke, en wanneer het weer kan

Een 429 van Google heette "te veel vragen na elkaar, of je gratis limiet is
op": twee heel verschillende dingen in één zin, en de gebruiker moest raden
welke. Google zegt het zelf, in de details die het meestuurt: een quotum
waarvan de naam *PerDay* of *PerMinute* bevat, en hoelang te wachten
(`retryDelay`).

- **Daglimiet** (`CoachLimit.perDay`): "Je gratis daglimiet bij Google is
  op. Vanaf morgen om 09:00 kan het weer." Het tijdstip is middernacht in
  Californië op de lokale klok (`coachDayEnd`), een dag verder op Googles
  eigen klok - niet 24 uur, want op de dag dat de klok daar verspringt duurt
  een dag 23 of 25 uur. Staat zowel een dag- als een minuutquotum in de
  details, dan wint de dag: een minuut wachten helpt dan niet.
- **Per minuut** (`CoachLimit.perMinute`): "Even te veel vragen na elkaar.
  Probeer het over 37 s opnieuw", met de wachttijd van Google, of "een
  minuut" als die er niet bij staat.
- **Zegt Google niets**, dan blijft de oude zin, die beide noemt.
- **Een geweigerde sleutel** heeft één weg verder, een andere sleutel: de
  knop onder de fout heet nu *Sleutel opnieuw plakken* en opent de flow bij
  het plakken (207), in plaats van de instellingen.

## 209. Het antwoord verschijnt terwijl het geschreven wordt

De coach schreef zijn antwoord in één keer neer, na een paar seconden "De
coach denkt na…". Google kan het antwoord doorsturen terwijl het geschreven
wordt (`streamGenerateContent`, als server-sent events), en dat doet de chat
nu (`AiClient.sendStreaming`).

- **Letter per letter, op het scherm.** Google stuurt stukjes van een paar
  woorden tot een zin. Zo getoond is dat een schok elke halve seconde; de app
  laat de letters het binnengekomene inhalen (`_Typing`): één per frame
  zolang er weinig wacht, sneller als er een groot stuk kwam, zodat het nooit
  ver achterloopt. Met minder animaties aan staat alles er meteen.
- **Wat hij opzoekt.** Een ronde die eindigt met opzoeken was niet het
  antwoord: wat er al stond verdwijnt, en *Bekijkt je laatste sessies…*
  komt in de plaats van de stille spinner.
- **Pas bewaard als het af is**, zoals voorheen; een half antwoord komt niet
  in het gesprek. Tussen het laatste stukje en het bewaarde antwoord blijft
  het geschreven antwoord staan tot het bewaarde in de lijst staat, anders
  zou het één frame wegknipperen.
- **Eén tijdslimiet over het hele antwoord**, twee keer die voor een vraag.
  Een limiet per stukje (`Stream.timeout`) liet in de widgettests de stream
  nooit eindigen: de neptijd van de tests en een timer die bij elk stukje
  opnieuw begint, gaan niet samen. Valt een antwoord stil, dan wordt de
  verbinding losgelaten en zegt de app dat het stokte.
- **Alleen de chat.** Het ochtendrapport en het weekoverzicht schrijven op de
  achtergrond; daar kijkt niemand mee, en ze vragen zoals voorheen. Kosten en
  tokens zijn dezelfde: het is dezelfde vraag, anders afgeleverd. Het blijft
  het ene bestand dat het internet op kan, met de sleutel in de header.

## 210. De rusttimer vraagt zelf om exacte tijd; de rest is niet exact

FitLog vroeg `USE_EXACT_ALARM` aan in het manifest: die toestemming krijgt een
app bij de installatie, zonder dat iemand iets hoeft te doen. Google Play
geeft hem alleen aan apps waarvan een wekker of een agenda de kern is, en
vraagt elke andere app om een verklaring die het zou weigeren. Een rusttimer
is geen wekker.

- **Weg uit het manifest.** `SCHEDULE_EXACT_ALARM` blijft: die mag elke app
  aanvragen, maar vanaf Android 14 moet de gebruiker hem zelf aanzetten.
- **Niet meer vragen bij elke workout.** `requestPermissions` vroeg ook om
  exacte wekkers, en die vraag opent een systeempagina. Tot nu toe zag
  niemand die, omdat `USE_EXACT_ALARM` hem al gaf; zonder die toestemming had
  elke workoutstart je naar de instellingen van Android gestuurd. Die vraag
  zit nu op één plek: *Instellingen → Meldingen → Rusttimer op de seconde*,
  met wat het doet erbij, en het scherm kijkt opnieuw als je terugkomt.
- **De rusttimer kiest zelf.** Met toestemming plant hij de melding op de
  seconde (`exactAllowWhileIdle`), zonder laat hij Android het moment kiezen
  (`inexactAllowWhileIdle`). Exact vragen zonder toestemming gooit een fout,
  en dan kwam er helemaal geen melding. De timer op het scherm telt hoe dan
  ook op de seconde; het gaat alleen om de melding met de gsm in je zak.
- **Ochtendrapport en weekoverzicht zijn niet exact** (`exact: false`). Een
  rapport om 7:04 is hetzelfde rapport, en zo hangen ze niet af van een
  toestemming die alleen de rusttimer nodig heeft.

## 211. Een antwoord melden, als e-mail die je zelf verstuurt

Google Play vraagt van een app die met AI schrijft dat je wat ze schreef kan
melden aan de maker, vanuit de app. Onder elk antwoord van de coach staat nu
*Melden*.

- **Het melden gebeurt in de app.** Een blad vraagt waarom (gevaarlijk,
  kwetsend, klopt niet, iets anders) en laat ruimte voor een toelichting. Pas
  met een reden kan het verder.
- **Het versturen gaat per e-mail**, aan kobe.vandenberk@gmail.com, met de
  reden, de vraag ervoor, het antwoord, de versie en het uur. FitLog heeft
  geen server, en een tweede adres waar de app zelf naartoe praat zou de
  belofte breken dat alleen de coach online gaat (`test/security`). Je mail-app
  toont alles voor het weggaat; wat erin staat, is wat jij zelf verstuurt.
- **Geen mail-app** (of een die `mailto:` niet opent): het verslag gaat op het
  klembord, en het blad zegt waar het heen moet. Dat staat in het blad zelf,
  omdat een snackbar erachter zou vallen.
- **Niets bewaard.** Of je iets meldde, houdt de app niet bij: het zou een
  kolom zijn voor een vlag die alleen de maker iets zegt, en die krijgt de
  e-mail.
- **De `mailto:` wordt met de hand gecodeerd.** `Uri(queryParameters:)`
  schrijft een spatie als `+`, en mail-apps tonen die `+` letterlijk.

## 212. Wat uit Health Connect komt, deelt de coach alleen als je dat aanzet

De coach kon alles opzoeken wat Health Connect binnenbracht: nachten, HRV,
rusthartslag, stappen, zuurstof, lopen en fietsen, en de hartslag bij een
training. Dat gaat met de vraag naar Google, en met een gratis sleutel mag
Google het lezen. Google Play stelt aan gezondheidsgegevens die een app
doorgeeft strengere eisen dan aan de rest, en "je koos voor een coach" is
geen keuze om je hartslag te delen. Dus een eigen schakelaar:
*Gezondheidsgegevens delen met de coach*, onder *Wat de coach over je weet*.

- **Uit, voor iedereen** (`app_settings.coach_sees_health`, v50). Ook wie de
  coach al gebruikte, moet het zelf aanzetten: delen is iets wat je kiest, niet
  iets wat een update voor je koos.
- **Aanzetten vraagt eerst**, met waar het heen gaat: naar Google, en met een
  gratis sleutel ook voor Google zelf. Uitzetten vraagt niets.
- **Eén regel: niets uit Health Connect, en niets wat ervan afgeleid is.** Wat
  je zelf invulde, blijft hij zien.
  - `heart_readings`, `steps` en `cardio_sessions` hebben niets anders in zich
    en worden niet aangeboden; vraagt het model er toch om (het zag ze eerder
    in het gesprek), dan krijgt het "niet gedeeld" terug.
  - `sleep` en `body_measurements` geven alleen rijen zonder `source`; een
    nacht krijgt zijn score dan zonder HRV en rusthartslag.
  - `recovery` en `plateaus` rekenen met wat je zelf invulde: zonder metingen
    van het horloge, zonder lopen en fietsen, met alleen je eigen nachten en
    je eigen gewicht (`healthConnect: false` in de laders).
  - `recent_workouts` laat de hartslag bij een training weg.
  - Een opzoeking die zo ingekort is, zegt dat (`health_connect`: niet
    gedeeld), zodat de coach een lege lijst niet leest als geen slaap. De
    systeemprompt krijgt er één zin bij; de rest staat in de opzoeking, waar
    het alleen kost als het nodig is. Zo blijft de prompt onder zijn budget
    van 4300 tekens.
- **Het weekoverzicht** krijgt de week zoals de coach ze mag zien: de
  training, en alleen de nachten die je zelf invulde. Het overzicht zelf
  bewaart en toont de hele week.
- **Het ochtendrapport** is anders: daar vervangen de woorden van de coach die
  van de app, en woorden over een ochtend zonder zijn nacht zouden naast de
  cijfers van die nacht staan. Dus schrijft de coach het rapport alleen als
  wat hij mag zien de hele ochtend is - zoals bij wie zijn nachten zelf
  invult. Staat er iets van het horloge in, dan staat het rapport er in de
  woorden van de app, met de reden in `coach_error`.

## 213. Een privacyverklaring op een eigen pagina, en Health Connect opent ze

Google Play wil een adres voor een privacyverklaring, en een app die Health
Connect leest moet daar zeggen wat ze leest en waarvoor. De downloadpagina
had een stuk *Privacy*, maar geen verklaring die alles noemt. Nu is er
`docs/privacy.html`, op de site als `privacy.html`.

- **Wat erin staat:** wie de app maakt en hoe je hem bereikt; wat er op het
  toestel staat; elk gegeven uit Health Connect met waarvoor (dezelfde lijst
  als op het scherm Health Connect), het schrijven van trainingen en het
  lezen op de achtergrond; wat de coach naar Google stuurt en wanneer,
  met de schakelaars uit 212; het melden van een antwoord (211); back-ups;
  elke toestemming uit het manifest; wissen; je rechten. In dezelfde stijl
  als de rest van de site, en net als die zonder iets van buitenaf.
- **Gelinkt van overal waar het erover gaat:** de downloadpagina (bij
  *Privacy* en onderaan), de handleiding, en in de app *Over FitLog*, de
  instellingen van de coach en het scherm Health Connect.
- **Health Connect opent ze.** Wie in Health Connect op het privacybeleid
  van FitLog tikte, kwam in de app terecht, achter de pincode, op het
  startscherm. Een eigen activity zonder Flutter
  (`PrivacyPolicyActivity`, voor de rationale-intent en de alias van
  Android 14) opent nu de verklaring in een Custom Tab boven Health Connect
  en sluit meteen. Health Connect laat een app niets vragen zonder zo'n
  activity, dus ze blijft er ook voor wie nooit tikt.
- **Een test bewaakt de lijst**: elke Health Connect-toestemming in het
  manifest moet in de verklaring staan, en het adres in de app, in Kotlin en
  het bestand op de site moeten hetzelfde zijn.
- **De QR-scanner** stond in *Over FitLog* met "zonder INTERNET kan er niets
  over"; sinds de coach is er INTERNET. Er staat nu wat waar is: het scannen
  gebruikt geen internet.

## 214. De lopende workout in het eiland, met afvinken, aanpassen en de coach

Op Android 16 kan een app een lopende melding laten "promoveren" tot Live
Update: een chip in de statusbalk, en bij OnePlus (Live Alerts), Samsung (Now
Bar) en Xiaomi (HyperIsland) het eiland bovenaan. Een workout is wat Google
daar zelf als voorbeeld noemt: iets wat je zelf begon en dat nu loopt.

- **Een eigen melding** (`WorkoutLiveNotice`, Kotlin). De meldingenplugin kan
  niet om promotie vragen, geen tekst voor de chip zetten en geen balk per set
  tekenen. Dart werkt alles uit en verwoordt het
  (`workoutNoticePayload`); Kotlin legt het alleen op. Op iOS blijft de
  plugin. Nieuwe toestemming: `POST_PROMOTED_NOTIFICATIONS`, zonder vraag bij
  de installatie, per app uit te zetten in Android.
- **Wat erin staat.** Dicht: wat je moet tillen (`80×8`, `×12`, `0:45`),
  tijdens de rust de aftelling. Open: de oefening, *Set 3 van 4*, een
  `ProgressStyle`-segment per werkset, en Wijzig, Klaar en Coach - kort,
  want drie knoppen delen de breedte van een gsm met grote tekst en Android
  knipt af wat niet past (*Aanp…*, *Afvin…* op de emulator op 360dp).
  Waarden zijn die van de setrij: ingetypt, of grijs van de vorige keer, en
  anders die van de set die je net deed - in het eiland typ je niet.
- **Bijwerken zonder beeld.** De melding werd vanuit de `build` van de app
  bijgewerkt, en een build loopt alleen met een frame; op de achtergrond zijn
  er geen. `WorkoutLiveUpdate` volgt de sessie, de rust en de instellingen nu
  met luisteraars, en de app luistert ernaar in plaats van het te lezen:
  Riverpod pauzeert een provider waar niemand naar luistert.
- **Klaar** (afvinken) gaat naar een receiver, die meteen het vinkje toont (*Set 3 van
  4 afgevinkt*, het segment gevuld) en de draaiende app de set laat afvinken
  met wat er stond, de rust erbij, zoals op de setrij. FitLog vergrendelt niet
  tijdens een workout, dus het logboek is open. De receiver houdt het proces
  wakker tot de volgende set erop staat, of geeft het na acht seconden op. Een
  tweede tik op een oude melding vinkt niet de set erna af.
- **Het einde van de rust** zet een wekker die de chip terug op het gewicht
  zet, ook als Android de app bevroor.
- **De panelen** voor Wijzig en Coach zijn een eigen Flutter-engine
  (`panelMain`) in een eigen taak, doorzichtig, zodat ze boven Spotify staan
  en FitLog niet naar voren komt. Ze bewaren niets: elke vraag gaat via de
  activity naar de draaiende app (`relay`), zodat het logboek op één plek open
  blijft. Het paneel toont een echte animatie: een vinkje dat opspringt, het
  segment dat volloopt, dan de volgende set. Wat je aanpaste en niet afvinkte,
  blijft op de set staan.
- **De coach in het paneel** vraagt de pincode als die er is, ook al is de app
  open: je gesprekken zijn van jou en het paneel opent boven wat er voor staat.
  Zoals het slotscherm, met dezelfde wachttijd na fouten, of de vingerafdruk;
  vijf minuten geldig. Er gaat niets weg voor het slot eraf is. Elke workout
  krijgt een eigen gesprek, en de set gaat als situatie naar de coach
  (`situation`), niet in je vraag.
- **Wat het niet doet.** Een PR-poging vraagt na afloop hoe het ging en een
  loop heeft een afstand: daarvoor staat er alleen Coach, en open je de app.
  Wat het eiland van een fabrikant precies toont en of de knoppen er staan,
  beslist die fabrikant. Sluit Android FitLog op de achtergrond - op de
  emulator deed de geheugenbewaker dat zodra YouTube openging - dan zeggen de
  melding en de panelen dat en openen ze de app; een foreground service houdt
  het niet open, omdat geen van de soorten die Play toelaat bij een
  krachtworkout past.

## 215. Workout in het eiland: de schakelaar zit bij Android, de weg ernaartoe in FitLog

Op een OnePlus met Android 16 kwam de workout niet in het eiland: hij stond
als gewone melding onder *Stil*. De live-meldingen van FitLog stonden uit. De
toestemming (`POST_PROMOTED_NOTIFICATIONS`) krijgt een app bij de installatie,
zonder vraag; of ze ook gebruikt wordt, beslist een schakelaar per app in
Android, en die staat bij OnePlus standaard uit.

- **Onder Meldingen, bovenaan *Tijdens een training*: Workout in het eiland.**
  Aan of uit, gelezen met `canPostPromotedNotifications`, en een tik opent de
  pagina van Android ervoor (`APP_NOTIFICATION_PROMOTION_SETTINGS`), of de
  meldingsinstellingen van FitLog op een gsm zonder die pagina. Beide kanten:
  uitzetten gebeurt op dezelfde plek. Het scherm kijkt opnieuw als je
  terugkomt, zoals bij *Rusttimer op de seconde* (210).
- **Geen regel vóór Android 16**: daar is er niets om aan te zetten.
- **Het balkje kreeg een eigen punt.** Zonder tekent een OnePlus er een
  papieren vliegtuigje op, waar de set staat.

## 216. Een deload: FitLog maakt de sessies lichter, en kijkt er daarna overheen

Een deload is een week - of wat de gebruiker kiest - bewust lichter trainen.
Gevraagd: alles instelbaar, ook de start en de duur ("een trainweek is niet
altijd 7 dagen"); FitLog stelt er zelf een voor, met *Starten*, *Later* en
*Melding dempen*, waarbij dempen uit blijft tot je het zelf weer aanzet; en
de coach weet er alles van.

- **Een periode, geen vlag op routines.** `deload_weeks` bewaart begin, duur,
  hoe licht en wie hem startte (`user`, `suggestion`, `coach`); er is er
  altijd hoogstens één die loopt of gepland staat, en een nieuwe vervangt
  hem. Stoppen zet `stopped_at`; een geplande die nog niet begon verdwijnt.
  De dagen tellen op de kalender, in UTC: een dag met een klokwissel heeft
  er lokaal 23 of 25 uur.
- **De sessie, niet de routine, wordt lichter.** Bij het starten in een
  deload (`makeDeload`) blijven de warming-ups; van de werksets blijft een
  deel, naar boven afgerond en minstens één, zodat elke oefening er nog
  staat; het gewicht gaat op de geleerde stap van die oefening en wordt
  nooit zwaarder; dropsets en sets tot falen vallen weg. De routine zelf
  blijft wat ze was. De sessie krijgt `is_deload`, voor altijd: een deload
  die later stopt, maakt een sessie erin niet gewoon.
- **Daarna erover heen kijken.** Wat lichter was, mag niet tellen als wat je
  kan: *VORIGE*, de hint en de geleerde stap komen uit de laatste gewone
  sessie; stilstand, hoofdliften en spiersets slaan deloadsets en -weken
  over; het weekoverzicht meldt in een deloadweek geen achterstand en laat
  zo'n week buiten wat gewoon is. Records blijven wél tellen: wat je in een
  deload toch haalde, heb je gehaald.
- **Het voorstel** komt na zoveel weken op rij met een gewone sessie (een
  week zonder, of een deloadweek, breekt de reeks) of met zoveel oefeningen
  die stilstaan, allebei instelbaar en standaard 6 en 2. *Later* legt het
  een instelbaar aantal dagen weg; dempen zet *Deload voorstellen* uit.
  Een kaart op Start, geen melding van het systeem: het is geen nieuws dat
  op het moment zelf moet komen.
- **De coach** krijgt een opzoeking `deload` met alles - instellingen, de
  lopende of geplande, de vorige, de weken zonder pauze, de stilstand en waar
  het voorstel staat - en ziet in de sessies, de geschiedenis per oefening,
  de weekcijfers en de training van nu welke een deload waren. Loopt er een,
  dan zegt één regel in de prompt dat, buiten het vaste budget: het geldt
  alleen dan. Onder het antwoord staat dat die meeging, zoals een opzoeking:
  de privacyverklaring belooft dat daar staat wat er uit je logboek ging. `propose_deload` start niets: het is een kaart met *Starten*
  en *Aanpassen* (het startblad, met de cijfers van de coach), zoals een
  oefening, omdat een deload elke volgende sessie verandert. De percentages
  komen op de stappen van de schuifjes; wat de coach niet noemt, komt uit de
  instellingen. Een kaart die pas later aangetikt wordt, start vandaag, en
  houdt na het starten wat er echt gestart werd.

## 217. De coach: een nieuw gesprek, het gesprek van de workout, een paneel en vragen op maat

Gevraagd: de voorbeeldvragen waren altijd dezelfde; de gesprekken moesten
in een menu aan de kant, zoals bij ChatGPT en Claude; en de coach opende
altijd het laatste gesprek, zodat een snelle vraag twee tikken kostte - het
oude gesprek alleen tijdens een workout, zodat je dan altijd in hetzelfde
chat.

- **Welk gesprek opent** (`CoachSessionController`): een nieuw, leeg bij het
  opstarten en na een halfuur weg uit de app; even naar een ander tabblad is
  geen weg zijn. Loopt er een workout, dan het gesprek van die workout, en
  een workout die start neemt het tabblad mee; een die stopt laat het staan,
  het laatste antwoord wordt misschien nog gelezen.
- **Het gesprek van een workout** hoort bij haar (`chat_threads.workout_id`,
  v52), heet naar haar, en het eiland schrijft erin. Het eiland onthield
  zijn gesprek tot nu toe alleen in het geheugen van de app: sloot Android
  FitLog midden in een workout, dan begon het een nieuw. Geen verwijzing naar
  `workouts`: een weggegooide workout laat het gesprek staan als een gewoon.
- **Het paneel** komt van links, over het hele scherm, ook over de tabbalk.
  Alleen met de knop: vegen vanaf de rand zou botsen met vegen tussen de
  tabbladen. Zoeken kijkt ook in wat erin staat. De groepen tellen op de
  kalender (Vandaag, Gisteren, Afgelopen week, Eerder) - "Deze week" uit de
  schets zou op maandag over vorige week gaan.
- **De vragen** worden op de gsm gemaakt (`LocalCoachSuggester`): gratis,
  meteen, en er gaat niets weg voor je er een aantikt. Een door de coach
  geschreven reeks zou elke opening een vraag kosten, seconden wachten, en
  je gegevens laten vertrekken voor je iets vroeg. Wie ze maakt is een
  `CoachSuggester` achter `coachSuggesterProvider`, zodat er later een
  AI-versie in kan zonder dat het scherm verandert. Een nacht van het
  horloge alleen als de coach Health Connect mag zien: de vraag noemt hem.
- **Zonder stromen**: de herstelschatting las haar geschiedenis door een
  stroom te openen en de eerste waarde te nemen. Dat is één query met een
  abonnement errond, en in een widgettest - waar de tijd nagebootst wordt -
  komt die eerste waarde nooit; alles wat herstel schatte, kon daar niet
  getest worden. Ze leest nu gewoon één keer.

## 218. De coach onthoudt, zoals CLAUDE.md, en je ziet en wist alles

Elk gesprek begon bij nul: wat je de coach over een knie of een doel
vertelde, was in het volgende weg. Gevraagd of een CLAUDE.md-achtig
geheugen kon; standaard aan.

- **Een notitieboekje** (`coach_notes`, v53): hoogstens twintig notities
  van hoogstens 150 tekens, genummerd - de coach noemt ze bij dat nummer,
  één token waar een uuid er een dozijn kost. Ze gaan mee met elke vraag,
  buiten het vaste deel van de prompt; twintig volle zijn een paar honderd
  tokens, minder dan alles telkens opnieuw uitleggen.
- **Alleen wat niet in het logboek staat**: doelen, blessures en
  beperkingen, wanneer en waar je traint, materiaal thuis, hoe je je
  antwoorden wil. Gewichten en sessies zoekt de coach vers op; een kopie in
  het geheugen zou verouderen. Niets uit Health Connect. Die regels staan in
  de beschrijving van de tool, niet in de vaste prompt, die zijn budget al
  op heeft.
- **De coach schrijft zelf**, met `remember` (of een notitie herschrijven
  met `replaces`) en `forget`, zoals hij zijn eigen map routines heeft: een
  kaartje onder het antwoord zegt wat, met *Aanpassen* en *Vergeten*. Het
  eerste ooit zegt ook wat het geheugen is en waar het staat. Vol is vol:
  de coach krijgt te horen dat hij moet samenvoegen of wissen.
- **Jij beheert alles** onder *Instellingen → AI-coach → Geheugen*, ook
  bereikbaar uit het paneel: elke notitie zien, aanpassen, wissen, er zelf
  een toevoegen, alles vergeten, of het uitzetten. Uit blijven de notities
  bewaard maar gaan ze niet mee, en worden de twee tools niet aangeboden.
- **Standaard aan**, anders dan *Je profiel delen*: wat erin staat, vertelde
  je de coach zelf al. Dat het bij elke vraag opnieuw meegaat, staat in de
  privacyverklaring en op het eerste kaartje.

## 219. Het startscherm is een raster, zoals dat van je telefoon

Drie klachten over het indelen: de blokken wiebelden, een tik maakte een
blok half of heel breed in plaats van dat je de rand kon slepen, en een plek
die een blok verliet werd meteen opgevuld, zodat heel het scherm verschoof.
Gevraagd: doe het zoals een Android-startscherm. Dit vervangt de twee maten
uit 118 en de kolom met rijen uit 122.

- **Vier kolommen, vaste rijen**: elk blok heeft een eigen plek (kolom, rij,
  breedte, hoogte). Een rij is 56 hoog bij gewone tekst en groeit mee met de
  tekstgrootte, tot 1,6 keer, zodat wat bij gewone letters in een blok past
  ook bij grote past. Niets schuift vanzelf op; een lege plek blijft leeg.
  Vier kolommen, zoals gevraagd: op een telefoon van 360dp breed is een
  kwart al smal genoeg.
- **Vasthouden en slepen**: 350 ms vasthouden en het blok zit in je hand,
  ook buiten de indeelstand (die gaat dan aan). Een rand toont waar het
  landt: groen is plaats, *Wisselen* is een blok van exact dezelfde maat,
  rood is iets in de weg - loslaten zet het dan terug. Alleen gelijke maten
  wisselen, op verzoek; al het andere zou iets opzij moeten duwen, en dat
  was net de klacht. Het blok waarmee je zou wisselen staat tijdens het
  slepen al op zijn nieuwe plek, en de rand ligt boven het blok in je hand:
  eronder was ze onzichtbaar zodra het blok er recht boven hing.
- **Randen slepen**: tik op een blok in de indeelstand voor een kader met
  een bolletje op elke rand. Slepen maakt het blok een vakje per keer groter
  of kleiner, tussen zijn eigen kleinste en grootste maat (*Coach* en
  *Stappen* mogen één rij, de lijsten tot vijf), en het stopt tegen zijn
  buren. Het wiebelen is weg: het zei niets en kostte elke frame.
- **De terug-veeg**: een blok over de hele breedte heeft zijn zijbolletjes
  in de rand waar Android een veeg als *terug* neemt; op de emulator sloot
  de app. Zolang de bolletjes er staan, gaan hun plekken via
  `be.fitlog.app/gestures` naar `systemGestureExclusionRects` (Android 10 en
  later; hoogstens 200dp per rand, en één bolletje van 44 per rand blijft
  daar ruim onder).
  Rond het raster ligt een marge (`kHomeInset`), zodat bolletjes en kruisje
  binnen de grenzen van de `Stack` vallen - zie 119.
- **Twee reserverijen** onder het laatste blok, en bij de rand van het
  scherm schuift de pagina mee, ook met een knopje uit de balk. Een blok
  begint hoogstens op de laatste reserverij: verder groeide het raster onder
  je vinger mee en scrolde de pagina eindeloos door.
- **Een blok toont wat in zijn maat past**: een lijst alleen hele regels
  (`FitColumn`), *Vandaag* onder drie kolommen of drie rijen de naam en één
  knop, *Stappen* en *Coach* op één rij een enkele regel. Een leeg blok houdt
  zijn plek en zegt waarom het leeg is - dat vervangt 121: een gat dat
  verschijnt en verdwijnt met je gegevens is precies het verschuiven waar de
  klacht over ging.
- **Knopjes**: tikken zet het blok op de eerste vrije plek, van boven naar
  onder, op zijn beginmaat; de pagina gaat erheen en het blok heeft meteen
  zijn kader. Vasthouden sleept het naar een plek naar keuze, met de hoek
  van het blok onder je vinger.
- **TalkBack**: per blok de acties *Naar links*, *Naar rechts*, *Omhoog*,
  *Omlaag*, *Breder*, *Smaller*, *Hoger*, *Lager* en *Van het startscherm
  halen*; slepen is voor een schermlezer geen gebaar.
- **Opslag zonder migratie**: `home_layout` blijft een JSON-tekst, nu
  `{"v":2,"spots":{...},"hidden":[...]}`. De oude vorm (`order`, `hidden`,
  `small`) wordt gelezen zoals het scherm stond - brede blokken onder
  elkaar, opeenvolgende halve naast elkaar - en na de eerste wijziging in de
  nieuwe vorm bewaard. Een beschadigde plek gaat naar de eerste vrije die
  past, een kapotte waarde wordt de standaard (95), en een blok dat in de
  opgeslagen waarde niet voorkomt, komt onderaan bij.

## 220. Schema's: een plan van weken, van de coach, dat zich aanpast

Gevraagd: een schema dat zich aanpast (het plan, §3.2). Uitgewerkt in een
mockup en twee rondes vragen. Trainen splitst in *Workouts* en *Schema's*,
met een wissel rechtsboven (icoontjes) en *+ Schema* zoals *+ Routine*; het
coachmenu krijgt *Chats* en *Schema's*, zoals Chat en Code bij Claude, met
een gesprek per schema; bij het maken een eigen tekst voor de coach, de
split met *Custom* als laatste, de dagen, en een schakelaar wie de cijfers
bijstelt, standaard FitLog om tokens te sparen. De lengte kiest de coach.
Gemist op zondag: een voorstel.

- **Een schema is een rij en gewone routines** (schema v54,
  `training_plans`, `routines.plan_id` en `plan_weekday`,
  `chat_threads.plan_id`). De sessies zijn routines, dus de editor, de
  geschiedenis, de vorige versies en *VORIGE* werken zoals altijd; ze staan
  alleen onder Schema's en niet tussen je eigen routines, je favorieten of
  wat Start voorstelt. Geen verwijzingen op de nieuwe kolommen: een kolom met
  een verwijzing kan een test die een oudere versie naspeelt niet laten
  vallen, en een weggegooid schema hoeft niets mee te slepen.
- **Kalenderweken, dagen als richtlijn.** Een schema loopt van maandag tot
  zondag, zoals het weekoverzicht: dan kijkt de coach terug. Week 1 begint
  deze maandag tot en met woensdag, daarna de volgende - drie dagen tellen
  anders als een week vol gemiste sessies - maar het startblad laat beide
  kiezen. Een sessie telt in de week dat ze af is, op welke dag ook; de
  volgende is de eerste in de volgorde van het schema die nog niet gedaan
  is. Er loopt er hoogstens één.
- **Een week verplaatst weinig.** Een week zegt hoeveel werksets erbij of
  eraf per oefening en hoeveel herhalingen per set, hoogstens drie, of is
  een deload. Meer is een andere sessie, en dat is een wijziging, geen week.
- **De coach legt het hele schema vast** met `save_plan`, alleen in het
  gesprek van dat schema: twee tot zestien weken, hoogstens zeven sessies,
  oefeningen met hun exacte naam, met dezelfde controles als een routine in
  de map Coach (die controles en hoe een routine aan de coach wordt
  voorgelezen, zijn daarvoor gedeeld). Een ontwerp wordt telkens opnieuw
  gemaakt; een lopend schema houdt zijn sessies bij naam, met wat erin
  gedaan is en een vorige versie. `plan` leest het. De kaart toont wat de
  coach schreef; onderaan staat het schema zoals het nu is.
- **De cijfers.** Zolang FitLog ze bijstelt, krijgt elke werkset bij de
  start wat de hint zou zeggen - een stap zwaarder zodra alle sets het doel
  van de routine haalden, gelijk tot dan - en de herhalingen van de week
  erbovenop. Laat je ze aan de coach, dan is de routine de week al: hij zet
  ze op zondag met `set_week_numbers`, alleen voor oefeningen die er al in
  staan, en elke sessie wordt eerst bewaard zoals ze was. Dat is geen
  voorstel: je koos ervoor de cijfers aan de coach te laten.
- **De deloadweek is een gewone deload** (`deload_weeks`, bron `plan`): bij
  het starten en bij elke wijziging ingepland op zijn maandag, tenzij er een
  van jezelf loopt of gepland staat, en weggehaald als het schema stopt
  voor hij begint. Zo weten de balk, de lichtere sessies, het weekoverzicht,
  de coach en wat over lichtere weken heen kijkt ervan, en stelt Start er
  geen tweede voor. Elke zondag wordt de volgende opnieuw ingepland.
- **Zondagavond** kijkt het lopende schema terug, met het weekoverzicht en
  dus één keer per week, ook als de app dicht is. Een week waarin alles
  gedaan is vraagt niets zolang FitLog de cijfers bijstelt, en de laatste
  week ook niet - geen aanvraag om niets. Anders wordt de coach gevraagd in
  het gesprek van het schema, met alleen opzoekingen die lezen,
  `propose_plan_change` - het hele schema zoals het zou worden, gecontroleerd,
  op een kaart met *Aanvaarden* en *Houden*; aanvaarden legt het uit wat de
  coach schreef, zonder het model opnieuw te vragen - en, als hij de cijfers
  bijstelt, `set_week_numbers`. Zijn vraag wordt niet bewaard, zijn antwoord
  wel: wat hij zegt staat in het gesprek, met wat hij opzocht. Een wachtend
  voorstel staat op het schema onder Schema's en in het paneel.
- **Vandaag** krijgt een trede boven je eigen planning: de volgende sessie
  van het schema, onder zijn naam en week, en de rest van de week eronder.
  Is de week af, dan zegt het blok dat.
- **Zonder sleutel** loopt een schema door met cijfers van FitLog, maar
  zonder voorstellen; een nieuw schema vraagt de coach, en het formulier zegt
  dat.
- **Privacy**: het formulier, het gesprek en de vraag van zondagavond gaan
  naar Google als de coach aan staat; de privacyverklaring zegt het.

## 221. Een schema past in één antwoord

Op de gsm zocht de coach de oefeningen op en antwoordde dan drie keer "Ik
heb hier geen antwoord op gevonden.", zonder schema. Een antwoord mocht 1024
tokens zijn, en een Gemini 3-model denkt binnen diezelfde grens voor het
schrijft; een heel schema in één `save_plan`, elke set van elke oefening van
vijf sessies, paste er niet in. Google kapte het af en stuurde het leeg
terug, of met een opzoeking die niet te lezen was
(`MALFORMED_FUNCTION_CALL`). FitLog las geen van beide redenen.

- **Ruimte waar een schema geschreven wordt**: in het gesprek van een schema
  en op zijn zondagavond 16384 tokens en acht rondes opzoeken in plaats van
  vier. Betaald wordt wat geschreven wordt, niet de grens. Elders blijft het
  1024 en vier: een vraag heeft er genoeg aan, en daar stond niets te
  verliezen.
- **Kort opschrijven**: een oefening van een schema is hoeveel werksets van
  hoeveel herhalingen op welk gewicht, na zoveel warming-ups - niet elke set
  apart. Dat is een paar keer korter, en een schema heeft toch zelden
  verschillende sets binnen een oefening. `save_coach_routine` schrijft nog
  set per set; beide vormen worden gelezen. De kaart van een schema telt de
  werksets: "4×6", niet de warming-up erbij.
- **Een reden is geen leeg antwoord**: een opzoeking die niet te lezen was,
  wordt één keer opnieuw gevraagd - dat lukt meestal - en een antwoord dat
  tegen zijn grens liep, zegt dat het afgebroken werd.
- **De coach weet wat een schema is**, ook buiten het gesprek ervan: hij
  noemde het een routine. De vaste instructies zeggen het nu, binnen hun
  budget van 4300 tekens - door twee andere regels korter te maken.

## 222. Een schema stap voor stap: eerst de opzet, dan sessie per sessie

Een schema in één antwoord kwam er mager uit: vijf sessies tegelijk, elk met
te weinig aandacht. Gevraagd: per routine een eigen aanvraag, meteen bewaard,
getoond, en pas na het akkoord van de gebruiker de volgende - tot alle
sessies van de split er zijn. Afgewogen in het gesprek, met één stap ervoor:
de opzet.

- **De opzet eerst** (`save_plan_outline`): de naam, de weken, de sessies van
  een week met hun dag en hun focus ("borst zwaar, schouders, triceps"), en
  de werksets per spiergroep per week - nog geen oefeningen. Zo liggen de
  split en het volume vast voor er één oefening gekozen wordt, en bouwt elke
  sessie daarop.
- **Dan één sessie per aanvraag** (`save_plan_session`): elke oefening met
  haar exacte naam, sets, herhalingen, gewicht, rust en een notitie waar dat
  helpt, meteen op het toestel bewaard en volledig op een kaart. Een sessie
  kan pas als de opzet goedgekeurd is; de coach maakt er telkens één.
- **Goedkeuren** vraagt de coach meteen de volgende sessie, in hetzelfde
  gesprek en in de woorden van de gebruiker ("Push is goed. Maak nu Pull."),
  bewaard als een vraag die hij typte. **Aanpassen** vraagt wat er anders
  moet en stuurt dat; de coach maakt alleen die stap opnieuw. Een oudere
  kaart van een opzet of sessie die intussen herschreven is, biedt geen
  *Goedkeuren* meer (`outline_at`, en de `updated_at` van de routine).
- **Start schema** pas als de opzet en elke sessie goedgekeurd zijn: op de
  kaart van de laatste sessie, en onder Schema's, dat toont hoe ver een
  schema in de maak is. Een schema van voor deze stap was heel: de migratie
  (v55) zet alles op goedgekeurd, en het blijft startbaar.
- **Kleinere aanvragen**: meer stappen zijn meer aanvragen, dus elke aanvraag
  is kleiner gemaakt. De stand van het schema - de opzet, en elke sessie tot
  dan kort - gaat mee met de instructies, met de ene stap die nu moet, zodat
  de coach ze niet hoeft op te zoeken; van het gesprek gaan zes beurten mee
  in plaats van twintig. En het gesprek van een schema krijgt alleen de
  opzoekingen die het bouwen vraagt: elke aangeboden opzoeking gaat met elke
  aanvraag mee.
- **Een lopend schema** verandert één sessie of zijn opzet meteen als de
  gebruiker erom vraagt, met de sessie zoals ze was bewaard: daar is het al
  gekozen. Het voorstel van zondagavond blijft een heel schema op één kaart.

## 223. De wissel van Trainen in het midden, met een lijntje

De wissel tussen *Workouts* en *Schema's* (220) stond rechtsboven als een
pil met twee icoontjes. Gevraagd: in het midden, zoeken en ⋮ rechts, en geen
druppel. Na een mockup van drie opties (tekst zonder titel, icoontjes met
titel, icoon en tekst) en daarna vier vormen voor de icoontjes, gekozen:
icoontjes met de titel erbij, en een lijntje onder het gekozen icoon.

- **Precies in het midden van het scherm**, niet van de ruimte tussen titel
  en knoppen: de wissel ligt over de balk heen. Met grote letters op een
  smalle gsm wordt de titel iets kleiner in plaats van eronder te lopen.
- **Het lijntje schuift** naar het andere icoon, en de lijst eronder schuift
  mee van dezelfde kant in: *Workouts* van links, *Schema's* van rechts.
  Geen veeg: opzij vegen gaat al van tabblad naar tabblad.
- **Zoeken en ⋮** horen bij je eigen routines en staan alleen bij Workouts.
  *Stoppen* van een lopend schema kreeg een icoon.

## 224. De check voor je training

Gevraagd als volgende stap na het schema: voor een sessie zeggen of ze
vandaag kan. Na een mockup met vier vragen - ook zonder schema, wat
*lichter* is, een regel in het ochtendrapport, en hoe streng - zei de
gebruiker "maak het maar"; dus telkens het voorstel.

- **FitLog rekent het zelf uit**, offline en gratis, uit wat het al weet:
  de herstelschatting, je nacht en je horloge. De coach komt er pas bij op
  *Waarom?*, en dan als een vraag die klaarstaat, niet verstuurd: een vraag
  kost geld, dus de gebruiker verstuurt ze.
- **Drie soorten seinen, elk één keer**: een spier met minstens drie
  werksets in de sessie die nog meer dan twaalf uur nodig heeft (een paar
  uur kan een schatting niet onderscheiden, en één set van iets is niet
  waar een sessie om draait); een nacht korter dan zes uur of met een score
  onder 60; een HRV of rusthartslag voorbij de grens waarvan de
  herstelschatting ze meetelt - dezelfde lijn, zodat de twee elkaar niet
  tegenspreken. Hoeveel spieren er ook wachten, het is één sein.
- **Niet strenger**: één sein is gaan, met een regel; pas twee is *beter
  wachten*. Eén korte nacht of één spier die nog wat nodig heeft, is een
  gewone trainingsdag.
- **Beter wachten** stelt met een schema de open sessie van de week voor
  met de minste seinen, en bij gelijke stand de minste uren die haar spieren
  nog nodig hebben: de dagen zijn een richtlijn, een sessie telt op welke
  dag ook. Zonder schema is er geen andere sessie, alleen *lichter* of
  *toch*. Wacht elke sessie, dan zegt de check dat: rust, of lichter.
- **Lichter** is wat de deload-instellingen van een sessie maken, voor die
  ene sessie, zonder deload. Ze is `is_deload`, zodat wat je kan erover heen
  kijkt, en daarnaast `is_light` (v56, een kolom erbij): een deload is een
  rustweek, één lichtere sessie niet. Haar sets tellen mee bij de sets per
  spiergroep, en ze breekt de weken training niet. Recordpogingen volgen de
  deload-instelling. In een deload is een sessie al lichter: niet nog eens.
- **Waar het staat**: als regel onder de sessie op Vandaag, en bij beter
  wachten is het blok erover - met *Kan beter wachten* als titel en de
  sessie klein erboven, niet "Legs kan beter wachten" uit de mockup: op een
  smalle gsm met grote letters viel na een lange naam net het oordeel weg.
  *Of* met de andere keuzes staat er alleen als de eerste keuze eronder
  past; bij elke open sessie onder Schema's; en als
  één zin in het ochtendrapport, ook voor de coach. Het kleine Vandaag-blok
  heeft er geen plaats voor en blijft de naam en Start. Weet de check niets
  - geen recente training van de spieren, geen nacht, geen horloge - dan
  zegt hij niets.
- **Vers**: de check wordt opnieuw uitgerekend als wat hij leest verandert,
  en als je terugkomt in de app. Geen klok die elk kwartier tikt: die bleef
  hangen in elke test die zijn eigen container houdt, en een scherm dat
  open blijft liggen, toont tot er iets verandert de check van toen.

## 225. Schema's: een lijst van deze week, de sessie van nu open

Het scherm van een lopend schema liep achter en zei alles twee keer: de week
als label en als strook, de split in de naam en eronder, "deze week" boven
de kaart en erin, "dagen zijn een richtlijn" telkens weer, en *+ Schema*
zweefde over de laatste sessie terwijl er maar één schema tegelijk loopt.
Gevraagd: beter, en eerst mockups die echt verschillen. Vier in schets (een
agenda per dag, de volgende sessie centraal, het hele schema in een raster,
een compacte lijst), drie uitgewerkt op 360dp met grote letters; gekozen:
de compacte lijst.

- **Elk ding één keer.** De weken zijn een ring naast de naam: tot nu
  gevuld, de deloadweek in amber, de week in het midden. Waar deze week om
  draait en hoeveel ervan gedaan is, is de regel onder de naam.
- **Deze week als één lijst**, de sessie van nu open: haar oefeningen op een
  regel, *Start* en *Lichter*. Welke dat is, beslist hetzelfde als Start en
  Vandaag: de eerste die nog open is, of de sessie die het meest klaar is
  als de check dat zegt (224). Een tik op een andere open sessie zet die open; een gedane,
  of een sessie voor het schema begint, opent haar routine. De dag waarvoor
  een sessie bedoeld is, staat er alleen waar de check niets zegt.
- **In de balk**: het gesprek van het schema als icoon, met een stip als de
  coach iets voorstelt - de kaart met het voorstel blijft er ook, het is
  iets om op te antwoorden. Onder ⋮ *Nieuw schema*, *Over dit schema* (de
  split, wie de cijfers bijstelt, wanneer het begon, elke week met waar ze
  om draait) en *Stoppen*.
- **Geen zwevende knop terwijl een schema loopt.** Dat wijkt af van de
  vraag om *+ Schema* gelijk te maken aan *+ Routine* (220): toen was er
  nog geen lijst van deze week waar hij overheen viel. Zonder lopend
  schema staat hij er wel, pas als vaststaat dat er geen loopt - anders
  verscheen hij even en ging hij weer.
- **De andere schema's** - in voorbereiding en eerdere - zijn met een
  lopend schema één regel per soort die openklapt. Zonder lopend schema
  zijn zij wat er is, en staan ze als vroeger.

## 226. Lichaamsmetingen: de maten op een figuur

Het scherm was een lijst van twaalf uitklaprijen in een stijl die nergens
anders in de app terugkomt: tien zeiden "Nog geen meting", rechts bij
Gewicht stond "0 kg" zonder te zeggen waarvan, links en rechts waren twee
losse rijen, en *+ Meting* zweefde erover. Gevraagd: beter en passend bij de
rest. Vier mockups (tegels, een figuur, meetrondes als logboek, eerst de
grafiek); gekozen: de figuur.

- **Gewicht en vetpercentage** staan bovenaan als twee tegels: dat zijn
  geen omtrekken en ze horen niet bij één plek op het lichaam.
- **De omtrekken staan naast de figuur**, elk met een lijn naar waar je ze
  meet, links en rechts zoals in een spiegel - zo meet je ze ook. Naast de
  figuur staat "Arm L": "Arm links" past daar niet met grote letters.
  Wat gemeten is, heeft een waarde en een gevulde stip; wat niet, *+ meten*.
- **De rijen naast de figuur zijn even hoog**, twee regels tekst, en de
  figuur is zo hoog als de rijen samen: grotere letters maken alles groter
  in plaats van de ene maat over de andere te leggen.
- **Een tik** op een maat zonder meting opent meteen de meting, met die maat
  al gekozen; op een gemeten maat haar verloop, met het verschil en
  *waarvan*: "gelijk sinds 4 okt", "+0,5 cm sinds 4 okt". Geen zwevende
  knop meer: elke maat is haar eigen knop.

## 227. Herstel is vandaag, Gezondheid de laatste 30 dagen

Na de schermronde (PLAN.md §2.1) stond op Herstel en Gezondheid veel dubbel:
afgelopen nacht in het ochtendrapport, in het blok Slaap en nog eens op
Gezondheid; je gewicht op Gezondheid, Lichaamsmetingen en Profiel; de vraag
"kan ik vandaag trainen" in het rapport, terwijl de check (224) er niet
stond. Na een rapport en mockups gekozen: de twee schermen apart houden, elk
met één vraag.

- **Herstel is vandaag.** Bovenaan de check van de volgende sessie, met het
  ochtendrapport in dezelfde kaart, in woorden: de score en de pillen die
  het rapport bovenaan had, zeiden wat de regel van de nacht eronder ook
  zegt. Afgelopen nacht is één regel - wanneer, hoe lang, de score, de
  fasen - met een tik om aan te passen. De spiergroepen zijn een lijst; Fris,
  Stijf en Pijnlijk staan in een blad achter de spiergroep, met waarom de
  schatting is wat ze is, in plaats van drie knoppen onder elke spier. De
  vaste uitleg bovenaan en onderaan staat achter de ⓘ.
- **Gezondheid is de laatste 30 dagen.** Slaap is je gemiddelde, je
  gemiddelde score en een balkje per nacht, niet nog eens afgelopen nacht
  met haar fasen. Gewicht is een regel naar Lichaamsmetingen (226), geen
  tweede grafiek. Health Connect is één regel bovenaan, met wanneer het
  laatst was, en ophalen is het pijltje in de balk; het tandwiel en het vak
  met de knop gingen weg. De uitleg bij HRV en rusthartslag staat achter de
  ⓘ van hun kaart.
- **Je gewicht op één plek**: Profiel heeft onder Gegevens *Gewicht en
  maten*, met je laatste weging, en leidt naar Lichaamsmetingen.
- Mee opgelost in dezelfde ronde: de namen in de tabbalk op één regel met
  grote letters, ronde getallen met een komma langs de grafieken, een
  hoofdletter voor een spiergroep die op zich staat, en het balkje met
  slaapfasen dat 0 hoog was.

## 228. Voortgang: minder regels, één grafiek, gewicht als regel

De volgende in de schermronde (PLAN.md §2.1). Na een rapport en een mockup
gekozen; voor Meer uit drie varianten de lijst zonder kaart (A).

- **Een geschatte 1RM op een hele kilo of pond**, op Voortgang en bij Staat
  stil: "118 kg", niet "118,25 kg". Het ging door dezelfde opmaak als een
  gelogde set, die de kwart kilo toont die je op een stang kan leggen; een
  schatting uit een set van drie is niet zo precies. De verandering is het
  verschil tussen de twee afgeronde getallen, zodat ze optelt tot wat er
  staat. Records en de grafieken van een oefening houden hun kwart kilo: een
  record moet zichtbaar boven het vorige uitkomen.
- **Staat stil** is per oefening één regel, "6 weken stil · beste 99 kg",
  zonder het pijltje dat de kop herhaalde.
- **Een hoofdoefening in twee regels**: de naam en waar ze staat, dan de
  verandering met het lijntje ernaast. "geschatte 1RM" staat één keer in de
  kop; een schermlezer hoort het bij elk getal.
- **Training heeft één grafiek** met een keuze Volume, Workouts of Sets, in
  plaats van een grafiek voor volume en een voor workouts. De keuze blijft
  staan zolang de app open is, zoals de periode; de lopende week of maand
  staat lichter.
- **De uitleg bij Sets per spiergroep staat achter een ⓘ**, op de regel
  "Werksets per week" in de kaart. In de kop maakte de knop die kop hoger
  dan alle andere.
- **Je gewicht is een regel onder Meer**, *Gewicht en maten*: je laatste
  weging en hoeveel ze in de periode veranderde, naar Lichaamsmetingen. Het
  blok Lichaamsgewicht met zijn eigen grafiek ging weg; die grafiek staat
  op Lichaamsmetingen. Dat is een tweede ingang naast Profiel (227), maar
  geen tweede plek: het gewicht zelf staat alleen op Lichaamsmetingen.
- **Meer is een lijst op de pagina**, elke ingang met een icoon op een
  tint. In een kaart leek het iets om te lezen in plaats van om op te
  tikken. De volgorde: wat je deed, dan wat over je lijf gaat.
- Een bedrag en een datum in zo'n regel breken niet meer middenin ("12 /
  okt" met grote letters).

## 229. De coach leest weekdagen af; het promptbudget gaat naar 4700 tekens

De coach had elke datum juist en elke weekdag één dag te vroeg: een leg day
van woensdag 28 oktober werd "dinsdag", de rows van de dag ervoor
"maandag". De opzoekingen geven datums zonder weekdag (2026-10-27), en het
model rekende die zelf uit alsof het een jaar eerder was - in 2025 viel 28
oktober op een dinsdag. "Gisteren" en "vandaag" klopten wel.

De systeemprompt heeft nu onder "Vandaag is het ..." vorige, deze en
volgende week, elke dag met zijn weekdag ("di 27/10"), en de regel dat een
weekdag daar wordt afgelezen en nooit zelf uitgerekend; buiten die weken
noemt de coach er geen. Dag en maand zonder jaar, om de prompt kort te
houden: in drie weken komt geen dag twee keer voor. De datums in de
opzoekingen bleven zoals ze waren, omdat de coach ze ook teruggeeft, zoals
het begin van een deload.

Dat kost zo'n 330 tekens per vraag, en de prompt zat al tegen zijn budget
van 4300 (139). Het budget gaat naar 4700: een coach die je trainingen op de
verkeerde dag zet, is erger dan 80 tokens per vraag.

## 230. De workout: de set waarin je typt in beeld, een rustiger kaart

De volgende in de schermronde (PLAN.md §2.1). Na een rapport van tien punten
koos de gebruiker de fout (1) en een mockup voor 2 tot 6, en daarna ook 7 tot
10 zoals het rapport ze voorstelde.

- **Het toetsenblok bedekt de set niet meer.** Een set onderaan het scherm,
  aangetikt of bereikt met "volgende", schuift net boven het blok, meteen en
  nog eens als het blok helemaal boven is. Het blok zegt onder wat het
  vraagt welke set het is: "Set 4 · Bankdrukken", of "Warming-up · ..." bij
  een warming-up. De naam van de oefening staat bovenaan haar kaart, en die
  is vaak al uit beeld.
- **De notitieregel staat er alleen als er een notitie is**, van nu of van
  vorige keer als hint. Een nieuwe begint in het menu. Een notitie uit het
  menu kwam vroeger niet op de kaart tot die opnieuw gebouwd werd; dat doet
  ze nu wel. Maak je de notitie leeg terwijl je typt, dan blijft de regel tot
  je hem verlaat.
- **Leegmaken is een kruis.** Het had het icoon van de wistoets in het
  raster, die één cijfer wist; het leken twee keer dezelfde knop. Het vinkje
  loopt door over de laatste twee rijen, waar naast de 0 een leeg vak stond.
- **Een superset is zijn rand en "Superset A" onder de naam**, zoals in de
  routine-editor. De streep links en de letter voor de naam gingen weg; de
  streep stak uit voorbij de ronde hoek, en had de kaart twee keer opgemeten.
- **De foto voor de naam, de naam in tekstkleur**, zoals in de
  routine-editor. In de accentkleur leek elke kaart met een link te
  beginnen.
- **Het menu per oefening in twee groepen**: wat je met de sets doet, dan
  wat je met de oefening doet, dan verwijderen. De schijvenberekening ging
  eruit; het toetsenblok biedt ze al aan bij een halterstang, met het getal
  dat je typt. Warming-up staat er alleen bij een oefening met een gewicht
  om naar toe te werken, dus niet bij lichaamsgewicht, tijd, cardio of
  geassisteerd.
- **"Volgende sets invullen als de afgevinkte"**, niet "Lege sets invullen
  zoals de laatste" uit de mockup: het vult elke niet-afgevinkte set na de
  laatst afgevinkte, ook een die al iets bevat. "Lege" zou beloven dat een
  ingevulde set blijft staan.
- **Een rust die voorbij is, biedt alleen nog sluiten**, en gaat een halve
  minuut later vanzelf weg: lang genoeg om te zien als je opkijkt tussen twee
  sets, kort genoeg om niet de hele volgende set te blijven staan. Kom je pas
  later terug in de app, dan gaat ze zonder geluid weg; de melding heeft het
  al gezegd, en die melding blijft staan. Het volle scherm van de rust deed
  hetzelfde onder "Klaar": daar staat dan alleen "Terug naar je workout", en
  het sluit zichzelf als de timer weggaat in plaats van "Geen rusttimer" te
  tonen. "Wat volgt" in de balk, dat het rapport als extra noemde, is niet
  gebouwd.
- **"Invullen" staat naast "Vorige keer"**, niet naast de titel, zodat die op
  één regel blijft. Met grote tekst is de hint even hoog als voorheen; met
  gewone tekst iets hoger, omdat de knop zijn eigen regel nodig heeft.
- **Afronden zegt wat er met de sets gebeurt**: "Weglaten en afronden" en
  "Bewaren en afronden", niet "Lege sets weglaten" uit het rapport. Het gaat
  om sets die niet afgevinkt zijn, en daar kan al iets in staan.
- **"Machine · machine" staat er één keer**, in de uitleg en op de pagina van
  een oefening: het materiaal valt weg als het hetzelfde woord is als het
  type.

## 231. Eerst testers via de website, niet meteen de Play Store

De maker wil dat meer Android-gebruikers FitLog proberen voor het in de Play
Store komt. De downloadpagina (`docs/index.html`, GitHub Pages) en de
releases op GitHub bestonden al, maar de knop gaf 1.66.1: 1.67 tot 1.68.1
waren nooit op GitHub gezet, want die stap zat niet in de vaste gang van een
release. Na een rapport en een mockup koos de maker A1, B, C en D.

- **Elke release ook op GitHub (A1).** Met de GitHub CLI: `gh release create`
  hangt de bestanden aan een release, na de push. De maker logt één keer zelf
  in met `gh auth login`; de sleutel blijft in zijn aanmelding op zijn pc, en
  wie de release maakt krijgt hem nooit te zien. Zo biedt de site altijd wat
  er op de gsm van de maker staat.
- **Twee bestanden in plaats van één (B).** `fitlog.apk` is voor 64-bit-gsm's,
  ongeveer 63 MB; `fitlog-32bit.apk` voor de enkele oudere. De APK voor
  allebei was 102 MB, waarvan 33 MB voor 32-bit-gsm's en 6 MB voor emulators:
  Flutter laat zijn eigen code voor andere processoren weg, maar niet die van
  andere pakketten (de QR-scanner, sqlcipher). De build laat die nu weg voor
  elke processor die `--target-platform` niet noemt. Beide bestanden hebben
  hetzelfde versienummer, zonder de 1000-tallen die `--split-per-abi` erbij
  zou tellen: een gsm installeert er maar één, en zo kan de maker later weer
  terug naar één bestand zonder dat iemand een "oudere" versie krijgt.
- **De pagina is er een voor testers (C).** Bovenaan "Testversie voor
  Android", de versie, de datum en de grootte; daaronder wat je krijgt, wat
  er nieuw is, installeren in vier stappen, "Je test mee", vragen met de
  vingerafdruk van de sleutel, en dan de coach en de privacy zoals ze waren.
  Alles staat vast in de pagina en wordt bij elke release bijgewerkt: ze
  laadt nog steeds niets van buitenaf, ook niet de nieuwste versie van GitHub.
  Een test houdt de knop gelijk met `pubspec.yaml`. Geen schermafbeeldingen:
  daar is (nog) niet voor gekozen.
- **De naam is Kobe Vandenberk**, zoals op de site. In de handtekening van de
  app staat "Kobe Van den Berk"; die blijft zo, want een andere sleutel
  betekent dat geen enkele gsm de app nog kan bijwerken. Alleen wie de
  handtekening met een technisch hulpmiddel bekijkt, ziet hem.
  *(Sinds 407 is er toch een nieuwe sleutel, met de juiste naam.)*
- **Wat Google van plan is.** Sinds 30 september 2026 moeten apps buiten de
  Play Store in vier landen van een geregistreerde ontwikkelaar komen; in 2027
  wereldwijd, voor Europa zonder datum. Voor een kleine groep is er een gratis
  account voor beperkte verspreiding, tot 20 toestellen, zonder
  identiteitsbewijs. Nu niets te doen; het staat in PLAN.md §2.4.

## 232. Iets melden en een nieuwe versie zoeken, zonder verbinding

Wie FitLog test, moet de maker iets kunnen laten weten en kunnen zien of er
een nieuwere versie is. Allebei staan in de instellingen onder Over, en geen
van beide maakt een verbinding: alleen de coach mag dat (124).

- **Iets melden** geeft de mail-app een e-mail aan de maker, met twee vragen
  en onderaan de versie, het merk en model van de gsm en de Android-versie. De
  gebruiker ziet alles en beslist of het vertrekt; zonder mail-app gaat de
  tekst naar het klembord, met het adres erbij. Hetzelfde pad als een
  coachantwoord melden (211). Het model vraagt de app aan Android, via een
  eigen kanaaltje.
- **Nieuwe versie zoeken** zegt welke versie je hebt en opent de
  downloadpagina in de browser, niet over de app: daar komt de download
  binnen en start de installatie. De app vraagt nergens na welke versie de
  nieuwste is.
- **Onder Instellingen → Over**, niet rechtstreeks op Profiel zoals de mockup
  zei: daar staat ook Over FitLog, en Profiel gaat over jou. De site zegt
  "Profiel → Instellingen → Iets melden".

## 233. Geplande prompts: na je workout, en je eigen woorden voor het ochtendrapport en het weekoverzicht

Gevraagd: meer van de coach, met een eigen prompt in de instellingen. Na elke
workout zegt de coach iets over de samenvatting, op een vraag die de
gebruiker zelf instelt ("geef een kritische mening over mijn workout"), en
zo op meer plaatsen. Na een rapport met elf momenten en een mockup koos de
maker de eerste ronde: het scherm, *Na je workout*, en eigen woorden voor de
twee momenten waar de coach al schreef.

- **Waar.** *Instellingen → AI-coach → Geplande prompts*, onder een kopje
  *Vanzelf*. Per moment een schakelaar, de prompt, voorbeelden om aan te
  tikken, de lengte (kort, normaal, lang: hoogstens drie, vijf of tien
  zinnen), wat de coach krijgt, en uitproberen. De lijst toont alleen de
  momenten die er zijn; de andere uit het rapport (voor je workout,
  stilstand, een schema dat af is, ...) komen er pas bij als ze gebouwd zijn.
- **De app rekent, de coach verwoordt**, zoals bij het ochtendrapport (164):
  één vraag zonder tools, met de feiten die FitLog uitrekende. Een vaste
  prijs per moment, en de coach kan niets opzoeken wat niet bedoeld was. Wie
  verder wil, tikt *Verder vragen*: dat zet het antwoord klaar in een nieuw
  gesprek, waar de coach wel opzoekt. Versturen doet de gebruiker.
- **Jouw woorden, onder vaste regels.** De prompt zegt wat de coach schrijft,
  niet wat hij mag: Nederlands, alleen wat in de feiten staat, geen arts, en
  hoe de feiten te lezen (wat `open` of `deload` betekent) blijven van de app
  en staan boven de prompt. Woorden gelijk aan die van de app worden als
  "de gewone" bewaard (null), zodat een volgende versie ze nog kan verbeteren.
- **Na je workout** staat standaard uit: het is een vraag per workout, op de
  sleutel van de gebruiker. Aan vraagt de samenvatting het één keer, meteen
  bij het openen; de coach krijgt de workout set per set met type en status,
  wat de routine vraagt, elke oefening de vorige keer (de laatste keer
  *ervoor*, zonder deload, op dezelfde manier: met één arm of twee), de
  records, de duur, het volume, de notities en, met Health Connect gedeeld,
  de hartslag. Hoe zwaar het voelde, staat er alleen in als dat al ingevuld
  was: de vraag gaat bij het openen, de keuze komt daarna. *Opnieuw* vraagt
  het nog eens. Het antwoord blijft bij de workout (schema v57,
  `workout_answers`, één rij per workout, met de prompt en de feiten van
  toen) en gaat mee als de workout verwijderd wordt; *Ongedaan maken* houdt
  het, want dan was er nog niets verwijderd. Ook een fout blijft bewaard,
  zodat een samenvatting die opnieuw opent niet opnieuw vraagt. In
  Geschiedenis staat het antwoord bij de workout; zonder antwoord en met de
  prompt aan staat er *Vraag de coach*.
- **Het ochtendrapport en het weekoverzicht** gebruiken de prompt van de
  gebruiker in plaats van hun vaste opdracht. Wat er stond, is nu "de
  gewone", zodat er niets verandert zolang niemand iets aanpast - op één
  ding na: het weekoverzicht mocht vier zinnen, *Normaal* is er vijf. Een
  vierde lengte voor één zin verschil was het niet waard. Uit schrijft FitLog
  het rapport zelf en is het weekoverzicht zijn cijfers, zonder vraag; de
  kaart van de coach op het weekoverzicht verdwijnt dan, tenzij er al iets
  geschreven was.
- **Profiel en geheugen gaan mee** bij alle drie, zoals bij een gewone vraag
  in de chat: wie "wees kritisch" vraagt, wil dat de coach zijn knie kent.
  Voor het ochtendrapport en het weekoverzicht is dat nieuw; de
  privacyverklaring zegt het.
- **Eén plek om te vragen** (`askMoment`): sleutel, daglimiet, profiel,
  geheugen en fouten, voor alle drie. De twee reporters hadden elk hun kopie.
  De antwoorden na een workout tellen mee in de dagbalk.
- **Uitproberen** gebruikt wat er in het veld staat, ook als de laatste toets
  net gevallen is, en vervangt wat er was: het antwoord bij je laatste
  workout, het rapport van vanochtend, het overzicht van je laatste week.

## 234. Geplande prompts: de andere momenten, en eigen snelle vragen

Gevraagd na de eerste ronde (233): "voeg de andere al maar toe". Dus alle
momenten uit het rapport, elk met een eigen prompt, standaard uit.

- **Voor je workout**: als het scherm van een workout opent, bovenaan, drie
  regels tot je erop tikt. De sets zoals ze klaarstaan, elke oefening de
  vorige keer, welke stilstaan, en vandaag zoals het ochtendrapport het ziet
  (herstel en de check).
- **Maandoverzicht**: een nieuw scherm onder Voortgang, een maand per keer,
  naast de maand ervoor: workouts, sets, volume, records, sets per
  spiergroep, gewicht en slaap. De coach schrijft over een maand die voorbij
  is: op de eerste om 9:00 met een melding, of als je het scherm opent. Over
  een maand zonder trainingen niets.
- **Een oefening staat stil**: één keer per keer dat ze stilvalt (de
  oefening en de dag van de laatste stap vooruit), onder de kaart bij die
  oefening, met de cijfers die de coach in de chat al krijgt - die staan nu
  op één plek (`plateauForCoach`). Met dit moment aan verdwijnt *Vraag de
  coach* op de kaart: dat zou twee keer hetzelfde zijn.
- **Beter wachten**: hoogstens één keer per dag en sessie, als de check dat
  zegt. Het blok op Vandaag heeft een vaste maat: het vraagt, en toont een
  regel van het antwoord als er plaats is; het hele antwoord staat in het
  blad achter *Andere keuzes*.
- **Je schema is af**: onder het schema dat het laatst afliep, met per week
  hoeveel sessies gedaan werden en per oefening de geschatte 1RM van de
  eerste en de laatste week. Bij oudere schema's staat het alleen als het er
  al is.
- **Een mijlpaal**: als een workout er een haalt (de eerste, 10, 25 ...
  workouts; weken op rij; ton; records), op de samenvatting onder het
  antwoord van *Na je workout*, en de laatste ook op Profiel. Geen melding,
  anders dan het rapport zei: je staat dan al in de app.
- **Na een weging**: op Lichaamsmetingen, hoogstens één keer per week; de
  weegschaal van Health Connect alleen als je die deelt.
- **Een tijd niet getraind** en **een vrij moment** antwoorden in de chat,
  met een melding: de vraag en het antwoord als een gesprek van zichzelf, om
  op door te gaan. Niet getraind kijkt elke dag om 18:00 (na 2 tot 14
  dagen, standaard 5), één keer per keer dat je stilvalt. Het vrije moment op
  een dag en uur die je kiest, over je laatste zeven dagen. De kost staat op
  het antwoord in het gesprek, zodat de dagbalk het niet dubbel telt.
- **Eén wekker** voor wat met een melding komt (id 7303), zoals die van het
  ochtendrapport en de week. Ze draagt haar tijden zelf mee: met een pincode
  is de database dicht, en de volgende moet toch gezet worden. Met een
  pincode zegt een melding dat er iets klaarstaat; na het ontgrendelen wordt
  het gevraagd en neemt het de plaats in van die melding. Tot twee dagen
  later wordt een gemist moment nog gevraagd, niet later.
- **Eigen snelle vragen**: tot tien, als knopjes in de coach - bij een leeg
  gesprek onder *Jouw vragen*, in een lopend gesprek in een rij boven het
  veld. Eén tik stelt de vraag. Niet in het paneel over andere apps, anders
  dan het rapport zei: dat is een ander scherm, en tijdens een workout opent
  de chat hetzelfde gesprek.
- **Waar het bewaard wordt** (schema v58): `moment_answers`, één rij per
  moment en waarover, met de prompt en de feiten van toen; een kolom
  `option` op `coach_prompts` voor het aantal dagen en het vrije moment;
  `quick_questions`. Het antwoord na een workout blijft in `workout_answers`
  (v57). Wat een workout voor zich kreeg, gaat mee als ze verwijderd wordt.
- **Uitproberen** kan bij elk moment, op het nieuwste waar het over kan
  gaan; in de chat is een probeersel een gesprek van zichzelf, dat het echte
  moment niet in de weg zit.

## 235. Een gesprek opent op het laatste bericht

Gemeld: open je een gesprek van eerder, dan stond het bovenaan, en moest je
helemaal naar beneden scrollen om verder te typen. De coach zelf start nog
altijd op een leeg gesprek (217); dit gaat over een gesprek dat je opent,
uit het paneel, een melding, *Open het gesprek* of *Verder vragen*.

- **De lijst staat omgekeerd**: ze begint bij het nieuwste bericht, onderaan.
  Er is geen sprong naar beneden na het openen, ook niet als foto's nog
  laden: de lijst begint daar. Een kort gesprek staat zoals voordien
  bovenaan, onder de balk.
- **Elk gesprek opent onderaan**, ook als je van het ene naar het andere gaat
  terwijl je in het eerste naar boven scrolde: waar je in het ene was, neemt
  het andere niet over.
- **Terwijl de coach schrijft**, groeit het antwoord onderaan en schuift de
  rest omhoog. Sta je onderaan, dan blijft de nieuwste regel in beeld, zonder
  dat de lijst er telkens achteraan springt. Scrolde je een stukje (tot 160
  pixels), dan ga je mee naar beneden, zoals voordien. Scrolde je verder
  omhoog om iets te lezen, dan schuift de lijst in dezelfde beweging mee, en
  blijft wat je leest staan. Een omgekeerde lijst doet dat niet vanzelf: het
  nieuwste bericht staat daarom in een stuk van zichzelf onderaan, dat de
  plek bijstelt als het groeit.
- **Een vraag sturen** brengt je onderaan, bij je vraag. Voordien bleef de
  lijst staan waar je was.

## 236. Gesprekken vastpinnen en in mappen

Gevraagd: "mappen kunnen maken voor chats die je vaker gebruikt. dit zou
moeten werken als chats kunnen pinnen." Gebouwd zoals de mockup.

- **Waar het staat** (schema v59, alleen optellen): `chat_threads.pinned`
  en `folder_id`, en een tabel `chat_folders`. Geen verwijzing op
  `folder_id`, zoals op `workout_id` en `plan_id` (220): een map die weggaat,
  zet haar gesprekken los in plaats van ze mee te nemen.
- **Het paneel**: bovenaan *Vastgepind*, dan de mappen (naam en aantal,
  open of dicht met een tik), dan *Nu* en de dagen. Wat vastgepind is of in
  een map zit, staat niet nog eens onder *Nu* of een dag. Een vastgepind
  gesprek in een map staat wel in die map, met een speld: daar hoort het, de
  speld is een snellere weg ernaartoe. Zoeken gaat over alles, zoals
  voordien. Schema's krijgen dit niet: die hebben hun eigen tabblad.
- **Het menu van een gesprek** (⋮ of lang drukken): *Vastpinnen* of
  *Losmaken*, *Naar map…* (de mappen en *Nieuwe map*), *Uit map halen* als
  het in een map zit, dan *Hernoemen* en *Verwijderen*. Een gesprek dat in
  een map gaat, opent die map, zodat je ziet waar het heen ging. Vastpinnen
  of verplaatsen verandert niets aan de volgorde: die blijft het laatste
  bericht.
- **Het menu van een map**: *Hernoemen* en *Verwijderen*. Verwijderen
  vraagt eerst, en zegt dat de gesprekken blijven, zonder map.
- **Anders dan het plan**: een map onthoudt of ze dicht is
  (`is_collapsed`), zoals een map van routines op Trainen. Zonder dat stond
  elke map weer open of dicht bij elke keer dat je het paneel opent. *Nieuwe
  map* met een naam die er al is (in hoofd- of kleine letters), is die map:
  twee mappen met één naam zouden alleen verwarren. *Alle gesprekken wissen* in de
  instellingen neemt de mappen mee: ze waren er alleen om gesprekken in te
  houden.

## 237. Commando's na een /

Gevraagd: "custom commando's ... denk aan: /compact in claude code maar dan
handige functies voor de coach." De lijst uit de mockup, "is denk ik al
goed".

- **De lijst**: begint wat je typt met een /, dan staan de commando's die
  passen boven het veld, met wat ze doen en *gratis* of *1 vraag*. Een tik
  voert er een uit, of zet het in het veld als er iets achter moet
  (*/onthoud*, */map*). Zolang de coach schrijft, gaat er niets: ook geen
  commando, zoals de knop Versturen dan niets doet.
- **Gratis**, er gaat niets naar Google: */nieuw*, */onthoud* (met het
  kaartje dat de coach zelf ook geeft; uit is uit en vol is vol),
  */geheugen*, */kosten* (dit gesprek en vandaag, zoals de dagbalk telt),
  */pin*, */map* en */help*. Wat ze zeggen, staat boven het veld als *Van de
  app*, niet als bericht van de coach, en wordt niet bewaard: het gaat weg
  met de volgende vraag, een ander gesprek of ✕.
- **Eén vraag**: */workout*, */week* en */maand* stellen de prompt van dat
  geplande moment, ook als het uit staat, zonder tools, met de feiten van
  dat moment (`askMoment`), en het antwoord komt in dit gesprek als vraag en
  antwoord. Onder het antwoord staat wat meeging, zoals bij een opzoeking.
  */samenvat* vraagt een samenvatting zonder tools (`askOnce`, uit
  `askMoment` gehaald) en begint daarmee een nieuw gesprek, *Verder uit:
  <titel>*, in dezelfde map; het oude blijft. */schema* is een gewone vraag
  in het gesprek van een schema.
- **Eigen commando's**: een snelle vraag krijgt met de knop / een naam
  (letters en cijfers, niet een van de app, niet twee keer). */naam* stelt
  dan die vraag, als een gewone.
- **Iets na een / dat geen commando is**, zegt *Geen commando*, en blijft in
  het veld staan. Een vraag begint nooit met een /, dus wat ermee begint is
  altijd als commando bedoeld.
- **Anders dan het plan**:
  - `quick_questions.command` kwam in schema v60, niet in v59 met de mappen:
    zo staat elke commit op zichzelf.
  - */pin* pint vast, of maakt los wat al vastgepind is.
  - */week* gaat over de laatste zeven dagen, zoals het vrije moment, niet
    over de kalenderweek van het weekoverzicht: op een maandag stond daar
    nog niets in. */maand* gaat over deze maand tot nu, naast de vorige; een
    maand zonder training zegt dat, en vraagt niets.
  - */samenvat* kan niet in het gesprek van een schema: dat gesprek hoort bij
    het schema, en een nieuw zou er los van staan. Het nieuwe gesprek begint
    met de vraag om samen te vatten, en dan de samenvatting: een gesprek met
    de coach begint met een vraag.

## 238. Het schemapaneel, zoals Cowork

Gevraagd: "Als je in schema's een chat aan het bekijken bent moet er meer
info komen die aangepast kan worden. ik wil dat dit ongeveer lijkt op de
cowork van claude ... Denk aan: week displayen, welke routine je wilt
aanpassen, en zo voort." Gebouwd zoals de mockup, "zoals in de mockup is
goed".

- **De strook**, in elk gesprek van een schema, onder de balk: de naam, en
  waar het staat - *Week 2 van 4 · 1 van 2 gedaan*, hoe ver het in de maak
  is, wanneer het begint of eindigde - met *n voorstel(len)* als de coach
  iets voorstelt. Een tik erop, of op het icoontje rechtsboven, opent het
  paneel.
- **Het paneel** komt van rechts over de chat, zoals de gesprekken van
  links. Bovenaan, boven de tabbladen, wat de coach voorstelt, met dezelfde
  kaart als in het gesprek (`PlanChangeCard`): Aanvaarden legt uit wat hij
  schreef zonder hem opnieuw te vragen (220). Wat je daar kiest, staat ook
  zo in het gesprek.
- **Week**: bladeren met ‹ en ›; per sessie de dag en *gedaan*, *open* of
  *gemist* - zoals Schema's het telt, in de week dat ze gedaan werd - wat de
  week vraagt (*+1 set per oefening*, de deload), en *Start* voor wat deze
  week nog te doen is. Start, Openen en Bespreek sluiten het paneel en
  gebeuren dan op het scherm eronder.
- **Sessies**: de focus en het aantal oefeningen. *Bespreek* zet *Over:
  Push A* boven het veld; de volgende vraag wordt *Over Push A: …*, en de
  sessie gaat mee zoals de coach een routine leest (`routineForCoach`, uit
  de tools gehaald), als wat er nu speelt - niet bewaard bij de vraag. Onder
  het antwoord staat dat ze meeging. *Openen* opent de routine-editor.
- **Weken**: elke week met wat ze vraagt, de deload in amber, deze week
  vet en *nu*.
- **Instellen**: het doel, de dagen en wie de cijfers bijstelt, meteen
  bewaard, zonder vraag aan de coach; en *Schema stoppen*, met dezelfde
  vraag als onder ⋮ op Schema's. Een afgerond schema kun je alleen
  bekijken.
- **Anders dan het plan**:
  - Andere dagen kiezen verschuift de sessies mee, in hun volgorde, één per
    dag vanaf maandag: anders stond een sessie nog op een dag die je
    weghaalde. Een sessie zonder dag over heeft er geen, en telt gewoon mee
    als je ze doet.
  - Bovenaan staan alleen de voorstellen van een lopend schema (`Aanvaarden`
    en `Houden`). De opzet en de sessies van een schema in de maak keur je
    goed in het gesprek zelf, zoals voordien: daar bouwt de coach ze stap
    voor stap.
  - De tabbladen zijn even breed, en een naam wordt kleiner als het krap
    wordt: in een schuivende rij viel *Instellen* op een smalle gsm van het
    scherm.

## 239. Herstel: een antwoord gaat door naar de volgende spier

Gemeld: om na een spiergroep de volgende te zeggen, moest je het blad
sluiten en de volgende aantikken - twee keer drukken. "Dit moet in 1 keer
kunnen." Twee ontwerpen in een mockup: een knop *Volgende*, of vanzelf door.
Gekozen: vanzelf door ("bouw b").

- **Fris, Stijf of Pijnlijk** bewaart het antwoord en schuift het blad naar
  de volgende spiergroep van de lijst; erboven staat *Bewaard: Borst:
  stijf*, zodat te zien is dat het bleef. Na de laatste gaat het blad dicht.
  Eén tik per spier, de hele lijst af.
- **‹ en ›** naast de naam, met *2 van 6* eronder, gaan terug of slaan er een
  over zonder antwoord. Met één spier in de lijst staan ze er niet.
- **Nog eens op hetzelfde antwoord** neemt het terug, zoals voordien, en het
  blad blijft dan staan: terugnemen is geen antwoord.
- **De volgorde** is die van de lijst toen het blad openging. Een antwoord
  verandert de schattingen, en de volgorde mag niet onder je duim schuiven.

## 240. Wat in een schema gedaan is, blijft gedaan

Gemeld: de coach paste in het gesprek van een lopend schema de pull day
aan, goed en in één keer, maar daarna was er alleen nog pull. De push van
die week stond in de geschiedenis, en toch zei het schema 0/5 in plaats
van 1/5, en dat push nog moest.

Oorzaak, twee keer. Een schema telde een sessie als gedaan via
`workouts.routine_id`, en die wordt leeg (`ON DELETE SET NULL`) zodra de
routine weggaat. En `save_plan_outline` - en Aanvaarden van een voorstel
op zondag - nam de sessies die het kreeg als het hele schema: wat er niet
in stond, ging weg. De coach gaf alleen de sessie die veranderde, en nam
zo de andere mee. Werden ze daarna opnieuw gemaakt, dan was het onder een
nieuw id, en wees de push van die week nergens meer naar.

Het voorstel van Kobe: een vast id per sessie, gemaakt bij het aanmaken
en nooit veranderd, en een workout die het bewaart. Dat id is er al - de
routine van de sessie houdt het zolang ze bestaat - dus:

- **Een workout bewaart zijn sessie.** Nieuw `workouts.plan_session_id`
  (v61): bij de start het id van de routine, als die een sessie van een
  schema is, en daarna nooit veranderd; geen verwijzing, zodat niets het
  leegmaakt. Wat gedaan is, telt het schema via die kolom, wat de routine
  intussen ook werd.
- **Een sessie gaat niet meer weg zonder dat het gezegd is.** Bij een
  lopend schema moet elke sessie in de opzet staan - bij haar naam - of in
  het nieuwe `remove` bij naam genoemd zijn; anders weigert FitLog, en
  verandert er niets. Zo ook een voorstel op zondag, al voor het een kaart
  wordt. Bij een ontwerp blijft het zoals het was: wat de coach weglaat,
  valt weg, want er is nog niets gedaan.
- **Hernoemen is dezelfde sessie.** Een sessie in de opzet met `was` - de
  naam die ze nu heeft - houdt haar id, haar oefeningen en wat erin gedaan
  is. Voorheen was een andere naam een nieuwe sessie.
- **Teruggezet onder haar naam is ze weer wie ze was.** Een sessie die
  weg was en terugkomt terwijl het schema loopt, krijgt het id terug dat de
  workouts van haar naam sinds de start bewaren (`formerSession`), zodat
  wat die week gedaan is weer meetelt.
- **De migratie herstelt wat al misging.** Elke workout van een sessie die
  er nog is, krijgt die sessie. Een workout zonder routine meer, gedaan
  terwijl een schema liep, krijgt de sessie van dat schema met dezelfde
  naam: precies de push van de melding, als de coach haar onder dezelfde
  naam terugzette. Een andere naam herkent de migratie niet; dat raadt ze
  liever niet.
- **De coach weet het ook.** De tools zeggen dat de opzet altijd alle
  sessies van de week heeft, en het gesprek van een lopend schema zegt
  hoe hernoemen en weghalen gaan. Een weigering noemt de sessies die
  ontbraken, zodat de coach het in dezelfde beurt goed doet.

## 241. Sleutels kwijt is niet alles kwijt

Uit het Fable-rapport (S1, en D15 "database weg, sleutel er nog"). De
opslag van de sleutels, `flutter_secure_storage` 11.0.0, staat standaard
op `resetOnError = true`: bij één waarde die Android niet ontsleutelt,
bijvoorbeeld na een update van Android, wist de plugin álle waarden. Daar
zaten elke kopie van de databasesleutel in, ook die onder de herstelzin.
De app hield zichzelf dan voor nieuw, stuurde je naar de onboarding, en
die maakte een nieuwe sleutel die de database die nog op de telefoon
stond nooit opende. De twaalf woorden hadden niets meer om te openen,
terwijl de tekst bij de herstelzin zei dat ze "de enige manier" waren.

- **Nooit meer zelf wissen.** `resetOnError: false`. Een fout is een
  fout, en de app zegt het: *Android geeft je sleutel niet vrij*, met
  *Opnieuw proberen*, de herstelzin, en *Opnieuw beginnen* alleen na twee
  bevestigingen. Dat geldt ook voor de alarmen, die dezelfde opties
  gebruiken.
- **Een tweede kopie van wat de herstelzin opent.** De sleutel ingepakt
  onder de twaalf woorden staat nu ook in `fitlog.recovery`, naast de
  database. Argon2 en de zin beschermen die, niet de Keystore, dus hij mag
  op schijf liggen; `allowBackup` staat uit, dus hij gaat nergens heen.
  Het bestand wordt in zijn geheel geschreven (eerst ernaast, dan erover).
  Een toestel van vóór deze versie krijgt het bij de eerste start, zolang
  de opslag nog leesbaar is. Wissen neemt het mee.
- **Geen sleutels, wel een database: herstellen, geen eerste start.**
  `startStepFor` beslist dat op één plek. *Je sleutel is weg, je gegevens
  niet* vraagt de twaalf woorden. Die openen de kopie op schijf; de
  database wordt gecontroleerd met die sleutel (`keyOpensDatabase`); pas
  dan worden de sleutels opnieuw geschreven, zoals op een toestel zonder
  pincode. De pincode ging mee met de rest; dat staat erbij.
- **Een opslag die niet wil, wordt pas dan leeggemaakt.** Weigert de
  opslag te schrijven, of blijft er een waarde staan die niet te lezen
  is, dan maakt `restoreKeys` hem leeg en schrijft opnieuw. Dat is wat de
  plugin vroeger op eigen houtje deed, maar nu pas als de sleutel in de
  hand is, de database ermee opent en de kopie op schijf staat. Daarna
  wordt de hele opslag teruggelezen, niet alleen de nieuwe sleutel.
- **Database weg, sleutel er nog.** De app maakte dan stil een lege
  database. Nu zegt hij het eerst, *Je gegevens staan niet meer op dit
  toestel*, en begint pas met lege gegevens als je op *Verder met lege
  gegevens* tikt. Alleen de onboarding en het herstel van een back-up
  maken nog zonder vraag een nieuwe database.
- **De eerste back-up.** De melding *Nog geen back-up* op Start, die er
  vanaf de eerste workout staat, zegt nu waarom: zonder back-up is alles
  weg als je gsm stuk of kwijt raakt. Een aparte melding na de onboarding
  is er niet bij gekomen; voor de eerste workout is er niets te verliezen.

Op de emulator nagespeeld met een echte versleutelde database. Eerst de
opslag van de sleutels weggehaald: het nieuwe scherm verscheen, de twaalf
woorden openden alles, en een koude start daarna ook. Daarna de waarden
in de opslag onleesbaar gemaakt: de opslag bleef staan, *Opnieuw
proberen* bleef op het scherm, en de woorden openden alles weer. Tot slot
de database opzijgezet: het scherm verscheen, en er werd geen lege
database gemaakt.

## 242. Herstellen en migreren zonder halve toestand

Uit het Fable-rapport: D1, D2, D3, D9, D12, S8, en de padcontrole uit D15.

**Herstellen (D1).** `applyRestore` wiste eerst de database en de
fotomap, en schreef pas daarna de back-up. Daarna wiste het herstel de
sleutels en zette het de nieuwe. Of de back-up opende, heel was of uit
een nieuwere versie kwam, werd nergens gecontroleerd. Een volle schijf,
een crash of zo'n back-up liet je zonder database achter, of met een
database zonder sleutel. Nu:

- **Eerst klaarzetten en controleren** (`stageRestore`), vóór de twee
  bevestigingen. De database van de back-up komt naast de app te staan
  (`fitlog.db.restore-tmp`, de foto's in `photos.restore-tmp`). Ze wordt
  alleen-lezen geopend met haar eigen sleutel, `PRAGMA integrity_check`
  moet `ok` zeggen, en haar `user_version` mag niet hoger zijn dan deze
  versie kent. Een fout ruimt op wat er klaargezet was; aan de gegevens
  van de app is dan niets veranderd.
- **De sleutels van de back-up gaan erin vóór de bestanden.** Via
  `restoreKeys` (uit 241): de nieuwe sleutels worden geschreven en
  teruggelezen, zonder eerst alles te wissen.
- **Daarna alleen nog hernoemen** (`RestoreFiles.swap`). De database van
  de app gaat naar `.pre-restore`, die van de back-up op haar plaats, en
  hetzelfde voor de fotomap.
- **Een herstel dat halverwege stopte, rechtzetten bij de start.** Dat
  doet `RestoreFiles.settle`, vóór het openen, met de sleutel die er is.
  Opent die de eigen database, dan gaan de resten weg. Opent hij de oude
  (`.pre-restore`), dan stopte het herstel vóór de sleutels wisselden, en
  wordt alles teruggezet. Opent hij die van de back-up (`.restore-tmp`),
  dan wisselden de sleutels al, en wordt het herstel afgemaakt. Opent hij
  geen van de drie, dan blijft alles staan. Op de emulator nagespeeld met
  achtergebleven resten en met een database die opzij stond.
- **Sluiten moet echt gelukt zijn (D9).** `closeForRestore` geeft terug of
  de verbinding sloot. Zo niet, dan stopt het herstel: een verbinding die
  nog openstaat, kan een journal schrijven naast een bestand dat net
  vervangen is.
- **Het journal reist mee.** Nergens wordt een `journal_mode` gezet, dus
  SQLite gebruikt `fitlog.db-journal`, en de code ruimde alleen `-wal` en
  `-shm` op. Een achtergebleven journal wordt teruggespeeld in de volgende
  database met die naam. Nu verhuist het mee met zijn database, en
  `wipeEverything` wist het, samen met de resten van een herstel.
- **Een mislukt herstel zegt het.** Het scherm is weg zodra de database
  sluit, dus een fout daarna verdween stil, en de app bleef laden. Nu
  zegt `restoreFailed` wat er misging, en *Opnieuw proberen* opent wat de
  sleutels openen.

**Het bestand lezen (S8, padcontrole).** Formaat 2 bewaart de
Argon2-instellingen in de kop: geheugen, rondes en parallelisme. Ze kunnen
ooit omhoog zonder dat oude back-ups onleesbaar worden; formaat 1 wordt
gelezen met de instellingen van altijd. Instellingen die deze app nooit
schrijft, zoals een gigabyte geheugen of honderden rondes, worden
geweigerd voor Argon2 begint. Zout en nonce moeten 16 en 12 bytes zijn, en
een afgekapt bestand geeft een melding in plaats van een crash.
`key.hex` moet 64 hextekens zijn. Een foto heet een kale bestandsnaam;
`photos/../x` of een pad wordt geweigerd. Gevolg: een back-up uit deze
versie opent niet in een oudere versie. Die zegt dat netjes ("nieuwere
versie van FitLog").

**Migreren (D2).** De migratiestappen liepen in één transactie, maar
`PRAGMA foreign_key_check` kwam pas na de commit. Eén kapotte verwijzing
ergens in de database, ook een oude, liet de stappen gedaan maar de
versie niet opgehoogd. De volgende start deed ze opnieuw, liep vast op
de eerste kolom die er al was, en de app opende nooit meer. Nu zit de
controle in de transactie, dus een fout draait elke stap terug. En ze
telt alleen verwijzingen die de migratie zelf brak: per tabel en
doeltabel na meer dan ervoor (`addedBrokenReferences`). Rijen worden niet
vergeleken, want een stap die een tabel herbouwt, kan rowids veranderen.
Oude kapotte verwijzingen blijven onaangeroerd. Herstellen of wissen in
een migratie doen we niet: de controle moet net de fouten van een stap
vangen, niet verbergen.

**Downgrade (D3).** drift roept `onUpgrade` ook aan voor een bestand van
een latere versie, en stempelt het daarna met de huidige. De stappen van
die latere versie liepen bij de volgende update dan nog eens. Nu gooit
`onUpgrade` meteen `NewerDatabaseException`, voor er iets geschreven is,
en het bestand houdt zijn versie. De app zegt dat de gegevens uit een
nieuwere versie komen en dat je die opnieuw installeert.

**Een open die mislukt (D12).** Een verbinding die in `_openWith` gemaakt
werd en de app niet haalde, wordt gesloten. *Opnieuw proberen* opende er
anders een tweede naast.

## 243. De records van de sessie waarin je zit

Uit het Fable-rapport: T1 en D4.

- **Uitvinken of overslaan wiste de records van de sessie (T1).** Die
  drie paden speelden de hele geschiedenis opnieuw af met
  `rebuildAllRecords`, maar alleen de afgeronde workouts, met
  `ended_at IS NOT NULL`. Een record van de lopende sessie, geschreven
  toen je de set afvinkte, was weg zodra je eender welke andere set
  uitvinkte. Het afronden bracht het niet terug. Nu tellen de afgevinkte
  sets van de lopende sessie mee bij elke herbouw. Een weggegooide sessie
  heeft geen sets meer, die telt vanzelf niet. Het afronden werkt de
  records van de oefeningen van de sessie nog eens uit.
- **Wegnemen raakte de records niet (D4).** Een set wegvegen, een
  oefening verwijderen of vervangen, een afgevinkte set lichter zetten of
  er een opwarmset van maken: geen van die paden werkte de records bij.
  1000 kg per ongeluk getikt en weggeveegd bleef het record, en geen
  echte set kon het nog verslaan. Nu werkt elk van die paden de records
  van de betrokken oefening opnieuw uit. Bij vervangen zijn dat de oude en
  de nieuwe oefening. Een oefening verwijderen of vervangen telt ook meteen
  de totalen opnieuw, en niet pas bij het afronden.
- **Per oefening, niet de hele geschiedenis.** Uitvinken en overslaan
  speelden alles opnieuw af. Nu gaat het alleen over de oefening van die
  set (`rebuildRecordsFor`): even exact, en veel minder werk bij elke tik.

## 244. Geen geschatte 1RM uit meer dan 12 herhalingen

Uit het Fable-rapport: F2. `one_rm.dart` zei al dat Epley boven 12
herhalingen te ver van de werkelijkheid zit, maar alleen het scherm hield
er rekening mee. Een beste set van 100 kg x 3 geeft 110 kg; een
uitputtingsset van 60 kg x 30 gaf 120 kg, en werd een nieuw record. Bij
plateaus telde zo'n dag als vooruitgang.

- **`reliableOneRm`** geeft de schatting alleen tot 12 herhalingen. Records,
  plateaus, de grafiek van de beste schatting per sessie en de maandcijfers
  voor de coach vergelijken daarmee. Eén set op zichzelf toont haar
  schatting zoals vroeger, met de kanttekening.
- **De beste set voor een PR-poging** komt uit SQL, die dezelfde grens
  volgt. Ze rangschikt nu ook zoals de Dart-code: een single telt als haar
  eigen gewicht, en niet als 103,3%.
- **De migratie naar v62 vervangt alleen wat nu fout is.** Dat is een
  geschatte 1RM die uit een set van meer dan 12 herhalingen kwam; ze wordt
  vervangen door de beste die de andere sets van die oefening geven. Elk
  ander record en elke set blijft zoals hij was. Alles opnieuw opbouwen
  zou ook records vervangen die niets met deze regel te maken hebben, en
  een migratie mag alleen toevoegen. Een record van 30 herhalingen blijft
  een herhalingsrecord.

## 245. Eén lopende workout, hoe snel je ook tikt

Uit het Fable-rapport: T2, D14 en twee punten uit T10.

- **Twee lopende workouts door dubbel tikken (T2).** "Loopt er al een?"
  werd gevraagd vóór de transactie die er een start, en de startknoppen
  op Start hadden geen blokkade. Twee snelle tikken hoorden allebei
  "nee" en startten er allebei een. Met twee rijen gooide elke opzoeking
  van de lopende workout een fout, en afvinken, totalen en hints werkten
  niet meer. Nu:
  - **De vraag zit in de transactie** die de workout start.
  - **De opzoeking neemt de nieuwste**, mocht een toestel er van vroeger
    twee hebben.
  - **Elke start op Start loopt via `startSession`.** Die neemt geen tweede
    tik aan terwijl hij start, en vraagt eerst als er al een loopt. Dat
    deden de knoppen op Start niet: daar gebeurde dan zichtbaar niets. Of
    er een loopt, vraagt hij nu aan de database, niet aan een provider die
    misschien nog niet antwoordde.
- **De database houdt het zelf vast (D14).** Een gedeeltelijke unieke
  index, `idx_one_running_workout`, laat maar één rij zonder einde toe.
  Hij wordt bij elke opening gemaakt, zolang dat al zo is. Een toestel
  met twee van vroeger houdt ze tot er een afgerond is: een migratie die
  er zelf een afrondt, zou gegevens herschrijven. Daarom is het geen
  migratiestap, en blijft het schema v62.
- **Een tweede tik op een afgevinkte set (T10)** startte de rust opnieuw.
  `completeSet` doet nu niets bij een set die al afgevinkt is, ook niet
  via de melding.
- **Een tweede tik op Afronden (T10)** overschreef het einde. Nu blijft
  een afgeronde workout afgerond met zijn eerste einde, en neemt de knop
  geen tweede tik aan. Een fout bij het afronden laat het scherm niet
  meer hangen: ze wordt gemeld, en de sessie blijft lopen.

Op de emulator: twee tikken op *Start workout* gaven één sessie, en Start
toonde daarna *Je workout loopt*.

## 246. De sessie van buitenaf geopend, met Start eronder

Uit het Fable-rapport: T3. De snelkoppeling op het startscherm, de melding
en het paneel (*Open FitLog*) openden de lopende sessie met `go`. Dat
vervangt de hele stapel, dus er lag geen pagina onder de sessie.
*Verbergen* gooide een fout. *Workout weggooien* stapte eerst terug met
`context.pop()`, liep op dezelfde fout vast, en gooide de sessie niet weg.

- **`openWorkoutFromOutside`** opent Start en zet de sessie erbovenop. Een
  `push` bouwt op wat de router toont, en een `go` landt pas enkele frames
  later; een `push` daarvoor werd erdoor overschreven. Daarom gaat het naar
  Start alleen als Start nog niet in beeld is, en volgt de `push` zodra het
  dat wel is. Is de app vergrendeld, dan komt Start niet, en neemt het
  slotscherm de `push` over zoals elke andere.
- **Het scherm zelf vertrekt veilig.** *Verbergen* stapt terug als dat
  kan, en gaat anders naar Start. *Workout weggooien* vertrekt nog altijd
  eerst, voor een vloeiende overgang (zie de opmerking in de code), maar
  gooit de sessie weg hoe het vertrekken ook afloopt.

## 247. Waar een foto genomen is, verlaat de telefoon niet

Uit het Fable-rapport: S3. In `image` 4.9.2 kopieert `bakeOrientation` alle
EXIF behalve de oriëntatie, en de JPEG-encoder schrijft die terug, gps
inbegrepen. Een voortgangs- of coachfoto bewaarde zo waar ze genomen was,
en de coach stuurde het bewaarde bestand zoals het was naar Google.

- **Bij het bewaren** gaat alle metadata eruit: `processBytes` geeft het
  beeld lege EXIF voor het codeert. Dat geldt voor elke foto die de app
  bewaart: voortgang, oefening en coach.
- **Een foto van vroeger** heeft die metadata nog. Op weg naar de coach
  haalt `stripJpegMetadata` elk APP1-segment (EXIF en XMP) en elk
  commentaar eruit. De beeldgegevens worden byte voor byte overgenomen,
  dus zonder kwaliteitsverlies. Wat geen leesbare JPEG is, gaat zoals het
  was. De bestanden op de telefoon zelf herschrijven we niet: ze gaan
  nergens heen zonder die stap, en het voorstel om ze te versleutelen
  (S2) komt apart.
- **De kopie van de fotokiezer** bleef in de cache van de app staan, met
  alles erin. `forgetPickedCopy` verwijdert ze zodra de foto bewaard is,
  op elke plek waar een foto gekozen wordt, ook bij een keuze die Android
  onderbrak en die de app bij de volgende start alsnog plaatst. Alleen een
  bestand in de eigen cache van de app wordt aangeraakt, nooit een foto
  die de gebruiker ergens anders bewaart.

## 248. De coach na iets onverwachts

Uit het Fable-rapport: C1, en twee punten uit C6.

- **Een onverwachte fout liet de chat hangen (C1).** Alleen de eigen
  `CoachException` werd opgevangen. Een TLS-fout (hotelwifi, een klok die
  niet klopt), een fout halverwege de tekenstroom, of een antwoord in een
  vorm die niemand verwachtte, ontsnapte. `sending` bleef aan, en elke
  volgende vraag werd stil genegeerd tot de app herstartte. Nu:
  - **Aan de rand van de client** (`AiClient.send` en `sendStreaming`)
    wordt elke fout een `CoachException` met een zin in gewoon Nederlands
    (`asCoachException`). Die zegt nooit de ruwe fout, want daar kan een
    stuk van het verzoek in staan. Dat geldt meteen voor elke beller, ook
    de geplande momenten, die de ruwe fout toonden.
  - **`ask`, `askAbout` en `summarize`** vangen daarbovenop alles op en
    zetten de toestand terug, ook bij een fout van de database.
  - **Een opzoeking die faalt** gaat als `{'ok': false}` terug naar het
    model, dat het anders kan proberen. Vroeger beëindigde ze de vraag.
- **Dubbel versturen (C6).** De controle op `sending` stond vóór een
  `await`, maar `sending` ging pas daarna aan. Twee snelle tikken stuurden
  de vraag twee keer. Nu gaat `sending` aan vóór de eerste `await`.
- **Dezelfde woorden opnieuw (C6).** De vraag die net bewaard was, werd uit
  de geschiedenis gehaald op haar tekst. Twee keer "ok" haalde zo elke
  eerdere "ok" uit het gesprek dat meeging. Nu gebeurt dat op het id van
  de zojuist bewaarde rij.

## 249. De daglimiet geldt voor elke vraag

Uit het Fable-rapport: C2. Beslissing van Kobe: de limiet geldt voor alle
vragen.

- **Ook de chat houdt zich eraan.** De instelling heet *Daglimiet* en hield
  elke automatische vraag tegen (de momenten, het ochtendrapport, de
  zondagscheck), maar de chat keek er niet naar. DECISIONS 131 beschreef
  alleen een balk. Nu stuurt de chat niets aan de limiet, en zegt waarom.
  De vraag blijft staan, zoals bij elk antwoord dat niet komt. Eén vraag
  kan een paar opzoekingen doen voor ze klaar is; de limiet wordt
  bekeken voor ze vertrekt, dus de laatste vraag van de dag kan er een
  paar calls over gaan.
- **Een eigen teller.** De telling kwam uit de bewaarde antwoorden. Een
  verzoek dat misliep, telde niet, en *Alle gesprekken wissen* zette de
  balk op nul. Nu krijgt elke call een rij in `coach_requests` (v63) op
  het moment dat ze vertrekt, via `AiClient.onRequest`. Elke client van de
  app komt uit `countedClient`, dus ook die van de alarmen. Alleen de
  laatste drie dagen blijven bewaard.
- **Het verbruik is het hoogste van de twee:** de teller, en wat de
  antwoorden zeggen. Zo telt de dag van de update, van voor er een teller
  was, nog volledig mee. Gesprekken wissen verlaagt de teller niet.

## 250. Gegevens zijn geen opdrachten, en elk moment kent de grenzen

Uit het Fable-rapport: C3, C4 en C5.

- **Tekst uit gegevens (C3).** `remember` en `forget` schrijven meteen.
  Een gedeelde routine met een opdracht in haar naam of notitie kon zo
  notities wissen, of een blijvende instructie in het geheugen zetten.
  Gegevens naar buiten sturen kon niet. Nu:
  - **De systeemtekst** zegt in één zin dat een instructie uit een
    opzoeking nooit gevolgd wordt. Eén zin, want die tekst gaat met elke
    vraag mee en kost geld; een test houdt de lengte in de gaten.
  - **De notities** staan in een afgebakend blok (`<notities>`), met erbij
    dat het gegevens zijn. Dat geldt in de chat en in de momenten.
  - **`forget`** wist hoogstens twee notities per vraag. Meer zegt het
    aan het model terug, dat het dan aan de gebruiker moet vragen.
- **De momenten kenden de grenzen van de chat niet (C5).** De chat zegt
  wat te doen bij pijn, supplementen en tekenen van een eetstoornis. De
  automatische vragen, zoals het duwtje na dagen zonder training en het
  voorbeeld over afvallen, zeiden alleen "geen arts". Nu delen ze dezelfde
  tekst, `kCoachLimits`.
- **De privacypagina over je naam (C4).** De naam gaat altijd mee als je
  er een invulde, ook zonder *Je profiel delen*. De zin las alsof dat
  delen ook voor de naam gold. Het zijn nu twee punten.

## 251. De kleinere punten van de coach

Uit het Fable-rapport: de rest van C6.

- **De alarmen.** Eén moment dat misliep, hield elk moment erna tegen. Nu
  staat elk op zichzelf, en volgt de rest gewoon. Een moment waar alleen
  een fout van bleef (de daglimiet, geen verbinding), bleef staan tot je
  op *Opnieuw* tikte. Nu houdt alleen een antwoord dat kwam een moment
  tegen; het volgende alarm, of het volgende openen van het scherm, vraagt
  het opnieuw. Aan de daglimiet vertrekt er dan niets: die wordt vooraf
  bekeken.
- **Opnieuw.** De knop bij een fout heet *Sluiten* en wiste alleen de
  fout; een echte *Opnieuw* was er niet. Nu stuurt *Opnieuw* de laatste
  vraag zonder antwoord nog eens. Ze stond al in het gesprek en wordt niet
  nog eens bewaard. Bij een geweigerde sleutel staat de knop er niet: daar
  moet eerst een andere sleutel komen.
- **Samenvatten** stuurde het hele gesprek, zonder grens, terwijl net een
  gesprek dat te duur werd om een samenvatting vraagt. Nu gaat hoogstens
  24.000 tekens mee, een paar duizend tokens: het nieuwste deel, met een
  regel over wat weggelaten werd.
- **De tijdslimiet** van 180 seconden gold voor het hele antwoord, twee
  keer genomen; een lang antwoord, zoals een heel schema, kon worden
  afgekapt terwijl het nog binnenkwam. Nu geldt ze per stuk: zolang er
  stukken komen, wacht de app. En er is *Stoppen*: tijdens een antwoord
  wordt de verstuurknop een stopknop. Wat al binnen was, blijft in het
  gesprek staan, met *(gestopt)* erachter.
- **De modellenlijst** laat weg wat volgens zijn naam geen chatmodel is.
  Een chatmodel van morgen met zo'n woord in de naam viel dan weg, en er
  was niets aan te doen. Nu kan je onderaan een naam zelf intikken. Een
  lijst die niet opgehaald kon worden, zegt dat in gewone woorden in
  plaats van met de ruwe fout.
- **Verouderde opmerkingen** in de code zeiden dingen die niet meer
  klopten: dat de coach nergens zelf schrijft, dat er niets persoonlijks
  in de systeemtekst staat, dat een vraag maar één verzoek is, en dat de
  release geen internetrecht heeft. Ze zeggen nu wat er is.

## 252. Een lezing die mislukte, is geen lezing zonder iets

Uit het Fable-rapport: G1 en G2.

- **De cursor schoof toch op (G1).** Een fout per gegevenssoort werd
  overgeslagen, en de import bewaarde daarna gewoon het nieuwe tijdstip;
  de volgende keek maar twee dagen terug. Een nacht of een loop die op dat
  moment niet te lezen was, kwam nooit meer binnen, en het scherm zei
  *Opgehaald*. Nu:
  - **Mislukt of geweigerd.** Een soort die FitLog mag lezen maar niet kon
    lezen, is *niet gelezen* (`HealthSnapshot.unread`, en
    `HealthUnreadable` voor hartslag, zuurstof en stappen). Een soort die
    geweigerd werd, vond gewoon niets; die staat bij de toegang die
    ontbreekt.
  - **Het tijdstip schuift alleen op als alles gelezen is.** De volgende
    import vraagt dan opnieuw vanaf waar het was.
  - **Het scherm zegt welke soorten** niet gelezen werden, en dat FitLog
    het opnieuw vraagt.
- **Gedeeltelijke toestemming telde als geen (G2).** De plugin zegt alleen
  ja als álle gevraagde soorten gegeven zijn. Wie wel slaap maar geen
  gewicht gaf, las *gaf FitLog geen toegang*, en de koppeling kwam er
  niet, tegen de tekst in dat je per gegeven kiest. Nu is toegang tot één
  soort genoeg; wat ontbreekt, staat waar het altijd stond.
- **Slaapfasen.** Een ontbrekend recht op slaapfasen werd nergens gemeld,
  want alleen de slaapsessie had een naam op het scherm. Nu heten ze
  samen *slaapfasen*.

## 253. Het weekoverzicht gaat over de week die voorbij is

Uit het Fable-rapport: G3. Het wekkertje van zondagavond is niet exact, en
wordt na een herstart opnieuw gezet. Ging het pas op maandag af, dan nam
`weekStartOf(now)` de nieuwe, lege week. Dat gold ook in de app, als die
openstond, en voor de melding bij een vergrendelde app.
`reviewedWeekStart` neemt op zondag de week die die dag eindigt, en op elke
andere dag de week die voorbij is. Het inhalen na het ontgrendelen deed dat
al, via `lastSundayEvening`.

## 254. Een sessie die te laat antwoordde, niet nog eens schrijven

Uit het Fable-rapport: G4. Het schrijven naar Health Connect wacht
hoogstens vijf seconden, maar die grens breekt het wachten af, niet het
schrijven. Een sessie die er toch in kwam, bleef ongemarkeerd en werd de
volgende keer nog eens geschreven: twee keer dezelfde training. Nu kijkt
`writeWorkouts` eerst of FitLog die sessie al schreef, met hetzelfde begin
en einde (`findOwnWorkout`). Staat ze er, dan wordt ze alleen gemarkeerd.
Dat kost één opzoeking per sessie die nog geschreven moet worden, en dat
zijn er meestal geen of één.

## 255. Een nacht in stukken, en fasen van één bron

Uit het Fable-rapport: G5.

- **Een nacht in twee stukken.** Een horloge dat je om twee uur even wakker
  zag, schreef twee slaapsessies. Per ochtend bleef alleen de langste, met
  alleen haar eigen fasen. Nu zijn sessies van dezelfde bron die hoogstens
  90 minuten uit elkaar liggen één nacht (`kNightPieceGap`): van het eerste
  inslapen tot het laatste wakker worden. Lang genoeg om even wakker te
  zijn geweest, te kort voor een dutje. Twee verschillende bronnen worden
  niet samengevoegd: daar telt nog altijd de langste.
- **Fasen van een andere bron.** De fasen werden aan een sessie gekoppeld
  op hun tijdstip, niet op hun bron. Een gsm en een horloge die allebei
  fasen schrijven, telden dezelfde slaap twee keer. Nu tellen alleen de
  fasen van de bron die de nacht schreef.

## 256. Na een reis één nacht, en een rapport dat op de nacht wacht

Uit het Fable-rapport: G6.

- **Tijdzones.** Een nacht krijgt als sleutel de dag waarop ze eindigde, in
  de tijdzone van het moment van inlezen. Na een reis is dat voor
  hetzelfde ogenblik een andere dag, en dezelfde nacht stond er twee keer.
  Nu ruimt `importNight` een eerder ingelezen nacht op met precies
  hetzelfde ogenblik van wakker worden, onder een andere sleutel. Wat je
  zelf invulde, raakt het nooit aan.
- **Het ochtendrapport.** Synchroniseerde het horloge pas na het alarm, dan
  bleef het rapport *geen nacht* zeggen tot je op de knop tikte. Nu maakt
  een import in de app die een nacht binnenbrengt het rapport van vandaag
  opnieuw, als dat er een zonder nacht was en de nacht er nu wel is
  (`renewMorningForNight`). Met de coach aan kost dat één vraag, dezelfde
  als de knop. Lukt het niet, dan staat de import er niet minder om, en de
  knop doet het nog altijd.

## 257. Foto's versleuteld, zoals de database

Uit het Fable-rapport: S2. Beslissing van Kobe: versleutelen. Voortgangs-
en coachfoto's stonden als gewone JPEG's in de fotomap. Een pincode hield
alleen de database dicht, en de privacypagina, de onboarding en de
systeemtekst zeiden dat ze versleuteld waren. Lichaamsfoto's zijn het
gevoeligste wat FitLog bewaart.

- **Elk bestand in de fotomap wordt versleuteld** met AES-GCM, onder een
  sleutel die met HKDF van de databasesleutel afgeleid is
  (`PhotoCrypto`). Daardoor verandert een pincode, een nieuwe pincode of
  de herstelzin er niets aan. Een back-up draagt de databasesleutel mee
  en opent zijn foto's dus zoals zijn gegevens; dat geldt ook voor een
  back-up van een ander toestel. Een versleuteld bestand begint met
  `FLPH` en een versienummer; de bestandsnaam blijft dezelfde, dus de
  database verandert niet.
- **De sleutel bestaat zolang de app open is** (`PhotoKey`). Hij wordt
  gezet als de database opent, en gewist bij vergrendelen, wissen en
  terugzetten. Bij vergrendelen gaan ook de geopende beelden uit het
  geheugen. Vergrendeld opent een foto niet; het scherm toont dan wat het
  toont voor een foto die weg is.
- **Tonen en versturen.** `PhotoImage` vervangt `Image.file` op elke plek
  die een foto toont, en de coach leest een foto via `readBytes`. Openen
  kost ongeveer een tiende van een seconde per foto, dus het gebeurt op
  een eigen isolate. Wat getoond is, houdt de gewone beeldcache vast.
- **Foto's van vroeger** zijn nog gewone JPEG's. Ze worden gewoon gelezen,
  en bij elke start op de achtergrond één voor één versleuteld
  (`sealAll`): eerst ernaast geschreven, dan erover, zodat een crash
  halverwege de gewone of de versleutelde laat. Dat geldt ook voor de
  foto's die een oudere back-up terugbrengt. Zonder sleutel, bijvoorbeeld
  in een test, schrijft `PhotoStore` zoals vroeger, en de volgende start
  versleutelt.
- **Een foto als bron**, zoals een coachfoto die op een oefening komt,
  wordt eerst geopend.
- **`core` haalt niets nieuws uit `features`** (B5). De versleuteling staat
  in `core/security`, de `ImageProvider` in `core/widgets`.
- **De teksten.** De privacypagina en de handleiding zeggen nu waar de
  foto's staan: naast de database, met dezelfde sleutel.

## 258. Back-up en opstart zonder vastloper

Uit het Fable-rapport: D5, D6, D7, D8, D10 en D11.

- **De catalogus en zijn vlag (D5).** De ongeveer 800 oefeningen gingen in
  één transactie, de vlag *ingelezen* in een aparte schrijfactie. Viel de
  app daartussen weg, dan liep de volgende start vast op dubbele sleutels,
  en de app opende niet meer. Nu gaan ze in één transactie, en een
  oefening die er al is, blijft zoals ze is (`insertOrIgnore`).
- **Een foto zonder bestand (D6).** Bij de start verdween een rij waarvan
  het bestand weg was. Na een herstel dat niet alle foto's terugbracht,
  verdwenen zo ook houding, datum, notitie en gekoppelde workout. Nu
  blijft de rij staan, en het scherm toont *Bestand weg*. Hetzelfde voor
  de beelden van een oefening. Wegdoen is aan de gebruiker; een bestand
  zonder rij gaat wel nog weg.
- **Het tijdstip van de back-up (D7).** Het werd gezet vóór het schrijven,
  en alleen bij een opgevangen fout teruggezet. Doodde Android de app
  halverwege (het hele archief zat in het geheugen), dan bleef het staan,
  en de herinnering en de wekelijkse back-up zwegen een week zonder dat er
  een back-up was. Nu gaat het tijdstip eerst alleen in de kopie van de
  database in de back-up, zodat een herstel meteen klopt, en pas als het
  bestand geschreven is in de database van de app. Inpakken en versleutelen
  gebeuren op een eigen isolate, zodat het scherm niet bevriest. Het
  archief zit nog altijd in één stuk in het geheugen. Het als stroom
  verwerken vraagt een nieuw formaat in stukken, met een plaats voor de
  sleutel buiten het zip-bestand. Dat is een eigen stap, met eigen tests,
  voor als foto's ooit honderden megabytes beslaan.
- **Twee back-ups tegelijk (D8)** deelden één `snapshot.db`, en de een kon
  die van de ander wissen. Nu heeft elke kopie een eigen naam, en lopen
  back-ups na elkaar.
- **De exportmap (D10).** Een CSV met de hele geschiedenis, of een
  back-up, bleef staan na het delen, ook na *Alles wissen*. Nu verdwijnt
  wat er langer dan een uur ligt, bij elke nieuwe export of back-up.
  Meteen na het delen kan niet: de app waarnaar het ging, leest het
  bestand soms pas later. *Alles wissen* neemt de hele map mee.
- **Twee verbindingen tegelijk (D11).** Een alarm opent de database in
  zijn eigen isolate als de app niet antwoordt. Startte de app op dat
  moment, dan kreeg de tweede meteen *database is locked*. Nu wacht elke
  verbinding tot vijf seconden (`busy_timeout`). En na een update
  migreert een alarm niet meer zelf (`openForAlarm`): staat de database
  nog niet op deze versie, dan slaat het alarm die beurt over, en doet de
  app het werk. Vroeger konden ze dezelfde migratie tegelijk proberen,
  waarna de tweede vastliep op een kolom die er al was.
- **`VACUUM INTO` met SQLCipher** (het nog open punt uit het rapport): een
  test bewijst nu dat de kopie in een back-up versleuteld is, en het
  tijdstip van die back-up draagt.

## 259. Het coachpaneel gelooft een vingerafdruk niet op zijn woord

Uit het Fable-rapport: S7.

Het paneel over een andere app opent de coach met de pincode of met een
vingerafdruk die het zelf al afnam. `unlock(biometric: true)` gaf altijd
*ok*, ook als biometrie in FitLog uit stond. Het paneel is eigen code en
niet van buitenaf bereikbaar, dus er was geen aanvalsweg. Toch zou een
paneel dat het ooit per vergissing meestuurt, de coach openen zonder
slot. Nu telt de vingerafdruk alleen als biometrie aan staat.

## 260. De wachttijd na foute pincodes geldt overal, en vergrendelen is een schermslot

Uit het Fable-rapport: S6.

- **De wachttijd zit nu in de sleutelbeheerder.** Na drie foute pincodes
  wacht je 2, 4, 8, 16 en dan 30 seconden. Alleen het slotscherm hield
  zich daaraan. *Pincode wijzigen* en *Toon herstelzin* in Instellingen
  probeerden zo snel als je kon typen. Nu weigert `unlockWithPin` zelf
  zolang de wachttijd loopt (`PinLockedOutException`), voor elke weg naar
  binnen. Zo'n poging wordt niet gecontroleerd en ook niet geteld.
- **Een klok die terug is gezet,** verlengde de wachttijd met hoe ver ze
  terugging: een dag terug was een dag wachten. Nu is het hoogstens de
  wachttijd zelf. Een klok die vooruit wordt gezet, slaat de wachttijd nog
  altijd over. Daartegen helpt alleen een klok die een herstart overleeft,
  en de pincode zit sowieso achter Argon2id.
- **Vergrendelen is een schermslot.** Met een pincode vergeet de app de
  sleutel als ze vergrendelt, maar de databaseverbinding blijft open. Dat
  moet: de workoutmelding, de alarmen en de wekelijkse back-up schrijven
  er achter het slot in. Staat biometrie aan, dan ligt de sleutel ook
  rechtstreeks in de sleutelopslag. Zo kan de wekelijkse back-up gemaakt
  worden terwijl de app vergrendeld is, zonder vingerafdruk. Dat is
  bedoeld: de back-up gaat versleuteld met de herstelzin naar de eigen
  map van de app. De uitleg bij `KeyManager` zei dat de sleutel alleen
  bestaat terwijl de app ontgrendeld is. Dat klopte niet en is aangepast.

## 261. Een foutmelding draagt de sleutel nooit mee, in welk formaat ook

Uit het Fable-rapport: S9, de afscherming van sleutels.

Een foutmelding van een dienst kan de sleutel herhalen waarmee gevraagd
werd. Die melding komt op het scherm, en een gebruiker deelt ze. De app
haalde er sleutels uit op hun voorvoegsel: `sk-ant-` en `AIza`. De nieuwere
sleutels van Google beginnen met `AQ.` en kwamen er ongeschonden door. Een
token van Cloudflare heeft helemaal geen voorvoegsel. Nu gaat ook `AQ.`
eruit, en daarnaast de sleutel zelf die de client meekreeg, letterlijk,
welk formaat die ook heeft. Een waarde korter dan acht tekens blijft
staan: die zou gewone woorden uit de melding knippen, en zo kort is geen
echte sleutel. Dat een ruwe uitzondering bij de momenten nooit meer op het
scherm komt, was al zo sinds 248.

## 262. Met een pincode zegt een melding alleen dat er iets klaarstaat

Uit het Fable-rapport: S9, de meldingen op het vergrendelscherm.

Het ochtendrapport, het weekoverzicht en de momenten van de coach zetten
de tekst van de coach in hun melding. Die tekst noemt gewichten, nachten
en hoe de week ging. Een melding lees je op het vergrendelscherm van de
telefoon en in het meldingenpaneel, zonder de pincode van FitLog.
`NotificationVisibility.private` verbergt de inhoud alleen als de
gebruiker dat in Android zo heeft ingesteld. Een aparte openbare versie
van de melding kan de plugin niet maken.

Liep de wekker af terwijl de app gesloten was, dan werd met een pincode
al niets gemaakt. De melding zei alleen dat er iets klaarstond. Maar
draaide de app nog, of was ze net ontgrendeld, dan kwam de volle tekst er
toch in. Nu geldt één regel: heb je een pincode op FitLog, dan zegt de
melding alleen dat er iets klaarstaat, en lees je het in de app achter de
pincode. Het rapport wordt wel gemaakt, zodat het er meteen staat. Na het
ontgrendelen blijft de wachtende melding zoals ze is. Zonder pincode
verandert er niets. Kan de sleutelopslag niet gelezen worden, dan telt
dat als een pincode.

## 263. Met een pincode vragen de knoppen van de workoutmelding eerst de telefoon te ontgrendelen

Uit het Fable-rapport: S9, de workoutmelding op het vergrendelscherm.

*Klaar* in de workoutmelding werkt vanaf het vergrendelscherm van de
telefoon. Dat is bedoeld: tussen twee sets vink je af zonder je telefoon
te ontgrendelen. Maar zo kan ook iemand anders een set van je afvinken.
*Wijzig* en *Coach* openen een venster dat niet boven het slot verschijnt,
dus daar vroeg Android al om te ontgrendelen.

Nu geldt: heb je een pincode op FitLog, dan vraagt elke knop eerst de
telefoon te ontgrendelen (`setAuthenticationRequired`, Android 12 en
later). Wie een pincode koos, koos ervoor dat anderen niets in het
logboek doen. Daar hoort ook deze knop bij, ook al kost het een
vingerafdruk per set. Zonder pincode blijft afvinken vanaf het slot zoals
het was. Wat de melding toont, verandert niet: een lopende workout is
geen geheim op de plek waar je traint.

## 264. Biometrie zonder schermcode, geen deep links, en wat niet in git hoort

Uit het Fable-rapport: S9, de kleine punten.

- **Biometrie** liet ook de schermcode van de telefoon toe
  (`biometricOnly: false`). Instellingen zegt *met je vingerafdruk of
  gezicht*, en de schermcode kennen meer mensen. Nu telt alleen een
  vingerafdruk of een gezicht. Wie geen van beide heeft ingesteld, kan de
  schakelaar al niet aanzetten.
- **Deep links.** Recente Flutter-versies volgen links van buitenaf, tenzij
  het manifest dat uitzet. FitLog heeft er geen. De router bewaakt slot en
  onboarding, dus de schade was klein, maar een deur die niemand gebruikt,
  gaat dicht (`flutter_deeplinking_enabled = false`).
- **`released.apk`** (93 MB) stond sinds 13 september per vergissing in
  git, met een commit over documentatie. Het bestand is uit git gehaald,
  niet van de schijf. In de geschiedenis blijft het staan: die herschrijven
  vraagt een force-push, en dat is de keuze van de eigenaar. `.gitignore`
  negeert nu `/*.apk` en `*.hprof`. Een heap-dump van Gradle kan de
  wachtwoorden van de handtekeningsleutel bevatten. `signing_test`
  controleert ook `.hprof`, `.apk` en `.aab`.
- **`Info.plist`** had `CFBundleDisplayName` twee keer, als *Fitlog* en
  als *FitLog*. *FitLog* blijft.

## 265. De pincode en de herstelzin blijven van andermans scherm

Uit het Fable-rapport: S4.

- **Schermbeveiliging.** Zolang een pincodeveld of de twaalf woorden op
  het scherm staan, zet FitLog `FLAG_SECURE` op het venster: geen
  schermafdruk, geen schermopname, en een leeg beeld bij de recente apps.
  Dat geldt voor het slotscherm, de onboarding, de pincode en de
  herstelzin in Instellingen, het herstel met de twaalf woorden, en de
  pincode van de coach in het paneel boven een andere app. Ligt er een
  dialoog over zo'n scherm, dan laat die de beveiliging niet los als hij
  sluit.
- **De recente apps.** Met een pincode toont het overzicht van de recente
  apps geen beeld van FitLog (`setRecentsScreenshotEnabled`, Android 13 en
  later). Wat op het scherm stond toen de app naar de achtergrond ging,
  een workout of een gewicht, bleef daar voor iedereen te zien, ook achter
  het slot.
- **Het klembord.** *Kopieer naar klembord* zette de twaalf woorden er
  gewoon op, en daar bleven ze tot de volgende kopie. Andere apps en
  toetsenborden konden ze lezen. Nu staan ze er als gevoelig gemarkeerd:
  Android 13 en later tonen ze niet in de preview na het kopiëren. Na een
  minuut gaan ze er weer af. In de achtergrond mag FitLog niet zien wat er
  op het klembord staat, dus het wist wat er dan staat, ook als je
  intussen in een andere app iets anders kopieerde. Dat verlies is kleiner
  dan twaalf woorden die blijven liggen. De herstelzin in Instellingen is
  niet meer selecteerbaar, want een selectie ging via het systeemmenu toch
  nog ongemarkeerd naar het klembord. *Kopiëren* blijft bestaan: wie de
  woorden in een wachtwoordbeheerder bewaart, heeft het nodig.

## 266. De QR-scanner stuurt Google niets meer over zijn gebruik

Uit het Fable-rapport: het eerste punt om op de emulator na te gaan.

Onder de QR-scanner zit ML Kit van Google. Die brengt zijn eigen
transportlaag mee, en die stond in het samengevoegde manifest. Op de
emulator bleek wat dat betekent. Bij elke scan sloeg ML Kit gebeurtenissen
op (`FIREBASE_ML_SDK`), en een halve minuut later stuurde hij ze naar
`firebaselogging.googleapis.com`, met antwoord 200. Dat gebeurde zonder
sleutel in de app. De privacypagina en de handleiding zeggen: *zonder
sleutel maakt FitLog geen enkele verbinding*. Dat klopte dus niet.

De transportlaag heeft een achterkant nodig om iets te versturen (`cct`).
Het manifest haalt die eruit (`tools:node="remove"` op
`CctBackendFactory`). Daarna meldt de transportlaag *backend 'cct' is not
registered*, slaat ze niets meer op en verstuurt ze niets. De scanner
werkt zoals voordien: zijn model zit in de app, en de transportlaag
diende alleen voor die metingen. Wat een oudere versie al had opgeslagen,
gaat bij de volgende poging weg zonder dat het vertrekt. Een test bewaakt
de regel in het manifest. De zin op de privacypagina klopt weer.

## 267. Eén lage HRV is één sein

Uit het Fable-rapport: F1.

De check voor een training telt drie soorten seinen, elk één keer: je
spieren, je nacht en je hart. De score van de nacht had een hersteldeel
uit HRV en rusthartslag. Precies die meting is ook het aparte hartsein.
Na een nacht van 6 u 30 met een HRV 15% onder je gewone kwam de score op
55. Dat is onder 60, dus een nachtsein, en het hartsein ging ook af: twee
seinen uit één meting, en het oordeel werd *beter wachten*. Nu beslist
de score zonder het hersteldeel over het nachtsein. Die nacht is 63, dus
één sein. De score die je ziet, blijft de hele score, zoals op het
herstelscherm.

## 268. Dagen op de kalender, ook als de klok verspringt

Uit het Fable-rapport: F3.

Op veel plaatsen telde de app dagen als een verschil in uren, gedeeld
door 24. In de nacht dat de klok vooruitgaat, heeft de zondag maar 23
uur. Een workout op zondag 29 maart 2026 was op maandag dan nog
*vandaag*, en de reeks zei 0 dagen. Half één 's nachts na die zondag viel
voor het schema op zaterdag, omdat 24 uur terug een uur te ver ging.

Nu is er één helper, `calendarDays`, die de dagen op de kalender telt, in
UTC, waar elke dag 24 uur heeft. Elders in de app stond dat patroon al
goed. De helper vervangt de rekensommen in de reeks, *Vandaag* en
*Gisteren*, het schema van de dag, de weken van een plateau, het
moment *een tijd niet getraind*, het herstelscherm, de feiten voor de
coach, de vergelijking van foto's en de leeftijd van de back-up. Die
laatste zei om acht uur 's ochtends *vandaag* voor een back-up van
gisteravond. De maandag van een week wordt nu ook op de kalender
gezocht. In België gaf dat geen fout, want de klok verspringt op
zondag, maar zo hangt het nergens nog van af.

De tests kruisen 29 maart en 25 oktober 2026. Ze vallen alleen om in een
tijdzone met zomertijd, zoals op de machine waarop ze geschreven zijn. In
UTC heeft elke dag 24 uur en slagen ze hoe dan ook. CI moet ze daarom in
`Europe/Brussels` draaien (B2).

## 269. Sets per week rond een deloadweek

Uit het Fable-rapport: F4.

Een deloadweek is bewust lichter. Ze telt niet mee, zodat ze een spier
niet achterop laat lijken en ook je gewone niet verlaagt. Dat ging op
twee punten mis.

- **Een deloadweek die net begonnen was,** ging als hele week van de
  noemer af. Op dinsdag om 10 uur, met de deload op maandag en twaalf
  sets borst in de drie weken ervoor, kwam dat op 5,45 per week in plaats
  van 4. Nu gaat alleen het deel van die week af dat binnen de periode
  valt en al voorbij is.
- **Een gewone sessie in de deloadweek** telde wel in de teller, terwijl
  de week uit de noemer ging. Nu telt niets uit die week, aan geen van
  beide kanten. Eén sessie die je zelf lichter maakte, is geen rust: die
  telt gewoon.

Een bestaande test leunde op die fout. Hij legde een gewone sessie op de
maandag van de deloadweek en verwachtte dat die meetelde. Zijn gewone
weken beginnen nu een week vroeger, zoals hij bedoeld was.

## 270. Een push-up is geen squat met je hele gewicht

Uit het Fable-rapport: F5.

Voor de herstelschatting telde een oefening met je eigen gewicht je hele
lichaamsgewicht per herhaling. Een push-up was zo 75 kg, evenveel als een
squat met 75 kg op de stang. De belasting wordt vergeleken met je eigen
gewone per spier. Een sessie push-ups (3 × 15) las daardoor als meer dan
het dubbele van een sessie bankdrukken (3 × 8 × 60 kg), en de schatting
liep tegen haar plafond.

Nu telt het deel van je gewicht dat de beweging optilt. Dat gaat op de
naam, in het Engels van de catalogus of in je eigen Nederlands:

| Beweging | Deel |
|---|---|
| push-up, opdrukken | 0,65 |
| bench dip | 0,6 |
| squat, lunge, step-up, pistol, hurken, uitval | 0,8 |
| row, roeien (als woord, niet in *narrow*) | 0,6 |
| bridge, hip thrust, hip raise, brug | 0,5 |
| dip | 0,95 |
| pull-up, chin-up, muscle-up, optrekken, calf, kuit | 1,0 |
| een andere oefening voor de buik | 0,35 |
| al de rest | 1,0, zoals voordien |

Dat zijn ruwe waarden, uit wat er onder handen en voeten gemeten wordt.
Een gewichtsgordel komt erbij, en de hulp van een machine gaat eraf, net
als voordien. Het rapport stelde ook voor om de belasting per oefening te
vergelijken in plaats van per spier. Dat zou de hele schatting
veranderen, en met deze delen is het verschil tussen bewegingen al klein
genoeg.

## 271. Een laat *pijnlijk* telt niet voor je eigen tempo

Uit het Fable-rapport: F6.

Een antwoord over een spier hoort bij de laatste sessie ervoor, hoe lang
geleden ook. Zei je twintig dagen na je laatste beendag *pijnlijk*, dan
rekende de app een herstel uit dat zeven keer trager was dan de tabel.
De mediaan en de bovengrens dempten dat, maar elk laat antwoord was een
stem voor *traag herstel*.

Het rapport stelde 96 uur voor als grens, het langste van de tabel. Dat
is te kort: wie na 100 uur nog pijn heeft, herstelt precies traag, en dat
moet de app leren. Bestaande tests gaan daar ook van uit. De grens is nu
een week (`kLatestAnswerFor`). Na een week is de volgende sessie van die
spier meestal al aan de beurt, en dan komt de stijfheid van iets anders.

## 272. Een deload die je meteen stopte, is geen rustweek

Uit het Fable-rapport: F7.

Elke deload maakte van zijn hele week een rustweek, ook als je hem na
enkele minuten stopte. De teller *weken zonder pauze* sprong dan naar nul,
en het voorstel om te deloaden verdween zonder dat je gerust had. Nu is
een week alleen een rustweek als je er een deloadsessie in deed, of als
de deload minstens drie dagen van die week besloeg (`kDeloadRestsAWeek`).
Een lopende deload van een week telt dus meteen, zoals voordien. De
suggesties van de coach en het voorstel op Start lezen het nu op één
plek (`weeksWithoutBreakIn`).

## 273. Een deload maakt altijd iets lichter, korter of minder

Uit het Fable-rapport: F8, de afronding van een deload.

- **Gewicht.** Lichter, op de dichtste stap. Bij een kleine korting viel
  die stap terug op het gewicht zelf: een kettlebell van 16 kg met een
  stap van 4 kg en een tiende eraf bleef 16, en de deload veranderde daar
  niets. Nu gaat het dan één stap lager, zolang er een lagere stap is. Dat
  geldt ook voor 5 kg met een stap van 2,5 kg. Een eerdere test hield die
  op 5, omdat een tiende minder was dan een halve stap. Een deload die
  niets verandert, is geen deload. Op de gewone stangen verandert er
  niets: 80 kg wordt nog altijd 72,5 kg.
- **Herhalingen.** Een tiende van 5 werd weer 5. Nu is het er minstens
  één minder, tot één.
- **Seconden.** Een houding van 3 s werd 5 s, want het minimum was 5. Nu
  wordt een houding nooit langer, en van 5 s of minder blijft ze zoals ze
  is.

## 274. In pond stapt het gewicht in pond, en één uitschieter maakt de stap niet kleiner

Uit het Fable-rapport: F8, de stap van een oefening.

- **De standaardstap** voor halters (2 kg) en machines (2,5 kg) gold ook
  in pond. 50 lb plus 2 kg gaf 54,5 lb. Nu is de stap in pond 5 lb, ook
  voor een stang zonder schijven in de instellingen. De eenheid gaat mee
  waar de schijven al meegingen.
- **De geleerde stap** was het kleinste verschil tussen twee gewichten die
  je ooit gebruikte. 60, 62,5 en 65 kg met één keer 61 gaf een stap van
  1 kg. Nu wint het verschil waarvan de stappen de meeste van je gewichten
  raken, en bij een gelijke stand het grootste. Het rapport stelde *het
  vaakst voorkomende verschil* voor, maar in dat voorbeeld komt elk
  verschil één keer voor. Wie echt per kilo opbouwt (60, 61, 62, 63),
  houdt een stap van 1 kg.

## 275. De schijvencalculator vindt een lading die je schijven precies maken

Uit het Fable-rapport: F8, de schijvencalculator en `PlateStack`.

- De calculator laadt eerst de zwaarste schijf, zoals je aan het rek doet.
  Met de standaardset klopt dat altijd. Met eigen schijven miste hij wat ze
  precies maken: met 25 en 20, en 100 kg als doel (40 per kant), nam hij
  eerst 25 en kwam hij uit op 70 kg. Lukt het zo niet precies, dan zoekt
  hij nu de zwaarste lading tot het doel, met zo weinig mogelijk schijven
  (twee keer 20). De gewone gevallen blijven zoals ze waren.
- `PlateStack` vergeleek binnen een gram, maar zijn hash ging op de hele
  kilo. Twee gelijke schijven aan weerskanten van een halve kilo kregen
  zo een andere hash. Nu gaan vergelijken en hash allebei op de gram. Met
  de huidige waarden kwam dat niet voor.

## 276. De feiten voor de coach tellen een deload niet als stilstand, en een getal is eindig

Uit het Fable-rapport: F8.

- **De context bij een plateau** (sessies, sets per week voor de spier)
  telde deloadsessies mee, terwijl het opsporen van het plateau ze weglaat.
  Zo leek een deload voor de coach één sessie meer zonder vooruitgang. Nu
  laat ook de context ze weg.
- **Getallen.** `decodePlanWeeks` liep vast op een oneindige waarde,
  omdat die afronden een fout gooit. Getallen van de coach als tekst
  aanvaardden *NaN* en *Infinity*. Beide nemen nu alleen eindige getallen
  aan, en anders niets.

## 277. Een RPE onder 6 zegt niets over je herstel

Uit het Fable-rapport: F8.

`rpe.dart` noemt een RPE onder 6 betekenisloos: niemand voelt het
verschil tussen vier en zes herhalingen over. Het herstel gebruikte ze
toch. Eén set op RPE 5 haalde *Alles gegeven* van de hele sessie onderuit,
want de RPE wint van je beoordeling achteraf. Nu telt een RPE onder 6 niet
mee. Zijn er alleen zulke sets, dan beslist je beoordeling. Het
commentaar bij de RPE zei dat twee punten boven normaal *ongeveer drie
uur* scheelt op een beendag. Dat is 7,2 uur, en dat staat er nu.

## 278. De getallen naast een grafiek zijn rond in de eenheid die je ziet

Uit het Fable-rapport: F8.

De lijngrafiek koos ronde stappen in kilo en toonde ze in pond: 209,5 ·
220,5 · 231,5. `TrendLineChart` krijgt nu `displayScale` mee, het aantal
getoonde eenheden per opgeslagen eenheid. De stappen worden rond gekozen
in wat je ziet, dus 210 · 220 · 230 lb. De grafiek van een oefening geeft
dat mee voor gewicht, volume en afstand. De metingen rekenden hun punten
al om voor ze getekend werden, en waren dus al rond.

## 279. Tijdens een workout vergrendelt FitLog niet, en dat is een instelling

Uit het Fable-rapport: T4. Kobe besliste op 10 november: *nooit
vergrendelen zolang er een workout loopt (als dit geen instelling is moet
het eentje worden).*

FitLog wist dat er een workout liep via een vlag die het workoutscherm
zette zolang het open was. De code beloofde: *The app never locks
mid-session.* Verborg je de workout achter een ander tabblad en ging je
langer dan de slottijd naar een andere app, dan vergrendelde FitLog toch.
In de sportschool wissel je de hele tijd naar je muziek. De melding
verdween dan, en de knoppen erin werkten niet meer tot je de pincode
ingaf.

Nu leest FitLog bij het terugkeren in het logboek of er een workout
loopt, welk scherm er ook open stond. De beslissing zit in één pure
functie, `locksOnReturn`. Onder *Beveiliging*, bij Auto-vergrendelen,
staat de nieuwe schakelaar *Ook tijdens een workout*. Standaard staat
die uit, zoals Kobe vroeg. Wie wil dat FitLog ook dan vergrendelt, zet
hem aan. Daarvoor kwam er een kolom bij in de instellingen
(`lock_during_workout`, schema 64). Die stap telt alleen op.

## 280. Een weggeveegde set komt terug met *Ongedaan maken*

Uit het Fable-rapport: T5.

Een set verdween meteen als je hem naar links veegde, zonder vraag en
zonder weg terug. De rij ligt naast de cellen waar je de hele tijd in
tikt en scrolt. De geschiedenis vroeg bij dezelfde actie wel eerst.

Nu verschijnt na het vegen *Set verwijderd* met *Ongedaan maken*, zoals
bij het verwijderen van een workout. Ongedaan maken zet de set terug op
zijn eigen plek, met alles wat hij telde (`restoreSet`). Ook zijn record
telt dan weer mee. Wie liever niet veegt: het venster van het settype
(tik op het nummer van de set) heeft nu onderaan *Set verwijderen*. Het
vegen zelf blijft zonder vraag. Een vraag bij elke set zou het afvinken
trager maken dan het verlies dat ze voorkomt, en *Ongedaan maken* dekt
dat al.

## 281. Een PR-poging vraagt eerst, als er al sets afgevinkt zijn

Uit het Fable-rapport: T6.

*Omzetten naar PR-poging* vervangt alle sets van de oefening door de
opwarmladder, ook de sets die je al afvinkte, en dat gebeurde zonder een
woord. Het rapport gaf twee wegen: de afgevinkte sets houden en de ladder
erachter zetten, of eerst waarschuwen. Houden maakt de poging dubbelzinnig.
Een gewone set in een oefening die een PR-poging is, telt dan als poging
zodra je hem opnieuw afvinkt, en de melding toont hem zo. Daarom de tweede
weg: zijn er al sets afgevinkt, dan vraagt FitLog eerst *Afgevinkte sets
vervangen?*, met het aantal. Kies je *Toch omzetten*, dan gaat het zoals
voordien.

*Vervangen door 365: de afgevinkte sets blijven nu staan.*

## 282. *Vandaag* en *deze week* slaan om 04:00 om

Uit het Fable-rapport: T7.

Wat *vandaag* of *deze week* toont, las het moment één keer, toen het werd
opgebouwd. Liet je de app op zondagavond open, dan toonde de kaart op
maandagochtend nog *week klaar* en de cijfers van vorige week. Nu kijken
die providers naar `currentDayProvider`, de trainingsdag van 04:00 tot
04:00, zoals het schema al rekent. Die dag wordt opnieuw bekeken als je
naar de app terugkeert, en om vier uur 's nachts als de app openstaat. Een
nieuwe dag bouwt ze opnieuw op. Dezelfde dag doet niets. Dat geldt voor de
kaart van vandaag, de week van een schema, de cijfers van deze week, de
reeks, de balken en lijnen op Voortgang, de sets per spier en de plateaus.

## 283. Een eigen oefening in een routine gaat naar het archief

Uit het Fable-rapport: T8.

Een eigen oefening die nooit gelogd was, werd bij *Verwijderen* echt
verwijderd. Zat ze in een routine, dan verwees die routine naar niets, en
de database weigerde dat: de app crashte. Nu telt ook een routine als
gebruik (`inAnyRoutine`). Zo'n oefening gaat naar het archief, net als een
gelogde. Ze verdwijnt uit de bibliotheek, en de routine werkt verder.

## 284. Het aantal sets van een workout telt de opwarmsets niet

Uit het Fable-rapport: T9.

Het volume van een workout liet de opwarmsets weg, het aantal sets niet.
`countedSets()`, dat het goed deed, bestond maar werd nergens gebruikt. De
coach kreeg het getal onder de naam `working_sets`, dus een vergissing en
geen keuze. Nu telt `recalculateTotals` met `countedSets()`. De migratie
naar schema 65 telt de opgeslagen aantallen opnieuw, uit de sets zelf.
Dat herschrijft een kolom, maar geen gebruikersdata: `total_sets` is de
som die de app zelf van je sets maakt, niets wat je invulde. De sets, het
volume en al de rest van een workout blijven zoals ze waren. Het is
dezelfde soort gerichte correctie als die van de geschatte maxima in 62.

## 285. Het einde van een rust klinkt één keer, waar je ook bent

Uit het Fable-rapport: T10 (het rustsignaal) en het derde punt om op de
emulator na te gaan.

- **Met het toetsenblok open hoorde je niets.** Het geluid en de trilling
  zaten in de rustbalk, en die maakt plaats voor het toetsenblok. Ook op
  het volledige aftelscherm, of op een ander tabblad terwijl de workout
  liep, klonk er niets. Nu zegt `RestSignal`, rond de hele app, wanneer de
  rust voorbij is, welk scherm er ook open staat. De rustbalk toont het
  alleen nog.
- **Twee keer tegelijk.** De melding *Rust voorbij* werd altijd gepland,
  ook als de app in beeld was en zelf al geluid maakte. Nu wordt ze alleen
  gepland als FitLog uit beeld gaat, en weer weggehaald als het terugkomt.
  In beeld zegt de app het, uit beeld de melding. Een set die je afvinkt
  vanuit de melding terwijl de app uit beeld is, plant ze ook. De melding
  loopt via `RestNotices`, zodat een test kan zien wat er gepland wordt.

## 286. Kleine punten bij het trainen

Uit het Fable-rapport: de rest van T10.

- **Een plank kreeg een gewichtskolom.** Bij het afvinken vulde de app
  lege cellen met de set van de vorige keer, ook kolommen die de rij niet
  heeft. Een gewicht op een plank van lang geleden gaf zo deze plank ook
  een gewichtskolom. Nu neemt de app alleen over wat de rij toont.
- **Blijvend bezig.** Lukte het bewaren van een routine niet, dan bleef de
  knop voor altijd uitgeschakeld. Nu zegt de app wat er misging, en kun je
  het opnieuw proberen. Lukte het verwijderen van een workout in de
  geschiedenis niet, dan bleef die voor altijd verborgen. Nu komt ze terug.
- **Een superset van één.** Haalde je een oefening uit een superset van
  twee, of zette je in de routine-editor de superset bij één van de twee
  af, dan bleef de andere als superset gemarkeerd, zonder partner. Nu
  verdwijnt de markering mee, in de workout en in de editor.
- **Twee keer dezelfde oefening.** Bij *Oefening vervangen* kon je een
  oefening kiezen die al in de workout of de routine zat. Nu staat ze niet
  meer in de lijst, zoals bij het toevoegen al zo was.
- **De geschiedenis** las elke workout ooit, en opnieuw bij elke set die
  je afvinkte, want dat raakt dezelfde tabellen. Nu leest ze er vijftig
  tegelijk, met *Oudere sessies tonen* eronder. Een dag kiezen in de
  kalender leest wel alles, anders zou een oude dag leeg lijken. Een
  lijst die gelijk bleef, bouwt het scherm niet opnieuw op.
- **Een sessie van het lopende schema** kon je op het routinescherm
  verwijderen, met de algemene tekst over routines. Dan miste het schema
  die sessie in de weken die nog komen. De bescherming uit `b7ded71` zat
  alleen in de coach. Nu zegt het routinescherm dat zo'n sessie via het
  schema of de coach gaat, en verwijdert het niets.
- **Slepen.** De workout schreef een sleepbeweging weg als *van, naar* op
  de lijst die ze toen had. Twee sleepbewegingen vlak na elkaar konden zo
  op een verouderde lijst landen. In de praktijk duurt slepen langer dan
  het wegschrijven. Toch geeft `ReorderableCards` nu ook de volledige
  volgorde door (`onOrder`), en die schrijft de workout weg.

De dubbele tik op Afronden en op een afgevinkte set stonden al in 245.

## 287. Wat in stappen schrijft, schrijft alles of niets

Uit het Fable-rapport: D13.

Een paar schrijfacties bestonden uit meerdere stappen zonder transactie.
Ging er halverwege iets mis (een volle schijf, een fout, Android dat de
app stopt), dan bleef een half resultaat achter:

- **Een sessie opnieuw doen** (`startFromWorkout`) en **een routine
  starten** (met de week van het schema, een deload of *lichter*) lieten
  dan een lege of half aangepaste workout lopen. Nu is het starten één
  transactie. De vraag om meldingen toe te staan staat erbuiten.
- **De week van een schema** (`makePlanWeek`) en **een deload**
  (`makeDeload`) konden een sessie half aanpassen.
- **Een routine van een vriend** (`applyRoutineImport`) liet de nieuwe
  oefeningen los in de bibliotheek achter als de routine zelf niet
  bewaard raakte.
- **Alle gesprekken wissen** kon gesprekken achterlaten zonder één woord
  erin.
- **De cijfers van volgende week van de coach** (`_setWeekNumbers`)
  pasten de eerste sessie aan en weigerden dan bij de tweede. Nu gaat een
  weigering terug met alles wat ervoor geschreven was (`_Refused`).
- **Een routine van de coach bewaren of aanpassen**: de versie en de
  wijziging gaan nu samen.

De tests dwingen een fout halverwege af met een trigger in SQLite. De
database weigert dan zelf de tweede stap, zoals een volle schijf zou
doen.

## 288. De tabs van een oefening passen op een smalle telefoon

Uit het Fable-rapport: U1.

Vier tabs op 360 dp laten ongeveer 58 dp per naam. *Geschiedenis* heeft
bij tekstschaal 1,4 ongeveer 125 dp nodig, en vervaagde aan de rand. Nu
wordt een naam kleiner in plaats van af te lopen, zoals het paneel van
een schema al deed (`FittedBox`). Een test kijkt op 360 dp bij 1,4 dat
geen naam vervaagt.

## 289. Een cel van een set blijft op één regel

Uit het Fable-rapport: U2.

Met RPE aan blijft er na de vaste breedtes ongeveer 43 dp per cel over.
*102,5* is bij schaal 1,4 ongeveer 58 dp breed, brak in twee regels, en
de onderste helft viel weg onder de hoogte van 48. Nu wordt het getal in
de cel kleiner, zoals in een tegel (`FittedBox`), en blijft het heel.

## 290. Een blok op Start dat niet alles toont, vervaagt onderaan

Uit het Fable-rapport: U8.

Een blok op Start legt zijn inhoud op haar eigen hoogte en snijdt af waar
het blok eindigt. Bij grote tekst vielen zo de laatste regels weg, zonder
zelfs een beletselteken. Een half afgesneden getal leek op ontbrekende
gegevens. Nu vervaagt de onderkant als er iets wordt afgesneden
(`ClipFade`), en alleen dan. Zo zie je dat er meer is. Het blok tikken
opent het scherm met alles, zoals voordien.

## 291. Wat niet laadt, zegt dat in een zin, met *Opnieuw proberen*

Uit het Fable-rapport: U7.

Op veertien schermen stond bij een fout alleen de ruwe fouttekst in het
midden, en kon je niets doen, onder meer bij de geschiedenis, de records,
de routines, de foto's, de schema's en het workoutscherm. Nu tonen ze
allemaal `ErrorState`: *Dit lukte niet*, een zin in het Nederlands, de
fout zelf klein eronder voor wie een probleem meldt, en *Opnieuw
proberen*. Die laadt de gegevens van dat scherm opnieuw. Een test kijkt
dat geen scherm nog alleen de ruwe fout toont.

## 292. Wat TalkBack hoort, en wat een vinger raakt

Uit het Fable-rapport: U9.

- **Grafieken** waren voor TalkBack een prent zonder woorden. Elke grafiek
  zegt nu in één zin wat ze toont. Een lijn zegt van wanneer tot wanneer,
  van hoeveel naar hoeveel en het hoogste punt. Een staafdiagram noemt
  elke staaf met haar waarde. Het verloop zegt van waar naar waar, de
  spierkaart welke spieren en de balken per spier hun getal.
- **Knoppen zonder naam** hebben er een: vorige en volgende maand, terug,
  sluiten, de zoekterm wissen, en meer of minder bij een PR-poging.
- **Te kleine raakvlakken:** de dagen in de kalender zijn 48 hoog (ze waren
  41), de ster en de ⓘ in de bibliotheek hebben hun volle 48 terug, en een
  weekdag is 48 hoog om te raken, met de cirkel zoals hij was. Een foto
  bij een vraag aan de coach heeft haar knop om haar weg te halen nu
  binnen haar kader. Hij stak erbuiten, en maar ongeveer 30 op 30 dp ervan
  was raakbaar.
- **De greep van het toetsenblok** zei *Toetsenblok sluiten* en dat hij een
  knop was, maar deed niets. Nu sluit een tik het blok, ook met TalkBack.
- **Foto's en kalenderdagen** zeggen wat ze zijn: de houding en de datum,
  de dag en of je toen trainde.

## 293. Kleine punten bij het uitzicht

Uit het Fable-rapport: U10.

- **Taal:** *kan niet ongedaan gemaakt* wordt *kan niet ongedaan gemaakt
  worden*. *Geskipt* wordt *overgeslagen*, zoals elders. De kolom in de
  CSV-export heet nog *geskipt*: die naam lezen spreadsheets van
  gebruikers. *Reps* blijft in de korte kolomkoppen, *herhalingen* in
  zinnen. Dat is een keuze, geen slordigheid.
- **De as van een grafiek** is zo breed als de getallen bij deze
  tekstgrootte. *12.500* paste bij 1,4 niet in 44 dp.
- **Het startscherm** flitste wit op een telefoon in lichte modus, voor een
  app die donker opent. Nu is het venster bij het opstarten in de kleur
  van FitLog zelf. Wie in de app voor licht koos, ziet heel kort donker.
  Dat is rustiger dan een witte flits voor de meesten.
- **De onderrand:** de lijsten van de geschiedenis en van Voortgang hielden
  geen rekening met de systeembalk onderaan. Nu wel, zoals *Nieuw schema*
  al deed.
- **Minder beweging:** wie dat in Android vraagt, ziet een nieuwe pagina nu
  meteen verschijnen in plaats van inschuiven. Dat werd maar op twee
  plaatsen gerespecteerd.
- **De klok in de workoutbalk** van de schil tikte elke seconde, ook zonder
  workout. Nu tikt ze alleen terwijl er een workout in de balk staat.
- **De handleiding:** de indeelstand op Start staat nu twee keer hetzelfde
  beschreven, met de bolletjes. Bij het wegvegen van een sessie staat dat
  er eerst een vraag komt.
- **Dubbele widgets** (vier eigen kopjes naast `SectionHeader`, twee
  steppers, twee gewichtstegels, twee tekstballonnen) horen bij de
  architectuur (B5) en worden daar samengevoegd.

## 294. Chips op hun eigen hoogte, en vegen op een onderpagina

Uit het Fable-rapport: punten 4 en 5 om op de emulator na te gaan.

- **De filterrijen in de bibliotheek** en bij een oefening waren 40 dp
  hoog. Een chip wordt bij grote tekst hoger en werd dan afgesneden. Nu
  groeien de rijen mee met de tekstgrootte.
- **Zijwaarts vegen op een onderpagina**, zoals een workout uit de
  geschiedenis of een oefening uit de bibliotheek, schoof naar het
  volgende tabblad. De onderpagina bleef daar open staan, en het vegen
  vocht met een rij die je wegveegt. Nu veeg je alleen tussen tabbladen
  op hun eigen eerste pagina. Een test opent een onderpagina en veegt.

## 295. De documentatie loopt weer gelijk met de code

Uit het Fable-rapport: B4, en de APK-groottes uit B7.

- **`docs/DATA_MODEL.md`** stond op schema 53. Nu op 65, met wat elke
  versie van 57 tot 65 toevoegde. De tabellen die ontbraken staan erin:
  `coach_prompts`, `workout_answers`, `moment_answers`, `quick_questions`,
  `chat_folders` en `coach_requests`. De nieuwe kolommen ook:
  `lock_during_workout`, `plan_session_id`, `folder_id` en `pinned`.
- **De README** zei Android 6.0 (API 23). Het minimum is 8.0 (API 26),
  voor Health Connect. iOS telt niet mee. De APK-groottes zijn die van nu:
  63 en 59 MB.
- **`NOT_VERIFIED.md`** beschrijft de eerste oplevering. Bovenaan staat nu
  dat dat zo is. Het aantal tests en de naam van de activity
  (`FitLogActivity`) zijn bijgewerkt.
- **`docs/AI-COACH-PLAN.md`** beschreef een betaalde coach via een eigen
  server die er niet is. Bovenaan staat nu dat het plan vervangen is.
- **`docs/COACH-VENSTER-PLAN.md`** noemt nog schema 58 en versie 1.69.1.
  Bovenaan staat nu dat het venster af is en dat die nummers van toen
  zijn.
- **DECISIONS 132** (*alles wat het logboek in gaat, is een handeling van
  jou*) verwijst nu naar 176 en 218, die dat bijstelden.

## 296. iOS telt niet mee, en bouwt niet meer bij elke push

Uit het Fable-rapport: B6. Kobe besliste op 10 november: *iOS mag
uitgezet worden.*

In `lib/features/health` staat geen enkele platformcontrole, `Info.plist`
mist de sleutels voor HealthKit, en de app heeft nooit op een iPhone
gedraaid. Toch bouwde GitHub haar bij elke push op een Mac, en dat
suggereerde een iOS-versie die er niet is. De workflow draait nu alleen
nog met de hand. Hij blijft staan voor wie het wil proberen. De
iOS-handleiding zegt bovenaan hoe het zit.

## 297. Elke push wordt nagekeken en getest

Uit het Fable-rapport: B2.

Er was geen CI voor `flutter analyze` en `flutter test`. Alleen de
iOS-build, en die draaide geen tests. Nu draait `.github/workflows/ci.yml`
beide bij elke push naar `main`, bij elke pull request en met de hand.
De tests draaien in de tijdzone `Europe/Brussels`. Sommige vallen alleen
om in een zone met zomertijd (268), en daar draait de app ook.

## 298. Zonder de releasesleutel stopt een releasebuild

Uit het Fable-rapport: B3.

Zonder `android/key.properties` viel een releasebuild terug op de
debugsleutel. Het enige teken was een regel in het log, en dat is precies
wat een build in een worktree overkwam. Een APK die zo getekend is, mag
nooit iemand bereiken: die sleutel is openbaar, en Android laat alles wat
ermee getekend is de app vervangen, met de versleutelde database erbij.

Nu stopt de build met een duidelijke melding (`requireReleaseKey`, vóór
`preReleaseBuild`). Wie er voor zichzelf toch een wil, geeft
`-Pallow-debug-signing=true` mee, en krijgt dan de waarschuwing zoals
vroeger. In een worktree zonder sleutel stopte een releasebuild zo, met de
melding. In de gewone map, met de sleutel, gaat ze door zoals altijd.

## 299. Twee pakketten die niets deden, zijn weg

Uit het Fable-rapport: B7.

`cupertino_icons` en `drift_flutter` stonden in `pubspec.yaml`, maar geen
enkel bestand gebruikte ze. Ze zijn weg. De verouderde pakketten (`sqlite3`
3.5.2 tegenover 3.9.1, dat de SQLCipher-build meebrengt, en
`flutter_secure_storage` 11.0.0 tegenover 11.2.0) worden elk apart
bijgewerkt, met de tests en de emulator ertussen.

## 300. De foto-opslag hoort bij de basis

Uit het Fable-rapport: B5, eerste deel.

`app_controller.dart` in `lib/core` haalde de foto-opslag uit
`features/photos`. De basis van de app hing zo af van een van de delen die
erop gebouwd zijn. De opslag wordt ook door de coach, de oefeningen en de
back-up gebruikt, niet alleen door het fotoscherm.

`photo_store`, `photo_library`, `pick_recovery` en `picked_copy` staan nu
in `lib/core/photos/`. Er veranderde alleen hun plaats, niet wat ze doen.
`test/architecture_test.dart` controleert dat geen bestand in `lib/core`
nog iets uit `lib/features` importeert.

## 301. De schema's bouwen op de coach, niet omgekeerd

Uit het Fable-rapport: B5, tweede deel.

`plans` en `chat` importeerden elkaar. Een schema wordt in een gesprek met
de coach gemaakt, dus `plans` gebruikt de coach: zijn voorstellen, zijn
verbinding en zijn gesprekken. Maar de coach haalde op zijn beurt de
schemakaarten, de schemastrook en de schemalijst van de lade uit `plans`,
en twee stukjes data.

Nu gaat het één kant op: `plans` mag `chat` gebruiken, `chat` niets uit
`plans`.

- De deload van een schema (`plan_deload.dart`) staat bij `deload`. Het is
  een deload zoals een andere, alleen gestart door een schema.
- Wat de coach over een schema te horen krijgt (`plan_prompt.dart`) staat
  bij `chat`. Het is een stuk van de prompt van de coach.
- Het coachscherm krijgt de schemadelen aangereikt via `CoachPlanParts`:
  de kaarten bij een voorstel, de strook en het paneel van een
  schemagesprek, en de lijst Schema's in de lade. `plans` vult dat in met
  `PlanCoachParts`, en de router geeft het mee aan het scherm.

Wat je ziet en doet, blijft hetzelfde.

`test/architecture_test.dart` bewaakt twee dingen. `chat` importeert niets
uit `plans`. En er komt geen nieuw paar features bij dat elkaar
importeert. Er waren er 23, nu nog 22. Die staan in de test. Volgens het
rapport zijn ze gegroeid en niet stuk. We halen ze pas uit elkaar als we
toch in die bestanden werken. Een paar dat verdwijnt, gaat van de lijst af.

## 302. sqlite3 3.9.1, met SQLCipher 4.20

Uit het Fable-rapport: B7.

`sqlite3` ging van 3.5.2 naar 3.9.1. Dat pakket brengt de SQLCipher-build
mee waarmee de database versleuteld is: nu SQLCipher 4.20.0 met SQLite
3.54.1, in plaats van 4.18.0. Het blijft het bestandsformaat van SQLCipher
4, dus een bestaande database opent zonder omzetting. Het changelog noemt
geen brekende wijzigingen. Mee bijgewerkt: `hooks`, `meta` en `record_use`,
die sqlite3 nodig heeft.

Gecontroleerd: alle tests, en op de emulator een nieuwe build over de oude
heen geïnstalleerd. De database van de vorige build opende, met wat erin
stond.

## 303. flutter_secure_storage 11.2.0

Uit het Fable-rapport: B7.

`flutter_secure_storage` ging van 11.0.0 naar 11.2.0. Daarin zit de
sleutel van de database, dus is eerst de Android-code van beide versies
naast elkaar gelegd.

- `deleteAll` wist nu alleen de waarden met het voorvoegsel van de
  plugin, niet meer het hele bestand. Elke waarde van FitLog heeft dat
  voorvoegsel, dus het herstel met de twaalf woorden (241) ruimt nog
  hetzelfde op. De algoritmemarkeringen van de plugin blijven nu staan.
  Dat is veiliger.
- Nieuw is een herstel dat een sleutel verplaatst als een app van
  `sharedPreferencesName` naar `storageNamespace` overstapt. FitLog
  bewaart zijn sleutel al sinds oktober onder zijn eigen naamruimte. Dan
  doet die code niets. Ze laat de bron ook staan.
- De fix in 11.1.1 gaat over opslag die de plugin zelf met biometrie
  beschermt. FitLog gebruikt die niet: de biometrie zit in de app.

Gecontroleerd: alle tests. En op de emulator: met de oude versie een
pincode gezet, de nieuwe versie erover geïnstalleerd, en ontgrendeld met
die pincode, met alle gegevens erbij. Daarna met de nieuwe versie de
pincode uitgezet, wat de sleutel opnieuw wegschrijft, en koud gestart.
De app opende meteen, met dezelfde gegevens.

## 304. De back-up in stukken

Uit het Fable-rapport: D7, het deel dat in 258 nog openstond.

Formaat 1 en 2 waren één zip, in één keer versleuteld. Het hele archief,
de database en elke foto, zat dus tegelijk in het geheugen, en tijdens
het versleutelen of openen zelfs twee keer. Met veel foto's is dat meer
dan Android een app gunt. Dan stopte de back-up of het herstel zonder
uitleg.

Formaat 3 (`backup_stream.dart`) wordt stuk voor stuk geschreven en
gelezen.

- Na de kop komen stukken van 1 MB. Elk stuk is apart versleuteld met
  AES-GCM, onder de sleutel uit de herstelzin. De nonce van een stuk is
  een willekeurig begin, het nummer van het stuk en of het het laatste
  is. De kop gaat bij elk stuk mee als extra gegeven. Een stuk dat
  veranderd, verplaatst, weggelaten of afgeknipt is, gaat niet open. Een
  veranderde kop ook niet.
- Binnen de versleuteling staan records: de sleutel, het manifest, de
  database, de foto's en een eindteken. Er is geen zip meer, en niets
  komt onversleuteld op schijf, behalve de bestanden die een herstel
  klaarzet.
- Bij het maken leest de app elk bestand in stukken, op een eigen
  isolate. Het bestand krijgt pas zijn naam als het helemaal geschreven
  is; tot dan heet het `.part`.
- Bij het terugzetten schrijft de app rechtstreeks in de klaargezette
  bestanden, op een eigen isolate. Daarna wordt alles gecontroleerd zoals
  in 242. Wat geweigerd wordt, laat niets achter. Openen en controleren
  is één stap op het scherm.
- Formaat 1 en 2 blijven leesbaar, langs de oude weg. Een oudere versie
  van FitLog zegt bij formaat 3 dat de back-up van een nieuwere versie
  komt, zoals bij elk nieuwer formaat.

De tests maken stukken van 64 bytes, zodat de database en de foto's over
veel stukken lopen. Ze knippen een bestand af, veranderen een byte,
verwisselen en schrappen stukken, en veranderen de kop. Een tweede
sealer, los van de app geschreven in de test, maakt bestanden met een
foute inhoud: een foto met een pad, geen database, geen eindteken, iets
na het eindteken.

## 305. Kleuren die je kunt lezen, ook in de lichte modus

Uit het Fable-rapport: U3, U4 en U5. De kleuren zijn die van de mockup
die de eigenaar op 11 november goedkeurde.

- **Gevulde knoppen** zijn `#2F6BEB`, rode knoppen `#D93036`. Wit erop
  haalt 4,8:1 en 4,7:1. Op het oude accent en rood was dat 3,8:1 en
  3,9:1. Hetzelfde geldt voor de andere vlakken met witte tekst: de balk
  van een lopende workout, de toetsen van het numpad, de foutmelding
  onderaan (die nu zelf witte tekst heeft) en een paar cirkels.
- **In de lichte modus** zijn accent, groen, amber en rood donkerder als
  ze tekst, een icoon of een lijn zijn: `#2563EB`, `#1B7F49`, `#9A5B00`
  en `#CF2C32`. De heldere kolommen haalden op wit 3,8, 2,4, 2,0 en 3,9.
  Rood als tekst is een tint donkerder dan de rode knop: `#D93036` gaf
  als tekst op de grijze achtergrond 4,4:1. Dat rood stond niet als
  tekst in de mockup. `AppColors.accentOf(context)` en de drie andere
  kiezen per thema. Een lichte tint (met doorzichtigheid) houdt de
  heldere kleur. Het thema zelf (`primary`, `tertiary`, `error`) volgt
  dezelfde keuze.
- **De donkere modus** houdt zijn kleuren voor tekst, zoals in de
  mockup.
- **Randen van velden en schakelaars** zijn `#6B7280` (donker) en
  `#7D838E` (licht). Ze haalden 1,2:1 tegen de vulling, en een
  uitgeschakelde schakelaar 1,1:1. Kaarten en scheidingslijnen houden
  hun zachte rand: die zijn versiering, geen bediening.
- **Ook in U3, buiten de mockup:** de dagcijfers in de kalender zijn in
  de lichte modus donker in plaats van wit (wit was 1,3:1 tot 3,2:1). En
  de letters van een spieravatar worden in de lichte modus donkerder tot
  ze 4,5:1 halen (`AppColors.readableOn`). Ze behouden hun eigen kleur.
- Grafieken en het logo houden het heldere accent. Een lijn heeft 3:1
  nodig, en die haalt ze.

`test/widget/contrast_test.dart` rekent de verhoudingen na met de
formule van WCAG, in beide modi. De kalender heeft er een eigen test bij.

## 306. Gradle schrijft geen geheugendump meer

Uit het Fable-rapport: S5, het deel dat geen keuze van de eigenaar vraagt.

`android/gradle.properties` liet Gradle een geheugendump (`.hprof`)
schrijven als het geheugen opraakte. Zo'n dump kan de wachtwoorden van de
releasesleutel bevatten, die Gradle uit `key.properties` las. Git negeert
`*.hprof` sinds 264, maar het bestand kwam dan nog altijd in de
projectmap terecht. De vlag is weg; `signing_test` let erop.

Nog open uit S5: de sleutel en `key.properties` buiten de projectmap
zetten, met twee kopieën elders. Waar die komen, beslist de eigenaar.

## 307. Grotere tekst, als je erom vraagt

Uit het Fable-rapport: U6, als laatste gedaan, zoals de eigenaar vroeg.
De instelling is die van de mockup die hij op 11 november goedkeurde.

De app volgde de tekstgrootte van Android tot 1,4 en niet verder. Wie
Android groter zette, kreeg een kleinere app dan gevraagd. De grens
beschermde wel de layouts.

Nu staat bij *Weergave en eenheden* een schakelaar *Grotere tekst
toestaan*, standaard uit. Uit blijft alles zoals het was. Aan volgt de
tekst Android tot 2,0 (`kLargeTextScaleLimit`). Het lockscherm houdt de
keuze, zoals het thema. Schema 66 voegt `app_settings.large_text` toe.

De grens ging in stappen omhoog, met tests per stap:
- De hoofdschermen (Start, Trainen, Voortgang, Profiel, Geschiedenis,
  Records, Oefeningen, een oefening, de workout, het overzicht na een
  workout, Instellingen) worden op 360 dp breed gebouwd bij tekst 1,7 en
  2,0. Niets mag overlopen (`large_text_layout_test.dart`).
- Elk instellingenscherm bij 2,0. Elk blok van het startscherm in elke
  toegelaten maat bij 2,0. De namen onder de tabs en de titel van het
  numpad bij 2,0.

Twee plekken liepen over bij 2,0, en die zijn aangepast:
- In het herstelblok duwde de resttijd de naam van de spier weg, tot
  0 dp. De tijd mag nu op een tweede regel.
- Op het workoutscherm laten de knoppen in de titelbalk 68 dp over. De
  regel met de verstreken tijd, en het deload-label, wordt daar nu
  kleiner geschaald als het niet past.

Op de emulator, bij 2,0, brak de kolomkop "SET" boven de sets in "SE" en
"T". Dat is geen overloop, dus de test zag het niet. `ColumnLabel` zet
een kolomnaam nu op één regel, en kleiner als de kolom te smal is, in de
workout en in de routine-editor. Een test kijkt dat geen kop over twee
regels gaat.

Op 2,0 is een scherm voller. Titels staan vaker op twee regels, en wat
in een vaste cel moet passen (een gewicht, een tijd) schaalt kleiner.

## 308. De releasesleutel staat buiten het project

Uit het Fable-rapport: S5, het laatste deel. De eigenaar koos voor een
andere map op zijn pc.

`fitlog-release.jks` en `android/key.properties` stonden in de
projectmap. Git negeerde ze, maar daardoor nam een opruimactie als
`git clean -xfd` ze juist mee, net als het verwijderen of opnieuw clonen
van de map. Zonder die sleutel kan niemand FitLog ooit nog bijwerken.

Ze staan nu in `~/.fitlog/` van de eigenaar. De build zoekt `key.properties`
eerst in `~/.fitlog/` en dan, zoals vroeger, in `android/`. `storeFile`
wordt gelezen vanuit de map waar `key.properties` staat. Eerst gekopieerd
en vergeleken, dan een releasebuild gemaakt: ondertekend met de
releasesleutel, zoals `apksigner` liet zien. Pas daarna zijn de originelen
uit de projectmap verwijderd.

Een build in een worktree vindt de sleutel nu ook. Die hoeft dus niet
meer per se in de gewone map te gebeuren.

Twee kopieën elders (een USB-stick, een wachtwoordmanager) maakt de
eigenaar zelf. De wachtwoorden staan in `key.properties`; die zijn niet
door de developer gelezen.

## 309. De vraag na een workout werkte niet meer

Gemeld door de eigenaar op 1.70.2: *Na je workout* zei "De coach vragen
lukte niet. Er ging iets mis met de coach", ook met *Opnieuw proberen* en
met *Uitproberen* in de instellingen. De chat werkte wel.

De oorzaak zat in 249. De fabriek die de verbinding met de coach maakt,
leest de database pas als er een vraag gesteld wordt, via haar eigen ref.
Maar de provider ruimde zichzelf op zodra niemand meer naar haar keek. De
chat kijkt er voortdurend naar en merkte niets. Een gepland moment leest
de fabriek één keer, wacht dan op de feiten en de teller, en gebruikt ze
pas daarna. Tegen dan was haar ref opgeruimd
(`UnmountedRefException`). Hetzelfde gold voor het ochtendrapport, het
weekoverzicht, de weging en de meldingen van de geplande prompts.

Gevonden op de emulator, in vliegtuigmodus, zodat geen vraag de coach
bereikte. De fabriek blijft nu bestaan zolang de app draait
(`keepAlive`), en leest de database nog altijd pas bij de vraag. Een test
leest de fabriek, wacht, en gebruikt ze dan. Die faalde met dezelfde fout
als op de gsm. De andere tests zagen het niet: die geven een eigen
fabriek mee.

## 310. Een onverwachte fout zegt welke soort het was

"Er ging iets mis met de coach" verborg de fout van 309 helemaal: een
schermafbeelding liet niets zien om op verder te gaan. De melding noemt
nu de soort fout, bijvoorbeeld `(UnmountedRefException)`. De tekst van
de fout zelf blijft weg, want die kan een sleutel of een stuk van het
verzoek bevatten (248).

## 311. Hoe FitLog beweegt

Aanleiding: een lijst van twintig regels voor animaties, die de eigenaar
via een TikTok kreeg. FitLog heeft weinig animatie, en vooral
functionele: panelen en vellen die inschuiven, het numpad, een vinkje.
Dat past bij een logboek. Uit de lijst is overgenomen wat daarbij past.

- **Eén plek voor duur en curve** (`core/theme/app_motion.dart`):
  binnenkomen 250 ms (ease-out), weggaan 200 ms (ease-in, een vijfde
  korter, zodat sluiten nooit wacht), verplaatsen 250 ms (ease-in-out),
  iets kleins 150 ms, en een bevestiging 450 ms. De enige bounce is het
  vinkje na een set in het paneel boven andere apps: een feestmoment. Er
  stonden waarden van 120 tot 450 ms los in de code. Een test zorgt dat
  er geen `Curves.` meer buiten `app_motion.dart` staat.
- **Minder beweging** in de instellingen van Android geldt nu overal: de
  lade, het schemapaneel, de opstijgende pagina's, het numpad, de
  wissels, het streepje onder de tabs, het scrollen, en de animatie van
  een oefening, die dan stilstaat tot je erop tikt. Voordien luisterden
  alleen de paginaovergangen, de typende coach en het vinkje.
- **Het tab-streepje bij Trainen** verplaatst zich nu met ease-in-out:
  het staat al op het scherm en gaat naar een andere plek.
- **De lade en het schemapaneel** delen `showSidePanel`. Ze sluiten een
  vijfde sneller dan ze openen.
- **Een beeld vliegt naar zijn pagina** (`AppHero`): een oefening van de
  volledige lijst in de bibliotheek naar haar pagina, en een foto bij
  *Vergelijken* naar het volledige scherm. Niet van *Recent gebruikt*:
  daar kan een oefening een tweede keer staan, en twee dezelfde heroes op
  één scherm is een fout. Niet vanuit het fotovel: Flutter laat een hero
  alleen tussen gewone pagina's vliegen. Met minder beweging vliegt niets.

Bewust niet overgenomen: lijsten die rij per rij binnenkomen, knoppen
die krimpen bij een tik (Android heeft de rimpeling en het trillen),
knopjes die uitrekken, gebogen paden, en vervaging bij het wisselen van
iconen. In een logboek waarin je tussen twee sets snel iets aantikt,
voelt dat trager. Een puls op het setvinkje blijft een aparte keuze.

## 312. De kaart op Start tijdens een workout

Aanleiding: een schermafdruk van de eigenaar. Liep er een workout, dan
stond in het Vandaag-blok één regel ("Je workout loopt", de naam, een
play-icoon en een pijltje) midden in een blok van drie rijen. De rest
van het blok bleef leeg.

- De balk onderaan toont de naam en de klok al. De kaart zegt nu **waar
  je bent**: de oefening en de set waaraan je toe bent (dezelfde tekst
  als de melding), hoeveel sets gedaan of overgeslagen zijn van het
  totaal, en een balk die dat toont. Daaronder staat een knop *Ga verder
  met je workout*.
- In een **groter blok** volgt elke oefening, met een bolletje per set:
  gevuld als die gedaan is, een ring als die nog moet, vaag als je hem
  oversloeg. De oefening waaraan je toe bent valt op, en een afgewerkte
  oefening krijgt een vinkje. Er staan zoveel oefeningen als er passen.
  Een schermlezer hoort per oefening "2 van 4 sets gedaan".
- In een **klein blok** (twee kolommen of twee rijen) staan alleen de
  naam en *Ga verder*, net als bij de kleine plankaart.
- De klok staat niet op de kaart: die staat er net onder al, in de balk.

## 313. Elk tabblad staat klaar voor je erheen veegt

Aanleiding: de eigenaar zag na het openen van de app bij elk eerste
bezoek aan een tabblad een hapering. Tijdens de eerste helft van de veeg
schoof een lege pagina binnen, en pas daarna verscheen het scherm met
een laadcirkel. go_router maakt een tak pas aan als je erheen gaat, en
de router hoort pas halverwege de veeg dat je van tak wisselt. Het
scherm werd dus midden in je veeg gebouwd, en begon dan pas zijn
gegevens te laden.

- **Elke tak wordt meteen aangemaakt** (`preload: true` op de vijf
  `StatefulShellBranch`es).
- **De pager bouwt vooruit.** Na het eerste beeld bouwt hij elke 250 ms
  één tabblad verder aan elke kant (`scrollCacheExtent`), tot ze er
  allemaal zijn. Het tabblad op je scherm komt eerst en laadt eerst. Na
  ongeveer een seconde staan alle tabbladen klaar, met hun gegevens.
  Flutter laat een pager alleen vooruit bouwen als hij ook een
  schermlezer naar het volgende tabblad laat gaan
  (`allowImplicitScrolling`). Dat hoort er nu dus bij.
- **Wat je niet ziet, animeert niet.** Een tabblad krijgt zijn tickers
  pas als iets ervan in beeld is (`TickerMode`).

Dit zet twee dingen uit 59 en 60 recht. Een tabblad dat je verlaat
verdwijnt niet uit het geheugen: go_router houdt het bewust vast (een
keep-alive), en zo bleef je plek ook bewaard. De `TickerMode` die 60
weghaalde, deed dus wel iets: de tabbladen waren er nog, alleen niet in
beeld. Meer geheugen kost dit niet. Na één rondje langs alle tabbladen
stond voordien ook alles in het geheugen; nu gebeurt dat alleen eerder.

## 314. Supplementen: wat je neemt, wanneer en hoeveel

Aanleiding: de eigenaar wil een herinnering voor supplementen, met een
eigen scherm om ze bij te houden en op te volgen. Het plan staat in
`docs/SUPPLEMENTEN-PLAN.md`; dit zijn stap 1 tot 3.

- **Waar het woont:** een tegel *Supplementen* bij Profiel, onder *Meer
  van jou*, en een eigen scherm over de tabbladen heen
  (`/supplementen`). Geen zesde tabblad. Het blok op Start, met een
  pop-up bij je eerste supplement, is stap 5.
- **Een supplement** heeft een naam, een eenheid (g, mg, µg, IE, ml,
  capsule, tablet, schep, druppel), *bij het eten* of *nuchter*, een
  voorraad, een laatste dag en een notitie, alle drie optioneel. Er wordt
  niets omgerekend: de voorraad staat in dezelfde eenheid als de dosis.
- **Momenten:** een vast uur op gekozen weekdagen, of *na je workout*,
  elk met een eigen hoeveelheid. Het plan noemde ook "alleen op
  trainingsdagen" voor een vast uur. Dat is *na je workout* geworden: om
  08:00 weet FitLog nog niet of je die dag traint. Een kuur met
  pauzeweken (8 aan, 4 af) is er nog niet; een laatste dag wel.
- **Dagen** zijn trainingsdagen: ze wisselen om vier uur, net als de rest
  van de app. Magnesium om half één 's nachts hoort bij de avond ervoor.
- **Afvinken:** een tik op het rondje is *genomen*, met het uur. Lang
  indrukken geeft *ander uur*, *andere hoeveelheid*, *overgeslagen* en
  *nog niet genomen*. Wat je neemt, gaat van de voorraad af; wat je
  terugdraait of overslaat, komt terug.
- **Een dosis na je workout** is verschuldigd op de dagen dat je traint,
  ook al tijdens de workout. Ze staat ook op de samenvatting van een
  workout van vandaag.
- **Een supplement aanpassen** houdt de geschiedenis van de momenten die
  blijven. Een moment dat weggaat, laat de doses die ervoor genomen
  werden staan, zonder moment. Verwijderen neemt alles mee; pauzeren
  niet.
- **Schema 67:** de tabellen `supplements`, `supplement_moments` en
  `supplement_intakes`, en `app_settings.supplement_reminders`. Ze
  zitten in de versleutelde database en gaan dus vanzelf mee in de
  back-up. De CSV-export blijft voorlopig over workouts gaan.

## 315. Een herinnering per uur, ook met een pincode

- **Eén melding per uur** met wat dan te nemen is: "Je supplementen van
  08:00", met elke naam en hoeveelheid, en *bij het eten* als dat voor
  alles geldt. De eigenaar koos ervoor dat de namen er ook met een
  pincode in staan. Android verbergt ze op het slot als je dat zo
  instelde.
- **Vooraf ingepland,** voor de komende 14 dagen, en opnieuw bij elk
  openen, elke wijziging en elk vinkje. Een vinkje vóór het uur neemt de
  melding van vandaag mee; wat je afvinkte, verdwijnt ook uit de lijst
  met meldingen. Met een pincode kan FitLog de database op de achtergrond
  niet openen. Daarom vooraf, en niet op het moment zelf zoals het
  ochtendrapport.
- ***Genomen*** zonder pincode noteert het vinkje in een klein bestand,
  alleen het uur en de dag, geen namen. Het komt in je logboek zodra
  FitLog opent. Met een pincode opent *Genomen* de app, die eerst je
  pincode vraagt: wie een pincode koos, wil niet dat anderen iets in het
  logboek doen (zoals in 263). De meldingenplugin kan een knop niet zelf
  laten ontgrendelen.
- ***Over 30 min*** toont dezelfde melding een halfuur later, zonder de
  database.
- **Bijna op:** één melding als de voorraad nog een week of minder
  meegaat. Opnieuw pas na *Bijgekocht*. Wat *na je workout* gaat, telt
  mee zo vaak als je de laatste vier weken trainde.
- **Een schakelaar** bij Instellingen, Meldingen, *Supplementen*. Aan
  tot je hem uitzet.
- **Het manifest** kreeg de `ActionBroadcastReceiver` van de
  meldingenplugin. Zonder die regel doen de knoppen niets, en geen test
  ziet dat. Op de emulator nagegaan: de melding kwam, *Genomen* schreef
  het vinkje weg terwijl de app op de achtergrond bevroren stond, en bij
  terugkeren stond het in het logboek. Een bestand dat niet te lezen is,
  wordt weggegooid in plaats van bewaard.

## 316. Opvolgen: dertig dagen, trouw en voorraad

- **Per supplement** een pagina met de laatste dertig dagen als
  bolletjes: genomen, overgeslagen, niet genomen, niets te nemen.
- **Trouw** is het aantal dagen waarop alles genomen werd, van de dagen
  waarop iets te nemen was: "27 van 30 dagen · 90%". Dagen van vóór je
  het toevoegde, tellen niet. Vandaag telt pas als het afgevinkt is.
- **De reeks** telt de dagen op rij met alles genomen. Een dag zonder
  iets te nemen breekt ze niet; vergeten of overslaan wel.
- **Een moment dat voorbij is,** wordt niet vanzelf *gemist*: misschien
  nam je het en vink je het later aan. Pas de dag erna telt het als niet
  genomen.
- **De voorraad** zegt hoeveel dagen ze nog meegaat en rond wanneer ze
  op is. *Bijgekocht* zet ze opnieuw.

## 317. De coach en je supplementen

Stap 4 van `docs/SUPPLEMENTEN-PLAN.md`. De eigenaar koos dat de coach in
de chat mag afvinken, dat je supplementen in het ochtendrapport en het
weekoverzicht komen, en dat de coach ze alleen ziet als je je
gezondheidsgegevens met hem deelt.

- **Lezen** (`supplements`): wat je neemt, de momenten, de voorraad en
  hoeveel dagen die nog meegaat, hoe trouw de laatste 30 dagen, en wat
  vandaag nog open staat.
- **Voorstellen** (`propose_supplement`): een kaart met *Toevoegen* en
  *Aanpassen*. Aanpassen opent het gewone formulier, ingevuld met het
  voorstel. Vraag je wat je zou nemen, dan stelt hij voor met dosis erbij.
  Bij medicatie, zwangerschap of klachten verwijst hij eerst naar een arts
  of apotheker. Dat staat in de beschrijving van de tool, niet in de
  prompt: de prompt bleef binnen zijn budget van 4700 tekens.
- **Aanpassen** (`propose_supplement_change`): een kaart met wat het nu
  is en wat het wordt, en *Toepassen*. Een moment dat van uur verandert,
  houdt zijn geschiedenis. Een moment zonder hoeveelheid houdt de
  hoeveelheid die het had. Pauzeren en hervatten kan ook.
- **Afvinken** (`log_supplement`): het eerste moment van vandaag dat nog
  open staat, of het moment dat de coach noemt, om nu of om het uur dat je
  zegt. Een uur in de toekomst weigert hij. Dit is het eerste dat de coach
  zelf in je logboek schrijft zonder dat jij eerst tikt. Daarom krijgt elke
  keer een kaart met *Ongedaan maken*, en de herinnering van dat uur gaat
  mee weg.
- **Alleen met je gezondheidsgegevens gedeeld:** lezen, aanpassen en
  afvinken. Een nieuw supplement voorstellen kan altijd, want dat toont
  niets van wat er is. De schakelaar bij de coach zegt het nu ook.
- **Ochtendrapport:** wat je vandaag nog neemt, met het uur of *na je
  workout*. De eigen tekst van de app noemt het ("Vandaag nog: …"). De
  coach krijgt het alleen met de schakelaar aan.
- **Weekoverzicht:** per supplement op hoeveel dagen je alles nam, van de
  dagen dat er iets te nemen was, als een stukje *Supplementen* op het
  scherm. De coach krijgt het alleen met de schakelaar aan: de week die
  hij te zien krijgt, is dan zonder.
- **Na je workout:** de vraag aan de coach weet welke dosis na je workout
  nog open staat, met de schakelaar aan.

Niet in de chat van een schema en niet op zondagavond: daar blijft de
coach bij je training.

## 318. Een blok Supplementen op Start

Stap 5 van `docs/SUPPLEMENTEN-PLAN.md`.

- **Een nieuw blok voor *Indelen*,** van één rij tot vier rijen hoog:
  - **één rij:** "Supplementen · 2 van 4 · volgende 21:00";
  - **klein (twee kolommen):** de teller en het volgende uur, met een knop
    die dat uur in één tik afvinkt als er plaats voor is;
  - **breed:** de doses van vandaag per moment, om af te vinken zoals op
    het scherm Supplementen, met *Alles* erboven.

  Zonder supplementen nodigt het blok uit om er een toe te voegen.
- **Het blok staat niet vanzelf aan.** Een indeling die het nog niet kende,
  krijgt het er niet bij.
- **Het pop-upje:** als je je eerste supplement toevoegt, vraagt FitLog
  "Ook op Start?". *Op Start zetten* plaatst het blok op de eerste vrije
  plek. Het tabblad Start vraagt het zelf: het is altijd gebouwd en
  bewaard, dus het hoort het ook als je supplement uit het scherm of van
  de coach komt.

## 319. Supplementen als widget op het startscherm van Android

Stap 6. De eigenaar koos voor een widget zonder namen.

- **Wat erop staat:** "2 van 4", "Volgende 21:00" en een knop "21:00
  genomen". Geen namen: het startscherm valt buiten je pincode.
- **Waar het vandaan komt:** de widget opent de versleutelde database
  nooit. Elke keer dat FitLog de herinneringen opnieuw inplant, geeft het
  de widget een plan door voor vandaag en de week erna: per dag het
  aantal doses, hoeveel genomen, en per uur wat nog open staat. Een dosis
  na je workout telt vandaag als je trainde; op de dagen erna is dat nog
  niet bekend. De widget kijkt elk halfuur zelf welke trainingsdag het is
  (die wisselt om vier uur). Is het plan meer dan een week oud, dan vraagt
  hij FitLog te openen.
- **De knop zonder pincode** noteert het vinkje in hetzelfde kleine bestand
  als *Genomen* in een melding. FitLog schrijft het in je logboek zodra het
  opent, en de widget telt het meteen mee. De knop gaat langs een
  ontvanger die alleen FitLog zelf kan aanspreken.
- **De knop met een pincode** opent FitLog ("Afvinken in FitLog"). Wie een
  pincode koos, vinkt niets af zonder die pincode.
- **Een tik op de widget zelf** opent het scherm Supplementen, ook als
  FitLog al draaide.
- **Het formaat** is twee bij twee cellen, groter mag. De widget volgt het
  lichte of donkere thema van de telefoon.

## 320. Voeding, verborgen achter twee schakelaars

Gevraagd door de eigenaar: een voedingstracker, verborgen omdat ze ook het
internet op kan. Het plan staat in `docs/VOEDING-PLAN.md` en ging vier keer
langs een review van Codex voor er iets gebouwd werd.

- **Voeding bijhouden** staat standaard uit, voor nieuwe en bestaande
  gebruikers. Uit is uit: geen tegel, geen blok, geen coachtools, geen
  regels in de rapporten. Je gegevens blijven wel bewaard.
- **Producten online opzoeken** staat daarbinnen, ook standaard uit, en gaat
  pas aan na een toestemming die zegt wat er naar Open Food Facts gaat. Het
  is de eerste dienst zonder sleutel: de schakelaar neemt daar de plaats in
  van de sleutel uit beslissing 124. De netwerkcode blijft in het ene
  bestand (127).
- **De fotoschatting** hangt aan de coachsleutel, niet aan de tweede
  schakelaar, en heeft haar eigen toestemming.
- **Doelen** vul je zelf in, of neem je over van de coach. FitLog rekent er
  zelf geen uit: dat zou een verzonnen getal zijn (160).

## 321. Wat je at, draagt zijn eigen waarden

Een regel in je logboek bewaart wat hij waard was, en voor een product ook
de waarden per 100 g zoals ze toen waren. Een product dat je later aanpast
of verwijdert, verandert je geschiedenis niet, en de hoeveelheid van een
oude regel kan nog altijd veranderen.

- **Onbekend is geen nul.** Kcal is altijd bekend; eiwit, koolhydraten en
  vet mogen leeg zijn - snel toevoegen zonder macro's, of een product van
  Open Food Facts waar iets ontbreekt. Een totaal met een onbekend deel is
  een ondergrens ("≥ 84 g eiwit"), en zegt dat.
- **De dag wisselt om vier uur**, zoals een trainingsdag.
- **Een gemiddelde** is over de dagen waarop je iets invulde, met dat aantal
  erbij: een dag die je oversloeg, is geen dag waarop je niets at.
- **Eén barcode, één product.** UPC-A wordt EAN-13 met een voorloopnul, en
  een barcode met een fout controlecijfer wordt niet opgeslagen.
- Technisch: de rekenregels staan in `core/calc/nutrition.dart` en de
  opslag in `NutritionDao`, zodat de coach en de rapporten ze gebruiken
  zonder de feature te importeren. De migratiestap van v44, die elke index
  aanmaakte die het schema kent, slaat nu de indexen over van tabellen die
  een latere stap pas maakt.

## 322. Voeding op het scherm, zonder internet

Stap 2 van `docs/VOEDING-PLAN.md`.

- **Geen zesde tabblad.** Voeding staat als tegel bij Profiel → Meer van
  jou, met wat je vandaag at tegenover je doel, en alleen als ze aanstaat.
  De schakelaar en de doelen staan in Instellingen onder *Herstel*. Een
  link naar `/voeding` met voeding uit landt op Profiel.
- **Het dagscherm** toont wat er over is van je kcal-doel, een balk per
  macro, en de vier maaltijden. De pijltjes rekenen vanaf de dag die er
  staat wanneer je tikt: twee snelle tikken zijn twee dagen.
- **Toevoegen** begint bij je favorieten en wat je laatst at. Zoeken gaat
  alleen door je eigen producten. Een scan die niets vindt, opent *Nieuw
  product* met de barcode erin, en een nieuw product gaat meteen door naar
  de hoeveelheid. De maaltijd wordt voorgesteld naar het uur.
- **Een portie** is de standaard als een product er een heeft: "1 pot",
  niet 250 g.
- **"Zet terug"** in plaats van "Ongedaan maken" na het verwijderen van een
  regel: met de tekst op 1,4 liep "Ongedaan maken" buiten een zwevende
  snackbar. Hetzelfde gebeurt op het geschiedenisscherm en in een workout;
  dat is hier niet aangepast.

## 323. Producten opzoeken bij Open Food Facts

Stap 3 van `docs/VOEDING-PLAN.md`. De teksten gingen eerst om, in dezelfde
commit, zoals 124 vraagt: onboarding, *Over FitLog*, Instellingen, de
coachbanner, de uitgezette coach, de foutmeldingen van de coach, het
manifest, `pubspec.yaml`, de README, de site, de privacyverklaring en de
handleiding zeggen niet langer dat de coach het enige is dat het internet
op kan.

- **De tweede schakelaar** vraagt bij het aanzetten wat er vertrekt: de
  barcode of zoekterm, je IP-adres, en de naam en versie van de app.
  Annuleren laat hem uit; uitzetten vraagt niets.
- **Wanneer:** een scan die niets vindt in je eigen producten (gearchiveerde
  meegeteld), en *Zoek online*, één verzoek per tik. Typen gaat nooit naar
  buiten: Open Food Facts staat tien zoekopdrachten per minuut toe. Dezelfde
  zoekterm wordt niet twee keer gevraagd.
- **Wat er bewaard wordt:** pas wat je toevoegt. Een zoekresultaat dat je
  niet kiest, blijft weg, en een gekozen product blijft `off`, ook na
  aanpassen. Een product zonder kcal vul je eerst aan.
- **Hoe:** `FoodLookup` in hetzelfde ene netwerkbestand, met twee vaste
  adressen, alleen HTTPS, geen redirects, een antwoord van hoogstens 512 kB,
  en een User-Agent zonder persoon erin. Druk of afwezig (429, 5xx,
  time-out) zegt "probeer het zo opnieuw", wat iets anders is dan "niet
  gevonden". De deurtest kent de twee adressen en de host, en laat geen
  ander bestand `openfoodfacts.org` noemen.
- **De bron** staat onder elk product en elk zoekresultaat van Open Food
  Facts, en in *Over FitLog*: hun licentie (ODbL) vraagt het.
- **Na de codereview van Codex** (`.kantoor/reviews/voeding-stap3-codereview.md`):
  een teruggezette back-up zet *Producten online opzoeken* en de
  fototoestemming uit, want een back-up draagt de schakelaars van toen of
  van een ander toestel; een zoekantwoord voor een term die je intussen
  veranderde, wordt niet getoond; zolang een scan of zoekopdracht loopt,
  start er niets anders, en een laat antwoord opent niets boven een scherm
  waar je intussen heen ging; een barcode die je al hebt, gebruikt jouw
  waarden, zodat wat je ziet ook gelogd wordt; de tijdslimiet geldt voor het
  hele antwoord, niet per stukje; een antwoord dat geen product is, heet
  "probeer het zo opnieuw" en niet "niet gevonden"; het hoeveelheidsblad
  noemt de bron; en de teksten zeggen overal dat ook je IP-adres meegaat en
  je zoekterm zoals je hem typt.

## 324. Een foto van je bord, geschat door Gemini

Stap 4 van `docs/VOEDING-PLAN.md`, gevraagd door de eigenaar.

- **Wanneer de knop er is:** voeding aan en een coachsleutel van Google.
  Hij hangt niet aan *Producten online opzoeken*: het is een andere dienst,
  dezelfde als de coach.
- **Niets vertrekt vanzelf.** Na de foto staat er wat er gebeurt - naar
  Google Gemini, met je sleutel, als een coachvraag, en wat Google met een
  gratis sleutel mag - en pas **Schat met Gemini** verstuurt. De eerste keer
  vraagt FitLog toestemming; intrekken kan onder Instellingen → Voeding, en
  een teruggezette back-up zet ze uit.
- **Wat er vertrekt:** één vraag met een vaste opdracht en de foto,
  verkleind tot 768 pixels, rechtgezet en zonder metadata. Geen gesprek,
  geen profiel, geen opzoekingen. Ze telt in de daglimiet van de coach, ook
  als ze mislukt. Op het moment van versturen wordt alles opnieuw
  nagekeken: voeding, toestemming, sleutel en limiet.
- **Het antwoord** moet JSON zijn, hoogstens 8 kB en twaalf onderdelen. Een
  onderdeel met een waarde die niet kan (geen gewicht, onder nul, meer dan
  5000 kcal) valt weg; blijft er niets over, of is het geen JSON, dan zegt
  het scherm dat er geen schatting kwam.
- **Jij beslist.** Je verandert de grammen - de waarden schalen mee - je
  schrapt of voegt toe, en pas **Toevoegen aan …** bewaart, alles in één
  keer, met het label *AI-schatting*. De foto zelf wordt nergens bewaard:
  de kopie van de camera gaat weg zodra ze verkleind is.
- **Open:** Google noemt voor gebruik in de EER andere voorwaarden dan voor
  de gratis sleutel (open beslissing 6 in het plan). Dat geldt al voor de
  coach. De eerste echte foto en een release met deze functie wachten op
  het antwoord van de eigenaar.
- **Na de codereview van Codex** (`.kantoor/reviews/voeding-stap4-codereview.md`):
  de daglimiet nakijken en de vraag tellen gebeurt in één transactie, vóór
  het versturen, zodat twee tikken - of de chat op hetzelfde moment - niet
  allebei de laatste vraag van de dag nemen; de knop werkt maar één keer
  tegelijk, en een scherm dat intussen dicht ging, verstuurt niets; de
  kiezer verkleint niet meer zelf (dat liet een tweede kopie in de cache),
  en een kopie die na een onderbroken opname terugkomt zonder dat iemand
  erom vroeg, wordt gewist; ook het kleurprofiel gaat eruit; het
  controlescherm toont de hele foto die vertrekt; een kiezer zonder
  camera-app zegt dat; een antwoord met woorden rond de JSON, een
  onderdeel lichter dan een gram, zwaarder dan vijf kilo, met meer dan 950
  kcal per 100 g of meer gram eiwit dan het weegt, valt weg, en meer dan
  twaalf onderdelen zegt het scherm; **Schat met Gemini** staat vast
  onderaan, met een fout erboven, want op 360 dp met grote tekst viel hij
  onder de rand; de toestemming heeft de voorwaardenlinks en zegt dat in de
  EER, Zwitserland en het VK andere voorwaarden gelden; en de
  privacyverklaring, de site, de handleiding, de README en *Over FitLog*
  beschrijven de fotoschatting, ook dat Google de foto heeft als je daarna
  niets toevoegt. Open Food Facts: een product of lijst die niet te lezen
  is, heet niet langer "niet gevonden".

## 325. De coach, de rapporten en Start bij voeding

Stap 5 van `docs/VOEDING-PLAN.md`.

- **Drie tools, en alleen met twee schakelaars aan:** voeding bijhouden én
  gezondheidsgegevens delen. `nutrition` leest per dag de totalen en je
  doelen, voor ten hoogste 14 dagen, en op vraag de regels van ten hoogste
  drie dagen en 60 regels; een macro die er niet is, gaat als onbekend.
  `propose_food_log` en `propose_nutrition_targets` maken een kaart en
  bewaren zelf niets. Staat een van beide schakelaars uit, dan worden de
  tools niet aangeboden, weigert de coach ze als hij ze toch vraagt, en doet
  een oude kaart in de geschiedenis niets meer.
- **Een kaart** zet een regel in je voeding (bron `coach`, met de waarden
  per 100 g, zodat de hoeveelheid nog kan veranderen), met *Ongedaan
  maken*; een tweede tik schrijft niets. Doelen nemen alleen over wat de
  kaart noemt.
- **Wat al gezegd is, gaat niet opnieuw mee.** Een antwoord dat je voeding
  opzocht of een voedingskaart droeg, is te herkennen aan wat er bij het
  bericht bewaard wordt. Vanaf de vraag ervoor telt het hele verdere gesprek
  als voedingsgeschiedenis: een later antwoord kan de cijfers herhalen
  zonder ze opnieuw op te zoeken. Met een van de schakelaars uit gaat een
  vervolgvraag alleen met de beurten daarvóór. Wat er op het scherm staat,
  blijft staan.
- **De grens in de prompt:** geen medicatie; een supplement of voedingsdoel
  alleen op vraag, met een arts of apotheker eerst bij medicatie,
  zwangerschap of klachten; en de regel over een eetstoornis blijft, ook
  voor doelen.
- **Het ochtendrapport** zegt wat je gisteren at tegenover je doel, het
  **weekoverzicht** het gemiddelde over de dagen die je invulde, met dat
  aantal erbij - voor jezelf zodra voeding aanstaat. Naar de coach gaat het
  alleen met beide schakelaars aan: `WeekFacts.forCoach()` laat het
  standaard weg, want ook commando's en geplande prompts gebruiken die.
  Doelen hebben geen geschiedenis: het rapport over gisteren gebruikt die
  van nu.
- **Een blok Voeding op Start**, standaard uit. Na je eerste regel ooit -
  ook van een foto of de coach - vraagt Start één keer "Ook op Start?". Met
  voeding uit tekent het blok niets en staat het niet bij *Indelen*, maar
  het houdt zijn plek voor als je het weer aanzet.
- **Na de codereview van Codex** (`.kantoor/reviews/voeding-stap5-codereview.md`):
  ook `/samenvat` en de zondagavondcheck van een schema sturen een gesprek
  alleen tot waar het je voeding raakte, en een samenvatting die ze bevat,
  draagt die markering mee; een gestopt antwoord bewaart wat het al
  opzocht; in een gesprek over je voeding onthoudt de coach niets, want
  notities gaan mee met elke latere vraag; een voedingstool kijkt de
  schakelaars na op het moment dat ze draait, en het ochtendrapport en het
  weekoverzicht lezen ze opnieuw vlak voor het versturen; een kaart
  toepassen of ongedaan maken leest het bericht opnieuw en schrijft de
  regel en de kaart in één transactie, zodat twee kaarten tegelijk elk
  één keer tellen; ongedaan maken doet niets meer met een schakelaar uit;
  een coachkaart houdt zich aan dezelfde grenzen als een foto (1 tot 5000
  g, hoogstens 950 kcal per 100 g); met voeding uit staat het blok niet op
  Start, maar houdt het zijn plek, en "Ook op Start?" vraagt opnieuw na of
  voeding nog aanstaat; een ochtendrapport in de woorden van de coach
  houdt de regel over gisteren in die van FitLog; de doelkaart heeft
  *Aanpassen*, en de tool verwijst bij zwangerschap, medicatie of klachten
  eerst door; en de fotoschatting kijkt vlak voor het versturen nog eens of
  het scherm er nog is.
- **Bewust zo gelaten:** de chat telt een vraag pas bij het versturen, de
  fotoschatting ervoor. Op de laatste vraag van de dag kunnen ze dus samen
  één vraag over de daglimiet gaan. Dat is je eigen limiet in FitLog, niet
  die van Google, en het verschil is hoogstens één vraag. Een schakelaar
  die uitgaat terwijl een vraag al onderweg is, houdt die ene vraag niet
  meer tegen; wel alles wat erna komt.

## 326. FitLog rekent je doelen wel uit

Gevraagd door de eigenaar na zijn test van 1.72.0 ("dit mag door een
wiskundige formule bepaald worden maar mag ook met de ai coach. dit moet jij
bepalen"). Dat herziet 320, waar FitLog zelf geen doel uitrekende. Het plan
is `docs/VOEDING-2-PLAN.md`, twee keer nagekeken door Codex.

- **De formule, op het toestel:** rust met Mifflin-St Jeor; maal een factor
  van 1,30 tot 1,90 uit je training (1-3, 3-5 of 5+ per week) en je dag
  (zittend, licht, actief); min 20 % om af te vallen, plus 10 % om aan te
  komen; een ondergrens van 1200 kcal (vrouw) of 1500 (man of onbekend),
  alleen bij afvallen; eiwit 1,8 g/kg (2,0 bij afvallen), boven een BMI van
  30 van het gewicht bij BMI 27 en nooit boven 35 % van de kcal; vet een
  kwart; koolhydraten de rest.
- **Geen doel** onder de 18, zwanger of tijdens borstvoeding, bij zorgen over
  eten of een eetstoornis, of met waarden die niet kunnen. Afvallen wordt
  niet aangeboden onder een BMI van 18,5, en is op gewicht blijven als de
  ondergrens het ongedaan maakt. Een afvaldoel op de ondergrens krijgt de
  zin dat het laag is. De coach is daar geen omweg.
- **De coach** kijkt mee als je dat vraagt, met dezelfde doelkaart als
  altijd: jij beslist.
- **Het vlammetje** schat wat je bovenop je rust verbrandde: workouts vanaf
  04.00 netto ((5 − 1) MET × kg × uur), stappen van de kalenderdag × 0,0005 ×
  kg. Het telt nergens bij.

## 327. De intake van Voeding

- Ze komt **één keer vanzelf**: met Voeding aan, niet gedaan, en zonder
  enig doel. Wie al doelen heeft, ziet *Doelen berekenen* in de
  instellingen.
- **Ingevuld met wat FitLog weet:** je profiel, je laatste weging, en je
  trainingsband uit de 28 dagen voor vandaag.
- **Pas Overnemen schrijft**, in één transactie: wat veranderde aan je
  profiel, een weging alleen als je gewicht meer dan 0,05 kg verschilt, je
  keuzes, je doelen en *gedaan*. Overslaan schrijft alleen *gedaan*;
  terugkeren niets.
- **Vraag de coach** bewaart je keuzes zonder doelen en stuurt één vraag
  in een nieuw gesprek, gemarkeerd als iets over je voeding: de filter
  knipt nu ook vanaf een gemarkeerde vraag, en opnieuw versturen kijkt de
  schakelaars na.
- Schema 69: `nutrition_intake_done`, `nutrition_goal`, `nutrition_training`,
  `nutrition_daily_activity`.

## 328. Vandaag, de kalender, Log voeding en de basislijst

Naar de opbouw van een voedingsapp die de eigenaar vroeger gebruikte, in de
stijl van FitLog.

- **Vandaag:** wat je nog mag eten, een balk, wat je at en je doel, het
  vlammetje, en een ring per macro (roze, blauw, oranje, met een donkerder
  tint op licht) met het percentage en wat er over is - een grens (≥, ≤) als
  een waarde onbekend is, alleen grammen zonder doel. Rechtsboven scannen en
  de kalender.
- **De kalender** is een maand in een blad, met een stipje onder elke dag
  waarop je iets invulde.
- **Log voeding** heeft onderaan drie tabbladen: AI-scan, Zoek en Barcode.
  De barcode scant in het scherm, binnen een kader. Snel en Nieuw product
  staan altijd bij Zoek.
- **De basislijst:** 330 gewone voedingsmiddelen met Nederlandse namen, uit
  USDA FoodData Central (SR Legacy april 2018, Foundation Foods april 2026;
  publiek domein), gegenereerd door `tool/build_food_seed.dart` en bij het
  ontgrendelen in `foods` gezet met vaste id's en bron `base`. Koolhydraten
  zijn die zonder vezels, zoals op een Europees etiket; ontbreekt er een van
  beide, dan blijven ze leeg. Gebouwd door Codex in een eigen worktree.
- Bewust niet: boodschappen, en de slogan van die app.
- **Na de codereview van Codex** (`.kantoor/reviews/voeding-2-codereview.md`,
  veertien punten): een vraag over je voeding vertrekt niet als een
  schakelaar uitging terwijl de vraag werd voorbereid, en de intakevraag
  telt zelf mee voor het geheugen, zodat de coach er niets van onthoudt;
  *Vraag de coach* kijkt eerst na of het mag (schakelaars, sleutel, bezig,
  daglimiet) voor er iets bewaard wordt, en loopt via de gewone bezetstatus
  en foutafhandeling; de knop is er niet als FitLog het afvallen tegenhield
  of de ondergrens raakte; de twee vragen over zwangerschap en eten moeten
  beantwoord zijn, niet vooraf op *Nee*; waarden zonder doel worden nooit
  bewaard, alleen de keuzes; een onaangeroerd veld in inch of lb wordt niet
  afgerond teruggelezen; de ondergrens geldt ook na afronden, het minimum
  aan vet wordt naar boven afgerond, en workouts tellen per seconde; het
  vlammetje zegt *Gewicht nodig*, staat er niet voor een dag in de
  toekomst, en rekent opnieuw bij een nieuwe workout, weging of stappen;
  een grens bij een onbekende waarde wordt naar de veilige kant afgerond;
  de kalender scrolt op een laag scherm; de barcode scant alleen binnen het
  kader, rust terwijl een code afgehandeld wordt, en een laat antwoord
  opent niets op een ander tabblad; *Mijn producten* toont al je producten,
  online resultaten alleen bij *Alles*, en na *Product aanpassen* worden de
  resultaten opnieuw gelezen; en een product van Open Food Facts met een
  portie noemt zijn bron.

## 329. Een foto van het etiket, voor wat Open Food Facts niet kent

Na de test van 1.73.0 vond de eigenaar zijn Belgische producten niet terug.
FitLog vroeg ze wel correct op, maar ze staan niet in Open Food Facts: van
Belgische winkelmerken staat er maar een deel in (op 6 december ongeveer 770
van Colruyt, 590 van Lidl en Jumbo, 350 van Aldi, 2250 van Albert Heijn).
Colruyt, Delhaize, Lidl, Aldi, AH en Jumbo hebben geen openbare koppeling
voor voedingswaarden; hun interne apps aftappen mag niet en breekt bij elke
wijziging. Van de voorgestelde routes koos de eigenaar de etiketfoto.

- **Bij Nieuw product** staat met de coach aan *Foto van het etiket*.
  Gemini leest de voedingswaardetabel per 100 g, de naam, het merk en een
  portie, en vult de velden in; naam en merk alleen als ze leeg zijn. Niets
  wordt bewaard tot *Opslaan*, en het scherm zegt dat het nagekeken moet
  worden.
- **Dezelfde weg als de fotoschatting** (324): dezelfde toestemming, één
  getelde vraag met een vaste opdracht, alles nagekeken op het moment van
  versturen. De foto is scherper (1280 pixels): een etiket is kleine druk.
- **Streng gelezen:** alleen JSON; geen kcal, meer dan 950 kcal of 100 g
  van een macro per 100 g, of macro's samen boven 100 g, en er is geen
  lezing.
- Een scan die niets vindt, zegt nu ook dat je het etiket kunt fotograferen.
- **Ook na de test:** de voortgangsbalk van de intake had in het lichte
  thema een spoor in bijna dezelfde blauwe kleur en leek vol; ze heeft nu
  een grijs spoor en *Stap 2 van 6*. De invulvelden staan niet langer tegen
  elkaar: het zwevende label van het volgende veld liep in de rand van het
  vorige.

## 330. Een doel dat met je meegaat

Deel 3 van voeding (`docs/VOEDING-3-PLAN.md`), na een review van Codex.
Eén keer per ISO-week staat er bovenaan Vandaag een voorstel om het
kcal-doel bij te sturen, uit wat je echt at en woog
(`core/calc/adaptive_energy.dart`, offline).

- **Venster:** de 21 trainingsdagen tot en met gisteren. Een dag telt als
  er minstens de helft van het doel gelogd is; minstens 14 zulke dagen.
  Per dag de laatste weging; minstens drie dagen, 14 dagen uit elkaar.
- **Verbruik** = gemiddelde inname − helling (kg per dag, lineaire
  regressie) × 7700. Meer dan 1 kg per week verschil: geen voorstel.
- **Volgorde:** het doelpercentage van de intake, afgerond op 10, hoogstens
  200 kcal van het huidige doel, dan de veiligheid van 326; minder dan 100
  kcal verschil is geen voorstel. Eiwit, vet en koolhydraten volgen 326
  (`splitMacros`, nu gedeeld met de intake).
- **Alleen** na een intake die met doelen afrondde (`nutrition_intake_safe`,
  schema 70) en met waarden die nog een doel geven. *Overnemen* rekent alles
  opnieuw uit voor het schrijft; *Niet nu* en *Overnemen* houden het stil tot
  de volgende ISO-week.

## 331. Trainingsdagen en eiwit na je workout

- **Meer op trainingsdagen** (uit, +100, +200, +300 kcal). In een week van
  maandag tot zondag zijn de trainingsdagen `T` de unieke dagen met een
  afgewerkte workout (tot vandaag) of een geplande sessie (vanaf vandaag:
  eigen routines met weekdagen, sessies van een lopend schema). Een rustdag
  krijgt − extra × T / (7 − T), zodat de week gelijk blijft. Geen
  verschuiving bij `T` 0 of 7, of als een rustdag onder de ondergrens of
  onder 0 g koolhydraten zou zakken. Het verschil zit in de koolhydraten;
  Vandaag zegt *Trainingsdag: +200 kcal* of *Rustdag: −150 kcal*.
- **Sinds je workout:** het overzicht van een workout toont met voeding aan
  het eiwit van de regels van die trainingsdag gemaakt na het einde (≥ als
  er regels zonder eiwit zijn).
- **Ochtendrapport:** na een dag met een workout en minder dan 80 % van het
  eiwitdoel een zin, alleen als van elke regel het eiwit bekend is.

## 332. Water

Een rij op Vandaag met *+ 250 ml* en *−*, een balk tegenover een doel uit
Instellingen → Voeding (leeg is geen doel). Per trainingsdag één getal in
`water_days`, tussen 0 en 20 liter. Water telt niet in kcal.

## 333. Een herinnering om te loggen

Instellingen → Voeding, standaard uit, met een uur (standaard 21.00).
FitLog plant zeven losse meldingen vooruit, één per trainingsdag, op een
eigen kanaal en eigen ID's (140000-140007); vandaag alleen als er nog
niets gelogd is. Een uur voor 04.00 is de nacht erna, nog dezelfde
trainingsdag. Opnieuw gepland bij openen en hervatten, de dagwissel, en
telkens wanneer een instelling of de eerste of laatste regel van vandaag
verandert (ook door kopiëren of *Zet terug*): de app luistert naar één
sleutel uit die waarden. De instelling zegt het als meldingen in Android
uitstaan, en dat de herinnering stopt na zeven dagen zonder de app te openen.

## 334. Voeding naar Health Connect

Een schakelaar *Naar Health Connect schrijven*, standaard uit, alleen met
Health Connect verbonden; aanzetten vraagt `WRITE_NUTRITION`. Elke wijziging
aan een regel komt in `nutrition_health_queue`, in dezelfde transactie als
de regel zelf, en alleen met de schakelaar aan. Een synchronisatie werkt de
wachtrij af met `writeMeal` (het id van de regel als `clientRecordId`, een
oplopende versie in `health_id`) en `deleteByClientRecordId`; een fout laat
de rij staan voor de volgende keer. Aanzetten zet de laatste 30
trainingsdagen in de wachtrij. Uitzetten, intrekken of loskoppelen wist wat
nog wacht; wat al in Health Connect staat, blijft daar. Een teruggezette
back-up vraagt opnieuw toestemming. Alleen schrijven, niet lezen: wat een
andere app logt, zou dubbel tellen. Manifest en privacybeleid zeggen het.

## 335. Maaltijden en kopiëren

Een bewaarde maaltijd (`food_meals`, `food_meal_items`) houdt de namen,
hoeveelheden en waarden van haar onderdelen, ook per 100 g. Je maakt ze met
*Bewaar als maaltijd* op Vandaag of onder *Log voeding → Zoek → Maaltijden*,
en past naam, onderdelen en grammen aan. Loggen maakt aparte regels in één
transactie, met bron `meal`. *Zelfde als gisteren* vult een lege maaltijd,
*Dag kopiëren* neemt de regels van een andere dag over; kopieën houden hun
bron en krijgen een nieuwe aanmaaktijd. *Zet terug* verwijdert alleen wat er
net bij kwam. Een maaltijd verwijderen raakt wat je al logde niet.

## 336. Voeding op Voortgang

Met voeding aan een sectie *Voeding* op Voortgang: de laatste 28
trainingsdagen tot en met vandaag, los van de gekozen periode. Kcal en eiwit
per dag als staafjes tegenover de huidige doelen (een stippellijn), het
gewicht als lijn met de laatste weging per trainingsdag. Dagen zonder regels
blijven leeg, geen 0; een onvolledige eiwitsom is een ondergrens. De cijfers
komen uit de DAO, niet uit de voedingsschermen.

## 337. Producten delen met een QR-code

*Delen* bij een eigen product toont een QR-code met naam, merk, barcode,
waarden per 100 g en portie: soort `FP`, versie 1, hoogstens 2 kB, kcal
verplicht en onbekende waarden leeg. Beide scanners lezen één getypeerde
uitkomst: de bestaande `FL` v1-routinecodes blijven werken, en een code in
de verkeerde scanner verwijst naar de juiste. Een gescand product vult
*Nieuw product* in; pas *Opslaan* bewaart het. Bestaat de barcode al, dan
noemt het formulier dat product. Geen internet.

**Na de code-review van Codex** (`.kantoor/reviews/voeding-3-code-review.md`,
AANPASSEN): *Overnemen* kijkt in dezelfde transactie eerst of de week al
beantwoord is, en de knoppen wachten op elkaar, zodat twee tikken geen twee
bijstellingen schrijven. De stap van 200 kcal geldt na de ondergrens en na
het afronden (afgerond naar het huidige doel toe); ligt er geen veilige
waarde binnen die stap, of zou terugvallen op onderhoud niet bij het
verbruik uitkomen, dan is er geen voorstel. Het eiwitdoel blijft bij een
bijstelling, alleen verlaagd tot 35 %. Alleen een intake die zelf doelen
schreef, zet `nutrition_intake_safe`: de coachroute niet. Voeding uitzetten
stopt ook het schrijven naar Health Connect en wist wat nog wacht. Een
schema telt als trainingsdag alleen in de weken dat het loopt, en Vandaag
rekent opnieuw als een routine of schema verandert; de koolhydraten van een
rustdag houden de breuk, alleen het scherm rondt af. *Sinds je workout*
neemt de trainingsdag van het begin van de workout; een ondergrens wordt
naar beneden afgerond, ook in het ochtendrapport. Een QR-code of formulier
met meer dan 100 g macro's per 100 g wordt geweigerd. De herinnering slaat
elke vooraf ingevulde dag over, en de instelling meldt ook een uitgezet
kanaal *Voeding*. Een dag naar zichzelf kopiëren kan niet meer.

In een tweede ronde: een afvaldoel blijft ook na de stap onder het verbruik,
anders geen voorstel; Voeding uitzetten zet in één transactie ook het
schrijven naar Health Connect uit en wist de wachtrij, en een toestemming die
daarna nog terugkomt, zet het niet meer aan, ook niet als Voeding intussen
weer aanging; en macro's die samen precies
100 g zijn, worden niet langer door een afrondingsfout geweigerd.

## 338. Het tandwiel op Vandaag opende een leeg scherm

Sinds 1.73.0 opende het tandwiel op Vandaag de instellingen van Voeding via
hun adres onder Profiel (`/profiel/instellingen/voeding`). Vandaag zelf staat
boven de tabbladen; een pagina van een tabblad erbovenop zetten bouwde de
tabbladen een tweede keer, met dezelfde sleutel, en een release-build toonde
dan een leeg scherm met de tabbalk eronder. De eigenaar vond het op zijn
gsm na 1.74.0; de tests bouwden het scherm met een eigen, eenvoudige router.
Het tandwiel opent nu `/voeding/instellingen`, op het hoogste niveau zoals de
intake; vanuit Profiel blijft het oude adres. Een test met de echte router
tikt op het tandwiel.

## 339. Een kom voor een lege dag

Een dag zonder regels op Vandaag toonde een appel uit de Material-iconen.
De eigenaar koos uit zes ontwerpen in de stijl van FitLog een kom met een
blaadje: de kom en het blad in het groen van FitLog (`successOf`), twee
sliertjes damp in de grijze randkleur van het thema, zodat ze in licht en
donker werkt. Getekend met een `CustomPainter` (`EmptyBowl`), want het
project heeft geen SVG; voor een schermlezer zegt de tekst eronder het al.

## 340. Een eigen camera voor de AI-scan

De eigenaar vond dat een maaltijd met AI te veel stappen vroeg: het tabblad
AI-scan, *Foto maken*, de camera-app van Android, de foto, bevestigen in die
app, *Schat met Gemini*, nakijken en toevoegen. Hij wilde een camera die van
FitLog zelf is, die al openstaat, en daarna alleen nog *Scan*.

- **Het tabblad AI-scan is de camera** (`PlateCameraView`), met de coach aan:
  een voorbeeld in een afgeronde kaart, vier hoeken om het bord in te zetten,
  een ontspanknop in het blauw van FitLog, links de galerij en rechts de lamp.
  Na de foto staat ze stil in beeld met *Opnieuw* en *Scan*; de camera rust
  dan. *Scan* opent de schatting, die vanzelf begint (`scan=1`), de eerste
  keer na de toestemming van 324. Nakijken en *Toevoegen* blijven: zonder dat
  je het zag, komt er niets in je logboek.
- **Het pakket `camera`** (CameraX op Android), zonder geluid. Het brengt de
  microfoon en schrijven op de opslag mee; het manifest haalt die eruit
  (`tools:node="remove"`), en een toestel zonder camera kan FitLog nog
  installeren. Het gaat niet op het internet: netwerk blijft in één bestand.
- **De foto** gaat langs dezelfde weg als uit de kiezer (`preparePhoto`):
  verkleind tot 768 pixels, zonder metadata, en het bestand van de camera
  meteen gewist. Niets vertrekt vóór *Scan*.
- **Achter een interface** (`PlateCamera`), zodat de tests een nepcamera
  gebruiken; buiten beeld laat FitLog de camera los en bij terugkomen opent
  ze opnieuw. Mag de camera niet, dan zegt het tabblad dat, met de galerij
  ernaast. Het privacybeleid zegt nu dat de foto van je bord met de camera
  van FitLog zelf gemaakt wordt.

## 341. De camera van FitLog overal

De eigenaar vond de camera van 340 goed en wou ze overal waar FitLog een
foto laat maken. Ze zit nu in `core` (`FitCamera`, `FitCameraView`,
`takeFitPhoto`) en wordt gebruikt:

- **in de AI-scan**, ingebouwd in het tabblad, zoals in 340;
- **als eigen pagina** bij *Nu een foto maken* in de coach-chat, bij een
  voortgangsfoto, bij de begin- en eindhouding van een eigen oefening, en
  bij *Foto van het etiket* (daar meteen, met de galerij in de camera zelf
  en een kader voor de voedingswaarden). Na de foto: *Opnieuw* of
  *Gebruiken*.

Wat elke plek daarna met de foto deed, blijft: verkleinen, versleuteld
bewaren of naar Gemini, en de kopie in de cache meteen gewist. Een foto die
je niet gebruikt (*Opnieuw*, of terug), wordt ook gewist. Met een camera
vooraan wissel je met één tik (handig voor een voortgangsfoto); die heeft
geen lamp. De galerij blijft het venster van Android; in de coach kan je er
nog altijd meerdere tegelijk kiezen. Het privacybeleid zegt nu dat foto's
met de camera van FitLog gemaakt worden.

## 342. Geen Dag kopiëren meer

De eigenaar vond *Dag kopiëren* in het menu van Vandaag (335) niet nodig. Het
menu met de drie puntjes is weg, en daarmee de dag die de kalender niet liet
kiezen. *Zelfde als gisteren* blijft, en ook `copyEntries` in de DAO, dat het
gebruikt; dat een dag niet naar zichzelf kopieert, blijft daar gelden.

## 343. Een training achteraf toevoegen en bewerken

Een vergeten training kon niet meer in FitLog, en van een oude kon je alleen
de naam en de waarden van een set verbeteren. De eigenaar koos uit drie
manieren voor één bewerkscherm (`docs/GESCHIEDENIS-PLAN.md`, stuk 1).

- **Eén scherm, een kopie.** De + in Geschiedenis en *Bewerken* bij een
  training openen hetzelfde `PastWorkoutScreen`. Je werkt in een kopie
  (`PastWorkout`); pas *Bewaren* schrijft, in één transactie. Terug vraagt
  eerst of je je wijzigingen weggooit. Het workoutscherm bleef zoals het
  was: dat hangt vast aan de ene lopende workout, de rusttimer en de melding.
- **Alleen wat je deed.** Een nieuwe training bewaart enkel afgevinkte sets,
  zodat een record nooit uit een plan komt. In een bestaande blijven open en
  overgeslagen sets staan: die zeggen iets.
- **De dag van toen.** Een set die je hier afvinkt, krijgt geen
  `completed_at`: niemand weet de minuut, en het record neemt dan de datum van
  de training. Verschuift een training, dan schuiven haar tijden mee en
  vervalt de gemeten hartslag, want die is van het oude tijdstip.
- **Wat volgt:** totalen, de records van de oefeningen van voor en na de
  wijziging, en *laatst gedaan* van de routine. Een routine uit een schema
  telt als gedaan, en een nieuwe training in een deload van toen telt als
  deload. Daarvoor kijkt FitLog naar elke deload, want `onAt` ziet een
  deload van vorige maand niet meer zodra er een nieuwe gepland staat.
- **Health Connect** volgt, met schrijven aan. Veranderde de tijd, dan gaat
  de oude eruit en komt de nieuwe erin, ook van langer dan een maand geleden.
  Staat de oude er na het verwijderen nog, dan komt er geen tweede, en zegt
  FitLog dat Health Connect niet bijgewerkt is.
- **Grenzen:** niet in de toekomst, 1 minuut tot 12 uur, en reps, een tijd of
  een afstand bij elke afgevinkte set. Een oude training die daar al niet aan
  voldeed (vergeten af te ronden), blijft te verbeteren zolang je dat ene niet
  aanraakt.

## 344. Vervangen begint bij dezelfde spier

*Oefening vervangen* opende de hele catalogus van 876 oefeningen. Is een
toestel bezet, dan zoek je iets voor dezelfde spier, en dat stond er nergens
bij elkaar (`docs/GESCHIEDENIS-PLAN.md`, stuk 2).

- In de workout en in een routine staat nu bovenaan **Zelfde spier**: hoogstens
  tien oefeningen met dezelfde hoofdspier. Wat er al in zit of verborgen is,
  staat er niet bij, en zonder passende oefening is er geen kop.
- **Volgorde:** in hoeveel trainingen van het afgelopen jaar je ze deed, dan
  hetzelfde materiaal, dan op naam. Alleen een training met een afgevinkte set
  telt. 77 oefeningen hebben geen materiaal: daar beslist het type, anders
  leek alles zonder materiaal op elkaar.
- Wat in het blok staat, staat niet nog eens onder *Recent gebruikt*. In *Alle
  oefeningen* blijft alles staan.
- Zoek of filter je, dan verdwijnt het blok. De lijst wacht op de
  voorstellen, zodat ze niet verspringt onder je duim; mislukt het opzoeken,
  dan kies je gewoon uit de lijst.
- Geen coach en geen lijst van alternatieven die iemand moet bijhouden: het
  werkt offline, ook voor je eigen oefeningen.

## 345. Zoeken in je geschiedenis

Een oude training vond je alleen terug via de kalender, dus als je de dag nog
wist (`docs/GESCHIEDENIS-PLAN.md`, stuk 3).

- Het vergrootglas in Geschiedenis zoekt in **al** je afgeronde trainingen, ook
  die achter *Oudere sessies tonen*: op de naam, de oefeningen, en de notities
  bij de training en bij een oefening. De nieuwste staat bovenaan.
- Zodra je typt, maakt de kalender plaats voor de resultaten. Onder een
  training staat in kleur welke oefening paste, of het stuk van de notitie rond
  je woord. Sluiten of terug brengt de kalender terug.
- **Vergeleken in Dart, niet met LIKE.** SQLite kent alleen hoofdletters van
  gewone letters: "één" vond "Eén" niet. De teksten worden één keer gelezen,
  niet bij elke letter opnieuw, en `%` en `_` zijn vanzelf gewone tekens.
- Je zoekterm is één stuk tekst: "press bench" vindt geen "Bench Press".

## 346. Een nieuwe, rustigere stijl

De app werkte, maar moest er rustiger en verzorgder uitzien. Het ontwerp met
alle schermen en maten staat in `docs/VISUELE-UPDATE-PLAN.md` en
`docs/ontwerp/`.

- **Lettertype Geist**, als bestand in de app (OFL, bij de licenties te lezen):
  de app werkt offline. Titels zijn groot en niet meer vet, en kopjes staan
  niet meer in hoofdletters.
- **De hoofdknop is een pil in de kleur van de tekst**, een stille knop een pil
  in een grijs vlak. Blauw is schaars: voortgang, getrainde dagen en kleine
  accenten. Groen is alleen voor klaar, hersteld of beter dan vroeger.
- **Kaarten hebben geen rand meer.** Een rand om een kaart zegt dus iets: een
  waarschuwing of een voorstel.
- De spierkaart heeft één kleur, sterker waar meer werk zat, in plaats van een
  kleur per spier. De kleuren van routines en supersets bleven.
- Het logo en het icoon houden hun eigen blauw (`AppColors.brand`).
- De grenzen voor leesbaarheid uit 305 bleven gelijk; de test kreeg er de
  nieuwe vlakken bij.

## 347. Start is een vast scherm

Het raster met blokken die je zelf schikt (118, 122, 219, 290) werd bijna niet
gebruikt. Start is nu voor iedereen hetzelfde: de dagen van de week, wat er
vandaag is, en een rij voor voeding, supplementen en stappen.

- **Elke rij alleen als je ze gebruikt.** De vraag *Ook op Start?* uit 318 en
  325 is weg: er valt niets meer te kiezen. De kolommen `homeLayout` en
  `nutritionHomeOffered` blijven in de database staan, zodat er geen migratie
  nodig is en oude back-ups blijven werken.
- **De dagen** tellen vanaf vier uur 's ochtends, zoals overal. Een volle
  cirkel is getraind, een open cirkel is gepland en nog te doen.
- **"Klaar voor Push"** staat er alleen als de check dat zegt. Weet hij niets,
  dan staat er gewoon *Push*.
- De lijn is de geschatte 1RM van de eerste oefening van de routine die er een
  heeft, over de laatste dertien sessies. Een routine zonder zo'n oefening
  heeft geen lijn.
- **Wat er stond, staat elders:** favorieten op Trainen, records op Profiel,
  volume en herstel op Voortgang, de coach op zijn eigen tabblad. De reeks
  weken staat op Profiel.
- Een supplement afvinken op Start kan niet meer rechtstreeks: de rij opent de
  lijst.

## 348. Eén oefening open tijdens je workout

Zes kaarten met een volle tabel onder elkaar was zoeken waar je zat.

- **Eén oefening staat open**, de andere zijn een regel met hoeveel sets en
  welk gewicht. Een tik opent een andere. Oefeningen in een superset staan
  samen open, want die wissel je af.
- **Na de laatste set gaat de volgende open.** De oefening die af is, blijft
  staan tot je aan de volgende begint: je kan nog iets verbeteren zonder dat
  de kaart onder je vinger dichtklapt.
- **Het menu van een oefening heeft twee stappen.** Vervangen, notitie,
  rusttimer, overslaan en verwijderen staan meteen; de rest onder *Meer
  opties*. Er is niets verdwenen.
- **Klaar heet nu Afronden**, omdat ook een set klaar kan zijn. *Workout
  weggooien* staat onderaan, onder de laatste oefening, ver van Afronden.
- De foto van de oefening staat niet meer in de kaart. Een tik op de naam
  toont de uitvoering nog altijd.
- De rusttimer is een balk met de tijd en *Overslaan*. Korter of langer doe je
  op het grote scherm, na een tik op de balk.
- Kolommen heten *Kg* en *Keer*, en de vorige keer staat er zonder eenheid: die
  staat al boven de kolom.

## 349. Na de training: waarop je sterker werd

- **De titel zegt op hoeveel oefeningen je sterker werd.** Een eerste keer telt
  daar niet mee: die staat bij de records als *Je eerste keer*, maar er was
  niets om te verslaan.
- **Eén regel per oefening met een record.** Eén zwaardere set verbreekt er
  vaak vier tegelijk (gewicht, 1RM, volume, reps). Het gewicht gaat voor, dan
  afstand, tijd, 1RM, reps en volume.
- **De vorige beste komt uit de sets zelf** (`RecordsDao.beatenRecords`): de
  tabel met records bewaart alleen de beste van nu.
- **Hoe zwaar het was is een schuifbalk** met vijf standen. Het antwoord weer
  leegmaken kan niet meer; niets invullen en *Normaal* tellen hetzelfde mee.
- Bij *Getrainde spieren* staan alleen sets die meetellen, geen warming-up.
  Hulpspieren staan er in één regel onder.
- Herstel is één zin met de spieren die het langst duren; een tik toont ze
  allemaal. Notitie is een rij die je opent.

## 350. Voortgang en Trainen: rijen in plaats van tegels

- **Voortgang begint met een zin**: op hoeveel van je hoofdoefeningen je
  sterker werd. *Staat stil* komt na die oefeningen, niet meer bovenaan: eerst
  hoe het gaat, dan wat aandacht vraagt.
- **Wat de balken tonen kies je in een menu** achter *Volume per week*. Drie
  tegels die ook knoppen waren, vielen niet op als keuze.
- **De felle balk is de week van nu**, de vorige zijn stiller. Vroeger was het
  omgekeerd, en las een halve week als een dip.
- **Een geschatte 1RM staat overal op een hele kilo**, ook op de pagina van de
  oefening. *Laatste* is daar het grote getal; *Beste* en *Keer gedaan* zijn
  rijen eronder.
- **Trainen heeft geen zwevende knop meer.** Een nieuwe routine of een nieuw
  schema is het plusje rechtsboven. *Workouts* en *Schema's* zijn woorden onder
  de titel in plaats van twee icoontjes die je moest leren.
- **Een routine is één rij**: wanneer en hoeveel oefeningen. De duur staat bij
  die van vandaag, de spiergroepen als je zoekt en verder op haar pagina. De
  ster zet je op die pagina; in de lijst zie je ze alleen.
- **De weken van een schema zijn balkjes**, geen ring: je ziet waar de deload
  valt. De sessie van nu heeft *Start* in haar rij; *Lichter* en de oefeningen
  zie je na een tik.

## 351. Voeding, Profiel en instellingen: kaarten met rijen

- **Voeding begint met één getal**: wat je nog mag eten. De drie ringen zijn
  drie balkjes, in één kleur: welke macro het is, zegt het woord ernaast.
  Percentages en *over* zijn weg; *105 / 160* zegt hetzelfde. Een waarde die
  niet volledig is, houdt haar *≥*.
- **Geen zwevende knop meer**: *Voeding toevoegen* staat onder de maaltijden.
  Een regel in een maaltijd is een naam en de kcal; de hoeveelheid zie je na
  een tik. Water staat onder de maaltijden.
- **Profiel begint met wat je deed**, niet met een letter in een cirkel.
  *Meer van jou* toont bij elke rij hoe het ervoor staat. Mijlpalen staan
  onderaan.
- **Instellingen zijn kaarten per groep** (`SettingsList`): een kop op de
  pagina begint een nieuwe kaart, zodat een scherm een platte lijst blijft.
- **Kiezen uit een vaste rij** (`PickRow`) is een pil met een lijst erachter:
  rusttijd, opwarmsets, stang, vergrendelen en de getallen van de deload. Voor
  rusttijd en stang staat er onderaan een weg naar het toetsenbord. Twee of
  drie keuzes blijven naast elkaar staan.
- Schuifbalken tonen geen puntjes meer per stap: het getal erboven zegt waar
  je staat.

## 352. De coach: een gesprek in plaats van twee kolommen ballonnen

- **Alleen jouw vraag staat in een ballon.** Het antwoord is tekst op de
  pagina, over de volle breedte: het is het langste stuk en moet gewoon lezen.
  Een voorstel blijft een kaart, met de oefeningen als rijen.
- **De naam van het gesprek staat bovenaan**, met ⋮ ernaast voor wat je er in
  het paneel ook mee doet. Bij het gesprek van een schema blijft daar de knop
  van het schema staan.
- **Een leeg gesprek begint met de vragen voor jou**, in één kaart, elk met
  waarom ze er staat.
- **Het paneel heeft één soort rij** (`DrawerRow`), voor gesprekken, mappen en
  schema's.
- **De instellingen beginnen met of de coach aan staat.** Tokens en hoe de
  balk telt staan achter een tik op *Vragen*; wat er naar Google gaat achter
  een rij, met de links. Het blijft er staan, het staat alleen niet meer
  tussen de schakelaars. Bij het aanzetten staat het wel in beeld, vóór je een
  sleutel haalt.
- **De knop van een stap** staat bij het aanzetten altijd onderaan het scherm.
- **Geen " · " meer in de app**: een komma of een rij leest rustiger.
  De melding van een lopende workout houdt haar puntjes; die is van Android.

## 353. De rest van de schermen: één vorm voor wat op elkaar lijkt

- **Stappen zien er overal hetzelfde uit** (`StepPage`): de eerste start, het
  aanzetten van de coach en het instellen van je voeding tonen met streepjes
  waar je bent, en de knop staat onderaan het scherm. Bij de eerste start
  tellen alleen de stappen die je echt krijgt: zonder pincode zijn het er
  minder.
- **Zwevende knoppen zijn er alleen nog op de pagina van een oefening**
  (*PR-poging*). Een foto of een supplement toevoegen is het plusje
  rechtsboven. *Start workout* staat vast onderaan een routine
  (`BottomButtons`), zodat ze nooit over een set heen ligt.
- **Kiezen uit een paar dingen met uitleg** is één kaart met rijen en een
  vinkje, geen kaart per keuze met een gekleurde rand.
- **Een record is een getal, geen oranje getal.** Bij een lijst met alleen
  records zegt de kleur niets meer.
- **Het jaar staat alleen bij een datum van een ander jaar**, in de
  geschiedenis en bij je records.
- **De gekozen dag in de kalender van Voeding is blauw**; groen blijft voor wat
  gedaan is.
- **Titels bovenaan zijn kort** (*Foto's*, *Records*, *Routine*): bij grote
  letters werden de lange afgekapt.

## 354. Een eigen kleur voor een workout, uit een kleurenwiel

- **De acht vaste kleuren blijven**, en het laatste bolletje is een wiel.
  Vast blijft de snelle weg; het wiel is voor wie iets anders wil.
- **Eén kolom voor beide.** `routines.color_index` bewaart een plaats in de
  lijst of, voor een eigen kleur, haar volle ARGB-waarde. Die twee kunnen niet
  door elkaar lopen: een dekkende kleur is altijd veel groter dan een plaats in
  een lijst. Zo is er geen nieuwe databaseversie nodig, en gaan de back-up en
  het delen via QR vanzelf mee.
- **De helderheid begint bij 30%.** Lager is bijna zwart, en dan zegt een kleur
  niets meer. Een bolletje dat te dicht bij de achtergrond ligt, krijgt een
  dunne rand. Tekst staat nooit in de gekozen kleur.

## 355. Een workout maken en bekijken: dicht tot je tikt

- **Bij het bewerken staat één oefening open**, de rest is een regel met een
  samenvatting. Met zes oefeningen open was het scherm meters lang.
- **De pagina van een workout begint met alles dicht**: daar kijk je welke
  oefeningen erin zitten; de sets zijn een tik verder.
- **Slepen houdt een kaart recht**, zonder blauwe rand: een zachte schaduw, en
  een rustig vlak waar ze landt. Overal waar je in de app sleept.
- **Een zoekveld heeft geen rand meer.** Een gevuld veld met een vergrootglas
  en een woord erin is herkenbaar genoeg; de rand haalde overal de aandacht.
  Het is de enige uitzondering op de 3:1 voor randen (305).
- **De camera is in beide thema's donker.** Rond een beeld is licht storend.

## 356. Voortgang: elk scherm begint met wat het zegt

- **Week, maand, herstel en de weekschermen openen met één zin**, dan de
  cijfers, dan de rest.
- **De kalender kleurt een dag in de kleur van de workout**, niet meer lichter
  of donkerder naar volume. Wat je deed zegt meer dan hoe zwaar de som was, en
  het volume staat in de lijst eronder.
- **Een groot totaal staat in ton.** 38,2 ton lees je; 38.240 kg niet.
- **Een record is de set zelf**, met je vorige beste erbij.
- **Slaapfasen zijn tinten van één blauw**, met de duur erbij in woorden. Vier
  kleuren maakten van een nacht een legende.
- **Op Gezondheid staan de grafieken van dertig dagen achter een tik**, en ook
  de uitleg. De hartslag per training staat achter *Hartslag tijdens
  trainingen*: hetzelfde scherm als voor de weken ervoor, niet twee keer
  dezelfde lijst.

## 357. Gewicht en maten, en foto's

- **Lichaamsmetingen heet nu Gewicht en maten**, zoals de rij die je er brengt.
- **Tien lijntjes naar een figuur zijn weg.** De maten staan links en rechts op
  de hoogte van het lichaamsdeel, met hun hele naam: *Arm links*, niet *Arm L*.
- **Een maand met één dag foto's zegt die dag naast de maand**; zijn er meer,
  dan heeft elke dag haar regel.
- **Vergelijken begint met een knop met woorden**, onderaan. Het pictogram
  bovenaan zei niet wat het deed. Hetzelfde voor *Naast elkaar* en *Over
  elkaar*.

## 358. Meldingen: één balk, en een fout staat bij het veld

- **Alle meldingen lopen via één bouwsteen** (`messages.dart`), in de vorm van
  de rustbalk. Vijf soorten: weggehaald, gelukt, goed om te weten, mislukt en
  record. Het teken zegt welke het is, niet alleen de kleur.
- **Terughalen heet overal *Zet terug***, met een ring die vijf seconden
  aftelt. Met een schermlezer aan blijft de melding staan tot je iets doet. De
  kaarten in de chat houden *Ongedaan maken*: dat is geen melding.
- **De foutcode staat als tweede regel onder de zin**, niet meer erin. Alleen
  waar het zin heeft staat er *Opnieuw*, en dan blijft de melding staan. Zonder
  *Opnieuw* gaat ze na zes seconden weg.
- **Bij een record staat welke oefening en wat je deed**, niet meer de lijst
  van soorten records.
- **Een fout in wat je invult staat bij dat veld**, en een venster blijft dan
  open. Vroeger was je je tekst kwijt. Een fout over meer velden samen blijft
  een melding.

## 359. Vragen komen van onderaan, en weggooien zit onder Afronden

- **Elke ja-neevraag is een venster onderaan met knoppen in volle zin**
  (`ask_sheet.dart`). Is de uitleg lang, dan schuift de tekst en blijven de
  knoppen in beeld. Vensters waarin je typt, een code scant of je herstelzin
  leest, blijven gewone dialoogvensters.
- ***Workout weggooien* onderaan de training is weg.** Is er niets afgevinkt,
  dan vraagt *Afronden* of je wil stoppen zonder te bewaren. Een training
  waarin je al iets deed, rond je af en verwijder je in de geschiedenis.
  Zo kan een foute tik geen gedane sets kosten.

## 360. Toevoegen is de laatste rij van de lijst

- **Geen stippellijn meer** maar een rond plusje op de lijn van de grepen en de
  tekst op de lijn van de namen (`add_row.dart`). Hetzelfde tijdens een
  training, bij een workout en bij een training van vroeger.

## 361. Verslepen: alles klapt samen dicht, van bovenaan

- **De lege ruimte boven de lijst is weg.** Die hield de kaart onder je vinger
  (de open oefening erboven klapte dicht), maar liet een half leeg scherm. Nu
  klapt en schuift alles samen naar boven in 220 ms, en gaat het bij het
  loslaten in dezelfde tijd weer open, op de plaats waar je was.
- **De kaart volgt je vinger vanaf haar nieuwe plaats.** Is er onder je vinger
  te weinig scherm voor de laatste plaats, dan beweegt de kaart sneller dan je
  vinger.
- **Een lijst langer dan het scherm** begint bovenaan als de kaart dan in beeld
  blijft, anders zo hoog als kan.
- Met *minder beweging* gebeurt het meteen.

## 362. De balk van een lopende training zweeft los

- **De pagina loopt door achter de balk.** Ze stond in een strook met de
  achtergrond van het menu; het leek of het menu omhoog was gekomen. De lijn
  boven het menu staat nu weer vlak boven het menu.
- **Elk scherm schuift ver genoeg door** om de laatste regel boven de balk te
  zetten.
- **Een venster van onderaan komt over het hele scherm**, ook over het menu.
  Anders zweefde de balk over het venster.

## 363. Terwijl een pagina schuift, wordt er niets gebouwd

Aanleiding: een training openen, sluiten en afronden haperde.

- **De lijst met oefeningen wacht nu echt tot de pagina er is.** Dat was de
  bedoeling van 113, maar het werkte niet meer zodra de training al bekend
  was, zoals altijd in de app. Flutter legt een nieuwe pagina eerst één beeld
  lang onzichtbaar klaar en zegt dan dat ze al is aangekomen. De lijst werd
  dus toch in het eerste beeld gebouwd, en nog eens toen de vorige sessie
  geladen was. De test miste het: daar kwam de training pas later binnen.
- **Bij het starten tekenen de tabbladen eerst de nieuwe training**, en pas
  daarna komt de pagina omhoog. Hoogstens 0,3 s, meestal een paar beelden.
- **De zwevende balk komt en gaat buiten de beweging.** De ruimte die hij
  onderaan vraagt, laat alle tabbladen opnieuw opmaken. Bij het beëindigen is
  de balk meteen weg, maar zijn ruimte pas een halve seconde later.
- **Het menu onderaan wordt niet opnieuw gebouwd** als er een pagina over de
  schil komt of gaat.

## 364. Het thema wordt één keer gemaakt, en een bedekt tabblad staat stil

Aanleiding: na 363 haperde een training starten en weggooien nog altijd.
Gemeten op een testtoestel: elk beeld van de beweging kostte 10 tot 30 ms, en
in elk van die beelden werden alle tabbladen herbouwd.

- **De hoofdoorzaak was het thema.** `AppTheme.dark` maakte bij elke vraag een
  nieuw thema, en twee thema's zijn voor Flutter nooit gelijk. De wortel van
  de app bouwt opnieuw zodra er een training begint of verdwijnt. Flutter
  liet dan de hele app 200 ms lang overvloeien naar precies hetzelfde thema.
  Licht en donker worden nu elk één keer gemaakt.
- **Een tabblad staat stil zolang er een pagina overheen beweegt.** Een
  bedekt tabblad staat op pauze: zijn animaties lopen niet, en Riverpod houdt
  dan ook tegen waar het naar kijkt. In het eerste beeld waarin een pagina
  wegzakte, ging alles tegelijk weer aan. Nu duurt de pauze tot de pagina weg
  is. Tijdens het zakken zie je het tabblad dus kort zoals het was.
- **De balk van de lopende training valt daarbuiten**: die moet meteen
  kloppen.
- De telling op de pc miste het thema, omdat ze de pagina's zonder de wortel
  van de app neerzette. Wie dit nog eens meet, begint bij `FitLogApp`.

## 365. De uitkomst van een recordpoging hoort bij de set

Aanleiding: een poging mislukte, werd afgevinkt omdat ze gedaan was, en
FitLog noteerde een record. *Poging niet gelukt* in het menu veranderde
alleen het etiket van de oefening. De set voor reps erna moest in de poging.

- **Afvinken bestaat niet meer voor een poging.** Er staan twee knoppen,
  *Niet gehaald* en *Gehaald*. Het antwoord staat bij de set
  (`is_attempt`, `is_missed`), niet meer bij de oefening. Zo kan een oefening
  meer pogingen hebben, elk met een eigen gewicht, naast gewone sets.
- **Niet gehaald is gedaan, maar telt niet als prestatie**: geen record,
  volume, geschat maximum of *Vorige*. De rusttijd begint wel, het herstel
  telt ze als zwaar, en de teller bovenaan telt ze als gedaan. Een training
  met alleen een gemiste poging wordt bewaard.
- **Wijzigen kan altijd**, tijdens de training en in de geschiedenis. Records
  en volume worden dan opnieuw berekend. Het tijdstip van de poging blijft.
- **Na een poging kies je**: nog een poging of sets voor reps. Na gehaald
  ligt er een voorstel klaar, na gemist kies je zelf het gewicht. Daarom
  verdwijnt de instelling *Extra pogingen bij succes*.
- **Vorige keer kijkt over pogingen heen.** Een sessie met alleen een poging
  is geen vorige keer om sets naast te leggen. Een routine die je van een
  training maakt, neemt de poging niet over.
- **Omzetten houdt wat je afvinkte** (vervangt 281). De ladder komt erachter.
  Dat kan nu, omdat een gewone set nooit meer als poging telt.
- **Oude trainingen (schema 71).** In een oefening die een poging was, worden
  de sets van één herhaling pogingen. Stond ze op niet gelukt, dan wordt de
  zwaarste daarvan gemist, als ze minstens 97% van het doel was: anders is
  het de lichtere single die FitLog toen achteraf voorstelde, en die lukte.
  Waar *gelukt* staat maar het niet zo was, is dat niet te zien. Dat
  verbeter je in de geschiedenis.
- De oude kolommen (`is_pr_attempt`, `pr_target_weight_kg`, `pr_result`)
  blijven staan en worden niet meer gelezen of geschreven.

## 366. Elke paginatitel even groot, en getrainde dagen in het lichte blauw

Aanleiding: op de telefoon had elk tabblad een titel van een andere grootte.
Op Start was dat 38 met een groet van 20, in Chat 16, op de andere drie 30.

- **Alle grote titels zijn nu 30, zoals *Trainen***: de vijf tabbladen, de
  naam van een routine en het scherm na een training. Android vergroot een
  titel in een balk hoogstens 1,34 keer; een titel op de pagina zelf stopt
  nu op hetzelfde punt.
- **Op Start is *Klaar voor Push* de titel.** De groet erboven is een rustige
  regel geworden. Even groot zouden het twee titels zijn, en met grote
  letters past een groet met een naam niet op één regel.
- **In Chat staat altijd *Coach***, met de naam van het gesprek er klein
  onder. *Vraag je coach* in een leeg gesprek is daarom een maat kleiner.
- **Pagina's met een pijl terug houden hun kleinere titel (22)**, onderling
  gelijk: naast de knoppen is er geen plaats voor lange namen. Een lopende
  training houdt om die reden ook haar eigen maat (24).
- **Een dag waarop je trainde is lichtblauw in de donkere modus**, met een
  donker cijfer: hetzelfde blauw als de lijn eronder. Het volle blauw van het
  logo stond daar als enige op de pagina. In de lichte modus is het het
  gewone accentblauw met een wit cijfer.

## 367. Een keuze schuift, en de pagina eronder flikkert niet

Aanleiding: op Voortgang van *3 maanden* naar *4 weken* sprong de pil, en
daarna viel de hele pagina even weg.

- **Eén pil die schuift.** Elke optie tekende haar eigen pil, dus er was
  niets dat kon bewegen. Nu is er één, in alle keuzebalken van de app. Je
  kan ze ook slepen; pas als je loslaat is er gekozen, zodat niet elke optie
  onderweg wordt uitgerekend.
- **De oude inhoud blijft staan tot de nieuwe er is** (`Settled`). Een andere
  periode is een andere vraag aan de databank, en zolang die liep was er
  niets om te tonen. De delen van een pagina wisselen nu samen.
- **Geen overvloeien.** Twee halfdoorzichtige pagina's over elkaar worden
  halverwege lichter, en dat is ook een flits. Balken en lijnen schuiven naar
  hun nieuwe waarde, en een blok groeit of krimpt naar zijn nieuwe hoogte.
- **Overal waar hetzelfde gebeurde**: de weken van slaap, stappen, hartslag,
  rapporten en het weekoverzicht, het maandoverzicht, de dagen bij Voeding,
  de kalender en de lijst in Geschiedenis, de filters bij Records en de weken
  van een schema. Een oefening zoeken toonde bij elke letter een laadcirkel;
  de lijst blijft nu staan.
- **De kalender bij Voeding is altijd zes weken hoog**, zodat de pijltjes
  onder je vinger blijven.
- Met minder beweging in Android staat alles er meteen.

## 368. Acht verbeteringen: berekeningen die klopten voor een stang, en één kalender

Aanleiding: een nazicht van de hele app op rekenwerk, gebruik en uitzicht.

- **De warming-up rekent alleen bij een stang met schijven.** Dumbbells van
  14 kg gaven vier sets met 20 kg. Voor alles zonder stang gaat hij nu in
  jouw eigen stappen omlaag vanaf je werkgewicht: 6, 8 en 12 kg. Hetzelfde
  gewicht staat er nooit twee keer in, en nooit het werkgewicht zelf. Een
  PR-poging doet hetzelfde: zonder stang vallen *Stang en schijven* weg op het
  instelscherm, en het voorstel na een gelukte poging is één eigen stap.
- **Extra gewicht bij lichaamsgewicht telt.** De hint verhoogt dan het
  gewicht, zoals bij een stang. Voortgang en *staat stil* rekenen met een
  geschatte 1RM waar je lichaam in zit, zodra je laatste keer met extra
  gewicht was. Zonder extra gewicht blijven het herhalingen, en een keer met
  gewicht is dan geen stap achteruit. Er wordt met je gewicht van nu
  gerekend voor alle keren: afvallen is geen kracht verliezen. De grafiek van
  zo'n oefening doet hetzelfde. **Records blijven over het extra gewicht
  alleen gaan.**
- **Links en rechts zijn samen één set per spiergroep.** Drie sets per arm
  telden als zes. Volume en het totaal aantal sets blijven zoals in 49.
- **Records op *Hoogste waarde* staan per soort**, met een kop. Kilo's,
  herhalingen, seconden en meters stonden door elkaar.
- **Een training voor vier uur 's nachts hoort overal bij de dag ervoor**
  (93, 282): de reeks, de grafieken, de geschiedenis met haar kalender, het
  week- en maandoverzicht, en wat de coach opzoekt. Slaap, stappen en hartslag
  volgen de kalender, zoals het horloge, en de weken van een schema ook. Op de
  pagina van de training zelf staat het echte uur.
- **Bij Voeding staan pijltjes naast de dag.** Gisteren was drie tikken ver.
- **Vegen gaat ook tussen weken en maanden**: naar rechts voor de vorige,
  naar links voor de volgende. De pijltjes blijven. Bij Voeding veeg je niet
  tussen dagen: daar veeg je een product weg, en dat zou te snel misgaan.
- **Eén kalender** (`MonthCalendar`) voor Voeding en Geschiedenis. Een dag
  met iets erop is gevuld, vandaag heeft een streepje. Bij Voeding opent een
  tik de dag meteen; *Bevestigen* is weg (vervangt dat deel van 328).

## 369. Rust na de tweede arm, en een training opnieuw doen met één arm

Aanleiding: een nazicht van de hele app op fouten.

- **Een training opnieuw doen houdt *één arm per keer* aan.** Drie sets per
  arm kwamen terug als zes sets met twee handen. Een routine begint nog altijd
  met twee handen (49).
- **Bewaar je zo'n training als routine, dan zijn links en rechts één set**,
  zonder gewicht: wat één arm tilt, is geen doel voor twee (51).
- **De rust begint na de tweede arm.** Tussen links en rechts ga je door,
  zoals tussen twee oefeningen van een superset.
- **Een superset met ongelijke aantallen rust ook aan het einde.** De rust
  begon alleen na de laatste oefening van de groep. Had de eerste een set
  meer, dan kwam er na die set geen rust. Nu telt wat er nog open staat, en
  het rustscherm noemt de oefening die echt volgt.
- **Een nieuw record in een lopende training is meteen te zien**, en niet pas
  als je het scherm opnieuw opent. Een gemiste poging blijft bewaard in een
  training die je achteraf toevoegt.

## 370. Een doel per oefening (schema 72)

- Onder *Records* van een oefening stel je een gewicht in waar je naartoe
  werkt. Er staat hoeveel er nog bij moet, en of je geschatte 1RM het al
  haalt. Bij *Hoofdoefeningen* op Voortgang staat het klein onder de naam.
- **Gehaald is het pas als je het tilde**, niet als de schatting het zegt.
- Het is één gewicht, zonder datum en zonder melding: rustig, en je past het
  aan met een tik. Leeg laten haalt het weg.
- Niet bij *Geassisteerd*: daar is minder gewicht juist vooruitgang. En pas na
  je eerste record, want zonder is er niets om van te vertrekken.
- `exercises.goal_kg`, leeg voor wie bijwerkt. De catalogus schrijft het nooit.

## 371. Kleine dingen die niet klopten

- **Na middernacht was een training een dag te oud.** 368 telt een training
  voor vier uur bij de dag ervoor, maar *vandaag* zelf bleef de kalender
  volgen: om één uur 's nachts heette de training van die avond *Gisteren*.
  `Formatters.trainedDay` rekent allebei op dezelfde manier.
- **Een geschatte 1RM staat ook bij Records op een hele kilo**, zoals al
  beslist was. Daar stond nog 107,25 kg.
- **Titels naast een knop worden kleiner in plaats van afgekapt**: *Nieuw
  supplement*, *Training bewerken*, *Eigen oefening*, *Weergave en eenheden*.
- **Cijfers naast elkaar zijn even groot.** Met grote letters kromp alleen het
  langste.
- **Een waarde in een rij breekt niet meer midden in een woord**, en op
  Profiel heet de rij *Records*, zoals het scherm erachter.

## 372. Katrollen: wat op het toestel staat, en wat je trekt (schema 73)

Op de ene kabel staat 90 kg en op de andere 45 kg terwijl het even zwaar
trekt. Bij een katrol van 2:1 voel je de helft van wat er op het toestel staat.

- **`weight_kg` blijft het gewicht dat je echt trekt.** De verhouding staat
  bij de oefening in die training (`workout_exercises.pulley`) en dient alleen
  om te tonen en te typen: `Formatters.onPulley`. Records, volume, 1RM,
  grafieken en het doel hoefden dus niets te leren, en tonen wat telt. Waar je
  bij het toestel staat (training, melding, routine, geschiedenis) lees je het
  getal van het toestel.
- **De oefening onthoudt je laatste keuze** (`exercises.pulley`). Een routine
  toont haar gewichten voor dat toestel.
- **De eerste keer vraagt FitLog of het ook voor vroeger geldt.** Bij *Ja*
  houden alle vorige trainingen, routines, bewaarde versies en het doel hun
  getal en telt dat anders mee. Bij *Nee*, of als je de vraag wegveegt,
  verandert er van vroeger niets. Kies je daarna een ander toestel, dan is dat
  een ander toestel en geen verbetering: dan komt de vraag niet meer. In de
  instellingen komt ze wel, want daar verbeter je.
- **Wisselen tijdens een training**: een afgevinkte set houdt het getal dat je
  typte, een open set blijft even zwaar.
- **Eén oude training verbeteren** kan via *Training bewerken*, met dezelfde
  regel. Dat verandert je gewone keuze niet.
- **De standaard geldt alleen voor een oefening die helemaal nieuw is**: nooit
  gedaan en in geen enkele routine. Anders zou een gewicht dat er al staat
  ineens iets anders betekenen.
- **Een elastiek hoort niet bij de kabels**, ook al zet de catalogus het daar.
  Machines staan uit: daar is een katrol zeldzamer en meestal niet te zien.
- **De stap is die van het toestel**: geleerd uit trainingen met dezelfde
  verhouding, en gedeeld door de katrol.
- De verhouding ligt tussen 0,25 en 10. Wrijving telt niet mee.
- De coach krijgt het gewicht dat telt, met bij die oefening de uitleg dat het
  toestel iets anders zegt. Niet in de vaste tekst: die gaat met elke vraag mee. De CSV heeft een kolom `katrol`.

## 373. Je toestellen per oefening (schema 74)

In een zaal staat dezelfde oefening op meerdere toestellen, elk met een eigen
katrol en een eigen stand. Een toestel heeft nu een naam (`exercise_machines`),
met hoe je het instelt en de katrol. Alleen de naam moet.

- **Wie niets bewaart, merkt niets.** Zonder toestellen blijft de regel van de
  katrol staan, met *Nieuw toestel* bij in de keuze. Zonder die regel staat
  *Toestel kiezen* onder het menu van de oefening.
- **Kies je een toestel, dan krijgen de open sets het gewicht van de laatste
  keer daar.** Hetzelfde getal voelt op een ander toestel anders, ook bij
  dezelfde katrol. *Vorige* en het voorstel gaan ook naar die keer. Was je er
  nog nooit, dan blijven ze even zwaar en komt *Vorige* van je laatste
  training. Afgevinkte sets en lege vakjes blijven zoals ze zijn. In een
  deload blijven de lichtere gewichten staan.
- **Records, volume, grafieken en het doel blijven van de oefening.** Per
  toestel zouden het er te veel worden om nog iets te zeggen.
- **De katrol van een toestel wijzigen is een verbetering**: het is hetzelfde
  toestel, beter beschreven. Deed je er al trainingen op, dan vraagt FitLog of
  die ook meegaan, en alleen die.
- **Verwijderen haalt het uit de keuze** (`is_archived`). Oude trainingen
  houden de naam en de katrol, een lopende gaat verder zonder toestel.
- **Een toestel hoort bij een oefening.** Een kabel waar je er drie op doet,
  bewaar je dus drie keer: de stand en het gewicht verschillen toch.
- **Bij een machine zonder katrol staat er niets over een katrol**, alleen hoe
  je ze instelt.
- **Bij *Training bewerken* kun je kiezen en toevoegen, niet wijzigen.** Een
  andere katrol zou de training aanpassen die je net openhebt. Wat je er
  kiest, wordt ook niet je gewone toestel.
- `exercises.machine_id` is het laatste toestel. Geen verwijzing in de
  database, want het toestel wijst al naar de oefening.
- De coach krijgt de naam bij de feiten, de CSV een kolom `toestel`.

## 374. Eén overzicht voor week, maand en jaar (schema 75)

Er kwam een jaaroverzicht bij. Een derde regel onder *Meer* zou te veel zijn,
dus staan week, maand en jaar nu op één pagina, *Overzicht*, met de schuifbalk
van Voortgang erboven. Geen uitklaplijst: alle keuzes zijn te zien en wisselen
is één tik. De adressen `/week` en `/maand` blijven bestaan, `/jaar` komt erbij.

- **Je blijft waar je was.** Ga je van de maand naar het jaar en terug, dan
  staat de maand nog open die je bekeek. Wat je niet opent, wordt niet
  uitgerekend.
- **Een jaar dat nog loopt wordt niet naast een heel jaar gelegd**, zoals bij
  de maand. Er staat alleen hoeveel het er vorig jaar waren.
- **Ook niet naast het jaar waarin je begon**, tenzij je in januari begon. "112
  meer dan in 2025" zegt niets als 2025 pas in oktober begon. De coach krijgt
  dat jaar dan ook niet als vergelijking.
- **Een bolletje is een trainingsdag, het getal rechts is het aantal
  trainingen.** Twee op een dag is dus één bolletje en telt als twee. Dagen en
  maanden die nog moeten komen, staan er niet.
- **Alles gaat per trainingsdag**: een training na middernacht op oudejaar
  hoort bij het oude jaar.
- *Sterker geworden* leest dezelfde lijn als Voortgang (`mainLiftsOf`): het
  beste van de eerste twee trainingen tegenover het beste van de laatste twee.
  Ging er niets vooruit, dan heet het gewoon *Hoofdoefeningen*.
- **De coach schrijft over het jaar op 1 januari om 9 uur, en staat uit tot je
  hem aanzet**, zoals bij de maand. Uitproberen kan alleen op een jaar dat om
  is: een antwoord over een lopend jaar zou de plaats innemen van het echte.
- **Start wijst van 1 tot en met 14 januari naar het jaar dat om is**, tot je
  het opende (`app_settings.year_seen`).

## 375. Stilstand eerlijker herkennen, met één voorstel (schema 76)

Bouwt voort op 173. FitLog sloeg soms onterecht alarm en zei niet wat je eraan
kon doen. Het voorstel komt uit je eigen cijfers: geen coach, geen internet.
Ook nieuw tegenover 173: je kunt een oefening laten zwijgen.

**Wat anders geteld wordt**

- **Na een deload begint het tellen opnieuw** (vanaf drie dagen deload). Eerst
  was de eerste gewone training er weer een zonder vooruitgang, en stond het
  voorstel voor een deload er meteen terug. Hetzelfde na een stap terug die je
  zelf koos.
- **Meer herhalingen over evenveel sets op hetzelfde gewicht is vooruitgang**,
  vanaf 3%: van 8, 5, 4 naar 8, 8, 8. Een set erbij is meer werk, geen betere
  set, en telt niet.
- **Elk toestel apart**: alleen het toestel waarop je de oefening de laatste
  vier weken het vaakst deed. Een naam geven aan het enige toestel waar je
  altijd op zat, begint niets opnieuw.
- **Zakken is iets anders dan stilstaan**: de middelste van de laatste drie
  keren en de laatste zelf liggen meer dan 5% onder het beste. Zwaarder voor
  minder herhalingen is geen zakken.

**Het voorstel** (`stall_advice.dart`). Altijd één, de eerste die past: zakken
(zo'n 10% lichter en weer opbouwen), de helft van de keren niet hersteld (een dag
meer rust), minder sets dan ervoor (een set meer), een halfuur minder slaap,
altijd 6 of meer herhalingen (minder, met meer gewicht), en anders even lichter.
Gewichten liggen hele stappen van je laatste gewicht, zodat ze bestaan.

- **Bij rust en slaap staat geen knop**: dat kan FitLog niet klaarzetten.
- **Een gekozen voorstel loopt drie weken** (`stall_steps`) en staat klaar in
  elke gewone training. Hielp het niet, dan komt het volgende dat past. Hielp
  het wel, dan zegt de kaart dat nog twee weken, of tot je hem sluit.
- **Een set meer blijft één set meer.** Hoeveel het er worden, ligt vast van de
  eerste keer; anders kwam er elke training een bij.
- **Lichter gaat van daar weer omhoog**: haal je alles, dan een stap zwaarder.
- **Niet vandaag** zet terug wat er stond, behalve wat je al afvinkte. Wat werd
  klaargezet staat bij de oefening van die training
  (`workout_exercises.stall_step`).
- **Niet klaargezet** in een deload, bij een PR-poging, bij één arm tegelijk, en
  een gewicht niet op een ander toestel dan waar het voor bedoeld was.
- **Dit is bewust** (`exercises.stall_muted`) haalt de oefening uit de lijst, en
  ze telt niet mee voor het voorstel van een deload. De coach krijgt te horen
  dat hij er niet over begint.
- Onder *Vraagt aandacht* staat alleen wat nog niets kreeg. Kies je een
  voorstel, dan gaat ze uit de lijst.
- **In het weekoverzicht is opnieuw beginnen tellen geen vooruitgang**: na een
  deload staat een oefening niet bij wat weer vooruitgaat.

Niet gedaan: een tikfout die maanden blijft tellen, en sets van meer dan 12
herhalingen, waar de geschatte 1RM niet betrouwbaar is.

## 376. Wat open- of weggaat, doet dat zichtbaar

- **Haal je een oefening naar voren, dan gaat die open** en de andere dicht.
  De regel: van de oefeningen met nog sets te doen die voor de open oefening
  kwamen te staan, opent de eerste. Schuif je de open oefening zelf naar
  onder, dan opent dus de volgende. Wisselen onder de open oefening verandert
  niets, en een afgewerkte oefening gaat niet vanzelf weer open.
- **De ene klapt dicht even snel als de andere opengaat** (`FoldingCard`), in
  de tijd van het verslepen. Wat je aantikt blijft staan waar het stond, zolang
  er erboven nog lijst is om mee te geven.
- **Een melding zakt en vervaagt in dezelfde tijd als ze binnenkomt.** De balk
  van Flutter vervaagt in een vijfde daarvan, en leek gewoon weg.
- **De samenvatting is een kolom, geen lijst**, zoals Voortgang, Start en
  Herstel. Een kaart van de coach blijft in elke lijst bestaan als ze uit beeld
  scrolt. Opnieuw gemaakt is ze leeg tot het antwoord geladen is, en dan sprong
  de pagina bij het terugscrollen.

## 377. De training van vandaag op het startscherm

Een tweede widget naast die van de supplementen (319): wat er vandaag staat, en
een knop die het begint.

- **De app bedenkt de woorden, de widget toont ze.** FitLog geeft een plan door
  voor vandaag en de zeven dagen erna, en apart voor een lopende training
  (`today_widget_plan.dart`). De widget opent het logboek nooit. Is het plan te
  oud, dan vraagt hij om FitLog te openen.
- **Met een pincode staat er geen naam in dat plan**, niet van een training en
  niet van een oefening. Zet je een pincode aan, dan gaan de namen er meteen af.
- **Zonder pincode staan die namen buiten de versleutelde databank**, in de
  eigen map van FitLog op het toestel, zoals al bij de snelkoppelingen. Het
  startscherm toont ze toch. *Alles wissen* haalt ze weg.
- **Elke wijziging in het logboek telt**: de widget volgt de tabellen zelf, met
  0,4 seconde ertussen, en krijgt hetzelfde plan nooit twee keer.
- **Start gaat langs de weg van een snelkoppeling**: eerst ontgrendelen, en een
  lopende training wordt geopend in plaats van er een tweede te beginnen.
- **Opnieuw openen via de recente apps begint niets.** Android geeft dan de oude
  tik nog eens door; `FitLogActivity` gooit die weg.
- **Kies gaat niet over een open pagina heen**: dat kan een half ingevulde
  routine zijn.
- **Wat niet past, valt weg, nooit de knop.** Eerst minder oefeningen, dan de
  korte tekst. Met grote letters wordt een widget van drie vakjes breed al de
  smalle.

## 378. Eén manier waarop iets verschijnt en verdwijnt

In de hele app geldt nu hetzelfde. De bouwstenen staan in
`lib/core/widgets/appear.dart`, de tijden blijven die van 311: 0,25 seconde om te
komen, 0,2 om te gaan.

- **Een pagina die nog leest, komt zacht op als ze klaar is** (`Arriving` rond
  `PageLoading`). De cirkel zelf komt er pas na 0,3 seconde: bijna alles is dan
  al gelezen, en een cirkel van een paar beelden is geflikker.
- **Een deel dat er soms is, groeit open en klapt dicht** (`Reveal`). Wat eronder
  staat schuift mee. Tijdens het dichtgaan toont het nog wat er stond.
- **Een rij die je toevoegt of weghaalt doet hetzelfde** (`MovingRows`), alleen in
  korte lijsten die je zelf aanpast. Een andere dag of een andere zoekopdracht is
  een andere lijst: die staat er meteen. Lange lijsten bouwen alleen wat in beeld
  is en bewegen niet per rij.
- **Een knop die wordt wat hij deed, wisselt zacht** (`Swap`), en de hoogte gaat
  mee.
- **Een balk schuift naar zijn nieuwe stand** (`MovingBar`), en een foto of plaatje
  dat nog gelezen moest worden komt zacht op.
- **Wat er al stond bij het openen, beweegt niet.** Alleen een verandering
  beweegt.
- **Start wacht tot alles gelezen is** en komt dan in één keer op. Vroeger kwamen
  de rijen er één voor één bij en versprong de pagina.
- Menu's en vragen kregen overal dezelfde tijd. De kiezers van Android voor datum
  en uur hebben daar geen instelling voor en bleven zoals ze waren.
- Staat *Animaties verwijderen* aan in Android, dan staat alles er meteen.
- **In een lijst met instellingen** heet zo'n deel `SettingsPart`. `SettingsList`
  maakt kaarten door per kind te kijken of het een titel of een rij is; een
  `Reveal` rond een heel stuk telde als één rij, en dan stonden de titels in één
  grote kaart. Rijen die bij de kaart erboven horen, gaan in een `Reveal` met
  `SettingsRows`. `test/widget/settings_part_test.dart` bewaakt dit.

## 379. Eén tik leest het logboek één keer

Een set afvinken las bijna een jaar aan sets opnieuw, en deed dat bij elke
schrijfbeurt.

- **Wat bij één tik hoort, wordt in één keer geschreven** (één transactie). Alles
  wat meekijkt, hoort het dan één keer in plaats van drie keer. Wie meteen na het
  schrijven een antwoord nodig heeft, zoals het paneel over andere apps, leest de
  training zelf opnieuw: de stroom loopt een moment achter.
- **Herstel en vooruitgang lezen de geschiedenis pas opnieuw als die veranderde**
  (`_watchHistory` in `workouts_dao.dart`). De databank vergelijkt eerst een korte
  samenvatting van de afgewerkte sets. Een lopende training verandert daar niets
  aan. Zolang niemand kijkt, gebeurt er niets.
- **Een berekening wacht tot al haar gegevens er zijn** (herstel, en het voorstel
  van een deload). Vroeger begon ze opnieuw bij elk stuk dat binnenkwam.
- **Dezelfde trainingsdagen zijn geen nieuws.** Een training starten verandert die
  lijst niet.
- `test/integration/one_change_test.dart` en `test/db/history_stream_test.dart`
  bewaken dit.

Gemeten met een logboek van een jaar, in gelezen rijen:

| | Vroeger | Nu |
|---|---|---|
| Een set afvinken | 2.416 | 22 |
| Een training starten | 8.172 | 3.776 |
| Een training afronden | 4.305 | 2.320 |
| De app openen | 11.903 | 8.381 |

## 380. Het nummerbord gaat weg waar je het verwacht

In een training kreeg je het nummerbord alleen weg met het vinkje, met terug, of
met een veeg op het streepje bovenaan, dat maar enkele millimeter hoog is. Voor
wie het gebruikt was er dus maar één manier.

- **Een veeg naar beneden werkt overal op het bord** (`KeypadAway`), vanaf 48 dp of
  met een vlugge zwiep. Een duim die een beetje schuift bij het typen telt niet.
- **Een tik ernaast sluit het ook.** De tik doet nog altijd wat hij daar doet. Op
  een ander getal verhuist het bord daarheen en blijft het open.
- **Scrollen sluit het niet**: dan zoek je een andere set.
- Wat je typte, staat er al: elke toets wordt meteen bewaard (73).

## 381. Een kabelstapel heeft zijn eigen gewichten

Een blok op een kabeltoestel kan 10,3 kg zijn. De app bewaarde dat juist, maar
toonde elk gewicht op een kwart kilo, wat schijven kunnen maken: er stond 10,25,
en wie daarna op het getal tikte, werkte met 10,25 verder.

- **Een gewicht staat er zoals je het intypte**, tot twee cijfers na de komma:
  meer kan het nummerbord niet. Dat geldt overal, ook voor je lichaamsgewicht, waar
  82,3 ook 82,25 werd.
- **Wat berekend is, blijft op een kwart** (`Formatters.workedOut`): een geschatte
  1RM van 118,33 kg doet preciezer dan hij is.
- **Een deload telt stappen terug van je eigen gewicht** (vervangt 273 op dat punt).
  Hij nam een veelvoud van de stap: van 10,3 maakte hij 10, een blok dat er niet is.
  De opwarming en het advies bij stilstand telden al zo.
- In lb blijft het 0,5.

## 382. Een drop is een aftakking van de set erboven

Een dropset stond in de lijst als een eigen set, met een eigen nummer en een eigen
vakje. Maar je doet hem in één adem met de set ervoor.

- **Een drop hangt aan de laatste werkset erboven** (zelfde kant, als de oefening er
  een heeft), met een lijn ernaartoe zoals een branch in git. Dat volgt uit de
  volgorde van de sets (`numberSets`); er is geen kolom voor. Een drop zonder set
  erboven is een gewone set (schema 77 maakt oude losse drops zo).
- **Eén tik vinkt de set en zijn drops af**, en de rust begint pas daarna. Overslaan,
  terugzetten, verwijderen en verplaatsen gaan ook voor de drops mee.
- **Een drop telt niet mee in het aantal sets, wel in het volume.** Dat geldt
  overal: totalen, sets per spier, plateaus, de routines en de coach. Schema 77 telt
  de totalen van oude workouts opnieuw.
- Een drop heeft geen RPE. Een nieuwe drop begint op ongeveer 80 % van de set erboven,
  afgerond naar beneden op een stap.

## 383. Tot falen is RPE 10

Wie een set tot falen doet, kan er geen meer: dat is wat RPE 10 zegt.

- Kies je *Tot falen*, dan wordt de RPE 10 en is het vakje niet aan te passen.
- Wordt het weer een gewone set, dan is de RPE weer leeg.

## 384. Cardio op een toestel

Trainen krijgt een derde deel, *Cardio*, voor de toestellen van je fitness. De app
kan die niet uitlezen; je zegt zelf wat er op hun scherm staat.

- **Een toestel heeft eigen waarden**: een stand die je onderweg verandert (helling)
  of een cijfer op het einde (calorieën). Bekende waarden hebben een rol
  (`CardioRole`), zodat de app ermee kan rekenen; hun eenheid ligt daarom vast. Wat
  je weghaalt, wordt verborgen: oude sessies houden hun cijfers, en een toestel dat
  je terugzet krijgt ze terug.
- **De tijd is het verschil van tijdstippen** (begin, einde, som van de pauzes), geen
  teller. Hij klopt dus ook na een herstart. *Stop* is een pauze tot je bewaart.
- **Elke verandering staat er met haar tijdstip**; vlak na elkaar tellen ze als één.
  Gemiddelde en berekende afstand wegen hoe lang een stand aanstond. De eerste
  waarde die je invult, geldt vanaf het begin.
- **Eén sessie tegelijk**: cardio en een training lopen nooit samen. De database
  weigert het, de schermen bieden aan om verder te gaan.
- **Eigen sessies staan in eigen tabellen** (`cardio_workouts`), los van wat Health
  Connect aanlevert (`cardio_sessions`). Overlappen ze, dan telt voor het herstel
  alleen de eigen, en vult je horloge de hartslag aan. Die hartslag blijft
  gezondheidsdata: zonder toestemming krijgt de coach ze niet.
- **Vergelijken gebeurt per toestel.** Een record moet iets verslaan: de eerste keer
  is er geen.
- **Ze tellen niet mee in sets of volume.** Geschiedenis toont ze in de week waar ze
  horen, en de dag telt als getraind op de kalender.
- **Na je cardio** is een gewoon moment van de coach (`CoachMoment.cardio`), uit tot
  je het aanzet.
- Een eigen toestel zegt niet welke spieren het vermoeit; het telt dus niet voor het
  herstel.

## 385. De rust hoort bij de set die erna komt

*Rust voorbij* kwam op momenten dat er niets te rusten viel: na de allerlaatste set,
en midden in een warming-up, van de oefening ervoor.

- **Eén functie zegt welke set de volgende is** (`nextSetOf`), en zowel de rust als de
  melding gebruiken haar: de partner in een superset, dan dezelfde oefening, dan de
  volgende, en pas dan wat eerder openbleef. Een warming-up onder je werksets die je
  oversloeg, telt niet meer als volgende.
- **Na de laatste set begint er geen rust.** Voeg je daarna toch een set toe, dan loopt
  de rust die er zou geweest zijn, met wat er nog van over is.
- **Een set zonder rust stopt de rust die nog liep**: die hoorde bij de set ervoor.
- Zet je de set terug, sla je hem over of haal je hem weg, dan gaat zijn rust mee.
- Een warming-up heeft nog altijd geen eigen rust (27).

## 386. Wat je uitstelt, blijft uitgesteld

*Over 30 min* bij een supplement verdween zodra je FitLog opende: dan worden de
herinneringen opnieuw gepland. Een uitgestelde herinnering draagt nu een merk en blijft
staan, tenzij je het supplement intussen nam.

## 387. Het zetje van de coach kijkt nog eens op het moment zelf

De wekker werd gezet op de dag dat je te lang niet trainde, en ging ook af als je
intussen wel getraind had. Hij wordt nu opnieuw gezet na elke training, en controleert
bij het afgaan of het zetje nog klopt. Zonder sleutel voor de coach is er geen wekker.

## 388. De meldingen buiten de app zijn van FitLog zelf

*Rust voorbij* en cardio liepen via een plug-in: zonder knoppen, en de schakelaar voor
het geluid deed niets, want Android legt het geluid van een kanaal vast als het gemaakt
wordt.

- **Rust voorbij zegt welke set volgt en heeft een knop Klaar** (`RestOverNotice.kt`).
  Haar tekst zit in de wekker en gaat mee met de lopende melding. Na twee minuten
  verdwijnt ze.
- **Twee kanalen: met en zonder geluid** (`NoticeSignal.kt`). Wie het oude kanaal bij
  Android had uitgezet, houdt het uit. Ook in de app zelf zwijgt het geluid nu als de
  schakelaar uit staat.
- **Cardio krijgt een balk, Pauze en Stop** (`CardioNotice.kt`). Android schuift de balk
  zelf op, elke minuut en alleen met het scherm aan. Zonder *Meldingen op tijd* zou hij
  stilstaan: dan is er geen balk, alleen het uur waarop je klaar bent.
- **Een seintje als je cardiodoel gehaald is.** Kijk je naar FitLog, dan doet de app het
  zelf.
- **Met een pincode** vraagt elke knop eerst om de gsm te ontgrendelen (263).
- **Meldingen op tijd** geldt voor alles op een vast uur, niet alleen voor je rust.
- **Alle meldingen staan samen in Instellingen**, ook voeding en de coach, en er staat een
  knop als Android ze tegenhoudt.

## 389. Een melding opent haar pagina één keer, en is dan gelezen

Een tik zette dezelfde pagina soms een tweede keer bovenop. Nu blijf je waar je bent als
je er al bent. En open je het weekoverzicht, het herstel, de maand of het jaar in de app
zelf, dan gaat de melding erover weg.

## 390. Terugkijken in kolommen, en geen @ meer

In de geschiedenis van een oefening stond elke set als een zin: *82,5 kg × 9 @7*. De getallen
stonden niet onder elkaar, en de @ zegt niet wat hij is.

- **Dezelfde kolommen als tijdens de training** (`set_table.dart`), bij de oefening en in een
  oude training: Set, Kg, Keer, RPE, of Tijd en Afstand.
- **Een kolom die nergens ingevuld is, staat er niet** (`filledColumns`). Bij het loggen
  staat ze er wel: daar vul je haar in.
- **Per maand**, met het jaar erbij als het niet dit jaar is. Een sessie na middernacht
  hoort bij de avond ervoor (371). Een tik op een dag opent de training.
- **Die training heeft daar een eigen adres** (`/training/:id`). De bladzijde van een
  oefening ligt over de tabs heen, en de gewone training hoort bij een tab: die er nog eens
  bovenop leggen gaf een rood scherm. Twee oudere knoppen hadden hetzelfde: het
  ochtendrapport bij Health Connect, en *Aanpassen* bij een voedingsvoorstel in het
  paneel van de coach.
- **In een zin wordt het *100 kg × 5, RPE 8***, ook bij delen.

## 391. Getallen in kolommen, ook buiten de geschiedenis

Zes schermen zetten getallen nog in een zin: een opengeklapte routine, de warming-up, een
sessie van de coach, een sessie van je schema, de records en de eerdere keren op een
cardiotoestel. Ze delen nu één rij (`number_columns.dart`), ook met 390.

- **De namen staan één keer bovenaan**, en een kolom die nergens ingevuld is, staat er niet.
- **Wie de rij hoort in plaats van ziet**, krijgt een zin: *Set 1, 82,5 kg × 8*.
- **Records: elke oefening één keer**, met alles naast elkaar en de dag van haar nieuwste
  record. Oefeningen zonder gewicht staan apart, zodat meters en kilo's nooit onder elkaar
  komen (368). *Hoogste waarde* sorteert binnen elke groep op de eerste kolom.
- **Kies je één soort**, dan zie je per oefening de dag van dat ene record.
- **Eerdere keren cardio per maand**. Je verste afstand is groen; bij gelijke afstand de
  eerste keer dat je zo ver kwam.

## 392. Een oefening zoek je op je lichaam

Achter een knop stonden twee rijen woorden, met spieren en materiaal door elkaar, en
*Barbell* naast *halterstang*. Nu staat er een rij tegels met een lichaam erop, naar een
voorbeeld van de eigenaar.

- **Eerst de groep, dan de spier.** Borst, Rug, Schouders, Armen, Benen, Buik
  (`muscle_groups.dart`), en *Andere* als je zelf spieren toevoegde. Een groep met één spier
  heeft geen tweede rij.
- **Alleen de hoofdspier telt** (`mainMuscles`). Wie iets voor de rug zoekt, wil geen
  oefening waar de rug bij meehelpt. De coach zoekt nog wel op allebei (`muscles`).
- **Materiaal is één lijst** (`kitOfCategory`). De categorieën die alleen zeggen waarmee je
  traint, zijn daarin opgegaan. Een oefening zonder materiaal telt volgens haar categorie,
  anders vielen eigen oefeningen weg.
- **Recent, Favorieten en Eigen zijn tabs.** Ze staan er altijd en zeggen, als ze leeg zijn,
  hoe er iets in komt.
- **Gescrold blijft er één rij woorden over**, en de kop blijft nooit halverwege staan.
- **Vervangen (344) opent op de spier van de oude oefening.** Bovenaan staat wat je het
  laatste jaar zelf deed, het vaakst eerst. Hetzelfde materiaal telt daar niet meer mee: daar
  is de knop voor.
- **Bij een eigen oefening** kies je de spier met dezelfde plaatjes (`muscle_figure.dart`).

## 393. Een figuur in 3D die de oefening voordoet

Bij een oefening wisselden twee foto's elkaar af. Bij de 100 bekendste oefeningen staat er nu
een figuur die de hele beweging doet, met de werkende spieren in het blauw. De andere
oefeningen houden hun foto's, tot ze een beweging krijgen.

- **Live getekend, geen video.** De figuur en de toestellen zitten één keer in de app (3 MB,
  1,3 MB ingepakt), een beweging is 16 tot 24 kB (ongeveer 8 kB ingepakt) en haar stilstaande
  beelden 31 kB. Samen maken de 100 de app ongeveer 5 MB groter. Als video zou het 30 MB zijn:
  300 kB per oefening, voor donker en licht samen.
- **Elke beweging is nagerekend** (`meet.js`): handen op de greep, niets door de vloer, geen
  schokken. Of de techniek klopt, moet een mens zeggen; wat niet goed is, gaat er met één regel
  uit en krijgt haar foto's terug.
- **Eigen Android-code** (`FigureRenderer.kt`, OpenGL ES 3) in een gewoon Flutter-vak, zonder
  extra pakket. `kExerciseFigures` in `exercise_movements.dart` zegt welke oefening wat toont.
- **Hoogstens 30 beelden per seconde, en geen enkel als je het niet ziet**: een ander tabblad,
  een andere bladzijde erover, een andere app, of weggescrold. Zo spaart het batterij. Hoeveel
  het verbruikt, is niet gemeten.
- **De foto's zijn de weg terug.** Lukt het tekenen niet, dan staan ze er gewoon.
- **Een stilstaand beeld vult de eerste tel**, en ook de vlucht vanuit de lijst: anders maakte de
  app de figuur twee keer. In een lijst beweegt niets.
- **De camera staat vast.** Ronddraaien kan, maar niemand vroeg erom.
- ***Tik om te pauzeren* is weg**, ook bij de foto's. Een tik zet stil, en dan staat rechtsonder
  een knop om verder te spelen. Een schermlezer hoort wat een tik doet.
- **Het beeld is vier op drie**, en het kleine plaatje eronder is weg: dat toonde hetzelfde nog
  eens. *Spieren* heeft de twee blauwen van de figuur, vol voor de hoofdspier.
- Figuur, bewegingen en beelden komen uit `docs/ontwerp/ronde19/bron` (`app_uit.js`,
  `app_stil.py`). `test/exercises/exercise_figure_assets_test.dart` bewaakt dat ze passen bij
  de oefening en bij de tekencode.

## 394. De figuur ook bij eigen oefeningen, op naam

Er kwamen 29 bewegingen bij: 21 voor oefeningen van de app, 8 voor oefeningen die mensen zelf
toevoegen omdat ze niet in de lijst staan.

- **Een eigen oefening is te herkennen aan haar naam**, want haar id is op elke telefoon anders.
  `kFiguresByName` zegt welke naam welke beweging toont. Hoofdletters, spaties en wat tussen
  haakjes staat, tellen niet mee. De naam moet verder precies kloppen: een verkeerde figuur is
  erger dan geen.
- **Eigen foto's gaan voor.** Wie een foto toevoegde, blijft die zien.
- **Een oefening van de app gaat op haar id**, nooit op haar naam.
- **Een beweging kan ook rondlopen**, zoals wandelen: dan heeft ze één tijd in plaats van vier
  (`depthAt` in `FigureFiles.kt`).

## 395. De uitleg van de oefeningen in het Nederlands

De 871 oefeningen met een uitleg hadden die in het Engels, terwijl de rest van de app Nederlands
is. Alles is vertaald, na een voorbeeld van tien dat is goedgekeurd.

- **Gewoon Nederlands, met *je***, kort en niet woord voor woord. De volgorde, de alinea's, links
  en rechts en de waarschuwingen zijn gebleven. Duim, voet en pond zijn cm, meter en kg, afgerond.
- **De namen blijven Engels**: zo heten ze in de zaal. Ook woorden
  als *squat*, *lunge* en *hook grip* blijven.
- **Duidelijke fouten in de bron zijn verbeterd**: ademen op het verkeerde moment, *dumbbells* bij
  een stang, een verwijzing naar een stap of hoofdstuk dat niet in de app staat.
- **Een bestaande installatie krijgt ze bij de eerste start** (`kSeedVersion` 2). Een uitleg wordt
  alleen vervangen als ze nog letter voor letter de oude Engelse is. Wat jij of de coach
  veranderde, blijft, en eigen oefeningen ook.
- **De oude teksten zitten niet in de app.** Bij elke oefening staat een kort kenmerk van de oude
  tekst (`instructions_was`, zestien tekens van de SHA-256). Dat is genoeg om te zien of ze
  veranderd is.
- **Een oude back-up** heeft nog de Engelse teksten. Na het terugzetten start de app op de gewone
  manier, en dan worden ze alsnog vervangen.
- **De catalogus opnieuw maken gooit de vertaling niet weg.** `tool/build_exercise_seed.dart` leest
  eerst het bestand dat er staat, houdt de vertaling en meldt welke uitleg nieuw of gewijzigd is.
- `test/exercises/exercise_instructions_test.dart` bewaakt dat er geen Engels terugkomt.

## 396. Waarmee je traint, als plaatje

*Waarmee train je?* was na ronde 18 nog een blad met losse woorden, terwijl je
de spieren ernaast op een plaatje aantikt. Nu zijn het dezelfde tegels, met een
plaatje per materiaal en per soort: blauw is waar je mee traint, grijs wat erbij
hoort.

- **De plaatjes staan in code** (`lib/core/widgets/kit_figure.dart`), zoals het
  lichaam bij de spieren. Zo kleuren ze mee met donker, licht en aangetikt. Een
  test kijkt na dat elk materiaal uit de catalogus er een heeft; een naam van
  jezelf krijgt drie puntjes.
- **Twee namen zijn korter:** *Eigen gewicht* en *Banden*. *Lichaamsgewicht* en
  *Weerstandsbanden* pasten niet op een tegel. Boven de lijst staat hetzelfde
  woord als op de tegel.
- **Drie naast elkaar, of twee bij grote letters.** Dan is het blad langer dan
  het scherm, en daarom blijven *Wissen* en *Toon ... oefeningen* onderaan staan
  (`footer` van `showAppSheet`).

## 397. Een eigen oefening met plaatjes, en velden zonder rand

Een eigen oefening maken was nog het oude formulier: velden met een rand,
menu's met losse woorden, en twee vragen (*Categorie* en *Materiaal*) die bijna
hetzelfde vroegen.

- **Eén vraag: *Hoe doe je ze?*** Je tikt het materiaal aan, en alleen als het
  nodig is een soort (*Geassisteerd*, *Op tijd*, *Cardio* of iets van jezelf).
  Welke categorie daarbij hoort, volgt daaruit (`ExerciseHow.chosen` in
  `lib/core/db/exercise_kit.dart`). In de database blijven het twee kolommen.
  Boven de tegels staat wat je per set zult invullen. *Type wijzigen* bij een
  oefening opent hetzelfde blad. Wie niets verandert en op *Klaar* tikt,
  verandert ook niets, ook niet bij een paar dat de tegels zelf niet zouden
  maken.
- **De spieren zijn dezelfde tegels als in het filter.** Bij de hoofdspier sluit
  één tik het blad. Bij *Welke werken mee?* mogen het er meer zijn, en staat de
  hoofdspier uit.
- **Elke naam één keer.** *Barbell, halterstang* is *Halterstang*. Een soort
  komt er alleen achter als ze iets anders zegt: *Eigen gewicht, op tijd*.
  *Overig* wordt weggelaten. *Lichaamsgewicht* heet bij oefeningen overal *Eigen
  gewicht*. Zoeken op *barbell* blijft werken.
- **Velden hebben geen rand meer**, anders dan in 305. Een veld is nu een vlak
  zoals een kaart, met de naam klein erboven: op de pagina het witte vlak met de
  schaduw van een kaart, in een blad of een venster het verhoogde vlak
  (`RaisedFields`). De naam wordt blauw als je typt en rood bij een fout.
  `contrast_test.dart` meet nu de naam, in elke stand, in plaats van de rand.
- **Getallen die bij elkaar horen staan in één kaart** (`NumberCard`), de naam
  links en het getal rechts. Het zoekveld en de vakjes van een set zijn gelijk
  gebleven.
- ***Opslaan* staat als knop bovenaan**, ook bij *Product* en *Supplement*. Ze is
  grijs zolang er iets mist, maar je kunt erop tikken: dan staat er in
  het rood wat er nog moet.
- **Een menu met een keuze heeft een vinkje** bij wat gekozen is.
- **Beste en keer gedaan staan naast elkaar** onder de grafiek. Onder elkaar lag
  de knop *PR-poging* over het tweede getal.

## 398. Vragen komen van onderaan, in de stijl van de app

De laatste stukken in de oude stijl: *Log voeding*, het formulier van een
supplement, *Eigen keuzelijsten*, en alle vensters in het midden die een datum,
een uur, een naam of een getal vroegen.

- **Kiezen ziet er overal hetzelfde uit** (`OptionRow` in
  `lib/core/widgets/option_row.dart`): een vlak over de rij en een vinkje
  rechts. Geen rondjes meer. Dagen zijn wit als ze aanstaan.
- **Een dag kies je in de kalender van de app** (`showDayPicker`). Eén tik op een
  dag is genoeg, er is geen *OK*. Een tik op de maand toont de jaren, dan de
  maanden. Bij een geboortedatum begint het bij het jaar.
- **Een uur en een getal typ je op het cijfertoetsenbord** dat er al was voor de
  sets (`showDayTimePicker`, `showKeypadSheet`). Het uur is altijd 24 uur, ook op
  een gsm met AM en PM.
- **In *Log voeding* is het moment de titel.** *Snel toevoegen*, *Nieuw product*
  en *Nieuwe maaltijd* zitten achter de plus. Het potlood van een product staat
  in het blad waar je de hoeveelheid typt, niet meer in elke rij.
- **Geen potlood bij iets dat al gelogd is.** Een product aanpassen verandert
  niet wat er al in je dag staat; een potlood daar zou dat wel beloven.
- **Een supplement toont zijn momenten als rijen.** Een moment heeft een eigen
  blad met uur, hoeveelheid en dagen. De voorbeelden bovenaan verdwijnen zodra er
  een naam staat.
- **Eigen materiaal en eigen soort staan in één lijst**, zoals bij het maken van
  een oefening (397).
- **Een lege week bij slaap en hartslag** zegt nu wat je kunt doen.

## 399. De coach past de lopende training aan, na een tik

De coach kon de training van nu lezen, maar er niets in zetten. Nu stelt hij het
voor (`propose_workout_change` in `coach_workout_tools.dart`), op een kaart in het
gesprek.

- **Er verandert niets voor *Toepassen*.** De kaart toont per set wat het wordt en
  wat het was.
- **Oefeningen en sets toevoegen, en open sets invullen.** Weghalen kan de coach
  niet, en afvinken ook niet: wat je tilde, zeg jij.
- **Wat klaar is, blijft zoals het is.** Is een set intussen afgevinkt, overgeslagen
  of weg, dan slaat *Toepassen* die over en zegt de kaart dat.
- **Alles of niets, en maar één keer.** Schrijven en de kaart afvinken gebeuren in
  één transactie; twee keer tikken voegt niets dubbel toe.
- **Alleen aangeboden terwijl er een training loopt**, en niet in een gesprek over
  een schema. Zo kost het niets bij andere vragen. Tijdens een training mag een
  antwoord langer zijn, want een voorstel schrijft elke set uit.
- **Vanuit het eiland** staat er een knop *Bekijk het voorstel*. Die opent de kaart
  in de app: je ziet alles voor je ja zegt. De Chat-tab toont dan altijd het gesprek
  van die training.

## 400. De coach geeft een gesprek zijn naam

Een gesprek heette naar je eerste vraag. Nu geeft de coach het een korte naam, zoals
*Vraag over eten*.

- **De naam komt mee met het antwoord**, tussen `<titel>` en `</titel>` aan het einde.
  Een aparte vraag zou bij elk gesprek een van je vragen per dag kosten. De app haalt
  de naam eruit, ook terwijl het antwoord nog geschreven wordt.
- **Alleen zolang het gesprek nog naar je vraag heet.** Een naam die jij gaf, blijft,
  en het gesprek van een training of schema houdt de zijne.
- **Vergeet de coach het**, dan blijft je vraag staan en vraagt de app het opnieuw bij
  het volgende antwoord. Een oud gesprek krijgt zo een naam als je erin verdergaat.
- */week*, */maand* en */workout* heten *Je week*, *Je maand* en *Je laatste workout*.

## 401. Een tabblad heeft geen vlak bij het drukken

Drukte je op *Schema's*, dan kwam er een grijs vlak achter, precies zo breed als het
woord. Dat past nergens bij, en de lijn eronder zegt al wat open staat.

- **Het woord licht op zodra je drukt** (`TabWord` in
  `lib/core/widgets/tab_press.dart`), en de lijn volgt bij het loslaten. Veeg je weg,
  dan dooft het weer.
- **Net naast het woord tikken werkt ook** bij *Trainen*; de lijn blijft zo breed als
  het woord.
- **Overal hetzelfde:** *Trainen*, *Oefeningen*, één oefening, *Log voeding* en een
  schema.
- **Met een toetsenbord** zie je nog wel een licht vlak, anders weet je niet waar je
  staat.

## 402. Het gesprek met de coach loopt achter het invoerveld door

Bij *Voortgang* zie je de pagina achter de balk van de lopende training doorlopen. Bij
de coach stopte het gesprek boven het invoerveld, en stond er een effen vlak achter het
veld en die balk.

- **Het gesprek en de voorstellen lopen door tot onderaan.** Het laatste bericht komt
  boven het veld tot rust, ook als het veld groeit terwijl je typt.
- **Het veld is heel licht doorschijnend** (92%). Het heeft niet de kleur van een kaart:
  schoof er een achter, dan viel de rand weg. In licht krijgt het daarvoor een dun lijntje.
- **De scaffold legt het veld en het gesprek samen** (`extendBody`), dus er wordt niets
  achteraf gemeten en er verspringt niets.

## 403. Een letter tekent alleen het veld van de coach opnieuw

Typen bij de coach leek net te traag. Gemeten op de emulator, in de echte app met een
lopende training en het schermtoetsenbord: van letter tot beeld ongeveer 15 ms, waarvan
FitLog er 3 tot 4 werkt en de rest wacht op het scherm. Een kaal veld doet het even snel.

- **Het veld en het gesprek worden apart getekend.** Eerst tekende elke letter de hele
  pagina opnieuw. Op de emulator maakt dat geen verschil in tijd.
- **De oorzaak van de vertraging is hiermee niet gevonden.** Daarvoor moet er op een echt
  toestel gemeten worden (`integration_test/typing_perf_test.dart`).

## 404. De ronde schakelaar heeft ook geen vlak bij het drukken

*4 weken, 3 maanden, 1 jaar* bij *Voortgang* had hetzelfde grijze vlak als de tabbladen
(401). Nu licht het woord op zodra je drukt, en schuift de pil bij het loslaten. Het is
één bouwsteen (`ChoiceBar`), dus het geldt overal waar die staat, zoals bij *Chats* en
*Schema's* in het menu van de coach.

## 405. Je nacht vult zich vanzelf in, met je gsm

Elke ochtend twee uren intypen wordt geen gewoonte, en niet iedereen draagt een horloge.
FitLog kan nu zelf kijken hoelang het scherm van je gsm 's nachts uit bleef.

- **Android houdt al bij wanneer het scherm aan en uit ging** (`UsageStatsManager`), een
  paar dagen lang. FitLog leest dat na bij het openen, dus er draait 's nachts niets en
  het kost geen batterij. De lader zegt minder: wie overdag laadt, zou nooit een nacht
  hebben.
- **De langste rust telt** (`nightFromScreen`): begonnen tussen 19 en 6 uur, tussen 3 en
  14 uur lang, wakker tussen 5 en 14 uur. Kijk je tussen middernacht en 5 uur even hoe
  laat het is, dan telt dat niet als wakker. Vanaf 5 uur wel: anders duurt een nacht met
  een wekker om half zeven tot je je gsm om negen uur weer pakt.
- **Het is een schatting en dat staat erbij.** In onderzoek zit een gsm er gemiddeld zo'n
  24 minuten naast. Lag je nog wakker, dan schuif je het begin met één tik een kwartier,
  een half uur of een uur op.
- **Wat jij invult en wat je horloge meet, gaat voor.** Verbeter je een geschatte nacht,
  dan is hij van jou. Haal je hem weg, dan komt hij niet terug.
- **Uit tot je het aanzet**, want Android noemt dit *Gebruikstoegang* en geeft dan ook mee
  welke apps je gebruikt. De Kotlin-kant geeft alleen de tijden van het scherm door en
  FitLog bewaart alleen de nacht. Bij een app van buiten de Play Store kan Android het
  eerst weigeren; *Het lukt niet* toont de drie stappen.
- **De coach ziet deze nachten alleen met *Gezondheidsgegevens delen met de coach* aan**,
  net als die van een horloge.
- **Het ochtendrapport op een vast uur kent de nacht nog niet** als je FitLog nog niet
  opende. Zodra je opent, wordt het opnieuw gemaakt met de nacht erbij (256).

## 406. Na een update een rondleiding langs wat nieuw is

Wat er in een versie bijkwam, stond alleen op de site. Wie de app gewoon bijwerkt, leest
dat niet en vindt de helft nooit.

- **Op de echte schermen, niet in een filmpje.** Alles wordt donker behalve de plek waar
  het om gaat, en daar kun je echt tikken. Wat je nu niet kunt openen (een voorstel van de
  coach, een melding, een widget) krijgt een voorbeeld met vaste getallen. Er komt niets
  van in het logboek.
- **Eén lijst in de code** (`kNews`), voor de rondleiding en voor *Wat is er nieuw*. FitLog
  merkt niet zelf dat iets nieuw is: wie iets bouwt, schrijft de regel mee. Een test faalt
  als een nieuwe versie niet in de lijst staat.
- **Een plek heeft een vast id** (`TourSpot`), los van waar ze staat. Verhuist een knop,
  dan verhuist het licht mee. Is de plek er niet, dan blijft de kaart staan zonder licht.
  Een test loopt alle haltes af, ook met grote letters.
- **Vijf haltes per keer, de grootste eerst.** Wie een maand niet bijwerkte, kan alles
  zien, in groepjes, maar moet niets.
- **Bewaard worden alleen id's en versies** (schema 79): tot waar je het nieuws kreeg,
  vanaf waar de punten tellen, wat je zag, en of de rondleiding nog loopt.
- **Geen rondleiding** bij een eerste installatie of een teruggezette back-up, en niet
  tijdens een training of cardio: dan wacht ze tot je terug op Start bent. Een versie
  zonder grote verandering zegt niets. *Niet nu* is niet nu: daarna staat ze alleen nog
  bij de instellingen.
- **De schermen kennen de rondleiding niet.** `TourSpot` staat in `core`, en alleen
  `app.dart` en de router kennen `features/news`.

## 407. Een tweede releasesleutel, met een overgangsbewijs

De naam op het certificaat van de releasesleutel klopte niet. Een certificaat
kan je niet aanpassen, dus er is een nieuwe sleutel. Android weigert een update
met een andere sleutel, en opnieuw installeren kost iedereen zonder back-up zijn
gegevens. Daarom gaat het in twee stappen:

1. **De overgang.** Elke APK is met beide sleutels ondertekend, met een bewijs
   (*lineage*) waarin de oude sleutel de nieuwe aanwijst. Android 13 en later
   gaat over op de nieuwe, oudere toestellen blijven bij de oude. Iedereen werkt
   gewoon bij.
2. **Alleen de nieuwe sleutel**, op een later moment dat de eigenaar kiest. Wie
   de overgang oversloeg of Android 12 of ouder heeft, kan dan alleen nog via een
   back-up over: verwijderen, opnieuw installeren, terugzetten.

Getest op een emulator met Android 17, met wegwerpsleutels: een update zonder
bewijs wordt geweigerd, met bewijs blijven de gegevens staan, daarna ook bij
een APK met alleen de nieuwe sleutel, en een back-up gaat over naar een verse
installatie. De eerste overgang is ook met de echte sleutels getest. Niet getest
op Android 12 of ouder.

Gradle kan geen bewijs meegeven. Het tekent dus zoals vroeger met de oude
sleutel, en `teken.py` tekent daarna opnieuw met beide. `bouw.sh` doet dat zelf
en keurt een APK met maar een van de twee af. **Een APK rechtstreeks uit
`flutter build` is dus niet meer om weg te geven.** In `~/.fitlog/` staan er drie
bestanden bij: `fitlog-release-2.jks`, `key-2.properties` en `overgang.lineage`.
De oude blijven nodig.
