extends Node2D

const HEROES := ["FALCON", "TITAN", "NOVA", "PHANTOM"]
const SHOT_SPEED := 620.0
const SERVER_URL := "wss://space-falcon-5-network-prototype.onrender.com/ws"

var player_position := Vector2(640, 360)
var aim_position := Vector2(900, 360)
var shots: Array[Dictionary] = []
var bots: Array[Dictionary] = []
var remote_players: Dictionary = {}
var remote_projectiles: Array[Dictionary] = []
var hero_index := 0
var special_cooldown := 0.0
var fire_cooldown := 0.0
var fire_pressed := false
var ability_pressed := false
var player_health := 100
var touch_move_id := -1
var touch_move_origin := Vector2(120, 590)
var touch_move_vector := Vector2.ZERO
var fire_touch_id := -1
var ability_touch_id := -1
var aim_touch_id := -1
var network_send_timer := 0.0
var network_peer := WebSocketPeer.new()
var network_connected := false
var player_id := ""
var match_id := ""
var team_name := ""
var status_text := "N: connect online | WASD/arrows: move | Mouse: aim/fire | Q: special | 1-4: hero"

func _ready() -> void:
	for i in range(6):
		bots.append({"pos": Vector2(180 + (i % 3) * 110, 150 + int(i / 3) * 390), "hp": 3.0, "team": "red"})
	queue_redraw()
	# Wait for Firebase authentication before opening an authenticated socket.
	if not AuthManager.signed_in.is_connected(_on_auth_signed_in):
		AuthManager.signed_in.connect(_on_auth_signed_in)
	if not AuthManager.firebase_id_token.is_empty():
		_connect_online()

func _on_auth_signed_in(_uid: String, _id_token: String) -> void:
	_connect_online()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_N:
		_connect_online()
	elif event is InputEventScreenTouch:
		_handle_screen_touch(event)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event)

func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	var p := event.position
	if event.pressed:
		# Tap the lower-left status strip to reconnect if the socket drops.
		if p.y > 660.0 and p.x < 620.0:
			_connect_online()
			return
		if p.x < 420.0 and p.y > 350.0 and touch_move_id == -1:
			touch_move_id = event.index
			touch_move_origin = Vector2(120.0, 590.0)
			_update_touch_move(p)
		elif p.distance_to(Vector2(1150.0, 590.0)) < 92.0 and fire_touch_id == -1:
			fire_touch_id = event.index
			fire_pressed = true
		elif p.distance_to(Vector2(1030.0, 475.0)) < 72.0 and ability_touch_id == -1:
			ability_touch_id = event.index
			ability_pressed = true
		elif p.y < 150.0 and p.x > 760.0:
			var choice := clampi(int((p.x - 760.0) / 125.0), 0, 3)
			hero_index = choice
		elif p.x > 500.0:
			aim_touch_id = event.index
			_set_touch_aim(p)
	else:
		if event.index == touch_move_id:
			touch_move_id = -1
			touch_move_vector = Vector2.ZERO
		elif event.index == fire_touch_id:
			fire_touch_id = -1
			fire_pressed = false
		elif event.index == ability_touch_id:
			ability_touch_id = -1
			ability_pressed = false
		elif event.index == aim_touch_id:
			aim_touch_id = -1

func _handle_screen_drag(event: InputEventScreenDrag) -> void:
	if event.index == touch_move_id:
		_update_touch_move(event.position)
	elif event.index == aim_touch_id:
		_set_touch_aim(event.position)

func _update_touch_move(p: Vector2) -> void:
	var offset := p - touch_move_origin
	if offset.length() > 70.0:
		offset = offset.normalized() * 70.0
	touch_move_vector = offset / 70.0

func _set_touch_aim(p: Vector2) -> void:
	aim_position = p

