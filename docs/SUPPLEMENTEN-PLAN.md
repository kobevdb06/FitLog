# Supplementen: plan

Opgesteld op 30 november 2026, op vraag van de eigenaar. Status: stap 1 tot 3
gebouwd (DECISIONS 314-316), stap 4 tot 6 nog niet. De antwoorden op de open
beslissingen staan onderaan.

## Wat het moet kunnen

- Je supplementen toevoegen: zelf, of door het aan de coach te zeggen.
- Weten wanneer je wat moet nemen, en hoeveel.
- Afvinken wat je nam, ook vanuit een melding.
- Opvolgen: hoe trouw je ze neemt, en hoelang je voorraad nog meegaat.
- Later: een blok op Start, en eventueel een widget op het startscherm van
  Android.

## Hoe ik het zie

Eén nieuw scherm, **Supplementen**. Bovenaan staat *Vandaag*: wat je vandaag
moet nemen, per moment (ochtend, na je workout, avond), met een rondje om af
te vinken. Daaronder staat *Je supplementen*: elk supplement met zijn dosis,
hoe trouw je het de laatste 30 dagen nam, en hoeveel dagen je voorraad nog
meegaat.

Je komt er op drie manieren:

1. Via een tegel **Supplementen** bij Profiel, naast *Gewicht en maten*.
2. Via een nieuw blok **Supplementen** op Start. Dat is de "widget": je
   vinkt er af zonder het scherm te openen.
3. Via de melding op het moment zelf.

Geen zesde tabblad. De balk heeft er al vijf, en supplementen zijn iets voor
twee keer per dag, niet om de hele dag naar terug te gaan.

### Een supplement

| Veld | Voorbeeld | Opmerking |
|---|---|---|
| Naam | Creatine | Vrije tekst, met suggesties (creatine, vitamine D3, magnesium, omega-3, eiwitshake, ijzer, zink, cafeïne). |
| Dosis | 5 g | Een getal en een eenheid: g, mg, µg, IE, ml, capsule, tablet, schep, druppel. |
| Moment(en) | 08:00, of *na je workout* | Een vast uur of *na je workout*. Meerdere momenten per dag mag, elk met een eigen hoeveelheid. |
| Dagen | Elke dag | Elke dag, alleen op trainingsdagen, of gekozen weekdagen. |
| Met eten | Bij het ontbijt | *Bij het eten*, *nuchter* of *maakt niet uit*. Staat in de melding. |
| Voorraad | 500 g | Optioneel. Gaat bij elk vinkje omlaag met de dosis. Bij weinig over volgt een melding *bijna op*. |
| Kuur | Tot 15 februari | Optioneel. Een einddatum, of een schema met pauze (bv. 8 weken aan, 4 weken af). |
| Notitie | "Merk X, 1 schep = 5 g" | Vrije tekst. |
| Gepauzeerd | — | Blijft bewaard met zijn geschiedenis, maar telt nergens mee. |

### Afvinken

- **Een tik op het rondje** zet het op *genomen*, met het uur waarop.
- **Lang indrukken** geeft drie keuzes: *overgeslagen*, *ander uur* en
  *andere hoeveelheid*.
- **Na je workout** staan op het afsluitscherm van je workout de
  supplementen die bij *na je workout* horen, om meteen af te vinken.
- Een moment dat voorbij is en niet afgevinkt, blijft die dag open staan.
  Het wordt niet vanzelf *gemist*: misschien nam je het wel, en vink je het
  later aan. Pas de dag nadien telt het als niet genomen.

### Meldingen

- Eén melding per moment, voor alle supplementen van dat moment samen:
  *"08:00 · Creatine 5 g, Vitamine D3 1 tablet · bij het ontbijt"*, met de
  knoppen **Genomen** en **Over 30 min**.
- Vink je af vóór het uur, dan komt die melding vandaag niet.
- De melding herhaalt zich elke dag (of op de gekozen weekdagen). Ze stopt
  dus niet als je FitLog een week niet opent.
- **Met een pincode:**
  - De database blijft dicht tot je FitLog opent. Daarom wordt *Genomen*
    eerst apart genoteerd (alleen welk moment en hoe laat, geen namen) en
    pas bij het volgende openen in je logboek gezet.
  - Android vraagt eerst de telefoon te ontgrendelen, net als bij de
    knoppen van de workoutmelding (DECISIONS 263).
  - Of de namen dan in de melding staan, of alleen "Je supplementen van
    08:00", is een beslissing voor de eigenaar (zie onderaan).
- **Bijna op:** een melding één keer, als de voorraad nog zeven dagen
  meegaat.
- **Instellen:** een schakelaar *Supplementen* bij Instellingen, Meldingen.
  Exacte tijden vragen de toestemming *Wekkers en herinneringen*, net als
  het ochtendrapport.

### Opvolgen

Een detailscherm per supplement toont:

