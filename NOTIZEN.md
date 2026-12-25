# Notizen zur privaten iPhone-Version (Branch `tjorven-app`)

## Stand
- Aufgabe 0 (Branch, unveränderter Bau): läuft, siehe Release `testing-latest`
- Aufgabe 1 (WHOOP-Uhr): Code geschrieben, wird gerade gebaut
- Aufgaben 2 bis 7: offen

## Annahmen
- Ursache des fehlenden Offline-Speichers (ungültige Uhr) ist nicht bewiesen. Issue 2869 und PR 2976 beschreiben dasselbe Bild bei anderen WHOOP 4.0.
- Uhr gilt bis 5 Sekunden Abweichung als richtig. Höchstens 3 Versuche, höchstens etwa 15 Sekunden, danach laufen Live-Puls und Verlauf trotzdem.
- Der Wecker wird nur bei bestätigter Uhr auf das Band geschrieben.

## Nächster Schritt
- Tests und iOS-Bau für Aufgabe 1 grün bekommen, dann Release `tjorven-1`
