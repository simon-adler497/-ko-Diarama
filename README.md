# Öko-Diorama 3D: Lebensräume entdecken

Interaktives 3D-Lernspiel und Ökosystem-Labor für den Biologieunterricht der **Klasse 5/6 (Realschule)** – entwickelt mit **Godot 4.8 (`gl_compatibility`, Web-Single-Threaded)**, **Blender 5.3 (`bpy`)** und prozedural erzeugten, klassenzimmertauglichen `.wav`-Sounds.

## Lebensräume & Inhalte
- **Wiese** (*Bodenfeuchte %*): Gras & Klee, Wildblumen (Bestäubungs-Stütze), Feldhase, Feldmaus, Fuchs, Mäusebussard
- **Wald** (*Waldgesundheit & Totholz %*): Waldbüsche & Farn, Eichen / Eicheln, Reh, Wildschwein, Wolf, Luchs (Nahrungskonkurrenz)
- **Stadt** (*Grünflächen & Sauberkeit %*): Parkgrün & Samen, Essensreste / Abfall, Stadttaube, Wanderratte, Wanderfalke, Hauskatze
- **Gewässer / Teich** (*Sauerstoff O₂ %*): Algen, Wasserpflanzen, Wasserfloh-Schwarm, Kleinfisch / Rotauge, Hecht, Graureiher – inkl. Überdüngung → Algenblüte/Trübung → O₂-Schwund („Umkippen“)

## Didaktische Module
1. **Sprach- & Differenzierungsschalter „Entdecker“ / „Forscher“** in der Kopfzeile (inkl. Fachbegriffen, zusätzlichen Parameter-Reglern und CSV-Export im Forscher-Modus)
2. **Live-Liniendiagramm** (Produzenten als Prozent-Flächen, Tierarten als farbige Linien, einzeln ein-/ausblendbar)
3. **Interaktives Nahrungsnetz-Overlay** mit live pulsierenden Trend-Pfeilen
4. **3D-Steckbriefe** beim Anklicken/Antippen eines Tiers oder einer Pflanze (inkl. Energie-Balken & Live-Status)
5. **Vorhersage-Stopp** vor Ereignissen mit wertschätzender Auswertung nach ca. 16 Simulationstagen
6. **12 Aufgaben (Challenge-Modus)** – 3 pro Lebensraum mit Fortschrittsbalken, Tipp-Button und Beobachtungsfragen
7. **Reflexions-Karte** mit Mini-Diagramm, Merksatz, Reflexionsfragen, Freitextfeldern und **PNG-Bildexport** (Desktop + Web-Download)

## Projektstruktur
```text
oeko_diorama/
├── blender_scripts/   # 3D-Low-Poly-Modelle (4 Sockel + 24 Arten -> .glb)
├── audio_scripts/     # Prozedurale UI-Sounds & Ambiente-Loops (-> .wav)
├── godot_project/     # Godot 4.8 Projekt (Compatibility Renderer, Web-Export)
├── tests/             # Automatisierte Balancing-, Event- & Umkippen-Tests
└── .github/workflows/ # Automatisches Deployment auf GitHub Pages
```

## Lokale Nutzung & Reproduzierbarkeit
- **3D-Modelle neu bauen (Blender 5.3):**
  ```powershell
  & "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python blender_scripts/build_all.py
  ```
- **Audio neu erzeugen (Python 3):**
  ```powershell
  & "C:\Program Files\Blender Foundation\Blender 5.3\5.3\python\bin\python.exe" audio_scripts/generate_audio.py
  ```
- **Balancing & Vorhersagen prüfen:**
  ```powershell
  & "C:\Program Files\Blender Foundation\Blender 5.3\5.3\python\bin\python.exe" tests/verify_balancing.py wiese wald stadt gewaesser
  ```
- **Web-Export (ohne SharedArrayBuffer-Pflicht, kompatibel mit GitHub Pages & iPads):**
  In Godot 4.8 `godot_project/project.godot` öffnen → *Projekt → Exportieren → Web* (Preset `Web` mit `variant/thread_support=false` und `*.json`-Filter ist vorkonfiguriert) oder per CLI:
  ```powershell
  & "F:\Godot\Godot_v4.8-stable_win64_console.exe" --headless --path godot_project --export-release "Web" ../build/web/index.html
  ```
