class_name Car
extends CharacterBody2D

signal damage_taken(amount: float)
signal destructible_hit(destructible: Node)

const PIXELS_PER_SEC_TO_KPH: float = 0.1

# Audio gain ranges (linear 0..1; bus levels set in default_bus_layout.tres)
const ENGINE_MIN_GAIN: float = 0.25
const ENGINE_MAX_GAIN: float = 1.0
const TIRE_MIN_GAIN: float = 0.2
const TIRE_MAX_GAIN: float = 0.75
const CRASH_MIN_GAIN: float = 0.35
const CRASH_MAX_GAIN: float = 1.6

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

@export_group("Collisions & Damage")
@export var min_damage_impact_speed: float = 150.0
@export var damage_per_impact_speed: float = 0.045
@export var max_single_hit_damage: float = 35.0
@export var damage_cooldown_seconds: float = 0.25
@export var wall_bounce_restitution: float = 0.22

var _driving_enabled: bool = false
var _is_stopped: bool = false
var _throttle_lock_sources: Array[Object] = []

var _steer_input: float = 0.0
var _drift_amount: float = 0.0
var _is_drifting: bool = false
var _is_reversing: bool = false
var _current_slip_angle_deg: float = 0.0

var _damage_cooldown: float = 0.0
var _sound_rng := RandomNumberGenerator.new()

@onready var _engine_sound: AudioStreamPlayer = $Sounds/Engine
@onready var _tire_sound: AudioStreamPlayer = $Sounds/Tires
@onready var _crash_sounds_container: Node2D = $Sounds/Crashes
@onready var _destructible_sensor: Area2D = $DestructibleSensor
@onready var _camera: Camera2D = $Camera2D


func _ready() -> void:
    _sound_rng.randomize()
    _engine_sound.volume_linear = ENGINE_MIN_GAIN
    _tire_sound.volume_linear = 0.0
    _tire_sound.stream_paused = true
    if _destructible_sensor != null and not _destructible_sensor.body_entered.is_connected(_on_destructible_sensor_body_entered):
        _destructible_sensor.body_entered.connect(_on_destructible_sensor_body_entered)


func set_driving_enabled(enabled: bool) -> void:
    if _is_stopped:
        return
    _driving_enabled = enabled
    if not enabled:
        _is_drifting = false
        _is_reversing = false
        _drift_amount = 0.0
        _steer_input = 0.0
        _current_slip_angle_deg = 0.0


func is_driving_enabled() -> bool:
    return _driving_enabled and not _is_stopped


func stop_and_disable() -> void:
    _driving_enabled = false
    _is_stopped = true
    _is_drifting = false
    _is_reversing = false
    _drift_amount = 0.0
    _steer_input = 0.0
    _current_slip_angle_deg = 0.0
    _engine_sound.stop()
    _tire_sound.stream_paused = true
    _tire_sound.volume_linear = 0.0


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


func _physics_process(delta: float) -> void:
    _damage_cooldown = maxf(0.0, _damage_cooldown - delta)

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
            delta
        )
        rotation = step_result["rotation"]
        velocity = step_result["velocity"]
        _current_slip_angle_deg = step_result["slip_angle_deg"]

        var pre_move_velocity := velocity
        move_and_slide()
        _handle_slide_collisions(pre_move_velocity)
        _update_audio(velocity.length(), _current_slip_angle_deg, delta)
    else:
        _steer_input = 0.0
        _drift_amount = 0.0
        _is_drifting = false
        _is_reversing = false
        _current_slip_angle_deg = 0.0
        velocity = velocity.move_toward(Vector2.ZERO, brake_deceleration * delta)
        move_and_slide()
        if not _is_stopped:
            _update_audio(velocity.length(), 0.0, delta)

    _update_camera(delta)


func _update_camera(delta: float) -> void:
    if _camera == null:
        return
    var target_offset := Vector2.ZERO
    if is_driving_enabled() and velocity.length() > 20.0:
        var speed_ratio := clampf(velocity.length() / max_forward_speed, 0.0, 1.0)
        target_offset = velocity.normalized() * (camera_lookahead_distance * speed_ratio)
    var blend := 1.0 - exp(-camera_lookahead_smoothing * delta)
    _camera.offset = _camera.offset.lerp(target_offset, blend)


