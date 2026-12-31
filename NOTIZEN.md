# Notizen zur privaten iPhone-Version „Tjorvens App“ (Branch `claude/project-thread-9yvuze`)

## Kurzfassung

**Installiert:** Stand 16fb278 (26.12.2026, 01:11). 2344 App-Tests liefen ohne Fehler, 2 davon wurden übersprungen.

**Gebaut am 31.12.2026, noch nicht installiert:** Stand 3d378ef, mit Ring um die Belastung, Wecker bis zum Doppeltippen, Tagebuch im Menü „Alltag“, Zusammenlegen doppelter Whoop-Einträge und schnellerer Auswertung. 2350 App-Tests ohne Fehler, 2 übersprungen (Lauf 52878686136, `macos-26-intel`). Heute, Schlaf und Wecker im Simulator angeschaut. Am echten Whoop ist nichts davon geprüft. Offen: `Tools/parity_ledger.py` meldet eine Abweichung in der Kotlin/Swift-Buchführung (`test-only-callsite|Packages/StrandAnalytics`), für die iPhone-App ohne Folgen.

**Download:** `testing-latest` enthält gerade keine iPhone-Datei, der alte Link geht deshalb nicht.

**Ungetestet:** Alles, was ein Gerät braucht: Bluetooth, WHOOP-Uhr, beide Wecker, der Kurzbefehl, AltStore und das Aussehen der neuen Karten. Ob es wirklich funktioniert, kannst nur du feststellen.

### Testliste
1. **Vor dem Update:** In NOOP ein Backup machen. Dann die .ipa mit AltStore über die alte App installieren, die alte nicht löschen.
2. **Uhr:** WHOOP verbinden, „Geräte“ öffnen. Steht dort „Uhr stimmt“? Sonst „Uhr neu stellen“ tippen.
3. **Offline-Speicher:** Bluetooth am iPhone 30 Minuten ausschalten, WHOOP tragen, wieder einschalten. Ist der Puls dieser Zeit später da? Das ist der wichtigste Test.
4. **Wecker:** Tagsüber einen Wecker auf in 5 Minuten stellen, iPhone gesperrt. Prüfe „Wecker bestätigt“ und die Vibration.
5. **Schlafenszeichen:** Mehr > Wecker öffnen, „Jetzt ausprobieren“ tippen. Vibriert der Whoop, kommt die Nachricht? Dann um 21:00 mit gesperrtem iPhone.
6. **Kurzbefehl:** `KURZBEFEHL.md` folgen, zuerst nur Schlaf. Zweimal starten: Die Werte dürfen sich nicht verdoppeln.
7. **Morgens:** Stimmen Schlaf, Erholung, HRV und Ruhepuls in der Morgenkarte? Steht die richtige Quelle dabei?
8. **Auslassen:** „Morgen auslassen“ tippen. Steht als nächster Wecker der Tag danach da?

Verlass dich erst auf den Wecker, wenn Test 4 geklappt hat. Lass bis dahin den normalen iPhone-Wecker an.

Klappt die Uhr oder der Offline-Speicher nicht, teile das Protokoll aus der Uhr-Karte unter „Geräte“.

