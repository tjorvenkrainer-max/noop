# Apple Watch mit NOOP verbinden (Kurzbefehl)

NOOP darf mit einer kostenlosen Apple-ID nicht selbst auf Apple Health zugreifen. Die App **Kurzbefehle** darf das. Dieser Kurzbefehl liest die Watch-Daten aus Health und gibt sie an NOOP weiter.

**Einmal bauen dauert etwas, danach läuft es von allein.** Fang mit Schritt 1 bis 4 an (nur Schlaf) und teste. Wenn das klappt, ergänze den Rest.

> Die Namen der Aktionen können je nach iOS-Version leicht anders heißen. Ich konnte die Anleitung nicht am iPhone ausprobieren. Wenn etwas anders heißt, nimm das ähnlichste und notiere es.

## So sieht das Format aus

Eine Zeile pro Messwert, die Teile mit Semikolon getrennt:

```
art;wert;start;ende
```

Beispiele:

```
schlaf;Tief;2026-01-10T01:00:00+01:00;2026-01-10T01:40:00+01:00
puls;62;2026-01-10T06:00:00+01:00;2026-01-10T07:00:00+01:00
schritte;8421;2026-01-10T00:00:00+01:00;2026-01-11T00:00:00+01:00
workout;Laufen;2026-01-10T17:00:00+01:00;2026-01-10T17:45:00+01:00
```

Erlaubte Arten: `schlaf`, `puls`, `ruhepuls`, `hrv`, `schritte`, `temperatur`, `workout`.

## Teil A: Schlaf (zuerst bauen)

### Schritt 1: Kurzbefehl anlegen
1. Öffne die App **Kurzbefehle**.
2. Tippe oben rechts auf **+**.
3. Tippe oben auf den Namen und nenne ihn **Watch zu NOOP**.

### Schritt 2: Schlaf suchen
1. Tippe unten auf das Suchfeld und suche **Health-Messungen suchen**. Tippe die Aktion an.
2. Tippe auf das Wort für die Art der Messung und wähle **Schlaf** (oder „Schlafanalyse“).
3. Tippe auf **Filter hinzufügen**. Stelle ein: **Startdatum** – **ist in den letzten** – **2** – **Tagen**.
4. Tippe noch einmal auf **Filter hinzufügen**. Stelle ein: **Quelle** – **ist** – deine **Apple Watch**.
5. **Limit** bleibt aus.

### Schritt 3: Jede Messung in eine Zeile verwandeln
1. Suche die Aktion **Mit jedem wiederholen** und füge sie hinzu. Dort muss **Health-Messungen** stehen.
2. Suche die Aktion **Text** und füge sie hinzu. Ziehe sie **zwischen** „Wiederholen“ und „Wiederholen beenden“.
3. Schreibe in das Textfeld: `schlaf;`
4. Tippe über der Tastatur auf die Variable **Wiederholungsobjekt**. Tippe dann im Text auf sie und wähle **Wert**.
5. Schreibe `;`
6. Füge wieder **Wiederholungsobjekt** ein, tippe darauf und wähle **Startdatum**. Stelle das **Datumsformat** auf **ISO 8601** und schalte **ISO-8601-Zeit einbeziehen** ein.
7. Schreibe `;`
8. Füge noch einmal **Wiederholungsobjekt** ein, wähle **Enddatum** und stelle dasselbe Datumsformat ein.

Im Textfeld steht jetzt: `schlaf;` Wert `;` Startdatum `;` Enddatum

### Schritt 4: An NOOP schicken und testen
1. Suche ganz unten, **nach** „Wiederholen beenden“, die Aktion **Text** und füge sie hinzu.
2. Füge dort die Variable **Wiederholungsergebnisse** ein.
3. Suche die Aktion **Watch-Daten übernehmen** (von NOOP) und füge sie hinzu.
4. Tippe auf **Daten** und wähle den **Text** aus Punkt 2.
5. Tippe unten rechts auf **Abspielen** (▶).
6. Beim ersten Mal fragt das iPhone, ob der Kurzbefehl Health lesen und Daten an NOOP geben darf. Tippe auf **Immer erlauben**.
7. Öffne NOOP und gehe zu **Datenquellen**. Bei **Apple Watch per Kurzbefehl** stehen Uhrzeit und Menge der letzten Übernahme.

