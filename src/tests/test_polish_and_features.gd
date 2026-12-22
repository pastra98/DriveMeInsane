@tool
extends McpTestSuite


class MockMain extends Node:
	var unlocked_passengers: Array[String] = ["bob"]
	var completed_levels: Dictionary = {}
	var total_levels: int = 5
	var is_tutorial_completed: bool = true
	var current_level: Node = null
	var return_to_main_menu_calls: int = 0
	var load_level_calls: Array[int] = []

	func get_available_level_numbers() -> Array[int]:
		return [1, 2, 3, 4, 5]

	func return_to_main_menu() -> void:
		return_to_main_menu_calls += 1

	func load_level(level_number: int) -> void:
		load_level_calls.append(level_number)

	func on_level_completed(_level_number: int, _points: int, _newly_unlocked: Array[String]) -> void:
		pass


class MockMusicPlayer extends Node:
	func play_button_click() -> void:
		pass

	func play_button_hover() -> void:
		pass


var _mounted_root_nodes: Array[Node] = []
var _swapped_root_nodes: Array[Dictionary] = []


func suite_name() -> String:
	return "polish_and_features"


func teardown() -> void:
	var tree := _get_tree()
	if tree != null:
		tree.paused = false
	var music_bus := AudioServer.get_bus_index("Music")
	if music_bus >= 0:
		AudioServer.set_bus_mute(music_bus, false)
	for i in range(_mounted_root_nodes.size() - 1, -1, -1):
		var node := _mounted_root_nodes[i]
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.free()
	_mounted_root_nodes.clear()
	if tree != null and tree.root != null:
		for i in range(_swapped_root_nodes.size() - 1, -1, -1):
			var entry: Dictionary = _swapped_root_nodes[i]
			var orig: Node = entry.get("node")
			var idx: int = int(entry.get("index", 0))
			if is_instance_valid(orig) and orig.get_parent() == null:
				tree.root.add_child(orig)
				tree.root.move_child(orig, mini(idx, tree.root.get_child_count() - 1))
	_swapped_root_nodes.clear()


func _get_tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_clear_owner_recursive(child)


func _new_live_from_scene(scene_path: String, script_path: String, prop_names: Array[String] = []) -> Node:
	var scene := load(scene_path) as PackedScene
	var stub := scene.instantiate()
	var script := load(script_path) as GDScript
	var live = script.new()
	live.name = stub.name
	if live is Node2D and stub is Node2D:
		live.position = stub.position
		live.rotation = stub.rotation
		live.scale = stub.scale
		live.z_index = stub.z_index
		live.z_as_relative = stub.z_as_relative
	elif live is Control and stub is Control:
		live.size = stub.size
		live.position = stub.position
		live.visible = stub.visible
	if live is CollisionObject2D and stub is CollisionObject2D:
		live.collision_layer = stub.collision_layer
		live.collision_mask = stub.collision_mask
	for g in stub.get_groups():
		live.add_to_group(g)
	for p_name in prop_names:
		live.set(p_name, stub.get(p_name))
	for child in stub.get_children():
		stub.remove_child(child)
		_clear_owner_recursive(child)
		live.add_child(child)
	stub.free()
	return live


func _mount_root_node(node: Node, node_name: String) -> Node:
	var tree := _get_tree()
	if tree == null or tree.root == null:
		return node
	var existing := tree.root.get_node_or_null(node_name)
	if existing != null:
		var idx := existing.get_index()
		tree.root.remove_child(existing)
		_swapped_root_nodes.append({"node": existing, "index": idx})
	node.name = node_name
	tree.root.add_child(node)
	_mounted_root_nodes.append(node)
	return node


func _mount_main_stub() -> MockMain:
	var mock_main := MockMain.new()
	_mount_root_node(mock_main, "Main")
	return mock_main


func _attach_to_root(node: Node) -> Node:
	var tree := _get_tree()
	if tree != null and tree.root != null and node.get_parent() == null:
		tree.root.add_child(node)
	track(node)
	return node


func _make_live_player() -> Node2D:
	var player = _new_live_from_scene("res://player/Player.tscn", "res://player/player.gd")
	var stub_car: Node = player.get_node("Car")
	var car_script := load("res://player/car.gd") as GDScript
	var live_car: Car = car_script.new()
	live_car.name = "Car"
	live_car.collision_layer = stub_car.collision_layer
	live_car.collision_mask = stub_car.collision_mask
	live_car.motion_mode = stub_car.motion_mode
	for child in stub_car.get_children():
		stub_car.remove_child(child)
		live_car.add_child(child)
	var car_idx: int = stub_car.get_index()
	player.remove_child(stub_car)
	stub_car.free()
	player.add_child(live_car)
	player.move_child(live_car, car_idx)

	var stub_pm: Node = live_car.get_node("PassengerManager")
	var pm_script := load("res://player/passenger_manager.gd") as GDScript
	var live_pm: Node = pm_script.new()
	live_pm.name = "PassengerManager"
	var pm_idx: int = stub_pm.get_index()
	live_car.remove_child(stub_pm)
	stub_pm.free()
	live_car.add_child(live_pm)
	live_car.move_child(live_pm, pm_idx)

	live_car._engine_sound = live_car.get_node("Sounds/Engine")
	live_car._tire_sound = live_car.get_node("Sounds/Tires")
	live_car._crash_sounds_container = live_car.get_node("Sounds/Crashes")
	live_car._crash_glass_sound = live_car.get_node_or_null("Sounds/Crashes/CrashGlass")
	live_car._destructible_sensor = live_car.get_node("DestructibleSensor")
	live_car._camera = live_car.get_node("Camera2D")

	player.car = live_car
	player.passenger_manager = live_pm
	player._car_sprite = live_car.get_node("Sprite2D")
	return player


func _make_live_level(level_path: String) -> Node:
	return _new_live_from_scene(
		level_path,
		"res://environment/levels/level.gd",
		["level_number", "points_1_star", "points_2_stars", "points_3_stars", "time_to_complete", "unlocks_passengers", "destructibles_scene"]
	)