## Erledigt (Code), auf dem Gerät ungetestet
- **1 WHOOP-Uhr:** Uhr stellen, zurücklesen, begrenzt wiederholen, danach Verlauf laden. Karte unter „Geräte“ mit Uhrstatus, Abweichung, Firmware, letzten Daten, Knopf „Uhr neu stellen“ und Protokoll.
- **2 Wecker:** WHOOP-Wecker nur bei bestätigter Uhr, danach zurückgelesen. iPhone-Wecker als Reserve (AlarmKit ab iOS 26, sonst Mitteilung).
- **3 Apple Watch:** Aktion „Watch-Daten übernehmen“ für Kurzbefehle. Anleitung in `KURZBEFEHL.md`. Letzter Sync steht auf „Heute“ und unter „Datenquellen“.
- **4 Zusammenführen:** Die Watch füllt nur Lücken, Quelle steht an jeder Kachel. Apple-HRV füllt nie die WHOOP-Reihe. Der Vitalwerte-Schirm hatte beide HRV-Arten in einem Durchschnitt gemischt, das ist behoben. Ein Watch-Training, das in einem WHOOP-Training liegt, zählt nur einmal.
- **5 Morgenansicht:** Karte oben auf „Heute“. Fehlt ein Wert, steht dort „Keine Daten“. Ein Schnitt erscheint ab 5 Nächten.
- **6 Erinnerung und Akku:** Beides gab es schon. Die Schlaferinnerung richtet sich jetzt nach dem Wecker und dem Schlafziel (einstellbar, Vorgabe 9 Stunden), muss aber beim Wecker eingeschaltet werden. Die Akkuwarnung kommt auf dem iPhone bei 20 % statt 15 %.
- **7 Aufräumen:** Die Karte „Recovery Vitals“ ist ausgeblendet, weil Morgenkarte und Kennzahlen dieselben Werte zeigen. Sie lässt sich unter „Anpassen“ zurückholen. Die leere Trainingskarte entfällt, die Abstände sind größer.

