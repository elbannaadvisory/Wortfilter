# Changelog

## 0.7.29 – CI-Nachtrag: exakt belegter Startup-Count-Vertrag

- Beide ursprünglichen Workflows: 200 Regressionen grün, historischer CVar-Zähler 6 statt 8 erwartet; alleinige Abweichung sind zwei zusätzliche Reichweitenprobes beim Start. Rohwerte und Ursachenanalyse dokumentiert.
- Exakter phasenspezifischer Vertrag (keine allgemeine Toleranz), drei zusätzliche Ereignisketten-Tests, Python-Negativtests. CPU-/Heap-Gates und produktive Lua-Dateien unverändert. Lokale isolierte Lua- und Artefakt-Nachauswertung bestanden; vollständige neue CI und Client-Abnahme offen.

## 0.7.29 – Zentrale Chat-Konfiguration (CP-010, CP-011, CP-015, CP-017, CP-021, CP-022, CP-024, CP-025)

- `/wf config` mit Allowlist, Soll/Ist, persistenten Anzeigeoptionen, Auto-Modus, Titel-/Async-/Master-Schaltern und Regelstatus/Reihenfolge. Keine beliebigen CVars oder veränderbaren Sicherheitsbudgets.
- 0.7.28 fehlgeschlagenen Unsupported-CVar-Test korrigiert (Zero-Return in tonumber). Vier neue Tests; keine weiteren Timer, keine gelockerten Gates, tatsächliche Client-Reichweite offen.

## 0.7.28 – Reguläre Nameplate-Reichweite und Loading-Containment (CP-010, CP-011, CP-015, CP-017, CP-021, CP-022, CP-024, CP-025)

- Nutzerfreigabe: unterstützte Nameplate-Distanz-CVars einmal außerhalb des Kampfes auf mindestens 60 Yards anfragen; keine Reduktion größerer Werte, keine Umgehung oder automatische Wiederholungen. `/wf titles range` liest Werte ohne Scan.
- 0.7.27 zwei Regressionen fehlgeschlagen; dokumentiert. Verifizierten Loading-Fallback testen und Doppelfehler abdecken, fehlgeschlagene Show-Aktivierung bis zum Containment nicht erneut aktivieren. Vier neue Tests, bestehende Performance-Gates unverändert, Client-Reichweite und Leistung offen.

## 0.7.27 – Allgemeiner neutraler Titel-Fallback (CP-007, CP-012, CP-016, CP-017, CP-021, CP-022, CP-024, CP-025, CP-011, CP-015)

- 0.7.26 beide CI-Workflows grün. Fester `text loading`-Platzhalter bei fehlender/ungültiger Quelle sowie aktuellen Berechnungs-/Publikationsfehlern eigener zugänglicher Titel. Auch unklar titellose NPCs können den Platzhalter zeigen.
- Keine synthetische Filterung/Cache-Einträge, keine neuen Timer, gleiche Label-Referenz und aktuelle Schutz-/Lifecycle-Prüfungen. Vier neue Tests inklusive wiederholter fehlender Quelle; bestehende Performance-Gates unverändert. Tatsächlicher Zusatzaufwand im Client und CI ausstehend.

## 0.7.26 – Client-B02 und robuste Sichtbarkeitsprüfung (CP-007, CP-011, CP-012, CP-015, CP-016, CP-024)

- 0.7.25 CI grün; vorläufige Client-Diagnose maschinenlesbar gesichert. Keine kontrollierte FPS-Messung.
- IsVisible-Rückgabewert und Vergleich in geschütztem Aufruf; nicht lesbare Sichtbarkeit separat zählen. Peak-Wurzel lokal bei neuem Peak diagnostizieren. Drei neue Regressionen; keine reduzierte Discovery oder geänderten Performance-Grenzen.

## 0.7.25 – Quality- und Show-Hotpath-Review (CP-005, CP-006, CP-007, CP-012, CP-016, CP-017, CP-021, CP-022, CP-024, CP-025, CP-036)

- 0.7.24 vollständig CI-grün. Bekannte einzelne FontString-Show-Posthooks direkt prüfen; keine Unterdrückung späterer nativer Änderungen oder Einschränkung der Erkennung.
- Teilweise fehlgeschlagene gemeinsame Hooks bei expliziter Registrierung wiederholen; separate geschützte Enumeration mit Fehlerzählern; robuste optionale Zeitmessung und Containment vor fehlbarem Label-Show.
- Fünf neue Regressionen, zusätzlicher gepaarter Show-Burst-Vergleich gegen 0.7.24, maschinenlesbarer Review und Roadmap. Alle bestehenden Gates unverändert; tatsächliche Spielabnahme offen.

