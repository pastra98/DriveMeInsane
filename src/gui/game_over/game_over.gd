extends Control

var level_number: int = 0
var achieved_stars: int = 0
var is_level_completed: bool = false
var _target_points: int = 0
var _displayed_points: int = 0

@onready var _main = get_node("/root/Main")
@onready var _panel: Panel = $Panel
@onready var _points_label: Label = $Panel/MarginContainer/VBoxContainer/Points
@onready var _next_button: Button = $Panel/MarginContainer/VBoxContainer/NextLevel
@onready var _restart_button: Button = $Panel/MarginContainer/VBoxContainer/Restart
@onready var _main_menu_button: Button = $Panel/MarginContainer/VBoxContainer/MainMenu
@onready var _end_game_popup: AcceptDialog = $EndGamePopup


func _ready() -> void:
    if level_number <= 0:
        push_error("GameOver.setup() must be called before adding GameOver to the tree.")
        return

    UiEffects.install(self, true)

    if level_number == _main.total_levels:
        _next_button.hide()

    _wire_focus_navigation()
    var initial_focus: Button = _next_button if _next_button.visible else _restart_button
    UiEffects.focus_silent(initial_focus)

    if _end_game_popup != null:
        _end_game_popup.visibility_changed.connect(func() -> void:
            if not _end_game_popup.visible:
                UiEffects.focus_silent(_restart_button)
        )

    if _panel != null:
        _panel.pivot_offset = _panel.size * 0.5
        _panel.scale = Vector2(0.88, 0.88)
        var panel_tween := create_tween()
        panel_tween.tween_property(_panel, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

    if _target_points > 0:
        _displayed_points = 0
        _points_label.text = "0 pts"
        var score_tween := create_tween()
        score_tween.tween_method(_set_displayed_points, 0, _target_points, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    else:
        _points_label.text = "0 pts"

    var stars_container := $Panel/MarginContainer/VBoxContainer/Stars
    for star_index in range(achieved_stars):
        await get_tree().create_timer(0.45).timeout
        if not is_inside_tree():
            return
        var star_texture := stars_container.get_child(star_index) as TextureRect
        if star_texture != null:
            star_texture.texture = load("res://gui/game_over/star.png")
            star_texture.pivot_offset = star_texture.size * 0.5
            star_texture.scale = Vector2(1.65, 1.65)
            var star_tween := create_tween()
            star_tween.tween_property(star_texture, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        $StarSound.play()

    if level_number == _main.total_levels and is_level_completed:
        await get_tree().create_timer(1.6).timeout
        if not is_inside_tree():
            return
        _end_game_popup.popup_centered()


func _set_displayed_points(val: int) -> void:
    _displayed_points = val
    if _points_label != null:
        _points_label.text = "%d pts" % val


func _wire_focus_navigation() -> void:
    var buttons: Array[Button] = []
    var candidate_buttons: Array[Button] = [_next_button, _restart_button, _main_menu_button]
    for btn in candidate_buttons:
        if btn != null and btn.visible:
            buttons.append(btn)
    for i in range(buttons.size()):
        var btn := buttons[i]
        var prev_btn := buttons[(i - 1 + buttons.size()) % buttons.size()]
        var next_btn := buttons[(i + 1) % buttons.size()]
        btn.focus_neighbor_top = btn.get_path_to(prev_btn)
        btn.focus_neighbor_bottom = btn.get_path_to(next_btn)


func setup(target_level_number: int, stars: int, next_level_unlocked: bool, points: int) -> void:
    level_number = target_level_number
    achieved_stars = stars
    is_level_completed = stars > 0
    _target_points = points

    var container := $Panel/MarginContainer/VBoxContainer
    if not next_level_unlocked:
        container.get_node("NextLevel").hide()

    var status_text := "completed" if is_level_completed else "failed"
    container.get_node("Text").text = "Lvl %s!" % status_text
    container.get_node("Points").text = "%d pts" % points


func _on_next_level_pressed() -> void:
    _main.load_level(level_number + 1)
    queue_free()


func _on_main_menu_pressed() -> void:
    _main.return_to_main_menu()
    queue_free()


func _on_restart_pressed() -> void:
    if _main.current_level != null:
        _main.current_level.restart_level()
    queue_free()
