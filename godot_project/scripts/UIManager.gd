class_name UIManager
extends CanvasLayer

## Zentrale UI-Steuerung für 'Öko-Diorama 3D: Lebensräume entdecken'.
## Streng kindgerecht (Klasse 5/6), responsiv für 16:9-Beamer & 4:3-iPad,
## mit Sprachumschalter 'Entdecker' / 'Forscher' (ohne G/M-Begriffe).

signal habitat_selected(habitat_id: String, challenge_data: Dictionary)
signal species_focus_requested(species_id: String)

var sim: SimulationManager
var is_forscher: bool = false
var prediction_stop_enabled: bool = true

var _root: Control
var _start_menu: Control
var _hud: Control

# Startmenü-Zustand
var _start_mode_challenge: bool = false
var _start_open_btn: Button
var _start_challenge_btn: Button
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
var _start_col: VBoxContainer
var _left_panel: PanelContainer
var _right_panel: PanelContainer
var _audio_popover: PanelContainer
var _sfx_slider: HSlider
var _amb_slider: HSlider

# Linke Steuerleiste
var _env_name_lbl: Label
var _env_val_lbl: Label
var _env_bar: ProgressBar
var _env_slider: HSlider
var _env_desc_lbl: Label
var _events_box: VBoxContainer
var _event_buttons: Dictionary = {} # event_id -> Button
var _adjust_section: VBoxContainer
var _adjust_rows: VBoxContainer
var _forscher_section: VBoxContainer
var _csv_status_lbl: Label

# Rechte Infoleiste
var _challenge_card: PanelContainer
var _challenge_title_lbl: Label
var _challenge_desc_lbl: Label
var _challenge_bar: ProgressBar
var _challenge_status_lbl: Label
var _challenge_tip_lbl: Label
var _graph: GraphRenderer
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

var _result_dialog: PanelContainer
var _res_title_lbl: Label
var _res_body_lbl: Label
var _res_action_btn: Button
var _res_reflection_btn: Button

var _quiz_dialog: PanelContainer
var _quiz_prompt_lbl: Label
var _quiz_options_box: VBoxContainer
var _quiz_feedback_lbl: Label
var _quiz_continue_btn: Button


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
	sim.history_recorded.connect(func(_pt): _graph.queue_redraw())
	sim.event_started.connect(_on_event_started)
	sim.prediction_ready.connect(_on_prediction_ready)
	sim.challenge_updated.connect(_on_challenge_updated)
	sim.challenge_finished.connect(_on_challenge_finished)
	sim.challenge_quiz_triggered.connect(_on_challenge_quiz_triggered)
	AudioMgr.mute_changed.connect(_sync_audio_ui)


# ==============================================================================
# STARTMENÜ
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
	var col := _start_col

	var title := Label.new()
	title.text = "Öko-Diorama 3D: Lebensräume entdecken"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.12, 0.34, 0.22))
	col.add_child(title)

	var sub := Label.new()
	sub.text = "Erforsche Nahrungsnetze in 3D, teste Vorhersagen und bringe Lebensräume ins Gleichgewicht!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	col.add_child(sub)

	# Modus + Sprach-Umschalter im Startmenü
	var top_controls := HBoxContainer.new()
	top_controls.alignment = BoxContainer.ALIGNMENT_CENTER
	top_controls.add_theme_constant_override("separation", 14)
	col.add_child(top_controls)

	_start_open_btn = Button.new()
	_start_open_btn.text = "🌿 Offener Modus (frei forschen)"
	_start_open_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_start_mode_challenge = false
		_refresh_start_menu()
	)
	top_controls.add_child(_start_open_btn)

	_start_challenge_btn = Button.new()
	_start_challenge_btn.text = "⭐ Aufgaben (Challenge-Modus)"
	_start_challenge_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_start_mode_challenge = true
		_refresh_start_menu()
	)
	top_controls.add_child(_start_challenge_btn)

	var sep := VSeparator.new()
	top_controls.add_child(sep)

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
	col.add_child(_start_cards_grid)

	_refresh_start_menu()


func show_start_menu() -> void:
	if sim:
		sim.is_running = false
	_close_all_modals()
	_hud.visible = false
	_start_menu.visible = true
	_refresh_start_menu()