## 0.7.24 – Neutraler Loading-Fallback (CP-007, CP-012, CP-016, CP-017, CP-022, CP-024, CP-025, CP-011, CP-015)

- 0.7.23 beide CI-Workflows grün, Nachweis archiviert.
- Bei fehlgeschlagener leerer Initialisierung einmal `text loading` setzen und exakt verifizieren; nur eigene zugängliche Labels. Gleiche Labelreferenz, einmal gewählte Pending-Repräsentation, unveränderte gefilterte Ergebnisfreigabe und Lifecycle-Containment.
- Loading-Fallback-Zähler, drei neue Regressionstests; Doppelfehler-Test weiterhin enthalten. Keine neuen Timer oder gelockerten Performance-Gates. Neue CI und reale Clientprüfung offen.

## 0.7.23 – Client-B01, robustere leere Titel und gezielte Diagnostik (CP-007, CP-011, CP-012, CP-015, CP-016, CP-017, CP-022, CP-024)

- Erste vorläufige Screenshot-Messwerte 0.7.22 maschinenlesbar dokumentiert; keine tatsächliche Dauer, Vergleichsbasis oder Freigabe unterstellt.
- Reguläres nil nur für leere eigene Label-Rücklesung akzeptieren; nichtleere Ausgabe weiterhin exakt prüfen. Eigene Labelreferenz vor fehlbarer Initialisierung speichern, damit Fehler keine wiederholte Labelallokation auslösen. Keine fremden UI-Eingriffe.
- Peak-Ursprung/Objektzahl und begrenzte Fehlerklassen, Titel-Fehlerphase ohne erneute Titel-Erkennung, vier weitere Regressionstests. Keine Eventunterdrückung oder gelockerten Gates; CI und Client-Abnahme offen.

## 0.7.22 – Stabile Typinformation und allokationsarme Live-Prüfungen (CP-016, CP-036, CP-040, CP-041, CP-042)

- 0.7.21 CI grün, aber keine durchgängige CPU-Beschleunigung trotz weniger Typabfragen; Rohwerte archiviert.
- Wiederverwendung bestätigter Typinformation auch für Nicht-Textobjekte in vorhandener schwacher Registry. Unbekannte Typen weiter abfragen, Container weiter enumerieren. Wiederverwendbare pcall-Körper für aktuelle Schutz-/Sichtbarkeitsprüfung. Drei neue Regressionen.
- Zusätzlicher direkter Vergleich gegen 0.7.21, bisheriger 0.7.20-Vergleich mit stärkerem Zähler-Gate; keine gelockerten Ressourcen-Gates. Keine Abschaltung der Erkennung oder neue Timer. CI/Client-Abnahme offen.

## 0.7.21 – Begrenzte produktive Objektidentitätsoptimierung und adaptive Prototyp-Slices (CP-036, CP-037, CP-038, CP-040, CP-041, CP-042)

- 0.7.20 CI grün; dynamische Inventarevidenz archiviert. Stabile positive FontString-Typinformation in bestehender schwacher Registry wiederverwenden. Keine Änderung der Schutzprüfung, Vollerkennung oder Timerintervalle.
- CI-only alternierende adaptive Dirty-/Discovery-Slices und vier Regressionen; direkter Runtime-Vergleich gegen 0.7.20 mit Typabfrage-, Abdeckungs-, CPU-/Peak-/Heap-Gates. Keine Abschwächung vorheriger Gates. Vollständige Inventarentscheidung und Client-Abnahme offen.

## 0.7.20 – Objektidentität und dynamische Inventarprototypen (CP-034, CP-035, CP-036, CP-037, CP-038, CP-039, CP-040, CP-041, CP-042)

- 0.7.19 vollständig CI-grün; kompakter Index für weitere Evaluation ausgewählt, Vollgraph wegen Speicherbedarf nicht produktiv vorgesehen.
- Test-only stabile Referenzschlüssel, Generation/optionale UnitGUID/Revision, schwache Dirty-Hinweise, direkte beobachtete Prüfung und begrenzte Nachprüfschritte. Fünf zusätzliche Regressionstests und dynamischer Lifecycle-Lastvergleich.
- Keine produktive Integration oder Gate-Abschwächung; adaptive Scheduler-/Abdeckungsentscheidung und Client-Abnahme ausstehend.

## 0.7.19 – Dynamische UI-Inventar-Prototypen (CP-034, CP-035, CP-036, CP-039, CP-041; Planung CP-037, CP-038, CP-040, CP-042)

