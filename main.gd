extends Node2D

enum GameState { TITLE, READY, RUNNING, REWARD, GAME_OVER }

const VIEW_SIZE := Vector2(1152.0, 648.0)
const PLAYER_X := 230.0
const PLAYER_RADIUS := 19.0
const PLAYER_GROUND_OFFSET := 34.0
const GRAVITY := 1550.0
const JUMP_SPEEDS := [570.0, 620.0, 670.0, 720.0]
const BASE_SPEED := 340.0
const INVINCIBLE_TIME := 1.15
const NORMAL_COLOR := Color("#e9f0f7")
const RARE_COLOR := Color("#b9e3ff")
const VERY_RARE_COLOR := Color("#ffd76a")
const GAME_FONT: FontFile = preload("res://fonts/NotoSansCJKjp-VF.ttf")
const RIDER_TEXTURE: Texture2D = preload("res://assets/player/rider.png")
const CUSTOMER_TEXTURE: Texture2D = preload("res://assets/destination/customer.png")
const HOUSE_TEXTURE: Texture2D = preload("res://assets/destination/house.png")
const DESERT_CUSTOMER_TEXTURE: Texture2D = preload("res://assets/destination/desert_customer.png")
const DESERT_HOUSE_TEXTURE: Texture2D = preload("res://assets/destination/desert_house.png")
const CAVE_CUSTOMER_TEXTURE: Texture2D = preload("res://assets/destination/cave_customer.png")
const CAVE_HOUSE_TEXTURE: Texture2D = preload("res://assets/destination/cave_house.png")
const ROCK_TEXTURE: Texture2D = preload("res://assets/obstacles/rock.png")
const BIRD_TEXTURE: Texture2D = preload("res://assets/obstacles/bird.png")
const BARRIER_TEXTURE: Texture2D = preload("res://assets/obstacles/barrier.png")
const VULTURE_TEXTURE: Texture2D = preload("res://assets/obstacles/vulture.png")
const CRYSTAL_TEXTURE: Texture2D = preload("res://assets/obstacles/crystal.png")
const BAT_TEXTURE: Texture2D = preload("res://assets/obstacles/bat.png")
const RESIDENTIAL_BG: Texture2D = preload("res://assets/backgrounds/residential.png")
const DESERT_BG: Texture2D = preload("res://assets/backgrounds/desert.png")
const CAVE_BG: Texture2D = preload("res://assets/backgrounds/cave.png")
const RESIDENTIAL_GROUND: Texture2D = preload("res://assets/ground/residential.png")
const DESERT_GROUND: Texture2D = preload("res://assets/ground/desert.png")
const CAVE_GROUND: Texture2D = preload("res://assets/ground/cave.png")
const TITLE_MUSIC: AudioStreamWAV = preload("res://audio/title.wav")
const DELIVERY_MUSIC: AudioStreamMP3 = preload("res://audio/little_adventure.mp3")
const JUMP_SE: AudioStreamWAV = preload("res://audio/jump.wav")
const DAMAGE_SE: AudioStreamWAV = preload("res://audio/damage.wav")
const CLICK_SE: AudioStreamWAV = preload("res://audio/click.wav")
const SUCCESS_SE: AudioStreamWAV = preload("res://audio/success.wav")
const GAME_OVER_SE: AudioStreamWAV = preload("res://audio/gameover.wav")

var state: GameState = GameState.TITLE
var mode := "delivery"
var rng := RandomNumberGenerator.new()

var stage := 1
var deliveries := 0
var best_deliveries := 0
var best_distance := 0.0
var stage_start_x := 0.0
var stage_goal_x := 8500.0
var scroll_x := 0.0
var total_distance := 0.0
var generated_until := 0.0
var biome := "住宅街"
var next_biome_at := 5000.0
var speed := BASE_SPEED

var max_health := 3
var health := 3
var jump_level := 0
var has_double_jump := false
var has_float := false
var float_level := 0
var obstacle_guard := false
var fall_guard := false
var delivery_bonus := false

var player_y := 420.0
var velocity_y := 0.0
var on_ground := true
var double_jump_used := false
var floating_time := 0.0
var invincible := 0.0

var terrain: Array[Dictionary] = []
var obstacles: Array[Dictionary] = []
var reward_options: Array[Dictionary] = []
var message := ""
var message_time := 0.0
var visual_time := 0.0
var bold_game_font := FontVariation.new()
var music_player := AudioStreamPlayer.new()
var title_music: AudioStreamWAV
var delivery_music: AudioStreamMP3


func _ready() -> void:
	rng.randomize()
	bold_game_font.base_font = GAME_FONT
	bold_game_font.variation_opentype = {"wght": 800}
	bold_game_font.variation_embolden = 0.45
	title_music = TITLE_MUSIC.duplicate()
	delivery_music = DELIVERY_MUSIC.duplicate()
	title_music.loop_mode = AudioStreamWAV.LOOP_FORWARD
	delivery_music.loop = true
	delivery_music.loop_offset = 0.0
	# Generated files are 16-bit stereo: four bytes make one audio frame.
	# Web exports need an explicit loop end; zero can become a one-frame click loop.
	title_music.loop_begin = 0
	title_music.loop_end = int(title_music.data.size() / 4.0)
	music_player.volume_db = -10.0
	add_child(music_player)
	_play_music(title_music)
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	visual_time += delta
	if message_time > 0.0:
		message_time -= delta
	if state == GameState.RUNNING:
		_update_running(delta)
	queue_redraw()


func _play_music(stream: AudioStream) -> void:
	music_player.pitch_scale = 1.0
	music_player.volume_db = -10.0
	if music_player.stream == stream and music_player.playing:
		return
	music_player.stream = stream
	music_player.play()


func _start_stage_music() -> void:
	# Web Audioの自動再生制限を、ステージ開始のキー／クリック操作で確実に解除する。
	music_player.stop()
	music_player.stream = delivery_music
	music_player.pitch_scale = 1.0
	music_player.volume_db = -12.0
	music_player.play()


