class_name Car
extends CharacterBody2D

signal damage_taken(amount: float)
signal destructible_hit(destructible: Node)
signal crashed(impact_info: Dictionary)

const PIXELS_PER_SEC_TO_KPH: float = 0.1
const MAX_COLLISION_ITERATIONS: int = 4
const IMPACT_PARTICLE_POOL_SIZE: int = 3
const CAMERA_UNBOUNDED_LIMIT: int = 10000000
const CAMERA_LIMIT_SAFETY_MARGIN: float = 1.0

# Audio gain ranges (linear 0..1; bus levels set in default_bus_layout.tres)
const ENGINE_MIN_GAIN: float = 0.25
const ENGINE_MAX_GAIN: float = 1.0
const TIRE_MIN_GAIN: float = 0.2
const TIRE_MAX_GAIN: float = 0.75
const CRASH_MIN_GAIN: float = 0.35
const CRASH_MAX_GAIN: float = 1.6
const BUMP_MIN_GAIN: float = 0.16
const BUMP_MAX_GAIN: float = 0.34
const GLASS_MIN_GAIN: float = 0.55
const GLASS_MAX_GAIN: float = 1.1

@export_group("Engine & Braking")
@export var max_forward_speed: float = 780.0
@export var max_reverse_speed: float = 250.0
@export var engine_acceleration: float = 620.0
@export var reverse_acceleration: float = 420.0
@export var brake_deceleration: float = 1300.0
@export var handbrake_deceleration: float = 950.0
@export var drift_speed_drag: float = 45.0
@export var rolling_friction: float = 170.0
@export var cornering_drag: float = 130.0
@export var air_drag_factor: float = 0.00025

@export_group("Bicycle Steering")
@export var wheel_base: float = 72.0
@export var low_speed_max_steer_deg: float = 35.0
@export var high_speed_max_steer_deg: float = 21.0
@export var steer_taper_start_speed: float = 180.0
@export var drift_extra_steer_deg: float = 8.0
@export var steer_turn_rate: float = 6.0
@export var steer_return_rate: float = 8.5

@export_group("Traction & Drifting")
@export var traction_grip: float = 26.0
@export var traction_drift: float = 2.8
@export var traction_reverse: float = 20.0
@export var drift_enter_rate: float = 8.0
@export var drift_exit_rate: float = 3.5
@export var max_drift_slip_angle_deg: float = 40.0
@export var drift_min_speed: float = 160.0
@export var drift_detect_slip_angle_deg: float = 12.0

@export_group("Camera")
@export var camera_lookahead_distance: float = 190.0
@export var camera_lookahead_smoothing: float = 3.2
@export var camera_zoom_min_speed: float = 0.56
@export var camera_zoom_max_speed: float = 0.45
@export var camera_zoom_smoothing: float = 3.5
@export var camera_steer_lookahead: float = 36.0
@export var camera_reverse_lookahead_scale: float = 0.35
@export var camera_min_lookahead_speed: float = 40.0
@export var camera_crash_zoom_punch: float = 0.04
@export var max_camera_shake_offset: float = 24.0
@export var camera_trauma_decay: float = 2.6

@export_group("Crash Physics")
@export var car_length: float = 106.0
@export var car_width: float = 46.0
@export var crash_inertia_scale: float = 1.5
@export var wall_restitution: float = 0.25
@export var wall_friction: float = 0.25
@export var shrub_restitution: float = 0.12
@export var shrub_friction: float = 0.45
@export var restitution_min_speed: float = 60.0
@export var restitution_full_speed: float = 180.0
@export var max_crash_angular_speed: float = 5.5
@export var crash_angular_damping: float = 7.0
@export var crash_traction_grip: float = 3.5
@export var crash_recovery_rate: float = 2.8
@export var scrape_min_speed: float = 180.0
@export var wall_scrape_drag: float = 240.0

@export_group("Damage System")
@export var safe_impact_speed: float = 140.0
@export var damage_at_max_speed: float = 55.0
@export var damage_exponent: float = 1.85
@export var max_single_hit_damage: float = 65.0
@export var shrub_damage_multiplier: float = 0.65
@export var impact_merge_window: float = 0.25
@export var heavy_crash_damage_threshold: float = 18.0
@export var min_bump_feedback_speed: float = 60.0

var _driving_enabled: bool = false
var _is_stopped: bool = false
var _throttle_lock_sources: Array[Object] = []

var _steer_input: float = 0.0
var _drift_amount: float = 0.0
var _is_drifting: bool = false
var _is_reversing: bool = false
var _is_braking_hard: bool = false
var _is_wheelspinning: bool = false
var _current_slip_angle_deg: float = 0.0

var _crash_angular_velocity: float = 0.0
var _crash_recovery: float = 0.0
var _impact_window_timer: float = 0.0
var _impact_window_peak_damage: float = 0.0
var _bump_sound_cooldown: float = 0.0
var _scrape_spark_cooldown: float = 0.0
var _last_wall_normal: Vector2 = Vector2.ZERO
var _wall_contact_grace: float = 0.0

var _camera_lookahead_offset: Vector2 = Vector2.ZERO
var _prev_physics_pos: Vector2 = Vector2.ZERO
var _has_prev_physics_pos: bool = false
var _camera_trauma: float = 0.0
var _camera_zoom_punch: float = 0.0
var _camera_shake_phase: float = 0.0
var _impact_particle_pool: Array[CPUParticles2D] = []
var _impact_particle_index: int = 0

