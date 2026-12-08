# Windows-Installer v1.19-dev – Abnahmecheckliste

Entwicklungsstand. Keine automatische Produktivfreigabe. Testergebnisse pro Betriebssystem, Commit, SHA256, Windows-Konto und Datum dokumentieren. Ein erfolgreicher CI-Lauf ersetzt keinen physischen Drucktest und keine echte Anmeldung/Neustartprüfung.

## Vorbereitung

- [ ] Windows 10 (unterstützte Umgebung), Windows 11 und Windows Server mit Desktop Experience jeweils separat prüfen.
- [ ] Separate VM oder separaten Testrechner und Testkonto verwenden. Keine produktiven NAS-Pfade oder Zugangsdaten eintragen.
- [ ] EXE, SHA256.txt und COMMIT.txt aus demselben erfolgreichen Workflow beziehen. Hash mit `Get-FileHash -Algorithm SHA256` vergleichen. Unsigned-Status beachten.
- [ ] Vorhandene Programme, Aufgaben und Profile dokumentieren, keine produktive Aufgabe deaktivieren oder ändern.
- [ ] Testdatenordner außerhalb des Programmordners und eine harmlose Markerdatei anlegen.

## Installation und Wartung

- [ ] EXE öffnen, deutscher Dialog, Abbruch ohne Installation prüfen.
- [ ] Einzelplatz, Server und Druckclient separat in jeweils neuen Ordnern installieren. Vorschau darf keine Daten anlegen.
- [ ] Deutsche Pfadbezeichnungen und unveränderte JSON-Schlüssel prüfen; keine echten Versanddaten laden.
- [ ] Bestehenden Programmordner erneut auswählen: Überschreiben muss blockiert werden.
- [ ] Desktop/Startmenü optional prüfen; vorhandene Verknüpfungen bleiben unverändert.
- [ ] Optionalen Windows-App-Eintrag prüfen.
- [ ] Update in neuen Ordner; Integrität beider Installationen, unveränderte Markerdatei und Profile kontrollieren.
- [ ] Neue Version erst nach separater Prüfung aktivieren. Vorher betroffene Testaufgaben stoppen.
- [ ] Stilllegung mit zusätzlicher Datei oder referenzierender Aufgabe muss verweigert werden.
- [ ] Stilllegung nach Entfernen ausschließlich der Testaufgaben und Testverknüpfungen: Programmordner umbenannt, Windows-App-Eintrag entfernt, Markerdatei erhalten.

## Druckclient (isolierte Testwarteschlange)

- [ ] PDF-Programm erkennen oder ausdrücklich installieren. Bestehende Druckprofile bleiben bei Neuinstallation bytegleich.
- [ ] Dedizierte UNC-Testwarteschlange und eindeutige Testclient-ID speichern. Ausschließlich synthetische PDF-Testaufträge.
- [ ] Autostart deaktiviert registrieren; kein Druck vor Aktivierung.
- [ ] Fremde oder ältere Aufgaben dürfen nicht überschrieben werden; geänderte Druckprofile müssen Aktivierung blockieren.
- [ ] Autostart bewusst aktivieren, Anmeldung/Neustart, Wiederanlauf nach Prozessende und nur eine Aufgabeninstanz prüfen.
- [ ] Drucker offline: Auftrag wartet. Drucker online: genau ein physisches Testblatt. Keine automatische Wiederholung unklarer Übergaben.
- [ ] Stoppen/deaktivieren, Aufgabe entfernen. Testdaten bleiben erhalten.

## Server

- [ ] Separaten lokalen Sandbox-Entwurf wählen. Server-Diagnose deaktiviert registrieren, separat aktivieren.
- [ ] Windows-Konto, NAS-Erreichbarkeit, Watchdog und Neustart überprüfen.
- [ ] Keine Versandbuchung und kein produktiver Workerstart aus dem Installer.
- [ ] Produktiver Workerstart, echte GLS/Hermes-API-Abnahmen und Carrier-Freigaben werden separat behandelt.

## Freigabesperren

- [ ] Windows-Praxistests dokumentiert, alle CI-Tests auf dem exakt gleichen Commit bestanden.
- [ ] Inno-Setup-Lizenzbedingungen geklärt; Offline-SumatraPDF nur nach erfüllten Weitergabepflichten veröffentlichen.
- [ ] Authenticode-Signatur und Zeitstempel (falls vorgesehen) auf der endgültigen EXE verifizieren; SHA256 danach neu erzeugen.
- [ ] Release ausdrücklich freigeben. Bis dahin nur Entwicklungsartefakte.


## Dokumentierte Praxisabnahme – 08.12.2026

