# JTL Shipping Worker – Community

**Aktuelle stabile Version: [v1.16.1](https://github.com/Nikutrax/JTL-DHL-Worker/releases/tag/v1.16.1) – veröffentlicht am 30.11.2026**

Kostenlose Open-Source-Versandanbindung zwischen JTL-Wawi und DHL Paket API Shipping V2 (Windows PowerShell 5.1). Kein offizielles Produkt von JTL oder DHL.

## Community und Downloads

- [Aktuelles Release herunterladen](https://github.com/Nikutrax/JTL-DHL-Worker/releases/latest)
- [GitHub Discussions – Fragen, Ideen und Erfahrungen](https://github.com/Nikutrax/JTL-DHL-Worker/discussions)
- [Willkommen in der Community](https://github.com/Nikutrax/JTL-DHL-Worker/discussions/18)
- [Issues – konkrete Fehler und Entwicklungsaufgaben](https://github.com/Nikutrax/JTL-DHL-Worker/issues)

## Was ist neu?

JTL-Wawi exportiert ein Paket als CSV. Der Worker validiert die Sendung, bucht einmalig das DHL-Label und speichert das PDF sowie den Buchungsstatus. Er stellt anschließend eine Tracking-CSV bereit. JTL importiert die Trackingnummer über seine eigene Versanddatenschnittstelle und setzt das Versanddatum. **Regulärer DHL-Versand ohne direkten SQL-Zugriff.** Der optionale OTTO-Hybridmodus benötigt einen gezielten Schreibzugriff auf eine interne JTL-Retourentabelle.

Die private Pilotversion v1.12e wurde am 27.11.2026 mit JTL-Wawi 2.1.2 im DHL-Inlandsversand erfolgreich im Automatikbetrieb getestet. Der öffentliche Entwicklungsstand wurde davon abgeleitet; installationsbezogene Abrechnungs- und Absenderdaten wurden entfernt. Die öffentliche Variante benötigt eigene erneute Tests.

**Amazon-Praxistest (27.11.2026):** Für die private SQL-freie Pilotversion v1.12e unter JTL-Wawi 2.1.2 wurde die erfolgreiche Amazon-Versandbestätigung vom Betreiber gemeldet. Die Marktplatzmeldung erfolgt über JTL, nicht durch einen direkten Amazon-Aufruf des Workers. Dies ist kein separater Praxistest der öffentlichen v1.15-beta.1.

**Versionshinweis (27.11.2026):** In der privaten Pilotinstallation v1.12e mit JTL-Wawi 2.1.2 funktionierten der automatische Versanddatenimport und die Amazon-Versandbestätigung. Bei der anschließenden Prozessprüfung auf Server und Arbeitsplatz waren JTL-Worker bzw. JTL-SharpWawi aktiv, jedoch keine eigenständigen Packtisch+- oder WMS-Prozesse erkennbar. Ein Anwender berichtet für Wawi 1.11 mit seiner eigenen Versandlösung, dass Packtisch+ oder WMS dauerhaft laufen muss. Eine generelle Änderung in Wawi 2.x ist damit nicht nachgewiesen. Welche Komponente den Import ausführt und ob die Wawi geöffnet bleiben muss, ist noch zu testen. Für jede Installation den automatischen Rückimport vor Produktivfreigabe prüfen; gegebenenfalls Packtisch+ oder WMS mit eingerichtetem Versanddatenaustausch betreiben.

## v1.18.0-beta.2 – JTL Shipping Worker (Release-Kandidat)

[Geprüfter Beta-Kandidat (ZIP)](https://github.com/Nikutrax/JTL-DHL-Worker/archive/f5c6aa66b7633510d324cb046bacf2d85a8d5fbf.zip) | [Release Notes](RELEASE-v1.18.0-beta.2.md) | [Abnahmeprotokoll](docs/ACCEPTANCE-v1.18.0-beta.2-DE.md).

Neu: Packstation/Postfiliale, lokale Stationsprüfung in der GUI, gemeinsamer Carrier-Unterbau für DHL und vorbereitete GLS-Anbindung, einheitlicher Worker-Name mit Kompatibilitätsstarter. Windows-Client-Abnahme am 07.12.2026 erfolgreich (62 PowerShell-Dateien ohne Syntaxfehler, Offline-Regressionen, Installation und WPF-Themenwechsel). Öffentliche DHL-Sandbox-Abnahme nach Korrektur des Stations-Namensfeldes am 07.12.2026 bestanden (4/4 Testfälle, keine Buchung); alle fünf CI-Testgruppen des korrigierten Codes bestanden. Reale GLS-API-Abnahme steht aus; GLS-Buchungen gesperrt. Noch kein veröffentlichtes beta.2-Release und keine allgemeine Produktionsfreigabe.

## v1.18.0-beta.1 – grafische Community Edition (Vorabversion)

[Beta-Quellpaket herunterladen](https://github.com/Nikutrax/JTL-DHL-Worker/archive/refs/heads/feature/v1.18-gui.zip) | [Release Notes](RELEASE-v1.18.0-beta.1.md) | [Anleitung für Client, Server und Einzelplatz](GUI/INSTALLATION-DE.md) | [Windows-Testprotokoll](GUI/PRINT-TEST-STATUS.md).

ZIP entpacken und `Start-Setup.vbs` öffnen. Client- und Server-Einrichtung wurden in früheren Beta-Ständen erprobt, alle 33 PowerShell-Dateien des abschließenden Programmstands syntaktisch geprüft. Einzelplatz-Praxistest ausgelassen. Die Server-Aufgabenverwaltung startet ausschließlich die buchungsfreie Diagnose. Keine allgemeine Produktionsfreigabe; das stabile Release bleibt unverändert.

## v1.19-dev – Windows-Setup und Multicarrier-Entwicklung

Entwicklungsstand, kein neues stabiles Release. Deutsche EXE-Einrichtung, separate Programmordner und Rollen, Druckerstatus, Offline-Recovery, PrintAgent-Überwachung und vorbereitete GLS-/Hermes-Adapter. Die bestehenden produktiven Installationen bleiben unverändert.

- [Windows-Setup und Wartung](docs/Windows-Installer.md)
- [Versionshinweise](docs/Versionshinweise-v1.19.md)
- [Praxisabnahme](docs/Windows-Installer-Abnahme.md)
- [Testinstallation und NAS-Abnahme](docs/Testinstallation-v1.19.md)
- [Freigabeleitfaden](docs/Freigabe-v1.19.md)

Entwicklungsartefakte ausschließlich aus erfolgreichen Actions-Läufen mit passender Commit-ID und SHA-256 verwenden. Keine produktive Carrier-Freigabe, keine automatische Migration.

## Einstieg

1. [CSV-Installations- und Migrationsanleitung](docs/CSV-Setup.md) lesen.
2. `config.example.json` nach `config.json` kopieren und lokal konfigurieren.
3. JTL-Export und JTL-Import einrichten und den Import mit einem internen Testauftrag prüfen.
4. In der Sandbox oder Production zunächst ausschließlich eine Einzeldatei validieren. Keine echten Sendungen buchen.
5. Erst nach erfolgreicher Prüfung einer tatsächlich zu versendenden Inlandssendung und Kontrolle in JTL die Automatik ausdrücklich freigeben.

Die Beispielkonfiguration erlaubt keine Production-Buchungen und keine Automatik. Nicht mit dem SQL-Legacy-Worker oder einem anderen Labelerzeuger parallel betreiben.

## Aktuell unterstützter Pilotumfang

- Automatik: genau ein Paket je Exportdatei. Standardmäßig nur `Versicherter Versand DHL` (V01PAK). Weitere reguläre Versandarten lassen sich nach Einzelvalidierung über `CsvAutomationAllowedShippingMethods` freigeben.
- DHL Kleinpaket, DHL Paket EU und Warenpost International Premium (EU) sind optional freigebbar. Zollpflichtige Ziele, unbekannte Versandarten und Mehrpaketverarbeitung bleiben gesperrt. OTTO hat weiterhin eine separate experimentelle Freigabe.
- Optional: DHL Otto mit Hinversand und Beilegeretoure für Deutschland, eigener Retourenabrechnungsnummer und separat hinterlegter Retourennummer. Die lokale Vorversion wurde am 30.11.2026 unter JTL-Wawi Start 2.1.2 einschließlich OTTO-Portal produktiv getestet. Die öffentliche Anpassung muss erneut geprüft werden. Der Modus ist standardmäßig deaktiviert und nicht vollständig SQL-frei.
- [OTTO-Hybridmodus einrichten](docs/OTTO-Hybrid.md).
- Das vorhandene PrintAgent-Zubehör bleibt erhalten. Retourenetiketten werden unter Labels/Retouren abgelegt, damit ein nicht rekursiver PrintAgent nur Hinversandetiketten druckt. Bei PrintAgent-Nutzung AutoPrintPdf deaktivieren.
- Der Worker hat keine technische Importquittung von JTL. Das Verschwinden einer CSV allein ist kein Erfolgsnachweis; Trackingnummer, Versanddatum und gegebenenfalls Marktplatzstatus kontrollieren.

## Entwicklungsplanung

| Thema | Status |
|---|---|
| [GLS-Integration #10](https://github.com/Nikutrax/JTL-DHL-Worker/issues/10) | Adapter und Offline-Mocktests vorhanden; echte API-Abnahme offen, Buchungen gesperrt |
| [Grafische Konfigurationsoberfläche #7](https://github.com/Nikutrax/JTL-DHL-Worker/issues/7) | In v1.18.0-beta.2 implementiert |
| [Windows-Installationspaket #6](https://github.com/Nikutrax/JTL-DHL-Worker/issues/6) | In v1.18.0-beta.2 implementiert; parallele Installation und Wartung |
| [Fehlerbehandlung #5](https://github.com/Nikutrax/JTL-DHL-Worker/issues/5) | Fortlaufende Verbesserung |
| [JTL-Kompatibilität #2](https://github.com/Nikutrax/JTL-DHL-Worker/issues/2) | Weitere Praxistests gesucht |
| DPD und weitere Carrier | Perspektivisch, abhängig von Schnittstellen und Testzugängen |

Die Reihenfolge ist eine Orientierung, keine verbindliche Release-Zusage. Beiträge und Tests verschiedener Wawi-Versionen sind willkommen. Die lokale Warenpost-Pilotinstallation war erfolgreich; die öffentliche konfigurierbare Variante sowie Kleinpaket und Paket EU benötigen weitere praktische Tests. OTTO bleibt experimentell.

## Bisherige SQL-Version

Die öffentliche v1.14-beta.2 bleibt im [Legacy-Branch](../../tree/legacy/sql-v1.14-beta.2) einschließlich ihrer Konfiguration und Startskripte erhalten. Sie ist eine getrennte Rückfalloption, keine parallel auszuführende Komponente. Bestehende Buchungsstatusdateien dürfen bei einem Wechsel nicht gelöscht werden.

## Sicherheit

Keine Zugangsdaten, echte Abrechnungsnummern, privaten Konfigurationen, Kunden-CSV, PDF-Labels oder Versandlogs veröffentlichen. Unklare Buchungen niemals einfach wiederholen. Die dateibasierte Sperre erkennt keine Buchungen, die außerhalb des Workers ohne lokale Nachweise vorgenommen wurden. Details und Wiederherstellung siehe [CSV-Setup](docs/CSV-Setup.md).

## Mitgelieferte Testetiketten

44 synthetische PDF-Testetiketten für DHL-Druckformate (Paket national/international, Kleinpaket, Warenpost International und Retoure) sind im Entwicklungszweig v1.19 Bestandteil des Installationspakets. Unter **Musteretiketten** lassen sich die Formate auswählen, anzeigen und ausdrücklich zum Testdruck übergeben. Keine echten Versandcodes, keine Buchung, keine Original-DHL-Etiketten. Eigene lokale PDF-Ordner bleiben auswählbar. [Testetiketten und Formatliste](GUI/TestLabels/README.md).

## Code signing policy

[Code-Signing-Richtlinie (Entwurf)](CODE-SIGNING.md) · [Privacy Policy / Datenschutzhinweise zur Software (Entwurf)](PRIVACY.md).

Der SignPath-Foundation-Antrag vom 08.12.2026 wurde am 09.12.2026 wegen noch nicht ausreichender öffentlicher Sichtbarkeit und Vertrauenssignale abgelehnt. Eine spätere erneute Bewerbung ist vorgesehen (#31). Aktuelle Setup-Artefakte sind unsigned; eine unsignierte Standard-EXE ist nach ausdrücklicher Freigabe mit SHA-256/Commit-Nachweis und transparenten Windows-Sicherheitshinweisen möglich. Prüfsummen ersetzen keine Herausgeber-Signatur. Keine kostenpflichtige Signierung beauftragt.

## Lizenz und Mitarbeit

[GNU GPL v3.0 (GPL-3.0-only)](LICENSE). Rechte an externen Produkten und Marken bleiben unberührt.

Beiträge sind willkommen: [Anleitung zur Mitarbeit](CONTRIBUTING.md), [Issues](../../issues) und Pull Requests gegen `develop`.


### Entwicklungszweig v1.18.0-beta.2

Der neue Worker-Einstieg ist `JTL-Shipping-Worker.ps1`. `JTL-DHL-Worker.ps1` bleibt als Kompatibilitätsstarter erhalten. Beide Dateien müssen zusammen im Programmverzeichnis liegen. Bestehende stabile Installationen nicht überschreiben.

### GLS-Sandbox-Validierung v1.18

- Dedizierter GLS-Validierungsmodus im gemeinsamen Worker.
- Ausschliesslich synthetische Testdaten.
- OAuth2 und Windows-DPAPI-Zugangsdaten.
- Keine GLS-Versandbuchung oder Produktionsfreigabe.
- Keine Verarbeitung echter JTL-Exportdateien.
- Lokale technische Regression erfolgreich abgeschlossen.
- Reale GLS-Schnittstellenabnahme steht noch aus.

Weitere Informationen:

- [GLS-Einrichtung](docs/GLS-Setup.md)
- [Technisches Abnahmeprotokoll](ACCEPTANCE-v1.18-GLS-Validation.md)
