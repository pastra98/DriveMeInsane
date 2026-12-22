extends Node2D

const LEVELS_DIR: String = "res://environment/levels"
const LEVEL_SCENE_PATH_FORMAT: String = "res://environment/levels/Level%d.tscn"
const MENU_BACKGROUND_SCENE: String = "res://environment/menu_background/MenuBackground.tscn"

var current_level: Level
var unlocked_passengers: Array[String] = ["bob"]
var completed_levels: Dictionary = {}
var total_levels: int = 0
var is_tutorial_completed: bool = false


func _ready() -> void:
    total_levels = get_available_level_numbers().size()
    return_to_main_menu()


func get_available_level_numbers() -> Array[int]:
    var level_numbers: Array[int] = []
    var dir := DirAccess.open(LEVELS_DIR)
    if dir == null:
        push_error("Could not open levels directory: %s" % LEVELS_DIR)
        return level_numbers

    dir.list_dir_begin()
    var file_name := dir.get_next()
    while file_name != "":
        if not dir.current_is_dir():
            var clean_name := file_name.trim_suffix(".remap")
            if clean_name.begins_with("Level") and clean_name.ends_with(".tscn"):
                var number_text := clean_name.trim_prefix("Level").trim_suffix(".tscn")
                if number_text.is_valid_int():
                    var level_num := number_text.to_int()
                    if not level_numbers.has(level_num):
                        level_numbers.append(level_num)
        file_name = dir.get_next()
    dir.list_dir_end()

    level_numbers.sort()
    return level_numbers


func return_to_main_menu() -> void:
    if is_inside_tree():
        get_tree().paused = false
    MusicPlayer.set_paused_ducking(false)
    MusicPlayer.ensure_track_playing("main")
    _clear_world_children()
    current_level = null
    var background_scene := load(MENU_BACKGROUND_SCENE) as PackedScene
    if background_scene != null:
        add_child(background_scene.instantiate())
    GuiManager.show_main_menu()


func load_level(level_number: int) -> void:
    if is_inside_tree():
        get_tree().paused = false
    MusicPlayer.set_paused_ducking(false)
    MusicPlayer.ensure_track_playing("main")
    _clear_world_children()
    var level_path := LEVEL_SCENE_PATH_FORMAT % level_number
    var level_scene := load(level_path) as PackedScene
    if level_scene == null:
        push_error("Could not load level scene: %s" % level_path)
        return
    current_level = level_scene.instantiate() as Level
    add_child(current_level)
    current_level.prepare_level(unlocked_passengers)


func on_level_completed(level_number: int, points: int, newly_unlocked: Array[String]) -> void:
    if completed_levels.has(level_number):
        if points > completed_levels[level_number]:
            completed_levels[level_number] = points
    else:
        completed_levels[level_number] = points

    for passenger_id in newly_unlocked:
        if not unlocked_passengers.has(passenger_id):
            unlocked_passengers.append(passenger_id)


func _clear_world_children() -> void:
    for child in get_children():
        remove_child(child)
        child.queue_free()
