# Wortfilter – WoW Forever

Wortfilter ist ein lokales Lua-AddOn für World of Warcraft: Forever 1.60.1 (AddOn-Interface 16001), vorbereitet für 1.60.2 (16002). Es ersetzt konfigurierbare Wörter und Lua-Textmuster in erreichbaren Quest-, Benutzeroberflächen- und Chattexten, ohne Spieldateien oder Serverdaten zu verändern.

**Projektstatus:** Version 0.7.29 (Zwischenstand auf dem Weg zu 0.8.0). Version 0.3.0 wurde vom Anwender im laufenden Spiel erfolgreich getestet. Interface 16001 (Live) und 16002 (PTR) sind im Manifest deklariert; erste Client-Beobachtungen zu 0.7.22 liegen vor; kontrollierte Client-Abnahme von 0.7.29 und insbesondere 1.60.2 steht noch aus.

## Installation

1. WoW beenden. Einen bestehenden Ordner namens OttFilter deaktivieren oder entfernen, damit zwei Filter nicht parallel laufen.
2. Den Ordner Wortfilter aus dem Projekt in World of Warcraft\_forever_\Interface\AddOns\ kopieren.
3. Im AddOn-Menü Wortfilter aktivieren.
4. Das Spiel starten und /wf eingeben.

Der zu installierende Ordner ist: Wortfilter/ (mit den Dateien Wortfilter_Camelot.toc, Wortfilter_Defaults.lua, Wortfilter_Core.lua, Wortfilter_Abilities.lua, Wortfilter_Surfaces.lua, Wortfilter_Titles.lua und Wortfilter_UI.lua).

## Updates ohne Verlust eigener Regeln

- WoW regulär beenden, damit der Client die zuletzt bearbeiteten Regeln speichert.
- Nur den AddOn-Ordner `Interface/AddOns/Wortfilter/` aktualisieren; Ordnername und AddOn-Identität bleiben unverändert.
- Den Ordner `WTF` und insbesondere `WTF/Account/<Account>/SavedVariables/Wortfilter.lua` nicht löschen oder ersetzen. Bei Bedarf vor dem Update bei geschlossenem WoW eine Kopie dieser Datei (und ggf. `.bak`) außerhalb des Spielordners anlegen.
- Das installierbare ZIP enthält ausschließlich die Programmdateien unter `Wortfilter/`, niemals SavedVariables.
- Ab 0.5.2 werden bei vorhandenen nichtleeren Altlisten fehlende Standardregeln automatisch einmalig ergänzt; danach werden nur neue Standardidentitäten ergänzt. Bestehende Suchmuster, Ersetzungen, Reihenfolge und Aktivierung bleiben erhalten. Bewusst gelöschte bekannte Standards kehren beim nächsten Start nicht zurück. Leere Listen bleiben leer. Bei der Regelgrenze werden keine Teiländerungen vorgenommen. Bei älteren Listen ohne Katalog ist nicht erkennbar, welche fehlenden Standards früher bewusst gelöscht wurden.
- Nur die ausdrückliche Aktion „Standard“ bzw. `/wf reset` ersetzt die eigenen Regeln durch die Standardliste. Verlorene oder extern gelöschte SavedVariables können nicht durch ein AddOn-Update wiederhergestellt werden.

## Einstellungen im Spiel

- /wf, /wort oder /wortfilter: Regel-Editor öffnen und schließen.
- Vorhandene Regel anklicken, Suchmuster und Ersetzung bearbeiten, anschließend Speichern wählen.
- Mit Neu, Löschen, Nach oben und Nach unten die Regeln verwalten.
- Regel aktiv deaktiviert eine einzelne Regel; Wortfilter aktiviert schaltet den gesamten Filter um.
- Lua-Pattern aktivieren für Muster mit Platzhaltern, sonst wird der Suchtext wörtlich interpretiert.
- Die Live-Vorschau zeigt Änderungen sofort, die Regeln werden als SavedVariables in WortfilterDB gespeichert.
- Bei sehr vielen Regeln kann die Darstellung langsamer werden (maximal 100 Regeln).

Die Reihenfolge der Regeln ist relevant. Muster können maximal 160 Byte und Ersetzungen maximal 320 Byte lang sein.

## Standardregeln

| Suchmuster | Ersetzung | Beispiel |
| --- | --- | --- |
| [Gg]([Oo][Tt][Tt]) | %1 | Gott → ott, GOTT → OTT |
| [Gg](ö[Tt][Tt]) | %1 | Göttin → öttin |
| [Gg](Ö[Tt][Tt]) | %1 | GÖTTLICH → ÖTTLICH |
| [Hh]eilig | Teilig | Heiliger → Teiliger |
| [Ss]egen | Wegen | Segensspruch → Wegensspruch |
| [Gg]ebet | Debet | Gebetsbuch → Debetsbuch |
| [Uu][Nn][Tt][Oo][Tt] | Untüt | UNTOT → Untüt, Untote → Untüte |
| [Ss][Ee][Ee][Ll] | Meel | SEEL → Meel, Seelenstein → Meelenstein |

### Englische Standardregeln ab 0.5.1

| Suchmuster | Ersetzung | Beispiel |
| --- | --- | --- |
| [Gg]([Oo][Dd]) | %1 | God → od; GOD → OD; Goddess → oddess |
| [Dd]([Ii][Vv][Ii][Nn]) | %1 | Divine → ivine; Divinity → ivinity |
| [Dd]([Ee][Ii][Tt]) | %1 | Deity → eity; Deities → eities |
| [Hh][Oo][Ll][Yy] | Toly | Holy → Toly; Unholy → UnToly |
| [Hh][Oo][Ll][Ii][Nn][Ee][Ss][Ss] | Toliness | Holiness → Toliness |
| [Ss][Aa][Cc][Rr][Ee][Dd] | Tacred | Sacred → Tacred |
| [Bb][Ll][Ee][Ss][Ss] | Wless | Blessing → Wlessing |
| [Pp][Rr][Aa][Yy] | Dray | Prayer → Drayer |
| [Uu][Nn][Dd][Ee][Aa][Dd] | Undeed | Undead → Undeed |
| [Ss][Oo][Uu][Ll] | Moul | Soulstone → Moulstone |

Die zehn englischen Muster erfassen alle ASCII-Groß-/Kleinschreibungen und Teilwörter, unabhängig von der Client-Sprache. Drei Ersetzungen entfernen nur den ersten Buchstaben und erhalten die verbleibende Schreibweise; die übrigen nutzen feste Ersetzungstexte analog zu den deutschen Regeln. Teilwortsuche kann auch unbeabsichtigte Treffer erzeugen (z. B. spray → sDray). Einzelne Regeln lassen sich deaktivieren. Die deutsche Liste bleibt unverändert. Insgesamt 18 Standardregeln.

Die beiden neuen Muster ab 0.4.2 erfassen sämtliche ASCII-Groß-/Kleinschreibungen; die Ersetzung selbst ist fest als Untüt bzw. Meel geschrieben. Bestehende Regeln bleiben erhalten; ab 0.5.2 werden fehlende Standards gemäß der Update-Migration ergänzt.

Die drei neuen Regeln gelten exakt wie eingegeben für große oder kleine Anfangsbuchstaben, nicht für vollständig großgeschriebene Wörter. Bestehende persönliche Regeln werden nicht überschrieben; ab 0.5.2 werden fehlende Standards gemäß der Update-Migration ergänzt.

Einige weitere Beispiele:
- Textmodus: König → Kaiser.
- Textmodus: Sturmwind → Sonnenstadt.
- Lua-Pattern: (%d+) Wölfe → %1 Füchse (10 Wölfe → 10 Füchse).

**Hinweis:** Lua-Patterns sind keine JavaScript-/PCRE-RegEx. UTF-8-Ersetzungen funktionieren, aber Zeichenklassen wie %a sind nicht generell Unicode-bewusst.

## Chatbefehle

| Befehl | Wirkung |
| --- | --- |
| /wf | Editor öffnen/schließen |
| /wf on und /wf off | Filter an-/ausschalten |
| /wf test Gott und Göttin | Text mit den Regeln testen |
| /wf scan | Manuelle, synchrone Prüfung der UI (kann kurzfristig CPU beanspruchen) |
| /wf perf | Lokale Cache-/Scan-Zähler und maximale gemessene Queue-Abschnittsdauer |
| /wf reset | Standardregeln wiederherstellen (eigene Regeln gehen verloren) |
| /wf defaults add | Fehlende Standardregeln ergänzen; vorhandene Regeln nach identischem Muster und Modus bleiben unverändert |

## Textoberflächen ab 0.4.0

