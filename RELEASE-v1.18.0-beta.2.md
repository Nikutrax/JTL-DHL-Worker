# JTL Shipping Worker v1.18.0-beta.2 – Release-Entwurf

## DHL Packstation und Postfiliale

Der Worker erkennt Stationsadressen automatisch aus der bestehenden JTL-CSV. Keine neuen CSV-Spalten erforderlich.

| JTL-Feld | Packstation (fiktiv) | Postfiliale (fiktiv) |
| --- | --- | --- |
| Strasse | Packstation | Postfiliale |
| Hausnummer | 152 | 502 |
| Adresszusatz | 123456789 | 123456789 |
| PLZ | 12345 | 12345 |
| Ort | Musterstadt | Musterstadt |
| LandISO | DE | DE |

Vor- und Nachname des registrierten Empfängers sind erforderlich. Die Beispiele sind ausschließlich Formatbeispiele, keine bestätigten DHL-Adressen.

- Packstation wird als lockerID, Postfiliale/Paketshop als retailID übertragen; Postnummer separat als postNumber.
- Lokale Prüfung: deutsche PLZ, Stationsnummer, Postnummer und widersprüchliche Nummern.
- DHL-Validierungswarnungen bei Stationsadressen stoppen die Buchung vor der Reservierung.
- Standardadressen bleiben im bisherigen Format.
- GUI: neuer Bereich DHL Stationen mit rein lokaler Formatprüfung; keine API, Buchung oder dauerhafte Speicherung.
- Sandbox und Produktion benötigen weiterhin getrennte Export-, Status- und sonstige Arbeitsverzeichnisse.

## Prüfstand

Die zugrunde liegende private Hybrid-Implementierung wurde am 07.12.2026 mit einer echten Packstation-Sendung einschließlich Label und JTL-Trackingimport erfolgreich erprobt. Postfiliale, Standardadresse und Warnungssperre wurden in deren Sandbox geprüft. Keine echten Kundendaten oder Labels werden veröffentlicht.

Der öffentliche Port auf den Multicarrier-Entwicklungszweig ist separat zu testen. Offline-Test: `powershell.exe -NoProfile -File tests/Test-DhlStationAddresses.ps1`. Zusätzlich Windows-Syntaxprüfung, GUI-Start in Light/Dark Mode, isolierte DHL-Sandbox und bestehende Carrier-/OTTO-Regressionstests durchführen. GLS bleibt gesperrt. Kein allgemeiner Produktionsnachweis für diesen öffentlichen Stand.

## Installation und Freigabe

Entwicklungsstand, noch kein veröffentlichtes Release. Stabile Installation nicht überschreiben. Erst nach bestandenen Tests als Vorabversion freigeben. Siehe GUI/INSTALLATION-DE.md. Kostenloses Community-Projekt, keine offizielle Software von DHL oder JTL.

## Programmname

`JTL-Shipping-Worker.ps1` ist der neue Einstieg. `JTL-DHL-Worker.ps1` bleibt als Kompatibilitätsstarter im Paket. Beide Dateien gemeinsam bereitstellen; bestehende Produktionsaufgaben nicht automatisch ändern.
