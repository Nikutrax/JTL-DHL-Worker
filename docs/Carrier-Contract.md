# Gemeinsamer Carrier-Vertrag – Entwurf

`Carriers/CarrierContract.psm1` definiert ein normalisiertes Ergebnisobjekt (SchemaVersion 1) für DHL, GLS und perspektivisch DPD. Es ist ein isoliertes Datenmodul, kein Versandadapter und keine Buchungsfreigabe.

## Ergebnisfelder

Carrier, PaketRef, Environment, Operation (Validate, Book, Cancel, Return), Outcome (Confirmed, Rejected, Unknown), Tracking, CarrierTrackingId, LabelBytes, ErrorCode, RequiresReconciliation, AutomaticRetryAllowed.

- Confirmed für Book/Return erfordert Tracking und einen PDF-Datenblock. PDF-Prüfung umfasst derzeit nur Größenlimit und Signatur, keine vollständige PDF- oder Barcodevalidierung.
- Confirmed für Validate/Cancel enthält keine neuen Tracking-/Labeldaten. Storno benötigt später separat eine eindeutige Referenz zur ursprünglichen Buchung.
- Rejected setzt einen nachweislich eindeutigen Ablehnungsbescheid voraus, nicht lediglich einen HTTP-Fehler. Bei fehlender eindeutiger Buchungsantwort, Timeout, Verbindungsabbruch oder ungültiger Antwort nach Dispatch muss der spätere Adapter Unknown liefern bzw. den persistierten Vorgang als unklar sperren.
- Unknown bei zustandsändernden Operationen erfordert Klärung. Kein Ergebnis erlaubt automatische Wiederholungsbuchung. Normalisierte ErrorCode-Werte statt ungefilterter API-Antworten verwenden.
- Der Aufrufer muss PaketRef, Carrier, Operation und Environment mit der dauerhaft gespeicherten Reservierung abgleichen. Das Ergebnisobjekt ist kein unveränderlicher oder authentifizierter Nachweis. Vor Dispatch reservieren, nach Dispatch Ergebnis dauerhaft sichern, erst dann PDF/Tracking/PrintJob weiterverarbeiten. Nicht bestätigte Importe bleiben unbestätigt.
- CarrierTrackingId ist getrennt von Tracking; GLS-Trackingtyp und JTL-Zuordnung bleiben bis zur realen Abnahme offen. DPD ist nur als zukünftiger Carriername vorgesehen.

## Integration

1. Synthetische Adapterantworten und Fehlerklassifikation prüfen.
2. Gemeinsamen persistenten Buchungskern mit bestehender PaketRef-Sperre und Recovery-Zuständen verbinden.
3. Bestehenden DHL-Ablauf regressionsprüfen, insbesondere Retouren und OTTO separat.
4. GLS erst nach API-Zugangsfreigabe und tatsächlicher Sandbox-Abnahme anbinden. Produktionsdispatch bleibt gesperrt.
5. GUI, Druckwarteschlange und JTL-Import erst nach erfolgreichem Abgleich integrieren.

`tests/Test-CarrierContract.ps1` ist in GLS Windows CI eingebunden. Ergebnis der neuen CI-Prüfung separat bestätigen. Keine produktive Integration, keine API-Aufrufe, keine Änderungen an main oder am veröffentlichten Beta-Tag.

## Gemeinsamer persistenter Mock-Ablauf

Beide Antwortadapter werden im isolierten CSV-Testworker `tests/Invoke-GLS-MockCsv.ps1` verwendet. `Save-MockCarrierBooking` im Modul `Carriers/MockShippingCore.psm1` prüft die Identität des reservierten Vorgangs und speichert das PDF ohne Überschreiben sowie den bestätigten Status. `Complete-MockTracking` prüft den PDF-Hash, sichert die Tracking-CSV und speichert die Publikationsabsicht vor der eigentlichen Veröffentlichung. Bereits vorhandene Importdateien werden nicht als eigene Publikation übernommen. Eine fehlerhafte Antwort nach Buchung wird als BOOKING_UNKNOWN gesperrt; Transportfehler belassen BOOKING_RESERVED. Beide Zustände erfordern Klärung. CSV_PUBLISHED_UNCONFIRMED ist keine Importbestätigung. Keine automatische Wiederbuchung oder Wiederpublikation nach unklarer Publikationsabsicht.

Die Paketreferenz-Sperre verwendet einen gemeinsamen Namensraum für beide Carrier in einem dedizierten lokalen Mock-Arbeitsordner. Die Tests umfassen konkurrierende Prozesse, Cross-Carrier-Konflikte, Verbindungsabbruch nach Buchung, unvollständige Antworten, veränderte Labels und vorhandene CSV-Dateien. Keine allgemeine Aussage über die Sicherheit beliebiger SMB/NAS-Konfigurationen. Produktionsintegration, reale GLS-Abnahme, gemeinsame produktive Druckwarteschlange und Retouren weiterhin offen.
