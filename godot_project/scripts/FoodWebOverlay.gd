class_name FoodWebOverlay
extends PanelContainer

## Einblendbares interaktives Nahrungsnetz-Overlay:
## - Zeigt die 6 biologischen Knoten in 3 Ebenen (Räuber, Beute/Allesfresser, Basis)
## - Gerichtete Pfeile ("dient als Nahrung für") pulsieren & ändern Dicke/Farbe nach Bestandstendenz
## - Anklicken eines Knotens fokussiert die Art und öffnet ihren Steckbrief

signal species_node_clicked(species_id: String)
signal closed()

var sim: SimulationManager
var is_forscher: bool = false

var _title_lbl: Label
var _legend_lbl: Label
var _canvas: _FoodWebCanvas


func _ready() -> void:
	custom_minimum_size = Vector2(540, 410)
	add_theme_stylebox_override("panel", UITheme.make_box(Color(0.98, 0.99, 0.97, 0.97), UITheme.COL_BORDER, 14, 2, 14, 12))

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)

	_title_lbl = Label.new()
	_title_lbl.text = "Nahrungsnetz"
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_lbl)

	var close_btn := Button.new()
	close_btn.text = "Schließen"
	close_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		visible = false
		emit_signal("closed")
	)
	header.add_child(close_btn)

	_legend_lbl = Label.new()
	_legend_lbl.add_theme_font_size_override("font_size", 13)
	_legend_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	root.add_child(_legend_lbl)

	_canvas = _FoodWebCanvas.new()
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size = Vector2(500, 315)
	_canvas.node_clicked.connect(func(sid: String):
		AudioMgr.play_sfx("pop")
		emit_signal("species_node_clicked", sid)
	)
	root.add_child(_canvas)


func bind_simulation(simulation: SimulationManager, forscher_mode: bool) -> void:
	sim = simulation
	is_forscher = forscher_mode
	_canvas.sim = sim
	_canvas.is_forscher = is_forscher
	refresh_language(forscher_mode)
	_canvas.queue_redraw()


func refresh_language(forscher_mode: bool) -> void:
	is_forscher = forscher_mode
	if _canvas:
		_canvas.is_forscher = is_forscher
	if _title_lbl and sim != null and not sim.habitat.is_empty():
		var hname := str(sim.habitat.get("name", ""))
		_title_lbl.text = ("Nahrungsnetz & Trophieebenen – %s" % hname) if is_forscher else ("Nahrungsnetz – %s" % hname)
	if _legend_lbl:
		if is_forscher:
			_legend_lbl.text = "Pfeilrichtung = Energiefluss („dient als Nahrung für“)  |  Grün = steigend, Rot = sinkend  |  Knoten anklicken für Steckbrief"
		else:
			_legend_lbl.text = "Pfeil bedeutet: „wird gefressen von“  |  Grün = wird mehr, Rot = wird weniger  |  Klicke ein Feld an!"


func _process(delta: float) -> void:
	if visible and _canvas != null:
		_canvas.pulse_time += delta * 3.0
		_canvas.queue_redraw()


