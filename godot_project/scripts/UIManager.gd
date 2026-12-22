class_name UIManager
extends CanvasLayer

## Zentrale UI-Steuerung für 'Öko-Diorama 3D: Lebensräume entdecken'.
## Streng kindgerecht (Klasse 5/6), responsiv für 16:9-Beamer & 4:3-iPad,
## mit Sprachumschalter 'Entdecker' / 'Forscher' (ohne Emojis / ohne G/M-Begriffe).

signal habitat_selected(habitat_id: String, unused_challenge: Dictionary)
signal species_focus_requested(species_id: String)

var sim: SimulationManager
var is_forscher: bool = false
var prediction_stop_enabled: bool = true

var _root: Control
var _start_menu: Control
var _hud: Control
var _start_col: VBoxContainer
var _top_bar: PanelContainer
var _top_bar_box: HBoxContainer
var _left_panel: PanelContainer
var _right_panel: PanelContainer
var _left_toggle_btn: Button
var _right_toggle_btn: Button
var _left_visible: bool = true
var _right_visible: bool = true
var _start_cards_grid: GridContainer

# Kopfzeile
var _habitat_title_lbl: Label
var _play_btn: Button
var _speed_btns: Dictionary = {}
var _day_lbl: Label
var _entdecker_btn: Button
var _forscher_btn: Button
var _pred_toggle_btn: Button
var _foodweb_btn: Button
var _audio_mute_btn: Button
var _audio_popover: PanelContainer
var _sfx_slider: HSlider
var _animal_slider: HSlider
var _amb_slider: HSlider

# Linke Steuerleiste
var _env_name_lbl: Label
var _env_info_lbl: Label
var _env_val_lbl: Label
var _env_bar: ProgressBar
var _env_slider: HSlider
var _events_grid: GridContainer
var _event_buttons: Dictionary = {} # event_id -> Button
var _adjust_section: VBoxContainer
var _adjust_rows: VBoxContainer
var _forscher_section: VBoxContainer

# Rechte Infoleiste
var _graph: GraphRenderer
var _graph_scroll: HScrollBar
var _graph_live_btn: Button
var _legend_box: GridContainer
var _legend_counts: Dictionary = {} # species_id -> Label
var _pred_banner: PanelContainer
var _pred_banner_lbl: Label
var _event_toast: PanelContainer
var _event_toast_lbl: Label

# Steckbrief (unten Mitte)
var _species_card: PanelContainer
var _sp_name_lbl: Label
var _sp_role_lbl: Label
var _sp_eats_lbl: Label
var _sp_eaten_lbl: Label
var _sp_fact_lbl: Label
var _sp_status_lbl: Label
var _sp_energy_bar: ProgressBar
var _selected_agent: Agent3D = null

# Modale Overlays
var _modal_dimmer: ColorRect
var _foodweb_overlay: FoodWebOverlay
var _reflection_card: ReflectionCard
var _prediction_dialog: PanelContainer
var _pred_title_lbl: Label
var _pred_q_lbl: Label
var _pred_btn_up: Button
var _pred_btn_same: Button
var _pred_btn_down: Button
var _pending_event_id: String = ""
var _was_running_before_pred: bool = false

var _result_dialog: PanelContainer
var _res_title_lbl: Label
var _res_body_lbl: Label
var _res_action_btn: Button
var _res_reflection_btn: Button


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.name = "UIRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UITheme.build_theme()
	add_child(_root)

	_build_hud()
	_build_overlays()
	_build_start_menu()

	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()

	_hud.visible = false
	_start_menu.visible = true


func bind_simulation(simulation: SimulationManager) -> void:
	sim = simulation
	sim.state_updated.connect(_on_sim_state_updated)
	sim.history_recorded.connect(func(_pt): _graph.on_new_history_point())
	sim.event_started.connect(_on_event_started)
	sim.prediction_ready.connect(_on_prediction_ready)
	sim.ecosystem_alert.connect(_on_ecosystem_alert)
	AudioMgr.mute_changed.connect(_sync_audio_ui)


# ==============================================================================
# STARTMENÜ (Direkt: Lebensräume entdecken, ohne Aufgaben-/Challenge-Modus)
# ==============================================================================
func _build_start_menu() -> void:
	_start_menu = PanelContainer.new()
	_start_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_menu.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.91, 0.96, 0.94, 0.98), Color.TRANSPARENT, 0, 0, 24, 20))
	_root.add_child(_start_menu)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_start_menu.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	_start_col = VBoxContainer.new()
	_start_col.custom_minimum_size = Vector2(880, 0)
	_start_col.add_theme_constant_override("separation", 16)
	center.add_child(_start_col)

	var title := Label.new()
	title.text = "Öko-Diorama 3D: Lebensräume entdecken"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.12, 0.34, 0.22))
	_start_col.add_child(title)

	var sub := Label.new()
	sub.text = "Wähle einen Lebensraum, erforsche das Nahrungsnetz in 3D und beobachte die Veränderungen!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	_start_col.add_child(sub)

	# Sprach-Umschalter im Startmenü
	var top_controls := HBoxContainer.new()
	top_controls.alignment = BoxContainer.ALIGNMENT_CENTER
	top_controls.add_theme_constant_override("separation", 12)
	_start_col.add_child(top_controls)

	var lvl_lbl := Label.new()
	lvl_lbl.text = "Sprache:"
	top_controls.add_child(lvl_lbl)

	var b_ent := Button.new()
	b_ent.name = "StartEntdeckerBtn"
	b_ent.text = "Entdecker"
	b_ent.pressed.connect(func():
		AudioMgr.play_sfx("click")
		set_forscher_mode(false)
		_refresh_start_menu()
	)
	top_controls.add_child(b_ent)

	var b_for := Button.new()
	b_for.name = "StartForscherBtn"
	b_for.text = "Forscher"
	b_for.pressed.connect(func():
		AudioMgr.play_sfx("click")
		set_forscher_mode(true)
		_refresh_start_menu()
	)
	top_controls.add_child(b_for)

	_start_cards_grid = GridContainer.new()
	_start_cards_grid.columns = 2
	_start_cards_grid.add_theme_constant_override("h_separation", 16)
	_start_cards_grid.add_theme_constant_override("v_separation", 16)
	_start_col.add_child(_start_cards_grid)

	_refresh_start_menu()


func show_start_menu() -> void:
	if sim:
		sim.is_running = false
	_close_all_modals()
	_hud.visible = false
	_start_menu.visible = true
	_refresh_start_menu()


func _refresh_start_menu() -> void:
	var b_ent := _start_menu.find_child("StartEntdeckerBtn", true, false) as Button
	var b_for := _start_menu.find_child("StartForscherBtn", true, false) as Button
	if b_ent and b_for:
		if is_forscher:
			UITheme.style_accent_button(b_for, UITheme.COL_INFO)
			_reset_button_style(b_ent)
		else:
			UITheme.style_accent_button(b_ent, UITheme.COL_INFO)
			_reset_button_style(b_for)

	for c in _start_cards_grid.get_children():
		c.queue_free()

	var habitats := HabitatData.get_available_habitats()
	for hab in habitats:
		_start_cards_grid.add_child(_make_habitat_card(hab))


