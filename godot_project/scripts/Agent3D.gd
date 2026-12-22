class_name Agent3D
extends Node3D

## Repräsentiert ein einzelnes 3D-Tier oder eine 3D-Pflanze im Diorama.
## - Lädt das Blender-.glb-Modell und erkennt Child-Nodes (head, tail, wing_left, wing_right)
## - Animiert artspezifisch (Hoppeln, Huschen, Laufen, Kreisen, Schwimmen, Uferpatrouille, Wiegen)
## - Zeigt Auswahlring + kleine Herz-/Jagd-/Warn-Effekte + Live-Status für den Steckbrief

var species_id: String = ""
var species_data: Dictionary = {}
var movement_mode: String = "walk"
var is_selected: bool = false

var live_status_entdecker: String = "sucht Futter"
var live_status_forscher: String = "Nahrungssuche"
var live_energy: float = 75.0

var _model_root: Node3D
var _head_node: Node3D
var _tail_node: Node3D
var _wing_left: Node3D
var _wing_right: Node3D

var _head_rest_rot: Vector3 = Vector3.ZERO
var _tail_rest_rot: Vector3 = Vector3.ZERO
var _wing_l_rest_rot: Vector3 = Vector3.ZERO
var _wing_r_rest_rot: Vector3 = Vector3.ZERO

var _selection_ring: MeshInstance3D
var _fx_badge: MeshInstance3D
var _fx_timer: float = 0.0
var _fx_base_y: float = 0.9

var _base_scale: float = 1.0
var _base_y: float = 0.0
var _bounds_min: Vector2 = Vector2(-4.4, -4.4)
var _bounds_max: Vector2 = Vector2(4.4, 4.4)
var _ground_height_fn: Callable = Callable()

var _target_pos: Vector3 = Vector3.ZERO
var _phase: float = 0.0
var _state_timer: float = 0.0
var _move_speed: float = 1.2
var _circle_angle: float = 0.0
var _circle_radius: float = 3.2
var _is_resting: bool = false
var _mesh_instances: Array[MeshInstance3D] = []
var _orig_colors: Dictionary = {} # MeshInstance3D -> Array[Color]


func setup(sp: Dictionary, packed_scene: PackedScene, spawn_pos: Vector3, bounds_min: Vector2, bounds_max: Vector2, ground_height_fn: Callable = Callable()) -> void:
	species_data = sp
	species_id = str(sp.get("id", ""))
	movement_mode = str(sp.get("movement", "walk"))
	_base_scale = float(sp.get("scale", 1.0))
	_base_y = float(sp.get("y_offset", 0.0))
	_bounds_min = bounds_min
	_bounds_max = bounds_max
	_ground_height_fn = ground_height_fn
	_phase = randf() * TAU
	_circle_angle = randf() * TAU
	_circle_radius = randf_range(2.2, 4.3)
	_state_timer = randf_range(1.5, 4.5)

	var ground_y := _sample_ground_y(spawn_pos.x, spawn_pos.z)
	position = Vector3(spawn_pos.x, ground_y, spawn_pos.z)
	_target_pos = position

	match movement_mode:
		"hop":
			_move_speed = 1.65
		"scurry":
			_move_speed = 2.05
		"walk":
			_move_speed = 1.35
		"circle_air":
			_move_speed = 0.72
		"swim_mid":
			_move_speed = 1.25
		"swim_swarm":
			_move_speed = 0.85
		"shore_patrol":
			_move_speed = 0.75
		_:
			_move_speed = 0.0

	# Modell instanziieren
	_model_root = Node3D.new()
	_model_root.name = "ModelRoot"
	_model_root.scale = Vector3.ONE * _base_scale
	add_child(_model_root)

	if packed_scene != null:
		var inst := packed_scene.instantiate()
		_model_root.add_child(inst)
		_discover_parts(inst)
	else:
		# Fallback-Kapsel falls Modell fehlt
		var fallback := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.22
		cap.height = 0.55
		fallback.mesh = cap
		fallback.position.y = 0.35
		_model_root.add_child(fallback)

	_create_collider()
	_create_selection_ring()
	_create_fx_badge()

	if movement_mode == "plant":
		rotation.y = randf() * TAU
		live_status_entdecker = "wächst in der Sonne"
		live_status_forscher = "Photosynthese aktiv"
	else:
		_pick_new_target()


func get_species_id() -> String:
	return species_id


