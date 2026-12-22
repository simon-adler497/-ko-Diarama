class_name ReflectionCard
extends PanelContainer

## Reflexions-Karte (erreichbar nach Aufgaben-Abschluss oder jederzeit über "Auswertung"):
## - Kompaktes Mini-Verlaufsdiagramm & Endbestände
## - Vorhersage-Treffer & sprachangepasster Merksatz (Entdecker / Forscher)
## - 2 kurze Reflexionsfragen mit optionalen Freitextfeldern (werden mit ins PNG gerendert!)
## - Button "Als Bild speichern (PNG)" (Desktop save_png + Web JavaScriptBridge Download)

signal closed()

var _title_lbl: Label
var _stats_lbl: Label
var _mini_graph: GraphRenderer
var _counts_grid: GridContainer
var _merksatz_lbl: Label
var _q1_lbl: Label
var _q1_edit: TextEdit
var _q2_lbl: Label
var _q2_edit: TextEdit
var _status_lbl: Label
var _save_btn: Button
var _close_btn: Button
var _habitat_id: String = "wiese"


func _ready() -> void:
	custom_minimum_size = Vector2(680, 560)
	add_theme_stylebox_override("panel", UITheme.make_box(Color(0.99, 0.995, 0.985, 0.99), UITheme.COL_ACCENT, 16, 2, 18, 16))

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	# Kopfzeile
	var top := HBoxContainer.new()
	root.add_child(top)
	_title_lbl = Label.new()
	_title_lbl.text = "Auswertung & Reflexions-Karte"
	_title_lbl.add_theme_font_size_override("font_size", 20)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title_lbl)

	_close_btn = Button.new()
	_close_btn.text = "✕ Schließen"
	_close_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		visible = false
		emit_signal("closed")
	)
	top.add_child(_close_btn)

	# Obere Reihe: Mini-Diagramm + Endbestände
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 12)
	root.add_child(mid)

	_mini_graph = GraphRenderer.new()
	_mini_graph.compact_mode = true
	_mini_graph.custom_minimum_size = Vector2(360, 150)
	_mini_graph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(_mini_graph)

	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(245, 0)
	right_col.add_theme_constant_override("separation", 6)
	mid.add_child(right_col)

	_stats_lbl = Label.new()
	_stats_lbl.add_theme_font_size_override("font_size", 14)
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right_col.add_child(_stats_lbl)

	_counts_grid = GridContainer.new()
	_counts_grid.columns = 2
	_counts_grid.add_theme_constant_override("h_separation", 8)
	_counts_grid.add_theme_constant_override("v_separation", 4)
	right_col.add_child(_counts_grid)

	# Merksatz-Box
	var merk_box := PanelContainer.new()
	merk_box.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.91, 0.97, 0.92, 1.0), UITheme.COL_ACCENT, 10, 1, 12, 9))
	root.add_child(merk_box)

	_merksatz_lbl = Label.new()
	_merksatz_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_merksatz_lbl.add_theme_font_size_override("font_size", 14)
	merk_box.add_child(_merksatz_lbl)

	# 2 Reflexionsfragen + optionale Freitextfelder
	_q1_lbl = Label.new()
	_q1_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_q1_lbl.add_theme_font_size_override("font_size", 14)
	root.add_child(_q1_lbl)

	_q1_edit = TextEdit.new()
	_q1_edit.custom_minimum_size = Vector2(0, 56)
	_q1_edit.placeholder_text = "Optional: Notiere hier kurz deine Beobachtung (wird mit ins Bild gespeichert)..."
	_q1_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	root.add_child(_q1_edit)

	_q2_lbl = Label.new()
	_q2_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_q2_lbl.add_theme_font_size_override("font_size", 14)
	root.add_child(_q2_lbl)

	_q2_edit = TextEdit.new()
	_q2_edit.custom_minimum_size = Vector2(0, 56)
	_q2_edit.placeholder_text = "Optional: Deine Antwort für Heft oder Tablet..."
	_q2_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	root.add_child(_q2_edit)

	# Fußzeile mit PNG-Export
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	root.add_child(foot)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	foot.add_child(_status_lbl)

	_save_btn = Button.new()
	_save_btn.text = "📷 Als Bild speichern (PNG)"
	UITheme.style_accent_button(_save_btn, UITheme.COL_ACCENT)
	_save_btn.pressed.connect(_on_save_png_pressed)
	foot.add_child(_save_btn)


