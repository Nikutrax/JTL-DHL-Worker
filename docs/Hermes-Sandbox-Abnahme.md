# Hermes – Sandbox-Abnahme v1.19

Stand: 08.12.2026. **Testplan, keine Schnittstellenfreigabe.**

Ausgangsstand: Commit [7e0a3ba](https://github.com/Nikutrax/JTL-Shipping-Worker/commit/7e0a3ba9711cd4e4cae5b44091dac6ea41be7446), sechs erfolgreiche GitHub-Actions-Workflows. Siehe [Hermes-Setup](Hermes-Setup.md). Die bisherigen Tests nutzen ausschließlich simulierte API-Antworten. Die folgenden Live-Sandbox-Tests sind noch nicht ausgeführt; ein freigegebener HTTP-Transport muss nach Erhalt der tatsächlichen Endpunkte implementiert und geprüft werden.

## 1. Voraussetzungen und Rückmeldung von Hermes

- [ ] Schriftliche Bestätigung, dass jeder Geschäftskunde seine eigene Client ID und sein eigenes Client Secret lokal über Client Credentials einsetzen darf.
- [ ] Klärung einer möglichen Softwarepartner-Einstufung und etwaiger Gebühren.
- [ ] Offizielle Sandbox-URL für OAuth2 und HSI; erforderliche Berechtigungen, Header und gegebenenfalls zusätzliche Identifikatoren.
- [ ] Sandbox-Geschäftskundenzugang und zulässige Testadressen.
- [ ] Freigeschaltete nationale Paketprodukte, Paketklassen, Gewichts- und Volumenvorgaben.
- [ ] Freigeschaltete Retourenprodukte, PDF-/QR-Code-Formate und PaketShop-Zustellung.
- [ ] Bestätigung der Auftrags- und Sendungsnummernformate sowie der Ergebnis- und Warncodes.
- [ ] Offizielles Verfahren zur Abfrage unklarer Aufträge und zur Wiederbeschaffung von Etiketten.
- [ ] Abnahmeverfahren und gegebenenfalls erlaubte Veröffentlichung von Musteretiketten.

Keine Zugangsdaten oder Tokens in dieses Dokument eintragen, in GitHub hochladen oder in Chat-Protokollen weitergeben. Die Zugangsdaten werden lokal unter dem ausführenden Windows-Konto mit DPAPI gespeichert. PSF ist optional.

## 2. Isolierter Testaufbau

- Separater Checkout des Entwicklungsbranches, keine Aktualisierung des produktiven DHL-/GLS-Workers.
- Eigene lokale Testordner für Export, Import, Status, Labels, Retouren und Logs. Keine produktive JTL-Datenbank, NAS-Warteschlange oder Druckerüberwachung verwenden.
- Ausschließlich von Hermes bestätigte Sandbox-Endpunkte und Testdaten verwenden.
- Automatik, produktive Buchungen und tatsächlicher Druck bleiben deaktiviert. Die bestehende Sperre im Hauptworker wird nicht durch Konfigurationsflags aufgehoben.
- Zugangsdatenprüfung zunächst separat, danach kontrollierte Einzelaufrufe. Jeder schreibende Sandbox-Aufruf muss in einem separaten, ausdrücklich dafür freigegebenen Testablauf erfolgen.
- Vor der ersten Buchung die verbindlichen Anfrage- und Antwortschemas mit den Mock-Modulen abgleichen. Abweichungen dokumentieren und durch Regressionstests absichern.

## 3. Abnahmematrix

| ID | Test | Erwartetes Ergebnis | Status |
| --- | --- | --- | --- |
| H01 | Client Credentials: gültiger Sandbox-Zugang | Bearer Token und dokumentierte Gültigkeit; keine Geheimnisse in Logs | Offen |
| H02 | Ungültiger Zugang / fehlende Berechtigung | Kontrollierte Ablehnung ohne Versandaufruf | Offen |
| H03 | Token-Erneuerung | Neuer Token vor Ablauf, keine Nutzung abgelaufener Tokens | Offen |
| H04 | Nationaler Standardauftrag | Auftrags-ID eindeutig bestätigt und dauerhaft gespeichert | Offen |
| H05 | PDF-Etikett zum bestätigten Auftrag | Lesbares Original-PDF, gültige Sendungsnummer, korrekte Zuordnung zum Auftrag | Offen |
| H06 | Ungültige Paketdaten und Adresse | Dokumentierter Fehler, keine Etiketten-/Tracking-Freigabe | Offen |
| H07 | Ergebnis mit Warncode | Fachliche Prüfung entsprechend Hermes-Spezifikation; keine ungeprüfte Freigabe | Offen |
| H08 | Unklare Auftragserstellung | Reservierung bleibt bestehen; Auftragsabfrage, keine Neubuchung | Offen |
| H09 | Unklarer Etikettenabruf | Vorhandene Auftrags-ID bleibt erhalten; Wiederbeschaffung nach Hermes-Verfahren | Offen |
| H10 | Neustart nach bestätigter Etikettenerstellung | Hash und Zuordnung geprüft; keine neue Buchung | Offen |
| H11 | Tracking-CSV für isolierten JTL-Test | Korrekte Paketreferenz und Sendungsnummer einschließlich führender Nullen | Offen |
| H12 | Bereits veröffentlichte oder unklare CSV | Keine automatische zweite Veröffentlichung | Offen |
| H13 | Retoure als PDF | Eindeutige Retouren-ID und lesbares PDF | Offen |
| H14 | Retoure als QR-Code | Gültiges Bild; keine Übergabe an PDF-Druckwarteschlange | Offen |
| H15 | PaketShop-Zustellung mit bekannter ID | Richtige Zielzuordnung und erforderliche Benachrichtigung | Offen / optional je Vertrag |
| H16 | Sendungsinformation | Dokumentierte Antwort ohne regelmäßiges Polling | Offen |
| H17 | Warenausgangsmeldung | Nur falls vertraglich erforderlich; Einzelergebnisse auswerten | Offen |
| H18 | Kontrollierter Etikettendruck | Erst nach separater Freigabe: Format, Skalierung und Barcode-Lesbarkeit prüfen | Offen |
| H19 | Drucker offline / unklarer Druckstatus | Kein unkontrollierter Doppeldruck; manuelle Prüfung unklarer Übergabe | Offen |
| H20 | Gesamte Regression DHL/GLS/Hermes | Alle bestehenden und neuen relevanten Testgruppen erfolgreich | Offen |

H08/H09 zunächst ausschließlich per Mock oder lokalem Fehler-Injektionsverfahren prüfen; echte Verbindungsabbrüche nur nach Zustimmung von Hermes und mit eindeutigem Wiederherstellungsverfahren simulieren. H18/H19 sind spätere getrennte Abnahmestufen. Eine Übergabe an den Windows-Spooler ist kein Nachweis eines physisch gedruckten Etiketts.

## 4. Ergebnisprotokoll je Testfall

Kopie lokal außerhalb des Repository führen. Keine echten Adressen, ungeschwärzten API-Antworten, Tokens oder Zugangsdaten veröffentlichen.

| Feld | Eintrag |
| --- | --- |
| Test-ID | |
| Datum / Testumgebung | |
| Getesteter Commit | |
| Erwartetes Ergebnis | |
| Tatsächliches Ergebnis | |
| HTTP-Status und fachlicher Ergebniscode (bereinigt) | |
| Referenz auf lokal gesicherte Prüfnachweise | |
| Abweichung / erforderliche Korrektur | |
| Ergebnis: bestanden, fehlgeschlagen, blockiert | |

## 5. Freigabestufen

1. **Authentifizierung:** freigegebener Sandbox-Zugang, sicherer Token-Abruf.
2. **Nationaler Einzelversand:** echter Sandbox-Auftrag, Originaletikett und bestätigte ID-Formate.
3. **Sicherheit und Wiederherstellung:** verbindliche Recovery-Regeln, abgesicherte Speicherung, keine Doppelbuchungen.
4. **JTL- und Druckintegration:** isolierter Import, Druckprofile und kontrollierte Ausgabe; erst danach Automatisierung beurteilen.
5. **Weitere Services:** Retouren, PaketShop-Zustellung und Warenausgang je Vertrag. Internationale Sendungen separat spezifizieren und abnehmen.
6. **Produktivfreigabe:** schriftliche Hermes-Freigabe, erfolgreiche Regression, geprüfte produktive Konfiguration, dokumentierte Rückfallstrategie und ausdrückliche Betreiberfreigabe.

Kein automatischer Übergang zwischen Freigabestufen. Die öffentliche Entwicklungsdokumentation bleibt deutschsprachig; technische API-Bezeichnungen bleiben unverändert.