func _refresh_start_menu() -> void:
	if _start_open_btn:
		if not _start_mode_challenge:
			UITheme.style_accent_button(_start_open_btn, UITheme.COL_ACCENT)
			_reset_button_style(_start_challenge_btn)
		else:
			UITheme.style_accent_button(_start_challenge_btn, UITheme.COL_WARN)
			_reset_button_style(_start_open_btn)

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
	card.custom_minimum_size = Vector2(420, 195)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_CARD, accent, 14, 2, 16, 14))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)

	var header := HBoxContainer.new()
	box.add_child(header)

	var title := Label.new()
	title.text = "%s  %s" % [str(hab.get("emoji", "🌱")), str(hab.get("name", ""))]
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
	if not _start_mode_challenge:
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
		start_btn.text = "Lebensraum „%s“ starten →" % str(hab["name"])
		UITheme.style_accent_button(start_btn, accent)
		start_btn.pressed.connect(func():
			AudioMgr.play_sfx("click")
			_enter_habitat(hid, {})
		)
		box.add_child(start_btn)
	else:
		var c_box := VBoxContainer.new()
		c_box.add_theme_constant_override("separation", 6)
		box.add_child(c_box)
		var idx := 1
		for ch in hab.get("challenges", []):
			var ch_copy: Dictionary = ch
			var c_btn := Button.new()
			c_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			c_btn.text = "★ %d. %s" % [idx, str(ch_copy.get("title", ""))]
			c_btn.tooltip_text = HabitatData.get_localized(ch_copy, "description", is_forscher)
			c_btn.pressed.connect(func():
				AudioMgr.play_sfx("click")
				_enter_habitat(hid, ch_copy)
			)
			c_box.add_child(c_btn)
			idx += 1

	return card


func _enter_habitat(habitat_id: String, challenge_data: Dictionary) -> void:
	_start_menu.visible = false
	_hud.visible = true
	_close_all_modals()
	emit_signal("habitat_selected", habitat_id, challenge_data)


