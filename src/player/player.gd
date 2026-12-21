class_name Player
extends Node2D

signal health_changed(new_health: float)
signal score_changed(new_score: int)
signal died

const PIXEL_FONT: FontFile = preload("res://gui/fonts/Pixellari.ttf")

var health: float = 100.0
var score: int = 0
var _is_dead: bool = false
var _hit_flash_tween: Tween
var _damage_visual: CarDamageVisual
var _hood_smoke: CPUParticles2D
var _hood_sparks: CPUParticles2D
var _oil_puddle: Polygon2D
var _totaled_label: Label
var _tire_marks: TireMarks
var _external_tire_marks_container: Node2D

@onready var car: Car = $Car
@onready var passenger_manager: PassengerManager = $Car/PassengerManager
@onready var _car_sprite: Sprite2D = $Car/Sprite2D


func _ready() -> void:
    z_index = 1
    car.damage_taken.connect(take_damage)
    car.crashed.connect(_on_car_crashed)
    if _car_sprite != null and _car_sprite.texture != null:
        _damage_visual = CarDamageVisual.new()
        _damage_visual.set_seed(randi())
        _car_sprite.texture = _damage_visual.setup(_car_sprite.texture)
    _setup_hood_fx()
    _setup_tire_marks()


func _setup_tire_marks() -> void:
    if _tire_marks == null or not is_instance_valid(_tire_marks):
        _tire_marks = TireMarks.new()
        _tire_marks.name = "TireMarks"
        _tire_marks.z_as_relative = false
        _tire_marks.z_index = 0
    _attach_tire_marks_to_target()
    _tire_marks.bind_car(car)


func _attach_tire_marks_to_target() -> void:
    if not is_instance_valid(_tire_marks):
        return
    var target_parent: Node = _external_tire_marks_container if is_instance_valid(_external_tire_marks_container) else self
    var use_top_level := not is_instance_valid(_external_tire_marks_container)
    if _tire_marks.get_parent() != target_parent:
        if _tire_marks.get_parent() != null:
            _tire_marks.get_parent().remove_child(_tire_marks)
        target_parent.add_child(_tire_marks)
    _tire_marks.top_level = use_top_level
    _tire_marks.position = Vector2.ZERO
    _tire_marks.rotation = 0.0
    _tire_marks.z_as_relative = false
    _tire_marks.z_index = 0


func set_tire_marks_container(container: Node2D) -> void:
    _external_tire_marks_container = container
    if is_instance_valid(_tire_marks):
        _attach_tire_marks_to_target()


func stop_tire_marks() -> void:
    if is_instance_valid(_tire_marks):
        _tire_marks.stop_emitting()


func _setup_hood_fx() -> void:
    if _car_sprite == null:
        return

    _hood_smoke = CPUParticles2D.new()
    _hood_smoke.name = "HoodSmoke"
    _hood_smoke.position = Vector2(8.0, 42.0)
    _hood_smoke.emitting = false
    _hood_smoke.amount = 18
    _hood_smoke.lifetime = 0.85
    _hood_smoke.local_coords = false
    _hood_smoke.direction = Vector2(0.0, 1.0)
    _hood_smoke.spread = 45.0
    _hood_smoke.gravity = Vector2(0.0, 0.0)
    _hood_smoke.initial_velocity_min = 18.0
    _hood_smoke.initial_velocity_max = 42.0
    _hood_smoke.scale_amount_min = 4.0
    _hood_smoke.scale_amount_max = 9.0
    _hood_smoke.z_index = 4
    _car_sprite.add_child(_hood_smoke)

    _hood_sparks = CPUParticles2D.new()
    _hood_sparks.name = "HoodSparks"
    _hood_sparks.position = Vector2(8.0, 42.0)
    _hood_sparks.emitting = false
    _hood_sparks.one_shot = true
    _hood_sparks.explosiveness = 0.9
    _hood_sparks.amount = 16
    _hood_sparks.lifetime = 0.32
    _hood_sparks.local_coords = false
    _hood_sparks.spread = 180.0
    _hood_sparks.gravity = Vector2(0.0, 0.0)
    _hood_sparks.initial_velocity_min = 70.0
    _hood_sparks.initial_velocity_max = 175.0
    _hood_sparks.scale_amount_min = 2.0
    _hood_sparks.scale_amount_max = 4.0
    _hood_sparks.color = Color(1.0, 0.82, 0.25, 1.0)
    _hood_sparks.z_index = 5
    _car_sprite.add_child(_hood_sparks)


func get_current_kph() -> int:
    return int(car.get_speed_kph())


func take_damage(amount: float) -> void:
    if _is_dead or amount <= 0.0:
        return
    health = maxf(0.0, health - amount)
    _play_hit_flash(amount)
    if _damage_visual != null:
        _damage_visual.apply_health_stage(health / 100.0)
    _update_hood_damage_fx(true)
    health_changed.emit(health)
    if health <= 0.0:
        _is_dead = true
        score = 0
        score_changed.emit(score)
        total_car()
        await get_tree().create_timer(2.4).timeout
        if is_inside_tree():
            died.emit()


