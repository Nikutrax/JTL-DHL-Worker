# Druckerüberwachung und Offline-Recovery

Entwicklungsstand v1.19. Die Änderung betrifft die gemeinsame PDF-Warteschlange in GUI/PrintAgent.psm1, unabhängig vom Versanddienstleister. Der bisherige produktive DHL-PrintAgent wird dadurch nicht automatisch aktualisiert.

## Verhalten

Vor der atomaren Übernahme eines Druckauftrags prüft der Agent den Windows-Druckdienst (Spooler), die Verfügbarkeit des Druckers und die von Win32_Printer gemeldeten Zustands- und Fehlerwerte. Zusätzlich wird die Gültigkeit des Druckers im Windows-Druckertreiber geprüft. Bei Standard-TCP/IP-Anschlüssen (RAW oder LPR) wird der tatsächlich in Windows konfigurierte Host und TCP-Port geprüft (Verbindungsversuch bis 1.200 ms, ohne Druckdaten). Nicht erreichbare Anschlüsse werden als OFFLINE behandelt, nicht auswertbare Konfiguration als STATUS_UNKNOWN. Die Prüfung wird vor und nach der Übernahme ausgeführt. Andere Anschlussarten (z. B. USB/WSD) bleiben von den Windows-Meldungen abhängig. Ein erfolgreicher TCP-Verbindungsaufbau beweist weder Papierverfügbarkeit noch physischen Druck. Die zentrale Agent-Statusmeldung verwendet ebenfalls die TCP-Prüfung mit einem ungefähren Zeitbudget von acht Sekunden; danach noch nicht geprüfte bereite Drucker werden als STATUS_UNKNOWN gemeldet.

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

## Parallele Agenten und Neustart

Die Übernahme erfolgt unter einer exklusiven, auftragsbezogenen Dateisperre (`dispatch.lock`) und durch Umbenennung von `pending` nach `inflight`. Der Agent prüft alle Statusmarker innerhalb der Sperre erneut. Die Sperrdatei bleibt bestehen; entscheidend ist der exklusive Dateihandle, der beim Prozessende freigegeben wird. Ein erneuter Testlauf hatte zuvor einen sporadischen Konflikt beim Wechsel des inflight-Markers gezeigt. Die Claim-Datei wird exklusiv neu angelegt und auf den Datenträger geschrieben; sie enthält Auftrags-ID, Client, Rechner, Zeit und PDF-Prüfsumme. Vorhandene Claim- oder Fehlernachweise verhindern eine automatische erneute Übergabe, auch wenn ein pending-Marker auftaucht.

Während der Übergabe an den Renderer hält der Agent die geprüfte PDF-Datei schreibgeschützt geöffnet. Die SHA-256-Prüfsumme und PDF-Signatur werden anhand dieser geöffneten Datei überprüft. Verknüpfte PDF-Dateien und widersprüchliche Auftragsidentitäten werden abgelehnt.

Der Test `tests/Test-PrintAgentConcurrency.ps1` startet zwei getrennte PowerShell-Prozesse, die denselben synthetischen Auftrag gleichzeitig übernehmen wollen. Die Abnahme verlangt genau einen simulierten Renderer-Aufruf, eine unveränderbare PDF während der Übergabe und keine erneute Übergabe nach einem Neustart. Der Test läuft auf einem lokalen Windows-Dateisystem; die konkrete NAS-/SMB-Freigabe muss vor produktivem Einsatz separat geprüft werden.

Ein unterbrochener inflight-Auftrag wird bewusst nicht automatisch zurückgesetzt. Eine unklare physische Druckausgabe erfordert eine manuelle Prüfung.

## Druckerübersicht in der GUI

Der neue Reiter **Druckerstatus** zeigt für jede Kombination aus Client und Drucker den ermittelten Status einschließlich Standard-TCP/IP-Prüfung (nur für den lokal ausgewählten Client), wartende und blockierte Aufträge, Prüffälle, bereits übergebene Aufträge und zuletzt gespeicherte Wartegründe. Die Zuordnung zum lokalen Rechner beruht auf der konfigurierten Client-ID; diese muss eindeutig sein. Andere Clients werden nicht direkt abgefragt. Für sie ist der zuletzt gespeicherte Wartegrund lediglich ein Hinweis, kein aktueller Online-/Offline-Nachweis.

Die Übersicht wird über **Status aktualisieren** manuell geladen. Bei einer fehlenden oder nicht erreichbaren Warteschlange bleiben die Auftragszahlen leer. Der Reiter löst keine Druckaufträge, Nachdrucke oder Statusänderungen aus. Der Test `tests/Test-PrinterOverview.ps1` prüft die Anzeige mit synthetischen Daten.

## Zentrale PrintAgent-Überwachung (Heartbeat)

