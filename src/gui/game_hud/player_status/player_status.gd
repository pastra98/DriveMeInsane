extends MarginContainer

@onready var _health_bar: TextureProgressBar = $HBoxContainer/Health
@onready var _score_label: RichTextLabel = $HBoxContainer/Score
@onready var _score_anim_timer: Timer = $Timer

var _passing_score: int = 0
var _current_score: int = 0
var _score_color_tag: String = ""


func setup(passing_score: int) -> void:
    _passing_score = passing_score
    _current_score = 0
    _score_color_tag = ""
    _score_label.text = "0"


func update_health(new_health: float) -> void:
    _health_bar.value = new_health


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
