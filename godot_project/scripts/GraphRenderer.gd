class_name GraphRenderer
extends Control

## Live-Liniendiagramm für Öko-Diorama 3D.
## - Produzenten (Pflanzen/Algen) als dezente Prozent-Flächen (0-100 %)
## - Tierarten als gut erkennbare farbige Linien (dynamisch skaliert)
## - Horizontales Scrollen in die Vergangenheit (Scrollbar & Ziehen im Diagramm)
## - Hover-Inspektor im Diagramm (Tag + Artennamen + Werte) & Highlight bei Listen-Hover

signal scroll_state_changed(start_idx: int, window_size: int, total_points: int, is_live: bool)

const WINDOW_SIZE := 60

var sim: SimulationManager
var visible_species: Dictionary = {} # species_id -> bool
var compact_mode: bool = false
var _static_species: Array = []
var _static_history: Array = []

# Scroll-Zustand
var scroll_start_idx: int = 0
var auto_follow_live: bool = true
var _dragging_pan: bool = false
var _drag_last_x: float = 0.0
var _drag_accum_px: float = 0.0

# Hover- & Auswahl-Zustand
var _mouse_inside: bool = false
var _mouse_pos: Vector2 = Vector2.ZERO
var _external_highlight_id: String = ""
var _selected_species_id: String = ""
var _last_plot: Rect2 = Rect2()


func _ready() -> void:
	custom_minimum_size = Vector2(260, 150)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():
		_mouse_inside = false
		_dragging_pan = false
		queue_redraw()
	)


func bind_simulation(simulation: SimulationManager) -> void:
	sim = simulation
	visible_species.clear()
	for sp in sim.species_list:
		visible_species[str(sp["id"])] = true
	scroll_start_idx = 0
	auto_follow_live = true
	_external_highlight_id = ""
	_selected_species_id = ""
	_sync_scroll_bounds()
	queue_redraw()


func set_static_snapshot(species_list: Array, hist: Array) -> void:
	sim = null
	_static_species = species_list.duplicate(true)
	_static_history = hist.duplicate(true)
	visible_species.clear()
	for sp in _static_species:
		visible_species[str(sp["id"])] = true
	scroll_start_idx = 0
	auto_follow_live = true
	queue_redraw()


func set_species_visible(species_id: String, show_line: bool) -> void:
	visible_species[species_id] = show_line
	queue_redraw()


func set_highlighted_species(species_id: String) -> void:
	if _external_highlight_id != species_id:
		_external_highlight_id = species_id
		queue_redraw()


func set_selected_species(species_id: String) -> void:
	if _selected_species_id != species_id:
		_selected_species_id = species_id
		queue_redraw()


func on_new_history_point() -> void:
	_sync_scroll_bounds()
	queue_redraw()


func set_scroll_index(idx: int) -> void:
	var hist: Array = _get_history()
	var max_start := maxi(0, hist.size() - WINDOW_SIZE)
	scroll_start_idx = clampi(idx, 0, max_start)
	auto_follow_live = (scroll_start_idx >= max_start)
	emit_signal("scroll_state_changed", scroll_start_idx, WINDOW_SIZE, hist.size(), auto_follow_live)
	queue_redraw()


func jump_to_live() -> void:
	auto_follow_live = true
	_sync_scroll_bounds()
	queue_redraw()


func _get_history() -> Array:
	return sim.history if sim != null else _static_history


func _get_species() -> Array:
	return sim.species_list if sim != null else _static_species


func _sync_scroll_bounds() -> void:
	var hist := _get_history()
	var total := hist.size()
	var max_start := maxi(0, total - WINDOW_SIZE)
	if auto_follow_live:
		scroll_start_idx = max_start
	else:
		scroll_start_idx = clampi(scroll_start_idx, 0, max_start)
	emit_signal("scroll_state_changed", scroll_start_idx, WINDOW_SIZE, total, auto_follow_live)


