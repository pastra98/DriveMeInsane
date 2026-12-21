class_name PassengerEffect
extends Node2D

signal insanity_triggered(delta: float, reason: String, is_broadcast: bool)

var display_name: String = ""
var insanity_delta: float = 0.0
var cooldown_seconds: float = 0.0

var _is_on_cooldown: bool = false
var _cooldown_timer: Timer
var _passenger: Passenger
var _car: Car


func bind_context(target_passenger: Passenger, target_car: Car) -> void:
    _passenger = target_passenger
    _car = target_car
    if cooldown_seconds > 0.0 and _cooldown_timer == null:
        _cooldown_timer = Timer.new()
        _cooldown_timer.name = name + "CooldownTimer"
        _cooldown_timer.one_shot = true
        _cooldown_timer.timeout.connect(_on_cooldown_timeout)
        add_child(_cooldown_timer)
    _on_context_bound()


func _on_context_bound() -> void:
    pass


func is_car_active() -> bool:
    return is_instance_valid(_car) and _car.is_driving_enabled()


func start_cooldown() -> void:
    if _cooldown_timer == null or cooldown_seconds <= 0.0:
        return
    _is_on_cooldown = true
    _cooldown_timer.start(cooldown_seconds)


func _on_cooldown_timeout() -> void:
    _is_on_cooldown = false


func get_description() -> String:
    return display_name


func _format_number(value: float) -> String:
    if is_equal_approx(value, roundf(value)):
        return str(int(roundf(value)))
    return str(value)
