extends MarginContainer

const PIXEL_FONT: FontFile = preload("res://gui/fonts/Pixellari.ttf")

@onready var _insanity_bar: TextureProgressBar = $VBoxContainer/InsanityBar
@onready var _effect_label: RichTextLabel = $VBoxContainer/CurrentEffect
@onready var _portrait: TextureRect = $VBoxContainer/PassengerPic
@onready var _animation_player: AnimationPlayer = $AnimationPlayer
@onready var _stage_ticks: Control = get_node_or_null("VBoxContainer/InsanityBar/StageTicks")
@onready var _cooldown_bar: ProgressBar = get_node_or_null("VBoxContainer/InsanityBar/CooldownBar")
@onready var _active_border: ReferenceRect = get_node_or_null("VBoxContainer/PassengerPic/ActiveBorder")
@onready var _trigger_tag_label: Label = get_node_or_null("VBoxContainer/TriggerTag/Label")
@onready var _trigger_tag_panel: PanelContainer = get_node_or_null("VBoxContainer/TriggerTag")

var _passenger: Passenger
var _has_throttle_lock: bool = false
var _throttle_lock_pct: float = 75.0
var _cooldown_remaining: float = 0.0
var _cooldown_total: float = 1.0
var _border_tween: Tween
var _rage_tween: Tween
var _portrait_base_x: float = 0.0


func _ready() -> void:
    if _stage_ticks != null and not _stage_ticks.draw.is_connected(_on_stage_ticks_draw):
        _stage_ticks.draw.connect(_on_stage_ticks_draw)
    if _cooldown_bar != null:
        _cooldown_bar.hide()
    if _active_border != null:
        _active_border.hide()
    if _trigger_tag_panel != null:
        _style_tag_panel(Color(0.14, 0.17, 0.24, 0.9), Color(0.55, 0.65, 0.80, 0.9))


func setup_passenger(passenger: Passenger) -> void:
    _passenger = passenger
    if passenger == null:
        return
    if not passenger.insanity_changed.is_connected(update_insanity):
        passenger.insanity_changed.connect(update_insanity)
    if not passenger.portrait_changed.is_connected(update_picture):
        passenger.portrait_changed.connect(update_picture)
    if not passenger.raging_started.is_connected(_on_raging_started):
        passenger.raging_started.connect(_on_raging_started)

    update_picture(passenger.get_portrait_path("happy"))
    _insanity_bar.value = passenger.insanity
    _configure_passenger_indicators(passenger)


func _configure_passenger_indicators(passenger: Passenger) -> void:
    var tags: Array[String] = []
    var accent := Color(0.75, 0.85, 0.98, 1.0)
    var bg := Color(0.14, 0.17, 0.24, 0.9)
    _has_throttle_lock = false

    for eff in passenger.effects:
        if eff is TooFastEffect:
            var tf := eff as TooFastEffect
            tags.append(">%d" % int(roundf(tf.speed_threshold_kph)))
            accent = Color(1.0, 0.55, 0.42, 1.0)
            bg = Color(0.38, 0.13, 0.12, 0.92)
        elif eff is TooSlowEffect:
            var ts := eff as TooSlowEffect
            tags.append("<%d" % int(roundf(ts.speed_threshold_kph)))
            accent = Color(0.45, 0.84, 1.0, 1.0)
            bg = Color(0.10, 0.26, 0.42, 0.92)
        elif eff is TooCloseEffect:
            var tc := eff as TooCloseEffect
            tags.append("W>%d" % int(roundf(tc.speed_threshold_kph)))
            if tags.size() == 1:
                accent = Color(1.0, 0.84, 0.30, 1.0)
                bg = Color(0.36, 0.26, 0.08, 0.92)
        elif eff is DriftHaterEffect:
            tags.append("DRIFT")
            accent = Color(1.0, 0.65, 0.30, 1.0)
            bg = Color(0.40, 0.18, 0.08, 0.92)
        elif eff is HatesRedEffect:
            tags.append("RED")
            accent = Color(1.0, 0.48, 0.56, 1.0)
            bg = Color(0.42, 0.10, 0.16, 0.92)
        elif eff is ThrottleLockEffect:
            var tl := eff as ThrottleLockEffect
            _has_throttle_lock = true
            _throttle_lock_pct = tl.required_insanity

    if tags.is_empty():
        tags.append(passenger.name.left(6).to_upper())

    if _trigger_tag_label != null:
        _trigger_tag_label.text = " | ".join(tags.slice(0, 2))
        _trigger_tag_label.add_theme_color_override("font_color", accent)
    if _trigger_tag_panel != null:
        _style_tag_panel(bg, accent.darkened(0.25))
    if _stage_ticks != null:
        _stage_ticks.queue_redraw()


