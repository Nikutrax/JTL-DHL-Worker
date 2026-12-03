# PrintAgent v1.18 – Teststatus

Stand: 03.12.2026

## Erfolgreich getestet

- Windows GUI SmokeTest und Theme-Wechsel.
- Offline-Tests des PrintAgent inklusive Client-Zuordnung und doppelter Übernahme.
- SumatraPDF, dynamische Drucker-, Papier- und Papierzufuhrauswahl.
- Physischer A5-Testdruck mit noscale ohne zusätzliches Leerblatt.
- Lokale Druckerprofile nach GUI-Neustart wiederhergestellt.
- Dedizierte UNC/NAS-Testwarteschlange: zwei Aufträge für unterschiedliche Client-IDs.
- Erster Durchlauf: genau ein physischer Ausdruck für den eigenen Client; fremder Auftrag bleibt pending.
- Zweiter Durchlauf: kein erneuter Ausdruck; Status unverändert.
- Watch-Modus: neu eingestellter eigener Auftrag automatisch submitted, fremder Auftrag weiterhin pending. Physischer Ausdruck dieses zusätzlichen Auftrags noch nicht separat bestätigt.

## Weitere erfolgreiche Tests am 03.12.2026

- Vorhandene SumatraPDF-Installation über GUI erkannt und Pfad gespeichert; NAS-Konfiguration nach Neustart erhalten. File.Replace mit explizitem Sicherungspfad korrigiert.
- Windows-Aufgabe installiert und erfolgreich gestartet; physischer A5-Druck von NAS-TEST-004 bestätigt.
- Fensterloser Start über WScript bestätigt; wiederkehrender Auslöser und automatischer Wiederanlauf nach erzwungenem Prozessabbruch anhand neuer PID und Protokoll bestätigt.
- Zwei konkurrierende Agent-Prozesse auf demselben Windows-Client: NAS-TEST-005 genau einmal physisch gedruckt; fremder Client-Auftrag blieb pending.
- NAS-Testordner vorübergehend umbenannt: Queue unavailable protokolliert, Agent blieb Running, bestehende Aufträge erhalten. Nach Wiederherstellung genau ein physischer Ausdruck des neuen Testauftrags bestätigt. Kein vollständiger Netzwerkausfall simuliert.

## Musteretiketten – Windows-Abnahme 03.12.2026

- 44 lokale PDFs erkannt (Dateinamenprüfung), Ordner nach Neustart geladen.
- Produktformat und gespeicherte Druckerprofile übernommen.
- Integrierte Windows-PDF-Vorschau, Einpassen, 150%-Zoom, Light/Dark Mode und kompakte Darstellung per Screenshot bestätigt.
- Papierwarnung A4 auf A5 sichtbar; bei 910-300-700 auf A5 nicht sichtbar.
- Physischer Muster-Testdruck mit GUI-Stand ee4b3e857b40b6618ac05567c6c0e8df30ed1462 vom Anwender bestätigt.
- Sandbox 910-300-700 und bestehendes Produktionsetikett unterscheiden sich im Layout: Sendungsnummern-Barcode des Sandbox-Musters reicht auf perforiertem Papier über den rechten Streifen. Kein Eingriff in DHL-Barcodes, keine automatische Kompensation. Produktionslayout separat prüfen.
- Originale Muster bleiben lokal bis schriftliche DHL-Freigabe vorliegt.
- Offen: fehlende Einzelformate im Auswahlmenü, maschinelle Barcode-Lesbarkeit, umfassende Drucker-/Produktmatrix.

## Client-Installation und paralleles Update – Windows-Test 03.12.2026

- Grafische Client-Installation mit 23 Quelldateien, bestehendem SumatraPDF und Desktop-Verknüpfung bestätigt.
- Installierte GUI: Sandbox-Farbanzeige in Light/Dark Mode, 44 lokale Musterdateien und bestehende Druckerprofile bestätigt.
- Aktualisierter Assistent erkennt bestehende Installation und SumatraPDF; Überschreiben gesperrt.
- Wartung: Integritätsprüfung ohne fehlende oder veränderte Dateien, paralleles Update in neuen Beta-Ordner mit 27 Quelldateien erfolgreich.
- Anwender bestätigte fensterlosen GUI-Start, deutsche Skalierungsbezeichnungen, gespeicherten Dark Mode sowie erhaltene Muster- und Druckerprofile.
- Aktivierung beider Verknüpfungen erfolgreich: Integritätsprüfung beider Installationen, Sicherung der alten Links, neue Desktop-/Startmenü-Verknüpfungen ohne Test-Zusatz. Desktop-Symbol und fensterloser Doppelklick-Start mit gespeichertem Dark Mode vom Anwender bestätigt. Keine automatische Worker-Aufgaben-Umschaltung.
- Reversible Stilllegung der alten Client-Testinstallation nach sauberer Integritätsprüfung erfolgreich; Verzeichnis archiviert, keine Daten oder Zugangsdaten gelöscht.
- Fensterloser Setup-Launcher und eigenes WPF-Fenstersymbol getestet; Taskleiste zeigt weiterhin PowerShell-Symbol.

