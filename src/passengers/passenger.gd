class_name Passenger
extends Node2D

signal insanity_changed(new_insanity: float, delta: float, reason: String)
signal raging_started(passenger_name: String, points: int)
signal portrait_changed(texture_path: String)

const INSANITY_THRESHOLDS: Array[float] = [25.0, 50.0, 75.0, 100.0]
const STAGE_PORTRAITS: Array[String] = ["happy", "happy", "unhappy", "angry"]

var passenger_id: String = ""
var insanity: float = 0.0
var rage_points: int = 0
var rage_cooldown_seconds: float = 0.0
var lore: String = ""
var image_path_template: String = ""
var sound_path_template: String = ""

var insanity_stage: int = 0
var is_raging: bool = false
var effects: Array[PassengerEffect] = []

var _rage_timer: Timer
var _sound_player: AudioStreamPlayer
var _bound_car: Car


func _init(id: String = "") -> void:
    _rage_timer = Timer.new()
    _rage_timer.name = "RageTimer"
    _rage_timer.one_shot = true
    _rage_timer.timeout.connect(_on_rage_cooldown_finished)
    add_child(_rage_timer)

    _sound_player = AudioStreamPlayer.new()
    _sound_player.name = "SoundPlayer"
    _sound_player.bus = &"Voices"
    add_child(_sound_player)

    if not id.is_empty():
        passenger_id = id
        name = id
        _load_config(id)


func _enter_tree() -> void:
    var parent := get_parent()
    if parent is PassengerManager:
        var grand_parent := parent.get_parent()
        if grand_parent is Car:
            bind_car(grand_parent as Car)


func bind_car(target_car: Car) -> void:
    _bound_car = target_car
    for effect in effects:
        effect.bind_context(self, _bound_car)


func apply_insanity_change(delta: float, reason: String, is_broadcast: bool = false) -> void:
    if is_broadcast:
        var parent := get_parent()
        if parent is PassengerManager:
            (parent as PassengerManager).broadcast_insanity_change(self, delta, reason)
        return

    if is_raging:
        return

    insanity = clampf(insanity + delta, 0.0, 100.0)
    insanity_changed.emit(insanity, delta, reason)

    var new_stage := _calculate_insanity_stage(insanity)
    var previous_stage := insanity_stage
    insanity_stage = new_stage

    if new_stage > previous_stage and delta > 0.0:
        scream(new_stage)

    if new_stage >= INSANITY_THRESHOLDS.size():
        start_rage()
        return

    if new_stage != previous_stage:
        portrait_changed.emit(get_portrait_path(STAGE_PORTRAITS[new_stage]))


func _calculate_insanity_stage(value: float) -> int:
    var stage := 0
    for threshold in INSANITY_THRESHOLDS:
        if value < threshold:
            break
        stage += 1
    return stage


func _load_config(id: String) -> void:
    var config := ConfigFile.new()
    var config_path := "res://passengers/ressources/%s/%s.cfg" % [id, id]
    var err := config.load(config_path)
    if err != OK:
        push_error("Could not load passenger config '%s' (error code: %d)" % [config_path, err])
        return
    _apply_basic_config(config)
    _apply_effects_config(config)


func _apply_basic_config(config: ConfigFile) -> void:
    insanity = float(config.get_value("Basics", "start_insanity", 0.0))
    name = str(config.get_value("Basics", "name", passenger_id))
    lore = str(config.get_value("Basics", "lore", ""))
    rage_points = int(config.get_value("Basics", "rage_points", 1))
    rage_cooldown_seconds = float(config.get_value("Basics", "rage_cooldown_sec", 3.0))
    var resource_path := str(config.get_value("Basics", "ressource_path", ""))
    var lower_name := name.to_lower()
    image_path_template = resource_path + lower_name + "_%s.png"
    sound_path_template = resource_path + lower_name + "_scream_%s.wav"
    insanity_stage = _calculate_insanity_stage(insanity)


func _apply_effects_config(config: ConfigFile) -> void:
    for section in config.get_sections():
        var effect: PassengerEffect = null
        match section:
            "TooCloseSensibility":
                effect = TooCloseEffect.new(
                    float(config.get_value(section, "too_fast")),
                    float(config.get_value(section, "coll_size_mult")),
                    float(config.get_value(section, "insanity_effect")),
                    float(config.get_value(section, "cooldown"))
                )
            "TooFastSensibility":
                effect = TooFastEffect.new(
                    float(config.get_value(section, "too_fast")),
                    float(config.get_value(section, "insanity_effect"))
                )
            "TooSlowSensibility":
                effect = TooSlowEffect.new(
                    float(config.get_value(section, "too_slow")),
                    float(config.get_value(section, "insanity_effect"))
                )
            "AutomaticEffect":
                effect = AutomaticEffect.new(
                    str(config.get_value(section, "message")),
                    bool(config.get_value(section, "is_broadcasting")),
                    float(config.get_value(section, "insanity_effect")),
                    float(config.get_value(section, "cooldown"))
                )
            "RelaxationFart":
                effect = RelaxationFartEffect.new(
                    float(config.get_value(section, "insanity_effect")),
                    float(config.get_value(section, "cooldown"))
                )
            "DriftHater":
                effect = DriftHaterEffect.new(
                    float(config.get_value(section, "insanity_effect"))
                )
            "AllGasNoBrakes":
                effect = ThrottleLockEffect.new(
                    float(config.get_value(section, "insanity_required"))
                )
            "InsanityScream":
                effect = InsanityScreamEffect.new(
                    float(config.get_value(section, "insanity_effect"))
                )
            "HatesRed":
                effect = HatesRedEffect.new(
                    float(config.get_value(section, "insanity_effect")),
                    float(config.get_value(section, "cooldown"))
                )
        if effect != null:
            effect.insanity_triggered.connect(apply_insanity_change)
            add_child(effect)
            effects.append(effect)


func get_portrait_path(mood: String = "happy") -> String:
    return image_path_template % [mood]


func get_effects_description() -> String:
    var text := "+%d rage points\n\n" % rage_points
    for effect in effects:
        text += "- " + effect.get_description() + "\n"
    return text


func start_rage() -> void:
    is_raging = true
    raging_started.emit(name, rage_points)
    _rage_timer.start(rage_cooldown_seconds)


func play_sound(stream: AudioStream) -> void:
    if stream == null:
        return
    _sound_player.stream = stream
    _sound_player.play()


func scream(stage: int) -> void:
    var stream := load(sound_path_template % [stage]) as AudioStream
    play_sound(stream)


func _on_rage_cooldown_finished() -> void:
    is_raging = false
    insanity = 0.0
    insanity_stage = 0
    insanity_changed.emit(0.0, -100.0, "Ok, drive careful now")
    portrait_changed.emit(get_portrait_path("happy"))
