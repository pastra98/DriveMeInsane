class_name Level
extends Node

signal level_completed(level_number: int, points: int, newly_unlocked: Array[String])

const DEFAULT_DESTRUCTIBLES_PATH: String = "res://environment/destructibles/Stopsigns.tscn"
const BACKDROP_PADDING_PX: float = 4096.0

static var _cached_grass_backdrop_texture: Texture2D = null

@export var level_number: int = 0
@export var points_1_star: int = 0
@export var points_2_stars: int = 0
@export var points_3_stars: int = 0
@export var time_to_complete: int = 0
@export var unlocks_passengers: Array[String] = []
@export var destructibles_scene: PackedScene

var _level_sound: AudioStreamPlayer
var player: Player
var _is_level_started: bool = false
var _is_level_over: bool = false

var level_timer: Timer
var _available_passengers: Array[Passenger] = []
var _selected_passenger_names: Array[String] = []
var _destructibles_instance: Node
var _tire_marks_container: Node2D

@onready var _main = get_parent()
@onready var _point_thresholds: Array[int] = [points_1_star, points_2_stars, points_3_stars]


func _ready() -> void:
    _ensure_layer_groups()
    Level.ensure_world_backdrop(self)

    if not child_entered_tree.is_connected(_on_child_entered_tree):
        child_entered_tree.connect(_on_child_entered_tree)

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


func _on_child_entered_tree(node: Node) -> void:
    apply_camera_bounds(node)


func apply_camera_bounds(target_player: Node) -> void:
    if not is_instance_valid(target_player):
        return
    var car_node: Node = null
    if "car" in target_player:
        var candidate: Variant = target_player.get("car")
        if candidate is Node and is_instance_valid(candidate):
            car_node = candidate as Node
    if car_node == null:
        car_node = target_player.get_node_or_null("Car")
    if car_node == null:
        return
    var cam := car_node.get_node_or_null("Camera2D") as Camera2D
    if cam == null:
        return
    var structures := get_node_or_null("Structures") as TileMapLayer
    if structures == null:
        return
    var used_rect: Rect2i = structures.get_used_rect()
    if used_rect.size.x <= 0 or used_rect.size.y <= 0:
        return
    var tile_size: Vector2 = Vector2(structures.tile_set.tile_size) if structures.tile_set != null else Vector2(64.0, 64.0)
    var top_left: Vector2 = structures.to_global(Vector2(used_rect.position) * tile_size)
    var bottom_right: Vector2 = structures.to_global(Vector2(used_rect.position + used_rect.size) * tile_size)
    cam.limit_left = roundi(minf(top_left.x, bottom_right.x))
    cam.limit_top = roundi(minf(top_left.y, bottom_right.y))
    cam.limit_right = roundi(maxf(top_left.x, bottom_right.x))
    cam.limit_bottom = roundi(maxf(top_left.y, bottom_right.y))
    cam.limit_smoothed = false
    cam.offset = Vector2.ZERO
    if car_node.has_method("sync_camera_position"):
        car_node.sync_camera_position()


static func _get_grass_backdrop_texture(structures: TileMapLayer) -> Texture2D:
    if _cached_grass_backdrop_texture != null:
        return _cached_grass_backdrop_texture
    if structures == null or structures.tile_set == null or structures.tile_set.get_source_count() == 0:
        return null
    var atlas := structures.tile_set.get_source(0) as TileSetAtlasSource
    if atlas == null or atlas.texture == null:
        return null
    var img := atlas.texture.get_image()
    if img == null or img.is_empty():
        return null
    if img.is_compressed():
        img.decompress()
    var grass_rect := Rect2i(atlas.margins, atlas.texture_region_size)
    if grass_rect.end.x > img.get_width() or grass_rect.end.y > img.get_height():
        return null
    var grass_img := img.get_region(grass_rect)
    if grass_img == null or grass_img.is_empty():
        return null
    grass_img.generate_mipmaps()
    _cached_grass_backdrop_texture = ImageTexture.create_from_image(grass_img)
    return _cached_grass_backdrop_texture


static func ensure_world_backdrop(level_root: Node) -> Sprite2D:
    if level_root == null or not is_instance_valid(level_root):
        return null
    var structures := level_root.get_node_or_null("Structures") as TileMapLayer
    if structures == null:
        structures = level_root.get_node_or_null("Map/Structures") as TileMapLayer
    if structures == null:
        return null
    var used_rect: Rect2i = structures.get_used_rect()
    if used_rect.size.x <= 0 or used_rect.size.y <= 0:
        return null
    var grass_tex := _get_grass_backdrop_texture(structures)
    if grass_tex == null:
        return null
    var backdrop := level_root.get_node_or_null("WorldBackdrop") as Sprite2D
    if backdrop == null:
        backdrop = Sprite2D.new()
        backdrop.name = "WorldBackdrop"
        level_root.add_child(backdrop)
    backdrop.z_as_relative = false
    backdrop.z_index = -10
    backdrop.centered = false
    backdrop.texture = grass_tex
    backdrop.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
    backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    backdrop.region_enabled = true
    var tile_size: Vector2 = Vector2(structures.tile_set.tile_size) if structures.tile_set != null else Vector2(64.0, 64.0)
    var top_left: Vector2 = structures.to_global(Vector2(used_rect.position) * tile_size)
    var bottom_right: Vector2 = structures.to_global(Vector2(used_rect.position + used_rect.size) * tile_size)
    var min_pt := Vector2(minf(top_left.x, bottom_right.x), minf(top_left.y, bottom_right.y))
    var map_size := Vector2(absf(bottom_right.x - top_left.x), absf(bottom_right.y - top_left.y))
    backdrop.global_position = min_pt - Vector2(BACKDROP_PADDING_PX, BACKDROP_PADDING_PX)
    backdrop.region_rect = Rect2(Vector2.ZERO, map_size + Vector2(BACKDROP_PADDING_PX * 2.0, BACKDROP_PADDING_PX * 2.0))
    return backdrop