## Teil B: Weitere Werte ergänzen

Für jede Art baust du dieselben Bausteine noch einmal ein: **Health-Messungen suchen**, **Mit jedem wiederholen**, darin ein **Text**. Setze sie **über** den letzten Text aus Schritt 4. Die Filter sind immer gleich: Startdatum in den letzten 2 Tagen, Quelle ist deine Apple Watch.

| Art der Messung in Health | Text beginnt mit | Zusätzlich einstellen |
|---|---|---|
| Schritte | `schritte;` | **Gruppieren nach: Tag** |
| Herzfrequenz | `puls;` | **Gruppieren nach: Stunde** (sonst dauert es sehr lange) |
| Ruheherzfrequenz | `ruhepuls;` | nichts |
| Herzfrequenzvariabilität | `hrv;` | nichts |
| Handgelenktemperatur (Schlaf) | `temperatur;` | nichts, falls angeboten |

Der Rest der Zeile ist immer gleich: Wert `;` Startdatum `;` Enddatum.

**Wichtig bei Schritten:** Ohne den Filter auf die Apple Watch zählt Health Watch und iPhone, und die Zahl wird zu hoch.

**Danach:** Gehe zum letzten **Text** aus Schritt 4 und füge dort die **Wiederholungsergebnisse** jedes Blocks ein, jeweils in eine **eigene Zeile**.

### Workouts
1. Suche die Aktion **Trainings suchen** (oder „Workouts suchen“). Gibt es sie bei dir nicht, lass Workouts weg.
2. Filter: Startdatum in den letzten 2 Tagen.
3. Darunter **Mit jedem wiederholen** mit einem **Text**: `workout;` Trainingsart `;` Startdatum `;` Enddatum
4. Füge auch diese Wiederholungsergebnisse unten in den letzten Text ein.

## Teil C: Automatisch starten

Health ist bei gesperrtem iPhone nicht lesbar. Deshalb startet der Kurzbefehl, wenn du NOOP öffnest, denn dann ist das iPhone entsperrt.

1. Öffne **Kurzbefehle** und tippe unten auf **Automation**.
2. Tippe auf **+** (oder **Neue Automation**).
3. Wähle **App**.
4. Wähle bei **App** die App **NOOP**. Lass nur **Wird geöffnet** angehakt.
5. Wähle **Sofort ausführen**. Schalte **Bei Ausführung benachrichtigen** aus.
6. Tippe auf **Weiter** und wähle **Watch zu NOOP**.

## Wenn etwas nicht klappt

| Meldung oder Problem | Was tun |
|---|---|
| „Keine Watch-Daten empfangen“ | iPhone entsperren. In **Einstellungen > Apps > Health > Datenzugriff** prüfen, ob **Kurzbefehle** lesen darf. |
| „Keine der … Zeilen war lesbar“ | Steht wirklich `art;wert;start;ende` da? Prüfe Semikolons und das Datumsformat ISO 8601. |
| „… Zeilen übersprungen, erste: Zeile …“ | Der Rest wurde übernommen. Sieh dir die genannte Zeile an. |
| „NOOP ist noch nicht bereit“ | NOOP öffnen, kurz warten, Kurzbefehl noch einmal starten. |
| Aktion von NOOP fehlt | NOOP einmal öffnen, dann Kurzbefehle ganz schließen und neu öffnen. |

## Gut zu wissen

- Mehrfach senden ist harmlos. Es entstehen keine doppelten Einträge.
- WHOOP bleibt die Hauptquelle. Die Watch füllt nur Lücken.
- Die HRV der Watch (SDNN) und die von WHOOP (RMSSD) werden nie verrechnet. Jede hat ihren eigenen Durchschnitt.
- Alles bleibt auf deinem iPhone.