func _connect_online() -> void:
	if AuthManager.firebase_id_token.is_empty():
		status_text = "Sign in required before online matchmaking."
		return
	if network_peer.get_ready_state() == WebSocketPeer.STATE_CONNECTING or network_peer.get_ready_state() == WebSocketPeer.STATE_OPEN:
		return
	network_peer.handshake_headers = PackedStringArray(["Authorization: Bearer " + AuthManager.firebase_id_token])
	var err := network_peer.connect_to_url(SERVER_URL, TLSOptions.client())
	if err != OK:
		status_text = "Online connection failed: " + str(err)
	else:
		status_text = "Connecting to online matchmaking..."

func _process(delta: float) -> void:
	var direction := Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
	) + touch_move_vector
	if direction.length() > 1.0:
		direction = direction.normalized()
	if not network_connected:
		player_position += direction * 300.0 * delta
		player_position.x = clampf(player_position.x, 35.0, 1245.0)
		player_position.y = clampf(player_position.y, 80.0, 685.0)
	if aim_touch_id == -1:
		aim_position = get_global_mouse_position()
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	special_cooldown = maxf(0.0, special_cooldown - delta)
	fire_pressed = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or fire_touch_id != -1
	if fire_pressed and not network_connected and fire_cooldown <= 0.0:
		_fire()
		fire_cooldown = 0.22
	if Input.is_action_just_pressed("ui_accept") and not network_connected:
		_fire()
	ability_pressed = Input.is_key_pressed(KEY_Q) or ability_touch_id != -1
	if ability_pressed and not network_connected and special_cooldown <= 0.0:
		_use_special()
		special_cooldown = 5.0
	if Input.is_key_pressed(KEY_1): hero_index = 0
	if Input.is_key_pressed(KEY_2): hero_index = 1
	if Input.is_key_pressed(KEY_3): hero_index = 2
	if Input.is_key_pressed(KEY_4): hero_index = 3
	_update_network(delta)
	_update_shots(delta)
	_update_bots(delta)
	queue_redraw()

func _update_network(delta: float) -> void:
	network_peer.poll()
	var state := network_peer.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		if not network_connected:
			network_connected = true
			status_text = "Online connected. Waiting for 10 players..."
		while network_peer.get_available_packet_count() > 0:
			var packet := network_peer.get_packet().get_string_from_utf8()
			var message = JSON.parse_string(packet)
			if typeof(message) != TYPE_DICTIONARY:
				continue
			match message.get("type", ""):
				"queued":
					status_text = "Matchmaking queue: " + str(message.get("position", "?")) + "/10 players"
				"match_found":
					player_id = str(message.get("playerId", ""))
					match_id = str(message.get("matchId", ""))
					team_name = str(message.get("team", ""))
					player_health = 100
					status_text = "Match " + match_id + " | " + team_name.to_upper() + " team | " + player_id
				"state":
					remote_projectiles.clear()
					for bullet in message.get("projectiles", []):
						if typeof(bullet) == TYPE_DICTIONARY:
							remote_projectiles.append(bullet)
					for item in message.get("players", []):
						if typeof(item) != TYPE_DICTIONARY:
							continue
						var remote_id := str(item.get("playerId", ""))
						if remote_id == player_id:
							player_health = int(item.get("health", 100))
						var pos := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
						if remote_id == player_id:
							player_position = pos
						elif remote_id != "":
							remote_players[remote_id] = item
				"player_left":
					remote_players.erase(str(message.get("playerId", "")))
				"ability_used":
					status_text = str(message.get("hero", "HERO")) + " ability activated"
				"healed":
					player_health = int(message.get("health", player_health))
					status_text = "Healed! Health: " + str(player_health)
				"hit_taken":
					player_health = int(message.get("health", player_health))
					status_text = "Hit! Health: " + str(player_health)
				"hit_confirmed":
					status_text = "Hit enemy " + str(message.get("targetId", "")) + " | HP " + str(message.get("targetHealth", ""))
				"respawn":
					player_health = int(message.get("health", 100))
				"error":
					status_text = "Server: " + str(message.get("message", "Error"))
		if state == WebSocketPeer.STATE_OPEN and not match_id.is_empty():
			network_send_timer -= delta
			if network_send_timer <= 0.0:
				var payload := {
					"move_x": direction_x(),
					"move_y": direction_y(),
					"hero": HEROES[hero_index],
					"fire": fire_pressed,
					"ability": ability_pressed,
					"aim_x": aim_position.x,
					"aim_y": aim_position.y
				}
				network_peer.send_text(JSON.stringify({"type": "input", "payload": payload}))
				network_send_timer = 0.05
	elif state == WebSocketPeer.STATE_CLOSED and network_connected:
		network_connected = false
		match_id = ""
		remote_players.clear()
		status_text = "Online connection closed. Press N to reconnect."