Benannte PrintAgents im Watch-Modus veröffentlichen kleine JSON-Statusdateien im Unterordner `.agent-status` der ausgewählten gemeinsamen Warteschlange. Jede Prozessinstanz hat eine eigene zufällige ID. Statusdateien werden zunächst temporär geschrieben und anschließend atomar ersetzt. Die Meldungen enthalten ausschließlich Client-ID, Rechnername, Instanz-ID, UTC-Zeitpunkt, Phase und Druckernamen und ermittelte Zustände einschließlich Standard-TCP/IP-Prüfung. Keine Sendungsdaten, Zugangsdaten, PDFs oder Druckbefehle.

Die Meldung erfolgt angestrebt alle 15 Sekunden im normalen Polling-Betrieb. Während eines längeren Druckvorgangs oder einer blockierenden Windows-/NAS-Abfrage kann sie verzögert sein. Nach 60 Sekunden gilt die letzte Meldung als veraltet; daraus lässt sich nicht ableiten, ob der Rechner ausgeschaltet, der Agent blockiert oder die NAS-Verbindung unterbrochen ist. Uhren müssen synchronisiert sein. Bei einer Abweichung in die Zukunft von mehr als 15 Sekunden wird eine Uhrzeitwarnung angezeigt.

Im Reiter **PrintAgents** der GUI kann die ausgewählte NAS-Warteschlange schreibgeschützt abgefragt werden. Die Option **Alle 15 Sekunden aktualisieren** ist standardmäßig deaktiviert und läuft nur im geöffneten Reiter; beim Wechsel oder Schließen des Fensters stoppt sie. Die NAS-Abfrage erfolgt synchron und kann bei einer gestörten Verbindung die GUI vorübergehend blockieren. Die GUI zeigt aktuelle, veraltete, beendet gemeldete, fehlende und ungültige Meldungen sowie mehrere gleichzeitig aktuelle Instanzen derselben Client-ID. In letzterem Fall wird kein Druckerstatus als aktuell bestätigt. Bei fehlendem NAS-Zugriff wird keine Aussage zur Erreichbarkeit getroffen. Die Meldungen sind Diagnosehinweise, keine Authentifizierung oder Druckfreigabe. Die eigentliche Druckübernahme bleibt ausschließlich durch die bestehende Warteschlangenlogik abgesichert.

Der Statusordner benötigt dieselben vertrauenswürdigen SMB-Zugriffsrechte wie die Druckwarteschlange. Keine Veröffentlichung im Internet. Nach einer erfolgreichen eigenen Statusmeldung prüft der Agent beim Start und danach frühestens alle 24 Stunden seine alten Statusdateien. Nur gültige Meldungen derselben Client-ID und desselben Rechners, deren Meldungszeit und Dateizeit beide älter als sieben Tage sind, werden entfernt (maximal 100 pro Durchlauf). Die aktuelle Instanz, fremde Clients, ungültige Dateien und Druckaufträge bleiben unangetastet. Eine gemeinsame exklusive `.heartbeat.lock`-Dateisperre schützt aktualisierte Agent-Versionen vor gleichzeitigen Schreib- und Bereinigungsvorgängen. Ältere Agent-Versionen beachten diese Sperre nicht; für die automatische Bereinigung müssen die Agenten daher auf demselben Entwicklungsstand betrieben werden. Verwaiste Meldungen stillgelegter Clients können nach manueller Prüfung archiviert werden. Bei mehr als 2.000 JSON-Dateien wird die Anzeige bewusst abgebrochen, bis der Ordner bereinigt wurde. Ein Ausfall der Statusmeldung darf nicht zur erneuten Druckübergabe führen.

Automatisierter Test: `tests/Test-PrintAgentHeartbeat.ps1`. Reale NAS-/SMB- und Druckertreiber-Abnahme steht aus.

## Versand- und Druck-Dashboard

Der Startreiter **Übersicht** zeigt die bereitgestellten Pakete des heutigen Buchungsdatums nach DHL, GLS, Hermes und unbekanntem Versanddienstleister. Die Versandstatistik verwendet nur Statusdateien der ausgewählten Umgebung. Die Paketreferenz und Umgebung müssen zur Datei passen; unlesbare oder widersprüchliche Dateien werden gesondert gezählt. Bereitgestellte Tracking-CSV-Dateien sind kein Nachweis einer JTL-Übernahme oder der Zustellung. Ein ungültiges oder zukünftiges Buchungsdatum wird nicht in die Tagesstatistik einbezogen.

Die Druckzahlen beziehen sich auf die ausgewählte lokale oder NAS-Warteschlange (alle Umgebungen), nicht auf die ausgewählte Versandumgebung. Angezeigt werden wartende Aufträge, Druckprüffälle, Aufträge mit Wartegrund und bereits übergebene Aufträge. Die zentrale Agent-Zahl zählt eindeutige Client-IDs; veraltete, fehlende oder widersprüchliche Meldungen zählen als Prüffälle. Offline-Drucker werden nur aus aktuellen eindeutigen Agent-Meldungen gezählt. Die Zahl erfasst keine Drucker ohne aktuelle Meldung.

