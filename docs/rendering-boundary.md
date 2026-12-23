# Rendering-Grenze und CP-022/023/025

- AddOn-eigene Untertitel: kontrollierte Veröffentlichung eines erfolgreich gefilterten Textwerts. Native Namensplakette bleibt außerhalb der Kontrolle. Mock-Test beweist keine tatsächliche GPU-Frame-Reihenfolge.
- Fremde FontStrings, Chat, Quest- und Zauber-UI: bestehende zugängliche synchrone Filterpfade; keine pauschale Alpha-/Hide-Manipulation fremder Regionen. Audit für weitere nachweisbar kontrollierbare Flächen bleibt CP-022.
- Native Text-Engine vor Glyphenerzeugung: theoretisch geeignete Stelle für semantisches Gate, aber kein in diesem Projekt belegter autorisierter AddOn-Zugriff. Shader allein haben keine zuverlässige Wortsemantik. Kein Eingriff in Client, Speicher, Grafiktreiber oder Anti-Cheat.
- Gemeinsamer Scheduler bedeutet ein kooperatives Callback-Budget, nicht eine garantierte physische Framezeit. C_Timer.After(0) kann nichtpräemptive API-/Lua-Kosten nicht begrenzen. Sichtbarkeitskritische synchrone Hooks, Quellenabfragen und gefilterter Überlauf-Fallback bleiben außerhalb des Budgets.
- Keine künstliche Entfernungsgrenze. Aktuelles Ziel hat Vorrang, falls die unterstützte UnitIsUnit-API eine gewöhnliche wahre Antwort liefert; andere tatsächlich sichtbare Einheiten bleiben FIFO und erhalten spätestens nach drei priorisierten Titelaufträgen Dienst, solange Titelarbeit ausgeführt wird.
- Weitere Freigabe erfordert CP-022 Oberflächenprüfung, CP-024 Lebenszyklus-/Sichtbarkeitstests, CP-025 vergleichbare Latenz-/CPU-Messung sowie Client-Abnahme CP-011/015.

## 0.7.14: Empty-Until-Ready

Owned labels start empty and remain shown while pending. Validated text replaces empty content without a visibility toggle. Lifecycle hide, failed-clear containment and synchronous overflow fallback remain. This is a producer-side guarantee under exclusive control, not a native renderer or third-party write guarantee. Empty text can influence automatic size/layout; verify in the actual client.

## 0.7.24: Loading-Fallback

Bei fehlgeschlagener leerer Initialisierung eines zugänglichen eigenen Titel-Labels genau einmal den festen neutralen Platzhalter `text loading` versuchen und exakt rücklesen. Bei Erfolg für dieses Label als Pending-Repräsentation wiederverwenden. Der normale leere Pfad bleibt unverändert. Kein ungefilterter Quelltext, keine fremden Attribute, keine Wiederholungsschleife. Wenn auch der Platzhalter nicht sicher gesetzt/gelesen werden kann, bleibt die bisherige Fehlercontainment-Logik maßgeblich; ein unzugängliches Label kann nicht garantiert geändert werden. Regelrevision, Recycling und exakte Ergebnisfreigabe bleiben. Clientprüfung ausstehend.

## 0.7.27: Allgemeiner Titel-Loading-Fallback

Alle zugänglichen eigenen Namensplaketten-Titel mit fehlender/ungültiger Quelle, fehlgeschlagener Berechnung oder nicht validierbarer Ergebnisanzeige erhalten nach Möglichkeit den festen Text `text loading`. Weil `nil` keine echte Abwesenheit von einer nicht lesbaren Quelle unterscheidet, kann dieser Text auch bei NPCs ohne Untertitel stehen. Die Rückgabe von WF.ReadUnitTitle bleibt nil für nicht validierbare Quellen; der Platzhalter wird ausschließlich bei der Anzeige erzeugt, nicht als Titel gefiltert, gecacht oder eingereiht. Gesunde Pending-Texte bleiben leer. Wiederverwendung desselben Labels, kein erneuter Setter bei bereits verifiziertem Platzhalter, keine neuen Timer; die vorhandenen Ereignisse/Cache-Gültigkeitsintervalle bestimmen Wiederholungsversuche. Aktuelle Identität, Schutz, Aktivierung und Cast-Modus bleiben maßgeblich; veraltete Aufträge werden verworfen. Nicht zugängliche oder nicht sicher beschreibbare native/fremde Objekte werden nicht überschrieben; keine Garantie gegen alle Clientfehler. Zusätzliche Labels bei bisher fehlenden Quellen können Ressourcen kosten, tatsächliche Spielmessung bleibt erforderlich.