func _gui_input(event: InputEvent) -> void:
	if compact_mode:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging_pan = mb.pressed
			_drag_last_x = mb.position.x
			_drag_accum_px = 0.0
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_scroll_index(scroll_start_idx - 6)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_scroll_index(scroll_start_idx + 6)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_mouse_inside = true
		_mouse_pos = mm.position
		if _dragging_pan and _last_plot.size.x > 20.0:
			var dx := mm.position.x - _drag_last_x
			_drag_last_x = mm.position.x
			_drag_accum_px += dx
			var px_per_pt := _last_plot.size.x / float(maxi(1, WINDOW_SIZE - 1))
			var step_pts := int(_drag_accum_px / maxf(px_per_pt, 2.0))
			if step_pts != 0:
				_drag_accum_px -= float(step_pts) * px_per_pt
				set_scroll_index(scroll_start_idx - step_pts)
		else:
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
	_last_plot = plot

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

	var sp_list := _get_species()
	var full_hist := _get_history()
	if full_hist.size() < 2 or sp_list.is_empty():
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

	# Sichtbares Fenster berechnen (im Compact-Mode gesamter Verlauf, live als Scroll-Fenster)
	var start_i := 0
	var end_i := full_hist.size()
	if not compact_mode and full_hist.size() > WINDOW_SIZE:
		var max_start := full_hist.size() - WINDOW_SIZE
		start_i = clampi(scroll_start_idx, 0, max_start)
		end_i = mini(full_hist.size(), start_i + WINDOW_SIZE)

	var hist: Array = full_hist.slice(start_i, end_i)
	var n_pts := hist.size()
	if n_pts < 2:
		return

	# Dynamische Max-Skala für Tierarten im sichtbaren Fenster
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

	var x_step := plot.size.x / float(maxi(1, n_pts - 1))

	# Hover-Index & nächstgelegene Art bestimmen
	var hover_idx := -1
	var hover_nearest_id := ""
	if not compact_mode and _mouse_inside and plot.has_point(_mouse_pos):
		hover_idx = clampi(int(round((_mouse_pos.x - plot.position.x) / maxf(x_step, 0.001))), 0, n_pts - 1)
		var best_dist := 99999.0
		var h_pops: Dictionary = hist[hover_idx]["pops"]
		for sp in sp_list:
			var sid := str(sp["id"])
			if not bool(visible_species.get(sid, true)):
				continue
			var is_prod := str(sp.get("tier", "")) == "producer"
			var norm := clampf(float(h_pops.get(sid, 0.0)) / (100.0 if is_prod else max_animal), 0.0, 1.0)
			var py := plot.position.y + plot.size.y * (1.0 - norm)
			var d := absf(_mouse_pos.y - py)
			if d < best_dist:
				best_dist = d
				hover_nearest_id = sid

	var active_hl := _external_highlight_id
	if active_hl.is_empty():
		active_hl = hover_nearest_id if not hover_nearest_id.is_empty() else _selected_species_id

	# 1) Produzenten als dezente Prozent-Flächen zeichnen
	for sp in sp_list:
		var sid := str(sp["id"])
		if sp.get("tier", "") != "producer" or not bool(visible_species.get(sid, true)):
			continue
		var col := Color.html(str(sp.get("color", "#4FA83B")))
		var is_hl := (sid == active_hl)
		var dim := (not active_hl.is_empty() and not is_hl)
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
			var fill_a := 0.28 if is_hl else (0.07 if dim else 0.16)
			draw_colored_polygon(poly_pts, Color(col.r, col.g, col.b, fill_a))
		if line_pts.size() >= 2:
			var lw := 3.2 if is_hl else (1.3 if dim else 1.8)
			var la := 1.0 if is_hl else (0.45 if dim else 0.85)
			draw_polyline(line_pts, Color(col.r, col.g, col.b, la), lw, true)

	# 2) Tierarten als klare, kräftige Linien zeichnen
	for sp in sp_list:
		var sid := str(sp["id"])
		if sp.get("tier", "") == "producer" or not bool(visible_species.get(sid, true)):
			continue
		var col := Color.html(str(sp.get("color", "#D65C26")))
		var is_hl := (sid == active_hl)
		var dim := (not active_hl.is_empty() and not is_hl)
		var line_pts := PackedVector2Array()
		for i in range(n_pts):
			var v := clampf(float(hist[i]["pops"].get(sid, 0.0)) / max_animal, 0.0, 1.0)
			var px := plot.position.x + float(i) * x_step
			var py := plot.position.y + plot.size.y * (1.0 - v)
			line_pts.append(Vector2(px, py))
		if line_pts.size() >= 2:
			var lw := 4.0 if is_hl else (1.6 if dim else (2.6 if not compact_mode else 2.0))
			var c_draw := Color(col.r, col.g, col.b, 1.0 if not dim else 0.35)
			draw_polyline(line_pts, c_draw, lw, true)
			draw_circle(line_pts[line_pts.size() - 1], 4.2 if is_hl else (3.5 if not compact_mode else 2.5), c_draw)

	# X-Achse: Start- und Endtag
	var first_day := int(floor(float(hist[0]["day"])))
	var last_day := int(floor(float(hist[n_pts - 1]["day"])))
	draw_string(font, Vector2(plot.position.x, plot.position.y + plot.size.y + 14.0), "Tag %d" % first_day, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.38, 0.43, 0.40))
	var end_lbl := "Tag %d" % last_day
	draw_string(font, Vector2(plot.position.x + plot.size.x - 42.0, plot.position.y + plot.size.y + 14.0), end_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.38, 0.43, 0.40))

	draw_rect(plot, Color(0.70, 0.77, 0.72), false, 1.2)

	# 3) Hover-Linie & schwebende Info-Box mit Tiernamen und Werten
	if hover_idx >= 0:
		var hx := plot.position.x + float(hover_idx) * x_step
		draw_line(Vector2(hx, plot.position.y), Vector2(hx, plot.position.y + plot.size.y), Color(0.20, 0.32, 0.26, 0.7), 1.4)
		var h_pt: Dictionary = hist[hover_idx]
		var h_pops: Dictionary = h_pt["pops"]

		# Punkte auf den Kurven am Hover-Tag markieren
		var rows: Array[Dictionary] = []
		for sp in sp_list:
			var sid := str(sp["id"])
			if not bool(visible_species.get(sid, true)):
				continue
			var is_prod := str(sp.get("tier", "")) == "producer"
			var val := float(h_pops.get(sid, 0.0))
			var norm := clampf(val / (100.0 if is_prod else max_animal), 0.0, 1.0)
			var py := plot.position.y + plot.size.y * (1.0 - norm)
			var col := Color.html(str(sp.get("color", "#333333")))
			draw_circle(Vector2(hx, py), 4.6 if sid == active_hl else 3.2, col)
			draw_circle(Vector2(hx, py), 2.0, Color.WHITE)
			rows.append({
				"id": sid,
				"name": str(sp["name"]),
				"val": "%d%%" % int(round(val)) if is_prod else "%d" % int(round(val)),
				"col": col,
			})

		# Kompakte Info-Box links oder rechts von der Hover-Linie zeichnen
		var box_w := 162.0
		var row_h := 15.0
		var box_h := 22.0 + float(rows.size()) * row_h + 6.0
		var bx := hx + 10.0
		if bx + box_w > plot.position.x + plot.size.x - 2.0:
			bx = hx - box_w - 10.0
		bx = clampf(bx, plot.position.x + 2.0, maxf(plot.position.x + 2.0, plot.position.x + plot.size.x - box_w - 2.0))
		var by := clampf(_mouse_pos.y - box_h * 0.5, plot.position.y + 3.0, maxf(plot.position.y + 3.0, plot.position.y + plot.size.y - box_h - 3.0))

		var tip_rect := Rect2(bx, by, box_w, box_h)
		draw_rect(tip_rect, Color(0.99, 0.995, 0.985, 0.95), true)
		draw_rect(tip_rect, Color(0.35, 0.52, 0.42, 0.95), false, 1.3)

		var day_str := "Tag %d" % int(floor(float(h_pt["day"])))
		draw_string(font, Vector2(bx + 7.0, by + 15.0), day_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.14, 0.24, 0.19))

		var ry := by + 30.0
		for r in rows:
			var is_near := (str(r["id"]) == active_hl)
			if is_near:
				draw_rect(Rect2(bx + 2.0, ry - 11.0, box_w - 4.0, row_h), Color(0.86, 0.94, 0.88, 0.9), true)
			draw_circle(Vector2(bx + 11.0, ry - 4.0), 4.0, r["col"])
			var txt_col := Color(0.10, 0.16, 0.13) if is_near else Color(0.28, 0.34, 0.31)
			draw_string(font, Vector2(bx + 19.0, ry), str(r["name"]), HORIZONTAL_ALIGNMENT_LEFT, box_w - 54.0, 11, txt_col)
			draw_string(font, Vector2(bx + box_w - 34.0, ry), str(r["val"]), HORIZONTAL_ALIGNMENT_LEFT, 32.0, 11, txt_col)
			ry += row_h