class _FoodWebCanvas extends Control:
	signal node_clicked(species_id: String)

	var sim: SimulationManager
	var is_forscher: bool = false
	var pulse_time: float = 0.0
	var _node_rects: Dictionary = {} # species_id -> Rect2
	var _selected_id: String = ""

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			for sid in _node_rects.keys():
				if (_node_rects[sid] as Rect2).has_point(event.position):
					_selected_id = sid
					emit_signal("node_clicked", sid)
					queue_redraw()
					return

	func _draw() -> void:
		_node_rects.clear()
		var w := size.x
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.95, 0.97, 0.95, 1.0), true)
		if sim == null or sim.species_list.is_empty():
			return

		var font := ThemeDB.fallback_font
		var tiers := {
			"secondary": [],
			"primary": [],
			"producer": [],
		}
		for sp in sim.species_list:
			var t := str(sp.get("tier", "primary"))
			if tiers.has(t):
				tiers[t].append(sp)

		var row_y := {
			"secondary": h * 0.17,
			"primary": h * 0.50,
			"producer": h * 0.83,
		}
		var tier_labels := {
			"secondary": "Sekundärkonsumenten" if is_forscher else "Räuber",
			"primary": "Primärkonsumenten" if is_forscher else "Pflanzen- / Allesfresser",
			"producer": "Produzenten" if is_forscher else "Pflanzen / Nahrung",
		}

		# Ebenen-Beschriftungen links
		for tkey in ["secondary", "primary", "producer"]:
			var y := float(row_y[tkey])
			draw_line(Vector2(8, y + 36), Vector2(w - 8, y + 36), Color(0.84, 0.89, 0.85, 0.6), 1.0)
			draw_string(font, Vector2(10, y - 22), str(tier_labels[tkey]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.36, 0.44, 0.40))

		# Positionen der 6 Knoten berechnen
		var centers: Dictionary = {}
		var card_w := clampf(w * 0.30, 128.0, 178.0)
		var card_h := 56.0
		for tkey in ["secondary", "primary", "producer"]:
			var arr: Array = tiers[tkey]
			var count := arr.size()
			for i in range(count):
				var sp: Dictionary = arr[i]
				var sid := str(sp["id"])
				var x_frac := (float(i) + 1.0) / float(count + 1)
				var cx := lerpf(w * 0.16, w * 0.94, x_frac)
				var cy := float(row_y[tkey])
				centers[sid] = Vector2(cx, cy)
				_node_rects[sid] = Rect2(cx - card_w * 0.5, cy - card_h * 0.5, card_w, card_h)

		# 1) Support-Pfeile (z.B. Wildblumen -> Gras & Klee)
		for sp in sim.species_list:
			var from_id := str(sp["id"])
			for sup in sp.get("supports", []):
				var to_id := str(sup.get("target", ""))
				if centers.has(from_id) and centers.has(to_id):
					var p1: Vector2 = centers[from_id]
					var p2: Vector2 = centers[to_id]
					var dir := (p2 - p1).normalized()
					_draw_arrow(p1 + dir * (card_w * 0.52), p2 - dir * (card_w * 0.52), Color(0.30, 0.68, 0.38, 0.85), 2.2)

		# 2) Nahrungs-Pfeile (von Beute/Pflanze -> Konsument: "dient als Nahrung für")
		for consumer in sim.species_list:
			var cid := str(consumer["id"])
			if not centers.has(cid):
				continue
			var trend := float(sim.trends.get(cid, 0.0))
			for edge in consumer.get("eats", []):
				var fid := str(edge["target"])
				if not centers.has(fid):
					continue
				var p_from: Vector2 = centers[fid]
				var p_to: Vector2 = centers[cid]
				var v := p_to - p_from
				var dist := v.length()
				if dist < 10.0:
					continue
				var dir := v / dist
				var start_pt := p_from + dir * 32.0
				var end_pt := p_to - dir * 34.0

				var col := Color(0.32, 0.42, 0.38, 0.78)
				var thick := 2.4
				if trend > 0.12:
					col = Color(0.18, 0.64, 0.34, 0.92)
					thick = 3.2 + sin(pulse_time) * 0.7
				elif trend < -0.12:
					col = Color(0.84, 0.34, 0.24, 0.90)
					thick = 2.8 + absf(sin(pulse_time)) * 0.6
				if float(sim.populations.get(fid, 0.0)) < 1.0 or float(sim.populations.get(cid, 0.0)) < 1.0:
					col = Color(0.65, 0.68, 0.66, 0.45)
					thick = 1.6
				_draw_arrow(start_pt, end_pt, col, thick)

		# 3) Knoten-Karten zeichnen
		for sp in sim.species_list:
			var sid := str(sp["id"])
			if not _node_rects.has(sid):
				continue
			var r: Rect2 = _node_rects[sid]
			var col := Color.html(str(sp.get("color", "#4FA83B")))
			var pop := float(sim.populations.get(sid, 0.0))
			var trend := float(sim.trends.get(sid, 0.0))
			var is_prod := str(sp.get("tier", "")) == "producer"

			var bg := Color(1.0, 1.0, 1.0, 0.98)
			if pop < 0.5:
				bg = Color(0.92, 0.90, 0.90, 0.95)
			var border_col := col
			var border_w := 2.5
			if sid == _selected_id:
				border_w = 4.0
			elif absf(trend) > 0.15:
				border_w = 2.8 + sin(pulse_time) * 0.6

			draw_rect(r, bg, true)
			# Farbstreifen links
			draw_rect(Rect2(r.position.x, r.position.y, 7.0, r.size.y), col, true)
			draw_rect(r, border_col, false, border_w)

			# Name + Bestand + farbiger Trend-Indikator (ohne Emoji-Risiko)
			var arrow_txt := "="
			var arrow_col := Color(0.42, 0.47, 0.44)
			if trend > 0.12:
				arrow_txt = "+"
				arrow_col = Color(0.16, 0.58, 0.28)
			elif trend < -0.12:
				arrow_txt = "-"
				arrow_col = Color(0.80, 0.24, 0.20)

			var val_str := ("%d %%" % int(round(pop))) if is_prod else ("%d" % int(round(pop)))
			draw_string(font, Vector2(r.position.x + 13.0, r.position.y + 23.0), str(sp["name"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 18.0, 14, UITheme.COL_TEXT)
			draw_string(font, Vector2(r.position.x + 13.0, r.position.y + 44.0), "Bestand: %s" % val_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.COL_TEXT_MUTED)
			draw_string(font, Vector2(r.position.x + r.size.x - 24.0, r.position.y + 44.0), arrow_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, arrow_col)

	func _draw_arrow(p1: Vector2, p2: Vector2, col: Color, width: float) -> void:
		draw_line(p1, p2, col, width, true)
		var dir := (p2 - p1).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var head_len := 10.0 + width * 0.6
		var head_w := 5.5 + width * 0.4
		var pts := PackedVector2Array([
			p2,
			p2 - dir * head_len + perp * head_w,
			p2 - dir * head_len - perp * head_w,
		])
		draw_colored_polygon(pts, col)
