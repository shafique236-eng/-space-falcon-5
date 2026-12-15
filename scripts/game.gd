extends Node2D

const HEROES := ["FALCON", "TITAN", "NOVA", "PHANTOM"]
const PLAYER_SPEED := 300.0
const SHOT_SPEED := 620.0

var player_position := Vector2(640, 360)
var aim_position := Vector2(900, 360)
var shots: Array[Dictionary] = []
var bots: Array[Dictionary] = []
var hero_index := 0
var special_cooldown := 0.0
var fire_cooldown := 0.0
var status_text := "WASD / arrows: move | Mouse: aim + click: fire | Q: special | 1-4: hero"

func _ready() -> void:
	get_viewport().set("gui_embed_subwindows", true)
	for i in range(6):
		bots.append({"pos": Vector2(180 + (i % 3) * 110, 150 + int(i / 3) * 390), "hp": 3.0, "team": "red"})
	queue_redraw()

func _process(delta: float) -> void:
	var direction := Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
	)
	if direction.length() > 1.0:
		direction = direction.normalized()
	player_position += direction * PLAYER_SPEED * delta
	player_position.x = clampf(player_position.x, 35.0, 1245.0)
	player_position.y = clampf(player_position.y, 80.0, 685.0)
	aim_position = get_global_mouse_position()
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	special_cooldown = maxf(0.0, special_cooldown - delta)
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and fire_cooldown <= 0.0:
		_fire()
		fire_cooldown = 0.22
	if Input.is_action_just_pressed("ui_accept"):
		_fire()
	if Input.is_key_pressed(KEY_Q) and special_cooldown <= 0.0:
		_use_special()
		special_cooldown = 4.0
	if Input.is_key_pressed(KEY_1): hero_index = 0
	if Input.is_key_pressed(KEY_2): hero_index = 1
	if Input.is_key_pressed(KEY_3): hero_index = 2
	if Input.is_key_pressed(KEY_4): hero_index = 3
	_update_shots(delta)
	_update_bots(delta)
	queue_redraw()

func _fire() -> void:
	var aim := (aim_position - player_position).normalized()
	if aim.length() < 0.1: aim = Vector2.RIGHT
	shots.append({"pos": player_position + aim * 28.0, "vel": aim * SHOT_SPEED, "life": 1.2})

func _use_special() -> void:
	match hero_index:
		0:
			player_position += (aim_position - player_position).normalized() * 150.0
			status_text = "FALCON: Mobility burst!"
		1:
			for bot in bots:
				if bot.hp > 0 and bot.pos.distance_to(player_position) < 210.0:
					bot.hp -= 1.0
			status_text = "TITAN: Defensive shockwave!"
		2:
			status_text = "NOVA: Support pulse activated!"
		3:
			player_position += (aim_position - player_position).normalized() * 100.0
			status_text = "PHANTOM: Blink activated!"

func _update_shots(delta: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var shot: Dictionary = shots[i]
		shot.pos += shot.vel * delta
		shot.life -= delta
		for bot in bots:
			if bot.hp > 0 and shot.pos.distance_to(bot.pos) < 25.0:
				bot.hp -= 1.0
				shot.life = 0.0
		if shot.life <= 0.0:
			shots.remove_at(i)
		else:
			shots[i] = shot

func _update_bots(delta: float) -> void:
	for bot in bots:
		if bot.hp > 0:
			var toward := (player_position - bot.pos).normalized()
			bot.pos += toward * 35.0 * delta

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("#071321"))
	for x in range(0, 1280, 64):
		draw_line(Vector2(x, 70), Vector2(x, 720), Color("#142b40"), 1.0)
	for y in range(70, 720, 64):
		draw_line(Vector2(0, y), Vector2(1280, y), Color("#142b40"), 1.0)
	draw_rect(Rect2(18, 18, 1244, 46), Color("#10283c"))
	draw_string(ThemeDB.fallback_font, Vector2(34, 48), "SPACE FALCON 5  |  BLUE SQUAD  vs  RED TRAINING BOTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#d8edff"))
	for bot in bots:
		if bot.hp > 0:
			draw_circle(bot.pos, 20.0, Color("#b84a5b"))
			draw_arc(bot.pos, 25.0, 0, TAU, 32, Color("#ff9ba7"), 3.0)
	for shot in shots:
		draw_circle(shot.pos, 6.0, Color("#7be7ff"))
	draw_line(player_position, aim_position, Color("#4e829f"), 1.0)
	draw_circle(player_position, 24.0, Color("#b8d7ed"))
	draw_arc(player_position, 30.0, 0, TAU, 48, Color("#4ac8ff"), 4.0)
	draw_string(ThemeDB.fallback_font, player_position + Vector2(-30, -36), HEROES[hero_index], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	draw_rect(Rect2(18, 680, 1244, 28), Color("#10283c"))
	draw_string(ThemeDB.fallback_font, Vector2(30, 700), status_text, HORIZONTAL_ALIGNMENT_LEFT, 1210, 14, Color("#c9dcec"))
