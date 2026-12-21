class_name Player
extends Node2D

signal health_changed(new_health: float)
signal score_changed(new_score: int)
signal died

var health: float = 100.0
var score: int = 0
var _is_dead: bool = false
var _hit_flash_tween: Tween

@onready var car: Car = $Car
@onready var passenger_manager: PassengerManager = $Car/PassengerManager
@onready var _explosion: AnimatedSprite2D = $Car/Explosion
@onready var _car_sprite: Sprite2D = $Car/Sprite2D
@onready var _explosion_sound: AudioStreamPlayer = get_node_or_null("Car/Sounds/ExplosionSound")


func _ready() -> void:
    car.damage_taken.connect(take_damage)


func get_current_kph() -> int:
    return int(car.get_speed_kph())


func take_damage(amount: float) -> void:
    if _is_dead or amount <= 0.0:
        return
    health = maxf(0.0, health - amount)
    _play_hit_flash(amount)
    health_changed.emit(health)
    if health <= 0.0:
        _is_dead = true
        score = 0
        score_changed.emit(score)
        explode()
        await get_tree().create_timer(2.0).timeout
        if is_inside_tree():
            died.emit()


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


func explode() -> void:
    car.add_camera_trauma(1.0)
    car.stop_and_disable()
    if _explosion_sound != null:
        _explosion_sound.volume_linear = 0.85
        _explosion_sound.play()
    _explosion.show()
    _explosion.play()
    _car_sprite.hide()


func _on_explosion_animation_finished() -> void:
    _explosion.stop()
    _explosion.hide()
