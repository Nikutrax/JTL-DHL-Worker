# Druckerüberwachung und Offline-Recovery

Entwicklungsstand v1.19. Die Änderung betrifft die gemeinsame PDF-Warteschlange in GUI/PrintAgent.psm1, unabhängig vom Versanddienstleister. Der bisherige produktive DHL-PrintAgent wird dadurch nicht automatisch aktualisiert.

## Verhalten

Vor der atomaren Übernahme eines Druckauftrags prüft der Agent den Windows-Druckdienst (Spooler), die Verfügbarkeit des Druckers und die von Win32_Printer gemeldeten Zustands- und Fehlerwerte. Zusätzlich wird die Gültigkeit des Druckers im Windows-Druckertreiber geprüft.

| Zustand | Verhalten |
| --- | --- |
| OFFLINE | Auftrag bleibt pending |
| PRINTER_BLOCKED | Auftrag bleibt pending, z. B. Papierstau, Papiermangel, angehaltener Drucker |
| SPOOLER_STOPPED | Auftrag bleibt pending |
| PRINTER_UNAVAILABLE | Auftrag bleibt pending |
| STATUS_UNKNOWN | Auftrag bleibt pending |
| READY | Auftrag darf atomar übernommen werden; erneut prüfen, bevor der Renderer gestartet wird |

Der Watch-Modus prüft wartende Aufträge beim nächsten Durchlauf erneut. Der Standardabstand beträgt fünf Sekunden, zuzüglich der Verarbeitungszeit. Nur noch nicht übernommene Aufträge werden automatisch erneut geprüft. Bei einem Fehler nach der Übernahme bleibt der Auftrag inflight oder review und erfordert manuelle Prüfung. Ein Timeout oder Fehler des Renderers berechtigt niemals zum automatischen Nachdruck.

Die GUI und das Agent-Protokoll zeigen den zuletzt beobachteten Wartegrund. Der Wartegrund ist ein Diagnosehinweis, keine zusätzliche Freigabe. Widersprüchliche Statusmarker werden als review behandelt. Bereits an den Renderer übergebene Aufträge bleiben submitted. Dieser Status ist kein Nachweis eines physisch gedruckten Etiketts.

Windows und Druckertreiber können veraltete oder unvollständige Zustände melden. Insbesondere Netzwerkdrucker und USB-Drucker benötigen einen tatsächlichen Offline-/Online-Test. Eine lückenlose Erkennung der physischen Verfügbarkeit oder ein garantiert genau einmal erfolgter physischer Druck ist nicht zugesichert. Es gibt keine automatische Spooler-Leerung und keine automatische Wiederholung bereits übergebener Aufträge.

## Offline-Regression

tests/Test-PrintAgentReadiness.ps1 verwendet synthetische Druckerzustände, eine temporäre Warteschlange und ersetzt die privaten Druckerabfrage- und Rendererfunktionen ausschließlich in der Testmodulinstanz. Kein realer Drucker oder PDF-Renderer wird aufgerufen.

## Lokale Abnahme vor Einsatz

- [ ] Separater Testordner und Testinstallation, keine produktive Warteschlange.
- [ ] Synthetisches Test-PDF verwenden; kein echtes Versandetikett.
- [ ] Drucker ausschalten oder gezielt offline schalten; prüfen, ob der Windows-Treiber den Zustand meldet und der Auftrag pending bleibt.
- [ ] Drucker wieder einschalten; genau eine Übergabe prüfen.
- [ ] Agent neu starten; bereits übergebener Auftrag darf nicht erneut übergeben werden.
- [ ] Papiermangel und angehaltene Warteschlange prüfen.
- [ ] Unklare Renderer-Übergabe nur in isolierter Testumgebung simulieren; manuelle Prüfung, kein automatischer Nachdruck.
- [ ] Prüfen, ob Wartegründe in GUI und Agent-Protokoll sichtbar sind.

Die Hermes-Produktivbuchungssperre bleibt unverändert.

Technische Referenz: https://learn.microsoft.com/de-de/windows/win32/cimwin32prov/win32-printer