## Große Überarbeitung vom 25.12.2026 (Branch `claude/project-thread-9yvuze`), auf dem Gerät ungetestet
- **Watch und Whoop füllen sich die Lücken:** Hat der Whoop eine Nacht nicht oder mindestens 60 Minuten weniger als die Watch, gilt die ganze Nacht der Watch, sonst immer der Whoop. Von Hand korrigierte Nächte bleiben. Watch-HRV (SDNN) fließt nie in die Whoop-Reihe (RMSSD), deshalb gibt es für eine reine Watch-Nacht keine Erholung. (`WatchNight.swift`)
- **Kurzbefehl:** Ein Textbaustein statt Schleifen, siehe `KURZBEFEHL.md`. Das alte Format geht weiter.
- **Wecker:** Eigene Seite fürs iPhone (`AlarmPlanView.swift`): nächster Wecker, „Morgen auslassen“, „Nur morgen andere Uhrzeit“, Plan pro Wochentag. Ausnahmen gelten pro Datum (`AlarmExceptions.swift`) und verfallen von selbst. Vorgabe ohne frühere Einstellung: Mo bis Fr 6:50, ausgeschaltet. Klingeln am iPhone ist aus, das macht die Uhr-App.
- **Whoop-Wecker mit Reserve:** Meldet das Band 10 Sekunden nach der Weckzeit keinen eigenen Alarm, lässt die laufende App es vibrieren. Meldet es ihn, macht die App 30 Sekunden später weiter. Sie vibriert alle 6 Sekunden, bis jemand doppelt aufs Band tippt oder die App öffnet, höchstens 10 Minuten. Bricht Bluetooth ab, pausiert das nur. Auf der Wecker-Seite lässt sich das mit „Wecker ausprobieren“ testen.
- **Schlafenszeichen:** Jeden Tag 21:00, einstellbar. Die Mitteilung hält iOS bereit, die Vibration schickt die laufende App, höchstens 30 Minuten zu spät. Ersetzt die Erinnerung, die aus Weckzeit und Schlafziel berechnet war. (`BedtimeSignal.swift`)
- **„Protokoll teilen“:** Der Knopf wartete ohne Anzeige auf alle Messreihen der letzten zwei Wochen. Jetzt zeigt er „Wird vorbereitet…“, wartet höchstens 5 Sekunden und meldet einen Fehler. Dass genau das die Ursache war, ist nicht bewiesen.
- **Kurzes Tagebuch:** Fünf Fragen unter Mehr > Alltag und hinter dem Plus, gespeichert wie im ausführlichen Tagebuch. Der Vergleich mit der Erholung erscheint ab 5 Nächten mit und 5 ohne.
- **Ring um die Belastung:** Voll bei 100. Der hellere Abschnitt zeigt das Ziel des Tages aus der Erholung (`EffortTarget.swift`, dieselben Bereiche wie in der gekoppelten Ansicht). Ohne Erholung für den Tag gibt es kein Ziel.
- **Schlaf-Seite:** Steht dort eine ältere Nacht, heißt es jetzt „Nacht auf Fr. 25. Dez.“ statt „letzte Nacht geschlafen“ (`sleepNightIsCurrent` in `SleepView.swift`).
- **Gespeicherte Nacht bleibt erhalten:** Findet eine spätere Auswertung desselben Tages keinen Schlaf mehr, übernimmt der Tag die schon gespeicherte Nacht (`StoredNight.swift`). Vorher zeigte die Schlaf-Seite 8h 33m, im Diagramm und in den Werten fehlte die Nacht. Warum die spätere Auswertung sie nicht mehr findet, ist offen, dafür braucht es das Protokoll.
- **Warum Nächte fehlten (gefunden am 26.12.2026):** Der Whoop stand zweimal in der App, beide Einträge mit derselben Bluetooth-Kennung (neu gekoppelt im Dezember). Neue Werte landeten beim alten Eintrag, die Auswertung las nur den aktiven. Im Protokoll sah jede der 49 Auswertungen des Tages deshalb dieselben 3687 Pulswerte. Jetzt gehen neue Werte an den aktiven Eintrag (`SourceIdentity.swift`), und die App führt die Einträge selbst zusammen: Der älteste bleibt, die Messwerte der anderen ziehen in Zwei-Stunden-Schritten um (`SameStrapFold.swift`). Zwei Whoops mit verschiedener Kennung bleiben getrennt. Auf Android sind nur die Zuordnung und die Abfrage unten nachgezogen, nicht das Zusammenführen.
- **Auswertung schneller:** Eine Auswertung dauerte rund 4 Minuten, an diesem Tag zusammen über 3 Stunden. Vermutlich ging die meiste Zeit in eine einzige Abfrage, die pro Tag alle Herzschläge durchging. Mit dem passenden Index braucht sie am Backup vom 29.11. unter 1 ms statt 210 ms. Auf dem iPhone noch nicht gemessen.
- **Hinweis „wird berechnet“:** War am selben Morgen schon eine Auswertung fertig und hat keine Nacht gefunden, steht dort „noch kein Schlaf erkannt, die App prüft gerade nochmal“.
- **Sonst:** Name „Tjorvens App“ (Bundle-ID unverändert, sonst gingen die Daten verloren), Mond-Symbol, kürzeres Menü mit „Erweitert“, Wochenrückblick, Widget „Schlaf und Erholung“, Nachtbild auf allen Seiten im dunklen Modus.
- **Geprüft:** 2344 App-Tests ohne Fehler, 2 übersprungen (Lauf 51859583680 auf Intel, dort ohne App-Fenster, weil dem Rechner die Grafik fehlt). Seiten im Simulator angeschaut. Das gilt für den Stand 989aff1, die Änderungen danach sind ungeprüft.
- **Ungeprüft:** Vibration, Wecker und 21-Uhr-Zeichen am echten Whoop, Kurzbefehl mit echten Watch-Daten.
- Neue Texte gibt es nur auf Englisch und Deutsch, Android ist nicht nachgezogen. Die Prüfungen dafür (`i18n_audit`, Paritäts-Liste) sind deshalb rot.

## Neue Startseite „Nachthimmel“ (Branch `startseite-nachthimmel`), im Simulator geprüft, auf dem Gerät ungetestet
- Oben links steht auf „Heute“ der Name „Tjorven“ statt des Seitentitels (`ownerName` in `LiquidTodayView.swift`), an früheren Tagen weiter der Tag.
- Darunter auf dem Nachtbild: Schlafdauer, Abstand zum Ziel und ein Streifen von Einschlafen bis Aufwachen (je heller, desto tiefer der Schlaf). Danach eine Karte mit Erholung, HRV, Ruhepuls und Belastung. Die Karte „Dein Morgen“, die drei Ringe und der NOOP-Schriftzug entfallen. Tipps und 30-Tage-Schnitte der alten Karte gibt es damit nicht mehr.
- „Keine Daten“ trotz erkannter Nacht: Die Nacht wird zuerst gespeichert, die Tageswerte folgen erst am Ende derselben Auswertung. Die Seite liest jetzt auch die gespeicherte Nacht. Am Gerät nicht nachgestellt, die Ursache ist aus dem Code abgeleitet.
- Auf Deutsch heißt „Charge“ jetzt überall „Erholung“ und „Rest“ überall „Schlafqualität“. Android hat die alten Namen.
- Das Nachtbild ersetzt auf „Heute“ den Tageszeit-Himmel, auch wenn der Schalter dafür an ist. Ein eigenes Hintergrundbild hat Vorrang.

