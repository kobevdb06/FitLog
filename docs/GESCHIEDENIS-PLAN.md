# Plan: Geschiedenis bewerken, slim vervangen, zoeken

Status: **goedgekeurd door de eigenaar** (21 december 2026). Alle drie de stukken zijn gebouwd.

## Waarom

De eigenaar wil FitLog beter maken voor zichzelf in de gym. Drie dingen kosten nu moeite of
kunnen niet: een vergeten training toevoegen of een oude verbeteren, tijdens de workout een
vervanger vinden, en een oude training terugvinden.

**Wel:** de drie stukken hieronder, elk los te bouwen en te gebruiken.
**Niet:** importeren uit andere apps, startroutines, een Nederlandse catalogus, zelf bedachte
alternatieven door de coach.
**Mislukt als:** er ooit een record of volume staat van een set die niet gedaan is, of als
annuleren toch iets verandert.

## Aanpak

| Aanpak | Afweging |
|---|---|
| **A. Eén bewerkscherm met een concept (gekozen)** | Toevoegen en verbeteren werken hetzelfde; annuleren verandert niets. Kost een nieuw scherm. |
| B. Het workoutscherm hergebruiken | Vertrouwd, maar vast aan de ene lopende workout, de rusttimer en de melding. |
| C. Het detailscherm uitbreiden | Minste werk, maar elke tik wordt meteen bewaard. |

De eigenaar koos A op 21 december 2026. Punten met *(voorstel)* zijn keuzes van de
developer, niet van de eigenaar.

## Stuk 1: toevoegen en bewerken

```
 ×  Training toevoegen              Bewaren
 Naam        Push A
 Datum       vr 18 december
 Begonnen    18:30        Duur  1 u 10 min
 ------------------------------------------
 Bench Press                             ⋮
   1    60 kg × 10                      [x]
   2    60 kg × 8                       [ ]
   + Set toevoegen
 ------------------------------------------
 + Oefening toevoegen      Alles afvinken
```

**Openen**
- **+** in Geschiedenis, ook als er nog geen trainingen zijn. Eerst kies je een routine of
  *Leeg beginnen*. Een routine vult haar oefeningen en geplande sets in, niet afgevinkt.
- *Bewerken* in het menu van een oude training opent hetzelfde scherm met die training.
- De lopende workout is hier nooit te bewerken. Er mag er wel een lopen.

**Bewerken**
- Naam, datum, starttijd, duur en notitie.
- Oefeningen toevoegen, verwijderen en verplaatsen; sets toevoegen, wijzigen, verwijderen en
  af- of uitvinken. Invullen gaat met het toetsenblok van de app en de kolommen die bij de
  oefening horen.
- Een nieuwe set neemt de waarden van de set erboven over, niet afgevinkt *(voorstel)*.
- Supersets, één arm per keer, PR-pogingen en soorten sets blijven zoals ze waren. Ze zijn hier
  niet aan te maken *(voorstel)*.

**Bewaren**
- Bij een **nieuwe** training vallen sets die niet afgevinkt zijn weg, en oefeningen zonder
  sets ook. Bij een **bestaande** blijven niet-afgevinkte en overgeslagen sets staan, tenzij je
  ze zelf verwijdert.
- Minstens één afgevinkte set is nodig. Een afgevinkte set heeft reps, een tijd of een afstand.
- Het einde ligt niet in de toekomst; de duur is 1 minuut tot 12 uur *(voorstel)*.
- Alles gaat in één transactie. Mislukt er iets, dan blijft alles zoals het was en blijft het
  scherm open met je invoer.
- Terug met wijzigingen vraagt eerst *Wijzigingen weggooien?*. Sluit Android de app, of gaat FitLog op
  slot, voor je bewaart, dan is de invoer weg.

**Wat volgt uit bewaren**
- Totalen en records worden opnieuw berekend. Voor de records tellen de oefeningen van vóór
  én na de wijziging.
- `completed_at` blijft leeg bij een training achteraf, zodat een record de datum van de
  training krijgt. Verschuift een bestaande training, dan schuiven de gevulde tijden evenveel
  mee.
- *Laatst gedaan* wordt voor de routine opnieuw bepaald (`refreshLastPerformed`), zodat een
  oude training haar niet terugzet.
- Een routine uit een schema telt als gedaan (`plan_session_id`), zoals bij een gewone start.
- Valt een nieuwe training in een deloadweek, dan telt ze als deload *(voorstel)*. Bij een
  bestaande verandert dat kenmerk niet.
- Er start geen rusttimer, geen melding en geen vraag aan de coach.

