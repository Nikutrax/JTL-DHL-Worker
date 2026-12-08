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