func _make_habitat_card(hab: Dictionary) -> Control:
	var accent := Color.html(str(hab.get("card_color", "#4FA83B")))
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(400, 190)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_CARD, accent, 14, 2, 16, 14))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	box.add_child(header)

	var dot := ColorRect.new()
	dot.color = accent
	dot.custom_minimum_size = Vector2(12, 22)
	header.add_child(dot)

	var title := Label.new()
	title.text = str(hab.get("name", ""))
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", accent.darkened(0.25))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var env_badge := Label.new()
	var env_name := HabitatData.get_localized(hab.get("env_factor", {}), "name", is_forscher)
	env_badge.text = env_name
	env_badge.add_theme_font_size_override("font_size", 12)
	env_badge.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	header.add_child(env_badge)

	var desc := Label.new()
	desc.text = HabitatData.get_localized(hab, "subtitle", is_forscher)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14)
	box.add_child(desc)

	var hid := str(hab["id"])
	var sp_names: Array[String] = []
	for sp in hab.get("species", []):
		sp_names.append(str(sp["name"]))
	var sp_lbl := Label.new()
	sp_lbl.text = "Arten: " + ", ".join(sp_names)
	sp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sp_lbl.add_theme_font_size_override("font_size", 12)
	sp_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	box.add_child(sp_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)

	var start_btn := Button.new()
	start_btn.text = "Lebensraum „%s“ entdecken" % str(hab["name"])
	UITheme.style_accent_button(start_btn, accent)
	start_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_enter_habitat(hid)
	)
	box.add_child(start_btn)

	return card


func _enter_habitat(habitat_id: String) -> void:
	_start_menu.visible = false
	_hud.visible = true
	_close_all_modals()
	emit_signal("habitat_selected", habitat_id, {})


