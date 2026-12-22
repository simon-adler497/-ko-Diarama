class_name CameraController
extends Node3D

## Sanfte Orbit- & Zoom-Kamera für Maus UND Touch (iPad/Tablet).
## - Ziehen (Maus links / 1 Finger) = Drehen um das Diorama
## - Mausrad / 2-Finger-Pinch = Zoomen
## - Neigungsgrenzen verhindern Clipping unter den Boden
## - Kurzer Klick / Tipp (< 10 px Bewegung) = Raycast-Auswahl eines Tiers/einer Pflanze

signal agent_clicked(agent: Node)
signal empty_clicked()

@export var target_point: Vector3 = Vector3(0.0, 0.4, 0.0)
@export var min_distance: float = 9.0
@export var max_distance: float = 23.0
@export var min_pitch_deg: float = 18.0
@export var max_pitch_deg: float = 72.0
@export var orbit_sensitivity: float = 0.28
@export var damping: float = 10.0

var camera: Camera3D

var _yaw_target: float = -38.0
var _pitch_target: float = 34.0
var _dist_target: float = 15.2

var _yaw_curr: float = -38.0
var _pitch_curr: float = 34.0
var _dist_curr: float = 15.2

var _mouse_dragging: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _drag_distance: float = 0.0

# Multi-Touch-Zustand
var _touches: Dictionary = {} # index -> Vector2
var _pinch_prev_dist: float = 0.0
var _touch_press_pos: Vector2 = Vector2.ZERO
var _touch_moved: float = 0.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.fov = 42.0
	camera.near = 0.1
	camera.far = 120.0
	add_child(camera)
	_apply_camera_transform()


func reset_view(is_aquatic: bool = false) -> void:
	_yaw_target = -40.0 if not is_aquatic else -34.0
	_pitch_target = 34.0 if not is_aquatic else 27.0
	_dist_target = 15.4
	target_point = Vector3(0.0, 0.35 if not is_aquatic else -0.35, 0.0)


func _process(delta: float) -> void:
	var t := clampf(delta * damping, 0.0, 1.0)
	_yaw_curr = lerpf(_yaw_curr, _yaw_target, t)
	_pitch_curr = lerpf(_pitch_curr, _pitch_target, t)
	_dist_curr = lerpf(_dist_curr, _dist_target, t)
	_apply_camera_transform()


func _apply_camera_transform() -> void:
	var yaw_r := deg_to_rad(_yaw_curr)
	var pitch_r := deg_to_rad(_pitch_curr)
	var horiz := cos(pitch_r) * _dist_curr
	var offset := Vector3(
		sin(yaw_r) * horiz,
		sin(pitch_r) * _dist_curr,
		cos(yaw_r) * horiz
	)
	camera.global_position = target_point + offset
	camera.look_at(target_point, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	# Maus-Eingabe
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mouse_dragging = true
				_press_pos = mb.position
				_drag_distance = 0.0
			else:
				if _mouse_dragging and _drag_distance < 10.0:
					_perform_raycast(mb.position)
				_mouse_dragging = false
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_dist_target = clampf(_dist_target - 1.2, min_distance, max_distance)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_dist_target = clampf(_dist_target + 1.2, min_distance, max_distance)

	elif event is InputEventMouseMotion and _mouse_dragging:
		var mm := event as InputEventMouseMotion
		_drag_distance += mm.relative.length()
		_yaw_target -= mm.relative.x * orbit_sensitivity
		_pitch_target = clampf(_pitch_target + mm.relative.y * orbit_sensitivity, min_pitch_deg, max_pitch_deg)

	# Touch-Eingabe (iPad / Tablet)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 1:
				_touch_press_pos = st.position
				_touch_moved = 0.0
			elif _touches.size() == 2:
				var pts: Array = _touches.values()
				_pinch_prev_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		else:
			if _touches.size() == 1 and _touch_moved < 14.0:
				_perform_raycast(st.position)
			_touches.erase(st.index)
			if _touches.size() < 2:
				_pinch_prev_dist = 0.0

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() == 1:
			_touch_moved += sd.relative.length()
			_yaw_target -= sd.relative.x * orbit_sensitivity * 1.15
			_pitch_target = clampf(_pitch_target + sd.relative.y * orbit_sensitivity * 1.15, min_pitch_deg, max_pitch_deg)
		elif _touches.size() >= 2:
			var pts: Array = _touches.values()
			var curr_dist := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _pinch_prev_dist > 1.0:
				var pinch_delta := curr_dist - _pinch_prev_dist
				_dist_target = clampf(_dist_target - pinch_delta * 0.03, min_distance, max_distance)
			_pinch_prev_dist = curr_dist


func _perform_raycast(screen_pos: Vector2) -> void:
	if camera == null:
		return
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 80.0
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		emit_signal("empty_clicked")
		return

	var collider: Node = hit.get("collider") as Node
	while collider != null:
		if collider.has_method("get_species_id"):
			emit_signal("agent_clicked", collider)
			return
		collider = collider.get_parent()
	emit_signal("empty_clicked")