func _ensure_layer_groups() -> void:
    var structures := get_node_or_null("Structures")
    if structures != null:
        if structures is CanvasItem:
            (structures as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        if not structures.is_in_group("static_env"):
            structures.add_to_group("static_env", true)
        if structures.is_in_group("soft_env"):
            structures.remove_from_group("soft_env")

    var shrubs := get_node_or_null("Shrubs")
    if shrubs != null:
        if shrubs is CanvasItem:
            (shrubs as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        if not shrubs.is_in_group("static_env"):
            shrubs.add_to_group("static_env", true)
        if not shrubs.is_in_group("soft_env"):
            shrubs.add_to_group("soft_env", true)

    var details := get_node_or_null("Details")
    if details != null:
        if details is CanvasItem:
            (details as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        if details is TileMapLayer:
            (details as TileMapLayer).collision_enabled = false
        if details.is_in_group("static_env"):
            details.remove_from_group("static_env")
        if details.is_in_group("soft_env"):
            details.remove_from_group("soft_env")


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
    _ensure_layer_groups()
    _clear_destructibles()

    var scene_to_spawn := destructibles_scene
    if scene_to_spawn == null:
        scene_to_spawn = load(DEFAULT_DESTRUCTIBLES_PATH) as PackedScene
    if scene_to_spawn != null:
        _destructibles_instance = scene_to_spawn.instantiate()
        add_child(_destructibles_instance)

    _is_level_started = false
    _is_level_over = false

    if is_instance_valid(player):
        if player.is_inside_tree():
            remove_child(player)
        player.free()
        player = null

    var player_scene := load("res://player/Player.tscn") as PackedScene
    player = player_scene.instantiate() as Player
    player.died.connect(_on_player_died)

    for passenger in _available_passengers:
        if is_instance_valid(passenger) and not passenger.is_inside_tree():
            passenger.free()
    _available_passengers.clear()
    for passenger_id in unlocked_passenger_ids:
        _available_passengers.append(Passenger.new(passenger_id))

    var prev_points: int = 0
    if _main != null and "completed_levels" in _main and _main.completed_levels.has(level_number):
        prev_points = int(_main.completed_levels[level_number])

    var level_info := {
        "level_number": level_number,
        "time": time_to_complete,
        "1star": points_1_star,
        "2star": points_2_stars,
        "3star": points_3_stars,
        "prev_points": prev_points,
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

    _clear_tire_marks()
    _tire_marks_container = Node2D.new()
    _tire_marks_container.name = "TireMarks"
    _tire_marks_container.z_as_relative = false
    _tire_marks_container.z_index = 0
    add_child(_tire_marks_container)

    if player.get_parent() != self:
        if player.get_parent() != null:
            player.get_parent().remove_child(player)
        add_child(player)
    player.position = Vector2.ZERO
    player.rotation = 0.0

    var spawn_marker := get_node_or_null("PlayerPos") as Node2D
    if spawn_marker != null:
        player.car.global_position = spawn_marker.global_position
        player.car.rotation = spawn_marker.rotation

    player.reset_physics_interpolation()

    apply_camera_bounds(player)
    player.set_tire_marks_container(_tire_marks_container)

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
        player.stop_tire_marks()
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
    level_timer.stop()

    _clear_destructibles()
    _clear_tire_marks()

    if is_instance_valid(player):
        if player.is_inside_tree():
            remove_child(player)
        player.queue_free()
        player = null

    MusicPlayer.ensure_track_playing("main")
    var unlocked: Array[String] = []
    if _main != null and "unlocked_passengers" in _main:
        unlocked.assign(_main.unlocked_passengers)
    prepare_level(unlocked, _selected_passenger_names)


func _clear_destructibles() -> void:
    if is_instance_valid(_destructibles_instance):
        if _destructibles_instance.get_parent() == self:
            remove_child(_destructibles_instance)
        _destructibles_instance.queue_free()
    _destructibles_instance = null

    for fallback_name in ["Stopsigns", "Destructibles"]:
        var old_node := get_node_or_null(fallback_name)
        if old_node != null:
            remove_child(old_node)
            old_node.queue_free()


func _clear_tire_marks() -> void:
    if is_instance_valid(_tire_marks_container):
        if _tire_marks_container.get_parent() == self:
            remove_child(_tire_marks_container)
        _tire_marks_container.queue_free()
    _tire_marks_container = null

    var stray_marks := get_node_or_null("TireMarks")
    if stray_marks != null:
        remove_child(stray_marks)
        stray_marks.queue_free()