# ==============================================================================
# IN-GAME HUD
# ==============================================================================
func _build_hud() -> void:
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud)

	# 1. KOPFZEILE (Top Bar – kompakt & iPad-tauglich, damit rechts nichts abgeschnitten wird!)
	_top_bar = PanelContainer.new()
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_left = 8
	_top_bar.offset_right = -8
	_top_bar.offset_top = 6
	_top_bar.offset_bottom = 48
	_top_bar.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 10, 1, 7, 4))
	_hud.add_child(_top_bar)

	_top_bar_box = HBoxContainer.new()
	_top_bar_box.add_theme_constant_override("separation", 4)
	_top_bar.add_child(_top_bar_box)
	var tb := _top_bar_box

	var menu_btn := Button.new()
	menu_btn.text = "Menü"
	menu_btn.tooltip_text = "Zur Lebensraum-Auswahl"
	menu_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		show_start_menu()
	)
	tb.add_child(menu_btn)

	_habitat_title_lbl = Label.new()
	_habitat_title_lbl.text = "Wiese"
	_habitat_title_lbl.add_theme_font_size_override("font_size", 14)
	tb.add_child(_habitat_title_lbl)

	tb.add_child(VSeparator.new())

	_play_btn = Button.new()
	_play_btn.text = "Start"
	_play_btn.pressed.connect(_on_toggle_play)
	tb.add_child(_play_btn)

	var reset_btn := Button.new()
	reset_btn.text = "Reset"
	reset_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		if sim:
			sim.reset_simulation()
			sim.is_running = true
			_graph.jump_to_live()
			_sync_play_button()
			_rebuild_habitat_controls()
	)
	tb.add_child(reset_btn)

	for spd in [1.0, 2.0, 4.0]:
		var s_val: float = spd
		var sb := Button.new()
		sb.text = "%dx" % int(s_val)
		sb.pressed.connect(func():
			AudioMgr.play_sfx("click")
			if sim:
				sim.speed_multiplier = s_val
				_sync_speed_buttons()
		)
		tb.add_child(sb)
		_speed_btns[s_val] = sb

	_day_lbl = Label.new()
	_day_lbl.text = "Tag 0"
	_day_lbl.custom_minimum_size = Vector2(52, 0)
	_day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_day_lbl.add_theme_font_size_override("font_size", 12)
	tb.add_child(_day_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.add_child(spacer)

	# Sprachschalter: EXAKT Entdecker / Forscher
	_entdecker_btn = Button.new()
	_entdecker_btn.text = "Entdecker"
	_entdecker_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		set_forscher_mode(false)
	)
	tb.add_child(_entdecker_btn)

	_forscher_btn = Button.new()
	_forscher_btn.text = "Forscher"
	_forscher_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		set_forscher_mode(true)
	)
	tb.add_child(_forscher_btn)

	tb.add_child(VSeparator.new())

	_pred_toggle_btn = Button.new()
	_pred_toggle_btn.text = "Vorhersage: An"
	_pred_toggle_btn.tooltip_text = "Vor einem Ereignis kurz anhalten und eine Vermutung abgeben"
	_pred_toggle_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		prediction_stop_enabled = not prediction_stop_enabled
		_pred_toggle_btn.text = "Vorhersage: An" if prediction_stop_enabled else "Vorhersage: Aus"
	)
	tb.add_child(_pred_toggle_btn)

	_foodweb_btn = Button.new()
	_foodweb_btn.text = "Nahrungsnetz"
	_foodweb_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_toggle_foodweb()
	)
	tb.add_child(_foodweb_btn)

	var refl_btn := Button.new()
	refl_btn.text = "Auswertung"
	refl_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		open_reflection_card("")
	)
	tb.add_child(refl_btn)

	_audio_mute_btn = Button.new()
	_audio_mute_btn.text = "Ton: An"
	_audio_mute_btn.tooltip_text = "Ton stummschalten / einschalten"
	_audio_mute_btn.pressed.connect(func():
		AudioMgr.toggle_mute()
		if not AudioMgr.muted:
			AudioMgr.play_sfx("click")
	)
	tb.add_child(_audio_mute_btn)

	var audio_cfg_btn := Button.new()
	audio_cfg_btn.text = "Regler"
	audio_cfg_btn.tooltip_text = "Lautstärke für Klick-, Tier- und Naturgeräusche"
	audio_cfg_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_audio_popover.visible = not _audio_popover.visible
	)
	tb.add_child(audio_cfg_btn)

	_apply_topbar_compact_style(12)

	# 2. LINKE LEISTE (kompakt & ohne Scrollen; Ereignisse wieder untereinander)
	_left_panel = PanelContainer.new()
	_left_panel.anchor_left = 0.0
	_left_panel.anchor_right = 0.0
	_left_panel.anchor_top = 0.0
	_left_panel.anchor_bottom = 1.0
	_left_panel.offset_left = 8
	_left_panel.offset_right = 266
	_left_panel.offset_top = 54
	_left_panel.offset_bottom = -8
	_left_panel.clip_contents = true
	_left_panel.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 10, 1, 8, 6))
	_hud.add_child(_left_panel)

	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_left_panel.add_child(left_scroll)

	var left_box := VBoxContainer.new()
	left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_box.add_theme_constant_override("separation", 4)
	left_scroll.add_child(left_box)

	var env_hdr := HBoxContainer.new()
	env_hdr.add_theme_constant_override("separation", 4)
	left_box.add_child(env_hdr)
	_env_name_lbl = Label.new()
	_env_name_lbl.text = "Bodenfeuchte"
	_env_name_lbl.add_theme_font_size_override("font_size", 13)
	_env_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_env_name_lbl.clip_text = true
	_env_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_env_name_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	env_hdr.add_child(_env_name_lbl)

	_env_info_lbl = Label.new()
	_env_info_lbl.text = "(i)"
	_env_info_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	_env_info_lbl.add_theme_font_size_override("font_size", 12)
	_env_info_lbl.add_theme_color_override("font_color", UITheme.COL_INFO)
	env_hdr.add_child(_env_info_lbl)

	_env_val_lbl = Label.new()
	_env_val_lbl.text = "65 %"
	_env_val_lbl.add_theme_font_size_override("font_size", 13)
	env_hdr.add_child(_env_val_lbl)

	_env_bar = ProgressBar.new()
	_env_bar.min_value = 0.0
	_env_bar.max_value = 100.0
	_env_bar.value = 65.0
	_env_bar.show_percentage = false
	_env_bar.custom_minimum_size = Vector2(0, 10)
	left_box.add_child(_env_bar)

	_env_slider = HSlider.new()
	_env_slider.min_value = 5.0
	_env_slider.max_value = 100.0
	_env_slider.step = 1.0
	_env_slider.value_changed.connect(func(v: float):
		if sim:
			sim.set_env_value(v)
	)
	left_box.add_child(_env_slider)

	left_box.add_child(HSeparator.new())

	var ev_hdr := Label.new()
	ev_hdr.text = "Ereignisse & Maßnahmen"
	ev_hdr.add_theme_font_size_override("font_size", 13)
	left_box.add_child(ev_hdr)

	# Ereignisse & Maßnahmen untereinander (1 Spalte, kompakt)
	_events_grid = GridContainer.new()
	_events_grid.columns = 1
	_events_grid.add_theme_constant_override("v_separation", 3)
	left_box.add_child(_events_grid)

	# Direkte +/- Bestandsanpassung (kompakte Zeilen)
	_adjust_section = VBoxContainer.new()
	_adjust_section.add_theme_constant_override("separation", 2)
	left_box.add_child(_adjust_section)
	_adjust_section.add_child(HSeparator.new())
	var adj_lbl := Label.new()
	adj_lbl.text = "Bestände direkt verändern"
	adj_lbl.add_theme_font_size_override("font_size", 13)
	_adjust_section.add_child(adj_lbl)
	_adjust_rows = VBoxContainer.new()
	_adjust_rows.add_theme_constant_override("separation", 2)
	_adjust_section.add_child(_adjust_rows)

	# Forscher-Schieberegler mit Info-Hover (kompakt ohne Scrollen)
	_forscher_section = VBoxContainer.new()
	_forscher_section.add_theme_constant_override("separation", 2)
	left_box.add_child(_forscher_section)
	_build_forscher_sliders()

	# 4. RECHTE LEISTE (exakt gleich hoch wie die linke Leiste; Diagramm behält ausgewogene Höhe)
	_right_panel = PanelContainer.new()
	_right_panel.anchor_left = 1.0
	_right_panel.anchor_right = 1.0
	_right_panel.anchor_top = 0.0
	_right_panel.anchor_bottom = 1.0
	_right_panel.offset_left = -316
	_right_panel.offset_right = -8
	_right_panel.offset_top = 54
	_right_panel.offset_bottom = -8
	_right_panel.clip_contents = true
	_right_panel.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 10, 1, 8, 6))
	_hud.add_child(_right_panel)

	var right_box := VBoxContainer.new()
	right_box.add_theme_constant_override("separation", 5)
	_right_panel.add_child(right_box)

	var g_hdr := Label.new()
	g_hdr.text = "Bestandsverlauf (live)"
	g_hdr.add_theme_font_size_override("font_size", 14)
	right_box.add_child(g_hdr)

	_graph = GraphRenderer.new()
	_graph.custom_minimum_size = Vector2(270, 290)
	_graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph.scroll_state_changed.connect(_on_graph_scroll_state_changed)
	right_box.add_child(_graph)

	# Zeit-Scrollbar unter dem Diagramm + Live-Button
	var scroll_row := HBoxContainer.new()
	scroll_row.add_theme_constant_override("separation", 5)
	right_box.add_child(scroll_row)

	_graph_scroll = HScrollBar.new()
	_graph_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_graph_scroll.custom_minimum_size = Vector2(0, 14)
	_graph_scroll.min_value = 0.0
	_graph_scroll.max_value = 1.0
	_graph_scroll.page = 1.0
	_graph_scroll.tooltip_text = "Nach links schieben, um frühere Tage anzuschauen"
	_graph_scroll.value_changed.connect(func(v: float):
		_graph.set_scroll_index(int(round(v)))
	)
	scroll_row.add_child(_graph_scroll)

	_graph_live_btn = Button.new()
	_graph_live_btn.text = "Live"
	_graph_live_btn.custom_minimum_size = Vector2(42, 0)
	_graph_live_btn.add_theme_font_size_override("font_size", 11)
	_graph_live_btn.tooltip_text = "Zurück zum aktuellen Tag springen"
	_graph_live_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_graph.jump_to_live()
	)
	scroll_row.add_child(_graph_live_btn)

	var leg_hint := Label.new()
	leg_hint.text = "Über Diagramm oder Liste fahren, um Linien zu erkennen:"
	leg_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	leg_hint.add_theme_font_size_override("font_size", 10)
	leg_hint.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	right_box.add_child(leg_hint)

	_legend_box = GridContainer.new()
	_legend_box.columns = 1
	_legend_box.add_theme_constant_override("v_separation", 2)
	right_box.add_child(_legend_box)

	var edge_norm := UITheme.make_box(Color(0.93, 0.95, 0.93, 1.0), UITheme.COL_BORDER, 7, 1, 6, 3)
	var edge_hov := UITheme.make_box(Color(0.86, 0.92, 0.88, 1.0), UITheme.COL_ACCENT, 7, 2, 6, 3)

	# Ein-/Ausblend-Buttons für linke & rechte Spalte (super praktisch auf iPad & Beamer!)
	_left_toggle_btn = Button.new()
	_left_toggle_btn.text = "<"
	_left_toggle_btn.tooltip_text = "Linke Leiste ausblenden / einblenden"
	_left_toggle_btn.add_theme_font_size_override("font_size", 12)
	_left_toggle_btn.add_theme_stylebox_override("normal", edge_norm)
	_left_toggle_btn.add_theme_stylebox_override("hover", edge_hov)
	_left_toggle_btn.anchor_left = 0.0
	_left_toggle_btn.anchor_right = 0.0
	_left_toggle_btn.anchor_top = 0.0
	_left_toggle_btn.anchor_bottom = 0.0
	_left_toggle_btn.offset_top = 56
	_left_toggle_btn.offset_bottom = 84
	_left_toggle_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_left_visible = not _left_visible
		_sync_sidebar_visibility()
	)
	_hud.add_child(_left_toggle_btn)

	_right_toggle_btn = Button.new()
	_right_toggle_btn.text = ">"
	_right_toggle_btn.tooltip_text = "Rechte Leiste ausblenden / einblenden"
	_right_toggle_btn.add_theme_font_size_override("font_size", 12)
	_right_toggle_btn.add_theme_stylebox_override("normal", edge_norm)
	_right_toggle_btn.add_theme_stylebox_override("hover", edge_hov)
	_right_toggle_btn.anchor_left = 1.0
	_right_toggle_btn.anchor_right = 1.0
	_right_toggle_btn.anchor_top = 0.0
	_right_toggle_btn.anchor_bottom = 0.0
	_right_toggle_btn.offset_top = 56
	_right_toggle_btn.offset_bottom = 84
	_right_toggle_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_right_visible = not _right_visible
		_sync_sidebar_visibility()
	)
	_hud.add_child(_right_toggle_btn)

	# 5. VORHERSAGE-TRACKING-BANNER & EVENT-TOAST (oben Mitte)
	_pred_banner = PanelContainer.new()
	_pred_banner.anchor_left = 0.5
	_pred_banner.anchor_right = 0.5
	_pred_banner.anchor_top = 0.0
	_pred_banner.anchor_bottom = 0.0
	_pred_banner.offset_left = -215
	_pred_banner.offset_right = 215
	_pred_banner.offset_top = 66
	_pred_banner.offset_bottom = 104
	_pred_banner.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.92, 0.96, 1.0, 0.95), UITheme.COL_INFO, 10, 2, 12, 6))
	_pred_banner.visible = false
	_hud.add_child(_pred_banner)

	_pred_banner_lbl = Label.new()
	_pred_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pred_banner_lbl.add_theme_font_size_override("font_size", 13)
	_pred_banner.add_child(_pred_banner_lbl)

	_event_toast = PanelContainer.new()
	_event_toast.anchor_left = 0.5
	_event_toast.anchor_right = 0.5
	_event_toast.anchor_top = 0.0
	_event_toast.anchor_bottom = 0.0
	_event_toast.offset_left = -215
	_event_toast.offset_right = 215
	_event_toast.offset_top = 110
	_event_toast.offset_bottom = 148
	_event_toast.add_theme_stylebox_override("panel", UITheme.make_box(Color(1.0, 0.96, 0.88, 0.96), UITheme.COL_WARN, 10, 2, 12, 6))
	_event_toast.visible = false
	_hud.add_child(_event_toast)

	_event_toast_lbl = Label.new()
	_event_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_toast_lbl.add_theme_font_size_override("font_size", 13)
	_event_toast.add_child(_event_toast_lbl)

	# 6. TIER- & PFLANZEN-STECKBRIEF (unten Mitte beim Anklicken im 3D-Raum)
	_species_card = PanelContainer.new()
	_species_card.anchor_left = 0.5
	_species_card.anchor_right = 0.5
	_species_card.anchor_top = 1.0
	_species_card.anchor_bottom = 1.0
	_species_card.offset_left = -225
	_species_card.offset_right = 225
	_species_card.offset_top = -228
	_species_card.offset_bottom = -12
	_species_card.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_CARD, UITheme.COL_ACCENT, 14, 2, 14, 10))
	_species_card.visible = false
	_hud.add_child(_species_card)

	var sc_box := VBoxContainer.new()
	sc_box.add_theme_constant_override("separation", 4)
	_species_card.add_child(sc_box)

	var sc_top := HBoxContainer.new()
	sc_box.add_child(sc_top)
	_sp_name_lbl = Label.new()
	_sp_name_lbl.add_theme_font_size_override("font_size", 18)
	_sp_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_top.add_child(_sp_name_lbl)

	var sc_close := Button.new()
	sc_close.text = "x"
	sc_close.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_species_card.visible = false
		_selected_agent = null
		if _graph:
			_graph.set_selected_species("")
	)
	sc_top.add_child(sc_close)

	_sp_role_lbl = Label.new()
	_sp_role_lbl.add_theme_font_size_override("font_size", 13)
	_sp_role_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	sc_box.add_child(_sp_role_lbl)

	_sp_eats_lbl = Label.new()
	_sp_eats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sp_eats_lbl.add_theme_font_size_override("font_size", 13)
	sc_box.add_child(_sp_eats_lbl)

	_sp_eaten_lbl = Label.new()
	_sp_eaten_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sp_eaten_lbl.add_theme_font_size_override("font_size", 13)
	sc_box.add_child(_sp_eaten_lbl)

	_sp_fact_lbl = Label.new()
	_sp_fact_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sp_fact_lbl.add_theme_font_size_override("font_size", 12)
	_sp_fact_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	sc_box.add_child(_sp_fact_lbl)

	var live_row := HBoxContainer.new()
	live_row.add_theme_constant_override("separation", 8)
	sc_box.add_child(live_row)

	_sp_status_lbl = Label.new()
	_sp_status_lbl.text = "Status: sucht Futter"
	_sp_status_lbl.add_theme_font_size_override("font_size", 13)
	_sp_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	live_row.add_child(_sp_status_lbl)

	var en_lbl := Label.new()
	en_lbl.text = "Energie:"
	en_lbl.add_theme_font_size_override("font_size", 12)
	live_row.add_child(en_lbl)

	_sp_energy_bar = ProgressBar.new()
	_sp_energy_bar.min_value = 0.0
	_sp_energy_bar.max_value = 100.0
	_sp_energy_bar.value = 75.0
	_sp_energy_bar.custom_minimum_size = Vector2(115, 16)
	live_row.add_child(_sp_energy_bar)

	# 7. TON-EINSTELLUNGS-POPOVER (als letztes Kind von _hud, damit Klicks/Regler über der rechten Leiste funktionieren!)
	_audio_popover = PanelContainer.new()
	_audio_popover.anchor_left = 1.0
	_audio_popover.anchor_right = 1.0
	_audio_popover.anchor_top = 0.0
	_audio_popover.anchor_bottom = 0.0
	_audio_popover.offset_left = -280
	_audio_popover.offset_right = -12
	_audio_popover.offset_top = 64
	_audio_popover.offset_bottom = 266
	_audio_popover.visible = false
	_audio_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	_audio_popover.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_CARD, UITheme.COL_INFO, 12, 2, 12, 10))
	_hud.add_child(_audio_popover)

	var ap_box := VBoxContainer.new()
	ap_box.add_theme_constant_override("separation", 6)
	_audio_popover.add_child(ap_box)

	var ap_hdr := HBoxContainer.new()
	ap_box.add_child(ap_hdr)
	var ap_title := Label.new()
	ap_title.text = "Ton-Einstellungen"
	ap_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ap_title.add_theme_font_size_override("font_size", 15)
	ap_hdr.add_child(ap_title)

	var ap_close := Button.new()
	ap_close.text = "x"
	ap_close.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_audio_popover.visible = false
	)
	ap_hdr.add_child(ap_close)

	var sfx_lbl := Label.new()
	sfx_lbl.text = "Klick- & Signal-Sounds"
	sfx_lbl.add_theme_font_size_override("font_size", 13)
	ap_box.add_child(sfx_lbl)

	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 1.0
	_sfx_slider.step = 0.05
	_sfx_slider.value = AudioMgr.sfx_volume
	_sfx_slider.value_changed.connect(func(v: float): AudioMgr.set_sfx_volume(v))
	ap_box.add_child(_sfx_slider)

	var ani_lbl := Label.new()
	ani_lbl.text = "Tiergeräusche (beim Anklicken)"
	ani_lbl.add_theme_font_size_override("font_size", 13)
	ap_box.add_child(ani_lbl)

	_animal_slider = HSlider.new()
	_animal_slider.min_value = 0.0
	_animal_slider.max_value = 1.0
	_animal_slider.step = 0.05
	_animal_slider.value = AudioMgr.animal_volume
	_animal_slider.value_changed.connect(func(v: float): AudioMgr.set_animal_volume(v))
	ap_box.add_child(_animal_slider)

	var amb_lbl := Label.new()
	amb_lbl.text = "Natur- & Hintergrundgeräusche"
	amb_lbl.add_theme_font_size_override("font_size", 13)
	ap_box.add_child(amb_lbl)

	_amb_slider = HSlider.new()
	_amb_slider.min_value = 0.0
	_amb_slider.max_value = 1.0
	_amb_slider.step = 0.05
	_amb_slider.value = AudioMgr.ambient_volume
	_amb_slider.value_changed.connect(func(v: float): AudioMgr.set_ambient_volume(v))
	ap_box.add_child(_amb_slider)


