extends MarginContainer

signal level_selected(level_number: int)

@onready var _main = get_node("/root/Main")
@onready var _button_list: VBoxContainer = $Panel/VBoxContainer/VBoxContainer


func _ready() -> void:
    var level_numbers: Array[int] = _main.get_available_level_numbers()
    for level_number in level_numbers:
        var level_button := Button.new()
        level_button.text = str(level_number)
        if level_number == 1 or _main.completed_levels.has(level_number - 1):
            level_button.icon = load("res://gui/main_menu/level_picker/unlocked.png")
        else:
            level_button.icon = load("res://gui/main_menu/level_picker/locked.png")
            level_button.disabled = true
        level_button.pressed.connect(_on_level_button_pressed.bind(level_number))
        _button_list.add_child(level_button)


func _on_level_button_pressed(level_number: int) -> void:
    MusicPlayer.play_button_click()
    level_selected.emit(level_number)
    queue_free()
