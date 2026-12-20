# Godot 3 -> Godot 4.8 Migration Notes

This document summarizes the migration of **Drive me insane** from Godot 3 to **Godot 4.8-stable**, including what Godot's automatic 3->4 converter handled, what it missed or broke, the difficulties encountered, and how the project was validated using the `godot-ai` MCP server.

## Starting State
- Branch: `ai-assisted-godot4-upgrade` (off `07f2103 ignore addons (godot ai)`).
- Godot's built-in 3->4 converter had already been run once, leaving modified files across `src/` (`.import` files updated to `uid://` and `.godot/imported/`, some GDScript keywords updated like `onready` -> `@onready`, `export` -> `@export`, `connect(...)` -> `Callable(...)`, `yield` -> `await`, `instance()` -> `instantiate()`).
- `.gitignore` previously only listed `src/.import` and `src/addons`, leaving `src/.godot/`, `.vscode/`, and `src/.vscode/` untracked.
- Two immediate editor errors appeared on startup:
  - `Tween: Tween can't be created directly. Use create_tween() method.`
  - `_instantiate: Node Tween of type Tween cannot be created. A placeholder will be created instead.`

## Fixes Applied

### 1. `.gitignore` & Repository Hygiene
- Updated [`.gitignore`](.gitignore) to exclude `src/.godot/`, `.godot/`, `src/.import/`, `src/addons/`, `.vscode/`, `src/.vscode/`, and common Godot/OS build junk (`.mono/`, `data_*/`, `*.translation`, `*.tmp`, `*.bak`, `.DS_Store`, `Thumbs.db`).
- Kept `.import` and `.uid` sidecar files tracked per Godot 4.4+ best practices.

### 2. Project Settings & Pixel-Art Rendering (`src/project.godot`)
- Set `window/size/viewport_width=1024`, `window/size/viewport_height=600`, and updated `window/stretch/mode` from `"2d"` to `"canvas_items"`.
- Removed legacy Godot 3 keys `environment/defaults/default_environment="res://default_env.tres"` and `quality/driver/driver_name="GLES2"`.
- Set `textures/canvas_textures/default_texture_filter=0` (Nearest) for crisp pixel art.
- Reimported `src/gui/fonts/Pixellari.ttf` with `antialiasing=0` via `filesystem_manage(op="import_set")` so pixel fonts render sharply without blur.
- **Note:** The `godot_ai` plugin/autoload entries (`_mcp_game_helper` and `res://addons/godot_ai/plugin.cfg`) remain in `src/project.godot` so the live editor/MCP session stays functional (`src/addons/` itself is gitignored).

### 3. `TileSet` & `TileMap` Conversion (`tileset.tres` & `Map.tscn`)
- Godot 4.8 opened the old `tileset.tres` and `Map.tscn` with **zero errors**, yet rendered **0 tiles** (a completely blank grey viewport) because the Godot 3 `TileSet` format and `TileMap` `format=1` `PoolIntArray` data are silently ignored.
- Wrote a temporary headless Godot 4.8 converter script (kept in the scratch directory outside the repo so the working tree stayed clean) that:
  - Built a native Godot 4 `TileSet` (`format=3`) with `tile_size = Vector2i(64, 64)`, physics layer 0 (`collision_layer = 1`, `collision_mask = 1`), and a `TileSetAtlasSource` referencing `res://environment/tilemaps/tilemap_final.png` covering all 18 used tile IDs (`0..14, 22..24`), with full-tile collision polygons (`[-32,-32]`..`[32,32]`) on the 10 solid tile IDs (`7..14, 23, 24`).
  - Decoded all 22,150 cells from Godot 3's `PoolIntArray` (`Structures`: 13,483 cells; `Shrubs`: 8,667 cells), unpacking signed 16-bit `(x, y)` coordinates and bit-packed orientation flags (`flip_h` = bit 29, `flip_v` = bit 30, `transpose` = bit 31) into native Godot 4 `TileMapLayer` nodes (`format=4`, persistent `static_env` group, attached `res://environment/levels/level.gd`).
- Visual verification on the scrolling main menu background confirmed all road markings, sidewalks, shrubs, and rotated/flipped roof corners match the original Godot 3 game.

### 4. Tweens Removed as Scene Nodes
- Removed `[node name="Tween" type="Tween"]` from `src/audio/MusicPlayer.tscn` and `src/environment/menu_background/MenuBackground.tscn`.
- Rewrote `src/audio/music_player.gd` to manage music fade-in/fade-out with `create_tween()`, killing any running fade before starting a new one.
- Rewrote `src/environment/menu_background/background_level.gd` to use a looping `create_tween().set_loops()`.

### 5. Fonts & Theme
- Godot 3 `DynamicFont`/`DynamicFontData` `.tres` files had been converted to `type="FontFile"` while keeping incompatible `font_path`, `font_data`, and `size` properties.
- Replaced all references across `pixel_theme.tres` and every GUI scene with direct references to `res://gui/fonts/Pixellari.ttf` plus explicit `theme_override_font_sizes/*` (and `default_font_size = 24` in `pixel_theme.tres`), then deleted the 5 obsolete wrappers (`pixellari.tres`, `pixellari_16.tres`, `pixellari_24.tres`, `pixellari_48.tres`, `pixellari_56.tres`).

