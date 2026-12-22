class_name GameHUD
extends Control

const MIN_NEEDLE_ANGLE: float = deg_to_rad(-85.0)
const MAX_NEEDLE_ANGLE: float = deg_to_rad(85.0)
const MAX_SPEEDOMETER_KPH: float = 80.0
const TIME_FORMAT: String = "%d:%02d"
const WARNING_SECONDS: int = 10
const PIXEL_FONT: FontFile = preload("res://gui/fonts/Pixellari.ttf")

@onready var _needle: TextureRect = $Speedometer/Needle
@onready var _speedo_markers: Control = get_node_or_null("Speedometer/SpeedoMarkers")
@onready var _time_label: RichTextLabel = $TimeLabel
@onready var _beep_sound: AudioStreamPlayer = $Beep
@onready var _player_status: MarginContainer = $PlayerStatus
@onready var _passenger_container: VBoxContainer = $PassengerContainer
@onready var _controls_banner: ControlsBanner = get_node_or_null("ControlsBanner")
@onready var _pause_menu: PauseMenu = get_node_or_null("PauseMenu")
@onready var _before_start_tutorial: AcceptDialog = get_node_or_null("BeforeStartTutorial")
@onready var _full_rage_tutorial: AcceptDialog = get_node_or_null("FullRageTutorial")

var _level_timer: Timer
var _player: Player
var _passengers: Array[Passenger] = []
var _last_displayed_second: int = -1
var _is_countdown_finished: bool = false
var _go_flash_remaining: float = 0.0
var _time_tween: Tween
var _tutorial_closed_frame: int = -1
var _last_marker_signature: String = ""


func _ready() -> void:
    if _speedo_markers != null and not _speedo_markers.draw.is_connected(_on_speedo_markers_draw):
        _speedo_markers.draw.connect(_on_speedo_markers_draw)
    if _time_label != null:
        _time_label.resized.connect(func() -> void:
            if is_instance_valid(_time_label):
                _time_label.pivot_offset = _time_label.size * 0.5
        )
        _time_label.pivot_offset = _time_label.size * 0.5
    var tutorials: Array[AcceptDialog] = [_before_start_tutorial, _full_rage_tutorial]
    for tutorial in tutorials:
        if tutorial != null:
            UiEffects.setup_accept_dialog(tutorial)
            tutorial.visibility_changed.connect(func() -> void:
                if is_instance_valid(tutorial) and not tutorial.visible:
                    _tutorial_closed_frame = Engine.get_frames_drawn()
                    if tutorial == _before_start_tutorial and _controls_banner != null and (_pause_menu == null or not _pause_menu.visible):
                        _controls_banner.flash(4.0)
            )


func setup(
    player: Player,
    level_timer: Timer,
    passengers: Array[Passenger],
    passing_score: int
) -> void:
    _player = player
    _level_timer = level_timer
    _passengers.clear()
    for p in passengers:
        if is_instance_valid(p):
            _passengers.append(p)
    _last_displayed_second = -1
    _is_countdown_finished = false
    _go_flash_remaining = 0.0
    _last_marker_signature = ""

    _player_status.setup(passing_score)
    player.health_changed.connect(_player_status.update_health)
    player.score_changed.connect(_player_status.update_score)

    var window_scene := load("res://gui/game_hud/passenger_window/PassengerWindow.tscn") as PackedScene
    for passenger in _passengers:
        var window := window_scene.instantiate()
        _passenger_container.add_child(window)
        if window.has_method("setup_passenger"):
            window.setup_passenger(passenger)
        else:
            passenger.insanity_changed.connect(window.update_insanity)
            passenger.portrait_changed.connect(window.update_picture)
            window.update_picture(passenger.get_portrait_path("happy"))

    if _controls_banner != null:
        _controls_banner.flash(4.0)
    if _speedo_markers != null:
        _speedo_markers.queue_redraw()


func mark_countdown_finished() -> void:
    _is_countdown_finished = true
    _last_displayed_second = -1
    _go_flash_remaining = 0.65
    if _time_label != null:
        _time_label.text = "[center][color=lime]GO!"
        _pulse_time_label(1.42, Color(0.75, 1.3, 0.75, 1.0))


func _is_any_tutorial_open() -> bool:
    if _before_start_tutorial != null and _before_start_tutorial.visible:
        return true
    if _full_rage_tutorial != null and _full_rage_tutorial.visible:
        return true
    return false


