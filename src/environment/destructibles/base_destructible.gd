class_name BaseDestructible
extends RigidBody2D

const PIXEL_AA_SHADER: Shader = preload("res://shaders/pixel_aa.gdshader")

@export var fragment_pics: Array[Texture2D] = []

var _is_destroyed: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
    _rng.randomize()
    var complete := get_node_or_null("Complete") as Sprite2D
    if is_instance_valid(complete):
        complete.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        if complete.material == null:
            var mat := ShaderMaterial.new()
            mat.shader = PIXEL_AA_SHADER
            complete.material = mat


func is_destroyed() -> bool:
    return _is_destroyed


func destroy(impact_velocity: Vector2 = Vector2.ZERO) -> void:
    if _is_destroyed:
        return
    _is_destroyed = true

    var launch_velocity := impact_velocity if not impact_velocity.is_zero_approx() else linear_velocity
    var impact_angular := angular_velocity

    $CollisionShape2D.set_deferred("disabled", true)
    collision_layer = 0
    collision_mask = 0
    set_deferred("freeze", true)

    $Complete.hide()
    $CPUParticles2D.emitting = true
    $Timer.start(3.0)

    call_deferred("_spawn_fragments", launch_velocity, impact_angular)


func _spawn_fragments(launch_velocity: Vector2, impact_angular: float) -> void:
    if not is_inside_tree():
        return
    var complete := get_node_or_null("Complete") as Sprite2D
    var base_scale: Vector2 = complete.scale if is_instance_valid(complete) else Vector2.ONE
    var base_material: Material = complete.material if is_instance_valid(complete) else null
    if base_material == null:
        var mat := ShaderMaterial.new()
        mat.shader = PIXEL_AA_SHADER
        base_material = mat

    for fragment_texture in fragment_pics:
        var fragment_body := RigidBody2D.new()
        fragment_body.collision_layer = 0
        var sprite := Sprite2D.new()
        sprite.texture = fragment_texture
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        sprite.material = base_material
        sprite.scale = base_scale
        fragment_body.add_child(sprite)
        var shape := CollisionShape2D.new()
        shape.shape = CircleShape2D.new()
        fragment_body.add_child(shape)
        fragment_body.linear_velocity = launch_velocity * _rng.randf_range(0.45, 0.85) + Vector2(
            _rng.randf_range(-60.0, 60.0),
            _rng.randf_range(-60.0, 60.0)
        )
        fragment_body.angular_velocity = impact_angular + _rng.randf_range(-8.0, 8.0)
        fragment_body.linear_damp = 0.99
        fragment_body.angular_damp = 0.99
        $Fragments.add_child(fragment_body)


func _on_cleanup_timer_timeout() -> void:
    queue_free()
