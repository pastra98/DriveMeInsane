@tool
extends McpTestSuite


class MockMain extends Node:
	var unlocked_passengers: Array[String] = ["bob", "martha", "juan", "karen", "lucy", "bjorn", "marvin", "merlin"]
	var completed_levels: Dictionary = {1: 3, 2: 4}
	var total_levels: int = 5
	var is_tutorial_completed: bool = true
	var current_level: Node = null

	func get_available_level_numbers() -> Array[int]:
		return [1, 2, 3, 4, 5]

	func return_to_main_menu() -> void:
		pass

	func load_level(_level_number: int) -> void:
		pass

	func on_level_completed(_level_number: int, _points: int, _newly_unlocked: Array[String]) -> void:
		pass


var _mounted_root_nodes: Array[Node] = []
var _swapped_root_nodes: Array[Dictionary] = []


func suite_name() -> String:
	return "challenger_regressions"


func teardown() -> void:
	var tree := _get_tree()
	if tree != null:
		tree.paused = false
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


func _mount_root_node(node: Node, node_name: String) -> Node:
	var tree := _get_tree()
	if tree == null or tree.root == null:
		return node
	var existing := tree.root.get_node_or_null(node_name)
	if existing != null:
		if _mounted_root_nodes.has(existing):
			tree.root.remove_child(existing)
			_mounted_root_nodes.erase(existing)
			existing.free()
		else:
			var idx := existing.get_index()
			tree.root.remove_child(existing)
			_swapped_root_nodes.append({"node": existing, "index": idx})
	node.name = node_name
	tree.root.add_child(node)
	_mounted_root_nodes.append(node)
	return node


func _attach_to_root(node: Node) -> Node:
	var tree := _get_tree()
	if tree != null and tree.root != null and node.get_parent() == null:
		tree.root.add_child(node)
	track(node)
	return node


func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_clear_owner_recursive(child)


func _new_live_from_scene(scene_path: String, script_path: String, prop_names: Array[String] = [], ignore_cache: bool = false) -> Node:
	var cache_mode := ResourceLoader.CACHE_MODE_IGNORE if ignore_cache else ResourceLoader.CACHE_MODE_REUSE
	var scene := ResourceLoader.load(scene_path, "PackedScene", cache_mode) as PackedScene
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


func _make_live_player() -> Node2D:
	var player := _new_live_from_scene("res://player/Player.tscn", "res://player/player.gd") as Node2D
	var stub_car: Node = player.get_node("Car")
	var car_script := load("res://player/car.gd") as GDScript
	var live_car: Car = car_script.new()
	live_car.name = "Car"
	live_car.collision_layer = stub_car.collision_layer
	live_car.collision_mask = stub_car.collision_mask
	live_car.motion_mode = stub_car.motion_mode
	for child in stub_car.get_children():
		stub_car.remove_child(child)
		_clear_owner_recursive(child)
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


# ---------- Regression 1: GameHUD.tscn typo 'theme_override_fonts/normal_font_size = 24' ----------