func _build_forscher_sliders() -> void:
	_forscher_section.add_child(HSeparator.new())
	var f_hdr := Label.new()
	f_hdr.text = "Forscher-Parameter"
	f_hdr.add_theme_font_size_override("font_size", 13)
	f_hdr.add_theme_color_override("font_color", UITheme.COL_INFO)
	_forscher_section.add_child(f_hdr)

	var defs := [
		[
			"Wachstumsrate",
			0.5, 1.8, 1.0,
			func(v: float): if sim: sim.param_growth_mult = v,
			"Bestimmt, wie schnell Pflanzen und Algen (Produzenten) nachwachsen. Höher = mehr Nahrungsgrundlage für alle Tiere."
		],
		[
			"Energiebedarf",
			0.6, 1.6, 1.0,
			func(v: float): if sim: sim.param_energy_need_mult = v,
			"Bestimmt, wie viel Nahrung die Tiere täglich zum Überleben brauchen. Höher = Tiere verhungern schneller bei Futterknappheit."
		],
		[
			"Jagdradius / -erfolg",
			0.6, 1.6, 1.0,
			func(v: float): if sim: sim.param_hunt_radius_mult = v,
			"Bestimmt, wie erfolgreich Räuber (Sekundärkonsumenten) ihre Beute finden und fangen."
		],
		[
			"Umwelt-Empfindlichkeit",
			0.4, 1.8, 1.0,
			func(v: float): if sim: sim.param_env_sensitivity_mult = v,
			"Bestimmt, wie stark Pflanzen und Tiere auf den Umweltfaktor (z. B. Bodenfeuchte oder Sauerstoff) reagieren."
		],
	]
	for d in defs:
		var tip_text: String = d[5]

		var hdr_row := HBoxContainer.new()
		hdr_row.add_theme_constant_override("separation", 4)
		_forscher_section.add_child(hdr_row)

		var lbl := Label.new()
		lbl.text = "%s: 100 %%" % d[0]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.tooltip_text = tip_text
		lbl.mouse_filter = Control.MOUSE_FILTER_STOP
		hdr_row.add_child(lbl)

		# Kleines (i) Info-Badge mit Hover-Erklärung
		var info_badge := Label.new()
		info_badge.text = "(i)"
		info_badge.tooltip_text = tip_text
		info_badge.mouse_filter = Control.MOUSE_FILTER_STOP
		info_badge.add_theme_font_size_override("font_size", 11)
		info_badge.add_theme_color_override("font_color", UITheme.COL_INFO)
		hdr_row.add_child(info_badge)

		var sl := HSlider.new()
		sl.min_value = d[1]
		sl.max_value = d[2]
		sl.step = 0.05
		sl.value = d[3]
		sl.tooltip_text = tip_text
		var title_str: String = d[0]
		var cb: Callable = d[4]
		sl.value_changed.connect(func(v: float):
			lbl.text = "%s: %d %%" % [title_str, int(round(v * 100.0))]
			cb.call(v)
		)
		_forscher_section.add_child(sl)


