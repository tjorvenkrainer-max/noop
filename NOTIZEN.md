# Notizen zur privaten iPhone-Version (Branch `tjorven-app`)

**Zwischenstand, noch nicht fertig.** Der Code für die Aufgaben 1 bis 7 ist geschrieben, aber noch nicht für iOS gebaut. Es gibt noch keine fertige .ipa.

## Erledigt (Code), auf dem Gerät ungetestet
- **1 WHOOP-Uhr:** Uhr stellen, zurücklesen, begrenzt wiederholen, danach Verlauf laden. Karte unter „Geräte“ mit Uhrstatus, Abweichung, Firmware, letzten Daten, Knopf „Uhr neu stellen“ und Protokoll.
- **2 Wecker:** WHOOP-Wecker nur bei bestätigter Uhr, danach zurückgelesen. iPhone-Wecker als Reserve (AlarmKit ab iOS 26, sonst Mitteilung).
- **3 Apple Watch:** Aktion „Watch-Daten übernehmen“ für Kurzbefehle. Anleitung in `KURZBEFEHL.md`. Letzter Sync steht auf „Heute“ und unter „Datenquellen“.
- **4 Zusammenführen:** Die Watch füllt nur Lücken, Quelle steht an jeder Kachel. Apple-HRV füllt nie die WHOOP-Reihe. Der Vitalwerte-Schirm hatte beide HRV-Arten in einem Durchschnitt gemischt, das ist behoben. Ein Watch-Training, das in einem WHOOP-Training liegt, zählt nur einmal.
- **5 Morgenansicht:** Karte oben auf „Heute“. Fehlt ein Wert, steht dort „Keine Daten“. Ein Schnitt erscheint ab 5 Nächten.
- **6 Erinnerung und Akku:** Beides gab es schon. Die Schlaferinnerung richtet sich jetzt nach dem Wecker und dem Schlafziel (einstellbar, Vorgabe 9 Stunden), muss aber beim Wecker eingeschaltet werden. Die Akkuwarnung kommt auf dem iPhone bei 20 % statt 15 %.
- **7 Aufräumen:** Die Karte „Erholungswerte“ ist ausgeblendet, weil Morgenkarte und Kennzahlen dieselben Werte zeigen. Sie lässt sich unter „Anpassen“ zurückholen. Die leere Trainingskarte entfällt, die Abstände sind größer.

## Energiewert (8 bei Erholung 94)
- **Sicher gefunden:** Auf Deutsch hießen zwei verschiedene Werte „Erholung“: „Recovery“ (dasselbe wie Energie) und „Rest“ (Schlafqualität). Die 94 kann also die Schlafqualität sein und die 8 die Energie. Die Kachel heißt jetzt „Energie“.
- **Nicht sicher:** Warum die Energie so niedrig war. Sie hängt zu 55 % an der HRV im Vergleich zur eigenen Basislinie. Bei wenigen Nächten ist die Basislinie sehr eng, dann reicht eine schwächere HRV für einen sehr niedrigen Wert. Die Formel ist deshalb unverändert.

## Annahmen
- Ursache des fehlenden Offline-Speichers (ungültige Uhr) ist nicht bewiesen. Issue 2869 und PR 2976 beschreiben dasselbe Bild bei anderen WHOOP 4.0.
- Uhr gilt bis 5 Sekunden Abweichung als richtig. Höchstens 3 Versuche, höchstens etwa 15 Sekunden, danach laufen Live-Puls und Verlauf trotzdem.
- Der Wecker wird nur bei bestätigter Uhr auf das Band geschrieben.
- Commits laufen unter der GitHub-Noreply-Adresse, damit keine private E-Mail öffentlich wird (nur in diesem Repo eingestellt).

## Bau
- Aufgabe 0: Android und macOS waren grün. Der iOS-Job ist nie gestartet, weil GitHub keinen macOS-26-Rechner frei hatte. Es gibt also keinen Beleg für einen unveränderten iOS-Bau.
- Mehrere Aufgaben werden wegen dieser Wartezeiten gemeinsam gebaut statt einzeln.

## Nächster Schritt
- iOS-Job und Tests für den aktuellen Stand grün bekommen, dann Release anlegen und hier oben verlinken.
