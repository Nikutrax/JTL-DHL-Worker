# OTTO-Hybridmodus (experimentell)

Zielversion: v1.16.0. Der lokale Vorläufer wurde am 30.11.2026 mit JTL-Wawi Start 2.1.2 produktiv getestet, einschließlich beider Sendungsnummern im OTTO-Partnerportal und getrenntem Retourenetikett. Die öffentliche Anpassung benötigt eigene Tests.

## Voraussetzungen
- Funktionierender CSV-Export und -Import gemäß [CSV-Setup](CSV-Setup.md), genau ein Paket pro Datei.
- Eigener DHL-Vertrag für Paket Deutschland und Beilegeretoure.
- Windows-Benutzer mit Zugriff auf die betreffende JTL-Datenbank und die benötigten SQL-Berechtigungen.
- Aktuelle Datenbanksicherung. Der Modus benutzt interne, nicht offiziell unterstützte JTL-Tabellen; Änderungen der Wawi können ihn inkompatibel machen.
- Keine parallelen Labelerzeuger. Bestehende Statusdateien und Buchungsnachweise behalten.

## JTL einstellen
Plattformen → Verkaufskanäle → OTTO → Versand. Die Versandart „DHL Otto“ und gegebenenfalls weitere tatsächlich mit DHL versendete Versandarten dem Carrier-Code DHL zuordnen. Der Export muss OTTO-Pakete eindeutig als „DHL Otto“ kennzeichnen.

Unter Retouren die Option „Retouren-Tracking-ID eines anderen Versanddienstleisters senden“ aktivieren. Einstellungen:

| Feld | Wert |
|---|---|
| Carrier-Code | DHL |
| Präfix | leer |
| Suffix | leer |
| Nummernkreis von | 1 |
| Nummernkreis bis | 2 |
| Nächste Nummer | 2 |
| Noch verfügbare Nummern | 0 |
| E-Mail-Warnung | deaktiviert |

![JTL-Wawi: OTTO-Retoureneinstellungen mit ausgeschöpftem Nummernkreis](otto-retouren-einstellungen.png)

Der Nummernkreis ist absichtlich ausgeschöpft. Er ist **kein echter DHL-Nummernkreis**. Der Worker erhält die echte Nummer von DHL und hinterlegt sie separat in SCX.tVersandRetoure, bevor die Hinversand-CSV freigegeben wird. Die Einstellung gilt shopweit: Andere Versandprozesse ohne gültige Retourennummer können dadurch scheitern. Erst nach Einrichtung des Workers und Prüfung aller anderen OTTO-Versandprozesse aktivieren.

## Konfiguration und Druck
OTTO bleibt standardmäßig deaktiviert. Eigene Shop-ID, SQL-Server, Datenbank, DHL-Retourenabrechnungsnummer und vollständige Retourenadresse lokal konfigurieren. Windows-Authentifizierung verwenden; keine Zugangsdaten veröffentlichen. UNC-Pfade für NAS-Ordner bevorzugen und Zugriff unter dem tatsächlichen Aufgabenplanungsbenutzer testen.

Versandetiketten liegen direkt unter Labels; Retourenetiketten unter Labels/Retouren. Der PrintAgent darf nur den Hauptordner überwachen (nicht rekursiv). Bei Verwendung des PrintAgents AutoPrintPdf deaktivieren, damit nicht zwei Druckmechanismen gleichzeitig laufen.

## Prüfung und Fehlerbehandlung
Zunächst die Validierung einer konkreten Exportdatei durchführen. Erst danach eine tatsächlich zu versendende, nicht stornierte Bestellung kontrolliert buchen. Stornierungen müssen bereits in JTL synchronisiert sein. Beide Trackingnummern, PDF-Dateien, JTL-Versanddatum und schließlich beide Nummern im OTTO-Portal kontrollieren.

Die Retourennummer kann im normalen Paketfeld der Wawi leer bleiben: Die Marktplatzschnittstelle verwendet den separaten Retourendatensatz. CSV_PUBLISHED_UNCONFIRMED bedeutet keine technische Importbestätigung. Bei unklarer Buchung niemals erneut buchen, Statusdateien löschen oder die CSV blind erneut exportieren. DHL-Portal, Status, Labels, Tracking-Backup und SQL-Datensatz abgleichen. Eine automatische Wiederaufnahme sämtlicher Fehlerfälle ist nicht zugesichert.

Beim Rückbau den OTTO-Hybridmodus deaktivieren und die alternative Retourenverwaltung erst nach Abschluss offener Versandmeldungen zurücksetzen. Bereits erzeugte Sendungen und Retourennachweise nicht löschen.