# ==============================================================================
# OVERLAYS & POPUPS
# ==============================================================================
func _build_overlays() -> void:
	_modal_dimmer = ColorRect.new()
	_modal_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_dimmer.color = Color(0.08, 0.14, 0.11, 0.42)
	_modal_dimmer.visible = false
	_root.add_child(_modal_dimmer)

	# 1. Nahrungsnetz-Overlay
	_foodweb_overlay = FoodWebOverlay.new()
	_foodweb_overlay.visible = false
	_foodweb_overlay.closed.connect(_sync_dimmer)
	_center_control(_foodweb_overlay)
	_root.add_child(_foodweb_overlay)

	# 2. Reflexions-Karte
	_reflection_card = ReflectionCard.new()
	_reflection_card.visible = false
	_reflection_card.closed.connect(_sync_dimmer)
	_center_control(_reflection_card)
	_root.add_child(_reflection_card)

	# 3. Vorhersage-Stopp-Popup (mit x und Abbrechen-Button!)
	_prediction_dialog = PanelContainer.new()
	_prediction_dialog.custom_minimum_size = Vector2(520, 240)
	_prediction_dialog.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_CARD, UITheme.COL_INFO, 14, 2, 18, 16))
	_prediction_dialog.visible = false
	_center_control(_prediction_dialog)
	_root.add_child(_prediction_dialog)

	var pbox := VBoxContainer.new()
	pbox.add_theme_constant_override("separation", 12)
	_prediction_dialog.add_child(pbox)

	var p_hdr := HBoxContainer.new()
	pbox.add_child(p_hdr)

	_pred_title_lbl = Label.new()
	_pred_title_lbl.text = "Vorhersage-Stopp"
	_pred_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pred_title_lbl.add_theme_font_size_override("font_size", 20)
	_pred_title_lbl.add_theme_color_override("font_color", UITheme.COL_INFO)
	p_hdr.add_child(_pred_title_lbl)

	var p_close_x := Button.new()
	p_close_x.text = "x"
	p_close_x.tooltip_text = "Fenster schließen, ohne das Ereignis auszulösen"
	p_close_x.pressed.connect(_cancel_prediction_dialog)
	p_hdr.add_child(p_close_x)

	_pred_q_lbl = Label.new()
	_pred_q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pred_q_lbl.add_theme_font_size_override("font_size", 16)
	pbox.add_child(_pred_q_lbl)

	var p_btns := HBoxContainer.new()
	p_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	p_btns.add_theme_constant_override("separation", 12)
	pbox.add_child(p_btns)

	_pred_btn_up = Button.new()
	_pred_btn_up.text = "Steigt"
	UITheme.style_accent_button(_pred_btn_up, UITheme.COL_ACCENT)
	_pred_btn_up.pressed.connect(func(): _submit_prediction("up"))
	p_btns.add_child(_pred_btn_up)

	_pred_btn_same = Button.new()
	_pred_btn_same.text = "Bleibt gleich"
	UITheme.style_accent_button(_pred_btn_same, UITheme.COL_INFO)
	_pred_btn_same.pressed.connect(func(): _submit_prediction("same"))
	p_btns.add_child(_pred_btn_same)

	_pred_btn_down = Button.new()
	_pred_btn_down.text = "Sinkt"
	UITheme.style_accent_button(_pred_btn_down, UITheme.COL_WARN)
	_pred_btn_down.pressed.connect(func(): _submit_prediction("down"))
	p_btns.add_child(_pred_btn_down)

	var p_bottom := HBoxContainer.new()
	p_bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	p_bottom.add_theme_constant_override("separation", 10)
	pbox.add_child(p_bottom)

	var skip_btn := Button.new()
	skip_btn.text = "Ohne Vorhersage auslösen"
	skip_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_prediction_dialog.visible = false
		_sync_dimmer()
		if sim and not _pending_event_id.is_empty():
			sim.trigger_event(_pending_event_id)
			_pending_event_id = ""
			sim.is_running = true
			_sync_play_button()
	)
	p_bottom.add_child(skip_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Abbrechen"
	cancel_btn.pressed.connect(_cancel_prediction_dialog)
	p_bottom.add_child(cancel_btn)

	# 4. Ergebnis-Dialog (Vorhersage-Vergleich)
	_result_dialog = PanelContainer.new()
	_result_dialog.custom_minimum_size = Vector2(520, 240)
	_result_dialog.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_CARD, UITheme.COL_ACCENT, 14, 2, 18, 16))
	_result_dialog.visible = false
	_center_control(_result_dialog)
	_root.add_child(_result_dialog)

	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 12)
	_result_dialog.add_child(rbox)

	_res_title_lbl = Label.new()
	_res_title_lbl.add_theme_font_size_override("font_size", 20)
	rbox.add_child(_res_title_lbl)

	_res_body_lbl = Label.new()
	_res_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_res_body_lbl.add_theme_font_size_override("font_size", 15)
	rbox.add_child(_res_body_lbl)

	var r_btns := HBoxContainer.new()
	r_btns.alignment = BoxContainer.ALIGNMENT_END
	r_btns.add_theme_constant_override("separation", 10)
	rbox.add_child(r_btns)

	_res_reflection_btn = Button.new()
	_res_reflection_btn.text = "Zur Reflexions-Karte"
	UITheme.style_accent_button(_res_reflection_btn, UITheme.COL_INFO)
	_res_reflection_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_result_dialog.visible = false
		open_reflection_card(_res_title_lbl.text)
	)
	r_btns.add_child(_res_reflection_btn)

	_res_action_btn = Button.new()
	_res_action_btn.text = "Weiter"
	UITheme.style_accent_button(_res_action_btn, UITheme.COL_ACCENT)
	_res_action_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_result_dialog.visible = false
		_sync_dimmer()
		if sim:
			sim.is_running = true
			_sync_play_button()
	)
	r_btns.add_child(_res_action_btn)


func _cancel_prediction_dialog() -> void:
	AudioMgr.play_sfx("click")
	_prediction_dialog.visible = false
	_pending_event_id = ""
	_sync_dimmer()
	if sim:
		sim.is_running = _was_running_before_pred
		_sync_play_button()


func _center_control(ctrl: Control) -> void:
	ctrl.anchor_left = 0.5
	ctrl.anchor_right = 0.5
	ctrl.anchor_top = 0.5
	ctrl.anchor_bottom = 0.5
	ctrl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ctrl.grow_vertical = Control.GROW_DIRECTION_BOTH


func _sync_dimmer() -> void:
	var any_open := (
		_foodweb_overlay.visible
		or _reflection_card.visible
		or _prediction_dialog.visible
		or _result_dialog.visible
	)
	_modal_dimmer.visible = any_open