## Energiewert (8 bei Erholung 94)
- **Sicher gefunden:** Auf Deutsch hießen zwei verschiedene Werte „Erholung“: „Recovery“ (dasselbe wie Energie) und „Rest“ (Schlafqualität). Die 94 kann also die Schlafqualität sein und die 8 die Energie. Die Kachel hieß danach „Energie“, seit der neuen Startseite „Erholung“.
- **Nicht sicher:** Warum die Energie so niedrig war. Sie hängt zu 55 % an der HRV im Vergleich zur eigenen Basislinie. Bei wenigen Nächten ist die Basislinie sehr eng, dann reicht eine schwächere HRV für einen sehr niedrigen Wert. Die Formel ist deshalb unverändert.

## Annahmen
- Ursache des fehlenden Offline-Speichers (ungültige Uhr) ist nicht bewiesen. Issue 2869 und PR 2976 beschreiben dasselbe Bild bei anderen WHOOP 4.0.
- Uhr gilt bis 5 Sekunden Abweichung als richtig. Höchstens 3 Versuche, höchstens etwa 15 Sekunden, danach laufen Live-Puls und Verlauf trotzdem.
- Der Wecker wird nur bei bestätigter Uhr auf das Band geschrieben.
- Commits laufen unter der GitHub-Noreply-Adresse, damit keine private E-Mail öffentlich wird (nur in diesem Repo eingestellt).

## Bau
- Aufgabe 0: Der unveränderte iOS-Bau ist nie gelaufen, weil GitHub keinen Mac frei hatte. Android und macOS waren grün. Danach habe ich gleich den neuen Stand gebaut.
- Abweichung vom Auftrag: ein gemeinsames Release statt eines pro Aufgabe, wegen der langen Wartezeiten auf Mac-Rechner.
- Der iOS-Job läuft jetzt mit Xcode 26.3 auf ARM- und Intel-Macs (`fork-testing-build.yml`). Einer von beiden reicht. „The job was not acquired“ heißt nur, dass kein Rechner frei war: den Lauf neu starten.
- Paket-Tests (Lauf 51712343049): WhoopProtocol, StrandAnalytics, StrandImport, OuraProtocol, PolarProtocol und Backfill sind grün. WhoopStore, StrandDesign, NoopLocalAccess und SleepBench bekamen in vier Anläufen keinen Mac und sind ungeprüft. SleepPSG war in einem früheren Lauf grün.
- In `tools-python` ist ein Test rot: Für „frühere Nacht“ fehlen weitere Sprachen. Gewollt sind nur Englisch und Deutsch.
- Die .ipa fordert wie das Original HealthKit an. Daran habe ich nichts geändert, und die neuen Funktionen brauchen es nicht.

## Tests ohne GitHub
- WhoopStore und StrandAnalytics laufen auch auf Linux: offizielles Swift-Paket (Docker-Image `swift:6.1-noble`) und ein SQLite mit `SQLITE_ENABLE_SNAPSHOT`, siehe `docs/BUILD.md`. Stand 26.12.2026: 644 Tests in WhoopStore ohne Fehler, StrandAnalytics ebenfalls ohne Fehler. Die App selbst (SwiftUI, Bluetooth) lässt sich so nicht bauen, dort ist nur die Schreibweise geprüft.

## Nächster Schritt
- Nach der Installation prüfen: Gibt es nur noch einen Whoop unter „Geräte“, und sind die älteren Nächte da?
- Testliste am Gerät durchgehen und Ergebnisse hier eintragen.
