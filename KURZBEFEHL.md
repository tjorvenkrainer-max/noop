# Apple Watch mit Tjorvens App verbinden (Kurzbefehl)

Die App darf mit einer kostenlosen Apple-ID nicht selbst auf Apple Health zugreifen. Die App **Kurzbefehle** darf das. Dieser Kurzbefehl liest die Watch-Daten aus Health und gibt sie an die App weiter.

**Einmal bauen dauert etwas, danach läuft es von allein.** Fang mit Schritt 1 bis 4 an (nur Schlaf) und teste. Wenn das klappt, ergänze den Rest.

> Die Namen der Aktionen können je nach iOS-Version leicht anders heißen. Ich konnte die Anleitung nicht am iPhone ausprobieren. Wenn etwas anders heißt, nimm das ähnlichste und notiere es.

## So funktioniert es

Du baust **einen** Textbaustein. Für jede Art von Daten gibt es darin einen Block mit drei Teilen: Werte, Start, Ende. Eine Schleife brauchst du nicht.

## Teil A: Schlaf (zuerst bauen)

### Schritt 1: Kurzbefehl anlegen
1. Öffne die App **Kurzbefehle**.
2. Tippe oben rechts auf **+**.
3. Tippe oben auf den Namen und nenne ihn **Watch zur App**.

### Schritt 2: Schlaf suchen
1. Suche unten die Aktion **Health-Messungen suchen** und tippe sie an.
2. Wähle als Art der Messung **Schlaf** (oder „Schlafanalyse“).
3. Tippe auf **Filter hinzufügen**: **Startdatum** – **ist in den letzten** – **2** – **Tagen**.
4. Tippe noch einmal auf **Filter hinzufügen**: **Quelle** – **ist** – deine **Apple Watch**.
5. **Limit** bleibt aus.

### Schritt 3: Textbaustein
1. Suche die Aktion **Text** und füge sie hinzu.
2. Schreibe genau das hinein, jedes Wort in eine eigene Zeile:

```
schlaf
werte

start

ende

```

3. Setze den Cursor in die leere Zeile unter **werte**. Tippe über der Tastatur auf **Health-Messungen**. Tippe dann im Text auf diese Variable und wähle **Wert**.
4. In die leere Zeile unter **start** kommt dieselbe Variable mit **Startdatum**. Stelle das **Datumsformat** auf **ISO 8601** und schalte **ISO-8601-Zeit einbeziehen** ein.
5. In die leere Zeile unter **ende** kommt sie mit **Enddatum**, mit demselben Datumsformat.

### Schritt 4: An die App schicken und testen
1. Suche die Aktion **Watch-Daten übernehmen** (von Tjorvens App) und füge sie hinzu.
2. Tippe auf **Daten** und wähle den **Text** aus Schritt 3.
3. Tippe unten rechts auf **Abspielen** (▶).
4. Beim ersten Mal fragt das iPhone nach Erlaubnis. Tippe auf **Immer erlauben**.
5. Öffne die App: **Mehr > Geräte und Daten > Datenquellen**. Bei **Apple Watch per Kurzbefehl** stehen Uhrzeit und Menge.

## Teil B: Weitere Werte

Für jede Art fügst du **über** dem Textbaustein noch einmal **Health-Messungen suchen** ein, mit denselben zwei Filtern. Im selben Text kommt dann unten ein weiterer Block mit `werte`, `start` und `ende` dazu.

| Art der Messung | Erste Zeile im Block | Zusätzlich einstellen |
|---|---|---|
| Ruheherzfrequenz | `ruhepuls` | nichts |
| Herzfrequenzvariabilität | `hrv` | nichts |
| Schritte | `schritte` | **Gruppieren nach: Tag** |
| Herzfrequenz | `puls` | **Gruppieren nach: Stunde** |
| Handgelenktemperatur | `temperatur` | nichts, falls angeboten |
| Trainings (Aktion **Trainings suchen**) | `workout` | bei `werte` die **Trainingsart** wählen |

**Wichtig bei Schritten:** Ohne den Filter auf die Apple Watch zählt Health Watch und iPhone, und die Zahl wird zu hoch.

## Teil C: Automatisch starten

Health ist bei gesperrtem iPhone nicht lesbar. Deshalb startet der Kurzbefehl, wenn du die App öffnest, denn dann ist das iPhone entsperrt.

1. Öffne **Kurzbefehle** und tippe unten auf **Automation**.
2. Tippe auf **+** (oder **Neue Automation**).
3. Wähle **App**.
4. Wähle bei **App** **Tjorvens App**. Lass nur **Wird geöffnet** angehakt.
5. Wähle **Sofort ausführen**. Schalte **Bei Ausführung benachrichtigen** aus.
6. Tippe auf **Weiter** und wähle **Watch zur App**.

## Wenn etwas nicht klappt

| Meldung oder Problem | Was tun |
|---|---|
| „Keine Watch-Daten empfangen“ | iPhone entsperren. In **Einstellungen > Apps > Health > Datenzugriff** prüfen, ob **Kurzbefehle** lesen darf. |
| „Keine der … Zeilen war lesbar“ | Stehen `werte`, `start` und `ende` jeweils allein in einer Zeile? Ist das Datumsformat ISO 8601? |
| „… Zeilen übersprungen, erste: Zeile …“ | Der Rest wurde übernommen. Beginnt dort ein Block, dann haben Werte, Start und Ende nicht gleich viele Einträge. |
| „NOOP ist noch nicht bereit“ | App öffnen, kurz warten, Kurzbefehl noch einmal starten. |
| Aktion der App fehlt | App einmal öffnen, dann Kurzbefehle ganz schließen und neu öffnen. |

## Gut zu wissen

- Mehrfach senden ist harmlos. Es entstehen keine doppelten Einträge.
- WHOOP bleibt die Hauptquelle. Die Watch füllt Lücken. Hat die Watch in einer Nacht mindestens eine Stunde mehr Schlaf erfasst, zählt die Watch-Nacht.
- Der alte Aufbau mit Schleife und Semikolons funktioniert weiter.
- Die HRV der Watch (SDNN) und die von WHOOP (RMSSD) werden nie verrechnet. Jede hat ihren eigenen Durchschnitt.
- Alles bleibt auf deinem iPhone.
