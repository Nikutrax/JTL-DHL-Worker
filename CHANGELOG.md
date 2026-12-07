# Änderungsverlauf

## v1.18.0-beta.2 (Release-Kandidat, noch unveröffentlicht)

- Einheitlicher Programmname JTL Shipping Worker; bisheriger Skriptname bleibt als Kompatibilitätsstarter.

- DHL Packstation und Postfiliale aus bestehenden JTL-CSV-Feldern.
- Sandbox-Befund: Stations-Namensfeld von `name1` auf `name` korrigiert; Offline-Regression erweitert. Erneute API-Abnahme bestanden (4/4).
- Lokale Stationsprüfung und Buchungssperre bei DHL-Stationswarnungen.
- GUI: Offline-Adressprüfung für DHL Stationen.
- Offline-Regressionstest und separate Release-Dokumentation.
- Öffentlicher Entwicklungsstand: Windows-Client-Abnahme am 07.12.2026 bestanden; DHL-Sandbox-Abnahme des korrigierten öffentlichen Workers bestanden; fünf CI-Testgruppen bestanden. Siehe docs/ACCEPTANCE-v1.18.0-beta.2-DE.md.


## v1.17 – unveröffentlicht, experimentell
- GLS-Sandbox-Adapter (Authentifizierung, Validierung, PDF-Antwortparser), DPAPI-Zugangseinrichtung und Token-Cache.
- Carrier-Auswahl vor DHL-Produktwahl; GLS-Buchungen im Hauptworker gesperrt.
- Isolierter gemeinsamer Mock-Versandkern: dauerhafte Reservierung, Tracking-Backup, Recovery, parallele synthetische Carrier.
- Review-Härtung: endliche Gewichte, genau ein DHL-Antwortitem, Soft-Warnings nur bei Validierung, PDF-Signatur und Trackingformat prüfen.
- CI: Module mitprüfen, Leserechte, keine persistenten Checkout-Credentials, Feature-PR statt doppelter Push-Tests.
- Keine Freigabe der echten GLS-Buchung, kein bestätigter produktiver Mischbetrieb. Siehe docs/v1.17-Review.md.

## v1.16.1 – veröffentlicht am 30.11.2026
- Konfigurierbare Freigabeliste `CsvAutomationAllowedShippingMethods` für reguläre Versandarten. Bestehende Konfigurationen ohne Feld behalten die bisherige Inlandssperre.
- Optional DHL Kleinpaket, DHL Paket EU und Warenpost International Premium (EU) freigeben. Jede Versandart zunächst einzeln validieren; keine pauschale Produktionsfreigabe.
- Unbekannte Einträge, falsche JSON-Typen und nicht freigegebene Versandarten werden abgewiesen. Länder-, Gewichts-, OTTO- und Doppelbuchungsprüfungen bleiben bestehen.
- Automatisierte Freigabelistentests ohne DHL- oder SQL-Aufrufe ergänzt. Lokaler Praxistest am 30.11.2026: DHL Warenpost International Premium (V66WPI), Frankreich, erfolgreiche Buchung, Trackingimport und Etikettendruck vom Betreiber bestätigt. Der lokale Patch verwendet eine feste Liste; die öffentliche konfigurierbare Variante ist noch nicht separat produktiv getestet. Kleinpaket und DHL Paket EU bleiben praktisch ungeprüft.

## v1.16.0 – veröffentlicht am 30.11.2026
- Optionaler experimenteller OTTO-Hybridmodus: DHL Hinversand und Beilegeretoure gemeinsam buchen, beide Nummern sichern und separate Retouren-ID vor CSV-Freigabe in JTL hinterlegen.
- Stornierungs-, Shop-, Carrier- und Paketprüfung; Buchungsreservierung vor API-Aufruf, keine automatische Neubuchung bei unklarem Ergebnis.
- Retourenetiketten separat unter Labels/Retouren speichern, nicht automatisch drucken.
- Installationsspezifische Vertragsdaten, Adressen und Testpaketnummern aus der öffentlichen Fassung entfernt; OTTO standardmäßig deaktiviert.
- Lokale Vorversion unter JTL-Wawi Start 2.1.2 am 30.11.2026 produktiv bestätigt. Öffentliche Anpassung und Wiederherstellungsszenarien benötigen weitere Tests.
- Normaler DHL-Versand bleibt SQL-frei; OTTO nutzt eine interne, nicht offiziell unterstützte JTL-Datenbankstruktur. Siehe docs/OTTO-Hybrid.md.

## v1.15-beta.1 – in Vorbereitung
- CSV-basierte Trackingrückmeldung statt direkter SQL-Updates; JTL setzt das Versanddatum.
- Aus der privaten, mit JTL-Wawi 2.1.2 am 27.11.2026 erfolgreich getesteten v1.12e abgeleitet; private Abrechnungs- und Absenderdaten entfernt.
- Explizite Automatikfreigabe und Zeitstichtag, Statusreservierung vor Buchung, NAS-Dateisperre, Schreibprobe, Erhalt von Recovery-Dateien und CSV-Sicherungen.
- Automatik zunächst nur für reguläres DHL Paket Deutschland, ein Paket je CSV.
- Importüberwachung warnt bei ausstehenden Dateien; keine technische JTL-Importbestätigung.
- SQL-Legacy-Stand separat gesichert. Keine parallele Ausführung.
- Amazon-Praxistest am 27.11.2026: erfolgreiche Versandbestätigung bei Amazon vom Betreiber für die private SQL-freie v1.12e mit JTL-Wawi 2.1.2 gemeldet. Die Marktplatzmeldung liegt bei JTL.
- Öffentliche Variante erneut testen; Retouren, weitere Versandarten, Mehrpaket- und ungeprüfte Marktplatzabläufe nicht freigegeben. Der Amazon-Pilotbefund ist keine Freigabe der öffentlichen Beta.

## v1.14-beta.2
- Vereinfachte Einrichtung der Production-Zugangsdaten via Zwischenablage oder verdeckte Eingabe (PR #11, #12).
- Windows-PowerShell-5.1- und DPAPI-Tests erfolgreich; manuelle Zwischenablageprüfung offen.

## v1.14 – Importstand
- Originales Hauptskript aus v1.14 übernommen.
- Zubehör und Startskripte aus v1.13 übernommen.
- Beispielkonfiguration um deaktivierte experimentelle Versandstatusintegration und AmazonPlatformId=0 ergänzt.
- Historische Dokumentation erhalten.
- Keine Laufzeitprüfung durchgeführt.
