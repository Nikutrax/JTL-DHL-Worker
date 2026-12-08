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

## Praktische Abnahme

- Eigenen Testordner und synthetische PDF-Testdateien verwenden.
- Drucker offline/online, Neustart und NAS-Verbindung prüfen.
- Dashboard, Warnungen, Heartbeat und CSV-/ZIP-Export prüfen.
- Kein echtes Label, keine produktive Warteschlange und kein automatischer Nachdruck.
- Keine neuen produktiven Aufgaben oder Verknüpfungen aktivieren.
- Nach Abschluss kann der getrennte Testordner manuell archiviert werden; produktive Installation und Daten bleiben bestehen.

Der Installations-Manifestkanal lautet `v1.19-dev`. Die Wartung akzeptiert auch die bekannten v1.18-Kanäle für eine ausdrücklich angeforderte Inspektion/Side-by-side-Migration. Ein Wechsel der aktiven Verknüpfung oder der Aufgaben ist nicht Bestandteil der Testinstallation.