func _discover_parts(node: Node) -> void:
	var n_low := node.name.to_lower()
	if node is Node3D:
		if n_low == "head" or n_low.begins_with("head"):
			_head_node = node as Node3D
			_head_rest_rot = _head_node.rotation
		elif n_low == "tail" or n_low.begins_with("tail"):
			_tail_node = node as Node3D
			_tail_rest_rot = _tail_node.rotation
		elif n_low == "wing_left" or n_low.begins_with("wing_left"):
			_wing_left = node as Node3D
			_wing_l_rest_rot = _wing_left.rotation
		elif n_low == "wing_right" or n_low.begins_with("wing_right"):
			_wing_right = node as Node3D
			_wing_r_rest_rot = _wing_right.rotation

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		_mesh_instances.append(mi)
		# Einzigartige Material-Kopien für Pflanzen-Tönung (Dürre / Blüte)
		if movement_mode == "plant" and mi.mesh != null:
			var cols: Array = []
			for s_idx in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s_idx)
				if mat is StandardMaterial3D:
					var dup := mat.duplicate() as StandardMaterial3D
					mi.set_surface_override_material(s_idx, dup)
					cols.append(dup.albedo_color)
				else:
					cols.append(Color.WHITE)
			_orig_colors[mi] = cols

	for child in node.get_children():
		_discover_parts(child)


func _create_collider() -> void:
	var body := StaticBody3D.new()
	body.name = "PickBody"
	var shape := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.58 * maxf(_base_scale, 0.85)
	shape.shape = sph
	shape.position = Vector3(0.0, 0.35 * _base_scale, 0.0)
	body.add_child(shape)
	add_child(body)


func _create_selection_ring() -> void:
	_selection_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.52
	torus.rings = 18
	torus.ring_segments = 8
	_selection_ring.mesh = torus

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.86, 0.22, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.82, 0.15)
	mat.emission_energy_multiplier = 1.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_selection_ring.material_override = mat
	_selection_ring.position.y = 0.06
	_selection_ring.visible = false
	add_child(_selection_ring)


func _create_fx_badge() -> void:
	_fx_badge = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.13
	sph.height = 0.26
	sph.radial_segments = 10
	sph.rings = 6
	_fx_badge.mesh = sph

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.95, 0.35, 0.48)
	_fx_badge.material_override = mat
	_fx_badge.visible = false
	add_child(_fx_badge)


func set_selected(sel: bool) -> void:
	is_selected = sel
	if _selection_ring:
		_selection_ring.visible = sel


func trigger_micro_fx(kind: String) -> void:
	if _fx_badge == null:
		return
	var mat := _fx_badge.material_override as StandardMaterial3D
	match kind:
		"breed":
			mat.albedo_color = Color(0.95, 0.32, 0.52) # Herz-Rosa
		"hunt":
			mat.albedo_color = Color(0.96, 0.58, 0.15) # Jagd-Orange
		"warn":
			mat.albedo_color = Color(0.92, 0.20, 0.18) # Warn-Rot
		_:
			mat.albedo_color = Color(0.32, 0.82, 0.42) # Fressen-Grün
	_fx_timer = 1.6
	_fx_base_y = 0.85 * _base_scale
	_fx_badge.position = Vector3(0.0, _fx_base_y, 0.0)
	_fx_badge.visible = true


func update_plant_visual(biomass_pct: float, env_pct: float, is_drought: bool) -> void:
	if movement_mode != "plant":
		return
	var h_scale := clampf(0.45 + (biomass_pct / 100.0) * 0.78, 0.38, 1.28)
	_model_root.scale = Vector3(_base_scale * (0.75 + 0.35 * biomass_pct / 100.0), _base_scale * h_scale, _base_scale * (0.75 + 0.35 * biomass_pct / 100.0))

	# Trockenheits- oder Blüte-Tönung
	var dry_factor := 0.0
	if is_drought or env_pct < 38.0:
		dry_factor = clampf((40.0 - env_pct) / 35.0, 0.0, 0.72)
	var dry_tint := Color(0.76, 0.68, 0.38)

	for mi in _mesh_instances:
		if not _orig_colors.has(mi):
			continue
		var cols: Array = _orig_colors[mi]
		for i in range(cols.size()):
			var mat := mi.get_surface_override_material(i) as StandardMaterial3D
			if mat != null:
				mat.albedo_color = (cols[i] as Color).lerp(dry_tint, dry_factor)

	if dry_factor > 0.35:
		live_status_entdecker = "leidet unter Trockenheit"
		live_status_forscher = "Trockenstress (geringe Photosynthese)"
	elif biomass_pct < 30.0:
		live_status_entdecker = "stark abgefressen"
		live_status_forscher = "starker Fraßdruck / Regeneration"
	elif biomass_pct > 72.0:
		live_status_entdecker = "wächst und blüht prächtig"
		live_status_forscher = "hohe Primärproduktion"
	else:
		live_status_entdecker = "wächst gleichmäßig"
		live_status_forscher = "Photosynthese aktiv"


