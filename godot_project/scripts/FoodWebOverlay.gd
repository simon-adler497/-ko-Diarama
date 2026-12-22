class_name FoodWebOverlay
extends PanelContainer

## Übersichtliches, interaktives Nahrungsnetz-Overlay:
## - Links: Aufgeräumtes 3-Ebenen-Nahrungsnetz (Räuber, Beute/Allesfresser, Basis)
## - Klick auf ein Tier/eine Pflanze hebt NUR dessen Pfeile hervor (Rest abgeblendet)
## - Rechts: Direkt integrierter Info-Bereich (Name, Rolle, Frisst, Wird gefressen von, Fun-Fact)

signal closed()

var sim: SimulationManager
var is_forscher: bool = false

var _title_lbl: Label
var _legend_lbl: Label
var _canvas: _FoodWebCanvas

# Integrierter Info-Bereich rechts
var _info_accent: ColorRect
var _info_name_lbl: Label
var _info_role_lbl: Label
var _info_pop_lbl: Label
var _info_eats_lbl: Label
var _info_eaten_lbl: Label
var _info_fact_lbl: Label
var _show_all_btn: Button
var _selected_id: String = ""


func _ready() -> void:
	custom_minimum_size = Vector2(780, 470)
	add_theme_stylebox_override("panel", UITheme.make_box(Color(0.98, 0.99, 0.97, 0.98), UITheme.COL_BORDER, 14, 2, 14, 12))

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	# Kopfzeile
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
	_legend_lbl.add_theme_font_size_override("font_size", 12)
	_legend_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	root.add_child(_legend_lbl)

	# Hauptbereich: Links Diagramm, Rechts direkt lesbare Detail-Box
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	_canvas = _FoodWebCanvas.new()
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size = Vector2(490, 360)
	_canvas.node_clicked.connect(_on_node_clicked)
	body.add_child(_canvas)

	var info_panel := PanelContainer.new()
	info_panel.custom_minimum_size = Vector2(248, 0)
	info_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_panel.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_CARD, UITheme.COL_BORDER, 10, 1, 12, 10))
	body.add_child(info_panel)

	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 7)
	info_panel.add_child(info_box)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	info_box.add_child(name_row)

	_info_accent = ColorRect.new()
	_info_accent.color = UITheme.COL_ACCENT
	_info_accent.custom_minimum_size = Vector2(8, 22)
	name_row.add_child(_info_accent)

	_info_name_lbl = Label.new()
	_info_name_lbl.text = "Art anklicken"
	_info_name_lbl.add_theme_font_size_override("font_size", 17)
	_info_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_row.add_child(_info_name_lbl)

	_info_role_lbl = Label.new()
	_info_role_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_role_lbl.add_theme_font_size_override("font_size", 13)
	_info_role_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	info_box.add_child(_info_role_lbl)

	_info_pop_lbl = Label.new()
	_info_pop_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_pop_lbl.add_theme_font_size_override("font_size", 13)
	info_box.add_child(_info_pop_lbl)

	info_box.add_child(HSeparator.new())

	_info_eats_lbl = Label.new()
	_info_eats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_eats_lbl.add_theme_font_size_override("font_size", 13)
	info_box.add_child(_info_eats_lbl)

	_info_eaten_lbl = Label.new()
	_info_eaten_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_eaten_lbl.add_theme_font_size_override("font_size", 13)
	info_box.add_child(_info_eaten_lbl)

	info_box.add_child(HSeparator.new())

	_info_fact_lbl = Label.new()
	_info_fact_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_fact_lbl.add_theme_font_size_override("font_size", 12)
	_info_fact_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	_info_fact_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_box.add_child(_info_fact_lbl)

	_show_all_btn = Button.new()
	_show_all_btn.text = "Alle Pfeile zeigen"
	_show_all_btn.visible = false
	_show_all_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_select_species("")
	)
	info_box.add_child(_show_all_btn)

	_update_info_panel()


