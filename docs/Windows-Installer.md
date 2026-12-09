# Windows-Setup v1.19-dev

Entwicklungsstand, keine Produktionsfreigabe. Der Windows-Setup-Branch basiert auf der v1.19-Entwicklung. Keine Änderungen an produktiven Installationen oder an veröffentlichten Releases.

## Bezug und Einrichtung

Nach erfolgreichem Workflow „Windows setup development build“ das Artefakt herunterladen und entpacken. SHA-256 der EXE mit SHA256.txt vergleichen und COMMIT.txt prüfen. Nur Artefakte des erwarteten GitHub-Commits verwenden. Die EXE ist noch nicht digital signiert; keine Windows-Sicherheitsrichtlinien umgehen.

Die EXE entpackt ausschließlich die freigegebenen Programmdateien in einen temporären Ordner und startet den vorhandenen deutschen WPF-Einrichtungsassistenten. Keine Administratorrechte werden angefordert. Windows 10/11 x64 bzw. Windows Server mit Desktop Experience und Windows PowerShell 5.1 sind vorgesehen; reale Zielsysteme noch separat abnehmen.

- Einzelplatz, Server oder Druckclient wählen.
- Neuen Programmordner und getrennte Datenpfade wählen; Vorschau prüfen.
- Optional Desktop-/Startmenü-Verknüpfungen und PDF-Druck einrichten.
- SumatraPDF wird erkannt oder auf ausdrückliche Zustimmung über WinGet installiert. Kein mitgelieferter Renderer, keine unbeaufsichtigte Installation.
- Kein Versandworker, keine Versandbuchung und keine geplante Aufgabe werden automatisch gestartet.

Der Inno-Dialog startet den Assistenten; dessen Schließen ist keine Bestätigung einer erfolgreichen Programminstallation. Den Installationsstatus im WPF-Assistenten prüfen.

## Wartung

Die vorhandene manifestbasierte Wartung bleibt maßgeblich: Integritätsprüfung, parallele Updates, getrennte Aktivierung, reversible Stilllegung. Für Stilllegung die Wartung aus einem separaten Setup-Paket öffnen und zuvor aktive Aufgaben/Verknüpfungen prüfen. Optional registriert der Einrichtungsassistent die fertige Programminstallation in Windows unter Installierte Apps (HKCU, je Programmordner). Der dortige Deinstallationsaufruf startet die bestehende sichere Wartung nach ausdrücklicher Bestätigung. Er löscht keine Dateien, sondern legt den Programmordner reversibel still. Vorher müssen referenzierende Aufgaben, Prozesse und die bekannten Programmverknüpfungen getrennt werden; veränderte oder zusätzliche Dateien blockieren die Stilllegung. Bei Erfolg wird nur der zugehörige Windows-Eintrag entfernt. Druckprofile, Renderer, Versanddaten und Zugangsdaten bleiben erhalten. Kein automatischer Wechsel produktiver Aufgaben. Konfigurationen und Zugangsdaten bleiben erhalten.

## Build und Test

Mit Inno Setup 6.3+ und einem sauberen Git-Checkout in Windows PowerShell 5.1:

```powershell
.\installer\Build-WindowsSetup.ps1 -OutputDirectory C:\Temp\JtlSetupNeu
```

Der Compiler muss auf PATH liegen, im Standardordner von Inno Setup 6 installiert sein oder über -Compiler angegeben werden. Der Build nutzt die bestehende Installations-Allowlist, prüft das Staging-Manifest und erzeugt eine EXE mit SHA256.txt und COMMIT.txt. Kein echtes config.json, keine Zugangsdaten, Logs oder Versandaufträge einbetten.

Der Workflow prüft das isolierte installierte Paket vor dem Build, die Ablehnung eines unbeaufsichtigten Setups sowie die eingebettete Installation und GUI über /SMOKETEST. Letzterer Modus erstellt ausschließlich temporäre Testinstallationen und konfiguriert keinen Versand. Die manuelle Abnahme von Installationsdialog, Update, Wartung, PDF-Druck und realen Windows-Systemen bleibt zusätzlich notwendig.