func populate(sim: SimulationManager, is_forscher: bool, banner_msg: String = "") -> void:
	if sim == null or sim.habitat.is_empty():
		return
	var hab := sim.habitat
	_habitat_id = str(hab.get("id", "wiese"))
	var hname := str(hab.get("name", ""))
	var level_lbl := "Forscher" if is_forscher else "Entdecker"
	_title_lbl.text = "Auswertung: %s (%s) – Tag %d" % [hname, level_lbl, int(floor(sim.sim_day))]

	_mini_graph.set_static_snapshot(sim.species_list, sim.history)

	var env_cfg: Dictionary = hab.get("env_factor", {})
	var env_name := HabitatData.get_localized(env_cfg, "name", is_forscher)
	var pred_line := "Vorhersagen: noch keine geprüft"
	if sim.predictions_total > 0:
		pred_line = "Vorhersagen: %d von %d Treffer" % [sim.predictions_correct, sim.predictions_total]
	var header_extra := (banner_msg + "\n") if not banner_msg.is_empty() else ""
	_stats_lbl.text = "%s%s: %d %%\n%s" % [header_extra, env_name, int(round(sim.env_value)), pred_line]

	for c in _counts_grid.get_children():
		c.queue_free()
	for sp in sim.species_list:
		var sid := str(sp["id"])
		var val := float(sim.populations.get(sid, 0.0))
		var unit := " %" if sp.get("tier", "") == "producer" else ""
		var chip := Label.new()
		chip.text = "● %s: %d%s" % [str(sp["name"]), int(round(val)), unit]
		chip.add_theme_font_size_override("font_size", 13)
		chip.add_theme_color_override("font_color", Color.html(str(sp.get("color", "#333333"))).darkened(0.18))
		_counts_grid.add_child(chip)

	var merk := HabitatData.get_localized(hab, "merksatz", is_forscher)
	_merksatz_lbl.text = "Merksatz: " + merk

	var q_key := "reflection_questions_forscher" if is_forscher else "reflection_questions_entdecker"
	var qs: Array = hab.get(q_key, [])
	_q1_lbl.text = "1. " + (str(qs[0]) if qs.size() > 0 else "Was hast du beobachtet?")
	_q2_lbl.text = "2. " + (str(qs[1]) if qs.size() > 1 else "Was nimmst du für den Unterricht mit?")
	_status_lbl.text = ""


func _on_save_png_pressed() -> void:
	AudioMgr.play_sfx("click")
	_save_btn.disabled = true
	_status_lbl.text = "Erstelle PNG-Bild..."

	# Kurz warten, damit UI sauber gerendert ist (ohne Cursor/Status-Flackern)
	await RenderingServer.frame_post_draw

	var vp_img := get_viewport().get_texture().get_image()
	if vp_img == null:
		_status_lbl.text = "Fehler beim Erstellen des Bildes."
		_save_btn.disabled = false
		return

	var rect := get_global_rect()
	var scale_vec := Vector2(vp_img.get_width(), vp_img.get_height()) / get_viewport_rect().size
	var crop_rect := Rect2i(
		int(clampf(rect.position.x * scale_vec.x, 0.0, float(vp_img.get_width() - 1))),
		int(clampf(rect.position.y * scale_vec.y, 0.0, float(vp_img.get_height() - 1))),
		int(clampf(rect.size.x * scale_vec.x, 1.0, float(vp_img.get_width()))),
		int(clampf(rect.size.y * scale_vec.y, 1.0, float(vp_img.get_height())))
	)
	crop_rect.size.x = mini(crop_rect.size.x, vp_img.get_width() - crop_rect.position.x)
	crop_rect.size.y = mini(crop_rect.size.y, vp_img.get_height() - crop_rect.position.y)

	var card_img := vp_img.get_region(crop_rect)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var filename := "oeko_diorama_%s_%s.png" % [_habitat_id, stamp]

	if OS.has_feature("web"):
		var png_buf := card_img.save_png_to_buffer()
		JavaScriptBridge.download_buffer(png_buf, filename, "image/png")
		_status_lbl.text = "PNG-Download gestartet: %s" % filename
	else:
		var dir_path := "user://auswertungen"
		DirAccess.make_dir_recursive_absolute(dir_path)
		var out_path := dir_path + "/" + filename
		var err := card_img.save_png(out_path)
		if err == OK:
			var abs_path := ProjectSettings.globalize_path(out_path)
			_status_lbl.text = "Gespeichert: %s" % abs_path
		else:
			_status_lbl.text = "Konnte PNG nicht speichern (Code %d)." % err

	AudioMgr.play_sfx("success")
	_save_btn.disabled = false