func direction_x() -> float:
	return clampf(Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left") + touch_move_vector.x, -1.0, 1.0)

func direction_y() -> float:
	return clampf(Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up") + touch_move_vector.y, -1.0, 1.0)

func _fire() -> void:
	var aim := (aim_position - player_position).normalized()
	if aim.length() < 0.1: aim = Vector2.RIGHT
	shots.append({"pos": player_position + aim * 28.0, "vel": aim * SHOT_SPEED, "life": 1.2})

func _use_special() -> void:
	match hero_index:
		0:
			if not network_connected:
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
			if not network_connected:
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
			var toward: Vector2 = (player_position - bot.pos).normalized()
			bot.pos += toward * 35.0 * delta

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("#071321"))
	for x in range(0, 1280, 64):
		draw_line(Vector2(x, 70), Vector2(x, 720), Color("#142b40"), 1.0)
	for y in range(70, 720, 64):
		draw_line(Vector2(0, y), Vector2(1280, y), Color("#142b40"), 1.0)
	draw_rect(Rect2(18, 18, 1244, 46), Color("#10283c"))
	draw_string(ThemeDB.fallback_font, Vector2(34, 48), "SPACE FALCON 5  |  ONLINE TEAM COMBAT", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#d8edff"))
	for bot in bots:
		if bot.hp > 0:
			draw_circle(bot.pos, 20.0, Color("#b84a5b"))
			draw_arc(bot.pos, 25.0, 0, TAU, 32, Color("#ff9ba7"), 3.0)
	for remote_id in remote_players:
		var remote = remote_players[remote_id]
		var remote_pos := Vector2(float(remote.get("x", 0.0)), float(remote.get("y", 0.0)))
		_draw_hero(remote_pos, 0.0, "ALLY", Color("#91a9ff"))
		draw_string(ThemeDB.fallback_font, remote_pos + Vector2(-20, -42), str(remote_id), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	for shot in shots:
		draw_circle(shot.pos, 6.0, Color("#7be7ff"))
	for bullet in remote_projectiles:
		draw_circle(Vector2(float(bullet.get("x", 0.0)), float(bullet.get("y", 0.0))), 7.0, Color("#ffdf79"))
	draw_line(player_position, aim_position, Color("#4e829f"), 1.0)
	var hero_colors := [Color("#35c9ff"), Color("#d5a64a"), Color("#a77bff"), Color("#65e0b0")]
	_draw_hero(player_position, (aim_position - player_position).angle(), HEROES[hero_index], hero_colors[hero_index])
	draw_rect(Rect2(18, 680, 1244, 28), Color("#10283c"))
	draw_string(ThemeDB.fallback_font, Vector2(30, 700), "HP: " + str(player_health) + "  |  " + status_text, HORIZONTAL_ALIGNMENT_LEFT, 1210, 14, Color("#c9dcec"))
	_draw_touch_controls()

func _draw_hero(pos: Vector2, facing: float, hero_name: String, armor_color: Color) -> void:
	# Readable top-down sci-fi hero, facing the current aim direction.
	draw_set_transform(pos, facing, Vector2.ONE)
	var dark := Color("#14283d")
	var edge := Color("#d8f5ff")
	var visor := Color("#74edff")
	draw_circle(Vector2(0, 3), 27.0, Color(0.0, 0.0, 0.0, 0.32))
	draw_rect(Rect2(-19, -9, 11, 22), Color("#263d55"))
	draw_rect(Rect2(-19, -9, 5, 22), armor_color)
	draw_polygon(PackedVector2Array([Vector2(-15, -12), Vector2(-5, -10), Vector2(-7, 17), Vector2(-17, 17)]), PackedColorArray([dark]))
	draw_polygon(PackedVector2Array([Vector2(5, -10), Vector2(15, -12), Vector2(17, 17), Vector2(7, 17)]), PackedColorArray([dark]))
	draw_polygon(PackedVector2Array([Vector2(-13, -17), Vector2(9, -17), Vector2(16, -5), Vector2(12, 14), Vector2(-12, 14), Vector2(-16, -5)]), PackedColorArray([armor_color]))
	draw_polyline(PackedVector2Array([Vector2(-13, -17), Vector2(9, -17), Vector2(16, -5), Vector2(12, 14), Vector2(-12, 14), Vector2(-16, -5), Vector2(-13, -17)]), edge, 2.0)
	draw_circle(Vector2(-17, -9), 6.0, armor_color)
	draw_circle(Vector2(17, -9), 6.0, armor_color)
	draw_circle(Vector2(-17, -9), 3.0, edge)
	draw_circle(Vector2(17, -9), 3.0, edge)
	draw_circle(Vector2(0, -20), 13.0, dark)
	draw_arc(Vector2(0, -20), 13.0, 0.0, TAU, 32, edge, 2.0)
	draw_rect(Rect2(4, -25, 9, 9), visor)
	draw_line(Vector2(5, -20), Vector2(12, -20), Color.WHITE, 2.0)
	draw_circle(Vector2(-2, -2), 4.0, Color("#fff0a6"))
	draw_circle(Vector2(-2, -2), 2.0, visor)
	draw_line(Vector2(0, 12), Vector2(0, 20), armor_color.lightened(0.35), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_string(ThemeDB.fallback_font, pos + Vector2(-34, -42), hero_name, HORIZONTAL_ALIGNMENT_CENTER, 68, 13, Color.WHITE)

func _draw_touch_controls() -> void:
	# Landscape mobile HUD: left virtual joystick, right fire/ability buttons.
	draw_circle(Vector2(120, 590), 82.0, Color(0.25, 0.42, 0.58, 0.30))
	draw_arc(Vector2(120, 590), 82.0, 0.0, TAU, 48, Color("#8fc9e8"), 3.0)
	draw_circle(Vector2(120, 590) + touch_move_vector * 48.0, 30.0, Color(0.58, 0.78, 0.92, 0.78))
	draw_circle(Vector2(1150, 590), 66.0, Color(0.15, 0.62, 0.82, 0.55 if fire_pressed else 0.30))
	draw_arc(Vector2(1150, 590), 68.0, 0.0, TAU, 48, Color("#8feaff"), 4.0)
	draw_string(ThemeDB.fallback_font, Vector2(1120, 596), "FIRE", HORIZONTAL_ALIGNMENT_LEFT, 70, 20, Color.WHITE)
	draw_circle(Vector2(1030, 475), 48.0, Color(0.62, 0.42, 0.88, 0.60 if ability_pressed else 0.30))
	draw_arc(Vector2(1030, 475), 50.0, 0.0, TAU, 48, Color("#d9b6ff"), 3.0)
	draw_string(ThemeDB.fallback_font, Vector2(1000, 480), "POWER", HORIZONTAL_ALIGNMENT_LEFT, 70, 14, Color.WHITE)
	for i in range(4):
		var rect := Rect2(770.0 + i * 118.0, 88.0, 106.0, 42.0)
		draw_rect(rect, Color("#28506b") if hero_index == i else Color("#142b40"))
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(8, 27), HEROES[i], HORIZONTAL_ALIGNMENT_LEFT, 100, 13, Color.WHITE)