- Vollgraph und kompakter schwacher Textindex ausschließlich in CI. Aktuelle Zugriffs-/Sichtbarkeits-/Zugehörigkeitsprüfungen, Reparent/Rebuild und GC-Tests; keine neuen Runtime-Hooks.
- Drei Lastfälle bis 40.000 UI-Objekte, Aufbau-/Scan-CPU, Heap, API-Aufrufzahlen und Ausgabegleichheit. Bestehende Gates bleiben. Keine produktive Aktivierung oder gemessene Verbesserung behauptet.
- Roadmap CP-034 bis CP-042; 0.7.18 bleibt fixierter Spieltestkandidat.

## 0.7.18 – Engine-Auswahl, Runtime-Abhängigkeiten und direkter Versionsvergleich (CP-029, CP-030, CP-031, CP-032, CP-033)

- 0.7.17 vollständig CI-grün; Engine-Mediane, Baseline-/Async-Nachweise und Artefakt-IDs archiviert. Bestehende Hybrid-Engine ausgewählt, keine externe Bibliothek und keine produktive Engine-Änderung.
- Runtime-Manifest-/Loader-Gate und maschinenlesbarer Abhängigkeitsaudit. Keine Lizenzfreigabe für abgelehnte externe Kandidaten.
- 100-Regeln-Paritätstest und zusätzlicher gepaarter 25-Lastfall-Vergleich gegen erfolgreichen 0.7.17-Commit, mit unveränderten bisherigen Gates. Neue CI und Client-Abnahme ausstehend.

## 0.7.17 – DFA, native Tabellenersetzung und vergleichbare Cache-Varianten (CP-029, CP-030, CP-031; Nachweise CP-021, CP-024, CP-025, CP-026, CP-027, CP-028)

- 0.7.16 vollständig CI-grün; Baseline-/Async-Berichte und Engine-Mediane archiviert. Produktive Engine beibehalten, Trie/Aho nicht ausgewählt.
- Begrenzter DFA-Dispatcher und endliche native gsub-Tabellenersetzung; 256 Case-Varianten, Ketten/Überlappungen; native Fallbacks unverändert.
- Zwei zusätzliche CI-only Kandidaten innerhalb derselben Cache-Pipeline; keine Runtime-Aktivierung oder externe Bibliothek. Roadmap und bestehende Gates unverändert abgesichert.

## 0.7.16 – CI-Reparatur und Pattern-Engine-Prototypen (CP-021, CP-024, CP-025, CP-026, CP-027, CP-028; Planung CP-029, CP-030, CP-031, CP-032, CP-033)

- 0.7.15 fehlgeschlagene Recycling-/Schutzregression archiviert und mit garantiert kaltem zweiten Titel repariert; Schutzassertionen erhalten. Veto nach nativer Lookup-Rückkehr vor GUID-Zugriff ergänzt.
- CI-only Vergleich native Referenz, Literal-Guard, Trie, Aho-Corasick und produktive Engine; 18/50/100 Regeln und drei Wiederverwendungsprofile. Ausgabegleichheit verpflichtend, CPU-/Heap-Daten diagnostisch; keine neue Produktionsengine oder externe Abhängigkeit.
- Roadmap CP-026 bis CP-033, bisherige Performance-Gates unverändert. CI und Spielabnahme ausstehend.

## 0.7.15 – Native Lookup-Kosten senken (CP-021, CP-024, CP-025; Nachweise CP-017, CP-022)

- 0.7.14 beide CI-Läufe grün, einschließlich Empty-Until-Ready und vier Async-Lastfällen; Messberichte archiviert. CPU-Mehrkosten gegenüber vorherigem Cold-Burst dokumentiert.
- Lokale Vorprüfung und einmalige autoritative native Zuordnungs-/GUID-Prüfung nach Berechnung, Auftrags-/Quellen-Veto. Redundante Anchor-/IsShown-Prüfungen entfernt. Leere Initialanzeige und Lifecycle-Schutz unverändert.
- Drei zusätzliche Tests, deterministisches Native-Lookup-Gate. Alle bisherigen CPU-/Heap-/Anzeige-Gates bleiben erhalten; echte Client-Abnahme offen.

## 0.7.14 – Empty-Until-Ready (CP-017, CP-022, CP-024, CP-025)