func _play_sfx(stream: AudioStreamWAV, volume_db := -2.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		state = GameState.TITLE
		_play_music(title_music)
		queue_redraw()
		return

	if state == GameState.TITLE:
		if event is InputEventKey and event.pressed and event.keycode == KEY_E:
			_start_game("endless")
		elif event is InputEventMouseButton and event.pressed:
			_play_sfx(CLICK_SE, -4.0)
			if Rect2(650.0, 420.0, 410.0, 86.0).has_point(event.position):
				_start_game("endless")
			elif Rect2(650.0, 310.0, 410.0, 92.0).has_point(event.position):
				_start_game("delivery")
		elif event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
			_start_game("delivery")
	elif state == GameState.READY:
		if event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
			if event is InputEventMouseButton:
				_play_sfx(CLICK_SE, -4.0)
			_start_stage_music()
			state = GameState.RUNNING
			message = "配達スタート！" if mode == "delivery" else "エンドレスラン！"
			message_time = 1.5
	elif state == GameState.RUNNING:
		if event.is_action_pressed("jump"):
			_try_jump()
	elif state == GameState.REWARD:
		var choice := _choice_from_event(event)
		if choice >= 0:
			_play_sfx(CLICK_SE, -4.0)
			_choose_reward(choice)
	elif state == GameState.GAME_OVER:
		if event is InputEventMouseButton and event.pressed:
			if Rect2(365.0, 456.0, 422.0, 70.0).has_point(event.position):
				_play_sfx(CLICK_SE, -4.0)
				_start_game(mode)
			elif Rect2(365.0, 542.0, 422.0, 56.0).has_point(event.position):
				_play_sfx(CLICK_SE, -4.0)
				state = GameState.TITLE
				_play_music(title_music)
		elif event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
			_start_game(mode)
		elif event is InputEventKey and event.pressed and event.keycode == KEY_T:
			state = GameState.TITLE
			_play_music(title_music)


func _choice_from_event(event: InputEvent) -> int:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_1:
			return 0
		if event.keycode == KEY_2:
			return 1
		if event.keycode == KEY_3:
			return 2
	if event is InputEventMouseButton and event.pressed:
		for i in reward_options.size():
			var rect := Rect2(90.0 + i * 325.0, 215.0, 300.0, 300.0)
			if rect.has_point(event.position):
				return i
	return -1


func _start_game(new_mode: String) -> void:
	_start_stage_music()
	mode = new_mode
	state = GameState.RUNNING
	stage = 1
	deliveries = 0
	scroll_x = 0.0
	generated_until = 0.0
	stage_start_x = 0.0
	stage_goal_x = 8500.0
	next_biome_at = 5000.0
	speed = BASE_SPEED
	total_distance = 0.0
	max_health = 3
	health = 3
	jump_level = 0
	has_double_jump = false
	has_float = false
	float_level = 0
	obstacle_guard = false
	fall_guard = false
	delivery_bonus = false
	invincible = 0.0
	terrain.clear()
	obstacles.clear()
	biome = _random_biome("")
	_generate_initial_world()
	var ground := _ground_at(PLAYER_X)
	player_y = (ground if ground >= 0.0 else 470.0) - PLAYER_GROUND_OFFSET
	velocity_y = 0.0
	on_ground = true
	double_jump_used = false
	floating_time = 0.0
	state = GameState.READY
	message = ""
	message_time = 0.0


func _generate_initial_world() -> void:
	terrain.append({"x1": 0.0, "x2": 850.0, "y1": 500.0, "y2": 500.0})
	generated_until = 850.0
	_generate_ahead()


func _update_running(delta: float) -> void:
	invincible = maxf(0.0, invincible - delta)
	var travel := speed * delta
	scroll_x += travel
	total_distance += travel
	if mode == "endless":
		speed = minf(BASE_SPEED * 1.5, BASE_SPEED * (1.0 + total_distance / 500000.0))
		best_distance = maxf(best_distance, total_distance / 10.0)
		if scroll_x >= next_biome_at:
			biome = _random_biome(biome)
			next_biome_at += 5000.0
	else:
		speed = minf(BASE_SPEED * 1.5, BASE_SPEED * (1.0 + total_distance / 500000.0))

	_generate_ahead()
	_update_player_vertical(delta)
	_check_obstacles()
	_cleanup_world()

	if mode == "delivery" and PLAYER_X + scroll_x >= stage_goal_x:
		_complete_delivery()


func _update_player_vertical(delta: float) -> void:
	var was_grounded := on_ground
	var previous_wheel_bottom := player_y + PLAYER_GROUND_OFFSET
	var can_float_now := has_float and Input.is_action_pressed("jump")
	if has_double_jump:
		can_float_now = can_float_now and double_jump_used
	else:
		can_float_now = can_float_now and not on_ground

	var max_float := 0.32 + float_level * 0.18
	if can_float_now and floating_time < max_float and velocity_y >= -80.0:
		floating_time += delta
		velocity_y = minf(velocity_y, 38.0)
	else:
		velocity_y += GRAVITY * delta

	player_y += velocity_y * delta
	var world_x := scroll_x + PLAYER_X
	var ground := _ground_at(world_x)
	var wheel_bottom := player_y + PLAYER_GROUND_OFFSET
	var follows_slope := ground >= 0.0 and was_grounded and wheel_bottom <= ground + 14.0
	var crossed_surface := ground >= 0.0 and previous_wheel_bottom <= ground + 2.0 and wheel_bottom >= ground
	if follows_slope or (crossed_surface and velocity_y >= 0.0):
		player_y = ground - PLAYER_GROUND_OFFSET
		velocity_y = 0.0
		on_ground = true
		double_jump_used = false
		floating_time = 0.0
	else:
		on_ground = false

	if player_y > VIEW_SIZE.y + 90.0:
		_handle_fall()


func _try_jump() -> void:
	if on_ground:
		velocity_y = -JUMP_SPEEDS[jump_level]
		on_ground = false
		double_jump_used = false
		floating_time = 0.0
		_play_sfx(JUMP_SE)
	elif has_double_jump and not double_jump_used:
		velocity_y = -565.0
		double_jump_used = true
		floating_time = 0.0
		_play_sfx(JUMP_SE)


func _handle_fall() -> void:
	if fall_guard:
		fall_guard = false
		var world_x := scroll_x + PLAYER_X
		var landing_x := _next_safe_x(world_x)
		scroll_x = landing_x - PLAYER_X
		var ground := _ground_at(landing_x)
		player_y = ground - PLAYER_GROUND_OFFSET
		velocity_y = -260.0
		invincible = 1.5
		message = "落下無視！ 穴の向こうから復帰！"
		message_time = 2.0
	else:
		_game_over("落とし穴に落ちた！")


func _next_safe_x(from_x: float) -> float:
	var probe := from_x + 50.0
	while probe < generated_until:
		if _ground_at(probe) >= 0.0 and _ground_at(probe + 90.0) >= 0.0:
			return probe + 30.0
		probe += 25.0
	return from_x + 250.0


func _check_obstacles() -> void:
	if invincible > 0.0:
		return
	var player_world_x := scroll_x + PLAYER_X
	for obstacle in obstacles:
		if obstacle.get("hit", false):
			continue
		var dx: float = absf(obstacle.x - player_world_x)
		var dy: float = absf(obstacle.y - player_y)
		if dx < PLAYER_RADIUS + obstacle.radius and dy < PLAYER_RADIUS + obstacle.radius:
			obstacle.hit = true
			if obstacle_guard:
				obstacle_guard = false
				invincible = 0.8
				message = "障害物無視を使用！"
				message_time = 1.5
			else:
				health -= 1
				_play_sfx(DAMAGE_SE, -7.0)
				invincible = INVINCIBLE_TIME
				velocity_y = -260.0
				message = "ダメージ！"
				message_time = 1.0
				if health <= 0:
					_game_over("体力がなくなった！")
			return


func _complete_delivery() -> void:
	state = GameState.REWARD
	music_player.pitch_scale = 0.94
	music_player.volume_db = -15.0
	_play_sfx(SUCCESS_SE, -1.0)
	deliveries += 1
	best_deliveries = maxi(best_deliveries, deliveries)
	reward_options = _make_reward_choices(delivery_bonus)
	delivery_bonus = false


func _choose_reward(index: int) -> void:
	if index < 0 or index >= reward_options.size():
		return
	var reward: Dictionary = reward_options[index]
	_apply_reward(reward.id)
	stage += 1
	biome = _random_biome(biome)
	_prepare_next_stage()
	_play_music(delivery_music)
	music_player.volume_db = -13.0
	state = GameState.READY
	message = reward.name + " を獲得！"
	message_time = 0.0


func _prepare_next_stage() -> void:
	scroll_x = 0.0
	generated_until = 0.0
	stage_start_x = 0.0
	stage_goal_x = 8500.0 * (1.0 + (stage - 1) * 0.16)
	terrain.clear()
	obstacles.clear()
	_generate_initial_world()
	var ground := _ground_at(PLAYER_X)
	player_y = (ground if ground >= 0.0 else 470.0) - PLAYER_GROUND_OFFSET
	velocity_y = 0.0
	on_ground = true
	double_jump_used = false
	floating_time = 0.0
	invincible = 0.0


func _apply_reward(id: String) -> void:
	match id:
		"health":
			if health >= max_health:
				max_health += 1
				health = max_health
			else:
				health = max_health
		"jump":
			jump_level = mini(3, jump_level + 1)
		"obstacle_guard":
			obstacle_guard = true
		"fall_guard":
			fall_guard = true
		"delivery_bonus":
			delivery_bonus = true
		"double_jump":
			has_double_jump = true
		"float":
			has_float = true
		"float_extend":
			float_level = mini(3, float_level + 1)


func _make_reward_choices(force_rare: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var available := _available_rewards()
	var attempts := 0
	while result.size() < 3 and attempts < 100:
		attempts += 1
		var rarity := "rare" if force_rare else _roll_rarity()
		var pool: Array[Dictionary] = []
		for item in available:
			if item.rarity == rarity and not _contains_reward(result, item.id):
				pool.append(item)
		if pool.is_empty() and force_rare:
			for item in available:
				if item.rarity == "uncommon" and not _contains_reward(result, item.id):
					pool.append(item)
		if pool.is_empty():
			continue
		result.append(pool[rng.randi_range(0, pool.size() - 1)])

	if result.size() < 3:
		for item in available:
			if result.size() >= 3:
				break
			if not _contains_reward(result, item.id):
				result.append(item)
	return result


func _available_rewards() -> Array[Dictionary]:
	var health_name := "最大体力＋1" if health >= max_health else "体力を全回復"
	var rewards: Array[Dictionary] = [
		{"id": "health", "name": health_name, "description": "無傷なら上限増加／負傷中なら全回復", "rarity": "normal"},
	]
	if jump_level < 3:
		rewards.append({"id": "jump", "name": "ジャンプ力アップ", "description": "通常ジャンプが高くなる（最大3段階）", "rarity": "normal"})
	if not obstacle_guard:
		rewards.append({"id": "obstacle_guard", "name": "障害物無視", "description": "地上・空中の接触を1回無効化", "rarity": "normal"})
	if not fall_guard:
		rewards.append({"id": "fall_guard", "name": "落下無視", "description": "落下時に穴の向こう側から復帰", "rarity": "uncommon"})
	if not delivery_bonus:
		rewards.append({"id": "delivery_bonus", "name": "配達ボーナス", "description": "次の配達成功後はレア報酬3択", "rarity": "uncommon"})
	if not has_double_jump:
		rewards.append({"id": "double_jump", "name": "2段ジャンプ", "description": "空中でもう一度ジャンプできる", "rarity": "rare"})
	if not has_float:
		rewards.append({"id": "float", "name": "空中浮遊", "description": "ジャンプ後の長押しで少し浮遊", "rarity": "rare"})
	elif float_level < 3:
		rewards.append({"id": "float_extend", "name": "浮遊時間延長", "description": "空中にとどまれる時間が延びる", "rarity": "rare"})
	return rewards


func _roll_rarity() -> String:
	var roll := rng.randf()
	if roll < 0.70:
		return "normal"
	if roll < 0.90:
		return "uncommon"
	return "rare"


func _contains_reward(items: Array[Dictionary], id: String) -> bool:
	for item in items:
		if item.id == id:
			return true
	return false


func _generate_ahead() -> void:
	var generation_target := scroll_x + VIEW_SIZE.x + 900.0
	if mode == "delivery":
		generation_target = minf(generation_target, stage_goal_x)
	while generated_until < generation_target:
		var prev_y: float = terrain[-1].y2 if not terrain.is_empty() else 500.0
		var progress_difficulty := clampf(scroll_x / maxf(stage_goal_x, 1.0), 0.0, 1.0)
		var gap_chance := minf(0.29, 0.065 + deliveries * 0.008 + progress_difficulty * 0.08)
		var distance_to_goal := stage_goal_x - generated_until
		var near_delivery_goal := mode == "delivery" and distance_to_goal < 1050.0
		var make_gap := generated_until > 1000.0 and not near_delivery_goal and rng.randf() < gap_chance
		if make_gap:
			var gap_width := rng.randf_range(105.0, minf(235.0, 145.0 + deliveries * 5.0))
			generated_until += gap_width

		var length := rng.randf_range(260.0, 540.0)
		if mode == "delivery":
			length = minf(length, stage_goal_x - generated_until)
		if length <= 0.0:
			break
		var height_step := 38.0 + minf(24.0, deliveries * 2.4) + progress_difficulty * 14.0
		var slope_direction := rng.randi_range(-1, 1)
		if slope_direction == 0 and rng.randf() < 0.68:
			slope_direction = -1 if rng.randf() < 0.5 else 1
		var y_change := 0.0 if near_delivery_goal else slope_direction * height_step * rng.randf_range(0.72, 1.12)
		var new_y := clampf(prev_y + y_change, 365.0, 555.0)
		var segment := {
			"x1": generated_until,
			"x2": generated_until + length,
			"y1": prev_y,
			"y2": new_y
		}
		terrain.append(segment)

		var obstacle_chance := minf(0.91, 0.64 + deliveries * 0.012 + progress_difficulty * 0.12)
		var safe_goal_approach := mode == "delivery" and stage_goal_x - generated_until < 720.0
		if generated_until > 900.0 and length > 300.0 and not safe_goal_approach and rng.randf() < obstacle_chance:
			var obstacle_x := generated_until + rng.randf_range(140.0, length - 110.0)
			var aerial := rng.randf() < 0.34
			var slope_t := (obstacle_x - generated_until) / length
			var surface_y: float = lerpf(prev_y, new_y, slope_t)
			var obstacle_y := surface_y - (rng.randf_range(90.0, 150.0) if aerial else 21.0)
			obstacles.append({
				"x": obstacle_x,
				"y": obstacle_y,
				"radius": 21.0 if aerial else 25.0,
				"kind": "bird" if aerial else "rock",
				"hit": false
			})
		generated_until += length


func _cleanup_world() -> void:
	while terrain.size() > 2 and terrain[0].x2 < scroll_x - 250.0:
		terrain.pop_front()
	while obstacles.size() > 0 and obstacles[0].x < scroll_x - 250.0:
		obstacles.pop_front()


func _ground_at(world_x: float) -> float:
	for segment in terrain:
		if world_x >= segment.x1 and world_x <= segment.x2:
			var t: float = inverse_lerp(segment.x1, segment.x2, world_x)
			return lerpf(segment.y1, segment.y2, t)
	return -1.0


func _random_biome(except: String) -> String:
	var biomes := ["住宅街", "砂漠", "洞窟"]
	if except in biomes:
		biomes.erase(except)
	return biomes[rng.randi_range(0, biomes.size() - 1)]


func _game_over(reason: String) -> void:
	state = GameState.GAME_OVER
	message = reason
	music_player.pitch_scale = 0.82
	music_player.volume_db = -17.0
	_play_sfx(GAME_OVER_SE, -3.0)
	if mode == "endless":
		best_distance = maxf(best_distance, total_distance / 10.0)


func _draw() -> void:
	if state == GameState.TITLE:
		_draw_title()
		return
	var gameplay_zoom := 1.2
	var zoom_pivot := Vector2(PLAYER_X, 360.0)
	draw_set_transform(zoom_pivot * (1.0 - gameplay_zoom), 0.0, Vector2(gameplay_zoom, gameplay_zoom))
	_draw_world()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_hud()
	if state == GameState.READY:
		_draw_ready()
	elif state == GameState.REWARD:
		_draw_reward()
	elif state == GameState.GAME_OVER:
		_draw_game_over()
	elif message_time > 0.0:
		_draw_center_message(message)


func _biome_colors() -> Dictionary:
	match biome:
		"砂漠":
			return {"sky": Color("#f7c77f"), "far": Color("#d99152"), "ground": Color("#c8793d"), "accent": Color("#744b2b")}
		"洞窟":
			return {"sky": Color("#22243a"), "far": Color("#343653"), "ground": Color("#46405f"), "accent": Color("#b1a6d8")}
		_:
			return {"sky": Color("#8ed3f4"), "far": Color("#b9d4dd"), "ground": Color("#56616b"), "accent": Color("#d1c5a2")}


func _draw_world() -> void:
	var colors := _biome_colors()
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), colors.sky)
	_draw_background(colors)
	for segment in terrain:
		var x1: float = segment.x1 - scroll_x
		var width: float = segment.x2 - segment.x1
		_draw_ground_segment(segment, x1, width, colors)

	if mode == "delivery":
		var goal_screen := stage_goal_x - scroll_x
		var goal_ground := _ground_at(stage_goal_x)
		if goal_ground >= 0.0 and goal_screen < VIEW_SIZE.x + 180.0:
			var decorative_width := VIEW_SIZE.x + 260.0 - goal_screen
			_draw_ground_segment(
				{"y1": goal_ground, "y2": goal_ground},
				goal_screen,
				decorative_width,
				colors
			)

	for obstacle in obstacles:
		if obstacle.hit:
			continue
		var pos := Vector2(obstacle.x - scroll_x, obstacle.y)
		if obstacle.kind == "bird":
			_draw_bird(pos)
		else:
			_draw_rock(pos, colors.accent)

	if mode == "delivery":
		var goal_screen := stage_goal_x - scroll_x
		if goal_screen > -180.0 and goal_screen < VIEW_SIZE.x + 180.0:
			_draw_destination(goal_screen, _ground_at(stage_goal_x))
	_draw_bicycle_player(Vector2(PLAYER_X, player_y))


