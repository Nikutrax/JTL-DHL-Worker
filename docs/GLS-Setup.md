# GLS ShipIT - Entwicklungsstand v1.18

Dieser Entwurf ist **kein produktiv nutzbarer Versandworker**. Der gemeinsame Worker bindet die GLS-Sandbox-Validierung inzwischen ueber einen dedizierten Testmodus ein. Die Beispielkonfiguration ist ein Entwurf und wird noch nicht automatisch geladen. Es gibt keinen Buchungsaufruf und keine Produktions-URL.

## Voraussetzungen
- Windows PowerShell 5.1, GLS Developer App mit Authentication API v2 und ShipIT-Farm API v1.
- API-Client-ID und Client-Secret, von GLS bestätigte Sandbox-Contact-ID.
- Von GLS bestätigte PDF-TemplateSet-Einstellung. NONE ist lediglich ein Schemawert, kein bestätigtes Druckformat fuer den Vertrag.

## Test ohne Netzwerk
Im Repository-Verzeichnis: `powershell.exe -NoProfile -File .\tests\Test-GLS.ps1`. Die Tests verwenden synthetische Daten und eine minimale PDF-Signatur-Fixture; sie bestaetigen weder ein druckbares Label noch die Live-API.

## Sandbox-Authentifizierung und Berechtigungsprüfung
Nur in einer separaten PowerShell-Sitzung, keine Kunden-CSV verwenden:
```powershell
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Import-Module .\Carriers\GLS.psm1 -Force
$id = Read-Host 'GLS Client-ID'
$secret = Read-Host 'GLS Client-Secret' -AsSecureString
$credential = New-Object System.Management.Automation.PSCredential($id,$secret)
$token = Get-GlsSandboxToken -Credential $credential
Invoke-RestMethod -Method Post -Uri 'https://api-sandbox.gls-group.net/shipit-farm/v1/backend/rs/shipments/allowedservices' -Headers @{Authorization="Bearer $token";Accept='application/glsVersion1+json'} -ContentType 'application/glsVersion1+json' -Body '{"Source":{"CountryCode":"DE","Zipcode":"33739"},"Destination":{"CountryCode":"DE","Zipcode":"10115"}}'
```
Bei HTTP 401 stoppen und GLS um Klaerung bitten. Keine Tokens, App-Secrets oder Kundendaten in Issues posten. Stand 01.12.2026: OAuth2 erfolgreich, ShipIT-Sandbox meldet HTTP 401 trotz im Portal aktivierter API. Die Ursache ist nicht bestaetigt.

## Vor einer Freigabe offen
- Authentifizierung und Contact-ID bestaetigen, Validierung und PDF-Format mit synthetischen Sandbox-Daten pruefen.
- Sandbox-Buchungsfunktion mit dauerhaftem Buchungsschutz vor API-Aufruf implementieren.
- Carrier-Auswahl, eindeutige Paketzuordnung, Wiederherstellung und gemeinsame Tracking-CSV-Ausgabe integrieren. GLS und DHL duerfen niemals dasselbe Paket parallel buchen.
- JTL-Import der geeigneten GLS-Sendungsnummer und Druckformat pruefen; TrackID und ParcelNumber getrennt sichern.
- Production bleibt gesperrt bis zu kontrollierter Abnahme.

## Lokaler Mockserver ohne GLS-Vertrag
Python 3 und Windows PowerShell 5.1 erforderlich. In zwei separaten Fenstern im Repository starten:
```powershell
python .\tests\gls_mock_server.py --port 18765
```
```powershell
powershell.exe -NoProfile -File .\tests\Test-GLS-Mock.ps1
```
Der Server bindet ausschliesslich an 127.0.0.1 und leitet keine Requests weiter. Nur synthetische Zugangsdaten und Adressen verwenden. Zum Neustart und Zuruecksetzen der Testsendungen Strg+C im Serverfenster und erneut starten. PDF-Dateien tragen MOCK - NICHT VERSENDEN und enthalten keine echten Versandbarcodes. Buchungen bleiben im Arbeitsspeicher, keine echten Versandkosten. Die simulierten HTTP-Fehler, Duplikatantworten und Stornierungen bilden Testverhalten ab, keine garantierte GLS-API-Semantik. Der Verbindungsabbruch nach simulierter Buchung demonstriert ein unklares Buchungsergebnis. Er ersetzt nicht die spaeter erforderliche dauerhafte clientseitige Buchungssperre. Die Testskripte verwenden feste lokale URLs und keine JTL-Importordner. Die Buchungsintegration in den echten Worker und der GLS-JTL-Rueckimport sind noch nicht implementiert.