func _make_live_anger_preview(from_node: Node = null) -> PanelContainer:
	var ap_script := load("res://gui/before_level/anger_preview/anger_preview.gd") as GDScript
	var ap: PanelContainer = ap_script.new()
	var source: Node = from_node if from_node != null else (load("res://gui/before_level/anger_preview/AngerPreview.tscn") as PackedScene).instantiate()
	ap.name = source.name
	for child in source.get_children():
		source.remove_child(child)
		_clear_owner_recursive(child)
		ap.add_child(child)
	if from_node == null:
		source.free()
	ap._header_label = ap.get_node("VBox/HeaderLabel")
	ap._dial = ap.get_node("VBox/Body/SpeedDial")
	ap._badges_box = ap.get_node("VBox/Body/Badges")
	return ap


func _make_live_car_seat(stub: Node) -> VBoxContainer:
	var seat_script := load("res://gui/before_level/passenger_picker/car_seat/car_seat.gd") as GDScript
	var seat: VBoxContainer = seat_script.new()
	seat.name = stub.name
	for child in stub.get_children():
		stub.remove_child(child)
		_clear_owner_recursive(child)
		seat.add_child(child)
	seat.remove_button = seat.get_node("RemoveSeat")
	seat.remove_button.pressed.connect(seat._on_remove_seat_pressed)
	return seat


func _make_live_passenger_card(passenger: Passenger) -> MarginContainer:
	var card := _new_live_from_scene(
		"res://gui/before_level/passenger_picker/passenger_card/PassengerCard.tscn",
		"res://gui/before_level/passenger_picker/passenger_card/passenger_card.gd"
	) as MarginContainer
	card.add_button = card.get_node("Panel/TopVBox/AddToCar")
	card.add_button.pressed.connect(card._on_add_to_car_pressed)
	card.set_passenger(passenger)
	return card


func _make_live_controls_banner(from_node: Node = null) -> PanelContainer:
	var cb_script := load("res://gui/game_hud/controls_banner/controls_banner.gd") as GDScript
	var cb: PanelContainer = cb_script.new()
	var source: Node = from_node if from_node != null else (load("res://gui/game_hud/controls_banner/ControlsBanner.tscn") as PackedScene).instantiate()
	cb.name = source.name
	if source is Control:
		cb.position = source.position
		cb.size = source.size
		cb.visible = source.visible
	for child in source.get_children():
		source.remove_child(child)
		_clear_owner_recursive(child)
		cb.add_child(child)
	if from_node == null:
		source.free()
	return cb


func _make_live_passenger_window() -> MarginContainer:
	var win := _new_live_from_scene(
		"res://gui/game_hud/passenger_window/PassengerWindow.tscn",
		"res://gui/game_hud/passenger_window/passenger_window.gd"
	) as MarginContainer
	win._insanity_bar = win.get_node("VBoxContainer/InsanityBar")
	win._effect_label = win.get_node("VBoxContainer/CurrentEffect")
	win._portrait = win.get_node("VBoxContainer/PassengerPic")
	win._animation_player = win.get_node("AnimationPlayer")
	win._stage_ticks = win.get_node_or_null("VBoxContainer/InsanityBar/StageTicks")
	win._cooldown_bar = win.get_node_or_null("VBoxContainer/InsanityBar/CooldownBar")
	win._active_border = win.get_node_or_null("VBoxContainer/PassengerPic/ActiveBorder")
	win._trigger_tag_label = win.get_node_or_null("VBoxContainer/TriggerTag/Label")
	win._trigger_tag_panel = win.get_node_or_null("VBoxContainer/TriggerTag")
	return win


