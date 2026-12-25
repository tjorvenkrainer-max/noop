# Notizen zur privaten iPhone-Version (Branch `tjorven-app`)

## Kurzfassung

**Beste .ipa:** https://github.com/tjorvenkrainer-max/noop/releases/download/testing-latest/NOOP-ios-unsigned-v12.1.0.ipa
(gebaut aus Commit 4bb642a, Branch `startseite-nachthimmel`; `testing-latest` wird vom nächsten Testbau ersetzt. Bleibende Vorversion: `tjorven-1` aus f31eb78)

**Fertig:** Die Aufgaben 1 bis 7 sind programmiert und als iPhone-App gebaut. 2324 App-Tests liefen ohne Fehler, 2 davon wurden übersprungen.

**Ungetestet:** Alles, was ein Gerät braucht: Bluetooth, WHOOP-Uhr, beide Wecker, der Kurzbefehl, AltStore und das Aussehen der neuen Karten. Ob es wirklich funktioniert, kannst nur du feststellen.

### Testliste
1. **Vor dem Update:** In NOOP ein Backup machen. Dann die .ipa mit AltStore über die alte App installieren, die alte nicht löschen.
2. **Uhr:** WHOOP verbinden, „Geräte“ öffnen. Steht dort „Uhr stimmt“? Sonst „Uhr neu stellen“ tippen.
3. **Offline-Speicher:** Bluetooth am iPhone 30 Minuten ausschalten, WHOOP tragen, wieder einschalten. Ist der Puls dieser Zeit später da? Das ist der wichtigste Test.
4. **Wecker:** Tagsüber einen Wecker auf in 5 Minuten stellen, iPhone gesperrt. Prüfe „Wecker bestätigt“, die Vibration und das Klingeln.
5. **Wecker ohne WHOOP:** Dasselbe mit WHOOP außer Reichweite. Der Schalter „Auch auf diesem iPhone klingeln“ muss an sein. Das iPhone muss klingeln.
6. **Kurzbefehl:** `KURZBEFEHL.md` folgen, zuerst nur Schlaf. Zweimal starten: Die Werte dürfen sich nicht verdoppeln.
7. **Morgens:** Stimmen Schlaf, Erholung, HRV und Ruhepuls in der Morgenkarte? Steht die richtige Quelle dabei?
8. **Erinnerung:** Beim Wecker das Schlafziel prüfen (9 Stunden) und die Abend-Erinnerung einschalten.

Verlass dich erst auf den Wecker, wenn Test 4 und 5 geklappt haben. Lass bis dahin den normalen iPhone-Wecker an.

Klappt die Uhr oder der Offline-Speicher nicht, teile das Protokoll aus der Uhr-Karte unter „Geräte“.

## Erledigt (Code), auf dem Gerät ungetestet
- **1 WHOOP-Uhr:** Uhr stellen, zurücklesen, begrenzt wiederholen, danach Verlauf laden. Karte unter „Geräte“ mit Uhrstatus, Abweichung, Firmware, letzten Daten, Knopf „Uhr neu stellen“ und Protokoll.
- **2 Wecker:** WHOOP-Wecker nur bei bestätigter Uhr, danach zurückgelesen. iPhone-Wecker als Reserve (AlarmKit ab iOS 26, sonst Mitteilung).
- **3 Apple Watch:** Aktion „Watch-Daten übernehmen“ für Kurzbefehle. Anleitung in `KURZBEFEHL.md`. Letzter Sync steht auf „Heute“ und unter „Datenquellen“.
- **4 Zusammenführen:** Die Watch füllt nur Lücken, Quelle steht an jeder Kachel. Apple-HRV füllt nie die WHOOP-Reihe. Der Vitalwerte-Schirm hatte beide HRV-Arten in einem Durchschnitt gemischt, das ist behoben. Ein Watch-Training, das in einem WHOOP-Training liegt, zählt nur einmal.
- **5 Morgenansicht:** Karte oben auf „Heute“. Fehlt ein Wert, steht dort „Keine Daten“. Ein Schnitt erscheint ab 5 Nächten.
- **6 Erinnerung und Akku:** Beides gab es schon. Die Schlaferinnerung richtet sich jetzt nach dem Wecker und dem Schlafziel (einstellbar, Vorgabe 9 Stunden), muss aber beim Wecker eingeschaltet werden. Die Akkuwarnung kommt auf dem iPhone bei 20 % statt 15 %.
- **7 Aufräumen:** Die Karte „Recovery Vitals“ ist ausgeblendet, weil Morgenkarte und Kennzahlen dieselben Werte zeigen. Sie lässt sich unter „Anpassen“ zurückholen. Die leere Trainingskarte entfällt, die Abstände sind größer.

## Neue Startseite „Nachthimmel“ (Branch `startseite-nachthimmel`), im Simulator geprüft, auf dem Gerät ungetestet
- Oben links steht auf „Heute“ der Name „Tjorven Krainer“ (zwei Zeilen) statt des Seitentitels (`ownerName` in `LiquidTodayView.swift`), an früheren Tagen weiter der Tag.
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

## Nächster Schritt
- Testliste am Gerät durchgehen und Ergebnisse hier eintragen.