## Isolierter CSV-End-to-End-Prototyp
Bei laufendem frischem Mockserver kann `powershell.exe -NoProfile -File .\tests\Test-GLS-MockCsv.ps1` ausgeführt werden. Der Test legt einen eigenen temporären JTL-GLS-MOCK-Ordner an, verarbeitet synthetische CSVs im vorhandenen JTL-Format und räumt danach auf. Das Skript Invoke-GLS-MockCsv.ps1 reserviert PaketRefs carrierübergreifend vor der simulierten Buchung, speichert PDF, ParcelNumber, TrackID und Status und erzeugt eine synthetische JTL-Tracking-CSV. Wiederanlauf nach CREATED_PENDING_CSV publiziert ausschließlich die vorhandene Sendungsnummer. Unklare Buchungsergebnisse bleiben gesperrt, auch wenn der Import verschwindet. DHL Test und Versicherter Versand DHL verwenden ausschließlich einen synthetischen lokalen Adapter; der DHL-Produktionscode wird nicht ausgeführt. Kein echter Wawi-Import, kein Druck, keine Produktionsanbindung. Zustände, Nummernwahl und Storage-Verhalten müssen vor Freigabe mit GLS, JTL und NAS geprüft werden. Der Test simuliert Wiederanlauf durch getrennte Skriptaufrufe, keinen physischen Stromausfall.

## Gemeinsame Carrier-Auswahl und Windows-Zugangsdaten (Entwicklungsstand)
Der Worker erkennt die sechs vorhandenen DHL-Versandarten unverändert und optional konfigurierte GLS-Namen aus GlsShippingMethods (Array; Standard: GLS Paket). Namenskollisionen, unbekannte Versandarten und GLS-Dispatch werden vor Produktwahl oder Carrier-Aufruf abgelehnt. GLS-Buchungen bleiben gesperrt. Die Sandbox-Validierung ist ausschliesslich im dedizierten Testmodus erlaubt. Eine GLS-Buchungsfunktion ist noch nicht angebunden. Bestehende Statusdateien bleiben unverändert.
Mit GLS-Sandbox-Zugang-Einrichten.ps1 können Sandbox-Zugangsdaten getrennt von DHL verschlüsselt im lokalen Windows-Benutzerprofil gespeichert werden. Die Einrichtung erzeugt keine API-Anfrage und überschreibt keine vorhandene Datei. DPAPI ist an Benutzerkonto und Rechner gebunden; Einrichtung unter dem später vorgesehenen Konto. Zum separaten OAuth-Test:
```powershell
Import-Module .\Carriers\GLS-Credentials.psm1 -Force
Import-Module .\Carriers\GLS.psm1 -Force
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$credential = Read-GlsSandboxCredential -Path (Join-Path $env:LOCALAPPDATA 'NikuTRAX-DHL-Worker\gls-sandbox-credentials.json')
$token = Get-GlsSandboxToken -Credential $credential
[bool]$token
```
Keine Tokens oder entschlüsselten Zugangsdaten veröffentlichen. Die Tests verwenden ausschließlich fiktive Zugangsdaten. Der sitzungsbezogene Token-Cache ist implementiert und offline getestet. Eine gemeinsame produktive Buchungssperre folgt erst mit der Buchungsintegration.

## Gemeinsamer Mock-Versandkern, Tracking-Backup und Recovery
Die experimentelle Datei Carriers/MockShippingCore.psm1 enthält die gemeinsame Dateispeicherung für beide synthetischen Carrier. Tests/Invoke-GLS-MockCsv.ps1 verwendet den lokalen GLS-HTTP-Mock und einen rein synthetischen DHL-Adapter. Beide teilen eine PaketRef-Sperre und schreiben in denselben temporären Import- und Statusordner. Die DHL-Fixture ist keine druckbare Versandmarke. Die parallele Verarbeitung zweier verschiedener Pakete wird mit getrennten PowerShell-Jobs getestet. Gleichzeitige produktive Buchungen sind nicht freigegeben.

| Status | Vorgehen |
| --- | --- |
| BOOKING_RESERVED | Buchungsausgang unklar; keine Wiederholung, später Carrier-Portal abgleichen |
| CREATED_PENDING_CSV | Tracking, TrackID und PDF-Hash prüfen; nur vorhandene Trackingnummer publizieren |
| CSV_PUBLISH_PENDING | Ausgabe möglicherweise bereits von JTL abgeholt; manuelle Prüfung, keine automatische Wiederholung |
| CSV_PUBLISHED_UNCONFIRMED | JTL-Tracking und Versanddatum prüfen; keine Neubuchung |

Tracking-CSV wird vor Veröffentlichung separat unter Import/backup gespeichert. Abweichende Sicherungen oder PDF-Hashes blockieren die Wiederherstellung. Unbekannte Buchungen können ohne bestätigte GLS-Reprint-/Suchschnittstelle nicht automatisch rekonstruiert werden. Der Mock-Prototyp ist keine Produktions-Recovery-Anleitung.