var _sound_rng := RandomNumberGenerator.new()

@onready var _engine_sound: AudioStreamPlayer = $Sounds/Engine
@onready var _tire_sound: AudioStreamPlayer = $Sounds/Tires
@onready var _crash_sounds_container: Node2D = $Sounds/Crashes
@onready var _crash_glass_sound: AudioStreamPlayer = get_node_or_null("Sounds/Crashes/CrashGlass")
@onready var _destructible_sensor: Area2D = $DestructibleSensor
@onready var _camera: Camera2D = $Camera2D


func _ready() -> void:
    _sound_rng.randomize()
    _engine_sound.volume_linear = ENGINE_MIN_GAIN
    _tire_sound.volume_linear = 0.0
    _tire_sound.stream_paused = true
    if _camera != null:
        _camera.ignore_rotation = true
        _camera.rotation = 0.0
        _camera.top_level = true
        _camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
        _camera.offset = Vector2.ZERO
        _camera.zoom = Vector2(camera_zoom_min_speed, camera_zoom_min_speed)
        _camera.global_position = clamp_camera_position_to_limits(global_position, _camera.zoom, get_camera_viewport_size())
    _prev_physics_pos = global_position
    _has_prev_physics_pos = true
    _init_impact_particles()
    if _destructible_sensor != null and not _destructible_sensor.body_entered.is_connected(_on_destructible_sensor_body_entered):
        _destructible_sensor.body_entered.connect(_on_destructible_sensor_body_entered)


func set_driving_enabled(enabled: bool) -> void:
    if _is_stopped:
        return
    _driving_enabled = enabled
    if not enabled:
        _reset_motion_state()


func is_driving_enabled() -> bool:
    return _driving_enabled and not _is_stopped


func stop_and_disable() -> void:
    _driving_enabled = false
    _is_stopped = true
    _reset_motion_state()
    _engine_sound.stop()
    _tire_sound.stream_paused = true
    _tire_sound.volume_linear = 0.0