func _close_all_modals() -> void:
	if _foodweb_overlay: _foodweb_overlay.visible = false
	if _reflection_card: _reflection_card.visible = false
	if _prediction_dialog: _prediction_dialog.visible = false
	if _result_dialog: _result_dialog.visible = false
	if _audio_popover: _audio_popover.visible = false
	if _species_card: _species_card.visible = false
	_pending_event_id = ""
	_sync_dimmer()


# ==============================================================================
# LEBENSRAUM-INITIALISIERUNG & SPRACHUMSCHALTER
# ==============================================================================
func on_habitat_loaded() -> void:
	if sim == null or sim.habitat.is_empty():
		return
	_selected_agent = null
	_species_card.visible = false
	_pred_banner.visible = false
	_event_toast.visible = false

	_graph.bind_simulation(sim)
	_foodweb_overlay.bind_simulation(sim, is_forscher)

	_rebuild_habitat_controls()
	set_forscher_mode(is_forscher)
	_sync_play_button()
	_sync_speed_buttons()
	_sync_audio_ui(AudioMgr.muted)
	_on_sim_state_updated()


func _rebuild_habitat_controls() -> void:
	var hab := sim.habitat
	_habitat_title_lbl.text = str(hab.get("name", ""))

	# Ereignis-Buttons kompakt im 2-Spalten-Raster aufbauen (ohne Emojis!)
	for c in _events_grid.get_children():
		c.queue_free()
	_event_buttons.clear()

	var compact_btn_norm := UITheme.make_box(Color(0.93, 0.95, 0.93, 1.0), UITheme.COL_BORDER, 7, 1, 6, 4)
	var compact_btn_hover := UITheme.make_box(Color(0.86, 0.92, 0.88, 1.0), UITheme.COL_ACCENT, 7, 2, 6, 4)
	var compact_btn_dis := UITheme.make_box(Color(0.88, 0.89, 0.88, 0.75), Color(0.80, 0.82, 0.80, 0.7), 7, 1, 6, 4)

	for ev in hab.get("events", []):
		var eid := str(ev["id"])
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_stylebox_override("normal", compact_btn_norm)
		btn.add_theme_stylebox_override("hover", compact_btn_hover)
		btn.add_theme_stylebox_override("disabled", compact_btn_dis)
		btn.text = _format_event_button_label(ev, 0.0)
		btn.tooltip_text = "%s – %s" % [str(ev.get("name", "")), HabitatData.get_localized(ev, "description", is_forscher)]
		var captured_id := eid
		btn.pressed.connect(func(): _on_event_button_pressed(captured_id))
		_events_grid.add_child(btn)
		_event_buttons[eid] = btn

	# +/- Bestandszeilen (kompakt ohne Scrollen)
	for c in _adjust_rows.get_children():
		c.queue_free()
	_adjust_section.visible = true
	_env_slider.visible = true

	var tiny_norm := UITheme.make_box(Color(0.93, 0.95, 0.93, 1.0), UITheme.COL_BORDER, 6, 1, 6, 1)
	var tiny_hover := UITheme.make_box(Color(0.86, 0.92, 0.88, 1.0), UITheme.COL_ACCENT, 6, 1, 6, 1)

	for sp in sim.species_list:
		var sid := str(sp["id"])
		var step_amt := 12.0 if sp.get("tier", "") == "producer" else (5.0 if sp.get("tier", "") == "primary" else 2.0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var nm := Label.new()
		nm.text = str(sp["name"])
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 12)
		row.add_child(nm)

		var b_minus := Button.new()
		b_minus.text = "-"
		b_minus.custom_minimum_size = Vector2(26, 22)
		b_minus.add_theme_font_size_override("font_size", 12)
		b_minus.add_theme_stylebox_override("normal", tiny_norm)
		b_minus.add_theme_stylebox_override("hover", tiny_hover)
		b_minus.pressed.connect(func():
			AudioMgr.play_sfx("click")
			sim.adjust_species(sid, -step_amt)
		)
		row.add_child(b_minus)

		var b_plus := Button.new()
		b_plus.text = "+"
		b_plus.custom_minimum_size = Vector2(26, 22)
		b_plus.add_theme_font_size_override("font_size", 12)
		b_plus.add_theme_stylebox_override("normal", tiny_norm)
		b_plus.add_theme_stylebox_override("hover", tiny_hover)
		b_plus.pressed.connect(func():
			AudioMgr.play_sfx("click")
			sim.adjust_species(sid, step_amt)
		)
		row.add_child(b_plus)
		_adjust_rows.add_child(row)

	# Legende rechts (noch kompakter: kleine Schrift, kleiner Info-Button, Hover-Highlight)
	for c in _legend_box.get_children():
		c.queue_free()
	_legend_counts.clear()

	var info_norm := UITheme.make_box(Color(0.93, 0.95, 0.93, 1.0), UITheme.COL_BORDER, 6, 1, 5, 1)
	var info_hover := UITheme.make_box(Color(0.86, 0.92, 0.88, 1.0), UITheme.COL_ACCENT, 6, 1, 5, 1)
	var chk_empty := StyleBoxEmpty.new()

	for sp in sim.species_list:
		var sid := str(sp["id"])
		var col := Color.html(str(sp.get("color", "#4FA83B")))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.mouse_filter = Control.MOUSE_FILTER_PASS

		var swatch := ColorRect.new()
		swatch.color = col
		swatch.custom_minimum_size = Vector2(9, 9)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)

		var chk := CheckBox.new()
		chk.button_pressed = true
		chk.text = str(sp["name"])
		chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chk.add_theme_font_size_override("font_size", 12)
		var dark_col := col.darkened(0.32)
		chk.add_theme_color_override("font_color", dark_col)
		chk.add_theme_color_override("font_pressed_color", dark_col)
		chk.add_theme_color_override("font_hover_color", dark_col.darkened(0.15))
		chk.add_theme_color_override("font_hover_pressed_color", dark_col.darkened(0.15))
		chk.add_theme_color_override("font_focus_color", dark_col)
		chk.add_theme_stylebox_override("normal", chk_empty)
		chk.add_theme_stylebox_override("hover", chk_empty)
		chk.add_theme_stylebox_override("pressed", chk_empty)
		chk.add_theme_stylebox_override("hover_pressed", chk_empty)
		chk.add_theme_stylebox_override("focus", chk_empty)
		chk.tooltip_text = "%s – im Diagramm hervorheben oder ein-/ausblenden" % str(sp["name"])
		chk.toggled.connect(func(on: bool):
			AudioMgr.play_sfx("click")
			_graph.set_species_visible(sid, on)
		)
		chk.mouse_entered.connect(func(): _graph.set_highlighted_species(sid))
		chk.mouse_exited.connect(func(): _graph.set_highlighted_species(""))
		row.add_child(chk)

		var cnt := Label.new()
		cnt.text = "0"
		cnt.custom_minimum_size = Vector2(36, 0)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cnt.add_theme_font_size_override("font_size", 11)
		cnt.mouse_filter = Control.MOUSE_FILTER_STOP
		cnt.mouse_entered.connect(func(): _graph.set_highlighted_species(sid))
		cnt.mouse_exited.connect(func(): _graph.set_highlighted_species(""))
		row.add_child(cnt)
		_legend_counts[sid] = cnt

		var info_btn := Button.new()
		info_btn.text = "Info"
		info_btn.tooltip_text = "Steckbrief von %s anzeigen" % str(sp["name"])
		info_btn.custom_minimum_size = Vector2(36, 20)
		info_btn.add_theme_font_size_override("font_size", 11)
		info_btn.add_theme_stylebox_override("normal", info_norm)
		info_btn.add_theme_stylebox_override("hover", info_hover)
		info_btn.mouse_entered.connect(func(): _graph.set_highlighted_species(sid))
		info_btn.mouse_exited.connect(func(): _graph.set_highlighted_species(""))
		info_btn.pressed.connect(func():
			emit_signal("species_focus_requested", sid)
		)
		row.add_child(info_btn)
		_legend_box.add_child(row)