## Installation und Migration: Freigabeschritte
1. Aktuellen produktiven DHL-Worker weiter betreiben; Entwicklungsbranch separat auschecken, niemals über vorhandene Produktionsdateien kopieren.
2. Mocktests auf einem getrennten Windows-Rechner oder GitHub Actions ausführen. Kein produktiver Export-/Importordner, kein Druck, keine echten Kundendaten.
3. GLS-Sandbox-Zugang im vorgesehenen Windows-Konto separat einrichten; Contact-ID, Authentifizierung und allowedservices mit GLS klären. Bei 401 stoppen.
4. Vor Freigabe echte Sandbox-Validierung, Buchung, Label-/Tracking-Zuordnung, Storno und Recovery in isolierten Testordnern prüfen.
5. Erst nach geprüfter Live-Integration: alte Worker stoppen, Konfiguration, Statusdateien, Labels, Import-Backups und offene Sendungen sichern und abgleichen. Eine gemeinsame Statusablage je Mandant und Umgebung beibehalten; niemals Reservierungen löschen oder alte CSVs blind erneut einspielen. UNC-Pfade und exklusive Sperren auf dem konkreten NAS testen.
6. JTL-Import einschließlich richtiger Carrier-Zuordnung, Versanddatum, Marktplatzmeldung und Druck separat abnehmen. GLS erst nach expliziter Freigabe aktivieren. Bei Problemen GLS deaktivieren, offene Buchungen abgleichen, keine automatische Rückfallbuchung über DHL.

Diese Freigabeschritte sind Voraussetzungen, keine bereits erfolgte Abnahme. Die Produktionsintegration bleibt gesperrt.

## GLS-Sandbox-Validierung v1.18

Stand: 07.12.2026

Der gemeinsame Worker unterstuetzt einen expliziten,
isolierten GLS-Sandbox-Validierungsmodus.

### Konfiguration

Eine separate Sandbox-Konfiguration verwenden.

    Environment: Sandbox
    ProductionEnabled: false
    AutoProductionEnabled: false
    GlsSandboxValidationEnabled: true
    GlsSandboxContactID: von GLS bestaetigte ContactID
    GlsSandboxTemplateSet: von GLS bestaetigtes Template
    GlsSandboxCredentialFile: gls-sandbox-credentials.json

Die Validierung ist standardmaessig deaktiviert.
NONE ist kein bestaetigtes Vertragsdruckformat.

### Zugangsdaten

    powershell.exe -NoProfile -File ".\GLS-Sandbox-Zugang-Einrichten.ps1"

Die Zugangsdaten werden per Windows DPAPI verschluesselt.
Die Einrichtung muss unter dem vorgesehenen Windows-Konto
auf dem vorgesehenen Rechner erfolgen.

### Dedizierter Validierungsstart

    powershell.exe -NoProfile -File ".\JTL-Shipping-Worker.ps1" -ConfigPath ".\config.gls.sandbox.json" -GlsSandboxValidationOnly -ValidateOnly -SpecificFile "GLS-SANDBOX-TEST.csv"

Die separate Konfigurationsdatei muss zuvor erstellt werden.
GLS-SANDBOX-TEST.csv ist eine feste Testkennung,
keine physische CSV-Datei.

Der Worker erzeugt ausschliesslich synthetische Testdaten.
Auch der Kompatibilitaetsstarter JTL-DHL-Worker.ps1
unterstuetzt diesen Modus.

### Sicherheitsgrenzen

- Keine GLS-Buchung.
- Keine GLS-Produktionsverarbeitung.
- Keine automatische GLS-Verarbeitung.
- Keine echten Kunden-CSV-Dateien.
- Keine DHL-Laufzeitverzeichnisse.
- Keine DHL-Sperrdateien oder Laufzeitprotokolle.
- Keine automatische Carrier-Ersatzbuchung.
- DHL-Stationsadressen werden durch GLS abgelehnt.

Bei HTTP 401 sofort stoppen und GLS kontaktieren.

### Lokale technische Abnahme

| Pruefung | Ergebnis |
| --- | --- |
| PowerShell-Syntax | 69/69 |
| Funktionale Testgruppen | 19/19 |
| GLS-Sicherheitstests | 16/16 |
| Simulierte API-Antworten | 8/8 |
| Start- und Isolationstests | 22/22 |
| GLS-Stationsadressenschutz | 8/8 |
| End-to-End-Simulation | 4/4 |
| Mock-Regression | 4/4 |
| CSV-Stabilitaet | 3/3 |
| GUI und Installation | 4/4 |

Die Testgruppen ueberschneiden sich teilweise.

Siehe [Abnahmeprotokoll](../ACCEPTANCE-v1.18-GLS-Validation.md).

Die reale GLS-API-Abnahme bleibt offen.
Die lokale Simulation ersetzt keine GLS-Freigabe.
Die GLS-Versandbuchung bleibt gesperrt.