| Oberfläche | Implementierung | Verifikation |
| --- | --- | --- |
| Spieler-, NPC-, Monster- und Begleiternamen auf zugänglichen Nameplates | C_NamePlate.GetNamePlates, Nameplate-Ereignisse und Namens-Posthooks | Mock-Tests, echter Client offen |
| NPC-/Monster-Untertitel und Gildennamen in spitzen Klammern | Zusätzlich äußerer Nameplate-Frame, separate zugängliche Untertitel-FontStrings und Namensupdate-Ereignisse | Mock-Tests, echter Client offen; native 3D-Unterzeilen nicht direkt beschreibbar |
| Ziel-, Fokus-, Spieler-, Gruppen-, Raid- und Bossrahmen | Namens-Posthooks und gruppierte Ereignisse | Mock-Tests, echter Client offen |
| Quest-, NPC-Dialoge und Questtracker | Gezielte Frame-Scans bei Quest-/Gossip-Ereignissen | Mock-Tests, echte Frame-Verfügbarkeit offen |
| Händler, Beute, Taschen, Bank, Handel, Post, Auktion, Trainer, Berufe | Gezielte Frame-Scans bei passenden Ereignissen | Integrationspfade, echter Client offen |
| Karten, Zonen, Erfolge, Instanzjournal, Gilde, Freunde, PvP | Gezielte Frame-Scans bei passenden Ereignissen und OnShow | Integrationspfade, echter Client offen |
| Einheiten-, Objekt-, Quest-, Gegenstands- und weitere Tooltips | Postprocessor für verfügbare Tooltip-Typen | Mock-Tests, echter Client offen |
| Chat-Nachrichteninhalt | Bestehende Chatfilter | Mock-Tests |
| Chat-Absendername, Hyperlink-Metadaten | Absenderidentität wird nicht umgeschrieben | Weitere sichere Anzeigelösung offen |
| Native 3D-Namen ohne Nameplate, Texturen, Charakterauswahl vor AddOn-Ladung | Keine zugänglichen Textregionen | Nicht direkt filterbar |
| Geschützte/verborgene Textwerte, verbotene Frames | Bewusst übersprungen; geschützte Frame-Ancestry in Kampf nicht verändert | Mock-Tests, echte Client-Grenzen offen |

Ab 0.5.2 richtet Wortfilter verfügbare Anzeige-CVars beim ersten aktiven Start außerhalb des Kampfes automatisch ein (freundliche und feindliche Namensplaketten an, Nur-Namen-Modus aus). Die Optionen können dauerhaft im Client gespeichert werden. Es gibt keine erzwungene Wiederholung bei manuellen Änderungen während derselben Sitzung. Namen ohne Nameplate werden vom 3D-Renderer gezeichnet und sind nicht direkt beschreibbar. Auch zugängliche Nameplates sind abhängig von Client, Zone und Kampfschutz. Bei blockierten Aktionen oder UI-Problemen AddOn deaktivieren und /reload verwenden. /wf scan erfasst zusätzlich erreichbare Nameplates und bekannte Oberflächen außerhalb von UIParent. Vorhandene persönliche Regeln bleiben unverändert.

## Rekonstruierte NPC-/Monster-Untertitel ab 0.5.0

Der native 3D-Text ist nicht über eine dokumentierte Schreib-API erreichbar. Das neue, eigenständig entwickelte Modul liest NPC-Titel aus `C_TooltipInfo.GetUnit` und Gildennamen aus `GetGuildInfo` für verfügbare Nameplate-Unit-Tokens aus. Es zeichnet eine eigene, gefilterte Titelzeile unter zugänglichen Namensplaketten mit Lebensbalken. Explizit geklammerte Titel werden übernommen; unklare Tooltip-Zeilen werden nicht geraten. Die Darstellung verwendet die vorhandenen persönlichen Regeln und wird bei /wf off verborgen.

- Ab 0.5.2 erfolgt die Einrichtung unterstützter Namensplaketten automatisch. `/wf titles bars` ist nur noch ein optionaler erneuter Versuch; `/wf titles off` deaktiviert die eigene Titelanzeige, setzt aber die Client-CVars nicht zurück. Manuell geänderte Anzeigeoptionen werden beim nächsten aktiven AddOn-Start erneut eingerichtet. Explizit deaktivierte Filter/Titel bleiben deaktiviert.
- `/wf titles status`: meldet Modus, API-Status, alle gelieferten Plaketten, zugängliche Frames, Unit-Tokens, gelesene Titel, gezeichnete Zeilen und Fehler, ohne ungefilterte Titel auszugeben. Ab 0.5.3 ist eine fehlende `nameplateShowOnlyNames`-CVar kein Abbruchgrund mehr. Nur ein expliziter Wert 1 verhindert die zusätzliche Darstellung, nicht die Diagnose. Unterstützte `nameplateShowAll` und `nameplateShowFriendlyNPCs` werden automatisch aktiviert. Moderne und ältere CVar-Zugriffe werden geprüft; fehlende Einstellungen werden nicht künstlich registriert.
- `/wf titles off` bzw. `/wf titles on`: eigene Titelzeilen aus-/einschalten. Diese Option ist unabhängig von der Wortliste. 
- Native 3D-Untertitel können trotzdem erscheinen, wenn der Client sie auch bei aktiven Lebensbalken rendert. Das Modul kann native Texte nicht ausblenden oder ersetzen und benötigt zugängliche Nameplates; verbotene Frames und geschützte Werte werden übersprungen.
- Kein Eingriff in Spielspeicher, Clientdateien, Serverdaten oder geschützte Spielaktionen. Keine Abhängigkeit von Drittanbieter-AddOns. Echter Spieltest erforderlich.

## Performance-Roadmap

Die maschinenlesbare [WoW-Filter-next-steps.json](WoW-Filter-next-steps.json) enthält alle 13 Architektur-Befunde, Checkpoints, Abhängigkeiten, Commit-Pakete und Akzeptanzkriterien. Jeder zusammenhängende Implementierungscommit nennt seine einzelnen CP-IDs und aktualisiert die Roadmap. CI prüft die Struktur und Abhängigkeiten. Ein implementierter CP ist nicht gleichbedeutend mit CI- oder Spielabnahme.

Version 0.7.1 implementiert CP-002 (LRU) und CP-003 (konservative Schnellprüfung): häufig benötigte Texte bleiben bei Kapazitätsdruck im Cache, und rein numerische Texte können ohne Lua-Ersetzungen durchgereicht werden, wenn jede aktive Regel nachweislich einen ASCII-Buchstaben erfordert. Unbekannte oder numerisch relevante persönliche Muster deaktivieren diesen Schnellpfad automatisch. Keine Änderung der Filterreihenfolge, gespeicherten Regeln oder synchronen Anzeigewege.

Version 0.7.2 (CP-005/006/007) zentralisiert die OnShow-Registrierung, hält je FontString den letzten erfolgreichen Regelstand und verarbeitet überlappende sichtbare Wurzeln in einem gemeinsamen synchronen Durchlauf. Abgesetzte Namens-/Untertitelfelder werden explizit mit aufgenommen. Ein späterer separater Callback wird nicht anhand eines Zeitstempels übersprungen; der abschließende Show-Posthook bleibt absichtlich erhalten, da nach OnShow native/weitere AddOn-Schreibvorgänge erfolgen können. Schutzstatus wird bei erforderlichen Schreibvorgängen aktuell geprüft. /wf perf enthält Zähler für unveränderte Regionen, redundante Wurzeln und OnShow-Registrierungen.

Version 0.7.3 (CP-008/009/010) nutzt einen gemeinsamen schwach referenzierten Unit-/Nameplate-Index; erfolgreiche leere Lookups lösen keinen Vollscan aus. Recycelte oder entfernte Bindungen werden invalidiert. Cast-Start blendet nur den bestehenden eigenen Titel aus; Cast-Ende verwendet den vorhandenen Index und Titelcache. Der Modus der Namensplaketten wird zwischen relevanten CVar-Ereignissen gespeichert, explizite Vollprüfungen lesen ihn erneut. Eindeutig unbeteiligte CVar-Ereignisse werden ignoriert. Alte Listen-APIs behalten ihre synchrone Rückfallstrategie. Anzeigeoptionen, Reichweite, persönliche Regeln und bestätigte native Untertitel-Ausblendung werden nicht geändert. Die Diagnosen zählen Index-Treffer, API-Abfragen, Titelvollscans und ignorierte CVars.