# ==============================================================================
# IN-GAME HUD
# ==============================================================================
func _build_hud() -> void:
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud)

	# 1. KOPFZEILE (Top Bar)
	var top_bar := PanelContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_left = 10
	top_bar.offset_right = -10
	top_bar.offset_top = 8
	top_bar.offset_bottom = 58
	top_bar.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 12, 1, 10, 6))
	_hud.add_child(top_bar)

	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 6)
	top_bar.add_child(tb)

	var menu_btn := Button.new()
	menu_btn.text = "☰ Lebensräume"
	menu_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		show_start_menu()
	)
	tb.add_child(menu_btn)

	_habitat_title_lbl = Label.new()
	_habitat_title_lbl.text = "Wiese"
	_habitat_title_lbl.add_theme_font_size_override("font_size", 17)
	tb.add_child(_habitat_title_lbl)

	tb.add_child(VSeparator.new())

	_play_btn = Button.new()
	_play_btn.text = "▶ Start"
	_play_btn.pressed.connect(_on_toggle_play)
	tb.add_child(_play_btn)

	var reset_btn := Button.new()
	reset_btn.text = "↺ Reset"
	reset_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		if sim:
			sim.reset_simulation()
			sim.is_running = true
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
	_day_lbl.custom_minimum_size = Vector2(68, 0)
	_day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_day_lbl.add_theme_font_size_override("font_size", 15)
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
	_pred_toggle_btn.text = "💡 Vorhersage: An"
	_pred_toggle_btn.tooltip_text = "Vor einem Ereignis kurz anhalten und eine Vermutung abgeben"
	_pred_toggle_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		prediction_stop_enabled = not prediction_stop_enabled
		_pred_toggle_btn.text = "💡 Vorhersage: An" if prediction_stop_enabled else "💡 Vorhersage: Aus"
	)
	tb.add_child(_pred_toggle_btn)

	_foodweb_btn = Button.new()
	_foodweb_btn.text = "🕸 Nahrungsnetz"
	_foodweb_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_toggle_foodweb()
	)
	tb.add_child(_foodweb_btn)

	var refl_btn := Button.new()
	refl_btn.text = "📋 Auswertung"
	refl_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		open_reflection_card("")
	)
	tb.add_child(refl_btn)

	_audio_mute_btn = Button.new()
	_audio_mute_btn.text = "🔊"
	_audio_mute_btn.tooltip_text = "Ton stummschalten / einschalten"
	_audio_mute_btn.pressed.connect(func():
		AudioMgr.toggle_mute()
		if not AudioMgr.muted:
			AudioMgr.play_sfx("click")
	)
	tb.add_child(_audio_mute_btn)

	var audio_cfg_btn := Button.new()
	audio_cfg_btn.text = "⚙"
	audio_cfg_btn.tooltip_text = "Lautstärke für Klick- und Naturgeräusche"
	audio_cfg_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_audio_popover.visible = not _audio_popover.visible
	)
	tb.add_child(audio_cfg_btn)

	# 2. TON-EINSTELLUNGS-POPOVER (oben rechts unter Kopfzeile)
	_audio_popover = PanelContainer.new()
	_audio_popover.anchor_left = 1.0
	_audio_popover.anchor_right = 1.0
	_audio_popover.anchor_top = 0.0
	_audio_popover.anchor_bottom = 0.0
	_audio_popover.offset_left = -260
	_audio_popover.offset_right = -12
	_audio_popover.offset_top = 64
	_audio_popover.offset_bottom = 195
	_audio_popover.visible = false
	_audio_popover.z_index = 20
	_hud.add_child(_audio_popover)

	var ap_box := VBoxContainer.new()
	ap_box.add_theme_constant_override("separation", 6)
	_audio_popover.add_child(ap_box)

	var ap_title := Label.new()
	ap_title.text = "Ton-Einstellungen"
	ap_title.add_theme_font_size_override("font_size", 15)
	ap_box.add_child(ap_title)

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

	# 3. LINKE LEISTE (Umweltfaktor + Ereignisse + Offener Modus / Forscher-Regler)
	_left_panel = PanelContainer.new()
	var left_panel := _left_panel
	left_panel.anchor_left = 0.0
	left_panel.anchor_right = 0.0
	left_panel.anchor_top = 0.0
	left_panel.anchor_bottom = 1.0
	left_panel.offset_left = 10
	left_panel.offset_right = 286
	left_panel.offset_top = 66
	left_panel.offset_bottom = -10
	_hud.add_child(left_panel)

	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_panel.add_child(left_scroll)

	var left_box := VBoxContainer.new()
	left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_box.add_theme_constant_override("separation", 8)
	left_scroll.add_child(left_box)

	var env_hdr := HBoxContainer.new()
	left_box.add_child(env_hdr)
	_env_name_lbl = Label.new()
	_env_name_lbl.text = "Bodenfeuchte"
	_env_name_lbl.add_theme_font_size_override("font_size", 15)
	_env_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	env_hdr.add_child(_env_name_lbl)

	_env_val_lbl = Label.new()
	_env_val_lbl.text = "65 %"
	_env_val_lbl.add_theme_font_size_override("font_size", 15)
	env_hdr.add_child(_env_val_lbl)

	_env_bar = ProgressBar.new()
	_env_bar.min_value = 0.0
	_env_bar.max_value = 100.0
	_env_bar.value = 65.0
	_env_bar.show_percentage = false
	_env_bar.custom_minimum_size = Vector2(0, 14)
	left_box.add_child(_env_bar)

	_env_slider = HSlider.new()
	_env_slider.min_value = 5.0
	_env_slider.max_value = 100.0
	_env_slider.step = 1.0
	_env_slider.value_changed.connect(func(v: float):
		if sim and not sim.is_challenge_mode:
			sim.set_env_value(v)
	)
	left_box.add_child(_env_slider)

	_env_desc_lbl = Label.new()
	_env_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_env_desc_lbl.add_theme_font_size_override("font_size", 12)
	_env_desc_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	left_box.add_child(_env_desc_lbl)

	left_box.add_child(HSeparator.new())

	var ev_hdr := Label.new()
	ev_hdr.text = "Ereignisse & Maßnahmen"
	ev_hdr.add_theme_font_size_override("font_size", 15)
	left_box.add_child(ev_hdr)

	_events_box = VBoxContainer.new()
	_events_box.add_theme_constant_override("separation", 6)
	left_box.add_child(_events_box)

	# Direkte +/- Bestandsanpassung (nur im Offenen Modus)
	_adjust_section = VBoxContainer.new()
	_adjust_section.add_theme_constant_override("separation", 5)
	left_box.add_child(_adjust_section)
	_adjust_section.add_child(HSeparator.new())
	var adj_lbl := Label.new()
	adj_lbl.text = "Bestände direkt verändern"
	adj_lbl.add_theme_font_size_override("font_size", 14)
	_adjust_section.add_child(adj_lbl)
	_adjust_rows = VBoxContainer.new()
	_adjust_rows.add_theme_constant_override("separation", 4)
	_adjust_section.add_child(_adjust_rows)

	# Forscher-Schieberegler + CSV-Export (nur Forscher + Offener Modus)
	_forscher_section = VBoxContainer.new()
	_forscher_section.add_theme_constant_override("separation", 6)
	left_box.add_child(_forscher_section)
	_build_forscher_sliders()

	# 4. RECHTE LEISTE (Challenge-Box + Live-Diagramm + Legende)
	_right_panel = PanelContainer.new()
	var right_panel := _right_panel
	right_panel.anchor_left = 1.0
	right_panel.anchor_right = 1.0
	right_panel.anchor_top = 0.0
	right_panel.anchor_bottom = 1.0
	right_panel.offset_left = -336
	right_panel.offset_right = -10
	right_panel.offset_top = 66
	right_panel.offset_bottom = -10
	_hud.add_child(right_panel)

	var right_box := VBoxContainer.new()
	right_box.add_theme_constant_override("separation", 8)
	right_panel.add_child(right_box)

	# Challenge-Fortschritts-Karte
	_challenge_card = PanelContainer.new()
	_challenge_card.add_theme_stylebox_override("panel", UITheme.make_box(Color(1.0, 0.97, 0.89, 1.0), UITheme.COL_WARN, 10, 1, 10, 8))
	_challenge_card.visible = false
	right_box.add_child(_challenge_card)

	var ch_box := VBoxContainer.new()
	ch_box.add_theme_constant_override("separation", 5)
	_challenge_card.add_child(ch_box)

	var ch_top := HBoxContainer.new()
	ch_box.add_child(ch_top)
	_challenge_title_lbl = Label.new()
	_challenge_title_lbl.add_theme_font_size_override("font_size", 15)
	_challenge_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_top.add_child(_challenge_title_lbl)

	var tip_btn := Button.new()
	tip_btn.text = "💡 Tipp"
	tip_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_challenge_tip_lbl.visible = not _challenge_tip_lbl.visible
	)
	ch_top.add_child(tip_btn)

	_challenge_desc_lbl = Label.new()
	_challenge_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_challenge_desc_lbl.add_theme_font_size_override("font_size", 13)
	ch_box.add_child(_challenge_desc_lbl)

	_challenge_bar = ProgressBar.new()
	_challenge_bar.min_value = 0.0
	_challenge_bar.max_value = 100.0
	_challenge_bar.custom_minimum_size = Vector2(0, 16)
	ch_box.add_child(_challenge_bar)

	_challenge_status_lbl = Label.new()
	_challenge_status_lbl.add_theme_font_size_override("font_size", 12)
	_challenge_status_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	ch_box.add_child(_challenge_status_lbl)

	_challenge_tip_lbl = Label.new()
	_challenge_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_challenge_tip_lbl.add_theme_font_size_override("font_size", 12)
	_challenge_tip_lbl.add_theme_color_override("font_color", Color(0.55, 0.35, 0.06))
	_challenge_tip_lbl.visible = false
	ch_box.add_child(_challenge_tip_lbl)

	# Live-Diagramm
	var g_hdr := Label.new()
	g_hdr.text = "Bestandsverlauf (live)"
	g_hdr.add_theme_font_size_override("font_size", 15)
	right_box.add_child(g_hdr)

	_graph = GraphRenderer.new()
	_graph.custom_minimum_size = Vector2(290, 200)
	_graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_box.add_child(_graph)

	var leg_hint := Label.new()
	leg_hint.text = "Linien anklicken zum Ein-/Ausblenden (🔍 = Steckbrief):"
	leg_hint.add_theme_font_size_override("font_size", 11)
	leg_hint.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	right_box.add_child(leg_hint)

	_legend_box = GridContainer.new()
	_legend_box.columns = 1
	_legend_box.add_theme_constant_override("v_separation", 4)
	right_box.add_child(_legend_box)

	# 5. VORHERSAGE-TRACKING-BANNER & EVENT-TOAST (oben Mitte)
	_pred_banner = PanelContainer.new()
	_pred_banner.anchor_left = 0.5
	_pred_banner.anchor_right = 0.5
	_pred_banner.anchor_top = 0.0
	_pred_banner.anchor_bottom = 0.0
	_pred_banner.offset_left = -210
	_pred_banner.offset_right = 210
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
	_event_toast.offset_left = -210
	_event_toast.offset_right = 210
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
	sc_close.text = "✕"
	sc_close.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_species_card.visible = false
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


