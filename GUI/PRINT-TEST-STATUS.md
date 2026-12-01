# PrintAgent v1.18 – Teststatus

Stand: 01.12.2026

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

## Offen

- NAS-Konfiguration war in der lokalen JSON-Datei zunächst nicht vorhanden; manuell ergänzt und Werte überprüft. Ursache der GUI-Speicherung noch untersuchen.
- Installation, Start und Anmeldungstest der optionalen Windows-Aufgabe.
- Gleichzeitiger Zugriff von zwei tatsächlichen Clients und NAS-Ausfalltest.
- Automatische Anbindung an den Versandworker, produktionsreife Freigabe und Dokumentation.

## Sicherheit

Nur dedizierte Testwarteschlange und Test-PDFs verwenden. submitted bedeutet Übergabe an den Renderer, nicht physischer Drucknachweis. inflight/review nicht automatisch erneut drucken. Keine Versandbuchung durch den PrintAgent. main und Produktionsworker bleiben unverändert. Kein automatischer Start erforderlich, solange nur manuell getestet wird.
