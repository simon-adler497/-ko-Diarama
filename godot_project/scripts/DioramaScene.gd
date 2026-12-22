class_name DioramaScene
extends Node3D

## Verwaltet die 3D-Szene des aktiven Lebensraums:
## - Lädt den passenden Diorama-Sockel (.glb)
## - Beleuchtung, Himmel/Umgebung & dezente Event-Wettereffekte (Regen, Schnee, Dürre, Bläschen)
## - Synchronisiert sichtbare 3D-Agenten (Tiere & Pflanzen) mit SimulationManager
## - Passt beim Gewässer die Wassertrübung / Algenblüte dynamisch an

signal agent_selected(agent: Agent3D)

var sim: SimulationManager
var camera_ctrl: CameraController

var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _base_holder: Node3D
var _agents_holder: Node3D
var _weather_holder: Node3D

var _model_cache: Dictionary = {}        # path -> PackedScene
var _agent_pools: Dictionary = {}        # species_id -> Array[Agent3D]
var _selected_agent: Agent3D = null
var _water_material: StandardMaterial3D = null
var _weather_particles: GPUParticles3D = null
var _active_weather: String = "none"
var _base_sky_color: Color = Color(0.86, 0.93, 0.97)
var _base_sun_color: Color = Color(1.0, 0.96, 0.88)


func _ready() -> void:
	_setup_lighting_and_env()

	_base_holder = Node3D.new()
	_base_holder.name = "BaseHolder"
	add_child(_base_holder)

	_agents_holder = Node3D.new()
	_agents_holder.name = "AgentsHolder"
	add_child(_agents_holder)

	_weather_holder = Node3D.new()
	_weather_holder.name = "WeatherHolder"
	add_child(_weather_holder)

	camera_ctrl = CameraController.new()
	camera_ctrl.name = "CameraController"
	add_child(camera_ctrl)
	camera_ctrl.agent_clicked.connect(_on_agent_clicked)
	camera_ctrl.empty_clicked.connect(_on_empty_clicked)


func bind_simulation(simulation: SimulationManager) -> void:
	sim = simulation
	if not sim.state_updated.is_connected(_on_sim_state_updated):
		sim.state_updated.connect(_on_sim_state_updated)
	if not sim.micro_feedback.is_connected(_on_micro_feedback):
		sim.micro_feedback.connect(_on_micro_feedback)


func _setup_lighting_and_env() -> void:
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _base_sky_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.95, 0.98)
	env.ambient_light_energy = 0.62
	_world_env.environment = env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.light_energy = 1.15
	_sun.light_color = _base_sun_color
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.04
	_sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	add_child(_sun)

	_fill_light = DirectionalLight3D.new()
	_fill_light.light_energy = 0.35
	_fill_light.light_color = Color(0.84, 0.92, 1.0)
	_fill_light.shadow_enabled = false
	_fill_light.rotation_degrees = Vector3(-28.0, -145.0, 0.0)
	add_child(_fill_light)


func build_for_habitat(habitat: Dictionary) -> void:
	_clear_diorama()

	_base_sky_color = Color.html(str(habitat.get("sky_color", "#DCEFF7")))
	_base_sun_color = Color.html(str(habitat.get("sun_color", "#FFF6DF")))
	_world_env.environment.background_color = _base_sky_color
	_sun.light_color = _base_sun_color

	var is_aquatic := bool(habitat.get("is_aquatic", false))
	camera_ctrl.reset_view(is_aquatic)

	# Sockel laden
	var base_path := str(habitat.get("base_model", ""))
	if not base_path.is_empty() and ResourceLoader.exists(base_path):
		var base_scene := _load_model(base_path)
		if base_scene != null:
			var inst := base_scene.instantiate()
			_base_holder.add_child(inst)
			if is_aquatic:
				_find_water_material(inst)

	# Pools initialisieren
	_agent_pools.clear()
	for sp in habitat.get("species", []):
		_agent_pools[sp["id"]] = []

	_sync_agents_to_sim()