func bind_simulation(simulation: SimulationManager, forscher_mode: bool) -> void:
	sim = simulation
	is_forscher = forscher_mode
	_canvas.sim = sim
	_canvas.is_forscher = is_forscher
	_select_species("")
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
			_legend_lbl.text = "Pfeilrichtung = Energiefluss („dient als Nahrung für“)  |  Klicke einen Knoten an, um nur seine Beziehungen und Infos zu sehen."
		else:
			_legend_lbl.text = "Pfeil bedeutet: „wird gefressen von“  |  Klicke ein Tier oder eine Pflanze an, um genau seine Verbindungen und Infos zu sehen."
	_update_info_panel()


func _on_node_clicked(sid: String) -> void:
	if sid == _selected_id:
		_select_species("")
	else:
		_select_species(sid)
		if not sid.is_empty():
			AudioMgr.play_animal_sound(sid)


func _select_species(sid: String) -> void:
	_selected_id = sid
	if _canvas:
		_canvas.selected_id = sid
		_canvas.queue_redraw()
	_update_info_panel()


func _update_info_panel() -> void:
	if _info_name_lbl == null:
		return
	if sim == null or _selected_id.is_empty():
		_info_accent.color = UITheme.COL_ACCENT
		_info_name_lbl.text = "Übersicht"
		_info_role_lbl.text = "Klicke links ein Tier oder eine Pflanze an."
		_info_pop_lbl.text = ""
		_info_eats_lbl.text = "Grüne Pfeile = Nahrung, die dieses Tier frisst."
		_info_eaten_lbl.text = "Rote Pfeile = Räuber, die dieses Tier fressen."
		_info_fact_lbl.text = "Tipp: Durch Anklicken werden alle anderen Pfeile ausgeblendet, damit du die Zusammenhänge ganz klar erkennst."
		_show_all_btn.visible = false
		return

	var sp := HabitatData.get_species_by_id(sim.habitat, _selected_id)
	if sp.is_empty():
		return

	var col := Color.html(str(sp.get("color", "#4FA83B")))
	var pop := float(sim.populations.get(_selected_id, 0.0))
	var is_prod := str(sp.get("tier", "")) == "producer"
	var val_str := ("%d %%" % int(round(pop))) if is_prod else ("%d" % int(round(pop)))

	_info_accent.color = col
	_info_name_lbl.text = str(sp["name"])
	_info_role_lbl.text = "Rolle: " + HabitatData.get_localized(sp, "role", is_forscher)
	_info_pop_lbl.text = "Aktueller Bestand: %s" % val_str
	_info_eats_lbl.text = "Frisst / braucht:\n" + str(sp.get("eats_text", "-"))
	_info_eaten_lbl.text = "Wird gefressen von:\n" + str(sp.get("eaten_by_text", "-"))
	_info_fact_lbl.text = "Wusstest du schon?\n" + HabitatData.get_localized(sp, "fun_fact", is_forscher)
	_show_all_btn.visible = true


func _process(delta: float) -> void:
	if visible and _canvas != null:
		_canvas.pulse_time += delta * 3.0
		_canvas.queue_redraw()
		if not _selected_id.is_empty() and sim != null:
			var sp := HabitatData.get_species_by_id(sim.habitat, _selected_id)
			if not sp.is_empty():
				var pop := float(sim.populations.get(_selected_id, 0.0))
				var is_prod := str(sp.get("tier", "")) == "producer"
				_info_pop_lbl.text = "Aktueller Bestand: %s" % (("%d %%" % int(round(pop))) if is_prod else ("%d" % int(round(pop))))


