# CP-011 / CP-015 – Client-Abnahme vor 0.8.0

Status: **BLOCKED – echte WoW-Client-Messungen fehlen**. Eine erfolgreiche CI mit simulierten APIs ersetzt diese Abnahme nicht. Keine Änderung der Anzeigeoptionen durch dieses Arbeitspaket.

## Kontrollierter Vergleich

1. WoW vollständig schließen, persönliche SavedVariables sichern; nicht löschen. Installierbare ZIP-Version, Commit, Client-Build, Hardware, Grafikoptionen, Auflösung, FPS-Limit/VSync, andere AddOns und die fünf Nameplate-Einstellungen protokollieren.
2. Gleichen Charakter, Ort, Blickrichtung, Route und möglichst vergleichbare Spieler-/Monsterzahl verwenden. Warm-up mindestens 30 s; anschließend mindestens 120 s messen. Je Szenario und Konfiguration drei Wiederholungen in alternierender Reihenfolge durchführen. Abweichungen (z. B. Raid-Teilnehmerzahl) dokumentieren.
3. Konfiguration A: Wortfilter vollständig deaktiviert und UI neu geladen. Nicht nur /wf off verwenden; persistente Nameplate-CVars und sonstige Grafikoptionen müssen für A und B gleich sein.
4. Konfiguration B: getestete Kandidatenversion, Wortfilter vollständig aktiv, identische Anzeigeoptionen und aktive Regeln. Kein manuelles /wf scan während Messung. Am Ende /wf perf und /wf titles status als separate Diagnose sichern, weil die Statusabfrage selbst Arbeit auslösen kann.
5. Konfiguration C: optionaler separater Anzeigeoptionen-Vergleich (Wortfilter aktiv; dokumentierte abweichende Nameplate-Optionen, nur über reguläre Client-Einstellungen außerhalb des Kampfes). Nicht mit dem AddOn-only-A/B vermischen. Die automatische Konfiguration kann Einstellungen beim Laden ändern, daher effektive Werte nach dem Laden prüfen. Keine Option dauerhaft übernehmen, wenn Untertitel-Ausblendung oder sichtbare Abdeckung beeinträchtigt werden. Nachher Ausgangsoptionen wiederherstellen.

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

Die JSON-Vorlage enthält bewusst keine Messwerte. Für tatsächliche Evidenz eine separate Kopie ausfüllen und mit dem getesteten Commit sowie Nachweisen verbinden.