func _draw_ground_segment(segment: Dictionary, x1: float, width: float, colors: Dictionary) -> void:
	var y1: float = segment.y1
	var y2: float = segment.y2
	var surface := PackedVector2Array([
		Vector2(x1, y1),
		Vector2(x1 + width, y2),
		Vector2(x1 + width, VIEW_SIZE.y),
		Vector2(x1, VIEW_SIZE.y)
	])
	var ground_texture := RESIDENTIAL_GROUND
	if biome == "砂漠":
		ground_texture = DESERT_GROUND
	elif biome == "洞窟":
		ground_texture = CAVE_GROUND
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0)
	])
	draw_colored_polygon(surface, Color.WHITE, uvs, ground_texture)
	var edge_color := Color("#58616a")
	if biome == "砂漠":
		edge_color = Color("#f0b957")
	elif biome == "洞窟":
		edge_color = Color("#77758c")
	draw_line(Vector2(x1, y1), Vector2(x1 + width, y2), edge_color, 3.0)


func _draw_background(colors: Dictionary) -> void:
	var texture := RESIDENTIAL_BG
	if biome == "砂漠":
		texture = DESERT_BG
	elif biome == "洞窟":
		texture = CAVE_BG
	var panel_width := 1440.0
	var offset := fmod(scroll_x * 0.08, panel_width)
	for i in range(-1, 2):
		draw_texture_rect(texture, Rect2(i * panel_width - offset, 0.0, panel_width, 720.0), false)