func _sample_ground_y(x: float, z: float) -> float:
	if movement_mode == "circle_air" or movement_mode.begins_with("swim") or movement_mode == "shore_patrol":
		return _base_y
	if _ground_height_fn.is_valid():
		return _base_y + float(_ground_height_fn.call(x, z))
	return _base_y


func tick_agent(delta: float, sim_speed: float, species_energy_val: float, env_val: float, min_env_safe: float) -> void:
	live_energy = species_energy_val
	# Im Pausenmodus bleiben alle Lebewesen wirklich stehen!
	if sim_speed <= 0.001:
		return

	var dt := delta * clampf(sim_speed, 0.4, 2.6)
	_phase += dt * 4.2

	# Auswahlring sanft pulsieren
	if _selection_ring and _selection_ring.visible:
		var pulse := 1.0 + sin(_phase * 1.4) * 0.08
		_selection_ring.scale = Vector3(pulse, 1.0, pulse)

	# Mikro-Effekt aufsteigen & ausblenden
	if _fx_timer > 0.0:
		_fx_timer -= delta
		var progress := 1.0 - clampf(_fx_timer / 1.6, 0.0, 1.0)
		_fx_badge.position.y = _fx_base_y + progress * 0.85
		var s := sin(progress * PI) * 1.15
		_fx_badge.scale = Vector3.ONE * maxf(s, 0.01)
		if _fx_timer <= 0.0:
			_fx_badge.visible = false

	# Pflanzen wiegen sanft im Wind / in der Strömung
	if movement_mode == "plant":
		_model_root.rotation.z = sin(_phase * 0.45) * 0.045
		_model_root.rotation.x = cos(_phase * 0.35) * 0.03
		return

	# Status-Texte aktualisieren
	var tier := str(species_data.get("tier", "primary"))
	if env_val < min_env_safe and species_data.get("aquatic_breather", false):
		live_status_entdecker = "Sauerstoffmangel!"
		live_status_forscher = "Hypoxie (O₂-Mangel)"
	elif _is_resting:
		live_status_entdecker = "ruht kurz"
		live_status_forscher = "Ruhephase"
	elif tier == "secondary":
		if species_energy_val < 52.0:
			live_status_entdecker = "jagt intensiv"
			live_status_forscher = "aktive Prädation"
		else:
			live_status_entdecker = "streift durchs Revier"
			live_status_forscher = "Revierpatrouille"
	else:
		if species_energy_val < 46.0:
			live_status_entdecker = "sucht dringend Futter"
			live_status_forscher = "Nahrungsmangel / Futtersuche"
		elif sin(_phase * 0.12) > 0.72:
			live_status_entdecker = "flieht vor Gefahr"
			live_status_forscher = "Fluchtverhalten"
		else:
			live_status_entdecker = "sucht Futter"
			live_status_forscher = "Nahrungsaufnahme"

	# Bewegung je nach Typ
	match movement_mode:
		"circle_air":
			_tick_circle_air(dt)
		"swim_mid", "swim_swarm":
			_tick_swim(dt)
		"shore_patrol":
			_tick_shore_patrol(dt)
		_:
			_tick_ground(dt)

	_animate_parts(dt)


func _tick_ground(dt: float) -> void:
	_state_timer -= dt
	if _state_timer <= 0.0:
		_is_resting = (randf() < 0.24)
		_state_timer = randf_range(1.4, 3.8)
		if not _is_resting:
			_pick_new_target()

	if _is_resting:
		_model_root.position.y = lerpf(_model_root.position.y, 0.0, clampf(dt * 8.0, 0.0, 1.0))
		return

	var to_target := Vector3(_target_pos.x - position.x, 0.0, _target_pos.z - position.z)
	var dist := to_target.length()
	if dist < 0.25:
		_pick_new_target()
		return

	var dir := to_target / dist
	position += dir * _move_speed * dt
	position.y = _sample_ground_y(position.x, position.z)

	var desired_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(dt * 6.0, 0.0, 1.0))

	if movement_mode == "hop":
		_model_root.position.y = absf(sin(_phase * 1.45)) * 0.24
	elif movement_mode == "scurry":
		_model_root.position.y = absf(sin(_phase * 2.6)) * 0.05
	else:
		_model_root.position.y = absf(sin(_phase * 1.35)) * 0.07