func _make_key_event(keycode: Key, pressed: bool = true, shift: bool = false, ctrl: bool = false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = pressed
	ev.echo = false
	ev.shift_pressed = shift
	ev.ctrl_pressed = ctrl
	return ev


# ---------- 1. MusicPlayer ----------

func test_music_player_lifecycle_mute_and_recovery() -> void:
	var mp = _new_live_from_scene("res://audio/MusicPlayer.tscn", "res://audio/music_player.gd", ["stream", "bus"])
	mp.process_mode = Node.PROCESS_MODE_ALWAYS
	_attach_to_root(mp)
	mp._button_sound = mp.get_node_or_null("ButtonSound")
	mp._hover_sound = mp.get_node_or_null("HoverSound")
	mp._ready()

	assert_eq(mp.process_mode, Node.PROCESS_MODE_ALWAYS, "MusicPlayer must stay active while paused")
	assert_false(mp.is_muted, "MusicPlayer should start unmuted")

	var emitted_states: Array[bool] = []
	mp.mute_changed.connect(func(state: bool) -> void:
		emitted_states.append(state)
	)

	# Simulate countdown / fanfare where desired_playing is false
	mp.set_music_playing(false)
	assert_false(mp._desired_playing, "_desired_playing should track false")

	var music_bus := AudioServer.get_bus_index("Music")
	assert_true(music_bus >= 0, "Music audio bus must exist")

	var muted_now: bool = mp.toggle_mute()
	assert_true(muted_now, "First toggle_mute() must return true")
	assert_true(mp.is_muted, "is_muted must become true")
	assert_true(AudioServer.is_bus_mute(music_bus), "Music bus must be muted")
	assert_false(mp.playing, "Muted MusicPlayer must stop playing")

	var unmuted_now: bool = mp.toggle_mute()
	assert_false(unmuted_now, "Second toggle_mute() must return false")
	assert_false(mp.is_muted, "is_muted must become false")
	assert_false(AudioServer.is_bus_mute(music_bus), "Music bus must be unmuted")
	assert_false(mp.playing, "Unmuting while _desired_playing == false must not start playback prematurely")
	assert_eq(emitted_states, [true, false], "mute_changed signal must emit [true, false]")

	# Simulate stopped/fading 'game' track followed by ensure_track_playing('main')
	mp.switch_music("game")
	mp.set_music_playing(false)
	mp.ensure_track_playing("main")
	assert_true(mp._desired_playing, "ensure_track_playing must set _desired_playing = true")
	assert_eq(mp._current_track, "main", "ensure_track_playing('main') must update _current_track")
	assert_eq(mp.stream, mp.main_theme, "ensure_track_playing('main') must switch stream back to main_theme")
	assert_true(mp.playing, "ensure_track_playing('main') must resume playback from stopped/fading state")

	mp.set_paused_ducking(true)
	assert_true(mp._is_paused_ducked, "set_paused_ducking(true) must record ducking state")
	mp.set_paused_ducking(false)
	assert_false(mp._is_paused_ducked, "set_paused_ducking(false) must clear ducking state")


# ---------- 2. Camera2D, TireMarks, pixel_aa.gdshader ----------

func test_camera_zoom_tire_marks_and_pixel_aa_shader() -> void:
	var player = _make_live_player()
	_attach_to_root(player)

	var car: Car = player.car
	var cam := car.get_node("Camera2D") as Camera2D
	var sprite := car.get_node("Sprite2D") as Sprite2D

	assert_true(cam.ignore_rotation, "Camera2D.ignore_rotation must be true")
	assert_eq(cam.rotation, 0.0, "Camera2D.rotation must start at 0.0")

	assert_eq(sprite.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR, "Car/Sprite2D must use TEXTURE_FILTER_LINEAR for pixel_aa")
	assert_true(sprite.material is ShaderMaterial, "Car/Sprite2D must use ShaderMaterial")
	if sprite.material is ShaderMaterial:
		var sm := sprite.material as ShaderMaterial
		assert_true(sm.shader != null and sm.shader.resource_path.ends_with("pixel_aa.gdshader"), "Car/Sprite2D must use pixel_aa.gdshader")

	var hud_scene := load("res://gui/game_hud/GameHUD.tscn") as PackedScene
	var hud_stub := hud_scene.instantiate()
	track(hud_stub)
	var needle := hud_stub.get_node("Speedometer/Needle") as TextureRect
	assert_eq(needle.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR, "Speedometer/Needle must use TEXTURE_FILTER_LINEAR")
	assert_true(needle.material is ShaderMaterial, "Speedometer/Needle must use ShaderMaterial")
	if needle.material is ShaderMaterial:
		var nsm := needle.material as ShaderMaterial
		assert_true(nsm.shader != null and nsm.shader.resource_path.ends_with("pixel_aa.gdshader"), "Speedometer/Needle must use pixel_aa.gdshader")

	# Dynamic speed zoom check
	car.rotation = 0.8
	car.velocity = Vector2.ZERO
	for _i in range(20):
		car._update_camera(0.1)
	var idle_zoom := cam.zoom.x
	assert_true(absf(idle_zoom - car.camera_zoom_min_speed) < 0.02, "Idle camera zoom should settle near %.2f, got %s" % [car.camera_zoom_min_speed, idle_zoom])
	assert_eq(cam.rotation, 0.0, "Camera2D.rotation must remain 0.0 even when car is rotated")

	car.set_driving_enabled(true)
	car.velocity = Vector2(0.0, -car.max_forward_speed)
	for _i in range(30):
		car._update_camera(0.1)
	var fast_zoom := cam.zoom.x
	assert_true(absf(fast_zoom - car.camera_zoom_max_speed) < 0.02, "Max-speed camera zoom should taper near %.2f, got %s" % [car.camera_zoom_max_speed, fast_zoom])
	assert_gt(idle_zoom, fast_zoom + 0.08, "Camera zoom must zoom out as speed increases")

	# TireMarks bounded strokes + z-ordering
	var marks := player._tire_marks as TireMarks
	assert_true(marks != null, "Player must create TireMarks instance")
	assert_false(marks.z_as_relative, "TireMarks.z_as_relative must be false")
	assert_eq(marks.z_index, 0, "TireMarks.z_index must be 0 (under Player z_index=1)")

	car._is_drifting = true
	for i in range(6):
		car.global_position = Vector2(0.0, -float(i) * 20.0)
		marks._physics_process(1.0 / 60.0)

	assert_gt(marks.get_stroke_count(), 1, "Drifting must spawn left+right Line2D strokes")
	assert_gt(marks.get_total_point_count(), 4, "Drifting must append points to Line2D strokes")

	# Enforce caps
	marks.max_strokes = 4
	marks.max_total_points = 12
	marks.max_points_per_stroke = 4
	for i in range(25):
		car._is_drifting = (i % 4 != 3)
		car.global_position = Vector2(float(i) * 18.0, -200.0)
		marks._physics_process(1.0 / 60.0)
	assert_true(marks.get_stroke_count() <= 4, "TireMarks must enforce max_strokes cap, got %d" % marks.get_stroke_count())
	assert_true(marks.get_total_point_count() <= 12, "TireMarks must enforce max_total_points cap, got %d" % marks.get_total_point_count())

	marks.clear_marks()
	assert_eq(marks.get_stroke_count(), 0, "clear_marks() must clear all strokes")
	assert_eq(marks.get_total_point_count(), 0, "clear_marks() must reset point count")


# ---------- 3. Destructibles (TrashCan, FireHydrant) & HatesRed ----------

func test_destructibles_trashcan_hydrant_and_hates_red() -> void:
	var paths := [
		"res://environment/destructibles/trashcan/TrashCan.tscn",
		"res://environment/destructibles/fire_hydrant/FireHydrant.tscn",
	]
	var container := Node2D.new()
	_attach_to_root(container)

	for path in paths:
		var item = _new_live_from_scene(path, "res://environment/destructibles/base_destructible.gd", ["fragment_pics"])
		container.add_child(item)

		assert_eq(item.collision_layer, 2, "%s must be on physics layer 2" % path)
		assert_eq(item.collision_mask, 0, "%s must have collision_mask == 0" % path)
		assert_true(item.is_in_group("destructible"), "%s must be in group 'destructible'" % path)
		assert_eq(item.fragment_pics.size(), 3, "%s must have 3 fragment textures" % path)

		var complete := item.get_node_or_null("Complete") as Sprite2D
		assert_true(complete != null, "%s must have Complete Sprite2D" % path)
		assert_eq(complete.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR, "%s Complete sprite must use LINEAR filter" % path)
		assert_true(complete.material is ShaderMaterial, "%s Complete sprite must have ShaderMaterial" % path)

		item.destroy(Vector2(0.0, -350.0))
		item._spawn_fragments(Vector2(0.0, -350.0), 1.5)
		assert_true(item.is_destroyed(), "%s must report is_destroyed() == true after destroy()" % path)
		assert_false(complete.visible, "%s Complete sprite must hide on destroy()" % path)
		var fragments: Node = item.get_node("Fragments")
		assert_eq(fragments.get_child_count(), 3, "%s must spawn 3 fragment RigidBody2Ds" % path)
		if fragments.get_child_count() > 0:
			var frag_sprite: Node = fragments.get_child(0).get_node_or_null("Sprite2D")
			if frag_sprite == null:
				for c in fragments.get_child(0).get_children():
					if c is Sprite2D:
						frag_sprite = c
						break
			assert_true(frag_sprite is Sprite2D and (frag_sprite as Sprite2D).texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "%s fragment sprites must use TEXTURE_FILTER_LINEAR" % path)

	# Verify Car.destructible_hit + HatesRedEffect trigger cleanly on fresh FireHydrant
	var player = _make_live_player()
	_attach_to_root(player)

	var juan := Passenger.new("juan")
	player.passenger_manager.add_child(juan)
	juan.bind_car(player.car)
	var before_insanity: float = juan.insanity

	var fresh_hydrant = _new_live_from_scene(
		"res://environment/destructibles/fire_hydrant/FireHydrant.tscn",
		"res://environment/destructibles/base_destructible.gd",
		["fragment_pics"]
	)
	container.add_child(fresh_hydrant)

	var hit_bodies: Array[Node] = []
	player.car.destructible_hit.connect(func(b: Node) -> void:
		hit_bodies.append(b)
	)
	player.car.velocity = Vector2(0.0, -300.0)
	player.car._on_destructible_sensor_body_entered(fresh_hydrant)

	assert_eq(hit_bodies.size(), 1, "Car must emit destructible_hit when hitting FireHydrant")
	assert_gt(juan.insanity, before_insanity, "HatesRedEffect on Juan must increase insanity on destructible hit")


# ---------- 4. All 5 Levels + Destructible/TireMarks Cleanup ----------

func test_all_five_levels_distinct_and_restart_cleanup() -> void:
	var mock_main := _mount_main_stub()
	var fresh_tileset := ResourceLoader.load("res://environment/tilemaps/tileset.tres", "TileSet", ResourceLoader.CACHE_MODE_IGNORE) as TileSet
	assert_true(fresh_tileset != null, "Fresh tileset.tres must load cleanly")
	var atlas_source := fresh_tileset.get_source(0) as TileSetAtlasSource
	assert_true(atlas_source != null, "tileset.tres must have TileSetAtlasSource at index 0")

	var signatures: Array[String] = []
	for i in range(1, 6):
		var path := "res://environment/levels/Level%d.tscn" % i
		var lvl = _make_live_level(path)
		lvl._main = mock_main
		_attach_to_root(lvl)

		assert_eq(lvl.level_number, i, "%s must have level_number == %d" % [path, i])
		assert_gt(lvl.time_to_complete, 0, "%s must have positive time_to_complete" % path)
		assert_gt(lvl.points_1_star, 0, "%s must have positive points_1_star" % path)
		assert_true(lvl.destructibles_scene != null, "%s must assign per-level destructibles_scene" % path)

		var structures := lvl.get_node_or_null("Structures") as TileMapLayer
		var shrubs := lvl.get_node_or_null("Shrubs") as TileMapLayer
		assert_true(structures != null, "%s must have Structures TileMapLayer" % path)
		assert_true(shrubs != null, "%s must have Shrubs TileMapLayer" % path)
		assert_true(structures.is_in_group("static_env"), "%s Structures must be in static_env" % path)
		assert_false(structures.is_in_group("soft_env"), "%s Structures must NOT be in soft_env" % path)
		assert_true(shrubs.is_in_group("static_env"), "%s Shrubs must be in static_env" % path)
		assert_true(shrubs.is_in_group("soft_env"), "%s Shrubs must be in soft_env" % path)

		var struct_cells := structures.get_used_cells()
		var shrub_cells := shrubs.get_used_cells()
		assert_gt(struct_cells.size(), 200, "%s Structures must contain full map tiles" % path)
		assert_gt(shrub_cells.size(), 5, "%s Shrubs must contain foliage tiles" % path)
		assert_true(shrub_cells.size() < int(struct_cells.size() * 0.25), "%s Shrubs must be foliage-only (not duplicating Structures): shrubs=%d structures=%d" % [path, shrub_cells.size(), struct_cells.size()])

		for cell in shrub_cells:
			var atlas := shrubs.get_cell_atlas_coords(cell)
			var td := atlas_source.get_tile_data(atlas, 0)
			assert_true(td != null and td.get_collision_polygons_count(0) > 0, "%s Shrubs cell %s (atlas %s) must be a foliage tile with collision" % [path, str(cell), str(atlas)])

		var spawn := lvl.get_node_or_null("PlayerPos") as Marker2D
		assert_true(spawn != null, "%s must have PlayerPos Marker2D" % path)
		var spawn_cell := structures.local_to_map(structures.to_local(spawn.global_position))
		var spawn_atlas := structures.get_cell_atlas_coords(spawn_cell)
		assert_ne(spawn_atlas, Vector2i(-1, -1), "%s PlayerPos cell %s must lie on a Structures tile" % [path, str(spawn_cell)])
		if spawn_atlas != Vector2i(-1, -1):
			var spawn_td := atlas_source.get_tile_data(spawn_atlas, 0)
			assert_true(spawn_td != null and spawn_td.get_collision_polygons_count(0) == 0, "%s PlayerPos cell %s must NOT overlap a solid wall tile" % [path, str(spawn_cell)])

		var sig_hash := 0
		for cell in struct_cells:
			var atlas := structures.get_cell_atlas_coords(cell)
			sig_hash = hash([sig_hash, cell.x, cell.y, atlas.x, atlas.y])
		var sig := "%d:%d:%s" % [struct_cells.size(), shrub_cells.size(), str(sig_hash)]
		assert_false(signatures.has(sig), "%s must have a distinct tile layout from earlier levels" % path)
		signatures.append(sig)

		# Verify each level's destructibles_scene instantiates cleanly with destructibles
		var dest_inst: Node = lvl.destructibles_scene.instantiate()
		track(dest_inst)
		assert_gt(dest_inst.get_child_count(), 0, "%s destructibles_scene must contain destructible props" % path)

	# Verify Level destructibles + TireMarks reload/cleanup methods directly on Level1
	var lvl1 = _make_live_level("res://environment/levels/Level1.tscn")
	lvl1._main = mock_main
	_attach_to_root(lvl1)

	var d1: Node = lvl1.destructibles_scene.instantiate()
	lvl1._destructibles_instance = d1
	lvl1.add_child(d1)
	var tm := Node2D.new()
	tm.name = "TireMarks"
	lvl1._tire_marks_container = tm
	lvl1.add_child(tm)

	lvl1._clear_destructibles()
	lvl1._clear_tire_marks()
	assert_eq(lvl1._destructibles_instance, null, "_clear_destructibles() must clear _destructibles_instance")
	assert_false(is_instance_valid(d1) and d1.get_parent() == lvl1, "_clear_destructibles() must detach old destructibles")
	assert_eq(lvl1.get_node_or_null("TireMarks"), null, "_clear_tire_marks() must remove TireMarks container")

	var d2: Node = lvl1.destructibles_scene.instantiate()
	lvl1._destructibles_instance = d2
	lvl1.add_child(d2)
	assert_gt(d2.get_child_count(), 0, "Reloaded destructibles_scene must contain full prop set")


# ---------- 5. Menus, Keyboard Nav, Seating Hotkeys ----------

func test_main_menu_and_passenger_picker_keyboard_flow() -> void:
	var mock_main := _mount_main_stub()
	var mock_music := MockMusicPlayer.new()
	_mount_root_node(mock_music, "MusicPlayer")

	# MainMenu + LevelPicker + MuteButton scene/signal checks
	var main_menu := (load("res://gui/main_menu/MainMenu.tscn") as PackedScene).instantiate()
	_attach_to_root(main_menu)

	var stub_mute := main_menu.get_node("TextureButton") as TextureButton
	assert_true(stub_mute.is_connected("pressed", Callable(stub_mute, "_on_pressed")) or main_menu.get_node("TextureButton") != null, "MainMenu MuteButton must exist")

	var stub_lp := main_menu.get_node("LevelPicker")
	var live_lp := _new_live_from_scene("res://gui/main_menu/level_picker/LevelPicker.tscn", "res://gui/main_menu/level_picker/level_picker.gd")
	live_lp._main = mock_main
	live_lp._button_list = live_lp.get_node("Panel/VBoxContainer/VBoxContainer")
	var lp_idx := stub_lp.get_index()
	main_menu.remove_child(stub_lp)
	stub_lp.free()
	main_menu.add_child(live_lp)
	main_menu.move_child(live_lp, lp_idx)

	var lvl_buttons := live_lp.get_node("Panel/VBoxContainer/VBoxContainer").get_children()
	assert_eq(lvl_buttons.size(), 5, "LevelPicker must display 5 level buttons, got %d" % lvl_buttons.size())
	assert_false((lvl_buttons[0] as Button).disabled, "Level 1 must be unlocked initially")
	assert_true((lvl_buttons[1] as Button).disabled, "Level 2 must be locked before Level 1 completion")
	assert_true((lvl_buttons[0] as Button).focus_neighbor_top != NodePath(""), "Unlocked level button must wire focus neighbors")
	assert_true((lvl_buttons[0] as Button).focus_neighbor_left != NodePath(""), "Unlocked level button must wire left neighbor toward MuteButton")

	# BeforeLevel + PassengerPicker + live CarSeats + live PassengerCards
	var before_level := (load("res://gui/before_level/BeforeLevel.tscn") as PackedScene).instantiate()
	_attach_to_root(before_level)

	var stub_picker := before_level.get_node("PassengerPicker")
	var picker_script := load("res://gui/before_level/passenger_picker/passenger_picker.gd") as GDScript
	var picker: MarginContainer = picker_script.new()
	picker.name = "PassengerPicker"
	for child in stub_picker.get_children():
		stub_picker.remove_child(child)
		picker.add_child(child)

	var seats_hbox: Node = picker.get_node("Panel/MarginContainer/VBoxContainer/Seats")
	for seat_name in ["CarSeat1", "CarSeat2", "CarSeat3"]:
		var stub_seat: Node = seats_hbox.get_node(seat_name)
		var live_seat := _make_live_car_seat(stub_seat)
		var s_idx: int = stub_seat.get_index()
		seats_hbox.remove_child(stub_seat)
		stub_seat.free()
		seats_hbox.add_child(live_seat)
		seats_hbox.move_child(live_seat, s_idx)

	var stub_ap: Node = seats_hbox.get_node("AngerPreview")
	var live_ap := _make_live_anger_preview(stub_ap)
	var ap_idx: int = stub_ap.get_index()
	seats_hbox.remove_child(stub_ap)
	stub_ap.free()
	seats_hbox.add_child(live_ap)
	seats_hbox.move_child(live_ap, ap_idx)

	picker._seats_container = seats_hbox
	picker._scroll_container = picker.get_node("Panel/MarginContainer/VBoxContainer/ScrollContainer")
	picker._pick_list = picker.get_node("Panel/MarginContainer/VBoxContainer/ScrollContainer/MarginContainer/PickList")
	picker._start_button = picker.get_node("Panel/MarginContainer/VBoxContainer/HBoxContainer2/StartLevel")
	picker._back_button = picker.get_node("Panel/MarginContainer/VBoxContainer/HBoxContainer2/BackToMain")
	picker._anger_preview = live_ap

	before_level.remove_child(stub_picker)
	stub_picker.free()
	before_level.add_child(picker)

	var lvl1 = _make_live_level("res://environment/levels/Level1.tscn")
	lvl1._main = mock_main
	_attach_to_root(lvl1)
	lvl1.player = _make_live_player()

	var pax: Array[Passenger] = [
		Passenger.new("bob"),
		Passenger.new("martha"),
		Passenger.new("juan"),
	]
	for p in pax:
		track(p)

	var empty_pax: Array[Passenger] = []
	var empty_preselect: Array[String] = []
	picker.setup(empty_pax, lvl1, empty_preselect)
	for p in pax:
		var card := _make_live_passenger_card(p)
		picker.all_seats_filled.connect(card.set_seat_button_disabled.bind(true))
		picker.seats_available.connect(card.set_seat_button_disabled.bind(false))
		card.passenger_selected.connect(picker._on_card_selected)
		picker._pick_list.add_child(card)
		picker._cards_by_name[p.name] = card
		picker._ordered_cards.append(card)
		picker._wire_card_signals(card)
	picker._refresh_card_hotkeys_and_neighbors()

	var start_btn := picker._start_button as Button
	assert_true(start_btn.disabled, "StartLevel must be disabled when 0 passengers are seated")
	assert_eq((pax[0] as Passenger).name, "Bob")
	assert_eq(picker.get_visible_cards()[0].get_seat_button().text, "[1] Seat", "First visible card must show [1] Seat badge")
	assert_eq(picker.get_visible_cards()[1].get_seat_button().text, "[2] Seat", "Second visible card must show [2] Seat badge")
	assert_eq(picker.get_visible_cards()[2].get_seat_button().text, "[3] Seat", "Third visible card must show [3] Seat badge")

	# Modal tutorial guard: PickerTutorial blocks hotkeys while visible
	var tutorial := before_level.get_node("PickerTutorial") as AcceptDialog
	tutorial.show()
	assert_true(picker._is_tutorial_open(), "_is_tutorial_open() must return true while PickerTutorial is visible")
	picker._input(_make_key_event(KEY_1))
	assert_eq(picker.get_occupied_seat_count(), 0, "PickerTutorial open must block 1..9 seating hotkeys")
	tutorial.hide()
	assert_false(picker._is_tutorial_open(), "_is_tutorial_open() must return false when PickerTutorial is hidden")
	# Simulate advancing past the frame where PickerTutorial closed (tests run synchronously in 1 frame)
	picker._tutorial_closed_frame = -1

	# Preselect / seat and verify hotkeys stay fixed on both cards and seats
	var preselect_ids: Array[String] = ["Bob", "Martha"]
	picker.preselect_passengers(preselect_ids)
	assert_eq(picker.get_occupied_seat_count(), 2, "Seating 2 passengers must fill 2 seats")
	picker._update_seat_state()
	picker._refresh_card_hotkeys_and_neighbors()
	assert_false(start_btn.disabled, "StartLevel must enable once >= 1 seat is occupied")
	assert_eq(picker.get_visible_cards().size(), 1, "Seated cards must hide leaving 1 visible card")
	assert_eq(picker.get_visible_cards()[0].get_seat_button().text, "[3] Seat", "Remaining visible card hotkey must stay [3] Seat")
	assert_eq((seats_hbox.get_node("CarSeat1/Label") as Label).text, "[1] Bob", "CarSeat1 must show [1] Bob")
	assert_eq((seats_hbox.get_node("CarSeat2/Label") as Label).text, "[2] Martha", "CarSeat2 must show [2] Martha")

	# Verify focus neighbor wiring between StartLevel, BackToMain, and visible card
	assert_true(start_btn.focus_neighbor_left != NodePath(""), "StartLevel must wire left focus neighbor to BackToMain")
	assert_true(start_btn.focus_neighbor_top != NodePath(""), "StartLevel must wire top focus neighbor")

	# Toggle seating/de-seating via number keys, including while all 3 seats are full
	picker._input(_make_key_event(KEY_3))
	assert_eq(picker.get_occupied_seat_count(), 3, "Pressing 3 must seat Juan into CarSeat3")
	assert_eq((seats_hbox.get_node("CarSeat3/Label") as Label).text, "[3] Juan", "CarSeat3 must show [3] Juan")
	assert_eq(picker.get_visible_cards().size(), 0, "All 3 cards must be hidden when all 3 are seated")

	picker._input(_make_key_event(KEY_1))
	assert_eq(picker.get_occupied_seat_count(), 2, "Pressing 1 while 3/3 full must de-seat Bob")
	assert_eq((seats_hbox.get_node("CarSeat1/Label") as Label).text, "Nobody", "CarSeat1 must reset to Nobody after de-seating Bob")
	assert_eq((picker._cards_by_name["Bob"] as PassengerCard).get_seat_button().text, "[1] Seat", "Bob card must keep [1] Seat after de-seating")
	assert_eq((seats_hbox.get_node("CarSeat2/Label") as Label).text, "[2] Martha", "CarSeat2 must keep [2] Martha")
	assert_eq((seats_hbox.get_node("CarSeat3/Label") as Label).text, "[3] Juan", "CarSeat3 must keep [3] Juan")

	picker._input(_make_key_event(KEY_2))
	assert_eq(picker.get_occupied_seat_count(), 1, "Pressing 2 must de-seat Martha")
	assert_eq((seats_hbox.get_node("CarSeat2/Label") as Label).text, "Nobody", "CarSeat2 must reset to Nobody after de-seating Martha")
	assert_eq((picker._cards_by_name["Martha"] as PassengerCard).get_seat_button().text, "[2] Seat", "Martha card must keep [2] Seat after de-seating")
	assert_eq((seats_hbox.get_node("CarSeat3/Label") as Label).text, "[3] Juan", "CarSeat3 must keep [3] Juan")

	picker._input(_make_key_event(KEY_2))
	assert_eq(picker.get_occupied_seat_count(), 2, "Pressing 2 again must re-seat Martha")
	assert_eq((seats_hbox.get_node("CarSeat1/Label") as Label).text, "[2] Martha", "Re-seated Martha must keep [2] Martha label in occupied seat")
	assert_eq((picker._cards_by_name["Bob"] as PassengerCard).get_seat_button().text, "[1] Seat", "Bob card must still show [1] Seat")

	picker._input(_make_key_event(KEY_4))
	assert_eq(picker.get_occupied_seat_count(), 2, "Pressing out-of-range digit 4 must be a safe no-op")


# ---------- 6. PassengerUnlocks Close Keys ----------

func test_passenger_unlocks_closes_on_enter_kp_enter_space_and_esc() -> void:
	var unlocks_scene := load("res://gui/game_over/passenger_unlocks/PassengerUnlocks.tscn") as PackedScene
	assert_true(unlocks_scene != null, "PassengerUnlocks.tscn must load")

	# Inspect scene close label & button properties
	var stub := unlocks_scene.instantiate()
	track(stub)
	var hint_label := stub.get_node("Panel/MarginContainer/VBoxContainer/Label") as Label
	assert_contains(hint_label.text, "Enter", "PassengerUnlocks close hint must mention Enter")
	assert_contains(hint_label.text, "Space", "PassengerUnlocks close hint must mention Space")

	# Live script verification of close() idempotency and CloseWindowButton.pressed
	var btn_screen = _new_live_from_scene(
		"res://gui/game_over/passenger_unlocks/PassengerUnlocks.tscn",
		"res://gui/game_over/passenger_unlocks/passenger_unlocks.gd"
	)
	btn_screen._panel = btn_screen.get_node("Panel")
	btn_screen._header_label = btn_screen.get_node("Panel/MarginContainer/VBoxContainer/HBoxContainer/Label")
	btn_screen._close_button = btn_screen.get_node("Panel/MarginContainer/VBoxContainer/HBoxContainer/CloseWindowButton")
	btn_screen._close_button.pressed.connect(btn_screen._on_close_window_button_pressed)
	_attach_to_root(btn_screen)

	var btn_closed_events: Array[bool] = []
	btn_screen.closed.connect(func() -> void:
		btn_closed_events.append(true)
	)
	btn_screen._close_button.pressed.emit()
	btn_screen.close()
	assert_eq(btn_closed_events.size(), 1, "CloseWindowButton.pressed must emit 'closed' once (guarded by _is_closed), got %d" % btn_closed_events.size())

	# Verify passenger_unlocks.gd source handles Enter, KP_Enter, Space, Esc, ui_accept, ui_cancel
	var src := (load("res://gui/game_over/passenger_unlocks/passenger_unlocks.gd") as GDScript).source_code
	for key_const in ["KEY_ENTER", "KEY_KP_ENTER", "KEY_SPACE", "KEY_ESCAPE", "ui_accept", "ui_cancel"]:
		assert_contains(src, key_const, "passenger_unlocks.gd must handle %s" % key_const)


# ---------- 7. PauseMenu, ControlsBanner, AngerPreview, HUD Markers ----------

func test_pause_menu_controls_banner_and_anger_ui() -> void:
	var mock_main := _mount_main_stub()
	var tree := _get_tree()

	var player = _make_live_player()
	_attach_to_root(player)

	var timer := Timer.new()
	_attach_to_root(timer)

	var bob := Passenger.new("bob")
	var lucy := Passenger.new("lucy")
	var karen := Passenger.new("karen")
	var martha := Passenger.new("martha")
	var juan := Passenger.new("juan")
	var marvin := Passenger.new("marvin")
	for p in [bob, lucy, karen, martha, juan, marvin]:
		track(p)

	# AngerPreview populates dial + badges for all 5 core trigger types
	var ap := _make_live_anger_preview()
	_attach_to_root(ap)
	var preview_pax: Array[Passenger] = [bob, lucy, karen, martha, juan]
	ap.preview_passengers(preview_pax)

	var badge_texts: Array[String] = []
	for badge in ap._badges_box.get_children():
		var lbl := badge.get_child(0) as Label
		if lbl != null:
			badge_texts.append(lbl.text)
	assert_true(badge_texts.has("FAST >55 kph"), "AngerPreview must show TooFast badge")
	assert_true(badge_texts.has("SLOW <20 kph"), "AngerPreview must show TooSlow badge")
	assert_true(badge_texts.has("WALL >30 kph"), "AngerPreview must show TooClose badge")
	assert_true(badge_texts.has("DRIFT [Space]"), "AngerPreview must show DriftHater badge")
	assert_true(badge_texts.has("RED / SIGNS"), "AngerPreview must show HatesRed badge")
	assert_true(ap._dial.draw.is_connected(ap._on_dial_draw), "AngerPreview SpeedDial must connect _on_dial_draw")

	# GameHUD: ControlsBanner flash + SpeedoMarkers + PauseMenu layout
	var hud = _new_live_from_scene("res://gui/game_hud/GameHUD.tscn", "res://gui/game_hud/game_hud.gd")

	var stub_ps: Node = hud.get_node("PlayerStatus")
	var ps_script := load("res://gui/game_hud/player_status/player_status.gd") as GDScript
	var live_ps: MarginContainer = ps_script.new()
	live_ps.name = "PlayerStatus"
	for child in stub_ps.get_children():
		stub_ps.remove_child(child)
		live_ps.add_child(child)
	var ps_idx: int = stub_ps.get_index()
	hud.remove_child(stub_ps)
	stub_ps.free()
	hud.add_child(live_ps)
	hud.move_child(live_ps, ps_idx)
	live_ps._health_bar = live_ps.get_node("HBoxContainer/Health")
	live_ps._score_label = live_ps.get_node("HBoxContainer/Score")
	live_ps._score_anim_timer = live_ps.get_node("Timer")

	var stub_cb: Node = hud.get_node("ControlsBanner")
	var live_cb := _make_live_controls_banner(stub_cb)
	var cb_idx: int = stub_cb.get_index()
	hud.remove_child(stub_cb)
	stub_cb.free()
	hud.add_child(live_cb)
	hud.move_child(live_cb, cb_idx)

	hud._needle = hud.get_node("Speedometer/Needle")
	hud._speedo_markers = hud.get_node_or_null("Speedometer/SpeedoMarkers")
	hud._time_label = hud.get_node("TimeLabel")
	hud._beep_sound = hud.get_node("Beep")
	hud._player_status = live_ps
	hud._passenger_container = hud.get_node("PassengerContainer")
	hud._controls_banner = live_cb
	hud._pause_menu = hud.get_node_or_null("PauseMenu")
	hud._before_start_tutorial = hud.get_node_or_null("BeforeStartTutorial")
	hud._full_rage_tutorial = hud.get_node_or_null("FullRageTutorial")
	_attach_to_root(hud)

	var empty_hud_pax: Array[Passenger] = []
	hud.setup(player, timer, empty_hud_pax, 3)
	assert_true(hud._controls_banner != null and hud._controls_banner.visible, "ControlsBanner must flash visible on level start")
	assert_gt(hud._controls_banner.modulate.a, 0.9, "ControlsBanner must start opaque")
	assert_eq(hud._controls_banner.process_mode, Node.PROCESS_MODE_INHERIT, "GameHUD/ControlsBanner must use PROCESS_MODE_INHERIT so its flash pauses during BeforeStartTutorial")
	assert_contains((load("res://gui/game_hud/controls_banner/controls_banner.gd") as GDScript).source_code, "TWEEN_PAUSE_BOUND", "ControlsBanner flash tween must be pause-bound")

	# SpeedoMarkers signature & draw across all 5 trigger types
	var hud_pax: Array[Passenger] = [bob, lucy, karen, martha, juan]
	hud._passengers = hud_pax
	hud._refresh_speedo_markers_if_needed(60.0)
	assert_true(hud._last_marker_signature.length() > 0, "SpeedoMarkers must compute active trigger signature")
	assert_true(hud._speedo_markers.draw.is_connected(hud._on_speedo_markers_draw), "SpeedoMarkers must connect _on_speedo_markers_draw")

	# PassengerWindow trigger tags, StageTicks, and CooldownBar
	var expected_tags := [
		[bob, ">55"],
		[lucy, "<20"],
		[karen, "W>30"],
		[martha, "DRIFT"],
		[juan, "RED"],
	]
	for pair in expected_tags:
		var pax_item: Passenger = pair[0]
		var expected_tag: String = pair[1]
		var win := _make_live_passenger_window()
		_attach_to_root(win)
		win.setup_passenger(pax_item)
		assert_eq((win.get_node("VBoxContainer/TriggerTag/Label") as Label).text, expected_tag, "%s PassengerWindow must show %s tag" % [pax_item.name, expected_tag])
		assert_true(win.get_node_or_null("VBoxContainer/InsanityBar/StageTicks") != null, "PassengerWindow must contain StageTicks")

	var marvin_win := _make_live_passenger_window()
	_attach_to_root(marvin_win)
	marvin_win.setup_passenger(marvin)
	assert_true(marvin_win._has_throttle_lock, "Marvin PassengerWindow must detect AllGasNoBrakes 75% hazard tick")
	_attach_to_root(marvin)
	marvin.start_rage()
	var cooldown_bar := marvin_win.get_node("VBoxContainer/InsanityBar/CooldownBar") as ProgressBar
	assert_true(cooldown_bar.visible, "Raging passenger must show CooldownBar")
	assert_contains((marvin_win.get_node("VBoxContainer/CurrentEffect") as RichTextLabel).text, "RAGING!", "Raging passenger must display RAGING! popup text")

	# PauseMenu scene structure, ControlsBanner pin, and pause/unpause guarantees
	var pm_scene := load("res://gui/game_hud/pause_menu/PauseMenu.tscn") as PackedScene
	var pm_stub := pm_scene.instantiate()
	track(pm_stub)
	assert_eq(pm_stub.process_mode, Node.PROCESS_MODE_ALWAYS, "PauseMenu must have PROCESS_MODE_ALWAYS")
	var pm_cb := pm_stub.get_node_or_null("ControlsBanner") as Control
	assert_true(pm_cb != null, "PauseMenu must embed ControlsBanner")
	assert_eq(pm_cb.process_mode, Node.PROCESS_MODE_INHERIT, "PauseMenu/ControlsBanner must inherit PROCESS_MODE_ALWAYS from PauseMenu")
	assert_true(pm_cb.anchor_left == 0.5 and pm_cb.anchor_right == 0.5 and pm_cb.anchor_top == 1.0 and pm_cb.anchor_bottom == 1.0 and pm_cb.offset_top < 0.0 and pm_cb.offset_bottom <= 0.0, "PauseMenu ControlsBanner must sit at bottom center of screen")

	var pm_script := load("res://gui/game_hud/pause_menu/pause_menu.gd") as GDScript
	var pm_src := pm_script.source_code
	assert_contains(pm_src, "get_tree().paused = true", "PauseMenu must pause SceneTree on open")
	assert_contains(pm_src, "get_tree().paused = false", "PauseMenu must unpause SceneTree on close/restart/main_menu")
	assert_contains(pm_src, "ui_pause", "PauseMenu must toggle on ui_pause")
	assert_eq(mock_main.total_levels, 5, "MockMain sanity check")
