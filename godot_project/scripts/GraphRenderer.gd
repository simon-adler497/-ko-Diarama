class_name GraphRenderer
extends Control

## Live-Liniendiagramm für Öko-Diorama 3D.
## - Produzenten (Pflanzen/Algen) als dezente Prozent-Flächen (0-100 %)
## - Tierarten als gut erkennbare farbige Linien (dynamisch skaliert)
## - Einzelne Linien per Legende ein-/ausblendbar
## - Auch im kompakten Mini-Modus auf der Reflexions-Karte nutzbar

var sim: SimulationManager
var visible_species: Dictionary = {} # species_id -> bool
var compact_mode: bool = false
var _static_species: Array = []
var _static_history: Array = []


func _ready() -> void:
	custom_minimum_size = Vector2(260, 150)
	clip_contents = true


func bind_simulation(simulation: SimulationManager) -> void:
	sim = simulation
	visible_species.clear()
	for sp in sim.species_list:
		visible_species[str(sp["id"])] = true
	queue_redraw()


func set_static_snapshot(species_list: Array, hist: Array) -> void:
	sim = null
	_static_species = species_list.duplicate(true)
	_static_history = hist.duplicate(true)
	visible_species.clear()
	for sp in _static_species:
		visible_species[str(sp["id"])] = true
	queue_redraw()


func set_species_visible(species_id: String, show_line: bool) -> void:
	visible_species[species_id] = show_line
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 40.0 or h < 40.0:
		return

	var pad_l := 32.0 if not compact_mode else 24.0
	var pad_r := 32.0 if not compact_mode else 22.0
	var pad_t := 14.0 if not compact_mode else 10.0
	var pad_b := 22.0 if not compact_mode else 16.0
	var plot := Rect2(pad_l, pad_t, maxf(10.0, w - pad_l - pad_r), maxf(10.0, h - pad_t - pad_b))

	# Hintergrund + Rahmen
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.99, 0.995, 0.985, 1.0), true)
	draw_rect(plot, Color(0.95, 0.97, 0.95, 1.0), true)

	# Horizontale Hilfslinien (0%, 25%, 50%, 75%, 100%)
	var font := ThemeDB.fallback_font
	var fsize := 11 if not compact_mode else 10
	for step in range(5):
		var frac := float(step) / 4.0
		var y := plot.position.y + plot.size.y * (1.0 - frac)
		draw_line(
			Vector2(plot.position.x, y),
			Vector2(plot.position.x + plot.size.x, y),
			Color(0.82, 0.86, 0.83, 0.9),
			1.0
		)
		if step % 2 == 0:
			var pct_txt := "%d%%" % int(frac * 100.0)
			draw_string(font, Vector2(3.0, y + 4.0), pct_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.35, 0.45, 0.38))

	var sp_list: Array = sim.species_list if sim != null else _static_species
	var hist: Array = sim.history if sim != null else _static_history
	if hist.size() < 2 or sp_list.is_empty():
		draw_string(
			font,
			Vector2(plot.position.x + 12.0, plot.position.y + plot.size.y * 0.5),
			"Starte die Simulation für den Verlauf...",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			12,
			Color(0.45, 0.50, 0.47)
		)
		draw_rect(plot, Color(0.72, 0.78, 0.74), false, 1.0)
		return

	# Dynamische Max-Skala für Tierarten (mind. 40, damit Schwankungen gut sichtbar bleiben)
	var max_animal := 40.0
	for pt in hist:
		var pops: Dictionary = pt["pops"]
		for sp in sp_list:
			var sid := str(sp["id"])
			if sp.get("tier", "") != "producer" and bool(visible_species.get(sid, true)):
				max_animal = maxf(max_animal, float(pops.get(sid, 0.0)) * 1.15)
	max_animal = ceil(max_animal / 10.0) * 10.0

	# Rechte Achse: Tieranzahl
	for step in [0, 2, 4]:
		var frac := float(step) / 4.0
		var y := plot.position.y + plot.size.y * (1.0 - frac)
		var val_txt := "%d" % int(round(frac * max_animal))
		draw_string(
			font,
			Vector2(plot.position.x + plot.size.x + 4.0, y + 4.0),
			val_txt,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			fsize,
			Color(0.42, 0.36, 0.32)
		)

	var n_pts := hist.size()
	var x_step := plot.size.x / float(maxi(1, n_pts - 1))

	# 1) Produzenten zuerst als dezente Prozent-Flächen zeichnen
	for sp in sp_list:
		var sid := str(sp["id"])
		if sp.get("tier", "") != "producer" or not bool(visible_species.get(sid, true)):
			continue
		var col := Color.html(str(sp.get("color", "#4FA83B")))
		var line_pts := PackedVector2Array()
		var poly_pts := PackedVector2Array()
		poly_pts.append(Vector2(plot.position.x, plot.position.y + plot.size.y))
		for i in range(n_pts):
			var v := clampf(float(hist[i]["pops"].get(sid, 0.0)) / 100.0, 0.0, 1.0)
			var px := plot.position.x + float(i) * x_step
			var py := plot.position.y + plot.size.y * (1.0 - v)
			line_pts.append(Vector2(px, py))
			poly_pts.append(Vector2(px, py))
		poly_pts.append(Vector2(plot.position.x + plot.size.x, plot.position.y + plot.size.y))

		if poly_pts.size() >= 3:
			draw_colored_polygon(poly_pts, Color(col.r, col.g, col.b, 0.16))
		if line_pts.size() >= 2:
			draw_polyline(line_pts, Color(col.r, col.g, col.b, 0.85), 1.8, true)

	# 2) Tierarten als klare, kräftige Linien zeichnen
	for sp in sp_list:
		var sid := str(sp["id"])
		if sp.get("tier", "") == "producer" or not bool(visible_species.get(sid, true)):
			continue
		var col := Color.html(str(sp.get("color", "#D65C26")))
		var line_pts := PackedVector2Array()
		for i in range(n_pts):
			var v := clampf(float(hist[i]["pops"].get(sid, 0.0)) / max_animal, 0.0, 1.0)
			var px := plot.position.x + float(i) * x_step
			var py := plot.position.y + plot.size.y * (1.0 - v)
			line_pts.append(Vector2(px, py))
		if line_pts.size() >= 2:
			draw_polyline(line_pts, col, 2.6 if not compact_mode else 2.0, true)
			# Kleiner Punkt am aktuellen Wert
			draw_circle(line_pts[line_pts.size() - 1], 3.5 if not compact_mode else 2.5, col)

	# X-Achse: Start- und Endtag
	var first_day := int(floor(float(hist[0]["day"])))
	var last_day := int(floor(float(hist[n_pts - 1]["day"])))
	draw_string(font, Vector2(plot.position.x, plot.position.y + plot.size.y + 14.0), "Tag %d" % first_day, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.38, 0.43, 0.40))
	var end_lbl := "Tag %d" % last_day
	draw_string(font, Vector2(plot.position.x + plot.size.x - 42.0, plot.position.y + plot.size.y + 14.0), end_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.38, 0.43, 0.40))

	draw_rect(plot, Color(0.70, 0.77, 0.72), false, 1.2)