func _is_pause_event(event: InputEvent) -> bool:
    if event == null or not event.is_pressed() or event.is_echo():
        return false
    if event is InputEventWithModifiers:
        var mod_event := event as InputEventWithModifiers
        if mod_event.ctrl_pressed or mod_event.alt_pressed or mod_event.meta_pressed:
            return false
    if event.is_action_pressed("ui_pause", false, true):
        return true
    if event is InputEventKey:
        var key_event := event as InputEventKey
        for code in [key_event.keycode, key_event.physical_keycode, key_event.key_label]:
            if code == KEY_ESCAPE or code == KEY_P or code == KEY_PAUSE:
                return true
    return false


func _unhandled_input(event: InputEvent) -> void:
    if not is_visible_in_tree():
        return
    if _pause_menu == null or _pause_menu.visible:
        return
    if _is_any_tutorial_open() or Engine.get_frames_drawn() <= _tutorial_closed_frame:
        return
    if not is_instance_valid(_player) or _player.health <= 0.0:
        return
    if _is_pause_event(event):
        get_viewport().set_input_as_handled()
        _pause_menu.open_pause()


func _process(delta: float) -> void:
    if _go_flash_remaining > 0.0:
        _go_flash_remaining = maxf(0.0, _go_flash_remaining - delta)

    if is_instance_valid(_level_timer):
        var remaining_seconds := ceili(_level_timer.time_left)
        if _is_countdown_finished:
            if _go_flash_remaining <= 0.0 and remaining_seconds != _last_displayed_second:
                _last_displayed_second = remaining_seconds
                var formatted_time := TIME_FORMAT % [floori(float(remaining_seconds) / 60.0), remaining_seconds % 60]
                if remaining_seconds <= WARNING_SECONDS:
                    _time_label.text = "[center][color=red]" + formatted_time
                    _beep_sound.play()
                    _pulse_time_label(1.22, Color(1.35, 0.40, 0.40, 1.0))
                else:
                    _time_label.text = "[center]" + formatted_time
        else:
            if remaining_seconds > 0 and remaining_seconds != _last_displayed_second:
                _last_displayed_second = remaining_seconds
                _time_label.text = "[center][color=green]%d" % remaining_seconds
                _pulse_time_label(1.36, Color(0.8, 1.25, 0.8, 1.0))

    var speed_kph := 0.0
    if is_instance_valid(_player) and is_instance_valid(_player.car):
        speed_kph = _player.car.get_speed_kph()
        var speed_ratio := clampf(speed_kph / MAX_SPEEDOMETER_KPH, 0.0, 1.0)
        _needle.rotation = lerp_angle(MIN_NEEDLE_ANGLE, MAX_NEEDLE_ANGLE, speed_ratio)

    _refresh_speedo_markers_if_needed(speed_kph)


