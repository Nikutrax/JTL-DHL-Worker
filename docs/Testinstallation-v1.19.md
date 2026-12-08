# v1.19-dev – Test- und Installationspaket

**Nur für eine separate Testinstallation.** Keine Zugangsdaten, keine produktiven Versanddaten, keine automatische Migration.

## Paket beziehen

Der GitHub-Actions-Workflow „v1.19 development package“ erstellt ein ZIP des exakten Git-Commits und eine SHA-256-Datei. Der Workflow ist im Entwicklungsbranch verfügbar. Nur ein Paket aus einem vollständig erfolgreichen Paketlauf verwenden und zusätzlich die sechs regulären Regressionen desselben Commits prüfen. Das Paket wird nicht als stabiles Release veröffentlicht.

Nach dem Entpacken der äußeren GitHub-Artefaktdatei:

```powershell
Get-FileHash .\JTL-Shipping-Worker-v1.19-dev-*.zip -Algorithm SHA256
Get-Content .\SHA256.txt
```

Die Prüfsummen müssen übereinstimmen. Das innere ZIP in einen neuen lokalen Ordner entpacken; keine produktiven Programmordner überschreiben. Windows PowerShell 5.1 verwenden.

## Isolierte Installation

Im entpackten Quellordner:

```powershell
$dest = Join-Path $env:LOCALAPPDATA 'Programs\JTL-Shipping-Worker-v1.19-Dev-Test'
.\Install-ShippingProgram.ps1 -Destination $dest
.\Install-ShippingProgram.ps1 -Destination $dest -Apply
.\Maintain-ShippingProgram.ps1 -Installation $dest -Action Inspect
powershell.exe -NoProfile -STA -File "$dest\GUI\ShippingWorker-GUI.ps1" -SmokeTest
```

Zielordner muss neu sein. Die Installation erstellt keine Aufgaben, startet keinen Worker und kopiert keine echten Zugangsdaten. Keine Desktop-Verknüpfungen mit `-Shortcuts` erstellen. Keine produktive Konfiguration laden. Vor dem normalen GUI-Start beachten: lokale GUI-Einstellungen des Benutzers können bereits vorhanden sein. Für die praktische Prüfung ein separates Windows-Testkonto und eigene Testpfade verwenden. Die SmokeTest-Prüfung liest keine gespeicherten Client-Druckprofile.

## Lokale Offline-Prüfung

```powershell
.\tests\Test-GuiCore.ps1
.\tests\Test-GuiOperations.ps1
.\tests\Test-PrintQueue.ps1
.\tests\Test-PrintAgentReadiness.ps1
.\tests\Test-PrintAgentConcurrency.ps1
.\tests\Test-PrinterOverview.ps1
.\tests\Test-PrintAgentHeartbeat.ps1
.\tests\Test-InstalledPackage.ps1
```

Alle Tests sind in einer isolierten Umgebung auszuführen. Die Installer-Regression erstellt und entfernt ausschließlich temporäre Testordner. Die vollständigen Carrier- und CSV-Tests sind in den jeweiligen GitHub-Actions-Workflows definiert.

## Praktische Abnahme ohne Versandbuchung

Das Skript `tests/Prepare-LocalPrintAcceptance.ps1` erzeugt einen neuen, eindeutig benannten Testordner und eine gültige A4-PDF-Testseite ohne Barcode, Adresse oder Frankierung. Es stellt genau einen synthetischen Auftrag mit eigener Client-ID in eine neue Warteschlange. Es druckt nicht und startet keinen Agenten.

Voraussetzung: separates Windows-Testkonto, eigener Drucker für die Abnahme bzw. abgestimmtes Wartungsfenster, entpackter und verifizierter Entwicklungsstand. Einen **eigenen, bereits vorhandenen Test-Hauptordner** namens JTL-PRINT-TEST (oder JTL-PRINT-TEST-<Zusatz>) lokal bzw. auf der dedizierten NAS-Testfreigabe anlegen. Nicht den produktiven Versandordner verwenden.

```powershell
$parent = 'C:\JTL-PRINT-TEST'
# Nur mit dem ausdrücklich vorgesehenen Testordner ausführen.
New-Item -ItemType Directory -Path $parent
$test = .\tests\Prepare-LocalPrintAcceptance.ps1 -Parent $parent -PrinterName 'TEST Label'
$test | Format-List
Import-Module .\GUI\PrintAgent.psm1 -Force
Get-PrintQueue -QueuePath $test.QueuePath
```

Für den NAS-Test statt des lokalen Pfads einen eigenen UNC-Unterordner mit demselben Namensschema verwenden. Den tatsächlichen Namen des Testdruckers angeben. Die Test-ID, der Queue-Pfad und die Client-ID werden vom Skript erzeugt. Vor einem Druckversuch die Testseite ansehen und den Queue-Pfad prüfen.

### Vorhandenes Druckprofil verwenden

Die synthetische PDF bleibt A4. Bei einem bereits erfolgreich getesteten A5-Profil kann dieselbe PrintAgent-Schnittstelle wie beim GUI-Musterdruck verwendet werden (nur wenn Papier und Zuführung tatsächlich passen):

