# v1.19-dev – Freigabe- und Betriebsleitfaden

Stand 09.12.2026. Entwicklungsstand; keine Produktions- oder Veröffentlichungsfreigabe.

## Paket und Integrität

1. Im Branch feature/v1.19-windows-installer den gewünschten Commit wählen. In Actions die acht Push-Workflows desselben Commits kontrollieren: Syntax, Credentials, CSV, GLS, Hermes, GUI, Quellpaket und Windows-Setup. Alle müssen erfolgreich abgeschlossen sein. Ein früherer Lauf ersetzt keinen aktuellen Lauf.
2. Standard-EXE aus „Windows setup development build“ bzw. Quell-ZIP aus „v1.19 development package“ beziehen. COMMIT.txt und SHA256.txt gehören zum jeweiligen Artefakt. Get-FileHash -Algorithm SHA256 für die dort benannte Datei ausführen und vergleichen. Ein GitHub-Artefakt-ZIP ist nicht mit der darin enthaltenen EXE bzw. dem Quell-ZIP gleichzusetzen.
3. Das Standard-Setup ist unsigned. SignPath Foundation hat den Antrag am 09.12.2026 aufgrund noch nicht ausreichender öffentlicher Sichtbarkeit abgelehnt. Eine unsignierte Standard-EXE ist nach ausdrücklicher Freigabe möglich; fehlende Authenticode-Herausgebersignatur und mögliche SmartScreen-Warnungen transparent ausweisen. SHA-256 ersetzt keine Herausgebersignatur. Keine Sicherheitsrichtlinien umgehen. Offline-Renderer-Paket nicht verteilen. Keine echten Labels, Daten, Profile oder Zugangsdaten in Distributionspakete aufnehmen.

## Einrichtung nach Rolle

| Rolle | Ablauf | Grenzen |
| --- | --- | --- |
| Einzelplatz | Neuer Programmordner, getrennte Datenpfade, Sandbox-Entwurf prüfen, Pfadprüfung ausführen | Keine automatische Produktionsumschaltung |
| Server | Neuer Programmordner, getrennte Sandbox-Pfade, Diagnose bewusst konfigurieren | Aufgabenverwaltung nur für Sandbox-Diagnose; keine automatische Versandbuchung |
| Druckclient | Neuer Programmordner, vorhandenen PDF-Renderer erkennen, eigene NAS-Queue und Client-ID einstellen | Keine Übernahme oder Änderung bestehender Aufgaben ohne separate Migration |

Details: [Windows-Installer](Windows-Installer.md), [GUI-Installation](../GUI/INSTALLATION-DE.md), [CSV-Setup](CSV-Setup.md).

## Betriebsablauf und Störungen

- CSV-Export aus JTL, Validierung, freigegebene Buchung, Label-/Statusdatei und Tracking-CSV. JTL-Import separat anhand Trackingnummer und Versanddatum kontrollieren.
- Druckstatus pending: Ursache beheben, der Watch-Modus prüft erneut. submitted: bereits übergeben, kein automatischer Nachdruck. inflight/review: physische Ausgabe und Spooler manuell prüfen, keine automatische Wiederholung.
- Bei NAS-/Agent-Ausfall Statusmeldung und Queue-Erreichbarkeit prüfen. Veraltete Heartbeats sind keine sichere Aussage über den Druckerzustand.
- Bei unklarer Versandbuchung zuerst beim Carrier und anhand persistenter Statusdaten abgleichen. Keine Statusdateien löschen und nicht einfach neu buchen.
- Bei Update neue Installation parallel vorbereiten, bestehende Daten sichern, Integrität prüfen, erst nach bewusstem Stopp der betroffenen alten Aufgabe umstellen. Niemals zwei buchende Worker auf dieselben Eingabedaten ansetzen. Bei Rückfall Buchungsstatus erhalten und unklare Vorgänge zuerst abgleichen.

## Nachweise und Freigabegrenzen

| Bereich | Nachweis bzw. offener Punkt |
| --- | --- |
| Setup und physischer Druck | Praktische Abnahme 08.12.2026, siehe Windows-Abnahme |
| NAS, Watch-Modus und konkurrierende Agenten | Frühere dokumentierte Praxistests, Grenzen beachten |
| Neue Aufgabenverwaltung und Rollen | Automatisierte Regression; Zielsystemabnahme nicht als bestanden behaupten |
| GLS | Offline-Adapter vorhanden; echte Sandbox-Validierung nach Zugang |
| Hermes | Offline-Adapter vorhanden; Zugang, Endpunkte, API-Abnahme offen; produktive Dispatch-Sperre bleibt |
| DHL-Musterlabels | Keine Veröffentlichung ohne bestätigte Erlaubnis |
| Signatur und Lizenz | Unsignierte Standard-EXE nach gesonderter Freigabe möglich; tatsächliche Compilerbedingungen und Lizenzentscheidung dokumentieren; spätere Signierung separat in #31; keine Offline-Renderer-Distribution |
| Veröffentlichung | Ausdrückliche Freigabe, abschließender Artefaktnachweis; stabile Version bis dahin unverändert |

[Windows-Abnahme](Windows-Installer-Abnahme.md) · [NAS-Praxisabnahme](Testinstallation-v1.19.md) · [Drucker-Offline-Recovery](Drucker-Offline-Recovery.md) · [GLS](GLS-Setup.md) · [Hermes](Hermes-Sandbox-Abnahme.md).

Eine vollständige technische Regression ersetzt weder die Freigabe durch den Betreiber noch eine echte Carrier-API-Abnahme. Keine produktiven Daten oder Aufgaben für redundante Tests verändern.

## Testetiketten

44 synthetische Test-PDFs werden mit dem Programm ausgeliefert. Für diese Druck- und Formatprüfungen wird keine DHL-API benötigt. Die Originaletiketten bleiben unveröffentlicht; eine gesonderte Freigabe dafür ist weiterhin offen (#32). Die Testbibliothek ersetzt keine Prüfung tatsächlicher Versandetiketten.
