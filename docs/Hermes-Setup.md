# Hermes HSI – Entwicklung v1.19

**Status:** Ausschließlich isolierte Offline-Tests mit simulierten Daten. Keine Freigabe für den tatsächlichen Versandbetrieb.

Quellen: Hermes HSI Order API (02.12.2026), Business Customer Authentication (04.12.2026), Shipment Event API (02.12.2026). Offizielles Entwicklerportal: https://de-api.hermesworld.com/docs/

- Erstellung von OAuth-Anfragen und Token-Validierung: `Carriers/Hermes-Auth.psm1`.
- Aufbereitung nationaler Versandaufträge: `Carriers/Hermes-Adapter.psm1`. Gewicht in Gramm, optionale Paketklasse und Volumen in Dezilitern; Paketreferenz maximal 20 Zeichen. Die vertragsspezifischen Paketanforderungen stehen noch nicht fest.
- Bekannte PaketShop-ID: `SELECT_BY_ID` mit E-Mail-Benachrichtigung des Kunden. Der PaketShopFinder ist optional und wird zurückgestellt. DHL-Packstationen und Postfilialen sind keine gültigen Hermes-Zustellziele.
- Zweistufige Verarbeitung: `POST /shipmentorders`, zurückgegebene Auftrags-ID dauerhaft speichern, anschließend `POST /shipmentorders/{shipmentOrderID}/labels` mit dem Accept-Header `application/shippinglabel-pdf+json`.
- Die Aufbereitung der API-Antworten akzeptiert ausschließlich die Mock-Umgebung und setzt eine übereinstimmende Auftrags-ID, eine BC14- oder BC20-Sendungsnummer sowie eine PDF-Dateisignatur voraus. `CarrierTrackingId` enthält in diesem Testadapter derzeit die HSI-Auftrags-ID. Die weitere Zuordnung muss vor der Integration geprüft werden.
- Unklare Antworten oder Warnungen erfordern eine manuelle Klärung. Keine automatische Wiederholung, Etiketten- oder Tracking-Freigabe. Erfolgs- und ID-Formate werden bis zur tatsächlichen Schnittstellenabnahme bewusst restriktiv behandelt. Die Prüfung der PDF-Dateisignatur ersetzt keine vollständige PDF- oder Barcode-Validierung.
- Die Auftrags-ID ist für die Testdaten entsprechend dem Schema referenzierter Aufträge auf elf Ziffern begrenzt. Das tatsächliche Antwortformat muss in der Sandbox geprüft werden.
- Die maximale Länge von 15 Zeichen für `shipmentID` im Schema der Etikettenantwort widerspricht dem dokumentierten BC20-Format. Beide Varianten sind mit Hermes zu klären.

## Entscheidung zur Authentifizierungsarchitektur (08.12.2026)

Bevorzugtes Betriebsmodell: Jeder Hermes-Geschäftskunde betreibt seinen eigenen lokal installierten Worker mit seiner individuell von Hermes ausgestellten Client ID und seinem Client Secret über den OAuth2 Client Credentials Grant.

Kein zentraler NikuTRAX-Token-Dienst, keine gemeinsam genutzten Zugangsdaten eines Softwareanbieters und keine Übermittlung von Kundenzugangsdaten an NikuTRAX. Dies ist die angestrebte Architektur, keine bereits bestätigte Hermes-Freigabe oder Befreiung von möglichen Partnergebühren.

- Zugangsdaten lokal und geschützt für das ausführende Windows-Benutzerkonto speichern (`Hermes-Credentials.psm1`, mit synthetischen Daten getestet). Niemals in öffentlichen Konfigurationen, Quellcode, Protokollen oder Testdaten hinterlegen.
- Bearer Token abrufen, im Arbeitsspeicher zwischenspeichern und vor Ablauf erneuern (Mock-Sitzung getestet, echte API-Kommunikation noch nicht aktiviert). Bei diesem Grant wird kein Refresh Token erwartet.
- Sandbox- und Produktionszugangsdaten sowie die freigegebenen Endpunkte strikt voneinander trennen. Keine echten Versandaufträge vor der Abnahme.
- Die vorhandenen Offline-Hilfsfunktionen für Authorization Code Grant und Token Exchange bleiben als Referenz erhalten, sind jedoch weder als Standard noch als aktivierter Versandablauf vorgesehen. Der veraltete Password Grant wird nicht implementiert.
- Schriftliche Bestätigung von Hermes einholen, dass lokal installierte Open-Source-Software die kundeneigenen Zugangsdaten direkt ohne SSP Token Exchange verwenden darf. Falls Hermes eine Einstufung als Software Service Provider (SSP) verlangt, müssen das Betriebsmodell und mögliche Gebühren neu bewertet werden. Keine Weitergabe gemeinsamer Geheimschlüssel und keine Umgehung der Autorisierung.