func set_forscher_mode(forscher: bool) -> void:
	is_forscher = forscher
	if is_forscher:
		UITheme.style_accent_button(_forscher_btn, UITheme.COL_INFO, Color.WHITE, 7, 3)
		_reset_button_style(_entdecker_btn)
	else:
		UITheme.style_accent_button(_entdecker_btn, UITheme.COL_INFO, Color.WHITE, 7, 3)
		_reset_button_style(_forscher_btn)
	_apply_topbar_compact_style(11 if get_viewport().get_visible_rect().size.x < 1100.0 else 12)

	if sim == null or sim.habitat.is_empty():
		return

	var env_cfg: Dictionary = sim.habitat.get("env_factor", {})
	var env_tip := HabitatData.get_localized(env_cfg, "description", is_forscher)
	_env_name_lbl.text = HabitatData.get_localized(env_cfg, "name", is_forscher)
	_env_name_lbl.tooltip_text = env_tip
	_env_info_lbl.tooltip_text = env_tip

	# Forscher-Schieberegler im Forscher-Modus anzeigen
	_forscher_section.visible = is_forscher
	if not is_forscher:
		sim.reset_forscher_params()

	# Event-Tooltips aktualisieren
	for ev in sim.habitat.get("events", []):
		var eid := str(ev["id"])
		if _event_buttons.has(eid):
			(_event_buttons[eid] as Button).tooltip_text = HabitatData.get_localized(ev, "description", is_forscher)

	_foodweb_overlay.refresh_language(is_forscher)
	if _selected_agent != null and is_instance_valid(_selected_agent):
		show_species_card(_selected_agent)


func _reset_button_style(btn: Button) -> void:
	if btn == null:
		return
	btn.remove_theme_stylebox_override("normal")
	btn.remove_theme_stylebox_override("hover")
	btn.remove_theme_stylebox_override("pressed")
	btn.remove_theme_color_override("font_color")
	btn.remove_theme_color_override("font_hover_color")
	btn.remove_theme_color_override("font_pressed_color")


# ==============================================================================
# LIVE-UPDATES & INTERAKTIONEN
# ==============================================================================
func _on_graph_scroll_state_changed(start_idx: int, window_size: int, total_points: int, is_live: bool) -> void:
	if _graph_scroll == null:
		return
	var max_v := float(maxi(1, total_points))
	var page_v := minf(float(window_size), max_v)
	_graph_scroll.min_value = 0.0
	_graph_scroll.max_value = max_v
	_graph_scroll.page = page_v
	_graph_scroll.set_value_no_signal(float(start_idx))
	_graph_scroll.visible = total_points > window_size
	if _graph_live_btn:
		_graph_live_btn.visible = total_points > window_size
		if is_live:
			UITheme.style_accent_button(_graph_live_btn, UITheme.COL_ACCENT)
		else:
			UITheme.style_accent_button(_graph_live_btn, UITheme.COL_WARN)


func _on_toggle_play() -> void:
	AudioMgr.play_sfx("click")
	if sim:
		sim.is_running = not sim.is_running
		_sync_play_button()


func _sync_play_button() -> void:
	if sim == null:
		return
	if sim.is_running:
		_play_btn.text = "Pause"
		UITheme.style_accent_button(_play_btn, UITheme.COL_WARN, Color.WHITE, 7, 3)
	else:
		_play_btn.text = "Start"
		UITheme.style_accent_button(_play_btn, UITheme.COL_ACCENT, Color.WHITE, 7, 3)


func _sync_speed_buttons() -> void:
	if sim == null:
		return
	for spd in _speed_btns.keys():
		var b := _speed_btns[spd] as Button
		if is_equal_approx(float(spd), sim.speed_multiplier):
			UITheme.style_accent_button(b, UITheme.COL_ACCENT, Color.WHITE, 6, 3)
		else:
			_reset_button_style(b)
	_apply_topbar_compact_style(11 if get_viewport().get_visible_rect().size.x < 1100.0 else 12)


func _sync_audio_ui(is_muted: bool) -> void:
	if _audio_mute_btn:
		_audio_mute_btn.text = "Ton: Aus" if is_muted else "Ton: An"


func _on_sim_state_updated() -> void:
	if sim == null or sim.habitat.is_empty():
		return

	_day_lbl.text = "Tag %d" % int(floor(sim.sim_day))

	# Umweltfaktor-Anzeige + Warnfarbe
	var env_cfg: Dictionary = sim.habitat.get("env_factor", {})
	var min_safe := float(env_cfg.get("min_safe", 28.0))
	_env_val_lbl.text = "%d %%" % int(round(sim.env_value))
	_env_bar.value = sim.env_value
	_env_slider.set_value_no_signal(sim.env_value)

	var bar_col := Color.html(str(env_cfg.get("color", "#3898C8")))
	if sim.env_value < min_safe:
		bar_col = UITheme.COL_DANGER
	elif sim.env_value < min_safe + 14.0:
		bar_col = UITheme.COL_WARN
	_env_bar.add_theme_stylebox_override("fill", UITheme.make_box(bar_col, bar_col, 6, 0, 0, 0))

	# Bestandszahlen rechts
	for sp in sim.species_list:
		var sid := str(sp["id"])
		if _legend_counts.has(sid):
			var v := float(sim.populations.get(sid, 0.0))
			var unit := " %" if sp.get("tier", "") == "producer" else ""
			(_legend_counts[sid] as Label).text = "%d%s" % [int(round(v)), unit]

	# Event-Cooldowns aktualisieren
	for ev in sim.habitat.get("events", []):
		var eid := str(ev["id"])
		if _event_buttons.has(eid):
			var btn := _event_buttons[eid] as Button
			var cd := sim.get_event_cooldown(eid)
			btn.disabled = cd > 0.05
			btn.text = _format_event_button_label(ev, cd)

	# Aktives Vorhersage-Banner
	if not sim.active_prediction.is_empty():
		var rem := maxf(0.0, float(sim.active_prediction["end_day"]) - sim.sim_day)
		var tsp := HabitatData.get_species_by_id(sim.habitat, str(sim.active_prediction["target_species"]))
		var guess_txt := _trend_label(str(sim.active_prediction["guess"]))
		_pred_banner.visible = true
		_pred_banner_lbl.text = "Vermutung für %s: „%s“ – Auswertung in %d Tagen" % [str(tsp.get("name", "")), guess_txt, int(ceil(rem))]
	else:
		_pred_banner.visible = false

	# Live-Zustand im offenen Steckbrief aktualisieren
	if _species_card.visible and _selected_agent != null and is_instance_valid(_selected_agent):
		_update_species_card_live(_selected_agent)


func _format_event_button_label(ev: Dictionary, cooldown: float) -> String:
	var base := str(ev.get("name", ""))
	if cooldown > 0.1:
		return "%s (%d T.)" % [base, int(ceil(cooldown))]
	return base


func _on_event_button_pressed(event_id: String) -> void:
	AudioMgr.play_sfx("click")
	if sim == null or not sim.can_trigger_event(event_id):
		return
	var ev := HabitatData.get_event_by_id(sim.habitat, event_id)
	if ev.is_empty():
		return

	# Vorhersage-Stopp bei JEDEM Ereignis-/Maßnahmen-Klick anzeigen, wenn aktiviert
	if prediction_stop_enabled and ev.has("prediction"):
		_was_running_before_pred = sim.is_running
		sim.is_running = false
		_sync_play_button()
		_pending_event_id = event_id
		var pred: Dictionary = ev["prediction"]
		_pred_title_lbl.text = "Vorhersage-Stopp: %s" % str(ev["name"])
		_pred_q_lbl.text = HabitatData.get_localized(pred, "question", is_forscher)
		_prediction_dialog.visible = true
		_sync_dimmer()
		AudioMgr.play_sfx("prediction")
	else:
		sim.trigger_event(event_id)


