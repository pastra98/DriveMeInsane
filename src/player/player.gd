class_name Player
extends Node2D

signal health_changed(new_health: float)
signal score_changed(new_score: int)
signal died

var health: float = 100.0
var score: int = 0
var _is_dead: bool = false

@onready var car: Car = $Car
@onready var passenger_manager: PassengerManager = $Car/PassengerManager
@onready var _explosion: AnimatedSprite2D = $Car/Explosion
@onready var _car_sprite: Sprite2D = $Car/Sprite2D


func _ready() -> void:
    car.damage_taken.connect(take_damage)


func get_current_kph() -> int:
    return int(car.get_speed_kph())


func take_damage(amount: float) -> void:
    if _is_dead or amount <= 0.0:
        return
    health = maxf(0.0, health - amount)
    health_changed.emit(health)
    if health <= 0.0:
        _is_dead = true
        score = 0
        score_changed.emit(score)
        explode()
        await get_tree().create_timer(2.0).timeout
        if is_inside_tree():
            died.emit()


func on_passenger_raging(_passenger_name: String, rage_points: int) -> void:
    if _is_dead:
        return
    score += rage_points
    score_changed.emit(score)


func explode() -> void:
    car.stop_and_disable()
    _explosion.show()
    _explosion.play()
    _car_sprite.hide()


func _on_explosion_animation_finished() -> void:
    _explosion.stop()
    _explosion.hide()