**Health Connect**, alleen met schrijven aan
- Een nieuwe training volgt de bestaande regel: ze gaat mee als ze hoogstens een maand oud is.
- Veranderen datum of duur van een training die er al in stond, dan gaat de oude eruit en komt
  de nieuwe erin, ook als ze ouder is dan een maand.
- Lukt het verwijderen niet, dan wordt er geen tweede geschreven. De training is wel bewaard,
  en FitLog zegt dat Health Connect niet bijgewerkt is.
- Bij een andere datum of tijd vervalt de gemeten hartslag, want die hoort bij het oude
  tijdstip *(voorstel)*.

## Stuk 2: slim vervangen

- Bij *Oefening vervangen*, in de workout en in een routine, staat bovenaan **Zelfde spier**:
  hoogstens tien oefeningen met dezelfde hoofdspier.
- Volgorde: eerst wat je het afgelopen jaar deed, het vaakst bovenaan; dan hetzelfde materiaal;
  dan op naam.
- Wat al in de training zit of gearchiveerd is, staat er niet bij. Zonder passende oefening is
  er geen kop.
- Zoek of filter je, dan verdwijnt het blok en werkt de lijst zoals nu.

## Stuk 3: zoeken in Geschiedenis

- Een vergrootglas opent een zoekveld. Het zoekt in al je trainingen op naam van de training,
  naam van de oefening en notities, zonder op hoofdletters te letten.
- Tijdens het zoeken maakt de kalender plaats voor de resultaten, nieuwste eerst. Onder een
  training staat welke oefening paste. Sluiten brengt de kalender terug.
- `%` en `_` zijn gewone tekens. Zonder resultaat staat er *Niets gevonden voor "..."*.

## Techniek

- Geen wijziging aan het databaseschema en geen nieuwe pakketten.
- Het concept is een gewone Dart-klasse in `lib/core/db/past_workout.dart`, want de DAO
  bewaart het en `core` mag geen feature importeren. Het scherm staat in
  `lib/features/history/presentation/`. Eén nieuwe methode in `WorkoutsDao` bewaart het.
- Bestaande rijen houden hun id, zodat records en markeringen blijven kloppen.
- `test/architecture_test.dart` blijft groen zonder nieuwe paren.
- `workout_detail_screen.dart` houdt zijn snelle correctie: een tik op een set werkt als nu.

## Bouwen en testen

Volgorde: stuk 1, 2, 3. Per stuk eerst de tests en daarna de code, met een regel in
DECISIONS en waar nodig in de handleiding.

- **Database:** nieuw en bestaand bewaren, datum verschuiven, een oefening met een record
  verwijderen, een fout halverwege, een oude training die *Laatst gedaan* niet terugzet, en een
  sessie uit een schema.
- **Health Connect:** met een nepbron, ook als verwijderen mislukt.
- **Schermen:** 360dp breed met tekstgrootte 1,4, annuleren, en een lege geschiedenis.
- **Op het oog:** alleen op de emulator, nooit op de gsm van de eigenaar.

### Stappen van stuk 1

- [x] **Database.** `PastWorkout`, `PastExercise` en `PastSet` in `lib/core/db/past_workout.dart`,
  met `PastWorkout.of(WorkoutDetail)`, `PastWorkout.fromRoutine(RoutineDetail, ...)` en
  `String? problem(DateTime now)`; `WorkoutsDao.savePastWorkout(PastWorkout, {now})` geeft een
  `SavedPastWorkout` terug (id, of de tijd veranderde, en het oude Health Connect-id met zijn
  tijden). Test: `test/db/past_workout_test.dart`.
- [x] **Health Connect.** `HealthImport.moveWorkout` en `HealthSync.moveWorkout` geven `false` als
  de oude blijft staan. `HistoryActions.savePast` bewaart en laat Health Connect volgen. Test:
  `test/health/past_workout_health_test.dart`.
- [x] **Scherm.** `PastWorkoutScreen` met de routes `geschiedenis/nieuw?routine=` en
  `geschiedenis/:id/bewerken`, boven de tabs zoals de routine-editor; de + en *Bewerken*. Test:
  `test/widget/past_workout_screen_test.dart`, met 360dp en tekstgrootte 1,4.
- [x] **Afronden.** DECISIONS 343, de handleiding, `flutter analyze`, alle tests, en kijken op de
  emulator.

Waar het kan misgaan, en dus een test heeft: een oude workout van meer dan 12 uur (vergeten af
te ronden) blijft te bewerken; een deload van vorige maand terwijl er een nieuwe gepland is; een
routine die weg is voor je bewaart; een training die intussen verwijderd is; een oude afgevinkte
set zonder waarden.

Een nieuwe versie bouwen, op de gsm zetten of publiceren hoort niet bij dit plan.
