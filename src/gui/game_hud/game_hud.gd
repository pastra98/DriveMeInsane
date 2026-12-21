class_name GameHUD
extends Control

const MIN_NEEDLE_ANGLE: float = deg_to_rad(-85.0)
const MAX_NEEDLE_ANGLE: float = deg_to_rad(85.0)
const MAX_SPEEDOMETER_KPH: float = 80.0
const TIME_FORMAT: String = "[center]%d:%02d"
const WARNING_SECONDS: int = 10

@onready var _needle: TextureRect = $Speedometer/Needle
@onready var _time_label: RichTextLabel = $TimeLabel
@onready var _beep_sound: AudioStreamPlayer = $Beep
@onready var _player_status: MarginContainer = $PlayerStatus
@onready var _passenger_container: VBoxContainer = $PassengerContainer

var _level_timer: Timer
var _player: Player
var _last_displayed_second: int = -1
var _is_countdown_finished: bool = false


func setup(
    player: Player,
    level_timer: Timer,
    passengers: Array[Passenger],
    passing_score: int
) -> void:
    _player = player
    _level_timer = level_timer
    _last_displayed_second = -1
    _is_countdown_finished = false

    _player_status.setup(passing_score)
    player.health_changed.connect(_player_status.update_health)
    player.score_changed.connect(_player_status.update_score)

    var window_scene := load("res://gui/game_hud/passenger_window/PassengerWindow.tscn") as PackedScene
    for passenger in passengers:
        var window := window_scene.instantiate()
        passenger.insanity_changed.connect(window.update_insanity)
        passenger.portrait_changed.connect(window.update_picture)
        _passenger_container.add_child(window)
        window.update_picture(passenger.get_portrait_path("happy"))


func mark_countdown_finished() -> void:
    _is_countdown_finished = true
    _last_displayed_second = -1


func _process(_delta: float) -> void:
    if is_instance_valid(_level_timer):
        var remaining_seconds := ceili(_level_timer.time_left)
        if _is_countdown_finished:
            if remaining_seconds != _last_displayed_second:
                _last_displayed_second = remaining_seconds
                var formatted_time := TIME_FORMAT % [floori(float(remaining_seconds) / 60.0), remaining_seconds % 60]
                if remaining_seconds <= WARNING_SECONDS:
                    formatted_time = "[color=red]" + formatted_time
                    _beep_sound.play()
                _time_label.text = formatted_time
        else:
            _time_label.text = "[center][color=green]%d" % remaining_seconds

    if is_instance_valid(_player) and is_instance_valid(_player.car):
        var speed_ratio := clampf(_player.car.get_speed_kph() / MAX_SPEEDOMETER_KPH, 0.0, 1.0)
        _needle.rotation = lerp_angle(MIN_NEEDLE_ANGLE, MAX_NEEDLE_ANGLE, speed_ratio)
