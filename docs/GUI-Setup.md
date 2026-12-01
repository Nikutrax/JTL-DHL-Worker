# v1.18 GUI – erster Entwicklungsstand

Separater Branch auf Basis von main/v1.16.1; GLS-Entwicklung bleibt unverändert. Windows PowerShell 5.1 mit WPF. Zum lokalen Test aus einem separaten Checkout Start-GUI.cmd starten (oder powershell.exe -NoProfile -STA -File .\GUI\ShippingWorker-GUI.ps1). Keine Installation in das produktive Worker-Verzeichnis.

Die GUI liest Statusdateien und JSON, bearbeitet die sieben JTL-Pfade und speichert nur neue config.gui-draft.*.json mit deaktivierten Buchungs-, Automatik-, OTTO- und Druckschaltern. Bekannte Sandbox-Secrets werden durch Platzhalter ersetzt; unbekannte Konfigurationsfelder bleiben erhalten und können vertrauliche Informationen enthalten. Entwürfe nicht veröffentlichen. Keine vorhandene Datei wird überschrieben. UNC-Syntax und getrennte Verzeichnisse werden geprüft, tatsächliche NAS-Rechte nicht.

Die Druckerplanung erfasst Windows-Druckernamen pro Versandprodukt und Retoure, A4/A5/A6, 100 x 150 mm, 102 x 152 mm, Originalformat und gewünschte Automatik. GuiPrintPlan ist rein deklarativ, wird vom PrintAgent noch nicht ausgewertet. Kein Testdruck und keine tatsächliche Druckausgabe. API-Label-Format und Papierformat müssen später getrennt geprüft werden.

Dashboard zeigt lokale Statusnachweise, keine bestätigten JTL-Importe und keinen Live-Prozessstatus. Worker-Steuerung, DPAPI-Einrichtung, Druckwarteschlange und PrintAgent-Integration folgen. Keine API-Aufrufe oder Produktionsfreigaben durch die GUI.
