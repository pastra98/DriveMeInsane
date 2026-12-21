class_name ControlsBanner
extends PanelContainer

var _flash_tween: Tween


func _ready() -> void:
    _apply_style()


func _apply_style() -> void:
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0.08, 0.10, 0.15, 0.88)
    sb.border_width_left = 2
    sb.border_width_top = 2
    sb.border_width_right = 2
    sb.border_width_bottom = 2
    sb.border_color = Color(0.75, 0.82, 0.94, 0.9)
    sb.corner_radius_top_left = 6
    sb.corner_radius_top_right = 6
    sb.corner_radius_bottom_right = 6
    sb.corner_radius_bottom_left = 6
    sb.content_margin_left = 12.0
    sb.content_margin_right = 12.0
    sb.content_margin_top = 6.0
    sb.content_margin_bottom = 6.0
    add_theme_stylebox_override("panel", sb)


func _kill_tween() -> void:
    if _flash_tween != null and _flash_tween.is_valid():
        _flash_tween.kill()
    _flash_tween = null


func flash(hold_seconds: float = 4.0) -> void:
    _kill_tween()
    show()
    modulate = Color.WHITE
    pivot_offset = size * 0.5
    scale = Vector2(0.94, 0.94)
    if not is_inside_tree():
        scale = Vector2.ONE
        return

    var pulse_time := maxf(0.5, hold_seconds)
    _flash_tween = create_tween()
    _flash_tween.set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
    _flash_tween.tween_property(self, "scale", Vector2(1.03, 1.03), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    _flash_tween.tween_property(self, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

    var remaining := maxf(0.0, pulse_time - 0.26)
    var half_rem := remaining * 0.5
    if half_rem > 0.2:
        _flash_tween.tween_property(self, "modulate", Color(1.15, 1.12, 0.85, 1.0), half_rem * 0.5).set_trans(Tween.TRANS_SINE)
        _flash_tween.tween_property(self, "modulate", Color.WHITE, half_rem * 0.5).set_trans(Tween.TRANS_SINE)
        _flash_tween.tween_property(self, "modulate", Color(1.12, 1.10, 0.88, 1.0), half_rem * 0.5).set_trans(Tween.TRANS_SINE)
        _flash_tween.tween_property(self, "modulate", Color.WHITE, half_rem * 0.5).set_trans(Tween.TRANS_SINE)
    elif remaining > 0.0:
        _flash_tween.tween_interval(remaining)

    _flash_tween.tween_property(self, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    _flash_tween.tween_callback(hide)


func show_pinned() -> void:
    _kill_tween()
    show()
    modulate = Color.WHITE
    scale = Vector2.ONE
