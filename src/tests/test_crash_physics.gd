@tool
extends McpTestSuite

const HARD_SURFACE := {
    "type": "hard",
    "restitution": 0.25,
    "friction": 0.25,
    "damage_multiplier": 1.0,
}

const FOLIAGE_SURFACE := {
    "type": "foliage",
    "restitution": 0.12,
    "friction": 0.45,
    "damage_multiplier": 0.65,
}


func suite_name() -> String:
    return "crash_physics"


func _make_car():
    var car_script := load("res://player/car.gd") as GDScript
    var car = car_script.new()
    track(car)
    return car


func test_zero_damage_and_no_bounce_below_threshold() -> void:
    var car = _make_car()
    var resp: Dictionary = car.compute_collision_response(
        Vector2(0.0, -50.0),
        0.0,
        Vector2(0.0, -53.0),
        Vector2(0.0, 1.0),
        HARD_SURFACE
    )
    assert_eq(float(resp["damage"]), 0.0, "Low-speed bump should deal 0 damage")
    assert_true(absf(float(resp["velocity"].y)) < 0.01, "Below restitution_min_speed should not bounce")

    var resp_tap: Dictionary = car.compute_collision_response(
        Vector2(0.0, -120.0),
        0.0,
        Vector2(0.0, -53.0),
        Vector2(0.0, 1.0),
        HARD_SURFACE
    )
    assert_eq(float(resp_tap["damage"]), 0.0, "Head-on 120 px/s should deal 0 damage")


func test_monotonic_energy_based_damage_curve() -> void:
    var car = _make_car()
    var d350: float = car.compute_impact_damage(350.0)
    var d550: float = car.compute_impact_damage(550.0)
    var d780: float = car.compute_impact_damage(780.0)

    assert_gt(d350, 4.0, "350 px/s should deal meaningful light damage (>4), got %s" % d350)
    assert_true(d350 < 12.0, "350 px/s should stay under 12 HP, got %s" % d350)
    assert_gt(d550, 18.0, "550 px/s should deal moderate-heavy damage (>18), got %s" % d550)
    assert_true(d550 < 34.0, "550 px/s should stay under 34 HP, got %s" % d550)
    assert_true(absf(d780 - 55.0) < 0.5, "780 px/s dead-center should be ~55 HP, got %s" % d780)
    assert_gt(d550, d350, "Damage must increase monotonically from 350 to 550")
    assert_gt(d780, d550, "Damage must increase monotonically from 550 to 780")


func test_glancing_front_corner_deflection_and_sign() -> void:
    var car = _make_car()
    var speed := 700.0
    var angle := deg_to_rad(15.0)
    var vel := Vector2(sin(angle), -cos(angle)) * speed
    var r := Vector2(20.0, -30.0) # front-right corner
    var n := Vector2(-1.0, 0.0)   # right wall pushing left

    var resp: Dictionary = car.compute_collision_response(vel, 0.0, r, n, HARD_SURFACE)
    var head_on_damage: float = car.compute_impact_damage(speed)

    assert_true(float(resp["delta_omega"]) < -0.1, "Front-right hit on right wall must rotate CCW (negative omega), got %s" % resp["delta_omega"])
    assert_true(float(resp["damage"]) < head_on_damage * 0.25, "15-degree glancing corner hit should deal far less damage than head-on")
    assert_true(float(resp["effective_mass"]) < 0.85, "Off-center impact must reduce effective mass, got %s" % resp["effective_mass"])


func test_rear_corner_hit_rotates_clockwise() -> void:
    var car = _make_car()
    var vel := Vector2(220.0, -300.0)
    var r := Vector2(20.0, 30.0) # rear-right corner
    var n := Vector2(-1.0, 0.0)  # right wall pushing left

    var resp: Dictionary = car.compute_collision_response(vel, 0.0, r, n, HARD_SURFACE)
    assert_gt(float(resp["delta_omega"]), 0.1, "Rear-right hit on right wall must rotate CW (positive omega), got %s" % resp["delta_omega"])


func test_wall_friction_scrubs_energy_on_angled_impact() -> void:
    var car = _make_car()
    var vel := Vector2(300.0, -500.0)
    var resp: Dictionary = car.compute_collision_response(
        vel,
        0.0,
        Vector2(20.0, -30.0),
        Vector2(-1.0, 0.0),
        HARD_SURFACE
    )
    assert_true(resp["velocity"].length() < vel.length(), "Wall collision + friction must strictly reduce total speed")