### 6. GDScript 4 Fixes
- `src/environment/levels/level.gd`: changed typed `@export var ...: int = null` to `= 0` (and typed `unlocks_passengers: Array = []`), replaced Godot 3 `get_property_list()` `usage == 8199` check with a clean `push_warning()`, and detached `Stopsigns` (`remove_child`) before `queue_free()` in `restart_level()` so the recreated node keeps its name.
- `src/gui/main_menu/level_picker/level_picker.gd`: replaced `DirAccess.new()` + `dir.open()` with `DirAccess.open()`, sorted level numbers ascending (`1..5`), and replaced `String(lvl_nr)` with `str(lvl_nr)`.
- `src/gui/gui_manager.gd`: replaced `AcceptDialog.popup_hide` with a `while is_instance_valid(tutorial) and tutorial.visible: await tutorial.visibility_changed` loop, fixed `Array.slice(n_unlock_pass, -1)` -> `slice(n_unlock_pass)` (Godot 4 `slice` end index is exclusive, which would have dropped the last unlocked passenger), and added `remove_child(child)` before `queue_free()` in `clear_control_children()`.
- `src/gui/game_hud/player_status/player_status.gd`: replaced `FullRageTutorial.popup_hide` with the same `visibility_changed` loop.
- `src/gui/game_hud/game_hud.gd`: updated `ceil` -> `ceili`, simplified `cur_t % 60 % 60`, and guarded `is_instance_valid(player)` when updating the speedometer needle with `clampf`.
- `src/gui/before_level/passenger_picker/car_seat/car_seat.gd`: removed unused broken `@onready var button_container = $VBoxContainer`.
- `src/player/smoke.gd`: replaced removed `scale_amount` property with `scale_amount_min` / `scale_amount_max` and `lerpf`/`clampf`.
- `src/player/car.gd`: switched `lerp` -> `lerpf` with explicit float args, and changed `destr_obj.destroy()` to `destr_obj.call_deferred("destroy")` (see physics flush bug below).
- `src/environment/destructibles/base_destructable.gd`: typed `@export var fragment_pics: Array[Texture2D] = []`, added `if not is_inside_tree(): return` after `await`, and changed `$"Fragments".add_child(rb)` to `$"Fragments".call_deferred("add_child", rb)`.
- `src/passengers/passenger.gd`: guarded cooldown timer creation with `has_method("cooldown_over")` and signal connection with `has_signal("change_insanity")`.
- `src/passengers/effects/all_gas_no_brakes.gd`: changed `_on_new_insanity(new_insanity: int, ...)` -> `float` to match `Passenger.new_insanity`.
- `src/passengers/effects/HatesRed.gd`: fixed missing `cooldown = cooldown_time` assignment in `_init()`.
- `src/passengers/effects/too_close.gd`: doubled `capsule_shape.height` (`20` -> `40 * coll_size_mult`) to match Godot 4 total-height `CapsuleShape2D` semantics.
- `src/passengers/effects/insanity_scream.gd` & `relaxation_fart.gd`: added `if not is_inside_tree(): return` after `await get_tree().create_timer(...).timeout`.

### 7. Scene & Resource Fixes
- `src/player/Player.tscn`:
  - `Camera2D`: `current = true` -> `enabled = true`, inverted `zoom = Vector2(2, 2)` -> `Vector2(0.5, 0.5)`.
  - `Car`: `collision_mask = 2147483648` -> `1`.
  - `CapsuleShape2D`: `height = 166.8` -> `213.2` (Godot 4 total height = Godot 3 height + `2 * radius`).
  - `Smoke` (`CPUParticles2D`): migrated `initial_velocity`/`scale_amount`/`hue_variation_random` to Godot 4 `*_min`/`*_max`.
  - `Explosion` (`AnimatedSprite2D`): `frames` -> `sprite_frames`, updated `SpriteFrames` frames array to `{ "duration": 1.0, "texture": ... }` dicts with `loop = false`.