func _handle_slide_collisions(pre_move_velocity: Vector2) -> void:
    var collision_count := get_slide_collision_count()
    if collision_count <= 0:
        return

    var seen_colliders: Array[Object] = []
    for i in range(collision_count):
        var collision := get_slide_collision(i)
        var collider := collision.get_collider()
        if collider == null or seen_colliders.has(collider):
            continue
        seen_colliders.append(collider)

        if collider.is_in_group("static_env"):
            var normal := collision.get_normal().normalized()
            var impact_speed := maxf(0.0, -pre_move_velocity.dot(normal))
            if impact_speed >= min_damage_impact_speed:
                velocity += normal * impact_speed * wall_bounce_restitution
                if _damage_cooldown <= 0.0:
                    var damage := minf(
                        (impact_speed - min_damage_impact_speed) * damage_per_impact_speed + 2.0,
                        max_single_hit_damage
                    )
                    _damage_cooldown = damage_cooldown_seconds
                    _play_crash_sound(impact_speed)
                    damage_taken.emit(damage)


func _on_destructible_sensor_body_entered(body: Node) -> void:
    if _is_stopped or not body.is_in_group("destructible"):
        return
    if body.has_method("is_destroyed") and body.is_destroyed():
        return
    body.call_deferred("destroy", velocity)
    destructible_hit.emit(body)


func compute_driving_step(
    vel: Vector2,
    current_rotation: float,
    throttle: float,
    brake: float,
    steer_target: float,
    handbrake: bool,
    delta: float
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

    # Exact bicycle kinematics: ω = (v_fwd / L) * tan(δ)
    var turn_rate := (pre_forward_speed / wheel_base) * tan(steer_angle)
    var new_rotation := current_rotation + turn_rate * delta
    var new_heading := Vector2.UP.rotated(new_rotation)
    var new_right := Vector2.RIGHT.rotated(new_rotation)

    # Pure orthogonal projection on new heading + lateral grip damping.
    # Strictly reduces |new_lat| and NEVER redirects sideways speed into forward speed!
    var new_fwd := vel.dot(new_heading)
    var new_lat := vel.dot(new_right)

    var active_grip := lerpf(traction_grip, traction_drift, _drift_amount) if new_fwd >= 0.0 else traction_reverse
    new_lat *= exp(-active_grip * delta)

    if new_fwd > 20.0:
        var max_lat := new_fwd * tan(deg_to_rad(max_drift_slip_angle_deg))
        if absf(new_lat) > max_lat:
            new_lat = signf(new_lat) * max_lat

    # Natural tire cornering scrub (tapered during drifts where slip angle already scrubs speed)
    var steer_norm := absf(_steer_input)
    if steer_norm > 0.01 and absf(new_fwd) > 20.0:
        var scrub := cornering_drag * (1.0 - 0.7 * _drift_amount) * steer_norm * minf(1.0, absf(new_fwd) / 500.0) * delta
        new_fwd = move_toward(new_fwd, 0.0, scrub)

    # Longitudinal engine / brake / reverse / rolling friction
    if effective_throttle > 0.0:
        if new_fwd < -5.0:
            new_fwd = move_toward(new_fwd, 0.0, brake_deceleration * effective_throttle * delta)
            new_lat = move_toward(new_lat, 0.0, brake_deceleration * effective_throttle * delta)
        else:
            _is_reversing = false
            var speed_ratio := clampf(new_fwd / max_forward_speed, 0.0, 1.0)
            var accel := engine_acceleration * (1.0 - 0.58 * pow(speed_ratio, 1.2))
            new_fwd += accel * effective_throttle * delta
    elif effective_brake > 0.0:
        if conflicting_inputs or (new_fwd > 5.0 and not _is_reversing):
            new_fwd = move_toward(new_fwd, 0.0, brake_deceleration * effective_brake * delta)
            new_lat = move_toward(new_lat, 0.0, brake_deceleration * effective_brake * delta)
        else:
            _is_reversing = true
            new_fwd -= reverse_acceleration * effective_brake * delta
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

    _is_drifting = is_driving_enabled() and slip_angle_deg >= drift_detect_slip_angle_deg

    return {
        "velocity": new_velocity,
        "rotation": new_rotation,
        "turn_rate": turn_rate,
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


func _play_crash_sound(impact_speed: float) -> void:
    var available_players: Array[AudioStreamPlayer] = []
    for child in _crash_sounds_container.get_children():
        if child is AudioStreamPlayer and not child.playing:
            available_players.append(child)

    if available_players.is_empty():
        return

    var chosen_player := available_players[_sound_rng.randi_range(0, available_players.size() - 1)]
    var impact_ratio := clampf((impact_speed - min_damage_impact_speed) / (max_forward_speed - min_damage_impact_speed), 0.0, 1.0)
    chosen_player.volume_linear = lerpf(CRASH_MIN_GAIN, CRASH_MAX_GAIN, impact_ratio)
    chosen_player.play()
