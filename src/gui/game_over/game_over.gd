extends Control

var level_number: int = 0
var achieved_stars: int = 0
var is_level_completed: bool = false

@onready var _main = get_node("/root/Main")


func _ready() -> void:
    if level_number <= 0:
        push_error("GameOver.setup() must be called before adding GameOver to the tree.")
        return

    var stars_container := $Panel/MarginContainer/VBoxContainer/Stars
    for star_index in range(achieved_stars):
        await get_tree().create_timer(0.5).timeout
        if not is_inside_tree():
            return
        var star_texture := stars_container.get_child(star_index) as TextureRect
        if star_texture != null:
            star_texture.texture = load("res://gui/game_over/star.png")
        $StarSound.play()

    if level_number == _main.total_levels:
        $Panel/MarginContainer/VBoxContainer/NextLevel.hide()
        if is_level_completed:
            await get_tree().create_timer(2.0).timeout
            if not is_inside_tree():
                return
            $EndGamePopup.popup_centered()


func setup(target_level_number: int, stars: int, next_level_unlocked: bool, points: int) -> void:
    level_number = target_level_number
    achieved_stars = stars
    is_level_completed = stars > 0

    var container := $Panel/MarginContainer/VBoxContainer
    if not next_level_unlocked:
        container.get_node("NextLevel").hide()

    var status_text := "completed" if is_level_completed else "failed"
    container.get_node("Text").text = "Lvl %s!" % status_text
    container.get_node("Points").text = str(points)


func _on_next_level_button_down() -> void:
    MusicPlayer.play_button_click()
    _main.load_level(level_number + 1)
    queue_free()


func _on_main_menu_button_down() -> void:
    MusicPlayer.play_button_click()
    _main.return_to_main_menu()
    queue_free()


func _on_restart_button_down() -> void:
    MusicPlayer.play_button_click()
    if _main.current_level != null:
        _main.current_level.restart_level()
    queue_free()