func _pulse_time_label(start_scale: float, flash_color: Color) -> void:
    if _time_label == null or not is_inside_tree():
        return
    if _time_tween != null and _time_tween.is_valid():
        _time_tween.kill()
    _time_label.pivot_offset = _time_label.size * 0.5
    _time_label.scale = Vector2(start_scale, start_scale)
    _time_label.modulate = flash_color
    _time_tween = create_tween()
    _time_tween.set_parallel(true)
    _time_tween.tween_property(_time_label, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    _time_tween.tween_property(_time_label, "modulate", Color.WHITE, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _refresh_speedo_markers_if_needed(speed_kph: float) -> void:
    if _speedo_markers == null:
        return
    var sig_parts: Array[String] = []
    for p in _passengers:
        if not is_instance_valid(p):
            continue
        var active_flags := 0
        if not p.is_raging:
            for eff in p.effects:
                if eff is TooFastEffect and speed_kph > (eff as TooFastEffect).speed_threshold_kph:
                    active_flags |= 1
                elif eff is TooSlowEffect and speed_kph > 1.0 and speed_kph < (eff as TooSlowEffect).speed_threshold_kph:
                    active_flags |= 2
                elif eff is TooCloseEffect and speed_kph > (eff as TooCloseEffect).speed_threshold_kph:
                    active_flags |= 4
        sig_parts.append("%s:%d:%d" % [p.name, 1 if p.is_raging else 0, active_flags])
    var sig := "|".join(sig_parts)
    if sig != _last_marker_signature:
        _last_marker_signature = sig
        _speedo_markers.queue_redraw()


func _speed_to_canvas_angle(kph: float) -> float:
    var t := clampf(kph / MAX_SPEEDOMETER_KPH, 0.0, 1.0)
    return lerpf(MIN_NEEDLE_ANGLE, MAX_NEEDLE_ANGLE, t) - PI * 0.5


func _on_speedo_markers_draw() -> void:
    if _speedo_markers == null:
        return
    var pivot := Vector2(64.0, 117.0)
    var speed_kph := _player.car.get_speed_kph() if (is_instance_valid(_player) and is_instance_valid(_player.car)) else 0.0

    var markers: Array[Dictionary] = []
    for p in _passengers:
        if not is_instance_valid(p):
            continue
        var dimmed := p.is_raging
        for eff in p.effects:
            if eff is TooFastEffect:
                var tf := eff as TooFastEffect
                var satisfied := not dimmed and speed_kph > tf.speed_threshold_kph
                var a_start := _speed_to_canvas_angle(tf.speed_threshold_kph)
                var a_end := _speed_to_canvas_angle(MAX_SPEEDOMETER_KPH)
                var arc_col := Color(1.0, 0.30, 0.20, 0.85 if satisfied else 0.28)
                _speedo_markers.draw_arc(pivot, 52.0, a_start, a_end, 20, arc_col, 5.0 if satisfied else 3.5, true)
                markers.append({
                    "kph": tf.speed_threshold_kph,
                    "color": Color(1.0, 0.42, 0.30, 0.98 if satisfied else 0.60),
                    "initials": p.name.left(2),
                    "satisfied": satisfied,
                })
            elif eff is TooSlowEffect:
                var ts := eff as TooSlowEffect
                var satisfied := not dimmed and speed_kph > 1.0 and speed_kph < ts.speed_threshold_kph
                var a_start := _speed_to_canvas_angle(0.0)
                var a_end := _speed_to_canvas_angle(ts.speed_threshold_kph)
                var arc_col := Color(0.25, 0.78, 1.0, 0.85 if satisfied else 0.28)
                _speedo_markers.draw_arc(pivot, 52.0, a_start, a_end, 16, arc_col, 5.0 if satisfied else 3.5, true)
                markers.append({
                    "kph": ts.speed_threshold_kph,
                    "color": Color(0.35, 0.85, 1.0, 0.98 if satisfied else 0.60),
                    "initials": p.name.left(2),
                    "satisfied": satisfied,
                })
            elif eff is TooCloseEffect:
                var tc := eff as TooCloseEffect
                var satisfied := not dimmed and speed_kph > tc.speed_threshold_kph
                var a_start := _speed_to_canvas_angle(tc.speed_threshold_kph)
                var a_end := _speed_to_canvas_angle(MAX_SPEEDOMETER_KPH)
                var arc_col := Color(1.0, 0.80, 0.18, 0.75 if satisfied else 0.24)
                _speedo_markers.draw_arc(pivot, 60.0, a_start, a_end, 20, arc_col, 3.0 if satisfied else 2.0, true)
                markers.append({
                    "kph": tc.speed_threshold_kph,
                    "color": Color(1.0, 0.84, 0.24, 0.98 if satisfied else 0.58),
                    "initials": p.name.left(2),
                    "satisfied": satisfied,
                })

    markers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        return float(a["kph"]) < float(b["kph"])
    )
    var groups: Array[Array] = []
    for m in markers:
        if groups.is_empty() or absf(float(groups[-1][0]["kph"]) - float(m["kph"])) > 3.5:
            groups.append([m])
        else:
            groups[-1].append(m)

    for grp in groups:
        var count := grp.size()
        for idx in range(count):
            var m: Dictionary = grp[idx]
            var slot := float(idx) - float(count - 1) * 0.5
            var angle := _speed_to_canvas_angle(float(m["kph"])) + slot * deg_to_rad(5.0)
            var dir := Vector2(cos(angle), sin(angle))
            var dot_r := 57.0 + float(idx % 2) * 7.0
            var dot_pos := pivot + dir * dot_r
            var col: Color = m["color"]
            var dot_radius := 3.2 if bool(m["satisfied"]) else 2.4
            _speedo_markers.draw_circle(dot_pos, dot_radius + 1.0, Color(0.06, 0.08, 0.12, 0.9))
            _speedo_markers.draw_circle(dot_pos, dot_radius, col)
            if PIXEL_FONT != null:
                var lbl_pos := pivot + dir * (dot_r + 8.0) + Vector2(-9.0, 3.0)
                lbl_pos.x = clampf(lbl_pos.x, 0.0, 112.0)
                lbl_pos.y = clampf(lbl_pos.y, 10.0, 124.0)
                _speedo_markers.draw_string(PIXEL_FONT, lbl_pos, str(m["initials"]), HORIZONTAL_ALIGNMENT_CENTER, 18.0, 9, col)