class _FoodWebCanvas extends Control:
	signal node_clicked(species_id: String)

	var sim: SimulationManager
	var is_forscher: bool = false
	var pulse_time: float = 0.0
	var selected_id: String = ""
	var _node_rects: Dictionary = {} # species_id -> Rect2

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			for sid in _node_rects.keys():
				if (_node_rects[sid] as Rect2).has_point(event.position):
					emit_signal("node_clicked", sid)
					return
			# Klick ins Leere setzt Auswahl zurück
			if not selected_id.is_empty():
				emit_signal("node_clicked", "")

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
			"secondary": h * 0.18,
			"primary": h * 0.52,
			"producer": h * 0.85,
		}
		var tier_labels := {
			"secondary": "Sekundärkonsumenten" if is_forscher else "Räuber",
			"primary": "Primärkonsumenten" if is_forscher else "Pflanzen- / Allesfresser",
			"producer": "Produzenten" if is_forscher else "Pflanzen / Nahrung",
		}

		# Sanfte Ebenen-Bänder + klare Überschriften oben links je Ebene (ohne Karten zu überdecken!)
		for tkey in ["secondary", "primary", "producer"]:
			var y := float(row_y[tkey])
			var band_top := y - 50.0
			draw_rect(Rect2(6.0, band_top, w - 12.0, 96.0), Color(0.91, 0.95, 0.92, 0.55), true)
			draw_string(font, Vector2(14.0, band_top + 15.0), str(tier_labels[tkey]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.32, 0.42, 0.37))

		# Positionen der 6 Knoten berechnen (garantierter Abstand ohne Überlappung!)
		var centers: Dictionary = {}
		var gap_x := 28.0
		var card_h := 54.0
		for tkey in ["secondary", "primary", "producer"]:
			var arr: Array = tiers[tkey]
			var count := arr.size()
			if count <= 0:
				continue
			var card_w := clampf((w - 36.0 - gap_x * float(count - 1)) / float(count), 118.0, 185.0)
			var total_w := card_w * float(count) + gap_x * float(count - 1)
			var start_x := (w - total_w) * 0.5
			for i in range(count):
				var sp: Dictionary = arr[i]
				var sid := str(sp["id"])
				var cx := start_x + card_w * 0.5 + float(i) * (card_w + gap_x)
				var cy := float(row_y[tkey]) + 8.0
				centers[sid] = Vector2(cx, cy)
				_node_rects[sid] = Rect2(cx - card_w * 0.5, cy - card_h * 0.5, card_w, card_h)

		# Prüfen, welche Knoten mit dem ausgewählten Knoten direkt verbunden sind
		var connected_ids: Dictionary = {}
		if not selected_id.is_empty():
			connected_ids[selected_id] = true
			for sp in sim.species_list:
				var cid := str(sp["id"])
				for edge in sp.get("eats", []):
					var fid := str(edge["target"])
					if cid == selected_id or fid == selected_id:
						connected_ids[cid] = true
						connected_ids[fid] = true

		# 1) Support-Pfeile (z.B. Wildblumen -> Gras & Klee)
		for sp in sim.species_list:
			var from_id := str(sp["id"])
			for sup in sp.get("supports", []):
				var to_id := str(sup.get("target", ""))
				if _node_rects.has(from_id) and _node_rects.has(to_id):
					var is_rel := selected_id.is_empty() or from_id == selected_id or to_id == selected_id
					var r1: Rect2 = _node_rects[from_id]
					var r2: Rect2 = _node_rects[to_id]
					var p_start := _rect_edge_point(r1, r2.get_center(), 3.0)
					var p_end := _rect_edge_point(r2, r1.get_center(), 3.0)
					var col := Color(0.24, 0.66, 0.36, 0.85 if is_rel else 0.16)
					_draw_arrow(p_start, p_end, col, 2.4 if is_rel else 1.4)

		# 2) Nahrungs-Pfeile (exakt von Kartenrand zu Kartenrand!)
		for consumer in sim.species_list:
			var cid := str(consumer["id"])
			if not _node_rects.has(cid):
				continue
			for edge in consumer.get("eats", []):
				var fid := str(edge["target"])
				if not _node_rects.has(fid):
					continue
				var r_from: Rect2 = _node_rects[fid]
				var r_to: Rect2 = _node_rects[cid]
				var start_pt := _rect_edge_point(r_from, r_to.get_center(), 3.0)
				var end_pt := _rect_edge_point(r_to, r_from.get_center(), 4.0)
				if start_pt.distance_to(end_pt) < 8.0:
					continue

				var col := Color(0.36, 0.46, 0.41, 0.72)
				var thick := 2.2
				if not selected_id.is_empty():
					if cid == selected_id:
						# Nahrung, die das gewählte Tier frisst -> klar GRÜN
						col = Color(0.16, 0.62, 0.34, 0.96)
						thick = 3.6 + sin(pulse_time) * 0.5
					elif fid == selected_id:
						# Räuber, der das gewählte Tier frisst -> klar ROT/ORANGE
						col = Color(0.84, 0.32, 0.22, 0.96)
						thick = 3.6 + sin(pulse_time) * 0.5
					else:
						# Unbeteiligte Pfeile dezent ausblenden!
						col = Color(0.62, 0.67, 0.64, 0.16)
						thick = 1.4
				elif float(sim.populations.get(fid, 0.0)) < 1.0 or float(sim.populations.get(cid, 0.0)) < 1.0:
					col = Color(0.65, 0.68, 0.66, 0.40)
					thick = 1.5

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
			var dimmed := (not selected_id.is_empty() and not connected_ids.has(sid))

			var bg := Color(1.0, 1.0, 1.0, 0.45 if dimmed else 0.98)
			if pop < 0.5:
				bg = Color(0.92, 0.90, 0.90, 0.45 if dimmed else 0.95)
			var border_col := Color(col.r, col.g, col.b, 0.35 if dimmed else 1.0)
			var border_w := 3.6 if sid == selected_id else (1.5 if dimmed else 2.2)

			draw_rect(r, bg, true)
			draw_rect(Rect2(r.position.x, r.position.y, 7.0, r.size.y), border_col, true)
			draw_rect(r, border_col, false, border_w)

			var arrow_txt := "="
			var arrow_col := Color(0.42, 0.47, 0.44)
			if trend > 0.12:
				arrow_txt = "+"
				arrow_col = Color(0.16, 0.58, 0.28)
			elif trend < -0.12:
				arrow_txt = "-"
				arrow_col = Color(0.80, 0.24, 0.20)
			if dimmed:
				arrow_col.a = 0.35

			var txt_col := Color(UITheme.COL_TEXT.r, UITheme.COL_TEXT.g, UITheme.COL_TEXT.b, 0.42 if dimmed else 1.0)
			var mut_col := Color(UITheme.COL_TEXT_MUTED.r, UITheme.COL_TEXT_MUTED.g, UITheme.COL_TEXT_MUTED.b, 0.42 if dimmed else 1.0)
			var val_str := ("%d %%" % int(round(pop))) if is_prod else ("%d" % int(round(pop)))

			draw_string(font, Vector2(r.position.x + 13.0, r.position.y + 22.0), str(sp["name"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 18.0, 14, txt_col)
			draw_string(font, Vector2(r.position.x + 13.0, r.position.y + 42.0), "Bestand: %s" % val_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, mut_col)
			draw_string(font, Vector2(r.position.x + r.size.x - 22.0, r.position.y + 42.0), arrow_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, arrow_col)

	func _rect_edge_point(rect: Rect2, toward: Vector2, margin: float = 2.0) -> Vector2:
		var c := rect.get_center()
		var d := toward - c
		if d.length_squared() < 0.0001:
			return c
		var hw := rect.size.x * 0.5 + margin
		var hh := rect.size.y * 0.5 + margin
		var tx := hw / absf(d.x) if absf(d.x) > 0.0001 else 1e9
		var ty := hh / absf(d.y) if absf(d.y) > 0.0001 else 1e9
		return c + d * minf(tx, ty)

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