func _submit_prediction(guess: String) -> void:
	AudioMgr.play_sfx("click")
	_prediction_dialog.visible = false
	_sync_dimmer()
	if sim == null or _pending_event_id.is_empty():
		return
	var ev := HabitatData.get_event_by_id(sim.habitat, _pending_event_id)
	_pending_event_id = ""
	if not ev.is_empty():
		sim.start_prediction(ev, guess)
		sim.trigger_event(str(ev["id"]))
		sim.is_running = true
		_sync_play_button()


func _on_event_started(ev: Dictionary) -> void:
	AudioMgr.play_sfx("event")
	_event_toast_lbl.text = "Ereignis aktiv: %s – %s" % [str(ev.get("name", "")), HabitatData.get_localized(ev, "description", is_forscher)]
	_event_toast.visible = true
	var tw := create_tween()
	tw.tween_interval(4.5)
	tw.tween_callback(func(): _event_toast.visible = false)


func _on_prediction_ready(res: Dictionary) -> void:
	sim.is_running = false
	_sync_play_button()
	var sp := HabitatData.get_species_by_id(sim.habitat, str(res["target_species"]))
	var sp_name := str(sp.get("name", ""))
	var matched := bool(res["matched"])
	var guess_txt := _trend_label(str(res["guess"]))
	var actual_txt := _trend_label(str(res["actual_trend"]))
	var expl := HabitatData.get_localized(res["prediction_data"], "explanation", is_forscher)

	if matched:
		AudioMgr.play_sfx("success")
		_res_title_lbl.text = "Klasse eingeschätzt!"
		_res_title_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	else:
		AudioMgr.play_sfx("hint")
		_res_title_lbl.text = "Spannende Beobachtung!"
		_res_title_lbl.add_theme_color_override("font_color", UITheme.COL_INFO)

	_res_body_lbl.text = (
		"Ereignis: %s\nDeine Vermutung für %s: „%s“\nTatsächliche Entwicklung: „%s“ (%d -> %d)\n\n%s"
		% [str(res["event_name"]), sp_name, guess_txt, actual_txt, int(round(float(res["start_value"]))), int(round(float(res["end_value"]))), expl]
	)
	_res_action_btn.text = "Weiter beobachten"
	_res_reflection_btn.visible = true
	_result_dialog.visible = true
	_sync_dimmer()


func _on_ecosystem_alert(title: String, body: String) -> void:
	if sim:
		sim.is_running = false
		_sync_play_button()
	AudioMgr.play_sfx("event")
	_res_title_lbl.text = title
	_res_title_lbl.add_theme_color_override("font_color", UITheme.COL_DANGER)
	_res_body_lbl.text = body
	_res_action_btn.text = "Verstanden & weiter"
	_res_reflection_btn.visible = false
	_result_dialog.visible = true
	_sync_dimmer()


func show_species_card(agent: Agent3D) -> void:
	_selected_agent = agent
	if agent == null or not is_instance_valid(agent) or sim == null:
		_species_card.visible = false
		if _graph:
			_graph.set_selected_species("")
		return

	var sp := HabitatData.get_species_by_id(sim.habitat, agent.species_id)
	if sp.is_empty():
		_species_card.visible = false
		if _graph:
			_graph.set_selected_species("")
		return

	if _graph:
		_graph.set_selected_species(agent.species_id)

	var col := Color.html(str(sp.get("color", "#4FA83B")))
	_sp_name_lbl.text = str(sp["name"])
	_sp_name_lbl.add_theme_color_override("font_color", col.darkened(0.22))
	_sp_role_lbl.text = "Rolle: " + HabitatData.get_localized(sp, "role", is_forscher)
	_sp_eats_lbl.text = "Frisst / braucht: " + str(sp.get("eats_text", "-"))
	_sp_eaten_lbl.text = "Wird gefressen von: " + str(sp.get("eaten_by_text", "-"))
	_sp_fact_lbl.text = "Wusstest du schon? " + HabitatData.get_localized(sp, "fun_fact", is_forscher)
	_update_species_card_live(agent)
	_species_card.visible = true


func _update_species_card_live(agent: Agent3D) -> void:
	var st := agent.live_status_forscher if is_forscher else agent.live_status_entdecker
	_sp_status_lbl.text = "Live-Zustand: " + st
	_sp_energy_bar.value = agent.live_energy


func _toggle_foodweb() -> void:
	_foodweb_overlay.visible = not _foodweb_overlay.visible
	if _foodweb_overlay.visible:
		_foodweb_overlay.refresh_language(is_forscher)
	_sync_dimmer()


func open_reflection_card(banner_msg: String) -> void:
	if sim == null or sim.habitat.is_empty():
		return
	sim.is_running = false
	_sync_play_button()
	_foodweb_overlay.visible = false
	_reflection_card.populate(sim, is_forscher, banner_msg)
	_reflection_card.visible = true
	_sync_dimmer()


func _apply_topbar_compact_style(fsize: int) -> void:
	if _top_bar_box == null:
		return
	var pad_x := 6 if fsize <= 11 else 8
	var pad_y := 3 if fsize <= 11 else 4
	var norm := UITheme.make_box(Color(0.93, 0.95, 0.93, 1.0), UITheme.COL_BORDER, 7, 1, pad_x, pad_y)
	var hov := UITheme.make_box(Color(0.86, 0.92, 0.88, 1.0), UITheme.COL_ACCENT, 7, 2, pad_x, pad_y)
	for child in _top_bar_box.get_children():
		if child is Button:
			var b := child as Button
			b.add_theme_font_size_override("font_size", fsize)
			if not b.has_theme_stylebox_override("normal"):
				b.add_theme_stylebox_override("normal", norm)
				b.add_theme_stylebox_override("hover", hov)
		elif child is Label:
			(child as Label).add_theme_font_size_override("font_size", fsize + (1 if child == _habitat_title_lbl else 0))


func _sync_sidebar_visibility() -> void:
	var vp := get_viewport().get_visible_rect().size
	var compact := vp.x < 1140.0
	var lw := 240 if compact else 266
	var rw := 284 if compact else 316

	if _left_panel:
		_left_panel.visible = _left_visible
		_left_panel.offset_right = lw
	if _right_panel:
		_right_panel.visible = _right_visible
		_right_panel.offset_left = -rw

	if _left_toggle_btn:
		if _left_visible:
			_left_toggle_btn.text = "<"
			_left_toggle_btn.offset_left = lw + 6
			_left_toggle_btn.offset_right = lw + 34
		else:
			_left_toggle_btn.text = "> Steuerung"
			_left_toggle_btn.offset_left = 8
			_left_toggle_btn.offset_right = 104

	if _right_toggle_btn:
		if _right_visible:
			_right_toggle_btn.text = ">"
			_right_toggle_btn.offset_left = -(rw + 34)
			_right_toggle_btn.offset_right = -(rw + 6)
		else:
			_right_toggle_btn.text = "Verlauf <"
			_right_toggle_btn.offset_left = -92
			_right_toggle_btn.offset_right = -8


func _on_viewport_resized() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var top_fsize := 11 if vp.x < 1100.0 else 12
	_apply_topbar_compact_style(top_fsize)
	_sync_sidebar_visibility()
	if _start_col:
		_start_col.custom_minimum_size.x = clampf(vp.x - 72.0, 620.0, 920.0)
	if _reflection_card:
		_reflection_card.custom_minimum_size = Vector2(minf(680.0, vp.x - 40.0), minf(560.0, vp.y - 40.0))
	if _foodweb_overlay:
		_foodweb_overlay.custom_minimum_size = Vector2(minf(780.0, vp.x - 40.0), minf(470.0, vp.y - 40.0))


func _trend_label(t: String) -> String:
	match t:
		"up":
			return "steigt"
		"down":
			return "sinkt"
		_:
			return "bleibt gleich"