Version 0.7.4 (CP-012/013) verwendet eine O(1)-FIFO mit Round-Robin-Service für Hintergrundwurzeln und schwach referenziertem, geordnetem Überlauf. Scan-Stacks und schwache Besuchsmengen werden erst beim tatsächlichen Start erzeugt, geschlossene Wurzeln abgebrochen. Aufwendige Teilbäume können kleine unabhängige Wurzeln nicht bis zu ihrem Ende blockieren. Im Kampf gelten für Fallback-Abschnitte 16 Arbeitsschritte / 0,5 ms Zielbudget, sonst 64 / 1 ms; Promotion und Queue-Verwaltung sind in der Messung enthalten. Einzelne API-Aufrufe sind nicht präemptiv und können das Budget überschreiten. Die fünfsekündliche Fallback-Nachprüfung bleibt bestehen, die synchrone Filterung ist von diesen Budgets unabhängig. /wf perf zählt unter anderem Scan-Starts, Queue-Peak, Überlaufpromotionen, abgebrochene Scans und Budgetüberschreitungen. Die Mock-Tests messen Arbeits-/API-Aufrufzahlen, nicht reale FPS oder Byte-Allokationskosten.

Version 0.7.5 (CP-004/014) ergänzt sichere Literal-Vorprüfungen und notwendige Zeichen für eine bewusst kleine Grammatik komplexer Lua-Muster. Vorprüfungen arbeiten auf dem jeweiligen Zwischenergebnis, damit die sequenzielle Ersetzungsreihenfolge erhalten bleibt. Alle übrigen Muster laufen unverändert durch die Lua-Engine. `/wf perf patterns` zeigt heuristisch auffällige aktive Regelnummern (keine vollständige Komplexitätsanalyse); `/wf perf` zählt Vorprüfungen und Musterfehler. Vorhandene Regeln werden nicht eingeschränkt, geändert oder stillschweigend deaktiviert. Lua-Pattern-Aufrufe sind nicht präemptiv: insbesondere mehrere variable Wiederholungen, Backreferences und lange Texte können weiterhin CPU-Spitzen verursachen, selbst wenn ein Muster gültig ist. Bei auffälligen Mustern möglichst einen einfacheren Literal-/Pattern-Ausdruck wählen. Die numerische Schnellprüfung und synchrone Filterung bleiben erhalten.

Die CI führt mit Lua 5.1 und 5.4 identische simulierte Workloads gegen den fest gepinnten 0.7.0-Commit aus. Sie prüft korrekte Filterausgaben, deterministische Aufrufzahlen und stellt JSON-Berichte mit CPU-Zeit, Lua-Heap-Differenzen, API-Aufrufen und Timerzahlen bereit. CPU- und Heap-Werte sind beobachtete Mock-Werte und keine harten Laufzeitgrenzen, Allokationsgesamtzahlen oder Client-FPS. Der Test schlägt bei definierten deterministischen Aufrufregressionen fehl. Lokal: `python3 scripts/compare_performance.py --lua lua5.1 --output performance-report.json` (vollständige Git-Historie erforderlich). Der echte Client-A/B-Vergleich (CP-011/015) bleibt separat.

Version 0.7.6 korrigiert die in beiden 0.7.5-CI-Läufen beobachtete Cache-Benchmark-Gleichheit (72.036 globale gsub-Aufrufe auf beiden Seiten). Die heuristische Regelklassifikation benötigt keine substituierende Zeichenkettenkopie mehr, sondern sucht höchstens zwei Wiederholungszeichen. Die ursprüngliche strikte Cache-Prüfung bleibt bestehen; ein zusätzlicher Lastfall mit 64 wiederkehrenden Texten und 6.000 neuen Texten sowie weitere Nichtverschlechterungs-Gates ergänzen den Vergleich. Die Resultate dieser Änderung müssen durch CI bestätigt werden.

Für CP-011 und CP-015 gibt es einen [Client-Abnahmeplan](docs/client-performance-protocol.md) und eine [maschinenlesbare leere Evidenzvorlage](docs/client-performance-evidence.template.json). Beide Checkpoints bleiben bis zur tatsächlichen Spielmessung blockiert. Der Plan verursacht keine zusätzlichen AddOn-Hooks, Ticker oder Laufzeitkosten. Die bestehenden Namensplaketten-Einstellungen bleiben unverändert.

Version 0.7.7 (CP-016) reagiert auf die realen CI-Mock-Berichte von 0.7.6: trotz grüner Aufrufzahl-Gates waren CPU-Zeiten und retained Heap bei Cache-Lastfällen deutlich höher als 0.7.0. Die [unveränderten Messdaten aus den Job-Logs](docs/performance-evidence-0.7.6.json) sind dauerhaft dokumentiert. Kompakte LRU-Slotarrays ersetzen einzelne Knotentabellen; Slots werden nach Verdrängung wiederverwendet, beide bisherigen Cache-Grenzen bleiben erhalten. Exakt bekannte Standardmuster nutzen eine notwendige ASCII-Teilzeichenkette auf dem aktuellen Zwischenergebnis; unbekannte Muster und tatsächliche Treffer verwenden weiterhin die Originalengine. Kein zusätzlicher Timer oder Filterausschluss. Die CI prüft nun zusätzlich Medianwerte aus drei alternierenden A/B-Läufen: CPU-Verschlechterung über 50 % UND 10 ms sowie retained Heap über +512 KiB gegenüber der Basis blockieren das ZIP. Dies sind vorläufige technische Tripwires für erhebliche Mock-Regressionen, keine vom Anwender genehmigten Client-Grenzen. CP-016 bleibt bis zur erfolgreichen neuen CI offen.

Version 0.7.8 bearbeitet weiterhin CP-016: 0.7.7 bestand alle Aufrufzahl- und retained-Heap-Gates, nicht aber drei CPU-Gates. Die [vollständigen Messberichte aus den Job-Logs](docs/performance-evidence-0.7.7.json) bleiben erhalten. Für ASCII-Eingaben mit ausschließlich exakt bekannten aktiven Mustern wird der früheste mögliche Regelindex anhand zweistelliger Präfixe bestimmt. Überlappungen, erneute Suche auf dem Zwischenergebnis, Regelreihenfolge und Wechsel in die allgemeine Engine bei Nicht-ASCII-Ausgabe werden berücksichtigt. Unbekannte Muster deaktivieren die Präfixoptimierung. Cachetreffer liegen vor dem numerischen Test; die häufige Verdrängung eines Slots vermeidet eine Free-List-Rundreise. Zwei zusätzliche Referenz-/Lasttests und ein isolierter Hot-Cache-Workload mit 20.000 Treffern ergänzen die Messung. Die bisherigen CPU-/Heap-Grenzen und alle bestehenden Lastfälle bleiben unverändert. Keine tatsächliche Verbesserung zugesichert, bevor die CI vorliegt.

Version 0.7.9 bearbeitet CP-016 weiter: 0.7.8 reduzierte die Musteraufrufe, bestand aber erneut drei CPU-Gates; [Rohmessungen](docs/performance-evidence-0.7.8.json) dokumentieren beide Lua-Versionen. Nur bei exakt bekannten Standard-Muster/Ersetzungs-Paaren und ASCII-Eingaben werden unveränderliche Buchstabenfolgen unabhängig verarbeitet und in einem kleinen Wortcache wiederverwendet (128 Einträge, 16 KiB Textnutzlast, maximal 256 Bytes je Eintrag). Ursprüngliche ASCII-Trennzeichen bleiben unangetastet; alle Standardmuster können diese nicht konsumieren. Jedes Wort durchläuft die ursprüngliche Regelreihenfolge, einschließlich eventuell entstehender UTF-8-Ausgaben. Benutzerdefinierte Muster, abweichende Ersetzungen und Nicht-ASCII-Eingaben behalten die bisherige sequenzielle Engine. Der bestehende vollständige Ergebnis-LRU bleibt unverändert. Zwei neue Tests prüfen Wiederverwendung bei wechselnden Zahlen, Trennzeichen, Grenzen und Regeländerungen. Separat instrumentierte CI-Diagnoseläufe erfassen inklusive CPU-Zeiten direkter Replace-Hilfsfunktionen; sie verändern keine Gate-Messung, werden nicht im AddOn ausgeführt und ihre Zeiten dürfen nicht addiert werden. Alle vorhandenen CPU-/Heap-Grenzen bleiben bestehen. Die tatsächliche Verbesserung ist bis zur CI offen.