func test_surface_differentiation_foliage_vs_hard() -> void:
    var car = _make_car()
    var vel := Vector2(0.0, -550.0)
    var r := Vector2(0.0, -53.0)
    var n := Vector2(0.0, 1.0)

    var hard_resp: Dictionary = car.compute_collision_response(vel, 0.0, r, n, HARD_SURFACE)
    var shrub_resp: Dictionary = car.compute_collision_response(vel, 0.0, r, n, FOLIAGE_SURFACE)

    var ratio: float = float(shrub_resp["damage"]) / maxf(0.001, float(hard_resp["damage"]))
    assert_true(absf(ratio - 0.65) < 0.02, "Foliage damage should be 0.65x hard wall damage, got ratio %s" % ratio)
    assert_true(float(shrub_resp["velocity"].y) < float(hard_resp["velocity"].y), "Foliage should rebound less than hard walls")


func test_upgradeable_impact_window() -> void:
    var car = _make_car()
    # Small scrape followed immediately by huge slam: should upgrade, not swallow
    var first: float = car.apply_impact_window_damage(3.0)
    var second: float = car.apply_impact_window_damage(40.0)
    assert_true(absf(first - 3.0) < 0.01, "First hit should apply full 3 HP, got %s" % first)
    assert_true(absf(second - 37.0) < 0.01, "Stronger hit in window should apply delta 37 HP, got %s" % second)

    # Jitter hit right after big slam: should be suppressed
    var jitter: float = car.apply_impact_window_damage(10.0)
    assert_eq(jitter, 0.0, "Weaker hit inside window should be suppressed")

    # Simulate window expiry
    car._impact_window_timer = 0.0
    car._impact_window_peak_damage = 0.0
    var after_expiry: float = car.apply_impact_window_damage(12.0)
    assert_true(absf(after_expiry - 12.0) < 0.01, "Hit after window expiry should apply full damage, got %s" % after_expiry)


func test_post_crash_slip_angle_clamp_bypass() -> void:
    var car = _make_car()
    car._crash_recovery = 0.8
    var vel := Vector2(250.0, -40.0) # facing UP (rot=0): right=250, fwd=40 (high slip angle)
    var step: Dictionary = car.compute_driving_step(vel, 0.0, 0.0, 0.0, 0.0, false, 1.0 / 60.0, 0.0)
    var out_vel: Vector2 = step["velocity"]
    var clamped_limit := 40.0 * tan(deg_to_rad(car.max_drift_slip_angle_deg))
    assert_gt(absf(out_vel.x), clamped_limit * 2.0, "Post-crash rebound lateral velocity must not be truncated by drift slip clamp, got %s" % out_vel.x)


func test_player_scene_instantiates_with_crash_audio() -> void:
    var player_scene := load("res://player/Player.tscn") as PackedScene
    assert_true(player_scene != null, "Player.tscn must load cleanly")
    if player_scene == null:
        return
    var player := player_scene.instantiate()
    track(player)

    var car = player.get_node_or_null("Car")
    assert_true(car != null, "Player must have Car child")
    var glass := player.get_node_or_null("Car/Sounds/Crashes/CrashGlass") as AudioStreamPlayer
    var explosion_node := player.get_node_or_null("Car/Explosion")
    var explosion_sound := player.get_node_or_null("Car/Sounds/ExplosionSound")
    assert_true(glass != null, "CrashGlass AudioStreamPlayer must exist")
    assert_true(explosion_node == null, "Explosion AnimatedSprite2D must be removed")
    assert_true(explosion_sound == null, "ExplosionSound AudioStreamPlayer must be removed")
    if glass != null:
        assert_true(glass.stream != null, "CrashGlass stream must be assigned")
        assert_eq(glass.bus, &"Vehicle", "CrashGlass must be routed to Vehicle bus")

    if car != null and glass != null:
        var car_instance = _make_car()
        car_instance._crash_sounds_container = player.get_node_or_null("Car/Sounds/Crashes")
        car_instance._crash_glass_sound = glass
        var light_players: Array = car_instance._get_light_crash_players()
        assert_eq(light_players.size(), 3, "Light crash player pool should contain Crash1..3")
        assert_false(light_players.has(glass), "CrashGlass must be excluded from light crash player pool")