func _build_forscher_sliders() -> void:
	_forscher_section.add_child(HSeparator.new())
	var f_hdr := Label.new()
	f_hdr.text = "Forscher-Parameter"
	f_hdr.add_theme_font_size_override("font_size", 14)
	f_hdr.add_theme_color_override("font_color", UITheme.COL_INFO)
	_forscher_section.add_child(f_hdr)

	var defs := [
		["Wachstumsrate", 0.5, 1.8, 1.0, func(v: float): if sim: sim.param_growth_mult = v],
		["Energiebedarf", 0.6, 1.6, 1.0, func(v: float): if sim: sim.param_energy_need_mult = v],
		["Jagdradius / -erfolg", 0.6, 1.6, 1.0, func(v: float): if sim: sim.param_hunt_radius_mult = v],
		["Umwelt-Empfindlichkeit", 0.4, 1.8, 1.0, func(v: float): if sim: sim.param_env_sensitivity_mult = v],
	]
	for d in defs:
		var lbl := Label.new()
		lbl.text = "%s: 100 %%" % d[0]
		lbl.add_theme_font_size_override("font_size", 12)
		_forscher_section.add_child(lbl)

		var sl := HSlider.new()
		sl.min_value = d[1]
		sl.max_value = d[2]
		sl.step = 0.05
		sl.value = d[3]
		var title_str: String = d[0]
		var cb: Callable = d[4]
		sl.value_changed.connect(func(v: float):
			lbl.text = "%s: %d %%" % [title_str, int(round(v * 100.0))]
			cb.call(v)
		)
		_forscher_section.add_child(sl)

	var csv_btn := Button.new()
	csv_btn.text = "📊 Verlaufsdaten als CSV"
	UITheme.style_accent_button(csv_btn, UITheme.COL_INFO)
	csv_btn.pressed.connect(_on_export_csv_pressed)
	_forscher_section.add_child(csv_btn)

	_csv_status_lbl = Label.new()
	_csv_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_csv_status_lbl.add_theme_font_size_override("font_size", 11)
	_csv_status_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	_forscher_section.add_child(_csv_status_lbl)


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
	_foodweb_overlay.species_node_clicked.connect(func(sid: String):
		emit_signal("species_focus_requested", sid)
	)
	_foodweb_overlay.closed.connect(_sync_dimmer)
	_center_control(_foodweb_overlay)
	_root.add_child(_foodweb_overlay)

	# 2. Reflexions-Karte
	_reflection_card = ReflectionCard.new()
	_reflection_card.visible = false
	_reflection_card.closed.connect(_sync_dimmer)
	_center_control(_reflection_card)
	_root.add_child(_reflection_card)

	# 3. Vorhersage-Stopp-Popup
	_prediction_dialog = PanelContainer.new()
	_prediction_dialog.custom_minimum_size = Vector2(520, 230)
	_prediction_dialog.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_CARD, UITheme.COL_INFO, 14, 2, 18, 16))
	_prediction_dialog.visible = false
	_center_control(_prediction_dialog)
	_root.add_child(_prediction_dialog)

	var pbox := VBoxContainer.new()
	pbox.add_theme_constant_override("separation", 12)
	_prediction_dialog.add_child(pbox)

	_pred_title_lbl = Label.new()
	_pred_title_lbl.text = "💡 Vorhersage-Stopp"
	_pred_title_lbl.add_theme_font_size_override("font_size", 20)
	_pred_title_lbl.add_theme_color_override("font_color", UITheme.COL_INFO)
	pbox.add_child(_pred_title_lbl)

	_pred_q_lbl = Label.new()
	_pred_q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pred_q_lbl.add_theme_font_size_override("font_size", 16)
	pbox.add_child(_pred_q_lbl)

	var p_btns := HBoxContainer.new()
	p_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	p_btns.add_theme_constant_override("separation", 12)
	pbox.add_child(p_btns)

	_pred_btn_up = Button.new()
	_pred_btn_up.text = "📈 Steigt"
	UITheme.style_accent_button(_pred_btn_up, UITheme.COL_ACCENT)
	_pred_btn_up.pressed.connect(func(): _submit_prediction("up"))
	p_btns.add_child(_pred_btn_up)

	_pred_btn_same = Button.new()
	_pred_btn_same.text = "➡ Bleibt gleich"
	UITheme.style_accent_button(_pred_btn_same, UITheme.COL_INFO)
	_pred_btn_same.pressed.connect(func(): _submit_prediction("same"))
	p_btns.add_child(_pred_btn_same)

	_pred_btn_down = Button.new()
	_pred_btn_down.text = "📉 Sinkt"
	UITheme.style_accent_button(_pred_btn_down, UITheme.COL_WARN)
	_pred_btn_down.pressed.connect(func(): _submit_prediction("down"))
	p_btns.add_child(_pred_btn_down)

	var skip_btn := Button.new()
	skip_btn.text = "Ohne Vorhersage fortfahren"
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
	pbox.add_child(skip_btn)

	# 4. Ergebnis-Dialog (Vorhersage-Vergleich / Challenge-Abschluss)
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
	_res_reflection_btn.text = "📋 Zur Reflexions-Karte"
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
		if sim and not sim.challenge_completed and not sim.challenge_failed:
			sim.is_running = true
			_sync_play_button()
	)
	r_btns.add_child(_res_action_btn)

	# 5. Challenge-Beobachtungsfrage (Auswahlkarten)
	_quiz_dialog = PanelContainer.new()
	_quiz_dialog.custom_minimum_size = Vector2(560, 310)
	_quiz_dialog.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.COL_BG_CARD, UITheme.COL_WARN, 14, 2, 18, 16))
	_quiz_dialog.visible = false
	_center_control(_quiz_dialog)
	_root.add_child(_quiz_dialog)

	var qbox := VBoxContainer.new()
	qbox.add_theme_constant_override("separation", 10)
	_quiz_dialog.add_child(qbox)

	var qtitle := Label.new()
	qtitle.text = "🔎 Beobachtung auswerten"
	qtitle.add_theme_font_size_override("font_size", 20)
	qtitle.add_theme_color_override("font_color", UITheme.COL_WARN)
	qbox.add_child(qtitle)

	_quiz_prompt_lbl = Label.new()
	_quiz_prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quiz_prompt_lbl.add_theme_font_size_override("font_size", 15)
	qbox.add_child(_quiz_prompt_lbl)

	_quiz_options_box = VBoxContainer.new()
	_quiz_options_box.add_theme_constant_override("separation", 8)
	qbox.add_child(_quiz_options_box)

	_quiz_feedback_lbl = Label.new()
	_quiz_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quiz_feedback_lbl.add_theme_font_size_override("font_size", 14)
	_quiz_feedback_lbl.visible = false
	qbox.add_child(_quiz_feedback_lbl)

	_quiz_continue_btn = Button.new()
	_quiz_continue_btn.text = "Weiter zur Auswertung →"
	UITheme.style_accent_button(_quiz_continue_btn, UITheme.COL_ACCENT)
	_quiz_continue_btn.visible = false
	_quiz_continue_btn.pressed.connect(func():
		AudioMgr.play_sfx("click")
		_quiz_dialog.visible = false
		_sync_dimmer()
		if sim:
			sim.complete_challenge_quiz(true)
	)
	qbox.add_child(_quiz_continue_btn)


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
		or _quiz_dialog.visible
	)
	_modal_dimmer.visible = any_open


