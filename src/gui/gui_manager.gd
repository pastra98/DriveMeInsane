extends CanvasLayer

@onready var _main = get_node("/root/Main")
@onready var _known_unlocked_count: int = _main.unlocked_passengers.size()

var _active_hud: GameHUD


# ---------- MAIN MENU ----------

func show_main_menu() -> void:
    clear_gui()
    var main_menu := (load("res://gui/main_menu/MainMenu.tscn") as PackedScene).instantiate()
    main_menu.get_node("LevelPicker").level_selected.connect(_main.load_level)
    add_child(main_menu)


# ---------- BEFORE LEVEL ----------

func show_passenger_picker(
    available_passengers: Array[Passenger],
    level_info: Dictionary,
    preselected_names: Array[String] = []
) -> void:
    clear_gui()
    var before_level := (load("res://gui/before_level/BeforeLevel.tscn") as PackedScene).instantiate()
    add_child(before_level)

    var picker := before_level.get_node("PassengerPicker")
    picker.level_started.connect(_main.current_level.start_level)
    picker.setup(available_passengers, _main.current_level, preselected_names)

    before_level.get_node("LevelInfo").setup(level_info)

    if not _main.is_tutorial_completed:
        var tutorial := before_level.get_node("PickerTutorial") as AcceptDialog
        UiEffects.setup_accept_dialog(tutorial)
        tutorial.visibility_changed.connect(func() -> void:
            if not tutorial.visible and is_instance_valid(picker):
                picker.focus_default_control()
        )
        tutorial.popup_centered()


# ---------- UI WHILE DRIVING IN LEVEL ----------

func show_game_hud(
    player: Player,
    level_timer: Timer,
    passengers: Array[Passenger],
    passing_score: int
) -> void:
    clear_gui()
    _active_hud = (load("res://gui/game_hud/GameHUD.tscn") as PackedScene).instantiate() as GameHUD
    add_child(_active_hud)
    _active_hud.setup(player, level_timer, passengers, passing_score)

    if not _main.is_tutorial_completed:
        var tutorial := _active_hud.get_node("BeforeStartTutorial") as AcceptDialog
        UiEffects.setup_accept_dialog(tutorial)
        tutorial.popup_centered()
        get_tree().paused = true
        while is_inside_tree() and is_instance_valid(tutorial) and tutorial.visible:
            await tutorial.visibility_changed
        if is_inside_tree():
            get_tree().paused = false


func mark_countdown_finished() -> void:
    if is_instance_valid(_active_hud):
        _active_hud.mark_countdown_finished()


# ---------- LEVEL OVER GUI ----------

func show_level_over_gui(level_number: int, stars: int, points: int) -> void:
    clear_gui()

    if _known_unlocked_count < _main.unlocked_passengers.size():
        var newly_unlocked: Array = _main.unlocked_passengers.slice(_known_unlocked_count)
        var unlocks_screen := (load("res://gui/game_over/passenger_unlocks/PassengerUnlocks.tscn") as PackedScene).instantiate()
        unlocks_screen.show_passengers(newly_unlocked)
        add_child(unlocks_screen)
        _known_unlocked_count = _main.unlocked_passengers.size()

        await unlocks_screen.closed
        if not is_inside_tree():
            return
        if is_instance_valid(unlocks_screen):
            remove_child(unlocks_screen)
            unlocks_screen.queue_free()

    var game_over_screen := (load("res://gui/game_over/GameOver.tscn") as PackedScene).instantiate()
    game_over_screen.setup(level_number, stars, _main.completed_levels.has(level_number), points)
    add_child(game_over_screen)


# ---------- UTILITIES ----------

func clear_gui() -> void:
    _active_hud = null
    for child in get_children():
        remove_child(child)
        child.queue_free()
