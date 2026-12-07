# Abnahmeprotokoll v1.18.0-beta.2 – 07.12.2026

Geprüfter Entwicklungscode: `fffb4470292005eef0c1813ddad89146fc482931`. Die lokalen Befunde beruhen auf den vom Betreiber übermittelten Windows-PowerShell-Ausgaben und GUI-Tests. Keine Kunden-, Vertrags- oder Zugangsdaten enthalten.

| Prüfung | Ergebnis |
| --- | --- |
| PowerShell-Syntax (62 PS1/PSM1-Dateien) | 62 OK, 0 fehlerhaft |
| Test-DhlStationAddresses.ps1 | 7/7 PASS |
| Test-CsvBookingGuards.ps1 | 8 reguläre Schutztests, 4 Legacy-Aufrufe, 15 Versandartenfälle und DHL-Review-Regression bestanden |
| Test-InstalledPackage.ps1 | Isolierte Installation, WPF-Aufbau und Themenwechsel bestanden; kein Worker-/Aufgabenstart |
| Test-GLS-Adapter.ps1 | Offline bestanden, keine Buchung |
| Test-CarrierContract.ps1 | Bestanden |
| Test-CarrierRouting.ps1 | Bestanden |
| Test-CarrierLifecycle.ps1 | Mock bestanden |
| Test-CarrierPrintIntent.ps1 | Mock bestanden, kein Druck |
| Test-CarrierPrintProfiles.ps1 | Offline bestanden |
| Test-CarrierPrintStatus.ps1 | Mock bestanden |
| Test-DHL-Adapter.ps1 | Offline bestanden |
| GUI | Start, Versionsanzeige, Packstation-Formatprüfung, Light/Dark Mode bestätigt |

GitHub CI: fünf erfolgreiche Testgruppen auf dem PR-Head vor Merge #26 (`8ebc54442cfaef87845001fe3e8afdd1e7dc9275`).

## Getrennte private Pilotbefunde

Am 07.12.2026 erfolgreiche echte DHL-Packstation-Buchung mit privatem Hybrid-Worker v1.16-beta.4; Versandlabel und JTL-Trackingimport bestätigt. Private Sandbox: Packstation, Postfiliale, Standardadresse und Abweisung einer fehlerhaften Station bestätigt. Nicht mit einem Produktionsnachweis des öffentlichen v1.18.0-beta.2 gleichzusetzen.

## Offene Freigabepunkte

- OTTO-End-to-End-Test der neuen Version (separat, kein unkontrollierter SQL-Zugriff).
- Reale GLS-API-Abnahme; GLS-Buchungen bleiben gesperrt.
- Veröffentlichung als Vorabversion erst nach Freigabe. Stabile Installationen unverändert lassen.

Keine Kundendaten, Originaletiketten, produktiven Konfigurationen oder privaten Logs veröffentlichen.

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