func _close_all_modals() -> void:
	if _foodweb_overlay: _foodweb_overlay.visible = false
	if _reflection_card: _reflection_card.visible = false
	if _prediction_dialog: _prediction_dialog.visible = false
	if _result_dialog: _result_dialog.visible = false
	if _quiz_dialog: _quiz_dialog.visible = false
	if _audio_popover: _audio_popover.visible = false
	if _species_card: _species_card.visible = false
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
	_csv_status_lbl.text = ""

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
	_habitat_title_lbl.text = "%s %s" % [str(hab.get("emoji", "")), str(hab.get("name", ""))]

	# Ereignis-Buttons aufbauen
	for c in _events_box.get_children():
		c.queue_free()
	_event_buttons.clear()

	var allowed_list: Array = sim.active_challenge.get("allowed_events", []) if sim.is_challenge_mode else []
	for ev in hab.get("events", []):
		var eid := str(ev["id"])
		if sim.is_challenge_mode and not allowed_list.has(eid):
			continue
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = _format_event_button_label(ev, 0.0)
		btn.tooltip_text = HabitatData.get_localized(ev, "description", is_forscher)
		if str(ev.get("kind", "")) == "measure":
			UITheme.style_accent_button(btn, UITheme.COL_ACCENT)
		var captured_id := eid
		btn.pressed.connect(func(): _on_event_button_pressed(captured_id))
		_events_box.add_child(btn)
		_event_buttons[eid] = btn

	# +/- Bestandszeilen (Offener Modus)
	for c in _adjust_rows.get_children():
		c.queue_free()
	_adjust_section.visible = not sim.is_challenge_mode
	_env_slider.visible = not sim.is_challenge_mode

	if not sim.is_challenge_mode:
		for sp in sim.species_list:
			var sid := str(sp["id"])
			var step_amt := 12.0 if sp.get("tier", "") == "producer" else (5.0 if sp.get("tier", "") == "primary" else 2.0)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			var nm := Label.new()
			nm.text = str(sp["name"])
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.add_theme_font_size_override("font_size", 13)
			row.add_child(nm)

			var b_minus := Button.new()
			b_minus.text = "−"
			b_minus.custom_minimum_size = Vector2(30, 0)
			b_minus.pressed.connect(func():
				AudioMgr.play_sfx("click")
				sim.adjust_species(sid, -step_amt)
			)
			row.add_child(b_minus)

			var b_plus := Button.new()
			b_plus.text = "+"
			b_plus.custom_minimum_size = Vector2(30, 0)
			b_plus.pressed.connect(func():
				AudioMgr.play_sfx("click")
				sim.adjust_species(sid, step_amt)
			)
			row.add_child(b_plus)
			_adjust_rows.add_child(row)

	# Legende rechts (ein-/ausblendbar + Fokus-Lupe)
	for c in _legend_box.get_children():
		c.queue_free()
	_legend_counts.clear()

	for sp in sim.species_list:
		var sid := str(sp["id"])
		var col := Color.html(str(sp.get("color", "#4FA83B")))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var chk := CheckBox.new()
		chk.button_pressed = true
		chk.text = str(sp["name"])
		chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chk.add_theme_font_size_override("font_size", 13)
		chk.add_theme_color_override("font_color", col.darkened(0.22))
		chk.toggled.connect(func(on: bool):
			AudioMgr.play_sfx("click")
			_graph.set_species_visible(sid, on)
		)
		row.add_child(chk)

		var cnt := Label.new()
		cnt.text = "0"
		cnt.custom_minimum_size = Vector2(46, 0)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cnt.add_theme_font_size_override("font_size", 13)
		row.add_child(cnt)
		_legend_counts[sid] = cnt

		var info_btn := Button.new()
		info_btn.text = "🔍"
		info_btn.tooltip_text = "Steckbrief anzeigen"
		info_btn.custom_minimum_size = Vector2(30, 0)
		info_btn.pressed.connect(func():
			emit_signal("species_focus_requested", sid)
		)
		row.add_child(info_btn)
		_legend_box.add_child(row)

	# Challenge-Karte
	_challenge_card.visible = sim.is_challenge_mode
	if sim.is_challenge_mode:
		_challenge_title_lbl.text = "★ " + str(sim.active_challenge.get("title", "Aufgabe"))
		_challenge_desc_lbl.text = HabitatData.get_localized(sim.active_challenge, "description", is_forscher)
		_challenge_tip_lbl.text = "Tipp: " + HabitatData.get_localized(sim.active_challenge, "tip", is_forscher)
		_challenge_tip_lbl.visible = false


