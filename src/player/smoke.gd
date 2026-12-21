extends CPUParticles2D

const MIN_LIFETIME: float = 0.5
const MIN_SCALE: float = 1.0
const MIN_SPREAD: float = 45.0

const MAX_LIFETIME: float = 1.0
const MAX_SCALE: float = 40.0
const MAX_SPREAD: float = 20.0

const UPDATE_INTERVAL: float = 0.1
const TOP_SPEED_KPH: float = 70.0

var _car: Car
var _update_timer: float = 0.0


func _ready() -> void:
    _car = get_parent().get_parent() as Car


func _process(delta: float) -> void:
    if _car == null:
        return
    _update_timer += delta
    if _update_timer >= UPDATE_INTERVAL:
        var speed_ratio := clampf(_car.get_speed_kph() / TOP_SPEED_KPH, 0.0, 1.0)
        lifetime = lerpf(MIN_LIFETIME, MAX_LIFETIME, speed_ratio)
        var particle_scale := lerpf(MIN_SCALE, MAX_SCALE, speed_ratio)
        scale_amount_min = particle_scale * 0.43
        scale_amount_max = particle_scale
        spread = lerpf(MIN_SPREAD, MAX_SPREAD, speed_ratio)
        _update_timer = 0.0