## Voraussetzungen für die Produktivfreigabe

Für Hermes sind weder echte API-Kommunikation noch produktive Buchungen, produktive Reservierungen, CSV-Versandverarbeitung, Druck oder JTL-Import freigeschaltet. Der lokale HTTP-Mock-Server und die persistenten Testabläufe für Buchungsprotokoll und CSV-Verarbeitung wurden separat implementiert.

Keine produktiven Endpunkte konfigurieren und keine echten Zugangsdaten in simulierten Tests verwenden. Niemals einen gemeinsam genutzten Client Secret des Softwareanbieters verteilen.

Vor der Integration müssen das von Hermes genehmigte Authentifizierungsmodell, Sandbox-Endpunkte und Zugangsdaten, vertragsspezifische Paketregeln sowie die schriftliche Freigabe der benötigten Services vorliegen.

Die Reservierung muss vor dem API-Aufruf dauerhaft gespeichert werden, die Auftrags-ID vor dem Etikettenabruf. Unklare Ergebnisse müssen ohne erneute Buchung geklärt werden. Hilfsfunktionen für Retourenaufträge und PDF-/QR-Code-Antworten sind als Testmodule vorhanden. Echte Retouren, Recovery-Verfahren, internationale Sendungen, Routing und GUI-Integration benötigen weitere Validierung.

## Umfang der Offline-Tests

- `Hermes-Credentials.psm1`: Windows DPAPI, verschlüsselte Zuordnung zur jeweiligen Umgebung und ausschließlich Neuanlage von Zugangsdaten-Dateien. Ein privates lokales Verzeichnis mit geeigneten Zugriffsrechten (ACLs) unter dem ausführenden Windows-Benutzerkonto verwenden. Daraus lässt sich keine allgemeine Sicherheitszusage für NAS-/SMB-Freigaben ableiten.
- `Hermes-MockToken.psm1`: Zwischenspeicherung, vorzeitige Erneuerung und Invalidierung von Client-Credentials-Tokens mit simulierter API-Kommunikation.
- `Hermes-Returns.psm1`: Drei dokumentierte Anfragevarianten sowie MIME-Typen für PDF und QR-Code. Die Spezifikation der Retouren-Sendungsnummer ist uneindeutig (AN (11) in der Retourenantwort, BC14/BC20 in den referenzierten Sendungsschemas). Es werden nur die restriktiv definierten Test-IDs akzeptiert. PDF-/PNG-Dateisignaturen ersetzen keine vollständige Dokumentvalidierung. QR-Code-Dateien dürfen nicht an die PDF-Druckwarteschlange übergeben werden.
- `Hermes-MockBooking.psm1`: Dauerhafte Reservierung, Auftrags-ID, vorgemerkter Etikettenabruf, PDF-Prüfsumme und Prüfprotokoll. Keine ungeprüfte Wiederholung nach einem unklaren Auftrags- oder Etikettenaufruf.
- `Hermes-ShipmentInfo.psm1`: Abfrage der Sendungsinformationen und individuelle Auswertung der Ergebnisse einer `GOODS_ISSUE`-Meldung. Keine regelmäßigen automatischen Tracking-Abfragen (Polling).
- `tests/hermes_mock_server.py` und `tests/Invoke-Hermes-MockCsv.ps1`: Festgelegter lokaler Loopback-Endpunkt, synthetische Adressen, isolierter temporärer Arbeitsordner, gemeinsame Paketstatusverwaltung und Sperrdateien mit den DHL-/GLS-Testabläufen sowie CSV-Bereitstellung und Neustartprüfungen. Der Status `CSV_PUBLISHED_UNCONFIRMED` ist keine Bestätigung des JTL-Imports. Es werden keine Druckaufträge ausgelöst.
- Die Hermes-Windows-Tests sind in `hermes-tests.yml` definiert. Vor einer Aussage zum Testerfolg ist der GitHub-Actions-Lauf des jeweiligen Commits zu prüfen.

