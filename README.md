# Wortfilter – WoW Forever

Wortfilter ist ein lokales Lua-AddOn für World of Warcraft: Forever 1.60.1 (AddOn-Interface 16001), vorbereitet für 1.60.2 (16002). Es ersetzt konfigurierbare Wörter und Lua-Textmuster in erreichbaren Quest-, Benutzeroberflächen- und Chattexten, ohne Spieldateien oder Serverdaten zu verändern.

**Projektstatus:** Version 0.3.3. Version 0.3.0 wurde vom Anwender im laufenden Spiel erfolgreich getestet. Interface 16001 (Live) und 16002 (PTR) sind im Manifest deklariert; ein echter Client-Test von 0.3.3 und insbesondere 1.60.2 steht noch aus.

## Installation

1. WoW beenden. Einen bestehenden Ordner namens OttFilter deaktivieren oder entfernen, damit zwei Filter nicht parallel laufen.
2. Den Ordner Wortfilter aus dem Projekt in World of Warcraft\_forever_\Interface\AddOns\ kopieren.
3. Im AddOn-Menü Wortfilter aktivieren.
4. Das Spiel starten und /wf eingeben.

Der zu installierende Ordner ist: Wortfilter/ (mit den Dateien Wortfilter_Camelot.toc, Wortfilter_Defaults.lua, Wortfilter_Core.lua, Wortfilter_Abilities.lua und Wortfilter_UI.lua).

## Updates ohne Verlust eigener Regeln

- WoW regulär beenden, damit der Client die zuletzt bearbeiteten Regeln speichert.
- Nur den AddOn-Ordner `Interface/AddOns/Wortfilter/` aktualisieren; Ordnername und AddOn-Identität bleiben unverändert.
- Den Ordner `WTF` und insbesondere `WTF/Account/<Account>/SavedVariables/Wortfilter.lua` nicht löschen oder ersetzen. Bei Bedarf vor dem Update bei geschlossenem WoW eine Kopie dieser Datei (und ggf. `.bak`) außerhalb des Spielordners anlegen.
- Das installierbare ZIP enthält ausschließlich die Programmdateien unter `Wortfilter/`, niemals SavedVariables.
- Vorhandene Regeln in `WortfilterDB` sind maßgeblich; Updates ändern keine Suchmuster, Ersetzungen, Reihenfolge oder Aktivierung und fügen keine neuen Standardregeln hinzu. Auch eine bewusst leere Liste bleibt leer.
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

Die drei neuen Regeln gelten exakt wie eingegeben für große oder kleine Anfangsbuchstaben, nicht für vollständig großgeschriebene Wörter. Bestehende persönliche Listen werden nicht automatisch ergänzt oder überschrieben.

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
| /wf scan | Bereits angezeigte UI-Texte neu prüfen |
| /wf reset | Standardregeln wiederherstellen (eigene Regeln gehen verloren) |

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
2. **Lua 5.1 und 5.4**: Syntaxprüfung, bestehender Smoke-Test und 55 einzeln benannte Regressionstests. Die Tests laufen mit simulierten WoW-APIs, sodass Fehler über Testname und Stacktrace zuordenbar sind.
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