Ein Gedankenstrich bedeutet: keine verlässlichen Daten für diese Quelle verfügbar. Null bedeutet: Die Quelle konnte gelesen werden, es wurden keine passenden Einträge gefunden. Versand-, Druck- und Agentdaten werden unabhängig voneinander gelesen. Die Übersicht und ihre optionalen 30-Sekunden-Aktualisierungen sind rein lesend. Schaltflächen öffnen die jeweiligen Detailreiter, ohne Aktionen auszulösen. NAS-Abfragen können die GUI bei einer gestörten Verbindung vorübergehend blockieren.

## Warnungszentrale

Der Reiter **Warnungen** fasst die aktuell erkennbaren Auffälligkeiten aus Versandstatus, Druckwarteschlange und zentralen PrintAgent-Meldungen zusammen. Auf der Startseite erscheinen die Anzahl kritischer Prüffälle und Warnungen sowie ein direkter Zugang zum Reiter.

- **Kritisch:** unklare Versandbuchung, unklare CSV-Freigabe, widersprüchliche Statusdatei oder unklarer Druckauftrag. Manuelle Klärung erforderlich; keine automatische Neubuchung oder Wiederholung.
- **Warnung:** Druckerfehler, nicht verfügbare Datenquelle, veraltete oder widersprüchliche Agent-Meldung sowie nicht auswertbares Buchungsdatum.
- **Hinweis:** zusammengefasste Tracking-CSV-Bereitstellungen ohne bestätigte JTL-Übernahme; dieser normale Zwischenstatus allein gilt nicht als Störung.

Die Liste zeigt Referenz, Bereich, Priorität, Beschreibung, Handlungsempfehlung, Abfragezeit und gegebenenfalls die in der Quelldatei enthaltene Zeitangabe. Die Quellzeit kann das ursprüngliche Buchungs- oder Auftragsdatum sein, nicht der Eintrittszeitpunkt eines Fehlers. Die Liste ist eine aktuelle Momentaufnahme, kein dauerhaftes Ereignisprotokoll. Kritische Fälle können separat gefiltert werden. Die Aktualisierung liest dieselben Quellen wie das Dashboard und verändert keine Versand- oder Druckdaten. Eine fehlende zentrale Agent-Abfrage wird nur bei ausgewählter NAS-Warteschlange als Warnung behandelt. Bei einem nicht lesbaren Status sind keine Rückschlüsse auf tatsächliche Druckausgabe oder physische Erreichbarkeit möglich.

## Lokales Störungsprotokoll

Der Reiter **Störungsprotokoll** kann kritische Prüffälle und Warnungen dauerhaft auf diesem Windows-Arbeitsplatz aufzeichnen. Die Option **Lokal aufzeichnen** ist beim Programmstart ausgeschaltet; sie wird bewusst je GUI-Sitzung aktiviert. Die Dateien unter `%LOCALAPPDATA%\JTL-Shipping-Worker\IncidentHistory` bleiben beim Beenden erhalten. Die Aufzeichnung erfolgt bei manueller Statusabfrage oder der aktivierten Aktualisierung der Übersicht, nicht als unabhängiger Serverdienst. Bei geschlossener GUI entstehen keine neuen Beobachtungen.

Pro Fall werden erste und letzte Beobachtung, Priorität, Bereich, Referenz, Meldung sowie gegebenenfalls das Ende der Beobachtung in UTC gespeichert. Identische erneut gemeldete Fälle aktualisieren den bestehenden Eintrag. Nach einer zwischenzeitlich nicht mehr gemeldeten Störung beginnt bei erneutem Auftreten ein neuer Eintrag. Normale Hinweise zur unbestätigten JTL-Übernahme werden nicht protokolliert.

**Nicht mehr gemeldet** bedeutet lediglich, dass dieselbe Auffälligkeit bei einer späteren erfolgreichen Abfrage der zugehörigen Quelle nicht mehr auftrat. Das ist keine bestätigte Reparatur, keine JTL-Importbestätigung und kein physischer Drucknachweis. Wenn die betreffende Quelle nicht verfügbar ist, bleiben bestehende Fälle offen. Die Zeiten geben die Beobachtungen dieser GUI wieder, nicht den tatsächlichen Beginn oder das tatsächliche Ende einer Störung.

Die Protokolle sind nach Versandumgebung, eingegebenem Status- und Druckwarteschlangenpfad sowie Client-Einstellung getrennt. Pfad- oder Konfigurationswechsel können daher eine andere Historie anzeigen. Nur lokale Festplatten sind zulässig; die Protokolle werden nicht auf die NAS-Freigabe geschrieben. Exklusive Dateisperre und atomare Dateiersetzung verhindern konkurrierende Schreibvorgänge derselben aktualisierten GUI. Unlesbare Protokolle werden nicht überschrieben. Geschlossene Beobachtungen werden nach 30 Tagen bei einer erfolgreichen Aktualisierung bereinigt; offene Fälle bleiben erhalten. Bei mehr als 2.000 Einträgen oder 4 MiB pro Historie wird die Speicherung abgebrochen, bis der Betreiber die Datei geprüft hat. Die Historie enthält Diagnose- und Auftragsreferenzen und soll nicht öffentlich weitergegeben werden.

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