- de laatste 30 dagen als bolletjes: genomen, overgeslagen, niet genomen,
  geen dag voor dit supplement;
- hoe trouw je het nam, bijvoorbeeld *"27 van 30 dagen (90%)"*, en je
  huidige reeks;
- de voorraad: *"Nog 23 dagen · op rond 23 december"*;
- de geschiedenis: wanneer je wat nam, met het uur.

### De coach

- **Lezen** (tool `supplements`): wat je neemt, hoe trouw, en je voorraad.
  Zo kan hij er rekening mee houden.
- **Voorstellen** (tool `propose_supplement`): een kaart in het gesprek met
  *Toevoegen* en *Aanpassen*. Er wordt pas iets bewaard als jij tikt, net
  als bij *propose_deload*. Zeg je "ik neem elke ochtend 5 g creatine en
  's avonds magnesium", dan volgen twee kaarten.
- **Grenzen** (een korte regel in de prompt): de dosis komt van jou of van
  het etiket. Bij medicatie, zwangerschap of klachten verwijst de coach
  naar een arts of apotheker. De gegevens gaan alleen naar de coach als hij
  de tool gebruikt, net als je workouts.

### Het blok op Start

Een nieuw blok **Supplementen** voor *Indelen*, in drie groottes:

| Grootte | Toont |
|---|---|
| Eén rij | *"Supplementen · 2 van 4 · volgende 21:00"* |
| Klein (2 kolommen) | De teller van vandaag en het volgende moment, met één knop om dat moment af te vinken. |
| Breed | Het lijstje van vandaag, per moment, met rondjes om af te vinken. |

### Widget op het startscherm van Android (later)

Kan, maar met een kanttekening. Een widget op het startscherm staat buiten
je pincode: wat erop staat, ziet iedereen die je telefoon vasthoudt. Hij zou
daarom alleen een teller en knoppen tonen ("2 van 4 · 21:00"), geen namen,
of namen alleen zonder pincode. Er is native Android-code voor nodig, iets
wat FitLog nu nog niet heeft. Daarom een aparte stap, na de rest.

## Database (schema 67)

- `supplements`: id, naam, eenheid, vorm, met eten, voorraad, voorraad
  eenheid, start, einde, kuur (aan/af in weken), notitie, kleur,
  gepauzeerd, volgorde, aangemaakt, gewijzigd.
- `supplement_moments`: id, supplement, soort (*uur* of *na workout*), uur,
  hoeveelheid, weekdagen (de bestaande `WeekdaySet`), alleen
  trainingsdagen.
- `supplement_intakes`: id, supplement, moment, dag, genomen om (of leeg),
  overgeslagen, hoeveelheid, notitie. Uniek per supplement, moment en dag.

Alles zit in de versleutelde database, en gaat dus vanzelf mee in de
back-up. De CSV-export krijgt een bestand `supplementen.csv` erbij.

## Stappen

Elke stap is los te testen en los uit te brengen.

1. **Basis:** de tabellen, het scherm *Supplementen* (Vandaag en de lijst),
   toevoegen en bewerken, afvinken, de tegel bij Profiel, en de export.
2. **Meldingen:** per moment, *Genomen* en *Over 30 min*, het gedrag met
   een pincode, *na je workout* op het afsluitscherm, en *bijna op*.
3. **Opvolgen:** het detailscherm met de 30 dagen, de trouw en de
   voorraad.
4. **De coach:** de tools `supplements` en `propose_supplement`, en de
   voorstelkaart.
5. **Het blok op Start.**
6. **Later:** de widget op het startscherm van Android, na een eigen
   beslissing.

Bij elke stap: tests eerst, een entry in DECISIONS, en een controle op de
emulator op 360 dp breed met grote tekst.

## Open beslissingen voor de eigenaar

1. **Waar het woont.** Mijn voorstel is een tegel bij Profiel plus het blok
   op Start, geen eigen tabblad. Akkoord?
2. **Het blok op Start.** Verschijnt het vanzelf zodra je je eerste
   supplement toevoegt, of zet je het zelf aan via *Indelen*?
3. **Namen in de melding met een pincode.** Tonen, of alleen "Je
   supplementen van 08:00"?
4. **De coach en doses.** Mag hij zelf een gangbare dosis voorstellen
   (bijvoorbeeld 3 tot 5 g creatine), of alleen overnemen wat jij zegt of
   wat op het etiket staat?
5. **Widget op het startscherm van Android.** Later bouwen, ja of nee, en
   zonder namen?

### Antwoorden (30 november 2026)

1. Akkoord: een tegel bij Profiel plus het blok op Start, geen tabblad.
2. Bij het eerste supplement een kleine pop-up die aanbiedt het blok op
   Start te zetten (stap 5).
3. De namen staan in de melding, ook met een pincode.
4. Vraag je de coach wat je zou moeten nemen, dan mag hij alles
   voorstellen, ook doses.
5. De widget op het startscherm van Android komt later, zonder namen.