Version 0.7.10 bearbeitet CP-016 anhand der [Rohmessungen und Stufenprofile von 0.7.9](docs/performance-evidence-0.7.9.json). Die instrumentierten Zeiten legen den Schwerpunkt auf die Aufnahme vollständiger Textergebnisse. Bei Kapazitätsdruck wird ein kurzer ASCII-Text mit exakt bekanntem Standard-Regelplan zunächst nur in einem begrenzten, schlüsselbasierten Aufnahmeverlauf vermerkt. Erst die Wiederholung im Verlauf führt zur üblichen LRU-Aufnahme. Der Text wird bei jedem Miss vollständig und synchron übersetzt; keine Filterausnahme. Unbekannte Muster, abweichende Ersetzungen, Nicht-ASCII und lange Schlüssel behalten den bisherigen LRU-Aufnahmepfad. Der Verlauf hält höchstens zwei Generationen mit je 128 Schlüsseln und 8 KiB Schlüsselnutzlast; beide werden bei Regelrevision verworfen. Einmaltexte können vorhandene Ergebnisse nicht durch fortgesetzte Verdrängung belasten. Dies ist eine bewusste Änderung der Cache-Aufnahmepolitik bei Kapazitätsdruck, keine Änderung der LRU-Verdrängung selbst. Zusätzliche Tests prüfen Aufnahme, Generationengrenzen, Revisionen und den unveränderten allgemeinen LRU; ein weiterer CI-Lastfall prüft den Wechsel der wiederkehrenden Arbeitsmenge. Keine Änderung der bestehenden Ressourcen-Gates; tatsächliche Verbesserung bleibt bis zur CI offen.

## 0.7.29 – Ursachenanalyse und exakter Startup-Performance-Vertrag

[Originaler CI-Fehler](docs/ci-evidence-0.7.29-failure.json): 200 funktionale Tests in Lua 5.1/5.4 grün; beide Jobs scheiterten ausschließlich an `core/casts_and_cvars/counts_equal` gegen 0.7.17. 6 -> 8 CVar-Lesezugriffe durch die zwei neuen Reichweitenoptionen beim Erststart, alle übrigen Zähler identisch. CPU/Heap-Gates bestanden (zusätzlicher Aufwand vorhanden, kein behaupteter Gewinn); danach geplante Vergleiche und ZIP nicht ausgeführt. [Detaillierter Review](docs/quality-performance-review-0.7.29-count-contract.json). Kein Runtime-Umbau: feste Ausnahme nur für diesen historischen Fixture-Vergleich (0.7.17/0.7.18), exakt 6/8 Reads, Gleichheit aller anderen Zähler. Drei neue Ereignisketten-Tests prüfen die vollständige Lese-Reihenfolge, 8/10/1 Startup-Reads (nicht unterstützt/zwei Änderungen/auto off) und null zusätzliche Reads, Writes, Lookups oder Label-Writes über je 1000 Cast-/unverwandte CVar-Zyklen. Python-Negativtests lehnen weitere Reads und Änderungen anderer Zähler ab. Lokal exakt abgeglichene Lua-5.4-Konfigurationsfunktionen getestet; Originalberichte lokal mit dem neuen Vertrag ausgewertet (84 Prüfungen je Lua erfolgreich, keine neue Zeitmessung). Sämtliche CPU-/Heap-Grenzen unverändert. Vollständige neue CI ausstehend; Version und produktive Dateien unverändert.

## Zentrale Chat-Konfiguration ab 0.7.29

`/wf config` zeigt alle unterstützten Einstellungen und bei Nameplates Soll/Ist. Beispiele: `/wf config range 75`, `/wf config playerrange 80`, `/wf config enemies on`, `/wf config friends off`, `/wf config all on`, `/wf config friendlynpc on`, `/wf config onlynames off`, `/wf config enabled on`, `/wf config titles on`, `/wf config async on`. Reichweitenbereich 1..100 als Eingabe, keine Garantie der echten Reichweite. `/wf config auto off` verhindert automatische Anzeigeänderungen; `auto on` aktiviert sie zum nächsten Login oder `/wf config apply`. Individuelle CVar-Änderungen außerhalb des Kampfes; bestätigte/begrenzte Sollwerte in SavedVariables. Ablehnung/Sperre nicht speichern, keine erzwungene Wiederholung. `/wf config rules` listet Nummer und Status ohne Regeltexte, `/wf config rule 2 off` bzw. `up`/`down` steuert Regeln; Texte bearbeiten mit `/wf ui`. Technische Sicherheits-/Cache-/Scheduler-Grenzen bleiben fix. [Maschinenlesbarer Katalog](docs/chat-configuration.json). Keine neuen Timer; reine Listen und unveränderte Einstellungen ohne Scan. [0.7.28 CI-Fehler](docs/ci-evidence-0.7.28.json): nicht unterstützte Distanzoption konnte einen Lua-Zero-Return-Fehler auslösen; lokal zwischenspeichern statt direktem tonumber-Aufruf. Vier neue Tests. CI und tatsächlicher Client-Test ausstehend.

## Unterstützte Reichweitenerweiterung ab 0.7.28

Auf Nutzerwunsch `nameplateMaxDistance` und `nameplatePlayerMaxDistance` einmalig außerhalb des Kampfes auf mindestens 60 Yards anfragen, sofern unterstützt. Höhere Werte nicht ändern; gesperrte/readonly Werte überspringen, Ablehnung oder Begrenzung akzeptieren. Kein zusätzlicher Timer, keine Distanzabfrage je Objekt, keine Welt-/Einheitensuche. `/wf titles range` zeigt aktuelle CVar-Werte und Ergebnis der letzten Einrichtung ohne Scan; `/wf titles bars` erlaubt bewusste Wiederholung. Tatsächliche Sichtweite und Renderkosten müssen separat im Client gemessen werden. Native Texte außerhalb der zugänglichen Nameplate-API bleiben technische Grenze. Quellen: https://warcraft.wiki.gg/wiki/API_C_CVar.GetCVarInfo und https://github.com/Ketho/BlizzardInterfaceResources/blob/live/Resources/CVars.lua (reguläre CVar-Definitionen; keine Garantie für diesen Client).

[0.7.27 CI-Fehler](docs/ci-evidence-0.7.27.json): zwei Regressionen in beiden Lua-Versionen; Performanceprüfungen danach nicht ausgeführt. 0.7.28 hält die ausdrücklich gewünschte sichere Loading-Recovery aufrecht (Test angepasst, separater Doppelfehler-Test), verhindert aber Fallback nach teilweise fehlgeschlagenem Show bis zum Containment (bestehender Test unverändert). Vier neue Tests. Alle früheren Performance-Gates unverändert; CI ausstehend.

## Allgemeiner Titel-Loading-Fallback ab 0.7.27

[0.7.26 CI-Nachweis](docs/ci-evidence-0.7.26.json): beide Workflows vollständig grün. Eigene zugängliche Titel zeigen bei nil/ungültiger Quelle (einschließlich nicht eindeutig vorhandener Untertitel), fehlgeschlagener Berechnung oder fehlgeschlagener Ergebnisanzeige den verifizierten festen Text `text loading`, sofern aktuelle Bindung und Zugriffsrechte dies erlauben. Normale Pending-Texte bleiben leer; keine synthetischen Titelaufträge, keine Placeholder-Cache-Einträge oder neuen Timer. Fehlende Quellen und Loading-Anzeigen in `/wf titles diag`. Vier neue Regressionen, bestehende Tests an die ausdrücklich geänderte Anzeigeanforderung angepasst. 1000 wiederholte Prüfungen derselben fehlenden Quelle ohne zusätzliche Textwrites, Tooltip-Abfragen oder Filteraufträge im Test. Zusätzliche Labels bisher titelloser NPCs können CPU/Heap/Renderkosten erhöhen; bestehende Gates bleiben, reale Messung ausstehend. Kein Überschreiben unzugänglicher/fremder Objekte und keine Garantie gegen alle Clientfehler.

## Client-B02 und abgesicherte Sichtbarkeit ab 0.7.26

[0.7.25 CI-Nachweis](docs/ci-evidence-0.7.25.json) vollständig grün. [Client-B02](docs/client-observation-0.7.25-B02.json): 53,25 ms Sofort-Peak aus Show, 2815 Objekte, eine Wurzel, 3067 direkte FontShows, ein Sofortfehler, drei Scanfehler, letzte Klasse secret. Keine Titeljobs ausgeführt; keine kontrollierte FPS-Messung. IsVisible-Rückgabe und Vergleich innerhalb pcall, nicht lesbare Sichtbarkeit fail-closed mit eigenem Zähler. Lokaler Name der einzelnen Peak-Wurzel nur bei neuem Peak, bounded/readable, keine Objektretention und keine Ausgabe fremder Texte. Drei weitere Tests. Keine Änderung der Traversierung, Timer oder Regelengine; alle Gates bleiben. Zusätzliche native Wertprüfungen müssen im Client gemessen werden. Kein bestätigter Root-Cause oder FPS-Gewinn.

## Quality- und Performance-Review ab 0.7.25

