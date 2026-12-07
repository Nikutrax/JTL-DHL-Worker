# JTL Shipping Worker v1.18.0-beta.2 – Release-Kandidat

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

Der öffentliche Port wurde am 07.12.2026 auf einem Windows-Client offline geprüft: 62 PowerShell-Dateien ohne Syntaxfehler, sieben Stationsadressfälle, Buchungs-/Reservierungsschutz und Kompatibilitätsstarter, Versandartenfreigaben, WPF- und Installationstest sowie DHL-/GLS-Adapter- und Carrier-Mocktests bestanden. Siehe [Abnahmeprotokoll](docs/ACCEPTANCE-v1.18.0-beta.2-DE.md). Die isolierte DHL-Sandbox-Abnahme des korrigierten öffentlichen Stands ist bestanden. OTTO-End-to-End- und reale GLS-API-Tests stehen aus. GLS bleibt gesperrt. Kein allgemeiner Produktionsnachweis für diesen öffentlichen Stand.

## Installation und Freigabe

Entwicklungsstand, noch kein veröffentlichtes Release. Stabile Installation nicht überschreiben. Erst nach bestandenen Tests als Vorabversion freigeben. Siehe GUI/INSTALLATION-DE.md. Kostenloses Community-Projekt, keine offizielle Software von DHL oder JTL.

## Programmname

`JTL-Shipping-Worker.ps1` ist der neue Einstieg. `JTL-DHL-Worker.ps1` bleibt als Kompatibilitätsstarter im Paket. Beide Dateien gemeinsam bereitstellen; bestehende Produktionsaufgaben nicht automatisch ändern.

## Sandbox-Befund 07.12.2026

Der öffentliche Stand `fffb447` erhielt HTTP 400 (`consignee.name` erforderlich). Ursache: Stationsobjekt übermittelte `name1` statt `name`. Korrektur und erweiterte Offline-Tests eingearbeitet; erneute Sandbox-Abnahme bestanden. Keine Sendung gebucht. Normale Straßenadressen behalten `name1`.

## Abschließende DHL-Sandbox-Abnahme (07.12.2026)

Korrigierter Worker: Commit `f5c6aa66b7633510d324cb046bacf2d85a8d5fbf`; vorhandene Carrier-Module unverändert zum vorherigen Teststand. Ausführung ausschließlich mit Environment=Sandbox, ValidateOnly=True, AutoProduction=False.

| Test | ExitCode | Ergebnis |
| --- | ---: | --- |
| Packstation | 0 | API-Validierung erfolgreich |
| Postfiliale | 0 | API-Validierung erfolgreich |
| Standardadresse | 0 | API-Validierung erfolgreich |
| Fehlerhafte Postfiliale | 1 | Erwartete Warnungssperre: manuelle Prüfung erforderlich, keine Buchung |

Alle vier erwarteten Ergebnisse erreicht. Keine Sendung erzeugt. GitHub Actions: fünf von fünf Testgruppen für den korrigierten Commit erfolgreich. Keine allgemeine Produktionsfreigabe; reale GLS-Buchungen gesperrt, öffentlicher OTTO-End-to-End-Test offen.