- `src/environment/destructibles/BaseDestructible.tscn`: migrated `CPUParticles2D` `initial_velocity` and `scale_amount` to `*_min`/`*_max`.
- `src/environment/destructibles/stopsign/StopSign.tscn`: typed `fragment_pics = Array[Texture2D]([...])`.
- `src/environment/menu_background/MenuBackground.tscn`: `Camera2D` `current = true` -> `enabled = true`.
- `src/gui/game_hud/passenger_window/go_blue_anim.tres` & `go_red_anim.tres`: updated animation tracks from `:bbcode_text` to `:text`.
- GUI scenes (`MainMenu`, `LevelPicker`, `BeforeLevel`, `LevelInfo`, `PassengerPicker`, `CarSeat`, `PassengerCard`, `GameHUD`, `PassengerWindow`, `PlayerStatus`, `GameOver`, `PassengerUnlocks`):
  - Removed duplicate plain-text `text =` lines that were overwriting BBCode `text =` values.
  - Replaced `align`/`valign` with `horizontal_alignment`/`vertical_alignment`.
  - Replaced `expand = true` with `expand_mode = 1` (`TextureRect`) or `ignore_texture_size = true` + `stretch_mode = 0` (`TextureButton`).
  - Fixed `Shortcut` resources (`shortcut =` -> `events = [...]`) and updated Godot 3 `KEY_ENTER` `16777221` -> `4194309`.
  - Fixed `GameHUD.tscn` `Speedometer/Needle` `rotation = -85.0` (degrees read as radians) -> `-1.48353`.
  - Updated `AcceptDialog` tutorials & credits: `window_title` -> `title = " "` (prevents Godot 4 default `"Alert!"` title), explicit `size = Vector2i(...)`, `unresizable = false`, `fit_content_height` -> `fit_content = true`, full-rect anchors on child `RichTextLabel`, and swapped `[b][center]...[/center][/b]` -> `[center][b]...[/b][/center]`.
  - Removed dead signal connections in `PassengerCard.tscn` and `PassengerUnlocks.tscn`.

## Difficulties & Surprises Encountered
1. **Silent `TileSet`/`TileMap` data loss:** Godot 4.8 opened `Map.tscn` and `tileset.tres` with zero errors or warnings, yet dropped all tiles. Only opening the scene and inspecting the viewport exposed it.
2. **`TileSet` source order requirement:** In the headless converter script, calling `TileData.add_collision_polygon(0)` before `TileSet.add_source(source, 0)` failed with `Index p_layer_id = 0 is out of bounds (physics.size() = 0)`. Moving `add_source()` before creating collision polygons fixed it.
3. **Headless `_init()` autoload ordering:** Loading `level.gd` inside a headless `SceneTree._init()` failed compilation because autoload `GuiManager` was not yet registered. Saving `Map.tscn` without the script first and adding the `ext_resource` script line to the header avoided the issue cleanly.
4. **Untyped `@export` missed by static scan:** `base_destructable.gd`'s `@export var fragment_pics # (Array, Texture2D)` wasn't caught until `filesystem_manage(op="scan")` reported a parse error.
5. **Editor scene tab caching:** Calling `scene_open(path="res://environment/tilemaps/Map.tscn", force_reload=true)` while switching from another scene tab returned `reloaded_from_disk: false` and kept the stale Godot 3 `TileMap` in memory; calling it again once `Map.tscn` was already the active tab properly reloaded it as `TileMapLayer`.
6. **Stop-sign physics flush error caught by live driving:** Driving into a stop sign via MCP triggered 12 runtime errors: `Can't change this state while flushing queries` at `base_destructable.gd:21 @ destroy`, because `car.gd` called `destroy()` synchronously from `_integrate_forces()` and `destroy()` called `add_child()` on `Fragments`. Using `call_deferred()` in both places resolved it.
7. **`CapsuleShape2D.height` semantics:** Godot 4 changed `height` from cylinder length to total height including both end caps. Visually inspecting the car against a roof corner in `editor_screenshot` revealed the front bumper poking slightly in; updating `height` from `166.8` to `213.2` restored the exact Godot 3 hitbox length.
8. **`AcceptDialog` default title & BBCode tag nesting:** Setting `title = ""` on `AcceptDialog` fell back to `"Alert!"` in Godot 4; changing it to `" "` removed it. Swapping `[b][center]...[/center][/b]` to `[center][b]...[/b][/center]` fixed heading centering on tutorial dialogs.

## Validation Summary (`godot-ai` MCP)
- [x] `Map.tscn` reloaded cleanly as `TileMapLayer` in the editor (`Structures` + `Shrubs`)
- [x] Game launches cleanly with `helper_live = true` and zero boot errors
- [x] Main Menu verified visually: scrolling pixel-art map background with all roof/road flips & transposes intact, rainbow waving Pixellari title, ordered Level buttons `1..5` (only `1` unlocked), mute button rendered
- [x] Level 1 `BeforeLevel` verified visually: `PickerTutorial` popup displays centered heading with no `"Alert!"` title and dismisses via `Enter`; Bob card, `LevelInfo`, 3 seats, and `Start Level!` enable/disable state all match the original Godot 3 screenshot
- [x] Gameplay start verified visually: `BeforeStartTutorial` pops up while paused and dismisses via `Enter`, 3-2-1 countdown runs into `1:00` timer, camera zoom (`0.5, 0.5`) matches original gameplay framing
- [x] Live driving verified: `input_sequence` drives, steers, emits exhaust smoke, moves speedometer needle, fills Bob's insanity bar (`InsanityBar.value` advancing via `TooFastSensibility`), collides with `TileMapLayer` walls (`Health` decreases to explosion), and destroys stop signs
- [x] `GameOver` (`"Lvl failed!"`) and `restart_level()` verified cleanly (Bob remains seated and `Start Level!` enabled on restart)
- [x] Post-fix smoke run verified clean in game and editor logs (0 runtime errors from the latest run)
- [ ] Level completion / `PassengerUnlocks` screen (`Martha` + `Juan`) and Level 2 transition — skipped per user request to wrap up the migration without playing through the full level