**Umgebung:** bestehender Windows-Desktop (kein separates Konto/keine VM verfügbar); ausschließlich getrennte lokale Testordner, kein produktiver Workerstart, keine Druckaufgabe, keine echten Versandbuchungen. Betriebssystem-Build nicht separat protokolliert.

### Erste Runde

Build `7c56cafa0a96175ef9bcfd97d121623393e8465b`, Workflow [48077238030](https://github.com/Nikutrax/JTL-Shipping-Worker/actions/runs/48077238030), ZIP-SHA256 `AAD28CF1F23D280C684E15857222C90D601C2A13195270F2D727393EA18497F1`.

- Installation im neuen Programmordner und Windows-App-Eintrag bestätigt. Vorhandener Zielordner wurde abgewiesen.
- Vorhandenes SumatraPDF erkannt. Alle 20 Ordner erreichbar, auflistbar und beschreibbar.
- Fehler: automatisches Laden des Einrichtungsentwurfs fehlte; manuelles Laden funktionierte.
- Fehler: direkter Windows-App-Deinstallationsaufruf scheiterte ohne expliziten Installationspfad; Umlaute im Dialog fehlerhaft.
- Laufende Testprozesse blockierten die Stilllegung korrekt. Nach deren Beenden und expliziter Pfadübergabe: reversible Stilllegung erfolgreich, keine fehlenden/veränderten Programmdateien, Datenordner vorhanden, Registry-Eintrag entfernt (PowerShell-Ausgabe geprüft).

### Zweite Runde (R2)

Build `d05a4b5f6f1017e13ee996416d5e67a98ae70836`, Workflow [48084107897](https://github.com/Nikutrax/JTL-Shipping-Worker/actions/runs/48084107897), ZIP-SHA256 `D808DB922FAE4D22D2F347C5475015C50D618BDE65F6C742E5894041E2F327AF` (lokal abgeglichen).

| Prüfschritt | Ergebnis |
| --- | --- |
| Unsigned-EXE / SmartScreen | Erwartete Warnung; ZIP-Hash vor Ausführung abgeglichen |
| Deutscher Bootstrapper | Bestanden, Assistent-starten-Text korrekt |
| Vorschau | Bestanden, Einzelplatz, 51 Programmdateien, keine Produktivfreigabe; Name/Value als rein optischer Restpunkt |
| Installation | Bestanden, getrennte lokale Programm- und Datenordner |
| Automatisches Laden | Bestanden, GUI zeigt den eingerichteten Hauptordner und Sandbox-Status |
| Pfadprüfung | 20/20 Ordner, 60/60 Einzelprüfungen erfolgreich; deutsche Ja/Nein-Anzeige |
| Windows-App-Deinstallation | Dialog direkt aus Windows-Einstellungen bestätigt; korrekte Umlaute und korrekter R2-Pfad |
| Abschluss der Stilllegung | Vom Tester bestätigt; keine separate Registry-/Hash-Ausgabe für R2 dokumentiert |
| Aufräumen | Testordner und stillgelegte Testprogramme laut Tester entfernt |

**Bewertung:** Kernablauf der Einzelplatzinstallation und der interaktiven Windows-App-Stilllegung praktisch erprobt. Keine Freigabe für physischen Druck, Serverbetrieb, weitere Windows-Versionen, Anmeldung/Neustart oder reale GLS-/Hermes-Buchungen. Lizenzprüfung, Signaturentscheidung und ausdrückliche Release-Freigabe bleiben offen. Die oben stehende allgemeine Checkliste bleibt für weitere Umgebungen maßgeblich.


## Isolierte Rollen- und Druckabnahme

Der neue Rollenregressionstest erzeugt getrennte Server-/Client-Installationen in temporären Ordnern, startet die Serverdiagnose genau einmal und prüft Sperrschalter, Sandbox-Pfade, unveränderte Konfiguration, Client-Profile und GUI. Kein Scheduler und kein physischer Druck. Die Testdateien werden automatisch entfernt. Der Test läuft sowohl vor dem EXE-Build als auch im eingebetteten Smoke-Test.

Für den echten Druck ausschließlich eine separate lokale Testwarteschlange und ein synthetisches PDF („KEIN VERSANDLABEL“) verwenden. Keine vorhandene NAS-Warteschlange, keinen vorhandenen Autostart und keine produktiven Druckprofile ändern. Ein Status submitted beweist nur die Übergabe, nicht den physischen Ausdruck. Die Prüfung von Anmeldung, Neustart und Offline-Wiederanlauf erfolgt auf einem dafür verfügbaren Testsystem, nicht durch Unterbrechung einer laufenden Produktionsinstallation.
