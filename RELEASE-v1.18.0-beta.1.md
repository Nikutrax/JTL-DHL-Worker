# JTL Shipping Worker v1.18.0-beta.1 – Community Edition

Öffentliche Vorabversion der grafischen Versandverwaltung für JTL-Wawi und DHL. Kostenlos und Open Source (GPL-3.0-only).

## Neu

- Grafische Konfiguration in Light und Dark Mode.
- Installationsassistent für Einzelplatz, Server und Client; separate Wartung und parallele Updates.
- Neutrale Standardpfade, lokale oder UNC-Versandordner.
- Produktbezogene Druckerprofile, Papierformat, Papierzufuhr und Skalierung, SumatraPDF-Unterstützung.
- Zentrale Druckwarteschlange mit Client-Zuordnung, Schutz vor doppelter Übernahme und manueller Wiederherstellung.
- Versandstatus, Druckstatus, Musteretiketten-Vorschau und isolierter Testdruck.
- Optionale Server-Diagnose und PrintAgent-Aufgaben mit Watchdog.

## Installation

ZIP entpacken und `Start-Setup.vbs` starten. Alternativ `Start-Setup.cmd`. Siehe [Installationsanleitung](GUI/INSTALLATION-DE.md).

## Prüfstand und Einschränkungen

33 PowerShell-Dateien des Programmstands 1111a8872a4cc2d5f2454b982338c0d05e8e0dcd unter Windows ohne Syntaxfehler geprüft. Client- und Server-Einrichtung, Druckwarteschlange, physischer A5-Druck und Diagnose-Watchdog in früheren Beta-Ständen erprobt. Einzelplatz-Praxistest bewusst ausgelassen. Letzte Änderungen der Aufgabenstatusabfrage und Installationsstandardpfade nicht erneut praktisch getestet. Kein allgemeiner Produktionsnachweis. Server-Aufgabenverwaltung startet ausschließlich die buchungsfreie Diagnose, nicht den Versandworker. GLS bleibt gesperrt. Keine DHL-Originaletiketten enthalten. JTL-Import und reales Versandlayout separat prüfen. Bestehende produktive Konfigurationen und Statusdateien nicht überschreiben. Siehe [Testprotokoll](GUI/PRINT-TEST-STATUS.md).

Dies ist eine Vorabversion, kein Ersatz für das stabile Release v1.16.1. Neue Konfigurationsentwürfe bleiben gesperrt. Keine offizielle Software von JTL oder DHL.