- 0.7.13 vollständig CI-grün einschließlich Async-A/B; Messberichte archiviert.
- Eigene Titel leer initialisieren, im gesunden Pending-Pfad sichtbar lassen und validierten Text ohne zusätzliche Sichtbarkeitswechsel veröffentlichen. Lifecycle-Hide und außergewöhnliche Fehlerbegrenzung bleiben.
- Zwei zusätzliche Regressionstests, Cold-/Warm-Burst-Vergleich und deterministische Hide-/Show-/Textwrite-Gates. Keine Abschwächung der CPU-/Heap-Grenzen, keine native oder fremde UI-Änderung. Erneute Verifikation erforderlich.

## 0.7.13 – Kontrollierte Oberflächen und Async-A/B (CP-022, CP-024, CP-025; Nachweise CP-019, CP-020)

- 0.7.12 vollständig CI-grün; Vergleichsberichte archiviert.
- Oberflächenaudit, eigene wartende Titel ausblenden/leeren und tatsächlichen Text vor Freigabe prüfen; fehlgeschlagene Ausblendung blockiert neue Freigabe. Fremde UI und Editor unverändert.
- Sync/Async-Vergleichsmodus, fünf Regressionstests und drei gepaarte 96-Titel-Burst-Messungen pro Kampfmodus in Lua 5.1/5.4. Bestehende Gates unverändert; echte Spielabnahme offen.

## 0.7.12 – Gemeinsamer Scheduler und Zielpriorität (CP-019, CP-020; Nachweise CP-017, CP-018, CP-021, CP-023; Renderergrenze CP-022, CP-025)

- 0.7.11 vollständig CI-grün; Vergleichsberichte archiviert.
- Ein kooperativer Timer für Hintergrundscan und eigene Titel mit gemeinsamem Zeit-/Schrittbudget und fairer Alternation. O(1)-Abbruch lebender Titelaufträge; Zielpriorität mit fairer Normal-FIFO.
- Vier neue Tests für gemeinsame Budgets, Ein-Schritt-Fairness, Abbruchkapazität und Zielpriorität. Native Renderergrenzen dokumentiert; keine fremden UI- oder Clientänderungen.

## 0.7.11 – Kontrollierte asynchrone Titelanzeige (CP-016, CP-017, CP-018, CP-021, CP-023; Roadmap CP-019/020/022/024/025)

- 0.7.10 beide CI-Läufe vollständig grün; vollständige Vergleichsberichte archiviert.
- Owned-title-only: sofortiger validierter Cachetreffer oder unsichtbare, begrenzte kooperative Queue. Quelle, Unit, Revision und Schutzstatus vor Freigabe prüfen; Lifecycle-Abbruch und synchroner gefilterter Fallback.
- Fehlerhafte Filterberechnungen nicht als validierte Cacheergebnisse speichern. Fremde UI und native Renderer nicht verändern. Erste Mock-Tests; gemeinsame Framebudgets, weitere Oberflächen und echte Spielabnahme offen.

## 0.7.10 – Druckabhängige Cache-Aufnahme (CP-016, CP-004, CP-014)

- 0.7.9: drei CPU-Gates weiterhin rot, Funktions-/Aufrufzahl-/Heap-Gates grün. Unveränderte Rohberichte mit Stufenprofilen gesichert.
- Begrenzter zweigenerationiger Schlüsselverlauf für günstig erneut berechenbare ASCII-Standardtexte bei Cache-Druck; wiederkehrende Texte erhalten normale LRU-Aufnahme, komplexe oder lange Eingaben bleiben beim bisherigen Verhalten. Synchroner Filterpfad unverändert.
- Zwei zusätzliche Regressionstests und Arbeitsmengenwechsel-Lastfall. Alle bisherigen Gates beibehalten; Client-Abnahme bleibt blockiert.

## 0.7.9 – Wiederverwendung unveränderlicher Wörter und Hot-Path-Diagnose (CP-016, CP-004, CP-014)

- 0.7.8: funktionale, deterministische und Heap-Gates bestanden; drei CPU-Gates weiterhin rot. Rohberichte gesichert.
- Begrenzter Wortcache für ASCII-Eingaben und exakt bekannte Standard-Muster/Ersetzungs-Paare; ursprüngliche Trennzeichen und sequenzielle Semantik bleiben erhalten. Alle übrigen Eingaben/Regeln nutzen die bestehende Engine.
- Zwei zusätzliche Regressionstests; getrennte instrumentierte Benchmark-Diagnose der Replace-Hilfsfunktionen, keine Laufzeitkosten im AddOn. Keine Lockerung der Gates oder Freigabe ohne Evidenz.

## 0.7.8 – Präfixbasierte Regelwahl und Cache-Hot-Path (CP-016, CP-004, CP-014)

