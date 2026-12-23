# CP-011 / CP-015 – Client-Abnahme vor 0.8.0

Status: **BLOCKED – erste vorläufige Client-Beobachtung B01 liegt vor, kontrollierte Abnahme fehlt**. Technischer Testkandidat 0.7.22, Commit 2f2942fc7849bbe9d15a486202b88503dd4f33a8. [Installierbares Actions-Artefakt](https://github.com/elbannaadvisory/Wortfilter/actions/runs/51220285251/artifacts/17615927589), [CI-Nachweise](performance-evidence-0.7.22-lifecycle.json), [vorbefüllter Client-Nachweis](client-acceptance-0.7.22.json). CP-042 ist automatisiert verifiziert; alle sieben Runtime-Git-Blobs stimmen mit dem bisherigen 0.7.22-Kandidaten überein. Wer die frühere 0.7.22 bereits installiert hat, kann den Test mit dieser identischen Laufzeit durchführen und die tatsächliche Artefakt-Herkunft dokumentieren. Der optionale direkte Inventarvergleich kann 0.7.18 als Referenz nutzen. Eine erfolgreiche CI mit simulierten APIs ersetzt diese Abnahme nicht. Keine Änderung der Anzeigeoptionen durch dieses Arbeitspaket.

## Kurzer erster Funktionstest (noch keine formelle Abnahme)

- Spiel schließen, vorhandenen AddOns/Wortfilter-Ordner sichern und vollständig durch den inneren Wortfilter-Ordner des CI-ZIP ersetzen. WTF/SavedVariables nicht löschen. Version 0.7.22 im Spiel prüfen.
- Vor der Messung einmal `/wf titles async` setzen. Bei normalen NPCs, Zielwechseln, Casts und neuen Fenstern prüfen: persönliche Regeln erhalten, keine ungefilterten neuen eigenen Titel, keine veralteten Titel nach Recycling, korrekte Position/Größe des leeren bzw. gefüllten Labels.
- Bei auffälligen FPS oder Layoutproblemen dieselbe Situation mit `/wf titles sync` nachstellen; danach Async-Modus wiederherstellen. `/wf perf` und `/wf titles status` erst nach der Messung aufrufen.
- Beobachtungen, Client-Build und ggf. Screenshots oder Video notieren. Dieser Kurztest ersetzt nicht die Messreihen unten.

## B01-Nachprüfung

[Erste Client-Beobachtung](client-observation-0.7.22-B01.json) aus Screenshots, ohne unverifizierte Dauer oder kausale Zuordnung. Vor Vergleich A/B auf derselben Version tatsächliche Wandzeit, Summe der OnUpdate-Intervalle, Framezahl, Median-FPS, mittlere FPS, p95/p99 und Maximum erfassen. Bei 2001 Frames, p99 34 ms und Ziel 120 s muss die Dauer bzw. die Verteilung der übrigen Frames überprüft werden. Sitzungszähler vor und nach Messung getrennt sichern. Keine Statusabfragen während Messung. 0.7.23 ist ein neuer CI-Kandidat, noch nicht installiert/freigegeben; nach CI separat auf Titel-NPC prüfen (`/wf titles diag`, `/wf perf detail`). Keine Vergleiche unterschiedlicher Versionen als reinen AddOn-A/B werten.

## Kontrollierter Vergleich

1. WoW vollständig schließen, persönliche SavedVariables sichern; nicht löschen. Installierbare ZIP-Version, Commit, Client-Build, Hardware, Grafikoptionen, Auflösung, FPS-Limit/VSync, andere AddOns und die bisherigen fünf Nameplate-Einstellungen sowie `nameplateMaxDistance` und `nameplatePlayerMaxDistance` protokollieren.
2. Gleichen Charakter, Ort, Blickrichtung, Route und möglichst vergleichbare Spieler-/Monsterzahl verwenden. Warm-up mindestens 30 s; anschließend mindestens 120 s messen. Je Szenario und Konfiguration drei Wiederholungen in alternierender Reihenfolge durchführen. Abweichungen (z. B. Raid-Teilnehmerzahl) dokumentieren.
3. Konfiguration A: Wortfilter vollständig deaktiviert und UI neu geladen. Nicht nur /wf off verwenden; persistente Nameplate-CVars und sonstige Grafikoptionen müssen für A und B gleich sein.
4. Konfiguration B: getestete Kandidatenversion, Wortfilter vollständig aktiv, identische Anzeigeoptionen und aktive Regeln. Kein manuelles /wf scan während Messung. Am Ende /wf perf und /wf titles status als separate Diagnose sichern, weil die Statusabfrage selbst Arbeit auslösen kann.
5. Konfiguration C: optionaler separater Anzeigeoptionen-Vergleich (Wortfilter aktiv; dokumentierte abweichende Nameplate-Optionen, nur über reguläre Client-Einstellungen außerhalb des Kampfes). Nicht mit dem AddOn-only-A/B vermischen. Die automatische Konfiguration kann Einstellungen beim Laden ändern, daher effektive Werte nach dem Laden prüfen. Keine Option dauerhaft übernehmen, wenn Untertitel-Ausblendung oder sichtbare Abdeckung beeinträchtigt werden. Nachher Ausgangsoptionen wiederherstellen.

6. Konfiguration D: Wortfilter aktiv, `/wf titles sync`, exakt dieselben effektiven Nameplate-CVars, Regeln und Grafikoptionen wie B (B ausdrücklich `/wf titles async`). D/B separat alternierend messen; Modewechsel und Warm-up außerhalb der Messzeit. Die Unterschiede betreffen die eigenen Untertitel, nicht sämtliche fremden Textflächen. Anschließend den ursprünglichen Modus wiederherstellen. Für C die tatsächlich wirksamen Einstellungen prüfen; falls keine sinnvolle abweichende Einstellung vergleichbar ist, Grund dokumentieren und CP-011 offen lassen.

7. Konfiguration E: optional 0.7.18 als direkte Inventar-Referenz zu B (0.7.22). Beide AddOns vollständig ersetzen bei geschlossenem Spiel; SavedVariables erhalten, gleiche Regeln und effektive CVars, identische Async-Einstellung und Messbedingungen. Beim Erstscan und wiederholten Öffnen/Schließen von UI-Fenstern, neuen Texten und verschobenen/wiederverwendeten Anzeigeobjekten auf Unterschiede achten. Kein Mischbetrieb beider Versionen.

## Szenarien

- Ruhiger Ort / einzelne NPCs: Monstername, Nameplate, Untertitel, Ziel, Tooltip.
- Belebte Stadt: Spieler/NPCs, Chat, Inventar, Karte, Questfenster, neue UI-Fenster.
- Kampf / Raid: viele Einheiten, Castbars, rasches Recycling, Schadenszahlen, Cooldowns, geschützte UI.
- Persönliche Regeln und 18 Standardregeln: deutsche/englische Ersetzungen, komplexe Regeln, Regeländerung und Reload. Keine Löschung persönlicher Regeln.

## Messung und Bewertung

Ein externes kompatibles FPS-/Frametime-Messwerkzeug oder die vorhandene Client-Diagnostik nutzen, nicht den Client modifizieren. Aufzeichnungsmethode nennen. Median-FPS, p95/p99-Framezeit (nur bei tatsächlicher Framezeit-Aufzeichnung), AddOn-CPU und Speicher (falls unterstützt) sowie Anzahl sichtbarer Plaketten dokumentieren. Nicht aus Durchschnitts-FPS erfundene Perzentile ableiten. Fehlende Messwerte als null erfassen. CPU-Profiling selbst kann die Laufzeit beeinflussen; identische Einstellung in A/B und separate Diagnoseläufe. Keine verbindlichen FPS-Schwellen ohne Nutzerfreigabe; vorgeschlagene Prüfgrenze: p95-Framezeit in B höchstens 10 % höher als A bei vergleichbaren Bedingungen. Größere Abweichung, sichtbarer ungefilterter Text oder Lua-Fehler als Befund behandeln, nicht wegmitteln.

Die Abdeckung anhand realer Anzeige prüfen, insbesondere die bisherige Untertitel-Ausblendung, neue Fenster, Chat, Tooltip und Kampf. Eine Bildschirmaufnahme kann beobachtete Frames dokumentieren, aber nicht universell Null-Frame-Garantie beweisen. Keine geschützten/nativen Rendererpfade umgehen.

## Release-Gate

- CP-011: echte vergleichbare A/B-Messreihen und separater Nameplate-Einstellungsvergleich mit dokumentiertem Abdeckungsresultat; keine ungeprüfte Änderung der Anzeige-CVars.
- CP-015: grüne CI für den konkreten Release-Kandidaten, integritätsgeprüftes installierbares ZIP, dokumentierte SavedVariables-Kompatibilität, abgeschlossene CP-Abhängigkeiten und Nutzerabnahme der Client-Evidenz.
- Ohne diese Evidenz bleibt die Zielversion 0.8.0 nicht freigegeben. Keine simulierten Messwerte als echte Spielmessung ausgeben.

Die generische JSON-Vorlage und der für 0.7.22 vorbefüllte Kandidatennachweis enthalten bewusst keine Client-Messwerte. Nur CI-Metadaten sind bereits belegt. Für tatsächliche Evidenz die Kandidatendatei als separate Kopie ausfüllen, mit dem getesteten Commit und realen Nachweisen verbinden. Artefakt-Archiv-Digest und innerer Installations-ZIP-Digest getrennt erfassen. Der technische Kandidat ist keine Freigabe von 0.8.0.

## Reichweitenvergleich ab 0.7.28

Nutzerautorisierte einmalige Anforderung mindestens 60 Yards über reguläre CVar-API, keine Verringerung höherer Werte. `/wf titles range` vor/nach Messung ausführen, effektive Werte und tatsächliche sichtbare/zugängliche Nameplate-Anzahl bzw. beobachtete Grenzfälle notieren. Readback allein ist keine Reichweitengarantie. Für A/B gleiche effektive Reichweite und übrige CVars; getrennt ursprüngliche versus erhöhte Reichweite in derselben Umgebung messen. Keine kontinuierlichen Änderungen während Messung. Zusätzliche sichtbare Plaketten/Loading-Labels können CPU, Speicher und Rendering kosten; bei Verschlechterung ursprüngliche Werte wiederherstellen (manuelle Änderungen bleiben bis bewusster Neuinitialisierung erhalten). Keine Clientgrenze umgehen.

## Chat-Konfiguration ab 0.7.29

Vor A/B `/wf config list` sichern; Soll/Ist getrennt protokollieren. Während Messung keine Änderungen. Auto-Modus kann über `/wf config auto off` ausgeschaltet werden; individuelle CVar-Änderungen außerhalb des Kampfes. Bei deaktiviertem AddOn persistente Client-CVars unverändert berücksichtigen. Keine Gleichsetzung einer gewünschten Distanz mit tatsächlicher Reichweite. Regeltextänderungen weiter über vorhandenes UI; technische Budgets fix.

## B03 – 0.7.29

[Client-Beobachtung](client-observation-0.7.29-B03.json): CVar-Readback 60/60, acht fehlende Quellen/acht Loading-Anzeigen, null Scan-/Sofortfehler. Show-Peak 53,62 ms (2686 Objekte); kumulierte 1971 Budgetüberschreitungen. Die gemeldeten Perzentile p95=25 ms/p99=23 ms sind nicht als geordnetes Sample gültig. Nicht tauschen oder als akzeptierte Messung eintragen. Neue Messung mit nachweislich beendetem OnUpdate, Wandzeit, Framezahl, Summe und sortierter Auswertung im selben Befehl; prüfen p99>=p95. Danach A/B mit vollständig deaktiviertem AddOn nach Reload und gleichen sonstigen Einstellungen. Die bisherige Laufzeit bleibt unverändert. Tatsächlicher Titelauftrag und Sichtweite getrennt bestätigen.