func test_game_hud_full_rage_tutorial_font_size_override() -> void:
	var hud_scene := ResourceLoader.load("res://gui/game_hud/GameHUD.tscn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	assert_true(hud_scene != null, "GameHUD.tscn must load")
	if hud_scene == null:
		return

	var state := hud_scene.get_state()
	var bad_font_overrides: Array[String] = []
	for ni in range(state.get_node_count()):
		var nname := state.get_node_name(ni)
		for pi in range(state.get_node_property_count(ni)):
			var pname := str(state.get_node_property_name(ni, pi))
			if pname.begins_with("theme_override_fonts/") and pname.ends_with("_size"):
				bad_font_overrides.append("%s.%s" % [nname, pname])

	assert_eq(
		bad_font_overrides,
		[],
		"GameHUD.tscn must use theme_override_font_sizes/* (not theme_override_fonts/* which triggers Required object p_font is null): %s" % str(bad_font_overrides)
	)

	var hud := hud_scene.instantiate()
	track(hud)
	var rtl := hud.get_node("FullRageTutorial/RichTextLabel") as RichTextLabel
	assert_true(
		rtl.has_theme_font_size_override("normal_font_size"),
		"FullRageTutorial/RichTextLabel must set theme_override_font_sizes/normal_font_size"
	)
	assert_eq(rtl.get_theme_font_size("normal_font_size"), 24, "FullRageTutorial/RichTextLabel normal_font_size must be 24")


# ---------- Regression 2: PassengerCard.select_passenger() drops focus before emitting ----------

func test_passenger_card_select_preserves_focus_for_picker_handler() -> void:
	var bob := Passenger.new("bob")
	track(bob)

	var card := _new_live_from_scene(
		"res://gui/before_level/passenger_picker/passenger_card/PassengerCard.tscn",
		"res://gui/before_level/passenger_picker/passenger_card/passenger_card.gd"
	) as MarginContainer
	card.add_button = card.get_node("Panel/TopVBox/AddToCar")
	card.set_passenger(bob)
	_attach_to_root(card)

	var add_btn: Button = card.get_seat_button()
	add_btn.grab_focus()
	assert_true(add_btn.has_focus(), "Precondition: AddToCar button must have focus before select_passenger()")

	var focus_preserved_on_emit := [false]
	card.passenger_selected.connect(func(_p: Passenger) -> void:
		focus_preserved_on_emit[0] = add_btn.has_focus()
	)
	card.select_passenger()

	assert_true(
		focus_preserved_on_emit[0],
		"PassengerCard.select_passenger() must emit passenger_selected before hide() so PassengerPicker._on_card_selected sees had_focus == true and moves focus instead of dropping gui_get_focus_owner() to null"
	)


# ---------- Regression 3: Camera2D bounds vs Level1..5 map margins ----------

func test_all_levels_camera_bounds_prevent_unmapped_void() -> void:
	var tileset := ResourceLoader.load("res://environment/tilemaps/tileset.tres", "TileSet", ResourceLoader.CACHE_MODE_IGNORE) as TileSet
	var atlas := tileset.get_source(0) as TileSetAtlasSource

	# Viewport 1024x600 at min speed zoom 0.45 => half-view = (1137.8, 666.7)
	var half_view := Vector2(1024.0 / 0.45 * 0.5, 600.0 / 0.45 * 0.5)
	var escapable_levels: Array[String] = []
	var exposed_void_levels: Array[String] = []

	for i in range(1, 6):
		var path := "res://environment/levels/Level%d.tscn" % i
		var lvl := _new_live_from_scene(path, "res://environment/levels/level.gd", ["level_number", "destructibles_scene"])
		track(lvl)
		var structures := lvl.get_node("Structures") as TileMapLayer
		var shrubs := lvl.get_node("Shrubs") as TileMapLayer
		var spawn := lvl.get_node("PlayerPos") as Marker2D
		var used_rect := structures.get_used_rect()
		var map_min := Vector2(used_rect.position) * 64.0
		var map_max := Vector2(used_rect.position + used_rect.size) * 64.0

		var start_cell := structures.local_to_map(structures.to_local(spawn.position))
		var visited := {}
		var queue: Array[Vector2i] = [start_cell]
		visited[start_cell] = true
		var reach_min := Vector2(INF, INF)
		var reach_max := Vector2(-INF, -INF)
		var escaped := false

		while not queue.is_empty():
			var cell: Vector2i = queue.pop_back()
			if not used_rect.has_point(cell):
				escaped = true
				continue
			var ac := structures.get_cell_atlas_coords(cell)
			if ac == Vector2i(-1, -1):
				escaped = true
				continue
			var td := atlas.get_tile_data(ac, 0)
			if td != null and td.get_collision_polygons_count(0) > 0:
				continue
			var shrub_ac := shrubs.get_cell_atlas_coords(cell)
			if shrub_ac != Vector2i(-1, -1):
				var std := atlas.get_tile_data(shrub_ac, 0)
				if std != null and std.get_collision_polygons_count(0) > 0:
					continue

			var center := Vector2(cell) * 64.0 + Vector2(32.0, 32.0)
			reach_min.x = minf(reach_min.x, center.x)
			reach_min.y = minf(reach_min.y, center.y)
			reach_max.x = maxf(reach_max.x, center.x)
			reach_max.y = maxf(reach_max.y, center.y)

			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nxt: Vector2i = cell + d
				if not visited.has(nxt):
					visited[nxt] = true
					queue.append(nxt)

		if escaped:
			escapable_levels.append("Level%d" % i)

		var margin_l := reach_min.x - map_min.x
		var margin_r := map_max.x - reach_max.x
		var margin_t := reach_min.y - map_min.y
		var margin_b := map_max.y - reach_max.y
		if margin_l < half_view.x or margin_r < half_view.x or margin_t < half_view.y or margin_b < half_view.y:
			exposed_void_levels.append("L%d(L=%.0f,R=%.0f,T=%.0f,B=%.0f)" % [i, margin_l, margin_r, margin_t, margin_b])

	assert_eq(escapable_levels, [], "All 5 levels must enclose their drivable area: %s" % str(escapable_levels))

	var lvl1 := _new_live_from_scene("res://environment/levels/Level1.tscn", "res://environment/levels/level.gd", ["level_number", "destructibles_scene"])
	var mock_main := MockMain.new()
	_mount_root_node(mock_main, "Main")
	lvl1._main = mock_main
	_attach_to_root(lvl1)
	var player := _make_live_player()
	lvl1.player = player
	lvl1.add_child(player)
	var spawn1 := lvl1.get_node("PlayerPos") as Node2D
	player.car.global_position = spawn1.global_position
	var cam := player.car.get_node("Camera2D") as Camera2D

	var has_cam_limits := (
		cam.limit_left > -10000000
		and cam.limit_right < 10000000
		and cam.limit_top > -10000000
		and cam.limit_bottom < 10000000
	)
	assert_true(
		exposed_void_levels.is_empty() or has_cam_limits,
		"Camera2D has unbounded limits (%d..%d) while drivable streets sit 480px from map edge (< half-viewport %.0fx%.0f): %s" % [
			cam.limit_left, cam.limit_right, half_view.x, half_view.y, ", ".join(exposed_void_levels)
		]
	)


func test_camera_clamp_backdrop_and_clear_color() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://project.godot"), OK, "project.godot must load")
	assert_eq(
		cfg.get_value("rendering", "environment/defaults/default_clear_color"),
		Color(0, 0, 0, 1),
		"default_clear_color must be black instead of Godot default grey"
	)

	var mock_main := MockMain.new()
	_mount_root_node(mock_main, "Main")

	for i in range(1, 6):
		var path := "res://environment/levels/Level%d.tscn" % i
		var lvl := _new_live_from_scene(path, "res://environment/levels/level.gd", ["level_number", "destructibles_scene"])
		lvl._main = mock_main
		_attach_to_root(lvl)

		var backdrop := lvl.get_node_or_null("WorldBackdrop") as Sprite2D
		assert_true(backdrop != null, "Level%d must create WorldBackdrop" % i)
		if backdrop != null:
			assert_eq(backdrop.z_index, -10, "Level%d WorldBackdrop z_index must be -10" % i)
			assert_eq(backdrop.texture_repeat, CanvasItem.TEXTURE_REPEAT_ENABLED, "Level%d WorldBackdrop must repeat" % i)
			assert_eq(backdrop.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "Level%d WorldBackdrop must use mipmapped linear filter" % i)
			assert_true(backdrop.texture != null and backdrop.texture.get_size() == Vector2(64.0, 64.0), "Level%d WorldBackdrop texture must be 64x64 grass tile" % i)

		var player := _make_live_player()
		lvl.player = player
		lvl.add_child(player)
		var car: Car = player.car
		var cam := car.get_node("Camera2D") as Camera2D
		var structures := lvl.get_node("Structures") as TileMapLayer
		var used_rect: Rect2i = structures.get_used_rect()
		var map_min := structures.to_global(Vector2(used_rect.position) * 64.0)
		var map_max := structures.to_global(Vector2(used_rect.position + used_rect.size) * 64.0)

		assert_eq(cam.limit_left, roundi(map_min.x), "Level%d limit_left mismatch" % i)
		assert_eq(cam.limit_top, roundi(map_min.y), "Level%d limit_top mismatch" % i)
		assert_eq(cam.limit_right, roundi(map_max.x), "Level%d limit_right mismatch" % i)
		assert_eq(cam.limit_bottom, roundi(map_max.y), "Level%d limit_bottom mismatch" % i)
		assert_false(cam.limit_smoothed, "Level%d Camera2D.limit_smoothed must be false" % i)
		assert_true(cam.top_level, "Level%d Camera2D.top_level must be true" % i)
		assert_eq(cam.physics_interpolation_mode, Node.PHYSICS_INTERPOLATION_MODE_OFF, "Level%d Camera2D must disable physics interpolation" % i)
		assert_eq(cam.offset, Vector2.ZERO, "Level%d Camera2D.offset must stay ZERO" % i)

		car.set_driving_enabled(true)
		var corners: Array[Dictionary] = [
			{"pos": map_min + Vector2(448.0, 448.0), "dir": Vector2(-1.0, -1.0), "steer": -1.0},
			{"pos": Vector2(map_max.x - 448.0, map_min.y + 448.0), "dir": Vector2(1.0, -1.0), "steer": 1.0},
			{"pos": Vector2(map_min.x + 448.0, map_max.y - 448.0), "dir": Vector2(-1.0, 1.0), "steer": 1.0},
			{"pos": map_max - Vector2(448.0, 448.0), "dir": Vector2(1.0, 1.0), "steer": -1.0},
		]
		var vp_size := car.get_camera_viewport_size()
		for c in corners:
			car.global_position = c["pos"]
			car.velocity = (c["dir"] as Vector2).normalized() * car.max_forward_speed
			car._steer_input = float(c["steer"])
			car.add_camera_trauma(1.0)
			for _step in range(30):
				car._update_camera(0.1)
			assert_eq(cam.offset, Vector2.ZERO, "Level%d Camera2D.offset must remain ZERO at edge" % i)
			var half_view := Vector2(vp_size.x / maxf(cam.zoom.x, 0.001), vp_size.y / maxf(cam.zoom.y, 0.001)) * 0.5
			if half_view.x * 2.0 + 2.0 >= float(cam.limit_right - cam.limit_left):
				assert_true(absf(cam.global_position.x - float(cam.limit_left + cam.limit_right) * 0.5) < 0.01, "Level%d camera X should center when viewport %s > map" % [i, str(vp_size)])
			else:
				assert_true(cam.global_position.x - half_view.x >= float(cam.limit_left) - 0.01, "Level%d camera left escaped bound (vp=%s zoom=%s pos=%s lim=%d)" % [i, str(vp_size), str(cam.zoom), str(cam.global_position), cam.limit_left])
				assert_true(cam.global_position.x + half_view.x <= float(cam.limit_right) + 0.01, "Level%d camera right escaped bound (vp=%s zoom=%s pos=%s lim=%d)" % [i, str(vp_size), str(cam.zoom), str(cam.global_position), cam.limit_right])
			if half_view.y * 2.0 + 2.0 >= float(cam.limit_bottom - cam.limit_top):
				assert_true(absf(cam.global_position.y - float(cam.limit_top + cam.limit_bottom) * 0.5) < 0.01, "Level%d camera Y should center when viewport %s > map" % [i, str(vp_size)])
			else:
				assert_true(cam.global_position.y - half_view.y >= float(cam.limit_top) - 0.01, "Level%d camera top escaped bound (vp=%s zoom=%s pos=%s lim=%d)" % [i, str(vp_size), str(cam.zoom), str(cam.global_position), cam.limit_top])
				assert_true(cam.global_position.y + half_view.y <= float(cam.limit_bottom) + 0.01, "Level%d camera bottom escaped bound (vp=%s zoom=%s pos=%s lim=%d)" % [i, str(vp_size), str(cam.zoom), str(cam.global_position), cam.limit_bottom])

			var game_half := Vector2(1024.0 / 0.45, 600.0 / 0.45) * 0.5
			var clamped_game := car.clamp_camera_position_to_limits(
				(c["pos"] as Vector2) + (c["dir"] as Vector2).normalized() * 300.0,
				Vector2(0.45, 0.45),
				Vector2(1024.0, 600.0)
			)
			assert_true(clamped_game.x - game_half.x >= float(cam.limit_left) - 0.01, "Level%d 1024x600 left escaped bound" % i)
			assert_true(clamped_game.x + game_half.x <= float(cam.limit_right) + 0.01, "Level%d 1024x600 right escaped bound" % i)
			assert_true(clamped_game.y - game_half.y >= float(cam.limit_top) - 0.01, "Level%d 1024x600 top escaped bound" % i)
			assert_true(clamped_game.y + game_half.y <= float(cam.limit_bottom) + 0.01, "Level%d 1024x600 bottom escaped bound" % i)

	var bg := _new_live_from_scene(
		"res://environment/menu_background/MenuBackground.tscn",
		"res://environment/menu_background/background_level.gd",
		[],
		true
	)
	_attach_to_root(bg)
	var bg_backdrop := bg.get_node_or_null("WorldBackdrop") as Sprite2D
	assert_true(bg_backdrop != null, "MenuBackground must create WorldBackdrop")
	var bg_cam := bg.get_node("Path2D/PathFollow2D/Camera2D") as Camera2D
	assert_true(bg_cam.limit_left > -10000000 and bg_cam.limit_right < 10000000, "MenuBackground Camera2D X limits must be bounded")
	assert_true(bg_cam.limit_top > -10000000 and bg_cam.limit_bottom < 10000000, "MenuBackground Camera2D Y limits must be bounded")
	assert_false(bg_cam.limit_smoothed, "MenuBackground Camera2D.limit_smoothed must be false")


# ---------- Invariant Checks: Tile Validity, Destructible Placement, Anger UI, Stress ----------

func test_all_levels_and_map_tiles_and_destructibles_valid() -> void:
	var tileset := ResourceLoader.load("res://environment/tilemaps/tileset.tres", "TileSet", ResourceLoader.CACHE_MODE_IGNORE) as TileSet
	var atlas := tileset.get_source(0) as TileSetAtlasSource
	var missing_tiles: Array[String] = []
	var bad_destructibles: Array[String] = []

	for i in range(1, 6):
		var path := "res://environment/levels/Level%d.tscn" % i
		var lvl := _new_live_from_scene(path, "res://environment/levels/level.gd", ["level_number", "destructibles_scene"])
		track(lvl)
		var structures := lvl.get_node("Structures") as TileMapLayer
		var shrubs := lvl.get_node("Shrubs") as TileMapLayer
		var spawn := lvl.get_node("PlayerPos") as Marker2D

		for cell in structures.get_used_cells():
			var ac := structures.get_cell_atlas_coords(cell)
			if not atlas.has_tile(ac):
				missing_tiles.append("L%d Struct %s" % [i, str(ac)])
		for cell in shrubs.get_used_cells():
			var ac := shrubs.get_cell_atlas_coords(cell)
			if not atlas.has_tile(ac):
				missing_tiles.append("L%d Shrub %s" % [i, str(ac)])

		if lvl.destructibles_scene != null:
			var dest: Node = lvl.destructibles_scene.instantiate()
			track(dest)
			for child in dest.get_children():
				if child is Node2D:
					var pos := (child as Node2D).position
					var cell := structures.local_to_map(structures.to_local(pos))
					var ac := structures.get_cell_atlas_coords(cell)
					if ac == Vector2i(-1, -1):
						bad_destructibles.append("L%d %s outside map" % [i, child.name])
					elif atlas.has_tile(ac):
						var td := atlas.get_tile_data(ac, 0)
						if td != null and td.get_collision_polygons_count(0) > 0:
							bad_destructibles.append("L%d %s inside wall %s" % [i, child.name, str(cell)])
					if pos.distance_to(spawn.position) < 80.0:
						bad_destructibles.append("L%d %s overlaps PlayerPos" % [i, child.name])

	var map_scene := (load("res://environment/tilemaps/Map.tscn") as PackedScene).instantiate()
	track(map_scene)
	var map_struct := map_scene.get_node("Structures") as TileMapLayer
	var map_shrubs := map_scene.get_node("Shrubs") as TileMapLayer
	for cell in map_struct.get_used_cells():
		if not atlas.has_tile(map_struct.get_cell_atlas_coords(cell)):
			missing_tiles.append("Map Struct")
			break
	for cell in map_shrubs.get_used_cells():
		if not atlas.has_tile(map_shrubs.get_cell_atlas_coords(cell)):
			missing_tiles.append("Map Shrub")
			break

	assert_eq(missing_tiles, [], "All used tiles must exist in tileset.tres")
	assert_eq(bad_destructibles, [], "No destructible may overlap wall tiles or PlayerPos")


func test_anger_ui_shared_thresholds_throttle_lock_and_tire_stress() -> void:
	var bjorn := Passenger.new("bjorn")
	var marvin := Passenger.new("marvin")
	var merlin := Passenger.new("merlin")
	for p in [bjorn, marvin, merlin]:
		track(p)

	var ap := _new_live_from_scene(
		"res://gui/before_level/anger_preview/AngerPreview.tscn",
		"res://gui/before_level/anger_preview/anger_preview.gd"
	) as PanelContainer
	ap._header_label = ap.get_node("VBox/HeaderLabel")
	ap._dial = ap.get_node("VBox/Body/SpeedDial")
	ap._badges_box = ap.get_node("VBox/Body/Badges")
	_attach_to_root(ap)

	var p0: Array[Passenger] = []
	var p1: Array[Passenger] = [bjorn]
	var p3: Array[Passenger] = [bjorn, marvin, merlin]
	ap.preview_passengers(p0)
	assert_eq(ap._header_label.text, "Select a passenger")
	ap.preview_passengers(p1)
	assert_contains(ap._header_label.text, "Bjorn")
	ap.preview_passengers(p3)
	assert_eq(ap._header_label.text, "Car Setup (3/3)")

	# Marvin 75% AllGasNoBrakes lock engage + release
	var player := _make_live_player()
	_attach_to_root(player)
	player.passenger_manager.add_child(marvin)
	marvin.bind_car(player.car)
	marvin.apply_insanity_change(75.0, "Speed")
	assert_true(player.car.is_throttle_locked(), "Marvin at 75% must engage throttle lock")
	var step: Dictionary = player.car.compute_driving_step(Vector2(0.0, -300.0), 0.0, 0.0, 1.0, 0.0, true, 1.0 / 60.0, 0.0)
	assert_gt(float((step["velocity"] as Vector2).length()), 300.0, "Throttle lock must accelerate despite brake/handbrake")
	marvin._on_rage_cooldown_finished()
	assert_false(player.car.is_throttle_locked(), "Cooldown reset must release throttle lock")

	# Repeated restart cleanup x5 + TireMarks 500-frame stress
	var mock_main := MockMain.new()
	_mount_root_node(mock_main, "Main")
	var lvl1 := _new_live_from_scene("res://environment/levels/Level1.tscn", "res://environment/levels/level.gd", ["level_number", "destructibles_scene"])
	lvl1._main = mock_main
	_attach_to_root(lvl1)
	for _r in range(5):
		var d: Node = lvl1.destructibles_scene.instantiate()
		lvl1._destructibles_instance = d
		lvl1.add_child(d)
		var tm := Node2D.new()
		tm.name = "TireMarks"
		lvl1._tire_marks_container = tm
		lvl1.add_child(tm)
		lvl1._clear_destructibles()
		lvl1._clear_tire_marks()
	assert_eq(lvl1.get_node_or_null("TireMarks"), null, "Repeated restart cleanup must leave no stray TireMarks")

	player.car.set_driving_enabled(true)
	var marks := player._tire_marks as TireMarks
	for i in range(500):
		player.car._is_drifting = (i % 5 < 3)
		player.car._is_braking_hard = (i % 7 == 0)
		player.car.global_position = Vector2(float(i) * 14.0, sin(float(i) * 0.2) * 80.0)
		marks._physics_process(1.0 / 60.0)
	assert_true(marks.get_stroke_count() <= marks.max_strokes, "500-frame stress must enforce max_strokes")
	assert_true(marks.get_total_point_count() <= marks.max_total_points, "500-frame stress must enforce max_total_points")


# ---------- Regression 4: Yellow Divider Lines Removal, Mipmapped TileMaps & Details Layer ----------

func test_no_yellow_divider_lines_and_mipmapped_tilemaps() -> void:
	assert_eq(
		ProjectSettings.get_setting("physics/common/physics_interpolation"),
		true,
		"physics/common/physics_interpolation must be enabled"
	)

	var tileset := ResourceLoader.load("res://environment/tilemaps/tileset.tres", "TileSet", ResourceLoader.CACHE_MODE_IGNORE) as TileSet
	assert_true(tileset != null, "tileset.tres must load")
	var atlas := tileset.get_source(0) as TileSetAtlasSource
	assert_true(atlas != null, "tileset.tres must have TileSetAtlasSource at source 0")
	assert_true(atlas.margins.x >= 2 and atlas.margins.y >= 2, "TileSetAtlasSource margins must be >= (2, 2), got %s" % str(atlas.margins))
	assert_true(atlas.separation.x >= 4 and atlas.separation.y >= 4, "TileSetAtlasSource separation must be >= (4, 4), got %s" % str(atlas.separation))

	var import_txt := FileAccess.get_file_as_string("res://environment/tilemaps/tilemap_final.png.import")
	assert_contains(import_txt, "mipmaps/generate=true", "tilemap_final.png.import must enable mipmaps/generate=true")

	var forbidden_coords: Array[Vector2i] = [Vector2i(5, 1), Vector2i(6, 1), Vector2i(7, 2)]
	var forbidden_hits: Array[String] = []
	var filter_failures: Array[String] = []
	var details_failures: Array[String] = []

	var map_scene := (ResourceLoader.load("res://environment/tilemaps/Map.tscn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()
	track(map_scene)
	var scenes_to_check: Array[Dictionary] = [{"label": "Map", "node": map_scene, "require_details": false}]
	for i in range(1, 6):
		var lvl := _new_live_from_scene(
			"res://environment/levels/Level%d.tscn" % i,
			"res://environment/levels/level.gd",
			["level_number", "destructibles_scene"],
			true
		)
		track(lvl)
		scenes_to_check.append({"label": "Level%d" % i, "node": lvl, "require_details": true})

	for entry in scenes_to_check:
		var label: String = entry["label"]
		var root_node: Node = entry["node"]
		var require_details: bool = entry["require_details"]
		var structures := root_node.get_node("Structures") as TileMapLayer
		var shrubs := root_node.get_node("Shrubs") as TileMapLayer
		var details := root_node.get_node_or_null("Details") as TileMapLayer

		for layer_pair in [["Structures", structures], ["Shrubs", shrubs]]:
			var lname: String = layer_pair[0]
			var layer: TileMapLayer = layer_pair[1]
			if layer.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
				filter_failures.append("%s/%s(%d)" % [label, lname, layer.texture_filter])
			for cell in layer.get_used_cells():
				var ac := layer.get_cell_atlas_coords(cell)
				if ac in forbidden_coords:
					forbidden_hits.append("%s/%s@%s=%s" % [label, lname, str(cell), str(ac)])

		if require_details and details == null:
			details_failures.append("%s missing Details TileMapLayer" % label)
		elif details != null:
			if details.get_index() >= shrubs.get_index():
				details_failures.append("%s Details idx %d >= Shrubs idx %d" % [label, details.get_index(), shrubs.get_index()])
			if details.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
				filter_failures.append("%s/Details(%d)" % [label, details.texture_filter])
			if details.collision_enabled:
				details_failures.append("%s Details must have collision_enabled=false" % label)
			if details.is_in_group("static_env") or details.is_in_group("soft_env"):
				details_failures.append("%s Details must not be in static_env/soft_env" % label)
			for cell in details.get_used_cells():
				var ac := details.get_cell_atlas_coords(cell)
				if ac in forbidden_coords:
					forbidden_hits.append("%s/Details@%s=%s" % [label, str(cell), str(ac)])
				if not atlas.has_tile(ac):
					details_failures.append("%s/Details missing tile %s" % [label, str(ac)])
				else:
					var td := atlas.get_tile_data(ac, 0)
					if td != null and td.get_collision_polygons_count(0) > 0:
						details_failures.append("%s/Details uses colliding tile %s" % [label, str(ac)])

	assert_eq(forbidden_hits, [], "Yellow divider/bollard tiles (5,1), (6,1), (7,2) must be completely removed: %s" % str(forbidden_hits))
	assert_eq(filter_failures, [], "All TileMapLayers must use TEXTURE_FILTER_LINEAR_WITH_MIPMAPS: %s" % str(filter_failures))
	assert_eq(details_failures, [], "Level1..5 Details layer must sit before Shrubs, be non-colliding, and use valid non-colliding tiles: %s" % str(details_failures))

	var bg := _new_live_from_scene(
		"res://environment/menu_background/MenuBackground.tscn",
		"res://environment/menu_background/background_level.gd",
		[],
		true
	)
	_attach_to_root(bg)
	var path_follow := bg.get_node("Path2D/PathFollow2D")
	assert_eq(
		path_follow.physics_interpolation_mode,
		Node.PHYSICS_INTERPOLATION_MODE_OFF,
		"MenuBackground Path2D/PathFollow2D must disable physics interpolation for smooth _process tweening"
	)
	assert_eq(
		(bg.get_node("Structures") as CanvasItem).texture_filter,
		CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
		"MenuBackground Structures must use TEXTURE_FILTER_LINEAR_WITH_MIPMAPS"
	)


# ---------- Regression 5: GameHUD Final Countdown Timer vs HealthBar Overlap ----------

func test_game_hud_final_countdown_does_not_overlap_health_bar() -> void:
	var viewport_box := Control.new()
	viewport_box.size = Vector2(1024.0, 600.0)
	_attach_to_root(viewport_box)

	var hud := _new_live_from_scene("res://gui/game_hud/GameHUD.tscn", "res://gui/game_hud/game_hud.gd", [], true) as Control
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud._needle = hud.get_node("Speedometer/Needle")
	hud._speedo_markers = hud.get_node_or_null("Speedometer/SpeedoMarkers")
	hud._time_label = hud.get_node("TimeLabel")
	hud._beep_sound = hud.get_node("Beep")
	hud._beep_sound.volume_db = -80.0
	hud._player_status = hud.get_node("PlayerStatus")
	hud._passenger_container = hud.get_node("PassengerContainer")
	hud._controls_banner = hud.get_node_or_null("ControlsBanner")
	hud._pause_menu = hud.get_node_or_null("PauseMenu")
	hud._before_start_tutorial = hud.get_node_or_null("BeforeStartTutorial")
	hud._full_rage_tutorial = hud.get_node_or_null("FullRageTutorial")

	var pax_win_scene := ResourceLoader.load("res://gui/game_hud/passenger_window/PassengerWindow.tscn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if pax_win_scene != null:
		hud._passenger_container.add_child(pax_win_scene.instantiate())

	var timer := Timer.new()
	timer.one_shot = true
	timer.paused = true
	viewport_box.add_child(timer)
	viewport_box.add_child(hud)
	hud._level_timer = timer

	var time_label := hud._time_label as RichTextLabel
	var player_status := hud._player_status as Control
	var status_hbox := hud.get_node("PlayerStatus/HBoxContainer") as Container
	var health_bar := hud.get_node("PlayerStatus/HBoxContainer/Health") as Control
	var passenger_box := hud._passenger_container as Container

	# Resolve container layout synchronously at 1024x600 (McpTestSuite requires sync tests)
	(player_status as Container).notification(Container.NOTIFICATION_SORT_CHILDREN)
	status_hbox.notification(Container.NOTIFICATION_SORT_CHILDREN)
	player_status.reset_size()
	(player_status as Container).notification(Container.NOTIFICATION_SORT_CHILDREN)
	status_hbox.notification(Container.NOTIFICATION_SORT_CHILDREN)
	passenger_box.notification(Container.NOTIFICATION_SORT_CHILDREN)

	assert_gt(time_label.get_global_rect().size.x, 200.0, "TimeLabel must have resolved width > 200 at 1024x600")
	assert_gt(health_bar.get_global_rect().size.x, 150.0, "HealthBar must have resolved width > 150")
	assert_gt(player_status.get_global_rect().size.x, 300.0, "PlayerStatus must have resolved width > 300")
	assert_gt(passenger_box.get_global_rect().size.x, 40.0, "PassengerContainer must have resolved width > 40")

	var states: Array[Dictionary] = [
		{"name": "start_3", "finished": false, "go": 0.0, "time": 3.0, "prefix": "[center][color=green]3"},
		{"name": "start_2", "finished": false, "go": 0.0, "time": 2.0, "prefix": "[center][color=green]2"},
		{"name": "start_1", "finished": false, "go": 0.0, "time": 1.0, "prefix": "[center][color=green]1"},
		{"name": "go", "finished": true, "go": 0.65, "time": 60.0, "prefix": "[center][color=lime]GO!"},
		{"name": "main_30", "finished": true, "go": 0.0, "time": 30.0, "prefix": "[center]0:30"},
		{"name": "warn_10", "finished": true, "go": 0.0, "time": 10.0, "prefix": "[center][color=red]0:10"},
		{"name": "warn_5", "finished": true, "go": 0.0, "time": 5.0, "prefix": "[center][color=red]0:05"},
		{"name": "warn_1", "finished": true, "go": 0.0, "time": 1.0, "prefix": "[center][color=red]0:01"},
	]

	for st in states:
		hud._last_displayed_second = -1
		if st["name"] == "go":
			hud.mark_countdown_finished()
		else:
			hud._is_countdown_finished = st["finished"]
			hud._go_flash_remaining = st["go"]
			timer.start(float(st["time"]))
			hud._process(0.016)
		if hud._time_tween != null and hud._time_tween.is_valid():
			hud._time_tween.kill()
		time_label.scale = Vector2.ONE

		assert_true(
			time_label.text.begins_with("[center]"),
			"%s: TimeLabel text must begin with [center] (got '%s')" % [st["name"], time_label.text]
		)
		assert_eq(
			time_label.text,
			st["prefix"],
			"%s: unexpected TimeLabel text" % st["name"]
		)

		var t_rect := time_label.get_global_rect()
		var t_center := t_rect.get_center()
		var exp_size := t_rect.size * 1.42
		var t_expanded := Rect2(t_center - exp_size * 0.5, exp_size)
		var ps_rect := player_status.get_global_rect()
		var h_rect := health_bar.get_global_rect()
		var p_rect := passenger_box.get_global_rect()

		assert_false(t_rect.intersects(ps_rect), "%s: TimeLabel rect %s must not intersect PlayerStatus %s" % [st["name"], str(t_rect), str(ps_rect)])
		assert_false(t_expanded.intersects(ps_rect), "%s: 1.42x TimeLabel rect %s must not intersect PlayerStatus %s" % [st["name"], str(t_expanded), str(ps_rect)])
		assert_false(t_rect.intersects(h_rect), "%s: TimeLabel rect %s must not intersect HealthBar %s" % [st["name"], str(t_rect), str(h_rect)])
		assert_false(t_expanded.intersects(h_rect), "%s: 1.42x TimeLabel rect %s must not intersect HealthBar %s" % [st["name"], str(t_expanded), str(h_rect)])
		assert_false(t_rect.intersects(p_rect), "%s: TimeLabel rect %s must not intersect PassengerContainer %s" % [st["name"], str(t_rect), str(p_rect)])
		assert_false(t_expanded.intersects(p_rect), "%s: 1.42x TimeLabel rect %s must not intersect PassengerContainer %s" % [st["name"], str(t_expanded), str(p_rect)])
