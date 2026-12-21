extends CPUParticles2D

const MIN_LIFETIME: float = 0.5
const MIN_SCALE: float = 1.0
const MIN_SPREAD: float = 45.0

const MAX_LIFETIME: float = 1.0
const MAX_SCALE: float = 40.0
const MAX_SPREAD: float = 20.0

const UPDATE_INTERVAL: float = 0.1
const TOP_SPEED_KPH: float = 70.0
const DAMAGE_SMOKE_HEALTH: float = 45.0
const HEALTHY_SMOKE_COLOR: Color = Color(0.52, 0.51, 0.51, 1.0)
const DAMAGED_SMOKE_COLOR: Color = Color(0.18, 0.18, 0.18, 1.0)

var _car: Car
var _player: Player
var _update_timer: float = 0.0


func _ready() -> void:
    _car = get_parent().get_parent() as Car
    if _car != null:
        _player = _car.get_parent() as Player


func _process(delta: float) -> void:
    if _car == null:
        return
    _update_timer += delta
    if _update_timer >= UPDATE_INTERVAL:
        var speed_ratio := clampf(_car.get_speed_kph() / TOP_SPEED_KPH, 0.0, 1.0)
        var damage_smoke_t := 0.0
        if is_instance_valid(_player):
            damage_smoke_t = clampf((DAMAGE_SMOKE_HEALTH - _player.health) / DAMAGE_SMOKE_HEALTH, 0.0, 1.0)
        lifetime = lerpf(MIN_LIFETIME, MAX_LIFETIME, speed_ratio) * (1.0 + 0.35 * damage_smoke_t)
        color = HEALTHY_SMOKE_COLOR.lerp(DAMAGED_SMOKE_COLOR, damage_smoke_t)
        var particle_scale := lerpf(MIN_SCALE, MAX_SCALE, speed_ratio)
        scale_amount_min = particle_scale * 0.43
        scale_amount_max = particle_scale
        spread = lerpf(MIN_SPREAD, MAX_SPREAD, speed_ratio)
        _update_timer = 0.0