func set_forscher_mode(forscher: bool) -> void:
	is_forscher = forscher
	if is_forscher:
		UITheme.style_accent_button(_forscher_btn, UITheme.COL_INFO)
		_reset_button_style(_entdecker_btn)
	else:
		UITheme.style_accent_button(_entdecker_btn, UITheme.COL_INFO)
		_reset_button_style(_forscher_btn)

	if sim == null or sim.habitat.is_empty():
		return

	var env_cfg: Dictionary = sim.habitat.get("env_factor", {})
	_env_name_lbl.text = HabitatData.get_localized(env_cfg, "name", is_forscher)
	_env_desc_lbl.text = HabitatData.get_localized(env_cfg, "description", is_forscher)

	# Forscher-Schieberegler & CSV nur im Forscher-Modus (+ Offener Modus)
	_forscher_section.visible = is_forscher and not sim.is_challenge_mode
	if not is_forscher:
		sim.reset_forscher_params()

	# Event-Tooltips & Challenge-Texte aktualisieren
	for ev in sim.habitat.get("events", []):
		var eid := str(ev["id"])
		if _event_buttons.has(eid):
			(_event_buttons[eid] as Button).tooltip_text = HabitatData.get_localized(ev, "description", is_forscher)

	if sim.is_challenge_mode:
		_challenge_desc_lbl.text = HabitatData.get_localized(sim.active_challenge, "description", is_forscher)
		_challenge_tip_lbl.text = "Tipp: " + HabitatData.get_localized(sim.active_challenge, "tip", is_forscher)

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
func _on_toggle_play() -> void:
	AudioMgr.play_sfx("click")
	if sim:
		sim.is_running = not sim.is_running
		_sync_play_button()


