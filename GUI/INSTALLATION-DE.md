# JTL Shipping Worker v1.18.0-beta.2 – Einrichtung und Test

Entwicklungszweig, keine Produktionsfreigabe. Stabiles Release bleibt unverändert.

## Installationsarten

| Rolle | Zweck |
| --- | --- |
| Einzelplatz | Versandordner und lokaler Druck auf einem PC |
| Server | Versandordner lokal oder UNC; keine lokale Druckereinrichtung |
| Client | Druckprofile, PDF-Vorschau und zentrale Druckwarteschlange |

1. ZIP des Entwicklungszweigs entpacken; Start-Setup.vbs öffnen (Start-Setup.cmd als Diagnosealternative).
2. Rolle und separate Programm-/Datenordner auswählen, Vorschau prüfen.
3. Installation bestätigen. Vorhandene Installationen werden nicht überschrieben.
4. In JTL / Pfade den gesperrten JSON-Entwurf laden. Standardpfade werden automatisch erkannt; individuelle Pfade bleiben im Expertenmodus erhalten.
5. Erreichbarkeit und Schreibrechte prüfen. Die GUI prüft das aktuell angemeldete Konto, nicht automatisch das Aufgaben-Ausführungskonto.
6. Unter Versanddienstleister DHL-PDF-Format und unter Druckprofilen Windows-Papierformat separat festlegen.
7. Unter Musteretiketten stehen 44 synthetische NikuTRAX-Test-PDFs automatisch bereit. Versandprodukt und Format wählen, Vorschau prüfen und bei Bedarf den isolierten Testdruck bestätigen. Eigene lokale PDF-Ordner bleiben wählbar; Mitgelieferte Muster stellt die integrierte Bibliothek wieder her. Keine Versandbuchung; Produktionslayouts separat prüfen.

## System: Server-Diagnose

Die neue Aufgabenverwaltung ist ausschließlich für Diagnosezwecke im Sandbox-Modus vorgesehen. Sie startet **keinen DHL-Versandworker**. Dieser unterstützt keinen dauerhaften Sandbox-Automatikmodus; der bisherige Registrierungsprototyp ohne Einzeldatei darf nicht aktiviert werden.

- GUI als Administrator starten, Windows-Ausführungskonto und lokalen gesperrten JSON-Entwurf wählen.
- Vorschau prüfen; DHL-Zugangsdaten sind für die Diagnose nicht erforderlich. Die Vorschau erscheint in einem eigenen scrollbaren Bereich.
- Registrieren (deaktiviert): Windows-Kennwort ausschließlich im lokalen Dialog eingeben.
- Aktivieren: der Startup-Trigger und der minütliche Watchdog können die Diagnose starten.
- Starten: sofortige Startanforderung. Status aktualisieren zeigt die Aufgabenliste mit deutschen Statusmeldungen, Datum und Rückgabecode. In Beta5 ist die optionale automatische Aktualisierung alle zehn Sekunden auf der Systemseite vorgesehen. Schaltflächen werden abhängig vom erkannten Aufgabenstatus freigegeben.
- Stoppen + deaktivieren: verhindert erneute Watchdog-Auslösung.
- Die GUI verwaltet nur die eindeutig zu dieser Installation und ausgewählten JSON-Datei passende Diagnoseaufgabe. Bestehende Aufgaben werden nicht überschrieben.
- Diagnoseprotokoll lesen zeigt die letzten 30 Zeilen des aktuell angemeldeten Windows-Kontos; bei abweichendem Ausführungskonto dessen Protokoll separat prüfen.
- Diagnoseprotokoll im LOCALAPPDATA des Ausführungskontos: JTL-Shipping-Worker/server-diagnostic.log. Alle 30 Sekunden Prüfung der Erreichbarkeit und Auflistbarkeit der Worker-Pfade. Keine API-Aufrufe, keine Versandbuchung und keine Schreibprüfung auf dem NAS.
- Schreibrechte unter dem tatsächlichen Ausführungskonto zusätzlich separat prüfen.

## Wartung

Integritätsprüfung, paralleles Update, Aktivierung der neuen Verknüpfungen und reversible Stilllegung über den Wartungsassistenten. Vorher betroffene Aufgaben deaktivieren. Keine Produktivinstallation automatisch migrieren.

## Screenshots

Für öffentliche Dokumentation nur neutrale Beispieldaten verwenden: Installationsrollen, Übersicht, Standard-/Expertenpfade, Musteretiketten ohne personenbezogene Daten, System-Diagnose und Wartung. Interne NAS-Namen, Windows-Konten, Kundendaten, Zugangsdaten und Original-DHL-Etiketten nicht veröffentlichen. Aktuelle Screenshots der neuen Systemseite erst nach Windows-Test ergänzen.

## Teststand

Siehe [Testprotokoll](PRINT-TEST-STATUS.md). Der grundlegende Diagnose-Funktionszyklus wurde mit Beta3 unter Windows erfolgreich getestet. Beta4 wurde in Light und Dark Mode erfolgreich getestet. Beta5: deutsche Meldungen, UTF-8-Kennwortdialog, automatische Statusaktualisierung und Diagnosezyklus unter Windows bestätigt. Einzelplatzinstallation ist implementiert; auf ausdrücklichen Wunsch kein zusätzlicher Einzelplatz-Praxistest. Echter Windows-Neustart, vollständiger Sandbox-Versandtest und Produktionsfreigabe bleiben offen. Standard-Programmpfad ist jetzt %LOCALAPPDATA%/Programs/JTL-Shipping-Worker, Standard-Datenpfad %LOCALAPPDATA%/JTL-Shipping-Worker/Data. Keine automatische Migration vorhandener Installationen.