func _style_tag_panel(bg: Color, border: Color) -> void:
    if _trigger_tag_panel == null:
        return
    var sb := StyleBoxFlat.new()
    sb.bg_color = bg
    sb.border_width_left = 1
    sb.border_width_top = 1
    sb.border_width_right = 1
    sb.border_width_bottom = 1
    sb.border_color = border
    sb.corner_radius_top_left = 3
    sb.corner_radius_top_right = 3
    sb.corner_radius_bottom_right = 3
    sb.corner_radius_bottom_left = 3
    sb.content_margin_left = 3.0
    sb.content_margin_right = 3.0
    sb.content_margin_top = 0.0
    sb.content_margin_bottom = 0.0
    _trigger_tag_panel.add_theme_stylebox_override("panel", sb)


func _on_stage_ticks_draw() -> void:
    if _stage_ticks == null:
        return
    var w := _stage_ticks.size.x
    var h := _stage_ticks.size.y
    var thresholds: Array[float] = [25.0, 50.0, 75.0]
    for pct in thresholds:
        var x: float = (pct / 100.0) * w
        var is_lock_tick: bool = _has_throttle_lock and absf(pct - _throttle_lock_pct) < 2.0
        var col: Color = Color(1.0, 0.78, 0.12, 0.95) if is_lock_tick else Color(1.0, 1.0, 1.0, 0.45)
        var width: float = 2.5 if is_lock_tick else 1.2
        _stage_ticks.draw_line(Vector2(x, 2.0), Vector2(x, h - 2.0), col, width)


func _process(delta: float) -> void:
    if _cooldown_remaining > 0.0:
        _cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)
        if _cooldown_bar != null:
            _cooldown_bar.value = (_cooldown_remaining / _cooldown_total) * 100.0
            if _cooldown_remaining <= 0.0:
                _cooldown_bar.hide()


func update_insanity(new_value: float, delta: float, reason: String) -> void:
    _insanity_bar.value = new_value
    if delta < 0.0 and new_value <= 0.01:
        _cooldown_remaining = 0.0
        if _cooldown_bar != null:
            _cooldown_bar.hide()
    var is_increase := delta >= 0.0
    var text_color := "red" if is_increase else "deepskyblue"
    _effect_label.text = "[wave amp=51 freq=10][color=%s]%s" % [text_color, reason]
    _animation_player.stop()
    _animation_player.play("go_red_anim" if is_increase else "go_blue_anim")
    if is_increase and delta > 0.0:
        _pulse_active_border(Color(1.0, 0.32, 0.22, 0.95))


func _on_raging_started(_passenger_name: String, points: int) -> void:
    _effect_label.text = "[center][wave amp=65 freq=14][color=yellow]RAGING! +%d[/color][/wave][/center]" % points
    _pulse_active_border(Color(1.0, 0.88, 0.20, 1.0))

    if _passenger != null and _cooldown_bar != null:
        _cooldown_total = maxf(0.1, _passenger.rage_cooldown_seconds)
        _cooldown_remaining = _cooldown_total
        _cooldown_bar.value = 100.0
        _cooldown_bar.show()

    if is_inside_tree():
        if _rage_tween != null and _rage_tween.is_valid():
            _rage_tween.kill()
        _effect_label.pivot_offset = _effect_label.size * 0.5
        _effect_label.scale = Vector2(1.28, 1.28)
        _portrait_base_x = _portrait.position.x
        _rage_tween = create_tween()
        _rage_tween.tween_property(_effect_label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        for i in range(6):
            var offset_x := 4.0 if (i % 2 == 0) else -4.0
            _rage_tween.parallel().tween_property(_portrait, "position:x", _portrait_base_x + offset_x, 0.05).set_delay(float(i) * 0.05)
        _rage_tween.tween_property(_portrait, "position:x", _portrait_base_x, 0.05)


func _pulse_active_border(color: Color) -> void:
    if _active_border == null or not is_inside_tree():
        return
    if _border_tween != null and _border_tween.is_valid():
        _border_tween.kill()
    _active_border.border_color = color
    _active_border.modulate.a = 1.0
    _active_border.show()
    _border_tween = create_tween()
    _border_tween.tween_property(_active_border, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    _border_tween.tween_callback(_active_border.hide)


func clear_text() -> void:
    _effect_label.text = ""


func update_picture(texture_path: String) -> void:
    _portrait.texture = load(texture_path)