Vor öffentlicher produktiver Bereitstellung Inno-Setup-Lizenzbedingungen (insbesondere kommerzielle Nutzung: https://jrsoftware.org/inno-setup/purchase), Renderer-Integration, Windows-Uninstaller-Praxistest und die vollständige Freigabe prüfen. Eine digitale Signatur ist derzeit nicht vorhanden und kein zwingendes Release-Gate; eine unsignierte Veröffentlichung erfordert ausdrückliche Freigabe und transparente Hinweise. Kein automatischer Release-Upload.

## Optionale Offline-Variante (lokaler Build)

SumatraPDF 3.6.1 x64 Portable von https://www.sumatrapdfreader.org/dl/rel/3.6.1/SumatraPDF-3.6.1-64.zip beziehen. Fest vorgegebener ZIP-SHA-256 (Scoop Extras, bucket/sumatrapdf.json): `98b33a518d42986856d225064b0cd2d3643ecf78cbf84ab873d26cc51877a544`.

```powershell
.\installer\Build-WindowsSetup.ps1 -OutputDirectory C:\Temp\JtlOffline -OfflineRendererZip C:\Temp\SumatraPDF-3.6.1-64.zip
```

Die optionale EXE enthält das unveränderte portable ZIP. Bei ausdrücklicher Auswahl und fehlendem Renderer wird nur die geprüfte EXE in einen separaten versionsbezogenen lokalen Rendererordner kopiert. Vorhandene Renderer werden nicht überschrieben; vorhandene gültige Druckkonfiguration hat Vorrang. Keine automatische Ausführung des PDF-Renderers. Das normale Paket bleibt unverändert ohne Fremdbinärdatei. CI baut und prüft die Offline-Variante, veröffentlicht sie aber noch nicht. Vor Weitergabe vollständige Lizenz-/Quellcodepflichten und Fremdkomponenten prüfen: https://github.com/sumatrapdfreader/sumatrapdf/releases und https://www.sumatrapdfreader.org/docs/Source-code-downloads. Die Offline-Variante ist bis dahin nur zur lokalen Erprobung vorgesehen.

Der eingebettete Smoke-Test prüft die optionale Windows-App-Registrierung, unveränderte externe Testdaten, die Ablehnung einer Stilllegung mit zusätzlicher Datei und die reversible Stilllegung einschließlich Entfernung des Registrierungseintrags. Die interaktive Windows-App-Liste wurde am 08.12.2026 auf einem Windows-Desktop erfolgreich erprobt (R2; Details im Abnahmeprotokoll).

## Deutsche Benutzeroberfläche

Die Pfadfelder und Pfadprüfungen zeigen deutsche Namen; technische JSON-Schlüssel bleiben als Tooltip bzw. unveränderte Konfigurationsfelder erhalten. Navigation, ausgewählte Tabellenüberschriften und Statusmeldungen wurden angepasst. Rohstatuscodes, Windows-Treibernamen und API-Produktcodes bleiben für Diagnose und Kompatibilität unverändert. Der WPF-Smoke-Test prüft die sieben Pfadbezeichnungen und unveränderte Schlüssel sowie die Navigation und ausgewählte Statusübersetzungen. Eine vollständige visuelle Sprachabnahme aller Dialoge steht noch aus.

## Druckclient-Autostart

Nach Einrichtung der dedizierten NAS-Druckwarteschlange und Speichern der lokalen Druckprofile kann der Druckclient in der GUI unter Druckwarteschlange separat verwaltet werden. Zuerst deaktiviert registrieren, dann bewusst aktivieren. Der Aufgabenplaner nutzt das aktuelle interaktive Windows-Konto, Anmeldung und minütlichen Watchdog sowie IgnoreNew. Keine Versandbuchung. Fremde und ältere Aufgaben werden nicht überschrieben; vor einer Migration manuell prüfen. Zum Entfernen zuerst stoppen und deaktivieren. Server-Autostart bleibt auf die bestehende getrennte Sandbox-Diagnose beschränkt. Keine produktive Versandautomatik aus dem Installer. Die frühere praktische Autostart-/Watchdog-Abnahme bleibt gültig für den damaligen Stand. Die geänderte Registrierung ist automatisiert geprüft; ihre praktische Abnahme auf dem Zielsystem bleibt offen.

## GUI-Bildnachweis

Der Windows-Workflow rendert die tatsächliche WPF-Pfadseite mit synthetischem Hauptordner C:\JTL-Shipping im Smoke-Test als PNG. Kein Versandordner wird angelegt, keine Daten geladen oder gedruckt. Das PNG wird als separates GitHub-Actions-Artefakt gespeichert.

## Abnahme vor Release

Siehe [Windows-Installer-Abnahme.md](Windows-Installer-Abnahme.md). Der Workflow testet zusätzlich die bytegleiche Erhaltung vorhandener Druckprofile, parallele Updates sowie Aufgaben-Sicherheitsregeln mit simuliertem Scheduler (keine echte Druckaufgabe). Der physische Druck und die Offline-Wiederaufnahme wurden am 08.12.2026 praktisch protokolliert. Die geänderte Aufgabenregistrierung und ein tatsächlicher Neustart auf dem Zielsystem bleiben gesonderte Abnahmepunkte.

## Automatische Konfigurationsübernahme

Neue Einzelplatz- und Serverinstallationen verknüpfen im Installationsmanifest ausschließlich den eigens erzeugten, gesperrten Sandbox-Entwurf. Beim Start wird dieser lesend geprüft und geladen; bei fehlender, strukturell unpassender oder nicht gesperrter Konfiguration erfolgt kein automatisches Laden. Client- und bisherige Installationen ohne diese Verknüpfung bleiben unverändert. Programm- und Datenordner müssen getrennt sein. Praxisabnahme vom 08.12.2026: 20/20 Ordner erreichbar und beschreibbar, Windows-App-Registrierung und reversible Stilllegung per explizitem PowerShell-Aufruf bestätigt; direkter Windows-App-Aufruf mit korrigiertem R2-Build bestätigt. Details und verbleibende Prüfungen siehe Abnahmeprotokoll.


## Vertriebs- und Signaturentscheidung (Stand 09.12.2026)

- Inno Setup: Die [Originallizenz](https://github.com/jrsoftware/issrc/blob/main/license.txt) erlaubt auch kommerzielle Nutzung unter ihren Bedingungen. Die [Hersteller-FAQ](https://jrsoftware.org/inno-setup/purchase) bittet kommerzielle Nutzer um Erwerb einer Lizenz, bezeichnet diesen aber ausdrücklich als nicht zwingend. Für eine GmbH mit kommerzieller Nutzung ist die freiwillige Lizenzentscheidung vor produktiver Veröffentlichung zu dokumentieren. Keine Lizenz erworben oder bestellt. Die Lizenzbedingungen des tatsächlich verwendeten Compilers sind zu beachten.
- Empfohlener erster Distributionsumfang: Standard-Setup ohne eingebettetes SumatraPDF; Erkennung einer vorhandenen Installation bzw. ausdrückliche WinGet-Installation. Offline-Paket bleibt unveröffentlicht, bis die vollständigen Lizenztexte, Urheberhinweise und Pflichten zum entsprechenden Quellcode für die tatsächlich enthaltene Version einschließlich Fremdkomponenten erfüllt sind.
- [SignPath Foundation](https://signpath.org/terms) bietet kostenlose OSS-Signatur unter Zulassungsvoraussetzungen (u.a. bereits veröffentlichte Form des Programms, Reputation, nachvollziehbare Builds, MFA, Rollen und manuelle Signaturfreigabe). Der Antrag vom 08.12.2026 wurde am 09.12.2026 wegen nicht ausreichender öffentlicher Sichtbarkeit und Vertrauenssignale abgelehnt. Spätere erneute Bewerbung bei größerer Bekanntheit vorgesehen (#31). Eine kostenpflichtige SignPath-Mitgliedschaft oder ein anderer kostenpflichtiger Signaturdienst wird derzeit nicht beauftragt.
- Bis zur bestätigten Signierung ist das Setup ausdrücklich unsigned. Eine unsignierte Standard-EXE kann nach ausdrücklicher Release-Freigabe veröffentlicht werden; fehlende Herausgeber-Signatur und mögliche SmartScreen-Warnungen in Downloadhinweisen klar ausweisen. SHA-256 und Commit-ID aus demselben vertrauenswürdigen CI-Artefakt prüfen; Prüfsummen ersetzen keine Herausgeber-Signatur. Keine Sicherheitsrichtlinien deaktivieren. Auch eine gültige Signatur garantiert nicht sofortige SmartScreen-Reputation.
- Falls eine Signatur eingerichtet wird: erst endgültige EXE signieren und mit Zeitstempel versehen, gültige Authenticode-Signatur und erwartete Herausgeberidentität kontrollieren, dann SHA-256 neu erzeugen und das finale signierte Paket erneut abnehmen.
- Keine automatische Veröffentlichung oder produktive Carrier-Freigabe. Der Draft-PR bleibt bis zur dokumentierten Entscheidung und den ausstehenden physischen Tests offen.

## Mitgelieferte Testetiketten

Der Installer übernimmt 44 synthetische PDF-Testetiketten samt Format- und SHA256-Liste aus GUI/TestLabels in das Programmverzeichnis und dessen Installationsmanifest. Die GUI lädt diese Bibliothek bei neuer Konfiguration automatisch. Bereits gespeicherte eigene Musterordner bleiben erhalten; die Auswahl Mitgelieferte Muster wechselt zurück zur integrierten Bibliothek. Kein API-Aufruf, keine Versandbuchung, kein automatischer Testdruck. Die Prüfung produktiver Etikettenlayouts und die Freigabe von Original-DHL-Musteretiketten bleiben separat.
