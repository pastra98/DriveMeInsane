class_name Level
extends Node

signal level_completed(level_number: int, points: int, newly_unlocked: Array[String])

@export var level_number: int = 0
@export var points_1_star: int = 0
@export var points_2_stars: int = 0
@export var points_3_stars: int = 0
@export var time_to_complete: int = 0
@export var unlocks_passengers: Array[String] = []

var _level_sound: AudioStreamPlayer
var player: Player
var _is_level_started: bool = false
var _is_level_over: bool = false

var level_timer: Timer
var _available_passengers: Array[Passenger] = []
var _selected_passenger_names: Array[String] = []

@onready var _main = get_parent()
@onready var _point_thresholds: Array[int] = [points_1_star, points_2_stars, points_3_stars]


func _ready() -> void:
    if _main != null and _main.has_method("on_level_completed"):
        level_completed.connect(_main.on_level_completed)

    if level_number <= 0 or time_to_complete <= 0:
        push_warning("Level export properties have not been set in the inspector on %s" % name)

    level_timer = Timer.new()
    level_timer.name = "LevelTimer"
    level_timer.one_shot = true
    level_timer.timeout.connect(_on_time_up)
    add_child(level_timer)

    _level_sound = AudioStreamPlayer.new()
    _level_sound.name = "LevelSound"
    _level_sound.bus = &"SFX"
    add_child(_level_sound)


func _exit_tree() -> void:
    if is_instance_valid(player) and not player.is_inside_tree():
        player.free()
    player = null

    for passenger in _available_passengers:
        if is_instance_valid(passenger) and not passenger.is_inside_tree():
            passenger.free()
    _available_passengers.clear()


# ---------- BEFORE GAME STARTS ----------

func prepare_level(unlocked_passenger_ids: Array[String], preselected_names: Array[String] = []) -> void:
    var stopsigns_scene := load("res://environment/destructibles/Stopsigns.tscn") as PackedScene
    if stopsigns_scene != null:
        add_child(stopsigns_scene.instantiate())

    _is_level_started = false
    _is_level_over = false

    var player_scene := load("res://player/Player.tscn") as PackedScene
    player = player_scene.instantiate() as Player
    player.died.connect(_on_player_died)

    _available_passengers.clear()
    for passenger_id in unlocked_passenger_ids:
        _available_passengers.append(Passenger.new(passenger_id))

    var level_info := {
        "level_number": level_number,
        "time": time_to_complete,
        "1star": points_1_star,
        "2star": points_2_stars,
        "3star": points_3_stars,
        "prev_points": _main.completed_levels[level_number] if _main.completed_levels.has(level_number) else 0,
    }
    GuiManager.show_passenger_picker(_available_passengers, level_info, preselected_names)


func add_passenger_to_player(passenger: Passenger) -> void:
    player.get_node("Car/PassengerManager").add_child(passenger)
    _available_passengers.erase(passenger)


func remove_passenger_from_player(passenger: Passenger, _seat_name: String) -> void:
    player.get_node("Car/PassengerManager").remove_child(passenger)
    if not _available_passengers.has(passenger):
        _available_passengers.append(passenger)


# ---------- GAME STARTS ----------

func start_level() -> void:
    _level_sound.stop()
    _is_level_over = false

    $PlayerPos.add_child(player)

    for passenger in _available_passengers:
        if is_instance_valid(passenger):
            passenger.queue_free()
    _available_passengers.clear()

    var selected_passengers: Array[Passenger] = []
    _selected_passenger_names.clear()
    for passenger in player.passenger_manager.get_passengers():
        passenger.raging_started.connect(player.on_passenger_raging)
        _selected_passenger_names.append(passenger.name)
        selected_passengers.append(passenger)

    GuiManager.show_game_hud(player, level_timer, selected_passengers, points_1_star)

    MusicPlayer.set_music_playing(false)
    level_timer.start(3.0)
    _level_sound.volume_db = 0.0
    _level_sound.stream = load("res://audio/sounds/FX_LevelStart.wav")
    _level_sound.play()


# ---------- GAME OVER ----------

func _on_player_died() -> void:
    finish_level(player.score if is_instance_valid(player) else 0)


func _on_time_up() -> void:
    if _is_level_started:
        finish_level(player.score if is_instance_valid(player) else 0)
    else:
        level_timer.start(time_to_complete)
        GuiManager.mark_countdown_finished()
        player.car.set_driving_enabled(true)
        _is_level_started = true
        MusicPlayer.switch_music("game")
        MusicPlayer.set_music_playing(true)


func finish_level(points: int) -> void:
    if _is_level_over:
        return
    _is_level_over = true

    level_timer.stop()
    MusicPlayer.set_music_playing(false)
    if is_instance_valid(player):
        player.queue_free()
    player = null

    var stars := 0
    for threshold in _point_thresholds:
        if points >= threshold:
            stars += 1

    if stars > 0:
        level_completed.emit(level_number, points, unlocks_passengers)
        _level_sound.volume_db = 0.0
        _level_sound.stream = load("res://audio/sounds/success.wav")
        _level_sound.play()
    else:
        _level_sound.volume_db = -4.0
        _level_sound.stream = load("res://audio/sounds/fail_trombone.wav")
        _level_sound.play()

    GuiManager.show_level_over_gui(level_number, stars, points)

    await _level_sound.finished
    if not is_inside_tree() or not _is_level_over:
        return
    MusicPlayer.switch_music("main")
    MusicPlayer.set_music_playing(true)


func restart_level() -> void:
    _level_sound.stop()
    _is_level_over = false

    var old_stopsigns := get_node_or_null("Stopsigns")
    if old_stopsigns != null:
        remove_child(old_stopsigns)
        old_stopsigns.queue_free()

    prepare_level(_main.unlocked_passengers, _selected_passenger_names)
