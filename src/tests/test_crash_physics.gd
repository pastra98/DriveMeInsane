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
    var explosion := player.get_node_or_null("Car/Sounds/ExplosionSound") as AudioStreamPlayer
    assert_true(glass != null, "CrashGlass AudioStreamPlayer must exist")
    assert_true(explosion != null, "ExplosionSound AudioStreamPlayer must exist")
    if glass != null:
        assert_true(glass.stream != null, "CrashGlass stream must be assigned")
        assert_eq(glass.bus, &"Vehicle", "CrashGlass must be routed to Vehicle bus")
    if explosion != null:
        assert_true(explosion.stream != null, "ExplosionSound stream must be assigned")
        assert_eq(explosion.bus, &"Vehicle", "ExplosionSound must be routed to Vehicle bus")

    if car != null and glass != null:
        var car_instance = _make_car()
        car_instance._crash_sounds_container = player.get_node_or_null("Car/Sounds/Crashes")
        car_instance._crash_glass_sound = glass
        var light_players: Array = car_instance._get_light_crash_players()
        assert_eq(light_players.size(), 3, "Light crash player pool should contain Crash1..3")
        assert_false(light_players.has(glass), "CrashGlass must be excluded from light crash player pool")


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
