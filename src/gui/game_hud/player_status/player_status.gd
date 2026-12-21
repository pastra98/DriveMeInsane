extends MarginContainer

const PIXEL_FONT: FontFile = preload("res://gui/fonts/Pixellari.ttf")

@onready var _health_bar: TextureProgressBar = $HBoxContainer/Health
@onready var _score_label: RichTextLabel = $HBoxContainer/Score
@onready var _score_anim_timer: Timer = $Timer

var _passing_score: int = 0
var _current_score: int = 0
var _score_color_tag: String = ""
var _previous_health: float = 100.0
var _health_tween: Tween
var _flash_tween: Tween


func setup(passing_score: int) -> void:
    _passing_score = passing_score
    _current_score = 0
    _score_color_tag = ""
    _score_label.text = "0"
    _previous_health = 100.0
    _health_bar.value = 100.0
    _health_bar.modulate = Color.WHITE


func update_health(new_health: float) -> void:
    var damage_amount := _previous_health - new_health
    _previous_health = new_health

    if _health_tween != null and _health_tween.is_valid():
        _health_tween.kill()
    if is_inside_tree():
        _health_tween = create_tween()
        _health_tween.tween_property(_health_bar, "value", new_health, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    else:
        _health_bar.value = new_health

    if damage_amount >= 0.5 and is_inside_tree():
        _flash_health_bar()
        _spawn_damage_popup(damage_amount)


func _flash_health_bar() -> void:
    if _flash_tween != null and _flash_tween.is_valid():
        _flash_tween.kill()
    _health_bar.modulate = Color(1.4, 0.45, 0.45, 1.0)
    _flash_tween = create_tween()
    _flash_tween.tween_property(_health_bar, "modulate", Color.WHITE, 0.25)


func _spawn_damage_popup(damage_amount: float) -> void:
    var label := Label.new()
    label.text = "-%d" % roundi(damage_amount)
    label.add_theme_font_override("font", PIXEL_FONT)
    label.add_theme_font_size_override("font_size", 24)
    if damage_amount >= 25.0:
        label.modulate = Color(1.0, 0.25, 0.25, 1.0)
    elif damage_amount >= 10.0:
        label.modulate = Color(1.0, 0.6, 0.2, 1.0)
    else:
        label.modulate = Color(1.0, 0.9, 0.3, 1.0)
    label.add_theme_color_override("font_outline_color", Color.BLACK)
    label.add_theme_constant_override("outline_size", 4)
    label.position = Vector2(maxf(0.0, _health_bar.size.x - 44.0), -4.0)
    label.z_index = 10
    _health_bar.add_child(label)

    var popup_tween := label.create_tween()
    popup_tween.set_parallel(true)
    popup_tween.tween_property(label, "position:y", label.position.y - 24.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    popup_tween.tween_property(label, "modulate:a", 0.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    popup_tween.finished.connect(label.queue_free)


func update_score(new_score: int) -> void:
    _current_score = new_score
    _score_color_tag = "[color=yellow]" if new_score >= _passing_score else ""
    _score_label.text = _score_color_tag + "[wave amp=50 freq=10]" + str(_current_score)
    _score_anim_timer.start(1.0)


func _on_score_anim_timer_timeout() -> void:
    _score_label.text = _score_color_tag + str(_current_score)
    _score_anim_timer.stop()

    var main := get_node_or_null("/root/Main")
    if main != null and not main.is_tutorial_completed:
        var tutorial := get_node_or_null("../FullRageTutorial") as AcceptDialog
        if tutorial == null:
            return
        tutorial.popup_centered()
        get_tree().paused = true
        while is_inside_tree() and is_instance_valid(tutorial) and tutorial.visible:
            await tutorial.visibility_changed
        if not is_inside_tree():
            return
        get_tree().paused = false
        main.is_tutorial_completed = true