func _clear_diorama() -> void:
	_selected_agent = null
	_water_material = null
	_active_weather = "none"
	for child in _base_holder.get_children():
		child.queue_free()
	for child in _agents_holder.get_children():
		child.queue_free()
	for child in _weather_holder.get_children():
		child.queue_free()
	_weather_particles = null
	_agent_pools.clear()


func _find_water_material(node: Node) -> void:
	if node is MeshInstance3D and "water" in node.name.to_lower():
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var mat := mi.get_active_material(0)
			if mat is StandardMaterial3D:
				var dup := mat.duplicate() as StandardMaterial3D
				dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mi.set_surface_override_material(0, dup)
				_water_material = dup
				return
	for child in node.get_children():
		_find_water_material(child)


func _load_model(path: String) -> PackedScene:
	if _model_cache.has(path):
		return _model_cache[path] as PackedScene
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is PackedScene:
			_model_cache[path] = res
			return res
	return null


func _process(delta: float) -> void:
	if sim == null or sim.habitat.is_empty():
		return

	var eff_speed := sim.speed_multiplier if sim.is_running else 0.0
	var min_safe := float(sim.habitat.get("env_factor", {}).get("min_safe", 28.0))

	for sid in _agent_pools.keys():
		var pool: Array = _agent_pools[sid]
		var energy := float(sim.species_energy.get(sid, 75.0))
		for ag in pool:
			if is_instance_valid(ag):
				(ag as Agent3D).tick_agent(delta, eff_speed, energy, sim.env_value, min_safe)


func _on_sim_state_updated() -> void:
	if sim == null or sim.habitat.is_empty():
		return
	_sync_agents_to_sim()
	_update_environment_visuals()


func _sync_agents_to_sim() -> void:
	if sim == null:
		return
	var is_drought := (sim.current_weather == "drought" or sim.current_weather == "heat")
	var is_aquatic := bool(sim.habitat.get("is_aquatic", false))

	for sp in sim.species_list:
		var sid: String = sp["id"]
		if not _agent_pools.has(sid):
			_agent_pools[sid] = []
		var pool: Array = _agent_pools[sid]

		var pop := float(sim.populations.get(sid, 0.0))
		var tier := str(sp.get("tier", "primary"))
		var cap := maxf(10.0, float(sp.get("carrying_capacity", 60.0)))
		var max_vis := 16 if tier == "producer" else (14 if tier == "primary" else 7)
		var desired := 0
		if pop >= 0.4:
			var frac := clampf(pop / cap, 0.0, 1.0)
			desired = clampi(int(round(frac * float(max_vis))), 1, max_vis)

		# Spawnen
		while pool.size() < desired:
			var ag := _spawn_agent(sp, is_aquatic)
			pool.append(ag)

		# Despawnen (ausgewählten Agenten möglichst behalten, solange desired >= 1)
		while pool.size() > desired:
			var idx := pool.size() - 1
			if pool[idx] == _selected_agent and idx > 0:
				idx = 0
			var removed := pool[idx] as Agent3D
			pool.remove_at(idx)
			if removed == _selected_agent:
				_selected_agent = null
				emit_signal("agent_selected", null)
			if is_instance_valid(removed):
				removed.queue_free()

		# Pflanzen-Optik live aktualisieren
		if sp.get("movement", "") == "plant":
			for ag in pool:
				if is_instance_valid(ag):
					(ag as Agent3D).update_plant_visual(pop, sim.env_value, is_drought)