func _draw_bicycle_player(pos: Vector2) -> void:
	var blink := invincible > 0.0 and int(invincible * 12.0) % 2 == 0
	if blink:
		return
	var sprite_rect := Rect2(pos + Vector2(-56.0, -41.0), Vector2(112.0, 75.0))
	draw_texture_rect(RIDER_TEXTURE, sprite_rect, false)

	# The illustrated bicycle stays crisp while these highlights rotate with distance.
	var wheel_centers := [
		pos + Vector2(-24.2, 18.9),
		pos + Vector2(24.2, 18.9)
	]
	var wheel_radius := 12.8
	var rotation := total_distance / wheel_radius
	for center in wheel_centers:
		for spoke in 4:
			var angle := rotation + spoke * PI / 2.0
			var direction := Vector2(cos(angle), sin(angle))
			draw_line(
				center - direction * (wheel_radius - 3.0),
				center + direction * (wheel_radius - 3.0),
				Color(0.92, 0.95, 0.98, 0.72),
				1.35
			)
		draw_arc(center, wheel_radius - 1.0, rotation, rotation + 0.72, 9, Color("#fff1bf"), 2.1)
		draw_circle(center, 2.1, Color("#273444"))


func _draw_rock(pos: Vector2, color: Color) -> void:
	var texture := ROCK_TEXTURE
	var size := Vector2(72.0, 48.0)
	var anchor_y := -15.5
	if biome == "住宅街":
		texture = BARRIER_TEXTURE
		size = Vector2(79.0, 53.0)
		anchor_y = -19.0
	elif biome == "洞窟":
		texture = CRYSTAL_TEXTURE
		size = Vector2(74.0, 52.0)
		anchor_y = -20.0
	draw_texture_rect(texture, Rect2(pos + Vector2(-size.x / 2.0, anchor_y), size), false)


