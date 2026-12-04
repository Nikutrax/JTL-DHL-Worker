# JTL Shipping Worker – Multi-Carrier Integrationstest

## Getesteter Ausgangsstand

Commit `f5ce18053eb7bbe3d05e6fe6094f92728f58528f`: fünf erfolgreiche Windows-CI-Workflows (Syntax #515, GUI/Installation #133, CSV #483, GLS offline #137, Zugangsdaten #500).

## Lokaler Test (Windows PowerShell 5.1)

1. ZIP dieses getesteten Commits herunterladen und in einen neuen lokalen Ordner entpacken. Keine vorhandene Installation überschreiben.
2. PowerShell im entpackten Ordner öffnen. `powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File .\GUI\ShippingWorker-GUI.ps1 -SmokeTest` ausführen.
3. GUI ohne SmokeTest mit demselben Befehl starten. Keine produktive Konfiguration laden, keine Aufgaben registrieren, keine echten Versanddaten verwenden.
4. GLS-Versandarten offline prüfen; DHL- und GLS-Druckprofile konfigurieren. Nur neuen Konfigurationsentwurf speichern; separate Testpfade verwenden.
5. Optional den isolierten Installationsregressionstest ausführen: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Test-InstalledPackage.ps1`. Er installiert vorübergehend lokal, prüft Manifest und GUI und entfernt den Testordner wieder. Keine Shortcuts oder Aufgaben.

## Grenzen

GLS-Dispatch bleibt gesperrt. GLS-Retouren und Storno sind Mock-Logik, keine echten API-Operationen. Die gemeinsame simulierte Druckvorbereitung erzeugt keine produktiven Queue-Jobs. Physischer Druck, echte NAS-Mehrclient-Nutzung und GLS-API-Abnahme sind nicht durch diese CI bestätigt. CSV_PUBLISHED_UNCONFIRMED ist keine JTL-Importbestätigung. Keine Freigabe zur Produktion. Bestehende stabile Version und veröffentlichte GUI-Beta bleiben unverändert.