func sample_ground_height(x: float, z: float) -> float:
	# Berechnet die exakte Oberflächenhöhe der Hügel/Flächen im jeweiligen Diorama
	# (Blender (X, Y, Z) -> Godot (X, Z, -Y)), damit Tiere sauber über Hügel laufen!
	if sim == null or sim.habitat.is_empty():
		return 0.0
	var hid := str(sim.habitat.get("id", ""))
	var h := 0.0
	match hid:
		"wiese":
			# Hügel in build_diorama_bases.py: Blender (-3.5, 3.2, -0.10), r=2.2, scale=(1.35, 1.05, 0.24)
			h = maxf(h, _ellipsoid_height(x, z, -3.5, -3.2, 2.2 * 1.35, 2.2 * 1.05, -0.10, 2.2 * 0.24))
		"wald":
			# Mooshügel 1: Blender (3.6, 3.4, -0.08), r=2.5, scale=(1.2, 1.1, 0.22)
			h = maxf(h, _ellipsoid_height(x, z, 3.6, -3.4, 2.5 * 1.2, 2.5 * 1.1, -0.08, 2.5 * 0.22))
			# Mooshügel 2: Blender (-3.8, -3.2, -0.08), r=1.9, scale=(1.1, 1.2, 0.18)
			h = maxf(h, _ellipsoid_height(x, z, -3.8, 3.2, 1.9 * 1.1, 1.9 * 1.2, -0.08, 1.9 * 0.18))
		"stadt":
			# Parkfläche: Blender center (-0.4, 2.4), size (6.2, 4.6), top at Z = 0.05
			if absf(x - (-0.4)) <= 3.1 and absf(z - (-2.4)) <= 2.3:
				h = 0.05
	return h


func _ellipsoid_height(x: float, z: float, cx: float, cz: float, rx: float, rz: float, cy: float, ry: float) -> float:
	var dx := (x - cx) / maxf(rx, 0.01)
	var dz := (z - cz) / maxf(rz, 0.01)
	var d2 := dx * dx + dz * dz
	if d2 >= 1.0:
		return 0.0
	return maxf(0.0, cy + ry * sqrt(1.0 - d2))


func _spawn_agent(sp: Dictionary, is_aquatic: bool) -> Agent3D:
	var ag := Agent3D.new()
	var model_path := str(sp.get("model", ""))
	var scene := _load_model(model_path)
	var mov := str(sp.get("movement", "walk"))

	# Rand-Bäume/Häuser bei Land-Dioramen sauber aussparen
	var b_min := Vector2(-3.3, -3.3)
	var b_max := Vector2(3.3, 3.3)
	var spawn_pos := Vector3(randf_range(b_min.x, b_max.x), 0.0, randf_range(b_min.y, b_max.y))

	if is_aquatic:
		if mov == "shore_patrol":
			spawn_pos = Vector3(randf_range(-3.6, 4.2), float(sp.get("y_offset", 0.18)), randf_range(-5.1, -4.0))
		elif mov.begins_with("swim"):
			b_min = Vector2(-2.9, -2.8)
			b_max = Vector2(4.8, 4.8)
			spawn_pos = Vector3(randf_range(b_min.x, b_max.x), randf_range(-1.25, -0.35), randf_range(b_min.y, b_max.y))
		elif mov == "plant":
			if sp.get("id", "") == "algen":
				spawn_pos = Vector3(randf_range(-2.6, 4.6), float(sp.get("y_offset", -0.22)), randf_range(-2.5, 4.6))
			else:
				spawn_pos = Vector3(randf_range(-2.7, 4.5), float(sp.get("y_offset", -1.55)), randf_range(-2.6, 4.5))

	var ground_cb := Callable() if is_aquatic else Callable(self, "sample_ground_height")
	ag.setup(sp, scene, spawn_pos, b_min, b_max, ground_cb)
	_agents_holder.add_child(ag)
	return ag


func _update_environment_visuals() -> void:
	# 1. Wasser-Trübung & Algen-Grünstich im Gewässer
	if _water_material != null:
		var clear_col := Color(0.28, 0.72, 0.85, 0.36)
		var murky_col := Color(0.22, 0.56, 0.24, 0.78)
		_water_material.albedo_color = clear_col.lerp(murky_col, sim.water_turbidity)

	# 2. Sanfte Licht-/Himmelstönung je Wetter-Event
	var target_sky := _base_sky_color
	var target_sun := _base_sun_color
	match sim.current_weather:
		"drought", "heat":
			target_sky = _base_sky_color.lerp(Color(0.98, 0.88, 0.72), 0.45)
			target_sun = Color(1.0, 0.86, 0.62)
		"rain":
			target_sky = _base_sky_color.lerp(Color(0.68, 0.77, 0.84), 0.42)
			target_sun = Color(0.84, 0.90, 0.96)
		"snow":
			target_sky = _base_sky_color.lerp(Color(0.86, 0.91, 0.97), 0.5)
			target_sun = Color(0.90, 0.94, 1.0)
	_world_env.environment.background_color = _world_env.environment.background_color.lerp(target_sky, 0.15)
	_sun.light_color = _sun.light_color.lerp(target_sun, 0.15)

	# 3. Wetter-Partikel (Regen, Schnee, Sauerstoffbläschen)
	if sim.current_weather != _active_weather:
		_active_weather = sim.current_weather
		_rebuild_weather_particles(_active_weather)