func _draw_bird(pos: Vector2) -> void:
	var flap := sin(visual_time * 7.0 + pos.x * 0.01) * 2.0
	var texture := BIRD_TEXTURE
	if biome == "砂漠":
		texture = VULTURE_TEXTURE
	elif biome == "洞窟":
		texture = BAT_TEXTURE
	draw_texture_rect(texture, Rect2(pos + Vector2(-34.5, -24.0 + flap), Vector2(69.0, 48.0)), false)


func _draw_destination(goal_x: float, ground_y: float) -> void:
	if ground_y < 0.0:
		return
	var house_texture := HOUSE_TEXTURE
	var customer_texture := CUSTOMER_TEXTURE
	var house_top := ground_y - 136.0
	var customer_top := ground_y - 98.0
	if biome == "砂漠":
		house_texture = DESERT_HOUSE_TEXTURE
		customer_texture = DESERT_CUSTOMER_TEXTURE
		house_top = ground_y - 152.0
		customer_top = ground_y - 100.0
	elif biome == "洞窟":
		house_texture = CAVE_HOUSE_TEXTURE
		customer_texture = CAVE_CUSTOMER_TEXTURE
		house_top = ground_y - 149.0
		customer_top = ground_y - 99.0
	draw_ellipse_shadow(Vector2(goal_x + 36.0, ground_y + 2.0), Vector2(132.0, 13.0), Color(0.05, 0.08, 0.12, 0.22))
	draw_texture_rect(
		house_texture,
		Rect2(Vector2(goal_x - 82.0, house_top), Vector2(240.0, 160.0)),
		false
	)
	draw_texture_rect(
		customer_texture,
		Rect2(Vector2(goal_x - 41.0, customer_top), Vector2(70.0, 105.0)),
		false
	)
	var font: Font = bold_game_font
	var marker_y := ground_y - 188.0 + sin(visual_time * 3.0) * 5.0
	draw_rect(Rect2(goal_x - 63.0, marker_y - 27.0, 126.0, 36.0), Color("#e85f66"))
	draw_string(font, Vector2(goal_x - 63.0, marker_y - 2.0), "▼ 配達先", HORIZONTAL_ALIGNMENT_CENTER, 126.0, 18, Color.WHITE)


