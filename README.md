# FitLog

Een krachttraining-logger voor Android en iOS. Routines maken, tijdens de set
loggen, voortgang zien.

**Alles blijft op het toestel.** Geen account, geen server, geen sync, geen
analytics, geen crash reporting, geen advertenties.

Twee uitzonderingen. De eerste, sinds 1.21: de AI-coach. Die werkt alleen met een
API-sleutel die de gebruiker zelf invult bij Google AI Studio, praat alleen met
`generativelanguage.googleapis.com`, en zonder sleutel maakt de coach geen
enkele verbinding. Met die sleutel kan je bij Voeding ook een foto van je bord
laten schatten; ze gaat pas weg als je op *Schat met Gemini* tikt. De Anthropic-kant is geschreven en getest maar staat uit als keuze
(`kOfferedProviders`), zodat één dienst goed werkt in plaats van twee half. De
`INTERNET`-permissie staat daarom wel in het manifest — een Android-permissie
wordt bij het bouwen vastgelegd, niet wanneer iemand een coach wil. Wat de
belofte overeind houdt is
[`test/security/offline_test.dart`](test/security/offline_test.dart): precies
één bestand in `lib/` mag een HTTP-client importeren of die host noemen, en de
test faalt zodra er een tweede bijkomt. De tweede: producten opzoeken bij
Open Food Facts (`world.openfoodfacts.org`), alleen met *Voeding bijhouden* én
*Producten online opzoeken* aan, allebei standaard uit; het staat in hetzelfde
ene bestand (DECISIONS 320). Verder komt er alleen netwerk aan te
pas tijdens het bouwen: pakketten ophalen, de oefeningencatalogus genereren en
de illustraties ophalen.

- **Bundle id:** `be.fitlog.app`
- **UI-taal:** Nederlands. Code, identifiers, commits en commentaar: Engels.
- **Minimum:** Android 8.0 (API 26). iOS telt niet mee: de app wordt niet voor
  iOS gebouwd of getest.

---

## Draaien

```bash
flutter pub get
dart run build_runner build
flutter run
```

Codegeneratie is nodig: drift en riverpod schrijven allebei part-bestanden.
Beide zijn gecommit, dus een verse checkout draait ook zonder `build_runner`.

Testen en analyseren:

```bash
flutter analyze
```

```bash
flutter test
```

## Een release maken

De APK die je weggeeft heeft één bestand voor alle telefoons, en een echte
handtekening.

```bash
flutter build apk --release --target-platform android-arm,android-arm64
```

Dat levert `build/app/outputs/flutter-apk/app-release.apk`, zo'n 88 MB: arm64
en 32-bits arm samen, dus hij werkt op elk toestel dat er in het wild is. De
emulator-architectuur `x86_64` zit er niet in; die zou er 30 MB bij doen voor
niemand. Wie per se kleiner wil, bouwt met `--split-per-abi` en deelt de
arm64-versie van zo'n 64 MB, met de andere ernaast voor oude toestellen.

### De sleutel

Zonder releasesleutel stopt een release-build. Wie er voor zichzelf toch een
wil, geeft `-Pallow-debug-signing=true` mee: dan wordt hij met de
**debugsleutel** ondertekend. Zo'n APK mag je nooit weggeven: die sleutel is
publiek bekend, dus iedereen kan er een app overheen installeren die zich voor
FitLog uitgeeft - en daarmee bij de versleutelde database.

Maak er één keer een echte:

```bash
keytool -genkeypair -v -keystore fitlog-release.jks -keyalg RSA -keysize 4096 -validity 10000 -alias fitlog
```

`keytool` hoort bij de JDK en staat zelden op PATH. Op Windows zit hij bij
Android Studio; in PowerShell:

```powershell
& "$env:JAVA_HOME\bin\keytool.exe" -genkeypair -v -keystore fitlog-release.jks -keyalg RSA -keysize 4096 -validity 10000 -alias fitlog -dname "CN=Jouw Naam, O=FitLog, C=BE"
```

Met `-dname` erbij slaat hij de zes vragen over de organisatie over en vraagt
hij alleen nog een wachtwoord, twee keer. Bij *key password* mag je Enter
drukken: dan is die gelijk aan het keystore-wachtwoord, en dat is wat
`key.properties` verwacht.