## Isolierte Server-Installation auf Windows-Client – 03.12.2026

- Server-Rolle mit separatem Programm- und Datenordner installiert (28 Quelldateien); keine Verknüpfungen, Aufgaben oder Worker gestartet.
- 18 erwartete Unterverzeichnisse erstellt, DHL/GLS getrennt, Status/Sandbox vorhanden.
- Gesperrter Konfigurationsentwurf: Environment=Sandbox; ProductionEnabled, AutoProductionEnabled, CsvAutomationEnabled, ProductionValidationEnabled, OttoHybridEnabled, AutoPrintPdf und SharedPrintEnabled jeweils False. Alle Versandpfade innerhalb des Testdatenordners, SharedPrintQueuePath leer.
- Installierte GUI gestartet, Konfiguration geladen, Statusablage erkannt, alle vier Kennzahlen 0; Original unverändert.
- Systemübersicht erkennt deaktivierte Client-Druckaufgabe, keine sichtbaren Worker-Kandidaten.
- SHA256-Integritätsprüfung der Server-Installation: keine fehlenden, zusätzlichen oder veränderten Dateien.
- Beta2 (8fd90a73bda5ef188e81c99ea78dc22c936cdb70): eigene Windows-AppUserModelID; eigenes Fenster- und Taskleistensymbol per Screenshot bestätigt. Fensterloser Start und gespeicherter Dark Mode ebenfalls bestätigt.
- Beta2: beim Laden des gesperrten Server-Konfigurationsentwurfs wird der Standardmodus mit korrektem gemeinsamen Hauptordner erkannt; sichtbare Versandpfade unverändert. Abweichende Einzelpfade und UNC-Erkennung noch separat testen.
- Offen: Server-Aufgabeninstallation mit benanntem Ausführungskonto, Einzelplatzinstallation. Kein Produktionsserver-Test.

## Server-Autostart – isolierter Windows-Test 03.12.2026

- Alle 21 installierten PS1/PSM1-Dateien ohne Parserfehler.
- Separate Aufgabe JTL-Shipping-Server-Test mit lokalem Heartbeat-Skript unter SYSTEM, Startup-Trigger, IgnoreNew, unbegrenzter Laufzeit und RestartCount 999 registriert. Kein DHL-Worker und keine API-Aufrufe.
- Manueller Aufgabenstart erfolgreich: PID 4616, Heartbeat alle fünf Sekunden. Erzwungener Prozessabbruch: Ready, LastTaskResult 4294967295, kein beobachteter Wiederanlauf allein durch RestartCount.
- Zusätzlicher Once-Trigger mit unbegrenzter minütlicher Wiederholung: automatischer Start 12:27:17, PID 12600. Nach erneutem Prozessabbruch automatische Wiederaufnahme 12:29:08, PID 18224, Running unter SYSTEM bestätigt.
- Offen: tatsächlicher Windows-Neustart, Integration der Aufgabenregistrierung, produktives Ausführungskonto mit NAS-Berechtigungen und DPAPI-Zugangsdaten. SYSTEM ausschließlich für lokalen Test; kein produktiver Worker geändert.

## Server-Aufgabenregistrierung und NAS-Berechtigungen – 03.12.2026

- Beta2: Standardordner lokal und UNC erkannt; abweichender LabelPath bleibt im Expertenmodus erhalten.
- Lokale und dedizierte NAS-Teststruktur: jeweils 15/15 Verzeichnisse erreichbar, auflistbar und beschreibbar im interaktiven Benutzerkonto.
- NAS-Konfigurationsentwurf gespeichert und erneut gelesen: sieben Sicherheitsschalter False, Sandbox, UNC-Versandpfade und Test-Druckwarteschlangenpfad erhalten.
- Install-ServerWorkerTask.ps1: Vorschau und Registrierung mit benanntem Windows-Konto erfolgreich. Aufgabe Disabled, Password-Logon, Limited, Startup-Trigger, PT1M-Wiederholung ohne Duration, RestartCount 999, ExecutionTimeLimit PT0S, IgnoreNew.
- Separate NAS-Prüfaufgabe mit Password-Logon und Limited: nichtinteraktive Ausführung, Auflisten des NAS-Testhauptordners sowie Anlegen, Lesen und Entfernen einer Prüfdatei erfolgreich, Rückgabecode 0. Keine Prüfung sämtlicher Unterordner unter diesem Ausführungskonto und kein tatsächlicher Neustart ohne Anmeldung.
- NAS-Prüfaufgabe entfernt; drei verbleibende Testaufgaben deaktiviert. Kein DHL-Worker gestartet, keine Versandbuchung. Produktivserver unverändert.

## Grafische Server-Diagnose – Windows-Abnahme 03.12.2026