func _tick_circle_air(dt: float) -> void:
	_is_resting = false
	_circle_angle += _move_speed * dt
	var nx := cos(_circle_angle) * _circle_radius
	var nz := sin(_circle_angle) * _circle_radius
	var ny := _base_y + sin(_phase * 0.55) * 0.35
	var next_pos := Vector3(nx, ny, nz)
	var dir := (next_pos - position).normalized()
	position = next_pos
	if dir.length_squared() > 0.001:
		var desired_yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(dt * 5.0, 0.0, 1.0))
	_model_root.rotation.z = -0.22


func _tick_swim(dt: float) -> void:
	_is_resting = false
	var to_target := _target_pos - position
	var dist := to_target.length()
	if dist < 0.35:
		_pick_new_target()
		return
	var dir := to_target / dist
	position += dir * _move_speed * dt
	var desired_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(dt * 4.5, 0.0, 1.0))
	_model_root.position.y = sin(_phase * 0.9) * 0.04


func _tick_shore_patrol(dt: float) -> void:
	_state_timer -= dt
	if _state_timer <= 0.0:
		_is_resting = (randf() < 0.35)
		_state_timer = randf_range(1.8, 4.2)
		if not _is_resting:
			_pick_new_target()
	if _is_resting:
		return
	var to_target := Vector3(_target_pos.x - position.x, 0.0, _target_pos.z - position.z)
	var dist := to_target.length()
	if dist < 0.25:
		_pick_new_target()
		return
	var dir := to_target / dist
	position += dir * _move_speed * dt
	position.y = _sample_ground_y(position.x, position.z)
	var desired_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(dt * 4.5, 0.0, 1.0))


func _animate_parts(_dt: float) -> void:
	if _wing_left != null and _wing_right != null:
		var flap := sin(_phase * 2.1) * 0.42
		_wing_left.rotation = _wing_l_rest_rot + Vector3(0.0, 0.0, flap)
		_wing_right.rotation = _wing_r_rest_rot + Vector3(0.0, 0.0, -flap)

	if _tail_node != null:
		var wag_speed := 2.4 if movement_mode.begins_with("swim") else 1.5
		var wag_amp := 0.32 if movement_mode.begins_with("swim") else 0.18
		_tail_node.rotation = _tail_rest_rot + Vector3(0.0, sin(_phase * wag_speed) * wag_amp, 0.0)

	if _head_node != null:
		if movement_mode == "shore_patrol" and _is_resting:
			# Reiher späht ins Wasser
			_head_node.rotation = _head_rest_rot + Vector3(0.28 + sin(_phase * 0.8) * 0.12, 0.0, 0.0)
		else:
			_head_node.rotation = _head_rest_rot + Vector3(sin(_phase * 0.9) * 0.07, sin(_phase * 0.55) * 0.14, 0.0)


func _pick_new_target() -> void:
	if movement_mode == "shore_patrol":
		# Entlang des Nord- oder West-Ufers im Gewässer-Diorama
		if randf() < 0.5:
			_target_pos = Vector3(randf_range(-3.6, 4.4), _base_y, randf_range(-5.2, -3.9))
		else:
			_target_pos = Vector3(randf_range(-5.2, -3.9), _base_y, randf_range(-3.5, 4.2))
	elif movement_mode.begins_with("swim"):
		# Innerhalb des halbtransparenten Teich-Wasserwürfels (X: -3.2..5.2, Z: -3.0..5.2, Y: -1.3..-0.35)
		_target_pos = Vector3(
			randf_range(-3.0, 4.9),
			randf_range(-1.32, -0.35),
			randf_range(-2.9, 4.9)
		)
	else:
		_target_pos = Vector3(
			randf_range(_bounds_min.x, _bounds_max.x),
			_base_y,
			randf_range(_bounds_min.y, _bounds_max.y)
		)