func draw_ellipse_shadow(center: Vector2, size: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 28:
		var angle := TAU * i / 28.0
		points.append(center + Vector2(cos(angle) * size.x / 2.0, sin(angle) * size.y / 2.0))
	draw_colored_polygon(points, color)


func _draw_hud() -> void:
	var font: Font = bold_game_font
	draw_rect(Rect2(18.0, 16.0, 430.0, 84.0), Color(0.04, 0.06, 0.09, 0.78))
	draw_string(font, Vector2(36.0, 45.0), "♥ %d / %d" % [health, max_health], HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color("#ff7583"))
	var progress_text: String
	if mode == "delivery":
		var stage_progress := clampf((scroll_x + PLAYER_X - stage_start_x) / (stage_goal_x - stage_start_x), 0.0, 1.0)
		progress_text = "配達 %d件　ステージ %d　進行 %d%%" % [deliveries, stage, int(stage_progress * 100.0)]
	else:
		progress_text = "距離 %.0fm　速度 %.0f" % [total_distance / 10.0, speed]
	draw_string(font, Vector2(36.0, 78.0), progress_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	draw_string(font, Vector2(900.0, 42.0), biome, HORIZONTAL_ALIGNMENT_CENTER, 200.0, 22, Color.WHITE)
	var held_items: Array[Dictionary] = []
	if obstacle_guard:
		held_items.append({"id": "obstacle_guard", "name": "障害物ガード", "color": Color("#45a9e6")})
	if fall_guard:
		held_items.append({"id": "fall_guard", "name": "落下ガード", "color": Color("#f05d75")})
	if delivery_bonus:
		held_items.append({"id": "delivery_bonus", "name": "次回レア確定", "color": Color("#e9ad2f")})
	for i in held_items.size():
		_draw_held_item_badge(
			Rect2(18.0 + i * 226.0, 110.0, 214.0, 62.0),
			held_items[i].id,
			held_items[i].name,
			held_items[i].color
		)


func _draw_held_item_badge(rect: Rect2, id: String, label: String, color: Color) -> void:
	var font: Font = bold_game_font
	draw_style_box(_rounded_box(Color(0.025, 0.045, 0.075, 0.94), color, 14.0, 3.0), rect)
	var icon_center := rect.position + Vector2(32.0, 31.0)
	draw_circle(icon_center, 21.0, Color(color, 0.25))
	draw_circle(icon_center, 21.0, color, false, 2.0)
	if id == "obstacle_guard":
		draw_colored_polygon(PackedVector2Array([
			icon_center + Vector2(0.0, -14.0), icon_center + Vector2(12.0, -9.0),
			icon_center + Vector2(9.0, 6.0), icon_center + Vector2(0.0, 15.0),
			icon_center + Vector2(-9.0, 6.0), icon_center + Vector2(-12.0, -9.0)
		]), color)
		draw_line(icon_center + Vector2(0.0, -10.0), icon_center + Vector2(0.0, 9.0), Color.WHITE, 2.5)
	elif id == "fall_guard":
		draw_arc(icon_center + Vector2(0.0, -4.0), 13.0, PI, TAU, 18, color, 5.0)
		draw_line(icon_center + Vector2(-10.0, -3.0), icon_center + Vector2(-4.0, 10.0), Color.WHITE, 1.5)
		draw_line(icon_center + Vector2(10.0, -3.0), icon_center + Vector2(4.0, 10.0), Color.WHITE, 1.5)
		draw_rect(Rect2(icon_center + Vector2(-6.0, 9.0), Vector2(12.0, 7.0)), Color("#d8903d"))
	else:
		draw_rect(Rect2(icon_center + Vector2(-12.0, -7.0), Vector2(24.0, 20.0)), color)
		draw_rect(Rect2(icon_center + Vector2(-3.0, -9.0), Vector2(6.0, 22.0)), Color("#f15e68"))
		draw_line(icon_center + Vector2(-15.0, -8.0), icon_center + Vector2(15.0, -8.0), Color("#ffe28a"), 5.0)
	draw_string(font, rect.position + Vector2(62.0, 27.0), label, HORIZONTAL_ALIGNMENT_LEFT, 134.0, 17, Color.WHITE)
	draw_string(font, rect.position + Vector2(62.0, 49.0), "所持中・1回有効", HORIZONTAL_ALIGNMENT_LEFT, 134.0, 13, Color("#bcd0df"))


func _draw_title() -> void:
	var font: Font = bold_game_font
	draw_texture_rect(RESIDENTIAL_BG, Rect2(Vector2.ZERO, VIEW_SIZE), false)
	draw_rect(Rect2(600.0, 0.0, 552.0, VIEW_SIZE.y), Color(0.035, 0.08, 0.14, 0.82))
	draw_rect(Rect2(0.0, 500.0, 600.0, 148.0), Color(0.02, 0.05, 0.08, 0.20))

	# Hero art and small floating accents give the menu a mobile-game key-art feel.
	var hero_bob := sin(visual_time * 2.0) * 3.0
	draw_ellipse_shadow(Vector2(298.0, 577.0), Vector2(395.0, 28.0), Color(0.02, 0.04, 0.06, 0.28))
	draw_texture_rect(RIDER_TEXTURE, Rect2(35.0, 226.0 + hero_bob, 520.0, 347.0), false)
	for i in 5:
		var sparkle_pos := Vector2(80.0 + i * 105.0, 180.0 + sin(visual_time * 2.4 + i) * 18.0)
		draw_circle(sparkle_pos, 3.0 + (i % 2) * 2.0, Color(1.0, 0.92, 0.55, 0.75))

	var logo_panel := StyleBoxFlat.new()
	logo_panel.bg_color = Color("#42b867")
	logo_panel.border_color = Color("#dff7df")
	logo_panel.set_border_width_all(4)
	logo_panel.corner_radius_top_left = 18
	logo_panel.corner_radius_top_right = 18
	logo_panel.corner_radius_bottom_left = 18
	logo_panel.corner_radius_bottom_right = 18
	draw_style_box(logo_panel, Rect2(654.0, 45.0, 74.0, 74.0))
	draw_string(font, Vector2(654.0, 101.0), "M", HORIZONTAL_ALIGNMENT_CENTER, 74.0, 45, Color.WHITE)
	draw_string(font, Vector2(747.0, 65.0), "DELIVERY ACTION", HORIZONTAL_ALIGNMENT_LEFT, 330.0, 16, Color("#86e4a2"))
	draw_string(font, Vector2(742.0, 123.0), "メーシーイーツ", HORIZONTAL_ALIGNMENT_LEFT, 370.0, 48, Color(0.0, 0.0, 0.0, 0.38))
	draw_string(font, Vector2(738.0, 119.0), "メーシーイーツ", HORIZONTAL_ALIGNMENT_LEFT, 370.0, 48, Color.WHITE)
	draw_string(font, Vector2(654.0, 177.0), "自転車ひとつで、どこまでも届けよう！", HORIZONTAL_ALIGNMENT_LEFT, 430.0, 20, Color("#c9ddec"))

	_draw_mobile_menu_button(
		Rect2(650.0, 310.0, 410.0, 92.0),
		Color("#ed5965"),
		Color("#ffb1b8"),
		"配達モード",
		"能力を選んで、配達記録を伸ばす",
		"SPACE"
	)
	_draw_mobile_menu_button(
		Rect2(650.0, 420.0, 410.0, 86.0),
		Color("#334e6d"),
		Color("#7799ba"),
		"エンドレスラン",
		"初期能力のまま、距離に挑戦",
		"E"
	)

	var record_panel := StyleBoxFlat.new()
	record_panel.bg_color = Color(0.03, 0.07, 0.12, 0.72)
	record_panel.corner_radius_top_left = 12
	record_panel.corner_radius_top_right = 12
	record_panel.corner_radius_bottom_left = 12
	record_panel.corner_radius_bottom_right = 12
	draw_style_box(record_panel, Rect2(650.0, 531.0, 410.0, 53.0))
	draw_string(font, Vector2(671.0, 565.0), "★ 最高配達 %d件　　最長 %.0fm" % [best_deliveries, best_distance], HORIZONTAL_ALIGNMENT_LEFT, 365.0, 17, Color("#f4d977"))
	draw_string(font, Vector2(650.0, 621.0), "クリック／キーボードでモード選択", HORIZONTAL_ALIGNMENT_CENTER, 410.0, 15, Color("#9db5c9"))


func _draw_mobile_menu_button(rect: Rect2, fill: Color, border: Color, title: String, subtitle: String, shortcut: String) -> void:
	var font: Font = bold_game_font
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0.0, 0.0, 0.0, 0.30)
	shadow.corner_radius_top_left = 22
	shadow.corner_radius_top_right = 22
	shadow.corner_radius_bottom_left = 22
	shadow.corner_radius_bottom_right = 22
	draw_style_box(shadow, Rect2(rect.position + Vector2(0.0, 7.0), rect.size))

	var button := StyleBoxFlat.new()
	button.bg_color = fill
	button.border_color = border
	button.set_border_width_all(3)
	button.corner_radius_top_left = 22
	button.corner_radius_top_right = 22
	button.corner_radius_bottom_left = 22
	button.corner_radius_bottom_right = 22
	draw_style_box(button, rect)
	draw_circle(rect.position + Vector2(51.0, rect.size.y / 2.0), 27.0, Color(1.0, 1.0, 1.0, 0.18))
	draw_string(font, rect.position + Vector2(22.0, rect.size.y / 2.0 + 11.0), "▶", HORIZONTAL_ALIGNMENT_CENTER, 58.0, 25, Color.WHITE)
	draw_string(font, rect.position + Vector2(91.0, 38.0), title, HORIZONTAL_ALIGNMENT_LEFT, 230.0, 25, Color.WHITE)
	draw_string(font, rect.position + Vector2(91.0, 67.0), subtitle, HORIZONTAL_ALIGNMENT_LEFT, 275.0, 14, Color(0.94, 0.97, 1.0, 0.86))
	draw_string(font, rect.position + Vector2(330.0, 38.0), shortcut, HORIZONTAL_ALIGNMENT_CENTER, 62.0, 15, Color.WHITE)


func _draw_ready() -> void:
	var font: Font = bold_game_font
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color(0.02, 0.04, 0.07, 0.55))
	var title := "STAGE %d　%s" % [stage, biome] if mode == "delivery" else "ENDLESS RUN"
	draw_string(font, Vector2(0.0, 245.0), title, HORIZONTAL_ALIGNMENT_CENTER, VIEW_SIZE.x, 46, Color.WHITE)
	if mode == "delivery":
		draw_string(font, Vector2(0.0, 295.0), "配達距離：約%.0fm" % (stage_goal_x / 10.0), HORIZONTAL_ALIGNMENT_CENTER, VIEW_SIZE.x, 22, Color("#d9e7f2"))
	draw_rect(Rect2(365.0, 350.0, 422.0, 76.0), Color("#e85f66"))
	draw_string(font, Vector2(365.0, 398.0), "SPACEで出発", HORIZONTAL_ALIGNMENT_CENTER, 422.0, 27, Color.WHITE)