## Was vor der tatsächlichen API-Anbindung von Hermes benötigt wird

- Schriftliche Freigabe der dezentralen Authentifizierung über kundeneigene Client Credentials.
- Tatsächliche Sandbox-URLs für OAuth2 und HSI.
- Sandbox Client ID und Client Secret eines Geschäftskunden.
- Freigeschaltete Produkte und Services, einschließlich Retouren und gegebenenfalls PaketShop-Zustellung.
- Bestätigung der erwarteten Auftrags- und Sendungsnummernformate.
- Vertragsspezifische Vorgaben zu Paketgewicht, Volumen und Paketklasse.
- Dokumentiertes Recovery-Verfahren zur Klärung und zum Etikettenabruf nach einem unklaren POST-Aufruf.

Der lokale Mock-Server ist kein Nachweis der tatsächlichen Kompatibilität mit der Hermes-API. Zugangsdaten dürfen nicht über öffentliche Tickets, Commits oder Chat-Protokolle weitergegeben werden.

## GUI, Druckintegration und Abnahmestand

Die GUI der Entwicklungsversion v1.19-dev enthält jetzt die Zuordnung von Hermes-Versandarten, eine getrennte DPAPI-Zugangsdaten-Eingabe für Sandbox und Produktion, separate Hermes-Druckprofilentwürfe für Versand und Retouren sowie eine versanddienstleisterspezifische Ordnerstruktur.

Hermes-Druckvormerkungen sind ausschließlich für Mock-Tests vorgesehen und werden niemals an den produktiven PrintAgent weitergeleitet. Die bestehenden DHL-/GLS-Konfigurationen und die tatsächliche Versandverarbeitung bleiben davon getrennt.

Der Hauptworker erkennt Hermes-Versandarten, verweigert jedoch ausnahmslos alle Hermes-Versandaufrufe vor der DHL-Produktzuordnung oder Buchung. Auch `HermesDispatchEnabled=true` erteilt keine Versandfreigabe. Die Standardeinstellungen des Installationspakets bleiben deaktiviert.

`Hermes-Reconciliation.psm1` bereitet schreibgeschützte Auftragsabfragen anhand einer bekannten Auftrags-ID oder eines engen Datumsbereichs vor und gleicht die Ergebnisse mit der erwarteten Kunden- und Paketreferenz ab. Auch ein eindeutiger Treffer bleibt ein Prüffall. Ein fehlender Auftrag berechtigt nicht zur erneuten Buchung. Allein anhand dieser Abfrageergebnisse wird weder eine automatische Etikettenwiederherstellung noch eine Tracking-Freigabe vorgenommen.

Verifizierter Regressionsstand: [cf5828c1a78ba2bd49e6d89f9c8985fc49f7275c](https://github.com/Nikutrax/JTL-Shipping-Worker/commit/cf5828c1a78ba2bd49e6d89f9c8985fc49f7275c) (alle sechs GitHub-Actions-Workflows erfolgreich). Spätere Änderungen an GUI und Worker-Sperren benötigen ihre eigene CI-Bestätigung.

## Nächster Entwicklungsschritt

Die nächste externe Voraussetzung ist die Bestätigung durch Hermes bezüglich des direkten Zugangs mit kundeneigenen Client Credentials, der Sandbox-Endpunkte und Zugangsdaten sowie der vertragsspezifischen Produktparameter und Recovery-Regeln.

Das erste Ziel der tatsächlichen Schnittstellenanbindung ist ein nationaler Sandbox-Versandauftrag mit einem originalen PDF-Etikett und einer echten Sandbox-Sendungsnummer. Produktivbetrieb, Druckfreigabe, internationale Sendungen und echte Retouren bleiben bis zur jeweiligen separaten Validierung gesperrt.