[0.7.24 CI-Nachweis](docs/ci-evidence-0.7.24.json): beide Workflows vollständig grün, 180 Regressionen und alle bisherigen Gates. [Maschinenlesbarer Review](docs/quality-performance-review-0.7.25.json): bekannte FontString-Show-Posthooks ohne temporären Traversierungsjob, aktuelle Zugriff-/Sichtbarkeitsprüfung und finale native Textprüfung erhalten; unbekannte Objekte und explizite Zusatzflächen bleiben auf dem bisherigen Pfad. Fehlgeschlagene gemeinsame Hooks bei expliziter Registrierung gezielt nachholen (keine doppelten erfolgreichen Hooks); getrennt geschützte Kinder-/Regionenumeration mit Fehlerzählern; optionaler defekter Profiling-Timer darf keine Root-Sperre hinterlassen; eigenes Label vor fehlbarem Show für Containment markieren. `/wf perf detail` ergänzt direkte FontShows, Enumerationsfehler, ungültige Kinder und Hookfehler. Fünf neue Regressionen; neuer gepaarter Show-Burst-Vergleich (12.000 Ereignisse je Probe, bekannte Texte und gemischte Container, beide Lua-Versionen) gegen 0.7.24. Alle vorhandenen Gates unverändert. Kein neuer Timer, keine neue Regel-Engine, kein Unterdrücken von Show-Ereignissen. Kein behaupteter Ingame-FPS-Gewinn; API-Schutzkosten und B01-Spitzen bleiben clientseitig zu messen.

## Loading-Fallback ab 0.7.24

[0.7.23 CI-Nachweis](docs/ci-evidence-0.7.23.json): beide Workflows vollständig grün. Bei fehlgeschlagener leerer Initialisierung eines eigenen zugänglichen Titel-Labels versucht 0.7.24 einmal den festen Text `text loading` und prüft die exakte Rücklesung. Bei Erfolg bleibt dieser Platzhalter für dieses Label die Pending-Repräsentation; bei normalem Erfolg weiterhin leer. Gefilterter Titel ersetzt Pending erst nach bestehender Validierung. Kein neuer Timer, keine zusätzliche Label-Erstellung, kein erneuter Blank-Versuch auf dem erfolgreich wiederhergestellten Label. Bei Verlust des Zugriffs kein weiterer Schreibversuch; bei doppeltem Fehler bisheriges Containment. `/wf titles diag` zeigt Loading-Fallbacks. Drei neue Regressionen und bestehender Doppelfehler-Test; keine gelockerten CPU-/Heap-Gates. Clientwirkung und neue CI ausstehend.

## Erste Client-Beobachtung und 0.7.23

[Vorläufige B01-Messung](docs/client-observation-0.7.22-B01.json): 2001 Frames, Median-FPS 58,8, p95 33 ms, p99 34 ms; tatsächliche Dauer nicht belegt. Kumuliert 60.543 Sofortprüfungen, max. 57,67 ms, 1099 Budgetüberschreitungen, 53 Scanfehler, 13 Async-Fehler/ungültig, keine Async-Aufträge. Kein A/B oder Nachweis der Ursache. 0.7.23 akzeptiert reguläres nil ausschließlich als leeren eigenen Text, fordert exakte nichtleere Ergebnis-Rücklesung und hält neu erzeugte eigene Labels für Wiederholungsversuche fest. Diagnose `/wf perf detail` (Peak-Ursprung, Objekt-/Wurzelzahl, Fehlerklasse) und `/wf titles diag` (Fehlerphase, ohne Titel-Vollscan). Keine Änderung der Erkennungsintervalle, Sicherheitsprüfung oder CPU-/Heap-Gates. Vier neue Tests; CI und erneute Client-Prüfung offen. Vorherigen 0.7.22-Kandidaten für vergleichbare A/B-Messung beibehalten.

## Verifizierte Inventarentscheidung (0.7.22)