func _draw_reward() -> void:
	var font: Font = bold_game_font
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color(0.02, 0.03, 0.06, 0.83))
	draw_string(font, Vector2(0.0, 90.0), "配達成功！", HORIZONTAL_ALIGNMENT_CENTER, VIEW_SIZE.x, 43, Color.WHITE)
	draw_string(font, Vector2(0.0, 138.0), "デッキを強化するカードを1枚選ぼう", HORIZONTAL_ALIGNMENT_CENTER, VIEW_SIZE.x, 22, Color("#cbd7e5"))
	for i in reward_options.size():
		var reward: Dictionary = reward_options[i]
		var rect := Rect2(90.0 + i * 325.0, 215.0, 300.0, 300.0)
		var color := NORMAL_COLOR
		var border_color := Color("#7a8797")
		if reward.rarity == "uncommon":
			color = RARE_COLOR
			border_color = Color("#4ba6d1")
		elif reward.rarity == "rare":
			color = VERY_RARE_COLOR
			border_color = Color("#e6aa26")
			_draw_rare_sparkles(rect, i)
		_draw_card_frame(rect, color, border_color)
		var rarity_label := "● 通常"
		if reward.rarity == "uncommon":
			rarity_label = "◆ ちょいレア"
		elif reward.rarity == "rare":
			rarity_label = "★ レア"
		draw_string(font, rect.position + Vector2(19.0, 34.0), rarity_label, HORIZONTAL_ALIGNMENT_LEFT, 185.0, 17, Color("#304050"))
		draw_circle(rect.position + Vector2(260.0, 28.0), 17.0, border_color)
		draw_string(font, rect.position + Vector2(243.0, 35.0), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 34.0, 17, Color.WHITE)
		_draw_reward_icon(reward.id, rect.position + Vector2(150.0, 105.0), border_color)
		draw_string(font, Vector2(rect.position.x + 14.0, rect.position.y + 181.0), reward.name, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 28.0, 24, Color("#16273a"))
		draw_line(rect.position + Vector2(30.0, 199.0), rect.position + Vector2(270.0, 199.0), Color(0.15, 0.21, 0.28, 0.23), 2.0)
		_draw_wrapped_text(reward.description, Rect2(rect.position.x + 25.0, rect.position.y + 211.0, rect.size.x - 50.0, 65.0), 16, Color("#405064"))


func _draw_card_frame(rect: Rect2, fill_color: Color, border_color: Color) -> void:
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0.0, 0.0, 0.0, 0.35)
	shadow.corner_radius_top_left = 18
	shadow.corner_radius_top_right = 18
	shadow.corner_radius_bottom_left = 18
	shadow.corner_radius_bottom_right = 18
	draw_style_box(shadow, Rect2(rect.position + Vector2(7.0, 9.0), rect.size))

	var card := StyleBoxFlat.new()
	card.bg_color = fill_color
	card.border_color = border_color
	card.set_border_width_all(6)
	card.corner_radius_top_left = 18
	card.corner_radius_top_right = 18
	card.corner_radius_bottom_left = 18
	card.corner_radius_bottom_right = 18
	draw_style_box(card, rect)

	var art_panel := StyleBoxFlat.new()
	art_panel.bg_color = Color(1.0, 1.0, 1.0, 0.42)
	art_panel.border_color = Color(border_color, 0.5)
	art_panel.set_border_width_all(2)
	art_panel.corner_radius_top_left = 12
	art_panel.corner_radius_top_right = 12
	art_panel.corner_radius_bottom_left = 12
	art_panel.corner_radius_bottom_right = 12
	draw_style_box(art_panel, Rect2(rect.position + Vector2(29.0, 55.0), Vector2(242.0, 101.0)))


func _draw_reward_icon(id: String, center: Vector2, color: Color) -> void:
	draw_circle(center, 38.0, Color(1.0, 1.0, 1.0, 0.78))
	draw_circle(center, 38.0, color, false, 4.0)
	match id:
		"health":
			draw_circle(center + Vector2(-10.0, -7.0), 13.0, Color("#f25767"))
			draw_circle(center + Vector2(10.0, -7.0), 13.0, Color("#f25767"))
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-22.0, -5.0), center + Vector2(22.0, -5.0),
				center + Vector2(0.0, 24.0)
			]), Color("#f25767"))
			draw_line(center + Vector2(-10.0, 2.0), center + Vector2(10.0, 2.0), Color.WHITE, 4.0)
			draw_line(center + Vector2(0.0, -8.0), center + Vector2(0.0, 12.0), Color.WHITE, 4.0)
		"jump":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-25.0, 7.0), center + Vector2(0.0, 7.0),
				center + Vector2(13.0, -3.0), center + Vector2(26.0, 7.0),
				center + Vector2(15.0, 18.0), center + Vector2(-18.0, 18.0)
			]), Color("#e98442"))
			draw_line(center + Vector2(-18.0, -1.0), center + Vector2(-3.0, -18.0), Color("#45a9e6"), 6.0)
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-3.0, -25.0), center + Vector2(5.0, -11.0),
				center + Vector2(-12.0, -14.0)
			]), Color("#45a9e6"))
		"obstacle_guard":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0.0, -25.0), center + Vector2(23.0, -16.0),
				center + Vector2(18.0, 10.0), center + Vector2(0.0, 26.0),
				center + Vector2(-18.0, 10.0), center + Vector2(-23.0, -16.0)
			]), Color("#52a9e8"))
			draw_line(center + Vector2(0.0, -19.0), center + Vector2(0.0, 18.0), Color("#dff5ff"), 4.0)
		"fall_guard":
			draw_arc(center + Vector2(0.0, -7.0), 23.0, PI, TAU, 24, Color("#f05d75"), 7.0)
			for x in [-17.0, -6.0, 6.0, 17.0]:
				draw_line(center + Vector2(x, -6.0), center + Vector2(x * 0.45, 17.0), Color("#65758a"), 2.0)
			draw_rect(Rect2(center + Vector2(-9.0, 15.0), Vector2(18.0, 10.0)), Color("#d8903d"))
		"delivery_bonus":
			draw_rect(Rect2(center + Vector2(-22.0, -13.0), Vector2(44.0, 36.0)), Color("#f2b83f"))
			draw_rect(Rect2(center + Vector2(-4.0, -13.0), Vector2(8.0, 36.0)), Color("#f15e68"))
			draw_rect(Rect2(center + Vector2(-25.0, -18.0), Vector2(50.0, 10.0)), Color("#ffd464"))
			draw_arc(center + Vector2(-8.0, -18.0), 10.0, PI, TAU, 12, Color("#f15e68"), 4.0)
			draw_arc(center + Vector2(8.0, -18.0), 10.0, PI, TAU, 12, Color("#f15e68"), 4.0)
		"double_jump":
			for offset in [-11.0, 11.0]:
				draw_line(center + Vector2(offset, 22.0), center + Vector2(offset, -13.0), Color("#9a68db"), 7.0)
				draw_colored_polygon(PackedVector2Array([
					center + Vector2(offset, -26.0), center + Vector2(offset - 10.0, -10.0),
					center + Vector2(offset + 10.0, -10.0)
				]), Color("#9a68db"))
		"float":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-5.0, 23.0), center + Vector2(17.0, -23.0),
				center + Vector2(23.0, -8.0), center + Vector2(7.0, 17.0)
			]), Color("#63bde4"))
			draw_arc(center + Vector2(-3.0, -2.0), 19.0, -1.2, 1.8, 20, Color("#b9efff"), 7.0)
			draw_line(center + Vector2(-24.0, 24.0), center + Vector2(17.0, 24.0), Color("#7891a4"), 3.0)
		"float_extend":
			draw_arc(center + Vector2(-12.0, 1.0), 13.0, 0.0, TAU, 24, Color("#8a6ad8"), 6.0)
			draw_arc(center + Vector2(12.0, 1.0), 13.0, 0.0, TAU, 24, Color("#8a6ad8"), 6.0)
			draw_circle(center + Vector2(0.0, -21.0), 4.0, Color("#ffd45c"))
			draw_line(center + Vector2(-7.0, -21.0), center + Vector2(-13.0, -21.0), Color("#ffd45c"), 3.0)
			draw_line(center + Vector2(7.0, -21.0), center + Vector2(13.0, -21.0), Color("#ffd45c"), 3.0)