- 0.7.7: alle funktionalen, deterministischen und Heap-Gates bestanden; drei CPU-Gates in beiden Lua-Versionen fehlgeschlagen. Vollständige Messberichte gespeichert.
- ASCII-Präfixindex für exakt bekannte Regelpläne, sequenzielle Auswertung und Rückfall auf allgemeine Engine bei unbekannten Mustern oder Nicht-ASCII-Zwischentext. Cachetreffer vor numerischer Vorprüfung, direkte Wiederverwendung des verdrängten Slots.
- Zwei zusätzliche Regressionstests und Hot-Cache-Workload; keine Lockerung bestehender Ressourcen-Gates, keine Änderung der Anzeigewege oder Regeln.

## 0.7.7 – CPU-/Heap-Regressionen nach grüner CI bearbeiten (CP-016, CP-004, CP-014, CP-011, CP-015)

- 0.7.6: beide CI-Läufe grün, aber reale Mock-Berichte zeigen erhebliche CPU-/Heap-Mehrkosten in Cache-Workloads. Messdaten dauerhaft gesichert; neuer CP-016 vor Release verpflichtend.
- Kompakte LRU-Slotarrays statt Knotentabellen; wiederverwendete Slots, unveränderte Kapazitätsgrenzen. Sichere notwendige ASCII-Teilzeichenketten für exakt bekannte Standardmuster auf aktuellem Zwischentext; unbekannte Regeln unverändert.
- Zwei zusätzliche Regressionstests. Drei gepaarte Benchmarkläufe mit Median und vorläufigen CPU-/Heap-Tripwires, deterministische Gates unverändert. Spielabnahme weiterhin blockiert.

## 0.7.6 – Performance-Gate nachschärfen und Client-Abnahme vorbereiten (CP-004, CP-014, CP-011, CP-015)

- 0.7.5-Regressionstests erfolgreich; Vergleichsbenchmark scheiterte auf Lua 5.1/5.4 an gleicher globaler gsub-Aufrufzahl beim Cache-Churn. Keine Freigabe auf Basis dieses Laufs.
- Keine gsub-Zeichenkettenkopie mehr in der heuristischen Musterklassifikation. Ursprüngliches striktes Cache-Gate beibehalten, zusätzlichen 64-Hot-Entry-Lastfall und Nichtverschlechterungsprüfungen ergänzt. Zwei neue Regressionstests.
- Client-A/B-Abnahmeplan und leere maschinenlesbare Messvorlage; CP-011/015 bleiben blockiert bis echte Evidenz vorliegt. Keine Änderungen an Anzeigeoptionen, persönlichen Regeln oder synchronen Filterwegen.

## 0.7.5 – Regelkomplexität und Vergleichsbenchmark (CP-004, CP-014)

- Sichere Literal-/Pflichtzeichen-Vorprüfungen für eindeutig nicht passende Regeln, sequenzielle Auswertung unverändert. Heuristische Musterdiagnostik, Fehlerzähler; keine neuen Einschränkungen für gespeicherte Regeln.
- Drei zusätzliche Referenz-/Kompatibilitäts-Regressionstests. Komplexe nicht präemptive Lua-Aufrufe bleiben ein dokumentiertes CPU-Risiko.
- Reproduzierbare Vergleichsworkloads gegen den gepinnten 0.7.0-Commit in Lua 5.1/5.4; JSON-Berichte und deterministische Aufrufzahl-Gates vor ZIP-Erstellung. CPU-/Heap-Beobachtungen sind keine Client-FPS-Messung.

## 0.7.4 – Adaptive Hintergrundverarbeitung und Speicher (CP-012, CP-013)

- Faire O(1)-FIFO/Round-Robin-Verarbeitung, schwacher geordneter Überlauf, lazy Scan-Stacks und schwache Besuchsmengen; geschlossene Wurzeln vor weiterer Arbeit abbrechen.
- Im Kampf kleineres Hintergrundbudget (16 Schritte / 0,5 ms Ziel), sonst 64 / 1 ms; Überlaufverwaltung in derselben Messung. Keine Verzögerung synchroner Filterwege.
- Temporäre Tabellen bei Cast-Prüfung entfernt; fünf neue Last-/Lebenszyklustests, zusätzliche lokale Diagnosezähler. Reale CPU-/Speicher- und FPS-Messung bleibt offen.

## 0.7.3 – Nameplate-, Titel- und CVar-Optimierung (CP-008, CP-009, CP-010)