- Beta3: Vorschau, Sicherheitsabfrage, Windows-Kennwortdialog und deaktivierte Registrierung erfolgreich. Aktivierung und Startanforderung über GUI erfolgreich; Running und Heartbeat PID 1320 mit zwei Einträgen im Abstand von 30 Sekunden, alle Worker-Pfade lesbar im benannten Konto.
- Stoppen + deaktivieren über GUI erfolgreich; alle vier Testaufgaben Disabled. Keine API-Aufrufe oder Versandbuchungen.
- Überarbeitung danach: beschriftete Felder, begrenzte scrollbare Vorschau, größere Aufgabenliste, deutsche Status-/Datums-/Rückgabecode-Anzeige, statusabhängige Schaltflächen, lokales Diagnoseprotokoll, deutscher Kennwortdialog, keine irrelevanten Zugangsdatenwarnungen. Diese neue Oberfläche muss erneut unter Windows getestet werden.
- Bisherige Screenshots enthalten interne Konten/Pfade oder zeigen überholte Systemansicht; öffentliche neutrale Aufnahmen nach Abnahme ergänzen.

## Beta4 – Windows-Abnahme 03.12.2026

- Überarbeitete Systemseite in Light und Dark Mode bestätigt; deutsche Status-/Datums-/Rückgabecode-Anzeige, scrollbare Vorschau ohne DHL-Warnungen und lokales Diagnoseprotokoll erfolgreich.
- Kollisionsschutz: Beta4 konnte die bestehende Beta3-Diagnoseaufgabe nicht überschreiben oder steuern. Nach eindeutiger Prüfung und Entfernung der deaktivierten Beta3-Aufgabe wurde Beta4 über die GUI registriert.
- Statusabhängige Freigabe der Registrierung und Aktivierung bestätigt. Watchdog startete die Diagnose um 13:24:49 mit neuer PID; drei Heartbeats im 30-Sekunden-Abstand bestätigten lesbare Worker-Pfade. Stoppen und Deaktivieren erfolgreich, alle vier Testaufgaben deaktiviert.
- Kennwortdialog zeigte einen UTF-8-Darstellungsfehler. Beta5 ergänzt BOM für Windows PowerShell 5.1, deutsche Meldungen, optimierte Tabellenspalten, optionale automatische Statusaktualisierung und deutsche neue Diagnoseprotokolle. Beta5 noch nicht unter Windows getestet.

## Beta5 – Windows-Abnahme 03.12.2026

- Light/Dark Mode, deutsche Kollisionsmeldung, vollständige Rückgabecodes und automatische Aktualisierung nach Entfernung der Heartbeat-Aufgabe bestätigt.
- UTF-8-Kennwortdialog korrigiert, deaktivierte Registrierung, Watchdog-Start, deutsche Heartbeats und lesbare NAS-Worker-Pfade bestätigt. Stoppen und Deaktivieren erfolgreich; drei verbleibende Aufgaben deaktiviert.
- Release-Buttonhöhe im Quellcode vereinheitlicht, erneuter visueller Test offen. Kurzzeitige Abweichung zwischen Aufgabenliste und Schaltflächen beobachtet.
- Einzelplatzrolle implementiert; auf ausdrücklichen Anwenderwunsch ohne zusätzlichen Praxistest abgeschlossen. Keine Aussage über getesteten Einzelplatzbetrieb. Neutrale Installationsstandardpfade statt Testpfade; Sicherheitsfreigaben bleiben gesperrt.

## Abschließende Syntaxprüfung – 03.12.2026

- Windows PowerShell Parser: alle 33 PS1/PSM1-Dateien des Commit 1111a8872a4cc2d5f2454b982338c0d05e8e0dcd fehlerfrei geparst (0 Syntaxfehler).
- Einzelplatz-Praxistest auf Anwenderwunsch ausgelassen. Letzte Änderungen an Installationsstandardpfaden, Buttonhöhe und gemeinsamer Aufgabenstatusabfrage nicht erneut praktisch abgenommen.
- Lokale und NAS-Testinstallationen sowie Testaufgaben und temporäre Druckprofile nach Anwenderbestätigung entfernt. Produktivinstallation nicht geändert.
- Öffentliche Vorabversion, keine allgemeine Produktionsfreigabe.

## Offen

- Automatischer Start nach tatsächlicher Windows-Anmeldung.
- SumatraPDF-Erstinstallation auf sauberem Testsystem.
- Gleichzeitiger Zugriff von zwei tatsächlichen PCs und vollständiger Netzwerkausfall.
- Vollständiger Installationsassistent und Druckerfehler-/Recovery-Tests.
- Automatische Anbindung an den Versandworker, produktionsreife Freigabe und Dokumentation.

## Sicherheit

Nur dedizierte Testwarteschlange und Test-PDFs verwenden. submitted bedeutet Übergabe an den Renderer, nicht physischer Drucknachweis. inflight/review nicht automatisch erneut drucken. Keine Versandbuchung durch den PrintAgent. main und Produktionsworker bleiben unverändert. Kein automatischer Start erforderlich, solange nur manuell getestet wird.