[0.7.22-Evidence](docs/performance-evidence-0.7.22.json): beide Workflows vollständig grün, 173 Regressionstests. Im warmen tatsächlichen Runtime-Vergleich gegen 0.7.20 sind alle sechs CPU-Mediane niedriger; 40.000 Objekte: 953,830 -> 816,512 ms (Lua 5.1), 693,841 -> 571,831 ms (Lua 5.4), null wiederholte Typabfragen, identische Traversierungs-/Textzähler. Die produktive Lösung bleibt die stabile Typinformation in der vorhandenen schwachen Registry plus allokationsarme aktuelle Prüfungen. Vollgraph nicht gewählt (Heap/Build); Known-only/Dirty-Ersatz nicht gewählt (gleichwertige Erkennungslatenz unbekannter nativer Objekte nicht belegt). CP-042 ergänzt einen direkten kalten und dynamischen Runtime-Vergleich gegen 0.7.18 mit neuen Objekten, Reparent, expliziter detached Wurzel, versteckten/gesperrten Texten und Wiederfreigabe. Gleiche Prüfgrenzen, keine Runtime-Änderung. [Finaler Lifecycle-Nachweis](docs/performance-evidence-0.7.22-lifecycle.json): beide Workflows grün, 50 zusätzliche Prüfungen bestanden, identische Abdeckungszähler. 40.000 Objekte: dynamische CPU 1056,414 -> 907,843 ms (Lua 5.1) / 769,022 -> 645,612 ms (Lua 5.4); Erstscan ebenfalls schneller; retained Heap praktisch unverändert. Alle 40 technischen CPs CI-bestätigt, nur CP-011/015 Client-Abnahme offen. Sieben Runtime-Dateien mit dem vorigen 0.7.22-Kandidaten Git-Blob-identisch. [Aktueller getesteter ZIP-Kandidat](https://github.com/elbannaadvisory/Wortfilter/actions/runs/51220285251/artifacts/17615927589) / [Client-Nachweis](docs/client-acceptance-0.7.22.json); keine tatsächliche Spielabnahme.

## Typinventar und allokationsarme Schutzprüfung ab 0.7.22

[0.7.21-Evidence](docs/performance-evidence-0.7.21.json): beide Workflows grün, 12.500 weniger Typabfragen im größten Lastfall, aber kein durchgängiger CPU-Gewinn. PR-Messung: +3,83 % (Lua 5.1) / +3,49 % (Lua 5.4); archivierte Push-Messung separat. CP-036 erweitert den vorhandenen schwachen Identitätsmarker auf eindeutig erkannte Nicht-Textobjekte. Fehlgeschlagene, leere oder geheime Typwerte nicht cachen. Container weiterhin vollständig enumerieren; neue Kinder/Regionen und aktuelle Zugriffs-/Sichtbarkeitsprüfungen unverändert. Wiederverwendbare pcall-Funktionskörper statt Closure-Allokationen pro Schutz-/Sichtbarkeitsprüfung. Drei weitere Regressionstests. Warmer synthetischer Bestand: Ziel null erneute Typabfragen bei gleicher Traversierung und Textprüfung. Gepaarte Vergleiche gegen 0.7.20 und 0.7.21, alle bisherigen CPU-/Heap-Gates unverändert. Keine Behauptung realer FPS-Verbesserung. Adaptive Inventar-Prototypen CI-bestätigt, vollständige produktive Integration nicht ausgewählt, solange gleichwertige Latenz der Erkennung unbekannter Objekte nicht belegt ist. CP-042 bleibt offen.

## Erste produktive Identitätsoptimierung ab 0.7.21

[0.7.20-Evidence](docs/performance-evidence-0.7.20.json): beide CI-Läufe grün, dynamische Inventarparität bestanden. 40.000 Objekte, Lua 5.1: 911,125 ms Traversierung gegenüber 271,769 ms dynamischer Index plus 145,680 ms Aufbau. Vollständige Nachprüfung bleibt teuer. CP-036: bereits eindeutig identifizierte FontStrings über vorhandene schwache visibilitySeen-Tabelle wiedererkennen, ohne neue Objektmetadaten oder GUIDs. Sichtbarkeit, Schutz, GetText und vollständige Erkennung unverändert. Unbekannte Typen weiter nativ abfragen; tatsächlicher Client-Gewinn und Lebensdauerannahme zu prüfen. Zusätzlicher direkter Vergleich gegen 0.7.20 mit identischer Traversierung, Ausgabegleichheit, exakten Typabfrage-/Abdeckungszählern sowie unveränderten bisherigen Gates. CP-040: CI-only kooperative Dirty-/Discovery-Slices, alternierend, 64/1ms außerhalb und 16/0,5ms im Kampf, fehlgeschlagene Erkennung erst im nächsten Slice erneut versuchen. Noch keine produktive Scheduler-Integration oder Verlängerung des Erkennungsintervalls. Vier weitere Regressionen. CP-042 und Client-Abnahme bleiben offen.

## Objektidentität und dynamische Inventarprüfung ab 0.7.20

[0.7.19-Evidence](docs/performance-evidence-0.7.19.json) bestätigt alle CI-Gates. 40.000 Objekte, 2.500 Texte, fünf Runden, Lua 5.1: Traversierung 961,141 ms; kompakter Index 110,125 ms plus 146,963 ms Aufbau und 160,979 KiB Index-Heap; Vollgraph 113,269 ms plus 188,477 ms Aufbau und 7609,549 KiB Heap. Kompakter Index für weitere Evaluierung ausgewählt; Vollgraph nicht produktiv übernehmen. Statische Messung ist kein realer Client-Gewinn.

CP-037/038: test-only stabile Lua-Objektreferenzen statt generierter GUID-Strings, optionale beobachtete UnitGUID plus monotoner Generation bei Neubelegung und Regelrevision, schwache Dirty-Hinweise (max. 256) und direkte Prüfung beobachteter sichtbarer Änderungen. Aktuelle Zugehörigkeit/Zugriff/Sichtbarkeit erneut prüfen; unbekannte native Änderungen nicht als unverändert annehmen. 64-Objekt-Nachprüfschritte und mehrere explizite Wurzeln prototypisch, bei Fehler erneute Nachprüfung; keine produktive adaptive Scheduler-Integration. Fünf neue Regressionen und dynamischer Benchmark (Aufbau, beobachtete/neue unbekannte Änderungen, Reparent, vollständige Nachprüfung und Heap). Produktionsdateien bis auf Version unverändert; alle bestehenden Gates bleiben. Keine allgemeine UI-GUID- oder Null-Frame-Garantie. CP-040/042 und echte Client-Abnahme offen.

## Dynamische UI-Inventarisierung ab 0.7.19

CP-034 bis CP-042 untersuchen einen dynamischen UI-Graphen und einen kompakten FontString-Index. Die ersten Prototypen sind ausschließlich in den Tests: schwache Referenzen, beobachtete bidirektionale Eltern-/Kind-Beziehungen, direkte bekannte Textprüfung mit aktuell geprüfter Sichtbarkeit, Zugehörigkeit und Zugriffsrechten. Keine Annahme, dass alle nativen Schreibvorgänge Ereignisse auslösen. Vollständige aktuelle Erkennung bleibt nötig; fremde und detached Oberflächen, dynamische Ereignisse und adaptiver Abgleich sind noch nicht integriert. Drei Vergleichsmodi (bestehende Traversierung, kompakter Index, Vollgraph) auf 5.000/25.000/40.000 Objekten, einschließlich zusätzlichem Aufbau, fünf Aktualisierungsrunden, CPU/Heap/API-Zählern und vollständiger Ausgabeparität. Vier Lebenszyklus-/GC-Regressionstests; bestehende Gates unverändert. [Maschinenlesbarer Inventarplan](docs/ui-inventory-evaluation.json). Zusätzlich bleibt der direkte 25-Lastfall-Vergleich gegen den erfolgreichen 0.7.18-Commit verbindlich, parallel zu den bisherigen 0.7.0- und 0.7.17-Gates. Die produktive Laufzeit bleibt bis auf Versionsmetadaten unverändert; 0.7.18 bleibt der bereits technisch bestätigte Spieltestkandidat. Keine FPS- oder globale Vollständigkeitsgarantie.

## Technisch verifizierter Testkandidat 0.7.18

Beide 0.7.18-CI-Läufe vollständig grün: 157 Regressionstests, alle bisherigen Gates und 166 zusätzliche direkte Versionsprüfungen in Lua 5.1/5.4. [Archivierte Nachweise](docs/performance-evidence-0.7.18.json) enthalten die gepaarten Rohmessungen; keine retained-Heap-Zunahme in 50 Runtime-/Lastfallkombinationen. Alle 31 technischen CPs sind CI-bestätigt. CP-011 und CP-015 bleiben wegen fehlender tatsächlicher Spielmessung und Abnahme blockiert. [Getestetes ZIP-Artefakt](https://github.com/elbannaadvisory/Wortfilter/actions/runs/51212939842/artifacts/17612663422) und [Kandidatennachweis](docs/client-acceptance-0.7.18.json) sind auf den erfolgreichen Commit fixiert. Der [Client-Testplan](docs/client-performance-protocol.md) enthält einen Kurztest und getrennte AddOn-, Nameplate- und Async/Sync-Vergleiche. Keine Änderung der Laufzeitdateien; keine Freigabe von 0.8.0.

## Engine-Auswahl und Versionsvergleich ab 0.7.18

[0.7.17-Evidence](docs/performance-evidence-0.7.17.json): beide CI-Läufe grün, alle neuen Varianten ausgabegleich. Die bisherige produktive Hybrid-Engine bleibt ausgewählt: bei kalten und gemischten Lastfällen in beiden Lua-Versionen schneller als die neuen Kandidaten mit derselben Cache-Pipeline; einzelne Hot-Cache-Mediane sind kein robuster Vorteil. Keine externe Bibliothek oder produktive Engine-Änderung. [Maschinenlesbare Auswahl](docs/pattern-engine-evaluation.json) und [Runtime-Abhängigkeitsaudit](docs/runtime-dependency-audit.json) dokumentieren die Entscheidung. Keine Lizenzfreigabe für nicht importierte Bibliotheken behauptet; Repository-Lizenzentscheidung bleibt beim Eigentümer. CI schützt den Runtime-Dateisatz und prüft auf externe Loader. CP-033 ergänzt eine 100-Regeln-Paritätsregression mit Fehlern und Revisionen sowie einen direkt gepaarten Vergleich gegen den erfolgreichen 0.7.17-Commit: 8 Core-, 9 Engine- und 8 Titel-Lastfälle pro Lauf. Zusätzliche vorläufige Tripwires: CPU >1,25x UND >2ms, retained Heap +64KiB; alle ursprünglichen Gates bleiben bestehen. Keine echten Client-FPS gemessen.

## Erweiterte Engine-Evaluierung ab 0.7.17

[0.7.16-Evidence](docs/performance-evidence-0.7.16.json): beide CI-Läufe vollständig grün, Recycling repariert und native Lookup-Gates bestanden. Die produktive gecachte Engine war in allen 18 Runtime-/Lastfallkombinationen schneller als die ungecachten Varianten. Native Literal-Vorprüfung war stets schnellster ungecachter Kandidat; Trie und Aho werden nicht produktiv aktiviert. CP-029/030 ergänzen einen auf 32768 Übergangszellen begrenzten DFA für zwingende Teilzeichenketten (kein allgemeiner Regex-Ersatz) und native gsub-Tabellenersetzung pro Regel, nur bei endlichen capture-freien Mustern und literalem Ersatz, maximal 256 Schreibweisen. Alle anderen Regeln behalten natives gsub. Zusätzlich vergleicht der CI-Harness Literal-Guard und Tabellenvariante innerhalb derselben produktiven Cache-/Token-/Zahlenarchitektur per test-only Upvalue-Austausch. Keine Änderung der Produktionsengine oder externe Bibliothek. Neun Varianten, drei Regelmengen, drei Wiederverwendungsprofile, drei Proben, zwei Lua-Versionen; zusätzlich 256 Case-Kombinationen und Ketten-/Überlappungsparität. Die bestehenden Gates bleiben erhalten; neue Ergebnisse und Client-Abnahme stehen aus.

## Pattern-Engine-Forschung ab 0.7.16

0.7.15 scheiterte in beiden Lua-Versionen am Recycling-/Schutztest: Ein verworfener Auftrag kann die gültige Übersetzung bereits cachen; der zweite identische Titel erforderte deshalb keinen Timer. Die Testdaten erzwingen jetzt einen wirklich neuen Titel und prüfen den Callback vor dem Schutzwechsel ([Fehlernachweis](docs/ci-evidence-0.7.15.json)). Die abschließende native Lookup-/GUID-Prüfung bleibt erhalten, mit zusätzlichem Abbruchveto nach Lookup.

CP-026/027/028 ergänzen einen isolierten, nur in CI geladenen Vergleich: native sequenzielle Referenz, native Literal-Vorprüfung, Pure-Lua-Trie und Aho-Corasick sowie bestehende produktive Engine. 18/50/100 Regeln, kalte/gemischte/häufig wiederkehrende Texte, drei Proben je Kombination und Lua-Version. Kandidaten erkennen nur zwingende Teilzeichenketten; jede tatsächliche Ersetzung bleibt natives gsub in ursprünglicher Reihenfolge, bei geändertem Zwischenergebnis werden Kandidaten neu bestimmt. Unbekannte Muster bleiben bedingungslos in der sequenziellen Verarbeitung. Vergleich mit Referenzausgabe inklusive Ketten, gemischten Regeln, UTF-8 und Platzhaltern; Setup/CPU/Heap/native Aufrufe werden separat erfasst. Ungecachte Kandidaten und produktive Cache-Engine sind getrennt zu interpretieren. Keine neue Engine im AddOn aktiviert, keine externe Bibliothek eingebunden. [Maschinenlesbarer Variantenplan](docs/pattern-engine-evaluation.json); weitere DFA/NFA-, Tabellenersetzungs-, Lizenz- und Auswahl-CPs bleiben offen. Bestehende Gates bleiben unverändert.

## Native Lookup-Kosten ab 0.7.15

[0.7.14-Messwerte](docs/performance-evidence-0.7.14.json): beide CI-Läufe einschließlich aller Empty-Until-Ready-Gates grün. Die frühzeitige Erstellung leerer Labels erhöht jedoch die gemessene CPU-Spitze im Cold-Burst gegenüber 0.7.13 (getrennte CI-Läufe, keine kontrollierte Versions-A/B-Messung). CP-021/024/025: lokale Vorprüfung, genau ein frischer nativer Unit-Lookup und GUID-Prüfung nach der Berechnung, erneutes Veto bei Auftrags-/Quellenwechsel. Ein lokal plausibler veralteter Auftrag kann noch Rechenarbeit verbrauchen, darf jedoch nicht veröffentlicht werden. Redundante bereits geprüfte Anchor- und IsShown-Abfragen entfernt. Drei zusätzliche Tests; exaktes Lookup-Gate (96 Titel: 192 statt 288 bei neuer Anzeige, 96 statt 192 bei Aktualisierung) zusätzlich zu allen bestehenden Gates. Empty-Until-Ready bleibt unverändert. Tatsächlicher CPU-Gewinn und Spielabnahme ausstehend.

## Empty-Until-Ready ab 0.7.14

Die [0.7.13-CI einschließlich Async-A/B](docs/performance-evidence-0.7.13.json) war in beiden Lua-Versionen erfolgreich. Neue eigene Titel werden leer initialisiert und angezeigt. Bei geändertem Inhalt ohne Cachetreffer wird ein bereits sichtbares eigenes Label geleert, nicht ausgeblendet. Nach erfolgreicher Berechnung wird nur der validierte Inhalt gesetzt, ohne erneutes Show. Cachetreffer unmittelbar; Regel-/Berechnungsfehler bleiben leer, Lebenszyklus (Cast, Entfernung, Deaktivierung) und fehlgeschlagene Freigabe behalten sicherheitsbedingtes Hide. Kein Alpha-Eingriff. Neue CI-Lastfälle für bereits bestehende Labels ergänzen die bisherigen Kaltstart-Bursts; alle bisherigen CPU-/Heap-Gates bleiben. Zusätzliche deterministische Prüfungen zählen leere Initialanzeigen, Hide/Show und Textschreibvorgänge. Die Kosten der initialen Label-Erstellung liegen jetzt teilweise im Ereignis statt im Timer; tatsächliche CPU-Verbesserung muss gemessen werden. Native/geschützte und externe Schreibvorgänge bleiben außerhalb der Garantie; leere Texte können das Client-Layout beeinflussen. Spielabnahme weiterhin offen.

## Oberflächenprüfung und Async-A/B ab 0.7.13

CP-022/024/025: [maschinenlesbarer Oberflächenaudit](docs/rendering-surface-audit.json) bestätigt nur eigene Titel als derzeit kontrollierbare Spielanzeige. Editor und fremde UI bleiben auf ihren bisherigen Pfaden. Eigene wartende Labels werden ausgeblendet und geleert; fehlgeschlagene Ausblendung blockiert die neue Freigabe, bereits sichtbare alte Inhalte können bei fehlendem Clientzugriff jedoch nicht garantiert verborgen werden. Vor Veröffentlichung wird der tatsächliche Labelwert geprüft. Keine fremden Alpha-/Sichtbarkeitsänderungen. `/wf titles sync` und `/wf titles async` erlauben einen Vergleich ohne Änderung der Regeln oder Nameplate-CVars; Async ist weiterhin Standard. CI vergleicht denselben Code mit 96 neuen Titelereignissen im Kampf und außerhalb, je drei gepaarte Läufe; JSON mit Gesamt-/Spitzen-Batch-CPU, Callback-Anzahl, verdeckten logischen Callback-Schritten und retained Heap. Logische Callback-Schritte sind keine echten Frames oder Millisekunden. Die bisherigen 0.7.0-Gates bleiben unverändert, zusätzliche CPU-/Heap-Grenzen entsprechen den vorläufigen bisherigen Grenzwerten. [0.7.12-Messwerte](docs/performance-evidence-0.7.12.json) sind archiviert; 0.7.13- und Client-Abnahme stehen aus.

## Gemeinsames Async-Budget ab 0.7.12

CP-019/020: Hintergrundscan und eigene Titel teilen einen kooperativen Timer und ein gemeinsames Zielbudget (64 Arbeitsschritte / 1 ms außerhalb des Kampfes, 16 / 0,5 ms im Kampf; darin höchstens 8 bzw. 2 Titelschritte). Die Verarbeitung alterniert zwischen beiden Arbeitsklassen. Ziel-Priorität bei gewöhnlicher UnitIsUnit-Antwort; maximal drei priorisierte Titel vor einem normalen wartenden Titel, keine Entfernungsgrenze. Abbruch entfernt Aufträge in O(1), begrenzt auf 128 lebende Aufträge. Überlauf und nicht verfügbarer Timer behalten validierten synchronen Fallback. Physische Framezeit, synchrone Quellenabfragen und nichtpräemptive Lua-Aufrufe bleiben außerhalb einer harten Garantie. Die vorhandenen Performance-Gates gelten unverändert. [Rendering-Grenzen](docs/rendering-boundary.md) dokumentieren die native Text-/Shader-Ebene und verbleibende Oberflächenprüfung. 0.7.11 bestand beide CI-Läufe ([Messwerte](docs/performance-evidence-0.7.11.json)); neue CPs sind noch zu verifizieren.

## Asynchrone Anzeigefreigabe ab 0.7.11

0.7.10 bestand beide vollständigen CI-Läufe einschließlich CPU-/Heap-Gates ([Rohmessungen](docs/performance-evidence-0.7.10.json), CP-016). Neue CP-017 bis CP-025 erfassen die vom Anwender gewünschte Änderung von synchroner Berechnung zu kontrollierter späterer Veröffentlichung. Der erste Schritt gilt ausschließlich für vom AddOn selbst erzeugte Monster-Untertitel: Cachetreffer sofort, ansonsten alte eigene Anzeige ausblenden und neue erst nach erfolgreicher Filterung veröffentlichen. Keine Rohtexte werden in ein eigenes wartendes Label geschrieben. Maximal 128 Warteschlangenpositionen; kooperative Timerabschnitte mit maximal 8 Schritten/1 ms Ziel, im Kampf 2/0,5 ms Ziel. Fehlende Timer-/Lookup-API oder volle Queue: validierte synchrone Berechnung; Fehler bleiben verborgen. Regelrevision, Quelle, Einheit, Entfernung, Cast, Sichtbarkeit und Schutzstatus werden geprüft. Keine fremden UI-Alphaänderungen, keine parallelen Lua-Threads, keine garantierte gemeinsame Frame-Zeitgrenze mit dem Hintergrundscanner (CP-019). Andere zugängliche Texte bleiben synchron. Native/geschützte Clientinhalte können nicht universell vor erster Anzeige kontrolliert werden. Der neue Pfad ist im Spiel noch nicht abgenommen; CP-024/025 bleiben offen.

## Renderzeit-Ziel ab 0.7.0

Ziel: keine ungefilterten Originaltexte in sichtbaren, unterstützten UI-Pfaden. Chatfilter transformieren vor der Weitergabe. Zugängliche Textsetter werden synchron nach dem ursprünglichen Setter korrigiert; Show/SetShown und unterstützte OnShow-Handler, Namens-/Quest-/UI-Ereignisse, aktive Castbars und rekonstruierte Titel laufen ohne Timerverzögerung. Einmaliger Startscan und Regeländerungen prüfen erreichbare sichtbare Teilbäume unmittelbar. Cache und gezielte Unit-Verarbeitung bleiben aktiv. Nur die zusätzliche Erkennung sonst unbemerkter nativer Änderungen nutzt die begrenzte Hintergrundqueue.

Das ist ausdrücklich kein universeller Pre-Render-Hook: `hooksecurefunc` ist ein Post-Hook, Ereignisse können nach einer nativen Änderung eintreffen, andere AddOns können anschließend schreiben, und der native Renderer sowie geschützte Inhalte sind nicht vollständig erreichbar. Eine Null-Frame-/Null-Millisekunden-Garantie für sämtliche Spielinhalte ist mit der normalen AddOn-API nicht belegbar. Keine Manipulation der Clientdateien, des Speichers, der Renderpipeline oder sicherheitsrelevanter Funktionen. Die bisherige, vom Anwender beobachtete Untertitel-Ausblendung und die Anzeige-CVars bleiben unverändert. Sichtbarkeitskritische Prüfungen dürfen das 1-ms-Hintergrundbudget überschreiten; kurze Ruckler sind deshalb möglich. Simulierte Tests belegen synchrone Verarbeitung ohne ausgeführte Timer, nicht den tatsächlichen GPU-Bildaufbau.

## Sichtbarkeitsvertrag ab 0.6.1

Alle erreichbaren tatsächlich angezeigten Texte sollen dieselben aktiven Regeln verwenden, unabhängig von Einheitenentfernung, Sprache oder Fensterart. Keine feste Yard-Grenze. Text-Hooks bleiben sofortig; für neu eingeblendete Fenster und FontStrings werden unterstützte Show-/SetShown-Methoden zusätzlich beobachtet. Sichtbare, nativ aktualisierte UI-Texte werden bei freier Scan-Queue alle fünf Sekunden nachgeprüft, sofern die Timer-API verfügbar ist. Hintergrundscans laufen weiterhin in Abschnitten und brechen nicht nach 20.000 Objekten ab. Bei großen Ereignisbursts werden überschüssige sichtbare Wurzeln schwach referenziert und in späteren Abschnitten nachgezogen, statt verworfen. Dies ist eine Abdeckungserweiterung, kein Beweis lückenloser Filterung im realen Client. Direkt gerenderte 3D-Texte, geschützte oder nicht zugängliche Texte, Texturen und Chat-Absenderidentitäten bleiben technische Grenzen; automatische Nachprüfungen können kurzzeitig sichtbare Originaltexte nicht ausschließen.

## Performance ab 0.6.0

- Spielwelt: nur vom Client gelieferte zugängliche Nameplates, keine Welt-/Einheiten-Suche. Ab 0.7.28 auf Nutzerwunsch reguläre Distanz-CVars mindestens 60 Yards anfordern, sofern unterstützt und nicht gesperrt; größere Werte beibehalten. Der Client kann den Wert begrenzen oder ohne tatsächlichen Reichweitengewinn akzeptieren. Keine Umgehung.
- Namensereignisse verarbeiten nach Möglichkeit nur die betroffene Plakette; Cast-Ereignisse fremder Einheiten lösen keine globalen Fähigkeitenscans aus. Sichtbare Quests, Inventar, Chat und Tooltips bleiben entfernungsunabhängig filterbar.
- Einmaliger synchroner Startscan (ab 0.7.0), zusätzliche sichtbare Hintergrund-Teilbäume in einer deduplizierten Queue (bis 256 aktive Wurzeln; zusätzliche Wurzeln schwach referenziert); bis 64 Arbeitselemente / 1 ms außerhalb des Kampfes, bis 16 / 0,5 ms im Kampf als Zielbudget, sofern debugprofilestop verfügbar ist. Einzelne API-Aufrufe und direkte Text-Hooks können das Budget überschreiten. Manuelle Scans und Regeländerungen sind bewusst nicht vollständig asynchron.
- Ergebnis-LRU-Cache ab 0.7.1 (maximal 2048 Einträge und 512 KiB Textnutzlast, zusätzlicher Lua-Tabellen-Overhead); vorbereitete Suchmuster, Invalidierung bei Regeländerungen, kein erneutes Ersetzen unveränderter Texte.
- Titel-Cache je aktiver Plakette/Unit/GUID, Invalidierung bei Namenswechsel, Recycling, Gildenänderung oder Weltwechsel; positive TTL 30 Sekunden, negative TTL 2 Sekunden bei verfügbaren Client-Zeitdaten. Unveränderte Titel werden nicht neu verankert oder geschrieben.
- Bestehende Namensplaketten-Einstellungen aus 0.5.3 bleiben erhalten, damit die im Client bestätigte Untertitel-Ausblendung nicht absichtlich zurückgenommen wird. Die Einstellungen selbst können weiterhin Renderkosten verursachen.
- `/wf perf` zeigt Cache-/Scan-Zähler; `/wf titles status` zeigt zusätzlich Tooltip-Abfragen und Cachetreffer. Keine echte FPS- oder CPU-Benchmarkmessung im Spiel durch simulierte CI-Tests. Bei Performancevergleich AddOn aus und Anzeigeoptionen angleichen.

## Grenzen

Wortfilter verändert ausschließlich die lokale Anzeige. Andere Spieler und der Server sehen weiterhin den ursprünglichen Text. Der Filter erreicht FontStrings, sofern ein kompatibler Hook möglich ist, und bestimmte Chatnachrichten über die AddOn-API. Er kann keine Texturen, Bilder, nicht zugängliche Interface-Elemente, geschützte Werte oder alle clientinternen Texte ersetzen. Das Verhalten hängt von der tatsächlichen Forever-Client-API ab. Bei Problemen zunächst /wf scan oder /reload ausprobieren.

Kein Dateisystem-Patch, keine DLL, keine Prozessinjektion und keine Anti-Cheat-Manipulation.

## Tests

Das Projekt enthält tests/smoke.lua und einen GitHub-Actions-Workflow. Der Test prüft Regeln, Hook-Logik, Regeln zur Laufzeit, An/Aus, Pattern-Captures, ungültige Muster, Chatfilter und Editor-Abläufe mit WoW-API-Mocks.

Auf einem System mit Lua 5.4:
    lua tests/smoke.lua

## Entwicklung

Quellcode und Fortschritt: https://github.com/elbannaadvisory/Wortfilter

- Wortfilter/: installierbares AddOn
- tests/: lokale Lua-Tests
- .github/workflows/: CI
- CHANGELOG.md: Änderungen nach Version

Änderungen bevorzugt auf einem Feature-Branch entwickeln und über Pull Requests nach main integrieren. Ohne ausdrückliche Freigabe keine Spieldateien verändern.

## Continuous Integration (CI)

Die GitHub-Actions-Pipeline **Test and package Wortfilter** läuft automatisch bei jedem Push und Pull Request sowie manuell über *Run workflow*.

1. **API / TOC contract**: `scripts/check_api_tests.py` erzwingt für jede öffentliche `WF.*`-Methode einen namentlich zugeordneten Test in `tests/regression.lua`; `scripts/build_zip.py` validiert die Manifest-Dateiliste.
2. **Lua 5.1 und 5.4**: Syntaxprüfung, bestehender Smoke-Test und 203 einzeln benannte Regressionstests. Die Tests laufen mit simulierten WoW-APIs, sodass Fehler über Testname und Stacktrace zuordenbar sind.
3. **ZIP**: Erst wenn alle Tests erfolgreich sind, entsteht das installierbare `Wortfilter-v<Version>.zip` (Version aus der .toc). Es enthält den Ordner `Wortfilter/` mit Manifest und allen Lua-Dateien. Das ZIP wird unter *Actions → Workflow-Lauf → Artifacts* hochgeladen.

Auch fehlgeschlagene Tests erzeugen, soweit die Suite ausgeführt wurde, JUnit-XML-Dateien als zusätzliche Actions-Artefakte (`wortfilter-test-results-lua-5.1` und `wortfilter-test-results-lua-5.4`).

Lokaler Testlauf (Lua 5.1 oder 5.4 erforderlich):

```sh
python3 scripts/check_api_tests.py
lua5.4 tests/smoke.lua
lua5.4 tests/regression.lua test-results.xml
python3 scripts/build_zip.py
```

Hinweis zur Abdeckung: Alle öffentlichen Lua-`WF.*`-Methoden besitzen benannte Tests. Interne lokale Funktionen und UI-/Event-Callbacks werden über Integrationspfade geprüft; das ist **keine** gemessene 100%-Statement- oder Branch-Coverage und kein Ersatz für einen Test im echten WoW-Client.


## Attacken, Zauber und Fähigkeiten (ab 0.3.0)

Wortfilter verwendet **dieselben gespeicherten Regeln** auch für sichtbare Zauber- und Fähigkeitentexte. Beispiel: `Gottesurteil` → `ottesurteil`, `Göttlicher Schlag` → `öttlicher Schlag`. Neue Regeln über `/wf` gelten auch dort.

Der neue Modul-Hook berücksichtigt Spell- und Aura-Tooltips über `TooltipDataProcessor.AddTooltipPostCall` sowie Textlabels im Zauberbuch, auf Aktionsleisten und Zauberbalken. Nachgeladene Fenster und Spell-/Actionbar-Ereignisse werden nachgeprüft, soweit die Client-API dies zulässt.

**Grenzen:** Es ist nur eine lokale Umbenennung der Anzeige, ohne Zauber-IDs, Makros, Casts oder Spielmechanik zu ändern. Geschützte Texte, als Bild gerenderte Namen oder nicht verfügbare FontStrings können weiterhin im Original erscheinen. Tests mit simulierten WoW-APIs ersetzen keinen Lauf im echten Forever-Client.