func _make_damage_visual():
    var dv_script := load("res://player/car_damage_visual.gd") as GDScript
    var dv = dv_script.new()
    var base_tex := load("res://player/car_one_white.png") as Texture2D
    dv.set_seed(1337)
    dv.setup(base_tex)
    return dv


func _image_opaque_bounds(img: Image) -> Dictionary:
    var min_x := img.get_width()
    var max_x := -1
    var min_y := img.get_height()
    var max_y := -1
    var opaque_count := 0
    for y in range(img.get_height()):
        for x in range(img.get_width()):
            if img.get_pixel(x, y).a > 0.5:
                opaque_count += 1
                min_x = mini(min_x, x)
                max_x = maxi(max_x, x)
                min_y = mini(min_y, y)
                max_y = maxi(max_y, y)
    return {
        "min_x": min_x,
        "max_x": max_x,
        "min_y": min_y,
        "max_y": max_y,
        "count": opaque_count,
    }


func _count_changed_pixels(a: Image, b: Image) -> int:
    var changed := 0
    for y in range(a.get_height()):
        for x in range(a.get_width()):
            if a.get_pixel(x, y) != b.get_pixel(x, y):
                changed += 1
    return changed


func test_damage_visual_coordinate_mapping() -> void:
    var player_scene := load("res://player/Player.tscn") as PackedScene
    var player := player_scene.instantiate()
    track(player)
    var sprite := player.get_node("Car/Sprite2D") as Sprite2D
    var dv_script := load("res://player/car_damage_visual.gd") as GDScript

    var front_px: Vector2 = dv_script.world_to_sprite_pixel(sprite, Vector2(0.0, -56.0))
    var rear_px: Vector2 = dv_script.world_to_sprite_pixel(sprite, Vector2(0.0, 53.0))
    var inward: Vector2 = dv_script.world_normal_to_sprite_inward(sprite, Vector2(0.0, 1.0))

    assert_true(front_px.distance_to(Vector2(33.0, 120.0)) < 1.5, "Front bumper should map near (33, 120), got %s" % front_px)
    assert_true(rear_px.distance_to(Vector2(33.0, 11.0)) < 1.5, "Rear bumper should map near (33, 11), got %s" % rear_px)
    assert_true(inward.distance_to(Vector2(0.0, -1.0)) < 0.05, "Front wall normal (0, 1) should map to inward (0, -1), got %s" % inward)


func _column_max_y(img: Image, x: int) -> int:
    for y in range(img.get_height() - 1, -1, -1):
        if img.get_pixel(x, y).a > 0.5:
            return y
    return -1


func test_damage_visual_localized_front_crumple() -> void:
    var dv = _make_damage_visual()
    var base_img: Image = dv.get_base_image()
    var base_bounds := _image_opaque_bounds(base_img)
    var base_center_y := _column_max_y(base_img, 32)

    dv.apply_impact(Vector2(32.0, 122.0), Vector2(0.0, -1.0), 42.0, 0.58)
    var img: Image = dv.get_working_image()
    var after_bounds := _image_opaque_bounds(img)
    var after_center_y := _column_max_y(img, 32)

    assert_true(after_center_y <= base_center_y - 2, "Heavy front hit should crumple front center edge inward: base=%s after=%s" % [base_center_y, after_center_y])
    assert_eq(int(after_bounds["min_y"]), int(base_bounds["min_y"]), "Front hit must not deform rear bumper")
    assert_gt(_count_changed_pixels(base_img, img), 120, "Heavy front hit should visibly alter body/lights/glass pixels")