func _on_car_crashed(impact_info: Dictionary) -> void:
    if _damage_visual == null or _car_sprite == null:
        return
    var world_pos: Vector2 = impact_info.get("position", _car_sprite.global_position)
    var world_normal: Vector2 = impact_info.get("normal", Vector2.ZERO)
    var raw_damage := float(impact_info.get("raw_damage", impact_info.get("damage", 0.0)))
    var pixel_pos := CarDamageVisual.world_to_sprite_pixel(_car_sprite, world_pos)
    var inward_dir := CarDamageVisual.world_normal_to_sprite_inward(_car_sprite, world_normal)
    _damage_visual.apply_impact(pixel_pos, inward_dir, raw_damage, health / 100.0)


func _update_hood_damage_fx(trigger_spark_on_low: bool = false) -> void:
    if _hood_smoke == null:
        return
    if health <= 0.0:
        return
    if health > 60.0:
        _hood_smoke.emitting = false
    elif health > 30.0:
        _hood_smoke.color = Color(0.86, 0.88, 0.9, 0.75)
        _hood_smoke.amount = 14
        _hood_smoke.lifetime = 0.75
        _hood_smoke.scale_amount_min = 3.5
        _hood_smoke.scale_amount_max = 7.5
        _hood_smoke.emitting = true
    else:
        _hood_smoke.color = Color(0.28, 0.28, 0.28, 0.9)
        _hood_smoke.amount = 24
        _hood_smoke.lifetime = 1.0
        _hood_smoke.scale_amount_min = 5.0
        _hood_smoke.scale_amount_max = 11.0
        _hood_smoke.emitting = true
        if trigger_spark_on_low and _hood_sparks != null:
            _hood_sparks.restart()


func _play_hit_flash(amount: float) -> void:
    if _car_sprite == null or not is_inside_tree():
        return
    if _hit_flash_tween != null and _hit_flash_tween.is_valid():
        _hit_flash_tween.kill()
    var flash_strength := clampf(amount / 30.0, 0.35, 1.0)
    _car_sprite.modulate = Color.WHITE.lerp(Color(1.0, 0.35, 0.3, 1.0), flash_strength)
    _hit_flash_tween = create_tween()
    _hit_flash_tween.tween_property(_car_sprite, "modulate", Color.WHITE, 0.18)


func on_passenger_raging(_passenger_name: String, rage_points: int) -> void:
    if _is_dead:
        return
    score += rage_points
    score_changed.emit(score)


func total_car() -> void:
    if _car_sprite != null:
        _car_sprite.show()
    if _damage_visual != null:
        _damage_visual.apply_totaled_wreck()

    car.total_and_coast()
    stop_tire_marks()

    if _hood_smoke != null:
        _hood_smoke.color = Color(0.22, 0.22, 0.24, 0.92)
        _hood_smoke.amount = 32
        _hood_smoke.lifetime = 1.25
        _hood_smoke.scale_amount_min = 6.0
        _hood_smoke.scale_amount_max = 16.0
        _hood_smoke.initial_velocity_min = 24.0
        _hood_smoke.initial_velocity_max = 60.0
        _hood_smoke.emitting = true

    if _hood_sparks != null:
        _hood_sparks.restart()

    _spawn_oil_puddle()
    _spawn_totaled_label()
    _schedule_secondary_sparks()


func _spawn_oil_puddle() -> void:
    if _car_sprite == null or not is_inside_tree():
        return
    if is_instance_valid(_oil_puddle):
        _oil_puddle.queue_free()
    _oil_puddle = Polygon2D.new()
    _oil_puddle.name = "OilPuddle"
    _oil_puddle.position = Vector2(8.0, 46.0)
    _oil_puddle.z_index = -1
    _oil_puddle.antialiased = true
    _oil_puddle.color = Color(0.08, 0.09, 0.11, 0.78)
    var pts := PackedVector2Array()
    var radii := [24.0, 20.0, 26.0, 19.0, 23.0, 21.0, 25.0, 18.0, 22.0, 20.0]
    for i in range(radii.size()):
        var angle := TAU * float(i) / float(radii.size())
        var r: float = radii[i]
        pts.append(Vector2(cos(angle) * r * 1.15, sin(angle) * r * 0.85))
    _oil_puddle.polygon = pts
    _oil_puddle.scale = Vector2(0.15, 0.15)
    _car_sprite.add_child(_oil_puddle)

    var puddle_tween := _oil_puddle.create_tween()
    puddle_tween.tween_property(_oil_puddle, "scale", Vector2.ONE, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _spawn_totaled_label() -> void:
    if not is_inside_tree():
        return
    if is_instance_valid(_totaled_label):
        _totaled_label.queue_free()
    _totaled_label = Label.new()
    _totaled_label.name = "TotaledLabel"
    _totaled_label.text = "TOTALED!"
    _totaled_label.top_level = true
    _totaled_label.z_index = 20
    _totaled_label.add_theme_font_override("font", PIXEL_FONT)
    _totaled_label.add_theme_font_size_override("font_size", 32)
    _totaled_label.modulate = Color(1.0, 0.25, 0.22, 1.0)
    _totaled_label.add_theme_color_override("font_outline_color", Color.BLACK)
    _totaled_label.add_theme_constant_override("outline_size", 6)
    _totaled_label.global_position = car.global_position + Vector2(-68.0, -56.0)
    add_child(_totaled_label)

    var label_tween := _totaled_label.create_tween()
    label_tween.tween_property(_totaled_label, "global_position:y", _totaled_label.global_position.y - 36.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _schedule_secondary_sparks() -> void:
    await get_tree().create_timer(0.7).timeout
    if is_inside_tree() and is_instance_valid(_hood_sparks):
        _hood_sparks.restart()