func total_and_coast() -> void:
    _driving_enabled = false
    _is_stopped = true
    _throttle_lock_sources.clear()
    _is_drifting = false
    _is_reversing = false
    _is_braking_hard = false
    _is_wheelspinning = false
    _drift_amount = 0.0
    _steer_input = 0.0
    _current_slip_angle_deg = 0.0
    _impact_window_timer = 0.0
    _impact_window_peak_damage = 0.0
    _tire_sound.stream_paused = true
    _tire_sound.volume_linear = 0.0

    _play_crash_sound(max_forward_speed, max_single_hit_damage)
    add_camera_trauma(0.85)
    _camera_zoom_punch = maxf(_camera_zoom_punch, camera_crash_zoom_punch)

    if is_inside_tree() and _engine_sound != null:
        var stall_tween := create_tween()
        stall_tween.set_parallel(true)
        stall_tween.tween_property(_engine_sound, "pitch_scale", 0.22, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        stall_tween.tween_property(_engine_sound, "volume_linear", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        stall_tween.finished.connect(_engine_sound.stop)
    elif _engine_sound != null:
        _engine_sound.stop()


func _reset_motion_state() -> void:
    _is_drifting = false
    _is_reversing = false
    _is_braking_hard = false
    _is_wheelspinning = false
    _drift_amount = 0.0
    _steer_input = 0.0
    _current_slip_angle_deg = 0.0
    _crash_angular_velocity = 0.0
    _crash_recovery = 0.0
    _impact_window_timer = 0.0
    _impact_window_peak_damage = 0.0
    _last_wall_normal = Vector2.ZERO
    _wall_contact_grace = 0.0


func set_throttle_lock(source: Object, locked: bool) -> void:
    _prune_throttle_lock_sources()
    if locked:
        if source != null and not _throttle_lock_sources.has(source):
            _throttle_lock_sources.append(source)
    else:
        _throttle_lock_sources.erase(source)


func is_throttle_locked() -> bool:
    _prune_throttle_lock_sources()
    return not _throttle_lock_sources.is_empty()


func _prune_throttle_lock_sources() -> void:
    var active_sources: Array[Object] = []
    for source in _throttle_lock_sources:
        if is_instance_valid(source):
            active_sources.append(source)
    _throttle_lock_sources = active_sources


func get_speed_kph() -> float:
    return velocity.length() * PIXELS_PER_SEC_TO_KPH


func get_forward_speed() -> float:
    return velocity.dot(-transform.y.normalized())


func get_lateral_speed() -> float:
    return velocity.dot(transform.x.normalized())


func is_drifting() -> bool:
    return _is_drifting


func is_braking_hard() -> bool:
    return _is_braking_hard


func is_wheelspinning() -> bool:
    return _is_wheelspinning


func get_slip_angle_deg() -> float:
    return _current_slip_angle_deg


func get_steer_input() -> float:
    return _steer_input


func get_rear_wheel_world_positions() -> Array[Vector2]:
    return [
        to_global(Vector2(-24.0, 36.0)),
        to_global(Vector2(26.0, 36.0)),
    ]


func add_camera_trauma(amount: float) -> void:
    _camera_trauma = clampf(_camera_trauma + amount, 0.0, 1.0)


func get_moment_of_inertia() -> float:
    return ((car_length * car_length + car_width * car_width) / 12.0) * crash_inertia_scale


func compute_impact_damage(effective_impact_speed: float, damage_multiplier: float = 1.0) -> float:
    if effective_impact_speed <= safe_impact_speed:
        return 0.0
    var norm := (effective_impact_speed - safe_impact_speed) / maxf(1.0, max_forward_speed - safe_impact_speed)
    var raw := damage_at_max_speed * pow(norm, damage_exponent) * damage_multiplier
    if raw < 1.0:
        return 0.0
    return minf(raw, max_single_hit_damage)


func compute_collision_response(
    vel: Vector2,
    omega: float,
    contact_offset: Vector2,
    normal: Vector2,
    surface_props: Dictionary
) -> Dictionary:
    var n := normal.normalized()
    var r := contact_offset
    var inertia := get_moment_of_inertia()
    var v_contact := vel + Vector2(-omega * r.y, omega * r.x)
    var v_n := v_contact.dot(n)

    if v_n >= 0.0:
        return {
            "velocity": vel,
            "delta_omega": 0.0,
            "approach_speed": 0.0,
            "tangent_speed": (v_contact - n * v_n).length(),
            "effective_impact_speed": 0.0,
            "effective_mass": 1.0,
            "normal_impulse": 0.0,
            "damage": 0.0,
            "severity": 0.0,
        }

    var v_approach := -v_n
    var r_cross_n := r.x * n.y - r.y * n.x
    var inv_m_eff := 1.0 + (r_cross_n * r_cross_n) / inertia
    var m_eff := 1.0 / inv_m_eff

    var rest_t := clampf(
        (v_approach - restitution_min_speed) / maxf(1.0, restitution_full_speed - restitution_min_speed),
        0.0,
        1.0
    )
    rest_t = rest_t * rest_t * (3.0 - 2.0 * rest_t)
    var restitution := float(surface_props.get("restitution", wall_restitution)) * rest_t

    var j_n := (1.0 + restitution) * v_approach * m_eff
    var new_vel := vel + n * j_n
    var delta_omega := (r_cross_n * j_n) / inertia

    var v_tan_vec := v_contact - n * v_n
    var v_tan := v_tan_vec.length()
    if v_tan > 0.001:
        var tan_dir := v_tan_vec / v_tan
        var r_cross_t := r.x * tan_dir.y - r.y * tan_dir.x
        var k_t := 1.0 + (r_cross_t * r_cross_t) / inertia
        var j_t := minf(float(surface_props.get("friction", wall_friction)) * j_n, v_tan / k_t)
        new_vel -= tan_dir * j_t

    if new_vel.length() > max_forward_speed:
        new_vel = new_vel.normalized() * max_forward_speed

    var v_eff := v_approach * sqrt(m_eff)
    var damage := compute_impact_damage(v_eff, float(surface_props.get("damage_multiplier", 1.0)))
    var severity := clampf(v_eff / maxf(1.0, max_forward_speed), 0.0, 1.0)

    return {
        "velocity": new_vel,
        "delta_omega": delta_omega,
        "approach_speed": v_approach,
        "tangent_speed": v_tan,
        "effective_impact_speed": v_eff,
        "effective_mass": m_eff,
        "normal_impulse": j_n,
        "damage": damage,
        "severity": severity,
    }


func apply_impact_window_damage(raw_damage: float) -> float:
    if raw_damage <= 0.0:
        return 0.0
    if _impact_window_timer > 0.0:
        if raw_damage > _impact_window_peak_damage:
            var delta_damage := raw_damage - _impact_window_peak_damage
            _impact_window_peak_damage = raw_damage
            _impact_window_timer = impact_merge_window
            return delta_damage
        return 0.0
    _impact_window_peak_damage = raw_damage
    _impact_window_timer = impact_merge_window
    return raw_damage


func _physics_process(delta: float) -> void:
    _prev_physics_pos = global_position
    _has_prev_physics_pos = true
    if _impact_window_timer > 0.0:
        _impact_window_timer = maxf(0.0, _impact_window_timer - delta)
        if _impact_window_timer <= 0.0:
            _impact_window_peak_damage = 0.0
    _bump_sound_cooldown = maxf(0.0, _bump_sound_cooldown - delta)
    _scrape_spark_cooldown = maxf(0.0, _scrape_spark_cooldown - delta)
    if _wall_contact_grace > 0.0:
        _wall_contact_grace = maxf(0.0, _wall_contact_grace - delta)
        if _wall_contact_grace <= 0.0:
            _last_wall_normal = Vector2.ZERO

    _crash_recovery = move_toward(_crash_recovery, 0.0, crash_recovery_rate * delta)
    _crash_angular_velocity *= exp(-crash_angular_damping * delta)
    if absf(_crash_angular_velocity) < 0.05:
        _crash_angular_velocity = 0.0

    if is_driving_enabled():
        var throttle := Input.get_action_strength("drive_accelerate")
        var brake := Input.get_action_strength("drive_brake")
        var steer_target := Input.get_action_strength("drive_right") - Input.get_action_strength("drive_left")
        var handbrake := Input.is_action_pressed("drive_handbrake")

        var step_result := compute_driving_step(
            velocity,
            rotation,
            throttle,
            brake,
            steer_target,
            handbrake,
            delta,
            _crash_angular_velocity
        )
        var delta_rot := float(step_result["rotation"]) - rotation
        _apply_safe_rotation(delta_rot)
        velocity = step_result["velocity"]
        _current_slip_angle_deg = step_result["slip_angle_deg"]

        _move_and_resolve_collisions(delta, float(step_result["total_omega"]))
        _update_audio(velocity.length(), _current_slip_angle_deg, delta)
    else:
        _steer_input = 0.0
        _drift_amount = 0.0
        _is_drifting = false
        _is_reversing = false
        _is_braking_hard = false
        _is_wheelspinning = false
        _current_slip_angle_deg = 0.0
        if _is_stopped:
            velocity = velocity.move_toward(Vector2.ZERO, brake_deceleration * 0.55 * delta)
            _apply_safe_rotation(_crash_angular_velocity * delta)
            move_and_slide()
        else:
            velocity = velocity.move_toward(Vector2.ZERO, brake_deceleration * delta)
            move_and_slide()
            _update_audio(velocity.length(), 0.0, delta)


func _process(delta: float) -> void:
    _update_camera(minf(delta, 0.1))


func get_camera_viewport_size() -> Vector2:
    if is_inside_tree() and get_viewport() != null:
        var vp_size := get_viewport_rect().size
        if vp_size.x > 0.0 and vp_size.y > 0.0:
            return vp_size
    return Vector2(1024.0, 600.0)


func clamp_camera_position_to_limits(target_pos: Vector2, cam_zoom: Vector2, viewport_size: Vector2) -> Vector2:
    if _camera == null:
        return target_pos
    var half_view := Vector2(
        viewport_size.x / maxf(cam_zoom.x, 0.001),
        viewport_size.y / maxf(cam_zoom.y, 0.001)
    ) * 0.5
    var res := target_pos
    if _camera.limit_left > -CAMERA_UNBOUNDED_LIMIT and _camera.limit_right < CAMERA_UNBOUNDED_LIMIT:
        var min_x := float(_camera.limit_left) + half_view.x + CAMERA_LIMIT_SAFETY_MARGIN
        var max_x := float(_camera.limit_right) - half_view.x - CAMERA_LIMIT_SAFETY_MARGIN
        if min_x > max_x:
            res.x = (float(_camera.limit_left) + float(_camera.limit_right)) * 0.5
        else:
            res.x = clampf(res.x, min_x, max_x)
    if _camera.limit_top > -CAMERA_UNBOUNDED_LIMIT and _camera.limit_bottom < CAMERA_UNBOUNDED_LIMIT:
        var min_y := float(_camera.limit_top) + half_view.y + CAMERA_LIMIT_SAFETY_MARGIN
        var max_y := float(_camera.limit_bottom) - half_view.y - CAMERA_LIMIT_SAFETY_MARGIN
        if min_y > max_y:
            res.y = (float(_camera.limit_top) + float(_camera.limit_bottom)) * 0.5
        else:
            res.y = clampf(res.y, min_y, max_y)
    return res


func sync_camera_position() -> void:
    if _camera == null:
        return
    _camera_lookahead_offset = Vector2.ZERO
    _prev_physics_pos = global_position
    _has_prev_physics_pos = true
    _camera.top_level = true
    _camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    _camera.ignore_rotation = true
    _camera.rotation = 0.0
    _camera.offset = Vector2.ZERO
    _camera.global_position = clamp_camera_position_to_limits(global_position, _camera.zoom, get_camera_viewport_size())
    if _camera.is_inside_tree():
        _camera.reset_smoothing()
        _camera.force_update_scroll()


func _update_camera(delta: float) -> void:
    if _camera == null:
        return

    var speed := velocity.length()
    var speed_ratio := clampf(speed / maxf(1.0, max_forward_speed), 0.0, 1.0)
    var target_offset := Vector2.ZERO
    if is_driving_enabled() and speed > 1.0:
        var low_speed_damp := smoothstep(10.0, camera_min_lookahead_speed, speed)
        var look_scale := camera_reverse_lookahead_scale if (_is_reversing or get_forward_speed() < -20.0) else 1.0
        var steer_vec := transform.x.normalized() * (_steer_input * camera_steer_lookahead * speed_ratio)
        target_offset = (velocity.normalized() * (camera_lookahead_distance * speed_ratio) + steer_vec) * (low_speed_damp * look_scale)

    var lookahead_blend := 1.0 - exp(-camera_lookahead_smoothing * delta)
    _camera_lookahead_offset = _camera_lookahead_offset.lerp(target_offset, lookahead_blend)

    _camera_zoom_punch *= exp(-6.5 * delta)
    if _camera_zoom_punch < 0.0005:
        _camera_zoom_punch = 0.0
    var target_zoom := clampf(lerpf(camera_zoom_min_speed, camera_zoom_max_speed, speed_ratio) + _camera_zoom_punch, 0.35, 0.70)
    var zoom_blend := 1.0 - exp(-camera_zoom_smoothing * delta)
    _camera.zoom = _camera.zoom.lerp(Vector2(target_zoom, target_zoom), zoom_blend)

    _camera_trauma = maxf(0.0, _camera_trauma - camera_trauma_decay * delta)
    var shake := _camera_trauma * _camera_trauma
    var shake_offset := Vector2.ZERO
    if shake > 0.0001:
        _camera_shake_phase += delta * 42.0
        var sample_a := Vector2(sin(_camera_shake_phase * 1.13), cos(_camera_shake_phase * 1.47))
        var sample_b := Vector2(_sound_rng.randf_range(-1.0, 1.0), _sound_rng.randf_range(-1.0, 1.0))
        shake_offset = (sample_a * 0.6 + sample_b * 0.4) * (max_camera_shake_offset * shake)

    _camera.top_level = true
    _camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    _camera.rotation = 0.0
    _camera.offset = Vector2.ZERO
    var base_pos := global_position
    if _has_prev_physics_pos and is_inside_tree() and _prev_physics_pos.distance_squared_to(global_position) < 40000.0:
        base_pos = _prev_physics_pos.lerp(global_position, Engine.get_physics_interpolation_fraction())
    var viewport_size := get_camera_viewport_size()
    var look_pos := clamp_camera_position_to_limits(base_pos + _camera_lookahead_offset, _camera.zoom, viewport_size)
    _camera.global_position = clamp_camera_position_to_limits(look_pos + shake_offset, _camera.zoom, viewport_size)


func _get_surface_properties(collider: Object) -> Dictionary:
    if collider != null and (collider.is_in_group("soft_env") or collider.name == "Shrubs"):
        return {
            "type": "foliage",
            "restitution": shrub_restitution,
            "friction": shrub_friction,
            "damage_multiplier": shrub_damage_multiplier,
        }
    return {
        "type": "hard",
        "restitution": wall_restitution,
        "friction": wall_friction,
        "damage_multiplier": 1.0,
    }


func _apply_safe_rotation(delta_rot: float) -> void:
    if is_zero_approx(delta_rot):
        return
    var prev_transform := global_transform
    rotation += delta_rot
    if not test_move(global_transform, Vector2.ZERO):
        return
    move_and_collide(Vector2.ZERO, false, safe_margin, true)
    if global_position.distance_to(prev_transform.origin) <= 12.0 and not test_move(global_transform, Vector2.ZERO):
        return
    global_transform = prev_transform
    rotation += delta_rot * 0.5
    if not test_move(global_transform, Vector2.ZERO):
        return
    move_and_collide(Vector2.ZERO, false, safe_margin, true)
    if global_position.distance_to(prev_transform.origin) <= 12.0 and not test_move(global_transform, Vector2.ZERO):
        return
    global_transform = prev_transform
    _crash_angular_velocity *= 0.25


func _is_tile_seam_artifact(contact_offset: Vector2, normal: Vector2, active_wall_normal: Vector2) -> bool:
    if active_wall_normal == Vector2.ZERO:
        return false
    if absf(normal.dot(active_wall_normal)) >= 0.25:
        return false
    if velocity.length() <= 1.0 or absf(velocity.normalized().dot(active_wall_normal)) >= 0.15:
        return false
    return contact_offset.dot(active_wall_normal) <= -(car_width * 0.5) + 3.5


func _move_and_resolve_collisions(delta: float, current_omega: float) -> void:
    var remaining_time := delta
    var active_omega := current_omega
    var active_wall_normal := _last_wall_normal if _wall_contact_grace > 0.0 else Vector2.ZERO

    var strongest_damage_hit: Dictionary = {}
    var strongest_visual_hit: Dictionary = {}
    var scraping_contact: Dictionary = {}
    var scrape_drag_applied := false

    for _i in range(MAX_COLLISION_ITERATIONS):
        if remaining_time <= 0.00001 or velocity.length_squared() < 0.01:
            break
        var motion := velocity * remaining_time
        var collision := move_and_collide(motion)
        if collision == null:
            break

        var travel_fraction := clampf(collision.get_travel().length() / maxf(motion.length(), 0.0001), 0.0, 1.0)
        remaining_time *= (1.0 - travel_fraction)

        var collider := collision.get_collider()
        var normal := collision.get_normal().normalized()
        if collider == null or not collider.is_in_group("static_env"):
            if velocity.dot(normal) < 0.0:
                velocity = velocity.slide(normal)
            continue

        var contact_pos := collision.get_position()
        var contact_offset := contact_pos - global_position
        if _is_tile_seam_artifact(contact_offset, normal, active_wall_normal):
            velocity = velocity.slide(active_wall_normal)
            continue

        active_wall_normal = normal
        _last_wall_normal = normal
        _wall_contact_grace = 0.12

        var surface_props := _get_surface_properties(collider)
        var resp := compute_collision_response(velocity, active_omega, contact_offset, normal, surface_props)

        velocity = resp["velocity"]
        var delta_omega := float(resp["delta_omega"])
        _crash_angular_velocity = clampf(_crash_angular_velocity + delta_omega, -max_crash_angular_speed, max_crash_angular_speed)
        active_omega = clampf(active_omega + delta_omega, -max_crash_angular_speed, max_crash_angular_speed)

        var approach_speed := float(resp["approach_speed"])
        var tangent_speed := float(resp["tangent_speed"])
        var is_foliage := str(surface_props["type"]) == "foliage"
        if tangent_speed > scrape_min_speed and approach_speed > 1.0:
            if not scrape_drag_applied:
                var drag_amount := wall_scrape_drag * float(surface_props["friction"]) * 3.0 * delta
                var v_n_comp := normal * velocity.dot(normal)
                var v_t_comp := velocity - v_n_comp
                v_t_comp = v_t_comp.move_toward(Vector2.ZERO, drag_amount)
                velocity = v_n_comp + v_t_comp
                scrape_drag_applied = true
            scraping_contact = {
                "position": contact_pos,
                "normal": normal,
                "tangent_speed": tangent_speed,
                "is_foliage": is_foliage,
            }

        var v_eff := float(resp["effective_impact_speed"])
        if v_eff >= 90.0:
            _crash_recovery = maxf(_crash_recovery, clampf(v_eff / maxf(1.0, max_forward_speed * 0.75), 0.2, 1.0))

        var hit_damage := float(resp["damage"])
        var hit_info := {
            "position": contact_pos,
            "normal": normal,
            "effective_impact_speed": v_eff,
            "approach_speed": approach_speed,
            "tangent_speed": tangent_speed,
            "effective_mass": float(resp["effective_mass"]),
            "damage": hit_damage,
            "severity": float(resp["severity"]),
            "surface_type": str(surface_props["type"]),
            "is_foliage": is_foliage,
        }

        if hit_damage > 0.0 and (strongest_damage_hit.is_empty() or hit_damage > float(strongest_damage_hit["damage"])):
            strongest_damage_hit = hit_info
        if v_eff >= min_bump_feedback_speed and (strongest_visual_hit.is_empty() or v_eff > float(strongest_visual_hit["effective_impact_speed"])):
            strongest_visual_hit = hit_info

        if velocity.dot(normal) < 0.0:
            velocity = velocity.slide(normal)

    _apply_collision_outcomes(strongest_damage_hit, strongest_visual_hit, scraping_contact)


func _apply_collision_outcomes(
    strongest_damage_hit: Dictionary,
    strongest_visual_hit: Dictionary,
    scraping_contact: Dictionary
) -> void:
    if not strongest_damage_hit.is_empty():
        var raw_damage := float(strongest_damage_hit["damage"])
        var applied_damage := apply_impact_window_damage(raw_damage)
        if applied_damage > 0.0:
            var v_eff := float(strongest_damage_hit["effective_impact_speed"])
            var severity := float(strongest_damage_hit["severity"])
            var is_foliage := bool(strongest_damage_hit["is_foliage"])
            _play_crash_sound(v_eff, maxf(applied_damage, raw_damage))
            add_camera_trauma(clampf(severity * 1.1, 0.2, 1.0))
            _camera_zoom_punch = maxf(_camera_zoom_punch, lerpf(0.012, camera_crash_zoom_punch, severity))
            _emit_impact_particles(strongest_damage_hit["position"], strongest_damage_hit["normal"], severity, is_foliage)
            var emit_info := strongest_damage_hit.duplicate()
            emit_info["damage"] = applied_damage
            emit_info["raw_damage"] = raw_damage
            crashed.emit(emit_info)
            damage_taken.emit(applied_damage)
        return

    if not strongest_visual_hit.is_empty():
        if _bump_sound_cooldown <= 0.0:
            var v_eff := float(strongest_visual_hit["effective_impact_speed"])
            var bump_t := clampf((v_eff - min_bump_feedback_speed) / maxf(1.0, safe_impact_speed - min_bump_feedback_speed), 0.0, 1.0)
            _play_bump_sound(bump_t)
            _bump_sound_cooldown = 0.18
            add_camera_trauma(lerpf(0.12, 0.25, bump_t))
            _emit_impact_particles(
                strongest_visual_hit["position"],
                strongest_visual_hit["normal"],
                lerpf(0.15, 0.35, bump_t),
                bool(strongest_visual_hit["is_foliage"])
            )
        return

    if not scraping_contact.is_empty() and _scrape_spark_cooldown <= 0.0:
        var scrape_t := clampf((float(scraping_contact["tangent_speed"]) - scrape_min_speed) / maxf(1.0, max_forward_speed - scrape_min_speed), 0.0, 1.0)
        _emit_impact_particles(
            scraping_contact["position"],
            scraping_contact["normal"],
            lerpf(0.1, 0.28, scrape_t),
            bool(scraping_contact["is_foliage"])
        )
        _scrape_spark_cooldown = 0.08


func _on_destructible_sensor_body_entered(body: Node) -> void:
    if _is_stopped or not body.is_in_group("destructible"):
        return
    if body.has_method("is_destroyed") and body.is_destroyed():
        return
    body.call_deferred("destroy", velocity)
    velocity *= 0.96
    add_camera_trauma(0.14)
    if _bump_sound_cooldown <= 0.0:
        _play_bump_sound(0.25)
        _bump_sound_cooldown = 0.12
    destructible_hit.emit(body)


func compute_driving_step(
    vel: Vector2,
    current_rotation: float,
    throttle: float,
    brake: float,
    steer_target: float,
    handbrake: bool,
    delta: float,
    extra_angular_velocity: float = 0.0
) -> Dictionary:
    var effective_throttle := throttle
    var effective_brake := brake
    var effective_handbrake := handbrake
    var conflicting_inputs := false

    if is_throttle_locked():
        effective_throttle = 1.0
        effective_brake = 0.0
        effective_handbrake = false
        _is_reversing = false
    elif effective_throttle > 0.0 and effective_brake > 0.0:
        conflicting_inputs = true
        effective_brake = maxf(effective_throttle, effective_brake)
        effective_throttle = 0.0

    # Progressive steering wheel input (smooth turn-in, caster self-centering on release/counter-steer)
    var steer_rate := steer_return_rate
    if steer_target != 0.0 and (signf(steer_target) == signf(_steer_input) or is_zero_approx(_steer_input)):
        if absf(steer_target) > absf(_steer_input):
            steer_rate = steer_turn_rate
    _steer_input = move_toward(_steer_input, steer_target, steer_rate * delta)

    var pre_forward := Vector2.UP.rotated(current_rotation)
    var pre_forward_speed := vel.dot(pre_forward)
    var pre_speed := vel.length()

    # Drift blend state (handbrake while moving forward)
    var wants_drift := effective_handbrake and pre_speed >= drift_min_speed and pre_forward_speed > 60.0
    if wants_drift:
        _drift_amount = move_toward(_drift_amount, 1.0, drift_enter_rate * delta)
    else:
        _drift_amount = move_toward(_drift_amount, 0.0, drift_exit_rate * delta)

    # Speed-sensitive steering angle (physical Ackermann bicycle geometry)
    var speed_t := clampf((pre_speed - steer_taper_start_speed) / maxf(1.0, max_forward_speed - steer_taper_start_speed), 0.0, 1.0)
    var max_steer_deg := lerpf(low_speed_max_steer_deg, high_speed_max_steer_deg, speed_t) + drift_extra_steer_deg * _drift_amount
    var steer_angle := _steer_input * deg_to_rad(max_steer_deg)

    # Exact bicycle kinematics: ω = (v_fwd / L) * tan(δ) + crash impulse spin
    var turn_rate := (pre_forward_speed / wheel_base) * tan(steer_angle)
    var total_omega := turn_rate + extra_angular_velocity
    var new_rotation := current_rotation + total_omega * delta
    var new_heading := Vector2.UP.rotated(new_rotation)
    var new_right := Vector2.RIGHT.rotated(new_rotation)

    # Pure orthogonal projection on new heading + lateral grip damping.
    # Strictly reduces |new_lat| and NEVER redirects sideways speed into forward speed!
    var new_fwd := vel.dot(new_heading)
    var new_lat := vel.dot(new_right)

    var base_grip := lerpf(traction_grip, traction_drift, _drift_amount) if new_fwd >= 0.0 else traction_reverse
    var active_grip := lerpf(base_grip, crash_traction_grip, _crash_recovery)
    new_lat *= exp(-active_grip * delta)

    if _crash_recovery <= 0.05 and new_fwd > 20.0:
        var max_lat := new_fwd * tan(deg_to_rad(max_drift_slip_angle_deg))
        if absf(new_lat) > max_lat:
            new_lat = signf(new_lat) * max_lat

    # Natural tire cornering scrub (tapered during drifts where slip angle already scrubs speed)
    var steer_norm := absf(_steer_input)
    if steer_norm > 0.01 and absf(new_fwd) > 20.0:
        var scrub := cornering_drag * (1.0 - 0.7 * _drift_amount) * steer_norm * minf(1.0, absf(new_fwd) / 500.0) * delta
        new_fwd = move_toward(new_fwd, 0.0, scrub)

    # Longitudinal engine / brake / reverse / rolling friction
    var control_scale := 1.0 - 0.55 * _crash_recovery
    if effective_throttle > 0.0:
        if new_fwd < -5.0:
            new_fwd = move_toward(new_fwd, 0.0, brake_deceleration * effective_throttle * control_scale * delta)
            new_lat = move_toward(new_lat, 0.0, brake_deceleration * effective_throttle * control_scale * delta)
        else:
            _is_reversing = false
            var speed_ratio := clampf(new_fwd / max_forward_speed, 0.0, 1.0)
            var accel := engine_acceleration * (1.0 - 0.58 * pow(speed_ratio, 1.2))
            new_fwd += accel * effective_throttle * control_scale * delta
    elif effective_brake > 0.0:
        if conflicting_inputs or (new_fwd > 5.0 and not _is_reversing):
            new_fwd = move_toward(new_fwd, 0.0, brake_deceleration * effective_brake * control_scale * delta)
            new_lat = move_toward(new_lat, 0.0, brake_deceleration * effective_brake * control_scale * delta)
        else:
            _is_reversing = true
            new_fwd -= reverse_acceleration * effective_brake * control_scale * delta
    else:
        new_fwd = move_toward(new_fwd, 0.0, rolling_friction * delta)
        if absf(new_fwd) <= 5.0:
            _is_reversing = false

    if effective_handbrake:
        var hb_decel := drift_speed_drag if effective_throttle > 0.0 else handbrake_deceleration
        new_fwd = move_toward(new_fwd, 0.0, hb_decel * delta)
        if effective_throttle <= 0.0:
            new_lat = move_toward(new_lat, 0.0, hb_decel * delta)

    # Full-vector aerodynamic drag & total speed clamp (prevents speed > max while drifting/turning)
    var new_velocity := new_heading * new_fwd + new_right * new_lat
    var total_speed := new_velocity.length()
    if total_speed > 0.001:
        var dragged_speed := maxf(0.0, total_speed - air_drag_factor * total_speed * total_speed * delta)
        var speed_cap := max_forward_speed if new_fwd >= 0.0 else max_reverse_speed
        dragged_speed = minf(dragged_speed, speed_cap)
        new_velocity *= dragged_speed / total_speed

    if effective_throttle == 0.0 and effective_brake == 0.0 and new_velocity.length() < 5.0:
        new_velocity = Vector2.ZERO
        _is_reversing = false

    var final_fwd := new_velocity.dot(new_heading)
    var final_lat := new_velocity.dot(new_right)
    var slip_angle_deg := 0.0
    if final_fwd > 50.0 and new_velocity.length() >= drift_min_speed:
        slip_angle_deg = absf(rad_to_deg(atan2(final_lat, final_fwd)))

    var active_drive := is_driving_enabled() and _crash_recovery < 0.2
    _is_drifting = active_drive and slip_angle_deg >= drift_detect_slip_angle_deg
    _is_braking_hard = active_drive and (
        (effective_handbrake and pre_speed > 120.0)
        or (effective_brake > 0.7 and new_fwd > 120.0 and not _is_reversing)
    )
    _is_wheelspinning = active_drive and (
        (effective_throttle > 0.85 and pre_speed < 140.0 and new_fwd >= -5.0)
        or (is_throttle_locked() and pre_speed < 220.0)
    )

    return {
        "velocity": new_velocity,
        "rotation": new_rotation,
        "turn_rate": turn_rate,
        "total_omega": total_omega,
        "steer_angle": steer_angle,
        "slip_angle_deg": slip_angle_deg,
        "is_drifting": _is_drifting,
    }


func _update_audio(speed: float, slip_angle_deg: float, delta: float) -> void:
    var smooth_factor := clampf(delta * 8.0, 0.0, 1.0)
    var speed_ratio := clampf(speed / max_forward_speed, 0.0, 1.0)

    var target_engine_pitch := lerpf(0.55, 2.8, speed_ratio)
    var target_engine_gain := lerpf(ENGINE_MIN_GAIN, ENGINE_MAX_GAIN, speed_ratio)
    _engine_sound.pitch_scale = lerpf(_engine_sound.pitch_scale, target_engine_pitch, smooth_factor)
    _engine_sound.volume_linear = lerpf(_engine_sound.volume_linear, target_engine_gain, smooth_factor)

    var slip_intensity := 0.0
    if speed >= drift_min_speed * 0.75:
        slip_intensity = clampf((slip_angle_deg - 10.0) / 25.0, 0.0, 1.0)

    var target_tire_gain := lerpf(TIRE_MIN_GAIN, TIRE_MAX_GAIN, slip_intensity) if slip_intensity > 0.0 else 0.0
    _tire_sound.volume_linear = lerpf(_tire_sound.volume_linear, target_tire_gain, smooth_factor)
    _tire_sound.stream_paused = _tire_sound.volume_linear < 0.01


func _get_light_crash_players() -> Array[AudioStreamPlayer]:
    var available_players: Array[AudioStreamPlayer] = []
    if _crash_sounds_container == null:
        return available_players
    for child in _crash_sounds_container.get_children():
        if child is AudioStreamPlayer and child != _crash_glass_sound and not child.playing:
            available_players.append(child)
    return available_players


func _play_crash_sound(effective_speed: float, peak_damage: float) -> void:
    var available_players := _get_light_crash_players()
    var impact_ratio := clampf((effective_speed - safe_impact_speed) / maxf(1.0, max_forward_speed - safe_impact_speed), 0.0, 1.0)

    if not available_players.is_empty():
        var chosen_player := available_players[_sound_rng.randi_range(0, available_players.size() - 1)]
        chosen_player.volume_linear = lerpf(CRASH_MIN_GAIN, CRASH_MAX_GAIN, impact_ratio)
        chosen_player.pitch_scale = _sound_rng.randf_range(0.94, 1.08)
        chosen_player.play()

    if peak_damage >= heavy_crash_damage_threshold and _crash_glass_sound != null and not _crash_glass_sound.playing:
        var heavy_t := clampf((peak_damage - heavy_crash_damage_threshold) / maxf(1.0, damage_at_max_speed - heavy_crash_damage_threshold), 0.0, 1.0)
        _crash_glass_sound.volume_linear = lerpf(GLASS_MIN_GAIN, GLASS_MAX_GAIN, heavy_t)
        _crash_glass_sound.pitch_scale = _sound_rng.randf_range(0.95, 1.05)
        _crash_glass_sound.play()


func _play_bump_sound(intensity: float) -> void:
    var available_players := _get_light_crash_players()
    if available_players.is_empty():
        return
    var chosen_player := available_players[_sound_rng.randi_range(0, available_players.size() - 1)]
    chosen_player.volume_linear = lerpf(BUMP_MIN_GAIN, BUMP_MAX_GAIN, clampf(intensity, 0.0, 1.0))
    chosen_player.pitch_scale = _sound_rng.randf_range(0.80, 0.92)
    chosen_player.play()


func _init_impact_particles() -> void:
    _impact_particle_pool.clear()
    for _i in range(IMPACT_PARTICLE_POOL_SIZE):
        var particles := CPUParticles2D.new()
        particles.emitting = false
        particles.one_shot = true
        particles.explosiveness = 0.9
        particles.local_coords = false
        particles.gravity = Vector2.ZERO
        particles.lifetime = 0.28
        particles.spread = 65.0
        particles.scale_amount_min = 2.0
        particles.scale_amount_max = 4.5
        particles.z_index = 5
        add_child(particles)
        _impact_particle_pool.append(particles)


func _emit_impact_particles(world_pos: Vector2, normal: Vector2, severity: float, is_foliage: bool) -> void:
    if _impact_particle_pool.is_empty():
        return
    var particles := _impact_particle_pool[_impact_particle_index]
    _impact_particle_index = (_impact_particle_index + 1) % _impact_particle_pool.size()
    particles.global_position = world_pos
    particles.direction = normal.normalized()
    particles.amount = int(roundi(lerpf(6.0, 22.0, severity)))
    particles.initial_velocity_min = lerpf(60.0, 180.0, severity)
    particles.initial_velocity_max = lerpf(130.0, 320.0, severity)
    particles.scale_amount_min = lerpf(2.0, 3.5, severity)
    particles.scale_amount_max = lerpf(3.5, 6.5, severity)
    if is_foliage:
        particles.color = Color(0.32, 0.68, 0.22, 1.0)
    else:
        particles.color = Color(1.0, 0.78, 0.28, 1.0)
    particles.restart()