func test_damage_visual_localized_side_dent() -> void:
    var dv = _make_damage_visual()
    var base_bounds := _image_opaque_bounds(dv.get_base_image())

    dv.apply_impact(Vector2(7.0, 62.0), Vector2(1.0, 0.0), 35.0, 0.65)
    var img: Image = dv.get_working_image()
    var after_bounds := _image_opaque_bounds(img)

    var left_mid_base := 64
    var left_mid_after := 64
    var right_mid_base := -1
    var right_mid_after := -1
    var base_img: Image = dv.get_base_image()
    for x in range(img.get_width()):
        if base_img.get_pixel(x, 62).a > 0.5:
            left_mid_base = mini(left_mid_base, x)
            right_mid_base = maxi(right_mid_base, x)
        if img.get_pixel(x, 62).a > 0.5:
            left_mid_after = mini(left_mid_after, x)
            right_mid_after = maxi(right_mid_after, x)

    assert_true(left_mid_after >= left_mid_base + 2, "Left side hit must dent left edge inward: base=%s after=%s" % [left_mid_base, left_mid_after])
    assert_eq(right_mid_after, right_mid_base, "Left side hit must leave right edge untouched")
    assert_eq(int(after_bounds["min_y"]), int(base_bounds["min_y"]), "Side hit must leave rear edge untouched")


func test_damage_visual_outline_preserved() -> void:
    var dv = _make_damage_visual()
    dv.apply_impact(Vector2(32.0, 122.0), Vector2(0.0, -1.0), 42.0, 0.4)
    dv.apply_impact(Vector2(7.0, 58.0), Vector2(1.0, 0.0), 30.0, 0.25)

    var img: Image = dv.get_working_image()
    var w := img.get_width()
    var h := img.get_height()
    var bad_borders := 0
    var outline := Color8(50, 60, 57, 255)
    for y in range(h):
        for x in range(w):
            var c := img.get_pixel(x, y)
            if c.a < 0.5:
                continue
            # Skip pure black tire pixels
            if c.r < 0.08 and c.g < 0.08 and c.b < 0.08:
                continue
            var is_border := (
                x == 0 or y == 0 or x == w - 1 or y == h - 1
                or img.get_pixel(x - 1, y).a < 0.5
                or img.get_pixel(x + 1, y).a < 0.5
                or img.get_pixel(x, y - 1).a < 0.5
                or img.get_pixel(x, y + 1).a < 0.5
            )
            if is_border and not c.is_equal_approx(outline):
                bad_borders += 1
    assert_eq(bad_borders, 0, "All non-tire border pixels must preserve dark outline color")


func test_damage_visual_totaled_wreck_keeps_car_visible() -> void:
    var dv = _make_damage_visual()
    var base_img: Image = dv.get_base_image()
    var base_bounds := _image_opaque_bounds(base_img)
    var base_center_y := _column_max_y(base_img, 32)
    dv.apply_totaled_wreck()
    var img: Image = dv.get_working_image()
    var after_bounds := _image_opaque_bounds(img)
    var after_center_y := _column_max_y(img, 32)

    var changed := _count_changed_pixels(base_img, img)
    assert_gt(changed, 400, "Totaled wreck must show unmistakable visual damage (>400 changed pixels), got %s" % changed)
    assert_gt(int(after_bounds["count"]), int(float(base_bounds["count"]) * 0.8), "Totaled car must retain >80%% of its silhouette")
    assert_true(after_center_y <= base_center_y - 2, "Totaled wreck must have crumpled front end: base=%s after=%s" % [base_center_y, after_center_y])


func test_player_status_scene_instantiates() -> void:
    var status_scene := load("res://gui/game_hud/player_status/PlayerStatus.tscn") as PackedScene
    assert_true(status_scene != null, "PlayerStatus.tscn must load cleanly")
    if status_scene == null:
        return
    var status_node := status_scene.instantiate()
    track(status_node)
    var health_bar := status_node.get_node_or_null("HBoxContainer/Health")
    var score_label := status_node.get_node_or_null("HBoxContainer/Score")
    var timer := status_node.get_node_or_null("Timer")
    assert_true(health_bar != null, "PlayerStatus must have HBoxContainer/Health")
    assert_true(score_label != null, "PlayerStatus must have HBoxContainer/Score")
    assert_true(timer != null, "PlayerStatus must have Timer")

    var status_script := load("res://gui/game_hud/player_status/player_status.gd") as GDScript
    assert_true(status_script != null, "player_status.gd must load cleanly")
    var status = status_script.new()
    track(status)
    status._health_bar = health_bar
    status._score_label = score_label
    status._score_anim_timer = timer

    status.setup(3)
    assert_eq(float(status._previous_health), 100.0, "setup() should reset _previous_health to 100.0")
    status.update_health(72.0)
    assert_eq(float(status._previous_health), 72.0, "update_health(72.0) should update _previous_health to 72.0")