```powershell
$test = .\tests\Prepare-LocalPrintAcceptance.ps1 -Parent $parent -PrinterName 'TEST Label' -PaperFormat A5 -PaperSource 'Zufuhr 1' -Scaling fit
```

Die Skalierung fit passt die A4-Testseite an A5 an. Das ist nur für diese synthetische Seite vorgesehen, nicht als Empfehlung zum Skalieren realer Versandetiketten. Druckername, Papierformat und Papierzuführung müssen zum tatsächlich funktionierenden GUI-Profil passen. Windows-Standard und Druckertreiber können unterschiedliche Papierformate melden; die Werte allein belegen nicht, welches Papier eingelegt ist. Keine produktiven Einstellungen verändern. Ein früherer submitted-Auftrag bleibt unverändert; jede neue Vorbereitung erzeugt eine getrennte Warteschlange.

### Kontrollierte Druckprüfung

Das folgende Beispiel wird nur bewusst in der isolierten Testumgebung ausgeführt. Es kann genau den vorbereiteten synthetischen Auftrag an den benannten Drucker übergeben. Es wird kein Versandauftrag erstellt. Der Rendererpfad ist an die lokale, vertrauenswürdige SumatraPDF-Installation anzupassen.

```powershell
$renderer = 'C:\Program Files\SumatraPDF\SumatraPDF.exe'
$test | Format-List
# Testdrucker offline schalten und Windows-Status kontrollieren.
.\GUI\Invoke-PrintAgent.ps1 -Submit -QueuePath $test.QueuePath -Client $test.Client -SumatraPath $renderer
Get-PrintQueue -QueuePath $test.QueuePath
# Drucker wieder bereit machen; NUR wenn vorher pending und nicht übergeben:
.\GUI\Invoke-PrintAgent.ps1 -Submit -QueuePath $test.QueuePath -Client $test.Client -SumatraPath $renderer
Get-PrintQueue -QueuePath $test.QueuePath
```

Wird der Drucker trotz Abschaltung als bereit gemeldet, kann Windows einen Auftrag zwischenspeichern. Dann den Versuch abbrechen und die vorhandene Spooler-/Druckausgabe prüfen; keinen neuen Auftrag anlegen. Ein Status inflight, review oder submitted darf nicht zurückgesetzt werden. submitted ist nur die Übergabe, kein physischer Drucknachweis.

| ID | Abnahme | Soll | Nachweis/Ergebnis |
| --- | --- | --- | --- |
| L01 | Paket und SHA-256 | Exakter Commit, identische Prüfsumme | Offen |
| L02 | Separate Installation und Inspect | Keine fehlenden oder veränderten Dateien; keine Aufgaben gestartet | Offen |
| L03 | Testseite erzeugen | Eine gültige synthetische PDF, genau ein pending-Auftrag | Offen |
| L04 | Windows meldet Drucker offline | pending bleibt erhalten, keine Renderer-Übergabe | Offen |
| L05 | Drucker wieder bereit | Eine kontrollierte Übergabe; Testseite physisch prüfen | Offen |
| L06 | Agent erneut aufrufen | submitted bleibt erhalten, keine zweite Ausgabe | Offen |
| L07 | Wiederholung über dedizierten NAS-Testordner | UNC, Sperren, Hash und Ausgabe geprüft | Offen |
| L08 | Agent im isolierten Watch-Modus | Frische Heartbeats; veraltete Meldung nach Stop/Unterbrechung | Offen |
| L09 | GUI und Warnungsübersicht | Status und Hinweise entsprechen Testdaten | Offen |
| L10 | Störungsprotokoll und Export | CSV intern; ZIP enthält ausschließlich aggregierte Werte | Offen |

Die Prüfung ist nicht durch einen Testlauf auf dem GitHub-Windows-Runner ersetzbar. L04/L05 hängen von den tatsächlichen Treibermeldungen ab; L07 von der konkreten SMB-Freigabe. Für L08 den Watch-Modus nur im separaten Testkonto und mit der erzeugten Client-ID/Queue verwenden; zum Beenden Ctrl+C. Keine produktiven Tasks registrieren. Die eigenen Testdaten und Nachweise bis zur Abnahme erhalten.

## Weitere Abnahmehinweise

- Eigenen Testordner und synthetische PDF-Testdateien verwenden.
- Drucker offline/online, Neustart und NAS-Verbindung prüfen.
- Dashboard, Warnungen, Heartbeat und CSV-/ZIP-Export prüfen.
- Kein echtes Label, keine produktive Warteschlange und kein automatischer Nachdruck.
- Keine neuen produktiven Aufgaben oder Verknüpfungen aktivieren.
- Nach Abschluss kann der getrennte Testordner manuell archiviert werden; produktive Installation und Daten bleiben bestehen.

Der Installations-Manifestkanal lautet `v1.19-dev`. Die Wartung akzeptiert auch die bekannten v1.18-Kanäle für eine ausdrücklich angeforderte Inspektion/Side-by-side-Migration. Ein Wechsel der aktiven Verknüpfung oder der Aufgaben ist nicht Bestandteil der Testinstallation.