- Gemeinsamer schwacher bidirektionaler Nameplate-Index; gezielte Ereignisse, aktuelle Schutzprüfung, Recycling-/Entfernungsinvalidierung und Liste nur bei fehlender/fehlerhafter Lookup-API.
- Cast-Start blendet eigenen vorhandenen Titel ohne Tooltip-/CVar-Abfrage aus; Cast-Ende nutzt Index und Titelcache; unveränderte Titel nicht erneut schreiben.
- Relevante Nameplate-CVars synchron aktualisieren; fremde CVar-Ereignisse ohne Vollscan, explizite Statusprüfungen lesen die Einstellung frisch.
- Sieben neue Regressionstests, u. a. 1000 Cast-Zyklen und 1000 irrelevante CVar-Ereignisse. Keine Änderung der Anzeigeoptionen oder Regeln.

## 0.7.2 – Zentrale synchrone Anzeigeverarbeitung (CP-005, CP-006, CP-007)

- Ein zentraler OnShow-Handler je Frame; Ability- und Surface-Module registrieren gemeinsam, einschließlich externer Namensfelder.
- Objektbezogener Regelstand und zuletzt erfolgreich berechnetes Ergebnis; unveränderte Texte vermeiden erneute Regelberechnung, auch nach LRU-Verdrängung.
- Mehrere sichtbare Wurzeln in einem gemeinsamen synchronen Durchlauf; doppelte Nachfahren nur einmal besuchen. Keine zeitbasierte Deduplizierung unabhängiger Aktualisierungen.
- Aktuelle Schutzprüfung vor notwendigen Schreibzugriffen; keine Timer für Sichtbarkeitsereignisse. Fünf zusätzliche Regressionstests.

## 0.7.1 – Performance-Grundlagen (CP-001, CP-002, CP-003)

- Maschinenlesbare Next-Steps-Roadmap mit allen 13 Architektur-Befunden und CP-Abhängigkeiten; CI-Strukturprüfung.
- Begrenzter LRU-Cache statt Komplettleerung bei Kapazitätsdruck.
- Konservative numerische Schnellprüfung, nur wenn alle aktiven Regeln nachweislich Buchstaben benötigen; beliebige unbekannte Muster nutzen den vollständigen Filter.
- Fünf zusätzliche Regressionstests; Anzeigewege, Titelmodul und SavedVariables unverändert. Zielversion 0.8.0 erst nach Abschluss weiterer CPs.

## 0.7.0 – Sichtbarkeitskritische Sofortfilterung

- Sichtbare Teilbäume synchron bei Show/SetShown und verfügbaren OnShow-Handlern filtern; kein Timer in diesen Pfaden.
- Namensplaketten, Namensupdates, Quest-/UI-Ereignisse, aktive Castbars und rekonstruierte Titel im selben Ereignis verarbeiten; Startscan und Regeländerungen unmittelbar.
- Begrenzte Nachprüfung nur als Fallback, Cache und natürliche Sichtgrenze beibehalten; keine Garantie für native Rendererpfade oder geschützte Daten.
- Sechs zusätzliche Regressionstests mit absichtlich nicht ausgeführten Timern; neue Sofortprüfungszähler. Persönliche Regeln und Anzeigeoptionen unverändert.

## 0.6.1 – Sichtbarkeit statt Entfernung

- Zusätzliche sichere Show/SetShown-Posthooks für erreichbare UI-Methodentabellen; neu eingeblendete Oberflächen gezielt einplanen.
- Alle fünf Sekunden bei freier Queue eine begrenzte sichtbare Nachprüfung; große Hintergrundscans nicht mehr nach 20.000 Objekten abschneiden. Bei Queue-Überlauf schwach referenzierte Wurzeln nachziehen.
- Keine feste Entfernungsgrenze und keine Reichweitenerhöhung; alle erreichbaren sichtbaren Namensplaketten berücksichtigen. Keine Änderungen an Standardregeln, Titelmodul oder SavedVariables.
- Fünf zusätzliche Regressionstests und Diagnosezähler. Reale Abdeckung/FPS weiterhin im Client zu prüfen.

## 0.6.0 – Sichtbereich und Performance

- Begrenzter Textcache und vorbereitete Muster; Regeländerungen invalidieren Cache, persönliche Regeln unverändert.
- Einmaliger Startscan und sichtbare, deduplizierte Scan-Queue mit 64 Arbeitselementen und angestrebtem 1-ms-Zeitbudget je Abschnitt.
- Namensereignisse scannen gezielt die betroffene Plakette; keine globalen Fähigkeitenscans bei fremden Zaubern; Ereignisse bündeln.
- Titelabfragen pro Plakette zwischenspeichern, Lebenszyklus-Invalidierung, unveränderte Titel nicht erneut schreiben; native Namensanzeige-Einstellungen unverändert.
- Sechs zusätzliche Last-/Regressionstests, lokale Performance-Zähler; realer FPS-Vergleich ausstehend.