func _sync_play_button() -> void:
	if sim == null:
		return
	if sim.is_running:
		_play_btn.text = "⏸ Pause"
		UITheme.style_accent_button(_play_btn, UITheme.COL_WARN)
	else:
		_play_btn.text = "▶ Start"
		UITheme.style_accent_button(_play_btn, UITheme.COL_ACCENT)


func _sync_speed_buttons() -> void:
	if sim == null:
		return
	for spd in _speed_btns.keys():
		var b := _speed_btns[spd] as Button
		if is_equal_approx(float(spd), sim.speed_multiplier):
			UITheme.style_accent_button(b, UITheme.COL_ACCENT)
		else:
			_reset_button_style(b)


func _sync_audio_ui(is_muted: bool) -> void:
	if _audio_mute_btn:
		_audio_mute_btn.text = "🔇" if is_muted else "🔊"


func _on_sim_state_updated() -> void:
	if sim == null or sim.habitat.is_empty():
		return

	_day_lbl.text = "Tag %d" % int(floor(sim.sim_day))

	# Umweltfaktor-Anzeige + Warnfarbe
	var env_cfg: Dictionary = sim.habitat.get("env_factor", {})
	var min_safe := float(env_cfg.get("min_safe", 28.0))
	_env_val_lbl.text = "%d %%" % int(round(sim.env_value))
	_env_bar.value = sim.env_value
	if not sim.is_challenge_mode:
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
		_pred_banner_lbl.text = "🔎 Vermutung für %s: „%s“ – Auswertung in %d Tagen" % [str(tsp.get("name", "")), guess_txt, int(ceil(rem))]
	else:
		_pred_banner.visible = false

	# Live-Zustand im offenen Steckbrief aktualisieren
	if _species_card.visible and _selected_agent != null and is_instance_valid(_selected_agent):
		_update_species_card_live(_selected_agent)


func _format_event_button_label(ev: Dictionary, cooldown: float) -> String:
	var icon := "⚡"
	var k := str(ev.get("kind", "disturbance"))
	if k == "measure":
		icon = "🌱"
	elif k == "natural":
		icon = "🌿"
	var base := "%s %s" % [icon, str(ev.get("name", ""))]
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

	# Vorhersage-Stopp auslösen, wenn aktiviert & noch keine Vorhersage läuft
	if prediction_stop_enabled and sim.active_prediction.is_empty() and ev.has("prediction"):
		sim.is_running = false
		_sync_play_button()
		_pending_event_id = event_id
		var pred: Dictionary = ev["prediction"]
		_pred_title_lbl.text = "💡 Vorhersage-Stopp: %s" % str(ev["name"])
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
		_res_title_lbl.text = "🌟 Klasse eingeschätzt!"
		_res_title_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	else:
		AudioMgr.play_sfx("hint")
		_res_title_lbl.text = "🔎 Spannende Beobachtung!"
		_res_title_lbl.add_theme_color_override("font_color", UITheme.COL_INFO)

	_res_body_lbl.text = (
		"Ereignis: %s\nDeine Vermutung für %s: „%s“\nTatsächliche Entwicklung: „%s“ (%d → %d)\n\n%s"
		% [str(res["event_name"]), sp_name, guess_txt, actual_txt, int(round(float(res["start_value"]))), int(round(float(res["end_value"]))), expl]
	)
	_res_action_btn.text = "Weiter beobachten ▶"
	_res_reflection_btn.visible = true
	_result_dialog.visible = true
	_sync_dimmer()