func _rebuild_weather_particles(weather: String) -> void:
	for child in _weather_holder.get_children():
		child.queue_free()
	_weather_particles = null

	if weather not in ["rain", "snow", "aeration"]:
		return

	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX

	var mesh := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	if weather == "rain":
		p.amount = 90
		p.lifetime = 1.1
		p.position = Vector3(0.0, 6.2, 0.0)
		pm.emission_box_extents = Vector3(5.5, 0.4, 5.5)
		pm.direction = Vector3(0.0, -1.0, 0.0)
		pm.initial_velocity_min = 6.5
		pm.initial_velocity_max = 8.0
		pm.gravity = Vector3(0.0, -2.0, 0.0)
		mesh.size = Vector3(0.03, 0.32, 0.03)
		mat.albedo_color = Color(0.55, 0.78, 0.98, 0.65)
	elif weather == "snow":
		p.amount = 85
		p.lifetime = 3.2
		p.position = Vector3(0.0, 6.0, 0.0)
		pm.emission_box_extents = Vector3(5.5, 0.4, 5.5)
		pm.direction = Vector3(0.0, -1.0, 0.0)
		pm.spread = 22.0
		pm.initial_velocity_min = 1.2
		pm.initial_velocity_max = 2.0
		pm.gravity = Vector3(0.0, -0.4, 0.0)
		mesh.size = Vector3(0.09, 0.09, 0.09)
		mat.albedo_color = Color(0.98, 0.99, 1.0, 0.85)
	elif weather == "aeration":
		p.amount = 65
		p.lifetime = 1.6
		p.position = Vector3(1.0, -1.45, 1.0)
		pm.emission_box_extents = Vector3(3.8, 0.1, 3.8)
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 12.0
		pm.initial_velocity_min = 0.85
		pm.initial_velocity_max = 1.35
		pm.gravity = Vector3(0.0, 0.25, 0.0)
		mesh.size = Vector3(0.09, 0.09, 0.09)
		mat.albedo_color = Color(0.85, 0.97, 1.0, 0.78)

	mesh.material = mat
	p.process_material = pm
	p.draw_pass_1 = mesh
	_weather_holder.add_child(p)
	_weather_particles = p


func _on_micro_feedback(species_id: String, kind: String) -> void:
	var pool: Array = _agent_pools.get(species_id, [])
	if pool.is_empty():
		return
	var ag := pool[randi() % pool.size()] as Agent3D
	if is_instance_valid(ag):
		ag.trigger_micro_fx(kind)


func _on_agent_clicked(node: Node) -> void:
	if node is Agent3D:
		select_agent(node as Agent3D)


func _on_empty_clicked() -> void:
	select_agent(null)


func select_species_by_id(species_id: String) -> void:
	var pool: Array = _agent_pools.get(species_id, [])
	if not pool.is_empty() and is_instance_valid(pool[0]):
		select_agent(pool[0] as Agent3D)


func select_agent(agent: Agent3D) -> void:
	if _selected_agent != null and is_instance_valid(_selected_agent):
		_selected_agent.set_selected(false)
	_selected_agent = agent
	if _selected_agent != null:
		_selected_agent.set_selected(true)
		AudioMgr.play_animal_sound(_selected_agent.species_id)
	emit_signal("agent_selected", _selected_agent)