## 0.5.3 – Fix für fehlende Namensmodus-Einstellung

- Reproduzierter Fehler aus realer 0.5.2-Diagnose: unbekannte `nameplateShowOnlyNames`-CVar verursachte vor jeder Plakettenabfrage einen Abbruch. Fehlende CVar blockiert nicht länger.
- Modernen und älteren CVar-Zugriff sowie numerische/boolesche Rückgaben unterstützen; verfügbare Daueranzeige und freundliche NPC-Plaketten automatisch einrichten.
- Diagnose zählt tatsächlich gelieferte Plaketten, zugängliche Frames, Unit-Tokens und Titel unabhängig vom Darstellungsmodus; API-Fehler unterscheidbar.
- Vier Regressionstests; persönliche Daten und 18 Standardregeln unverändert. Native Renderergrenzen bleiben bestehen.

## 0.5.2 – Automatischer Start aller Standardfunktionen

- Fehlende Standardregeln werden bei älteren nichtleeren Listen einmalig ergänzt; neue Identitäten werden bei späteren Updates automatisch hinzugefügt. Bestehende Regeln, Reihenfolge, Schalter und katalogisierte Löschungen bleiben erhalten.
- Unterstützte Client-Optionen für freundliche/feindliche Nameplates und Lebensbalken automatisch einmal pro aktivem Start außerhalb des Kampfes einrichten; kein erzwungenes Umschalten bei CVAR_UPDATE.
- Titelanzeige aktiv ab Start, sofern nicht ausdrücklich deaktiviert; keine Chatbefehle zur normalen Nutzung erforderlich. Native Renderergrenzen bleiben bestehen.
- Vier zusätzliche Regressionstests; bestehende Tests an die automatische Migration angepasst.

## 0.5.1 – Englische Standardregeln

- Zehn neue englische Regeln für God, Divine/Divinity, Deity, Holy/Holiness, Sacred, Bless, Pray, Undead und Soul; alle Schreibvarianten und Teilwörter.
- 18 Standardregeln insgesamt, deutsche Regeln und vorhandene persönliche Daten unverändert.
- Explizites `/wf defaults add` ergänzt fehlende Standards anhand Muster/Modus, ohne eigene Regeln zu überschreiben oder umzuschichten; keine Teiländerung bei Kapazitätsgrenze.
- Drei zusätzliche Regressionstests, zweisprachige Vorschau und Dokumentation.

## 0.5.0 – Eigene gefilterte Untertitelanzeige

- Eigenständig implementiertes Titelmodul für zugängliche Nameplates: NPC-Titel aus Tooltip-Daten, Gildenname aus GetGuildInfo, gefilterte eigene Textzeile.
- Optionaler, expliziter Befehl für Lebensbalkenmodus und Statusdiagnose; kein automatisches Umstellen der Spieleinstellungen.
- Untertitel bei Recycling, Casting, fehlenden/geschützten Daten oder ausgeschaltetem Filter ausblenden; keine nativen Rendereränderungen.
- Sechs zusätzliche Regressionstests, acht Standardregeln und persönliche SavedVariables unverändert.

## 0.4.2 – Untot und Seel

- Zwei zusätzliche aktive Standardregeln für Untot → Untüt und Seel → Meel, unabhängig von Groß-/Kleinschreibung, auch in Wortzusammensetzungen.
- Acht Standardregeln insgesamt. Persönliche Listen bleiben unverändert; Übernahme aller Standards per bewusstem Reset.
- Zwei zusätzliche Regressionstests einschließlich aller Schreibvarianten und Upgrade-Schutz.

## 0.4.1 – Untertitel auf Namensplaketten

- Äußere Nameplate-Frames zusätzlich zu UnitFrame scannen; getrennte zugängliche Titel-/Untertitel-FontStrings berücksichtigen.
- Nameplates bei UNIT_NAME_UPDATE sowie weiteren Einheitenereignissen erneut prüfen.
- Optionale Titel-Posthooks nur bei verfügbarer Client-Methode; keine Änderung geschützter oder nativer 3D-Texte.
- Drei Regressionstests für separate und kombinierte Untertitel, spitze Klammern und Wiederherstellung; persönliche Regeln unverändert.

## 0.4.0 – Erweiterte Namens- und Textoberflächen

