# JTL Shipping Worker – Community

**Aktuelle stabile Version: [v1.16.1](https://github.com/Nikutrax/JTL-Shipping-Worker/releases/tag/v1.16.1) – veröffentlicht am 30.11.2026**

Kostenlose Open-Source-Versandanbindung zwischen JTL-Wawi und DHL Paket API Shipping V2 (Windows PowerShell 5.1). Kein offizielles Produkt von JTL oder DHL.

## Neu: JTL Shipping Worker v1.18.0-beta.2 – Community Edition

**Seit 07.12.2026 öffentlich verfügbar (Pre-release).** Packstation und Postfiliale, automatische Postnummernverarbeitung, Stationswarnungssperre, Offline-Adressprüfung in der GUI, neuer Hauptworker mit Kompatibilitätsstarter und vorbereitete GLS-Anbindung.

- **[v1.18.0-beta.2 – Release und Download](https://github.com/Nikutrax/JTL-Shipping-Worker/releases/tag/v1.18.0-beta.2)**
- [ZIP herunterladen](https://github.com/Nikutrax/JTL-Shipping-Worker/archive/refs/tags/v1.18.0-beta.2.zip)
- [Installationsanleitung](https://github.com/Nikutrax/JTL-Shipping-Worker/blob/v1.18.0-beta.2/GUI/INSTALLATION-DE.md) · [Abnahmeprotokoll](https://github.com/Nikutrax/JTL-Shipping-Worker/blob/v1.18.0-beta.2/docs/ACCEPTANCE-v1.18.0-beta.2-DE.md)

Windows-Client-Abnahme: 62 PowerShell-Dateien syntaktisch fehlerfrei, Installation, GUI und Offline-Regressionen bestanden. Nach Korrektur des Stations-Namensfelds: alle fünf CI-Testgruppen und vier DHL-Sandbox-Testfälle erfolgreich. Keine allgemeine Produktionsfreigabe. GLS-Buchungen gesperrt; öffentliche OTTO-End-to-End-Abnahme offen. Stabile Installationen nicht überschreiben.

## Frühere Vorabversion v1.18.0-beta.1

**Seit 03.12.2026 öffentlich verfügbar:** grafische Windows-Oberfläche mit Light/Dark Mode, Installations- und Wartungsassistent für Einzelplatz, Server und Client, produktbezogenen Druckerprofilen, NAS-Druckwarteschlange und buchungsfreier Server-Diagnose.

- **[v1.18.0-beta.1 – Release und Download](https://github.com/Nikutrax/JTL-Shipping-Worker/releases/tag/v1.18.0-beta.1)**
- [ZIP herunterladen](https://github.com/Nikutrax/JTL-Shipping-Worker/archive/refs/tags/v1.18.0-beta.1.zip)
- [Installationsanleitung](https://github.com/Nikutrax/JTL-Shipping-Worker/blob/v1.18.0-beta.1/GUI/INSTALLATION-DE.md) · [Testprotokoll](https://github.com/Nikutrax/JTL-Shipping-Worker/blob/v1.18.0-beta.1/GUI/PRINT-TEST-STATUS.md)

ZIP vollständig entpacken und `Start-Setup.vbs` starten. Alle 33 PowerShell-Dateien des abschließenden Programmstands wurden syntaktisch fehlerfrei geprüft. Client- und Server-Einrichtung in früheren Beta-Ständen erprobt, Einzelplatz-Praxistest ausgelassen. GLS bleibt gesperrt. Keine allgemeine Produktionsfreigabe. Bestehende produktive Installationen nicht überschreiben.

## Screenshots – JTL Shipping Worker v1.18 Beta

### Benutzeroberfläche – Dark Mode
<img width="1024" height="728" alt="01-dark-mode" src="https://github.com/user-attachments/assets/f4c15806-7423-4e4e-8855-5756dcee0e26" />

### Benutzeroberfläche – Light Mode
<img width="1032" height="729" alt="02-light-mode" src="https://github.com/user-attachments/assets/6d15640d-e77b-49ff-9ca3-71bb147b20b6" />

### Grafischer Installationsassistent
<img width="799" height="747" alt="03-installationsassistent" src="https://github.com/user-attachments/assets/9ffd0d7f-9e05-4009-927a-f876cfacae99" />

## Community und Downloads

- [Aktuelles Release herunterladen](https://github.com/Nikutrax/JTL-Shipping-Worker/releases/latest)
- [GitHub Discussions – Fragen, Ideen und Erfahrungen](https://github.com/Nikutrax/JTL-Shipping-Worker/discussions)
- [Willkommen in der Community](https://github.com/Nikutrax/JTL-Shipping-Worker/discussions/18)
- [Issues – konkrete Fehler und Entwicklungsaufgaben](https://github.com/Nikutrax/JTL-Shipping-Worker/issues)

## Was ist neu?

JTL-Wawi exportiert ein Paket als CSV. Der Worker validiert die Sendung, bucht einmalig das DHL-Label und speichert das PDF sowie den Buchungsstatus. Er stellt anschließend eine Tracking-CSV bereit. JTL importiert die Trackingnummer über seine eigene Versanddatenschnittstelle und setzt das Versanddatum. **Regulärer DHL-Versand ohne direkten SQL-Zugriff.** Der optionale OTTO-Hybridmodus benötigt einen gezielten Schreibzugriff auf eine interne JTL-Retourentabelle.

Die private Pilotversion v1.12e wurde am 27.11.2026 mit JTL-Wawi 2.1.2 im DHL-Inlandsversand erfolgreich im Automatikbetrieb getestet. Der öffentliche Entwicklungsstand wurde davon abgeleitet; installationsbezogene Abrechnungs- und Absenderdaten wurden entfernt. Die öffentliche Variante benötigt eigene erneute Tests.

**Amazon-Praxistest (27.11.2026):** Für die private SQL-freie Pilotversion v1.12e unter JTL-Wawi 2.1.2 wurde die erfolgreiche Amazon-Versandbestätigung vom Betreiber gemeldet. Die Marktplatzmeldung erfolgt über JTL, nicht durch einen direkten Amazon-Aufruf des Workers. Dies ist kein separater Praxistest der öffentlichen v1.15-beta.1.

**Versionshinweis (27.11.2026):** In der privaten Pilotinstallation v1.12e mit JTL-Wawi 2.1.2 funktionierten der automatische Versanddatenimport und die Amazon-Versandbestätigung. Bei der anschließenden Prozessprüfung auf Server und Arbeitsplatz waren JTL-Worker bzw. JTL-SharpWawi aktiv, jedoch keine eigenständigen Packtisch+- oder WMS-Prozesse erkennbar. Ein Anwender berichtet für Wawi 1.11 mit seiner eigenen Versandlösung, dass Packtisch+ oder WMS dauerhaft laufen muss. Eine generelle Änderung in Wawi 2.x ist damit nicht nachgewiesen. Welche Komponente den Import ausführt und ob die Wawi geöffnet bleiben muss, ist noch zu testen. Für jede Installation den automatischen Rückimport vor Produktivfreigabe prüfen; gegebenenfalls Packtisch+ oder WMS mit eingerichtetem Versanddatenaustausch betreiben.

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
| [GLS-Integration #10](https://github.com/Nikutrax/JTL-Shipping-Worker/issues/10) | Adapter und Offline-Tests vorhanden; echte API-Abnahme offen, Buchungen gesperrt |
| [Grafische Konfigurationsoberfläche #7](https://github.com/Nikutrax/JTL-Shipping-Worker/issues/7) | v1.18.0-beta.2 veröffentlicht; Windows-GUI-Abnahme bestanden |
| [Windows-Installationspaket #6](https://github.com/Nikutrax/JTL-Shipping-Worker/issues/6) | Grafischer Skript-Installer als Beta verfügbar; Setup.exe und vollständige Migration offen |
| [Fehlerbehandlung #5](https://github.com/Nikutrax/JTL-Shipping-Worker/issues/5) | Fortlaufende Verbesserung |
| [JTL-Kompatibilität #2](https://github.com/Nikutrax/JTL-Shipping-Worker/issues/2) | Weitere Praxistests gesucht |
| DPD und weitere Carrier | Perspektivisch, abhängig von Schnittstellen und Testzugängen |

Die Reihenfolge ist eine Orientierung, keine verbindliche Release-Zusage. Beiträge und Tests verschiedener Wawi-Versionen sind willkommen. Die lokale Warenpost-Pilotinstallation war erfolgreich; die öffentliche konfigurierbare Variante sowie Kleinpaket und Paket EU benötigen weitere praktische Tests. OTTO bleibt experimentell.

## Bisherige SQL-Version

Die öffentliche v1.14-beta.2 bleibt im [Legacy-Branch](../../tree/legacy/sql-v1.14-beta.2) einschließlich ihrer Konfiguration und Startskripte erhalten. Sie ist eine getrennte Rückfalloption, keine parallel auszuführende Komponente. Bestehende Buchungsstatusdateien dürfen bei einem Wechsel nicht gelöscht werden.

## Sicherheit

Keine Zugangsdaten, echte Abrechnungsnummern, privaten Konfigurationen, Kunden-CSV, PDF-Labels oder Versandlogs veröffentlichen. Unklare Buchungen niemals einfach wiederholen. Die dateibasierte Sperre erkennt keine Buchungen, die außerhalb des Workers ohne lokale Nachweise vorgenommen wurden. Details und Wiederherstellung siehe [CSV-Setup](docs/CSV-Setup.md).

## Lizenz und Mitarbeit

[GNU GPL v3.0 (GPL-3.0-only)](LICENSE). Rechte an externen Produkten und Marken bleiben unberührt.

Beiträge sind willkommen: [Anleitung zur Mitarbeit](CONTRIBUTING.md), [Issues](../../issues) und Pull Requests gegen `develop`.
