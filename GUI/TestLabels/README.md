# NikuTRAX-Testetiketten (44 PDF-Dateien)

Diese vollständig neu erstellten synthetischen Testdateien dienen ausschließlich der Vorschau, Papierformat-, Rand-, Perforations- und Druckprüfung im JTL Shipping Worker. Sie enthalten keine Originalgrafiken von Versanddienstleistern, keine echten Empfängerdaten, keine gültige Frankatur und keine nutzbaren Versand- oder Retourencodes. Die sichtbaren Produkt- und Formatkennungen dienen der Zuordnung zu den DHL-Druckformaten, nicht als Nachweis eines offiziellen Layouts oder einer Freigabe.

| Produkt | Dateien |
|---|---:|
| V01PAK (Paket national) | 10 |
| V53WPAK (Paket international) | 10 |
| V62KP (Kleinpaket) | 11 |
| V66WPI (Warenpost International) | 11 |
| RETOURE_DE / RETOURE_DE_QR | 2 |
| Gesamt | 44 |

Formate.csv enthält die PDF-Seitengrößen in mm (Breite/Höhe, gerundet) und SHA-256-Prüfsummen. Die Papiergrößen orientieren sich an den Referenzformaten; die neu erstellten Layouts sind keine maßgetreue Kopie der produktiven Originaletiketten. Varianten mit identischer Größe und gleicher Testgeometrie können bytegleich sein.

Im Menü **Musteretiketten** stehen alle 44 Dateien standardmäßig zur Verfügung. Eigene lokale PDF-Ordner bleiben auswählbar. Über **Mitgelieferte Muster** lässt sich zur installierten Bibliothek zurückkehren. Ein Testdruck erfordert eine ausdrückliche Bestätigung und nutzt eine separate temporäre Druckwarteschlange; es erfolgt keine Versandbuchung. Originaletiketten dürfen nicht mit dieser Bibliothek verwechselt werden. Produktive Drucklayouts sind separat zu prüfen.

**TESTLABEL – NICHT VERSENDEN.**

Die integrierte Vorschau verwendet die Windows-Runtime-PDF-Engine in einem separaten, beim ersten Aufruf mit dem vorhandenen .NET-Framework-Compiler aus `GUI/PdfPreviewNative.cs` erzeugten Hilfsprogramm. Die Programmdatei bleibt im temporären Sitzungsordner; kein Download, keine Druckausgabe und keine API-Buchung. Ein fehlerhafter Hilfsprozess wird als Vorschaufehler angezeigt; alternativ bleibt **PDF öffnen** verfügbar. Der Windows-Test prüft den tatsächlichen Prozessabschluss zusätzlich zu allen 44 gerenderten Bildern und Seitenmaßen.