- Neues Display-Modul für zugängliche Nameplates, Einheitenrahmen, NPC-Dialoge, Quests, Händler, Karten und weitere dynamische Anzeigen.
- Gezielte Event-Scans und Namens-Posthooks, ohne UnitName/Spielmechanik/CVars zu überschreiben.
- Mehr Tooltip-Typen, direkte FontString-Scans und robustere Behandlung wiederverwendeter Textregionen.
- Verbotene Regionen und geschützte Frame-Ancestry im Kampf werden übersprungen.
- Acht neue Regressionstests; persönliche Regeln und Datenbankidentität unverändert.
- Abdeckungsmatrix mit Grenzen für native 3D-Namen, geschützte Texte und Absenderidentitäten; realer Client-Test ausstehend.

## 0.3.3 – Drei zusätzliche Standardregeln

- `[Hh]eilig` → `Teilig`, `[Ss]egen` → `Wegen`, `[Gg]ebet` → `Debet` exakt gemäß Anwender-Screenshot.
- Sechs aktive Standardregeln bei Erstinstallation oder bewusstem Zurücksetzen; gespeicherte Listen bleiben unangetastet.
- Vorschau und Statusmeldung aktualisiert; Smoke- und Regressionstests angepasst, zwei neue Fälle hinzugefügt.

## 0.3.2 – Persönliche Regeln bei Versionsupdates schützen

- Vorhandene SavedVariables bleiben unabhängig von AddOn-Version und Standardregeln maßgeblich. Gültige bestehende Regelobjekte und ihre Reihenfolge werden nicht neu aufgebaut.
- Bewusst leere Listen, bearbeitete Standards, deaktivierte Regeln, globale Aktivierung und eigene Wörter bleiben erhalten.
- Paketprüfung schützt den persistenten Datenbanknamen WortfilterDB; ZIP enthält ausschließlich AddOn-Programmdateien.
- Vier zusätzliche Regressionstests für ältere Daten, geänderte Standardwerte, UI-Regeln nach Neustart und volle Regellisten.
- Anleitung für Updates ohne Datenverlust und manuelles Backup ergänzt.

## 0.3.1 – Client-Kompatibilität

- Manifest für Interface 16001 und 16002; Versionsangaben synchronisiert.
- Geschützte bzw. nicht lesbare Textwerte werden nicht verarbeitet oder mit alten Cache-Werten überschrieben.
- Tooltip-Registrierung wird bei später verfügbarer API erneut versucht, ohne erfolgreiche Registrierungen zu duplizieren.
- Optionale Fähigkeitsevents dürfen fehlen, ohne das Modul abzubrechen.
- Vier neue Regressionstests; bestehende Regeln und SavedVariables bleiben unverändert.
- 0.3.0 wurde vom Anwender im Spiel erfolgreich getestet; 0.3.1 und PTR 1.60.2 benötigen einen erneuten Client-Test.

## 0.3.0 – Attacken- und Zaubertexte (Feature-Branch)

- Das Regel-Editor-Fenster zeigt als oberste Titelzeile exakt „Jemand könnte sagen “; zusätzlicher UI-Regressionstest.

- Moderne TooltipDataProcessor.AddTooltipPostCall-Hooks für Zauber, Auren und unterstützte Tooltip-Typen.
- Sichtbare Inhalte von Zauberbuch, Aktionsleisten, Pet-Leisten und Zauberbalken werden über die bestehenden Regeln gefiltert.
- Wiederverwendete Tooltip-Zeilen erkennen neue Originaltexte.
- Keine Änderung an Zauber-IDs, Makros, Casting oder Serverdaten.
- Acht neue getrennte Regressionstests. Prüfung im echten Client steht noch aus.


## 0.2.0 – 2026-11-18

- Projekt und AddOn von OttFilter in **Wortfilter** umbenannt.
- Ingame-Regel-Editor (/wf, /wort, /wortfilter) mit Anlegen, Bearbeiten, Löschen, Aktivieren und Sortieren.
- Wörtliche Suche und Lua-Pattern-Modus inklusive Capture-Ersetzungen.
- Live-Vorschau, Validierung, Default-Wiederherstellung und persistente SavedVariables.
- UI-Hooks merken ursprüngliche Texte und können bei Regeländerungen neu filtern.
- Weiterhin lokales FontString-/Chat-Filtering ohne Dateipatches.
- Standalone-Smoke-Tests und GitHub-Actions-Workflow hinzugefügt.

## 0.1.0 – 2026-11-18

- Ursprünglicher OttFilter mit den fest definierten Gott-/Gött-Regeln.
