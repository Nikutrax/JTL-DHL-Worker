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

## Offen

- Automatischer Start nach tatsächlicher Windows-Anmeldung.
- SumatraPDF-Erstinstallation auf sauberem Testsystem.
- Gleichzeitiger Zugriff von zwei tatsächlichen PCs und vollständiger Netzwerkausfall.
- Vollständiger Installationsassistent und Druckerfehler-/Recovery-Tests.
- Automatische Anbindung an den Versandworker, produktionsreife Freigabe und Dokumentation.

## Sicherheit

Nur dedizierte Testwarteschlange und Test-PDFs verwenden. submitted bedeutet Übergabe an den Renderer, nicht physischer Drucknachweis. inflight/review nicht automatisch erneut drucken. Keine Versandbuchung durch den PrintAgent. main und Produktionsworker bleiben unverändert. Kein automatischer Start erforderlich, solange nur manuell getestet wird.
