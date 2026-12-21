class_name TireMarks
extends Node2D

@export var max_strokes: int = 40
@export var max_total_points: int = 800
@export var max_points_per_stroke: int = 100
@export var mark_lifetime: float = 8.0
@export var mark_width: float = 7.0
@export var min_point_distance: float = 6.0
@export var mark_color: Color = Color(0.04, 0.04, 0.06, 0.58)

var _car: Car
var _emitting_stopped: bool = false
var _strokes: Array[Dictionary] = []
var _active_left: Dictionary = {}
var _active_right: Dictionary = {}
var _total_points: int = 0


func _ready() -> void:
	z_as_relative = false
	z_index = 0


func bind_car(target_car: Car) -> void:
	_car = target_car
	_emitting_stopped = false


func stop_emitting() -> void:
	_emitting_stopped = true
	_end_active_strokes()


func clear_marks() -> void:
	_active_left = {}
	_active_right = {}
	for entry in _strokes:
		var line: Line2D = entry.get("line")
		if is_instance_valid(line):
			line.queue_free()
	_strokes.clear()
	_total_points = 0


func get_stroke_count() -> int:
	return _strokes.size()


func get_total_point_count() -> int:
	return _total_points


func _physics_process(delta: float) -> void:
	_update_fading(delta)

	if _emitting_stopped or not is_instance_valid(_car) or not _car.is_driving_enabled():
		_end_active_strokes()
		return

	var should_mark: bool = _car.is_drifting() or _car.is_braking_hard() or _car.is_wheelspinning()
	if not should_mark:
		_end_active_strokes()
		return

	var wheel_positions: Array[Vector2] = _car.get_rear_wheel_world_positions()
	if wheel_positions.size() < 2:
		_end_active_strokes()
		return

	var left_pos: Vector2 = wheel_positions[0]
	var right_pos: Vector2 = wheel_positions[1]

	if _active_left.is_empty():
		_active_left = _start_stroke(left_pos)
	else:
		_active_left = _extend_stroke(_active_left, left_pos)

	if _active_right.is_empty():
		_active_right = _start_stroke(right_pos)
	else:
		_active_right = _extend_stroke(_active_right, right_pos)

	_enforce_limits()


func _start_stroke(world_pos: Vector2) -> Dictionary:
	var line := Line2D.new()
	line.antialiased = true
	line.width = mark_width
	line.default_color = mark_color
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.z_as_relative = false
	line.z_index = 0
	line.add_point(world_pos)
	add_child(line)
	_total_points += 1

	var entry := {
		"line": line,
		"age": 0.0,
		"active": true,
	}
	_strokes.append(entry)
	return entry


func _extend_stroke(entry: Dictionary, world_pos: Vector2) -> Dictionary:
	var line: Line2D = entry.get("line")
	if not is_instance_valid(line):
		return _start_stroke(world_pos)

	var count := line.get_point_count()
	if count > 0:
		var last_pos := line.get_point_position(count - 1)
		if last_pos.distance_to(world_pos) < min_point_distance:
			return entry

	if count >= max_points_per_stroke:
		var prev_pos := line.get_point_position(count - 1)
		entry["active"] = false
		var next_entry := _start_stroke(prev_pos)
		var next_line: Line2D = next_entry["line"]
		next_line.add_point(world_pos)
		_total_points += 1
		return next_entry

	line.add_point(world_pos)
	_total_points += 1
	return entry


func _end_active_strokes() -> void:
	if not _active_left.is_empty():
		_finalize_stroke(_active_left)
		_active_left = {}
	if not _active_right.is_empty():
		_finalize_stroke(_active_right)
		_active_right = {}


func _finalize_stroke(entry: Dictionary) -> void:
	var line: Line2D = entry.get("line")
	if not is_instance_valid(line):
		_strokes.erase(entry)
		return
	if line.get_point_count() < 2:
		_total_points = maxi(0, _total_points - line.get_point_count())
		_strokes.erase(entry)
		line.queue_free()
		return
	entry["active"] = false


func _update_fading(delta: float) -> void:
	if _strokes.is_empty() or mark_lifetime <= 0.0:
		return

	var remaining: Array[Dictionary] = []
	for entry in _strokes:
		var line: Line2D = entry.get("line")
		if not is_instance_valid(line):
			continue
		if bool(entry.get("active", false)):
			remaining.append(entry)
			continue
		var age := float(entry.get("age", 0.0)) + delta
		entry["age"] = age
		if age >= mark_lifetime:
			_total_points = maxi(0, _total_points - line.get_point_count())
			line.queue_free()
			continue
		var t := clampf(age / mark_lifetime, 0.0, 1.0)
		line.modulate.a = 1.0 - pow(t, 1.5)
		remaining.append(entry)
	_strokes = remaining


func _enforce_limits() -> void:
	while _strokes.size() > max_strokes or _total_points > max_total_points:
		if _strokes.is_empty():
			_total_points = 0
			break
		var oldest: Dictionary = _strokes.pop_front()
		if oldest == _active_left:
			_active_left = {}
		if oldest == _active_right:
			_active_right = {}
		var line: Line2D = oldest.get("line")
		if is_instance_valid(line):
			_total_points = maxi(0, _total_points - line.get_point_count())
			line.queue_free()