func _draw_rare_sparkles(rect: Rect2, card_index: int) -> void:
	var sparkle_positions := [
		rect.position + Vector2(25.0, 70.0),
		rect.position + Vector2(rect.size.x - 24.0, 63.0),
		rect.position + Vector2(rect.size.x - 30.0, rect.size.y - 28.0),
		rect.position + Vector2(35.0, rect.size.y - 35.0)
	]
	for i in sparkle_positions.size():
		var pulse := (sin(visual_time * 4.0 + i * 1.7 + card_index) + 1.0) * 0.5
		var size := 3.0 + pulse * 5.0
		var pos: Vector2 = sparkle_positions[i]
		var sparkle_color := Color(1.0, 1.0, 0.85, 0.45 + pulse * 0.55)
		draw_line(pos - Vector2(size, 0.0), pos + Vector2(size, 0.0), sparkle_color, 2.0)
		draw_line(pos - Vector2(0.0, size), pos + Vector2(0.0, size), sparkle_color, 2.0)


func _rounded_box(fill: Color, border: Color, radius: float, border_width: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(int(border_width))
	box.set_corner_radius_all(int(radius))
	return box


func _draw_game_over() -> void:
	var font: Font = bold_game_font
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color(0.015, 0.025, 0.05, 0.88))
	var panel := Rect2(278.0, 58.0, 596.0, 558.0)
	draw_style_box(_rounded_box(Color("#f7f4ed"), Color("#182842"), 26.0, 5.0), panel)
	draw_style_box(_rounded_box(Color("#e84d5b"), Color("#ff8790"), 22.0, 3.0), Rect2(300.0, 80.0, 552.0, 112.0))
	draw_string(font, Vector2(300.0, 154.0), "GAME OVER", HORIZONTAL_ALIGNMENT_CENTER, 552.0, 49, Color.WHITE)
	draw_string(font, Vector2(318.0, 229.0), message, HORIZONTAL_ALIGNMENT_CENTER, 516.0, 24, Color("#26364d"))
	draw_circle(Vector2(576.0, 284.0), 33.0, Color("#eef1f5"))
	draw_string(font, Vector2(541.0, 296.0), "×", HORIZONTAL_ALIGNMENT_CENTER, 70.0, 30, Color("#e84d5b"))
	var record := "今回の配達：%d件　最高：%d件" % [deliveries, best_deliveries]
	if mode == "endless":
		record = "走行距離：%.0fm　最高：%.0fm" % [total_distance / 10.0, best_distance]
	draw_style_box(_rounded_box(Color("#e8edf2"), Color("#cbd5df"), 16.0, 2.0), Rect2(335.0, 335.0, 482.0, 82.0))
	draw_string(font, Vector2(335.0, 386.0), record, HORIZONTAL_ALIGNMENT_CENTER, 482.0, 24, Color("#26364d"))
	draw_style_box(_rounded_box(Color("#ffbc35"), Color("#a76808"), 18.0, 4.0), Rect2(365.0, 456.0, 422.0, 70.0))
	draw_string(font, Vector2(365.0, 501.0), "もう一度配達する　SPACE", HORIZONTAL_ALIGNMENT_CENTER, 422.0, 23, Color("#3a2708"))
	draw_style_box(_rounded_box(Color("#304963"), Color("#17283a"), 15.0, 3.0), Rect2(365.0, 542.0, 422.0, 56.0))
	draw_string(font, Vector2(365.0, 579.0), "タイトルへ　T", HORIZONTAL_ALIGNMENT_CENTER, 422.0, 20, Color.WHITE)


func _draw_center_message(text: String) -> void:
	var font: Font = bold_game_font
	draw_rect(Rect2(310.0, 125.0, 532.0, 58.0), Color(0.02, 0.04, 0.08, 0.78))
	draw_string(font, Vector2(310.0, 164.0), text, HORIZONTAL_ALIGNMENT_CENTER, 532.0, 21, Color.WHITE)


func _draw_wrapped_text(text: String, rect: Rect2, font_size: int, color: Color) -> void:
	var font: Font = bold_game_font
	var lines: Array[String] = []
	for phrase in text.split("／"):
		var remaining := phrase
		while remaining.length() > 14:
			lines.append(remaining.substr(0, 14))
			remaining = remaining.substr(14)
		if remaining.length() > 0:
			lines.append(remaining)
	for i in mini(lines.size(), 3):
		draw_string(font, Vector2(rect.position.x, rect.position.y + 21.0 + i * 23.0), lines[i], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, color)
