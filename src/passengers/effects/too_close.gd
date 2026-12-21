class_name TooCloseEffect
extends PassengerEffect

var speed_threshold_kph: float = 0.0
var collider_scale: float = 1.0
var _detection_area: Area2D


func _init(speed_threshold: float, scale_multiplier: float, delta_amount: float, cooldown: float) -> void:
    speed_threshold_kph = speed_threshold
    collider_scale = scale_multiplier
    insanity_delta = delta_amount
    cooldown_seconds = cooldown
    display_name = "Too Close"
    name = "TooClose"


func _ready() -> void:
    _detection_area = Area2D.new()
    _detection_area.name = "DetectionArea"

    var capsule_shape := CapsuleShape2D.new()
    capsule_shape.height = 40.0 * collider_scale
    capsule_shape.radius = 10.0 * collider_scale

    var collision_shape := CollisionShape2D.new()
    collision_shape.name = "TooCloseCollider"
    collision_shape.shape = capsule_shape

    _detection_area.add_child(collision_shape)
    _detection_area.body_entered.connect(_on_body_entered)
    add_child(_detection_area)


func _on_body_entered(body: Node) -> void:
    if (
        body.is_in_group("static_env")
        and is_car_active()
        and _car.get_speed_kph() > speed_threshold_kph
        and not _is_on_cooldown
    ):
        insanity_triggered.emit(insanity_delta, "Too close!!", false)
        start_cooldown()


func get_description() -> String:
    return "%s:\n+%s insanity when close to objects over %s kph." % [
        display_name,
        _format_number(insanity_delta),
        _format_number(speed_threshold_kph),
    ]
