# JTL Shipping Worker v1.19-dev – Versionshinweise

Stand: 08.12.2026. **Entwicklungs- und Testversion, kein stabiles Release.**

## Erweiterungen gegenüber v1.18

- Hermes: lokal vorbereitete OAuth2-Authentifizierung, DPAPI-Zugangsdaten, nationale Auftrags- und Etikettenmodule, Retouren, Mock-HTTP-Server, persistente Buchungs- und CSV-Testabläufe, Auftragsabgleich und GUI-Druckprofilentwürfe. Der produktive Hermes-Versand bleibt im Hauptworker gesperrt.
- Gemeinsamer PrintAgent: Windows-Druckerstatus, Offline-Warteschlange, automatische erneute Prüfung nur noch nicht übernommener Aufträge, exklusive Auftragsübernahme, persistenter Claim, PDF-SHA-256 und Schutz vor unkontrolliertem Nachdruck.
- Zentrale PrintAgent-Meldungen: Zielintervall 15 Sekunden; veraltet nach 60 Sekunden; getrennte Instanzen und Warnung bei mehrfach belegten Client-IDs; begrenzte Pflege alter eigener Meldungen.
- GUI: Versand- und Druck-Dashboard, Druckerstatus, PrintAgents, Warnungszentrale, optionales lokales Störungsprotokoll, CSV-Export und bereinigtes Diagnose-ZIP.
- Installation: eigenständiger v1.19-dev-Programmordner, kein Überschreiben der bestehenden Installation, Manifest mit SHA-256, deutschsprachige Dokumentation und isolierte Installationsregression.

## Sicherheitsgrenzen

Alle echten Hermes-Buchungen bleiben gesperrt. GLS-Produktivversand ist nicht freigegeben. Die vorhandenen DHL-Produktivinstallationen werden nicht aktualisiert oder umgestellt. Die Windows-Druckermeldungen, CSV-Bereitstellungen und Heartbeats ersetzen weder physischen Drucknachweis noch bestätigten JTL-Import. Unklare Übergaben erfordern manuelle Prüfung.

Das Diagnose-ZIP enthält ausschließlich aggregierte Zahlen, Programm-/Umgebungsangaben und Abfrageinformationen; keine Rohlogs, Adressen, Trackingnummern, Rechner-/Druckernamen, Zugangsdaten oder Konfigurationen. Der getrennte CSV-Export enthält interne Referenzen und muss vor Weitergabe geprüft werden.

## Abnahme

Die tatsächlichen CI-Ergebnisse des jeweiligen Paket-Commits in GitHub Actions prüfen. Frühere erfolgreiche Läufe gelten nicht automatisch für neue Änderungen.

Offen: praktische NAS-/SMB-Abnahme mit echten Druckern, lokale Installation beim Betreiber, echte GLS-Sandbox-Validierung je Freigabe und Hermes-Authentifizierungsfreigabe, Sandbox-Endpunkte, Zugangsdaten und API-Abnahme. Kein stabiles Release und keine Produktivumschaltung ohne separate Freigabe.

Siehe [Testinstallation](Testinstallation-v1.19.md), [Drucker-Offline-Recovery](Drucker-Offline-Recovery.md), [Hermes-Setup](Hermes-Setup.md) und [Hermes-Sandbox-Abnahme](Hermes-Sandbox-Abnahme.md).