func _on_challenge_updated(status: Dictionary) -> void:
	if not _challenge_card.visible:
		return
	_challenge_bar.value = float(status.get("progress", 0.0)) * 100.0
	var cur := int(floor(float(status.get("current_days", 0.0))))
	var tgt := int(round(float(status.get("target_days", 60.0))))
	var req_ev := str(status.get("required_event", ""))
	if not req_ev.is_empty() and not bool(status.get("required_event_done", false)):
		var ev := HabitatData.get_event_by_id(sim.habitat, req_ev)
		_challenge_status_lbl.text = "Erst Maßnahme auslösen: %s" % str(ev.get("name", req_ev))
	else:
		_challenge_status_lbl.text = "Fortschritt: %d / %d Tage" % [cur, tgt]


func _on_challenge_quiz_triggered(ch: Dictionary) -> void:
	_sync_play_button()
	AudioMgr.play_sfx("prediction")
	var q: Dictionary = ch.get("quiz_question", {})
	_quiz_prompt_lbl.text = HabitatData.get_localized(q, "prompt", is_forscher)
	_quiz_feedback_lbl.visible = false
	_quiz_continue_btn.visible = false

	for c in _quiz_options_box.get_children():
		c.queue_free()

	for opt in q.get("options", []):
		var opt_dict: Dictionary = opt
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.text = "• " + HabitatData.get_localized(opt_dict, "text", is_forscher)
		b.pressed.connect(func():
			var is_ok := bool(opt_dict.get("correct", false))
			_quiz_feedback_lbl.visible = true
			_quiz_feedback_lbl.text = HabitatData.get_localized(opt_dict, "feedback", is_forscher)
			if is_ok:
				AudioMgr.play_sfx("success")
				_quiz_feedback_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT)
				_quiz_continue_btn.visible = true
			else:
				AudioMgr.play_sfx("hint")
				_quiz_feedback_lbl.add_theme_color_override("font_color", UITheme.COL_WARN)
		)
		_quiz_options_box.add_child(b)

	_quiz_dialog.visible = true
	_sync_dimmer()


func _on_challenge_finished(success: bool, reason: String) -> void:
	_sync_play_button()
	if success:
		AudioMgr.play_sfx("success")
		_res_title_lbl.text = "⭐⭐⭐ Aufgabe geschafft!"
		_res_title_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT)
		_res_body_lbl.text = "%s\n\nDu kannst dein Ergebnis jetzt auf der Reflexions-Karte anschauen und als PNG-Bild speichern!" % reason
		_res_action_btn.text = "Weiter experimentieren"
	else:
		AudioMgr.play_sfx("hint")
		_res_title_lbl.text = "↺ Noch ein Versuch!"
		_res_title_lbl.add_theme_color_override("font_color", UITheme.COL_WARN)
		_res_body_lbl.text = "%s\n\nTipp: %s\nKlicke auf „Reset“ in der oberen Leiste, um die Aufgabe direkt neu zu starten." % [
			reason,
			HabitatData.get_localized(sim.active_challenge, "tip", is_forscher)
		]
		_res_action_btn.text = "Verstanden"

	_res_reflection_btn.visible = true
	_result_dialog.visible = true
	_sync_dimmer()


func show_species_card(agent: Agent3D) -> void:
	_selected_agent = agent
	if agent == null or not is_instance_valid(agent) or sim == null:
		_species_card.visible = false
		return

	var sp := HabitatData.get_species_by_id(sim.habitat, agent.species_id)
	if sp.is_empty():
		_species_card.visible = false
		return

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


func _on_export_csv_pressed() -> void:
	AudioMgr.play_sfx("click")
	if sim == null:
		return
	var csv := sim.build_csv_export()
	var filename := "oeko_diorama_%s_daten.csv" % str(sim.habitat.get("id", "daten"))
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(csv.to_utf8_buffer(), filename, "text/csv")
		_csv_status_lbl.text = "CSV-Download gestartet!"
	else:
		var dir_path := "user://auswertungen"
		DirAccess.make_dir_recursive_absolute(dir_path)
		var full := dir_path + "/" + filename
		var f := FileAccess.open(full, FileAccess.WRITE)
		if f:
			f.store_string(csv)
			f.close()
			_csv_status_lbl.text = "CSV gespeichert:\n%s" % ProjectSettings.globalize_path(full)
		else:
			_csv_status_lbl.text = "Fehler beim CSV-Export."


func _on_viewport_resized() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var compact := vp.x < 1140.0
	if _left_panel:
		_left_panel.offset_right = 248 if compact else 286
	if _right_panel:
		_right_panel.offset_left = -296 if compact else -336
	if _start_col:
		_start_col.custom_minimum_size.x = clampf(vp.x - 72.0, 620.0, 920.0)
	if _reflection_card:
		_reflection_card.custom_minimum_size = Vector2(minf(680.0, vp.x - 40.0), minf(560.0, vp.y - 40.0))
	if _foodweb_overlay:
		_foodweb_overlay.custom_minimum_size = Vector2(minf(560.0, vp.x - 40.0), minf(420.0, vp.y - 40.0))


func _trend_label(t: String) -> String:
	match t:
		"up":
			return "steigt"
		"down":
			return "sinkt"
		_:
			return "bleibt gleich"