Zet de keystore in `~/.fitlog/` (op Windows `C:\Users\<jij>\.fitlog\`), kopieer
`android/key.properties.example` ernaast als `key.properties` en vul de vier
regels in. Buiten de projectmap kan opruimen (`git clean -xfd`) of de map
verwijderen de sleutel niet meenemen. De build zoekt eerst daar, en dan in
`android/key.properties`; git negeert dat bestand ook.

**Bewaar de keystore en het wachtwoord alsof het je herstelzin is.** Android
weigert een APK waarvan de handtekening veranderd is, dus wie de sleutel
kwijtraakt kan niemand meer bijwerken - en opnieuw installeren kost iedereen
elke workout op hun toestel, want er is geen server die het teruggeeft.

Controleren wie er ondertekend heeft:

```bash
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
```

Staat daar `CN=Android Debug`, dan ontbrak de sleutel.

### Publiceren

De downloadpagina staat in `docs/index.html` en wordt door GitHub Pages
geserveerd vanaf de `main`-branch, map `/docs`. Ze leidt de links naar de
release af uit haar eigen adres. Wat er wel in aangepast wordt, bij elke
versie: de knop ("Download FitLog 1.69.0"), de datum en grootte eronder, en
"Nieuw in 1.69". `test/security/download_page_test.dart` houdt de knop gelijk
met `pubspec.yaml`.

Een release zijn twee bestanden: `fitlog.apk` voor 64-bit-gsm's, en
`fitlog-32bit.apk` voor de enkele oudere. Een APK voor allebei samen was
twee keer zo groot (zie DECISIONS 231).

Een nieuwe versie de deur uit:

1. Versie ophogen in `pubspec.yaml`, `about_screen.dart` en op de
   downloadpagina.
2. `flutter analyze` en `flutter test` groen.
3. Beide builds, elk meteen onder zijn eigen naam gezet:

   ```bash
   flutter build apk --release --target-platform android-arm64
   cp build/app/outputs/flutter-apk/app-release.apk fitlog.apk
   flutter build apk --release --target-platform android-arm
   cp build/app/outputs/flutter-apk/app-release.apk fitlog-32bit.apk
   ```

4. Van allebei controleren wie ondertekend heeft (zie hierboven), en dat het
   de nieuwe versie is:

   ```bash
   aapt2 dump badging fitlog.apk | head -1
   ```

   Die bestanden blijven na een build staan en worden door de volgende niet
   overschreven - alleen `app-release.apk` wel. Wie de `cp` overslaat
   uploadt de vorige versie, en daar merk je niets van: de release krijgt de
   juiste tag en de verkeerde inhoud. Klopt de grootte niet meer met
   "ongeveer ... MB" op de pagina, pas die dan aan.
5. Pushen, en dan de release:

   ```bash
   git push origin main
   gh release create v1.69.0 fitlog.apk fitlog-32bit.apk --title "FitLog 1.69.0" --notes-file notes.md
   ```

   `gh` is de GitHub CLI. Hij logt één keer in, met `gh auth login`, door de
   maker zelf: de sleutel blijft in zijn eigen aanmelding op deze pc.

De namen moeten elke keer dezelfde zijn: de knoppen wijzen naar
`releases/latest/download/fitlog.apk` en `fitlog-32bit.apk`, en Obtainium
herkent de app eraan.


De oefeningencatalogus opnieuw genereren (samen met de tool hieronder het enige
dat het internet raakt; geen van beide draait ooit in de app):

```bash
dart run tool/build_exercise_seed.dart
```

De illustraties opnieuw genereren. Dit haalt per oefening de start- en
eindpositie op, schaalt ze en schrijft een geanimeerde WebP plus een statische
thumbnail:

```bash
dart run tool/build_exercise_images.dart
```

Daarvoor is **libwebp** nodig (`img2webp` en `cwebp`). De tool zoekt ze op PATH
en daarna in `.build_cache/tools/`. Installeren:

```bash
brew install webp
```

Op Linux is dat `apt install webp`; op Windows pak je de officiële
`libwebp-*-windows-x64.zip` van de WebM-releases uit in `.build_cache/tools/`.
Zonder libwebp valt de tool terug op 2-frame GIF's, die fors groter zijn.

Een routine delen gaat van scherm naar camera: de eigenaar opent ⋮ → *Delen via
QR*, de ander tikt in het Trainen-tabblad op het scanicoon. De code bevat de
routine zelf - oefeningen, sets, rusttijden en de volledige beschrijving van
oefeningen die de ander niet kent. Er komt geen server, geen bestand en geen
andere app aan te pas. Streefgewichten gaan niet mee.

De app-iconen opnieuw tekenen na een wijziging aan het merkteken in
`lib/core/widgets/fitlog_mark.dart`:

```bash
flutter test tool/render_app_icon.dart
```

Dat schrijft de Android-mipmaps (klassiek plus de twee lagen van het adaptive
icon) en de iOS-appiconset uit dezelfde painter die de app zelf gebruikt, zodat
het icoon op het beginscherm en het logo in de app niet uit elkaar kunnen
lopen. De gegenereerde PNG's horen mee in de commit. Het is een testbestand
omdat er een Flutter-engine nodig is om te rasteren; het raakt niets anders dan
de icoonbestanden.

De downloads komen in `.build_cache/` terecht, dus een tweede run haalt niets
opnieuw op. Nuttige vlaggen: `--limit 20` om er een paar te doen,
`--width`, `--thumb-width`, `--quality` en `--frame-ms`.

## Bundelgrootte

| Onderdeel | Grootte |
|---|---|
| `assets/exercises/` (873 animaties + 876 thumbnails) | **15,0 MB** (budget 35 MB) |
| `assets/data/exercises.json` | 0,9 MB |
| Release-APK, arm64-v8a | 64 MB |
| Release-APK, armeabi-v7a | 60 MB |

De animaties zijn 320 px breed, twee frames van 700 ms, oneindig herhalend; de
thumbnails 160 px en statisch. Drie van de 876 oefeningen hebben geen beeld in
de bron en vallen terug op het spiergroep-icoon.

## Toolchain

De machine waarop dit gebouwd is had geen Flutter. Wat er geïnstalleerd is:

| Onderdeel | Versie | Hoe |
|---|---|---|
| Flutter | 3.47.2 stable | `git clone -b stable https://github.com/flutter/flutter.git C:\flutter`, `C:\flutter\bin` in PATH |
| Dart | 3.13.2 | meegeleverd met Flutter |
| JDK | OpenJDK 21 (JBR van Android Studio) | `flutter config --jdk-dir="C:\Program Files\Android\Android Studio1\jbr"` |
| Android SDK | platform 36.1 en 37, build-tools 37.0.0 | bestond al, aangevuld met `platforms;android-37` |
| Android cmdline-tools | 16111833 | ontbrak; los gedownload en in `Sdk/cmdline-tools/latest` gezet |
| Android NDK | 28.2.13676358 | `android sdk install "ndk;28.2.13676358"` |

Xcode en macOS zijn er niet, dus de iOS-build is **niet** geverifieerd. De
iOS-configuratie staat er wel volledig; zie `NOT_VERIFIED.md`.

## Architectuur

```
lib/
  main.dart, app.dart          MaterialApp.router, thema, locale, auto-lock
  core/
    app/                       AppController: wat mag het scherm tonen
    db/                        drift-schema, DAO's, migraties, seeding
    calc/                      pure rekenlogica, geen Flutter-import
    security/                  sleutelbeheer, Argon2id, herstelzin, biometrie
    theme/ formatting/ widgets/ util/ providers/
  features/<feature>/
    data/ domain/ presentation/
  routing/                     go_router, routes, tab-shell
```

Feature-first met een gedeelde core. Alles wat te testen valt zonder scherm
staat in `core/calc` en `core/security` als pure Dart: 1RM, volume,
PR-detectie, schijvenberekening, warming-up, streak, eenheden, sleutelwrapping,
herstelzin en de invoerlogica van het keypad.

### Waarom deze keuzes

**drift boven sqflite.** Type-veilige queries, en vooral: reactieve streams.
Het actieve-workout-scherm schrijft elke wijziging meteen weg en tekent zichzelf
opnieuw vanuit de database. Er is nergens een "opslaan"-knop en nergens een
tweede bron van waarheid, dus een crash of een gedwongen afsluiten kost niets.

**Eén lopende sessie, herkend aan `ended_at IS NULL`.** Geen aparte
"actieve sessie"-state die kan ontsporen. Bij de volgende start vindt de app de
sessie gewoon terug.

**De rusttimer is een eindtijdstip, geen `Timer`.** Een `Timer` is waardeloos
zodra de app naar de achtergrond gaat. Er wordt een tijdstempel bewaard en een
lokale melding gepland; het scherm rekent de resterende tijd bij elke frame
opnieuw uit de klok. Terugkomen uit de achtergrond vraagt daardoor geen enkele
correctie.

**Alles metrisch in de database.** Kilogram, centimeter, meter, seconde. De hele
omrekening naar lb of inch zit in `core/formatting/formatters.dart`. Een
gebruiker die van eenheid wisselt, verandert niets aan zijn data.

**Records worden herbouwd, niet bijgehouden.** Bij het afvinken van een set gaat
er een incrementele check overheen. Maar zodra een oude sessie bewerkt of
verwijderd wordt, wordt de hele geschiedenis opnieuw afgespeeld. Exact in plaats
van bijna goed, en snel genoeg.

**Een eigen numeriek keypad.** Dit is de grootste kwaliteitswinst in de app. Een
volledige workout van vijf oefeningen maal vier sets is te loggen zonder het
systeemtoetsenbord ook maar één keer te zien: grote toetsen, plus- en
min-stappen in de gewichten die je echt oplegt (±1,25 / ±2,5 / ±5 kg), en een
"volgende"-toets die van gewicht naar reps naar de volgende set springt.

**Dark mode als standaard.** Eén accentkleur, groen voor voltooid, amber voor
een record. Cijfers staan in tabular figures, zodat kolommen niet dansen terwijl
je typt. Raakvlakken zijn minstens 48 dp, de set-checkbox 56 dp.

## Het sleutelmodel, in gewone taal

Er is geen server, dus "inloggen" bestaat niet. Wat er wel is: het ontgrendelen
van een database die op je eigen toestel versleuteld staat.

1. Bij de eerste start maakt de app een willekeurige sleutel van 32 bytes: de
   **datasleutel**. Die sleutel is het wachtwoord van de SQLCipher-database.
   Zonder hem is het bestand een blok ruis, ook voor iemand die je telefoon
   uitleest.

2. De datasleutel wordt **nooit onversleuteld weggeschreven**. Wat er op schijf
   staat, zijn ingepakte kopieën:

   - **Onder je pincode.** Uit je zes cijfers wordt met Argon2id (64 MB
     geheugen, 3 rondes, 2 threads) een sleutel afgeleid, en daarmee wordt de
     datasleutel met AES-GCM ingepakt. Argon2id kost expres geheugen en tijd,
     zodat iemand die het bestand steelt niet in een dag door alle miljoen
     pincodes kan lopen. Het pakket komt in de Android Keystore of de iOS
     Keychain terecht.
   - **Onder je herstelzin.** Dezelfde constructie, met de twaalf woorden als
     geheim.
   - **Rechtstreeks**, als je geen pincode wilt of biometrie aanzet. De sleutel
     staat dan nog altijd achter de Keystore of Keychain van je toestel, maar er
     zit geen extra geheim voor.

3. **Je pincode wijzigen pakt alleen de sleutel opnieuw in.** De database wordt
   nooit opnieuw versleuteld: dat zou minuten duren en kan halverwege
   misgaan.

4. **De twaalf woorden zijn de enige weg terug.** Ze staan alleen bij jou. Er is
   geen server die ze kan opzoeken en geen achterdeur. Ze zijn ook de sleutel
   van je back-upbestand. Schrijf ze op papier.

5. **Een verkeerde pincode wist niets.** Vanaf de vierde poging komt er een
   wachttijd bij: 2, 4, 8, 16 en dan maximaal 30 seconden. Je trainingsdata
   kwijtraken door een nieuwsgierig kind is een erger resultaat dan een trage
   brute force op een sleutel die al achter Argon2id zit.

6. **De app weigert onversleuteld te draaien.** Bij het openen controleert ze
   `PRAGMA cipher_version`. Is die leeg, dan draait er gewone SQLite in plaats
   van SQLCipher en start de app niet, met een uitleg in plaats van stilzwijgend
   je trainingen in het open veld te zetten.

Auto-vergrendelen is instelbaar op meteen, 1, 5 of 15 minuten, of nooit. De
teller loopt vanaf het moment dat de app naar de achtergrond gaat. **Tijdens een
lopende workout vergrendelt de app niet**, tenzij je *Ook tijdens een workout*
aanzet bij Beveiliging.

## Back-up

Twee knoppen in Instellingen:

- **Een versleuteld `.fitlog`-bestand.** De databasesnapshot (via `VACUUM INTO`,
  dus consistent), alle foto's en de datasleutel worden met AES-GCM versleuteld
  onder een uit je herstelzin afgeleide sleutel, in stukken van 1 MB. Zo zit
  nooit het hele archief tegelijk in het geheugen, ook niet bij veel foto's.
  Het bestand gaat naar het deelmenu van het systeem. Zonder de twaalf woorden
  is het niet te openen. Back-ups van oudere versies blijven leesbaar.
- **Een CSV-export** van alle workouts en sets, gewoon leesbaar, voor wie zijn
  data ergens anders wil bekijken.

Terugzetten vraagt het bestand, de herstelzin, en dan twee bevestigingen
waarvan de tweede het woord `HERSTEL` laat typen.

## Oefeningen

De catalogus komt uit [free-exercise-db](https://github.com/yuhonas/free-exercise-db),
vrijgegeven onder de Unlicense (publiek domein). 876 oefeningen worden bij de
eerste start in één transactie geïmporteerd.

`tool/build_exercise_seed.dart` haalt de bron op, houdt alleen de velden over
die FitLog opslaat, en vertaalt de spiergroepen en materiaalnamen naar het
Nederlands. De oefeningsnamen blijven Engels: "Barbell Bench Press" is in elke
Nederlandse zaal gangbaarder dan een vertaling. De uitleg per oefening is apart
vertaald en staat alleen in `assets/data/exercises.json`: de tool leest dat
bestand eerst, houdt de vertaling en meldt welke uitleg nieuw of gewijzigd is.

De twee foto's die de bron per oefening heeft - startpositie en eindpositie -
worden door `tool/build_exercise_images.dart` verkleind en samengevoegd tot een
geanimeerde WebP van twee beelden, plus een statische thumbnail. Lijsten tonen
alleen de thumbnail; het oefeningdetail toont de animatie, met tik-om-te-
pauzeren. Dat is de terugval: elke oefening van de app heeft een figuur dat ze
voordoet (`docs/OEFENVIDEO-PLAN.md`), en de foto's verschijnen alleen op een
telefoon die dat niet kan tekenen. Oefeningen zonder beeld en zelfgemaakte oefeningen vallen terug op het
gekleurde spiergroep-icoon.

Bron en licentie staan ook in de app, op het scherm "Over".

## Tests

```
test/calc/          1RM, volume, PR-detectie, schijven, warming-up, streak,
                    eenheden, keypad-invoer, rusttimer, setnummering,
                    PR-ladder
test/security/      sleutelwrapping, herstelzin, sleutelbeheer, lockout
test/db/            SQLCipher werkt echt, verkeerde sleutel faalt, schema,
                    indexen, seeding, migratie v1 -> nu, assets tegen de seed
test/photos/        import, EXIF, compressie, opruimen, back-up-rondrit
test/widget/        keypad, setrij afvinken, rusttimer na afvinken, onboarding
test/integration/   routine -> workout -> geschiedenis -> records,
                    workout verwijderen, warming-ups, PR-pogingen
```

283 tests, allemaal groen.

## Verder lezen

- `docs/DATA_MODEL.md` - tabellen, relaties, indexen, conventies
- `docs/DECISIONS.md` - elke afwijking van de opdracht, met reden
- `NOT_VERIFIED.md` - wat er niet aangetoond is en waarom
