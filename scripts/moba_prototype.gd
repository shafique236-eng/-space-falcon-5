extends Node2D
# Space Falcon 5 — original sci-fi MOBA vertical-slice prototype.
# This milestone is a local playable battlefield; online authoritative MOBA is a later milestone.

const MAP := Vector2(1280, 720)
const BLUE := Color("#4bc7ff")
const RED := Color("#ff657d")
const GOLD := Color("#f5c96a")
const HERO_NAMES := ["Vanguard", "Astra", "Bulwark", "Wraith", "Pyra", "Frostbyte", "Volt", "Terra", "Nova", "Rift", "Solara", "Drakon", "Echo", "Aegis", "Venom", "Zephyr", "Titan", "Lumen", "Cipher", "Onyx"]
const HERO_ROLES := ["Fighter", "Mage", "Tank", "Assassin", "Mage", "Mage", "Assassin", "Tank", "Mage", "Assassin", "Support", "Fighter", "Support", "Tank", "Assassin", "Fighter", "Tank", "Support", "Mage", "Assassin"]
const HERO_SKILL_TYPES := [
["lunge","blade_arc","war_cry","meteor_break"],
["star_bolt","astral_ring","gravity_well","supernova"],
["shield_bash","iron_wall","ground_quake","aegis_dome"],
["blink","shadow_cut","smoke_veil","phantom_execution"],
["ember_shot","flame_ring","inferno_dash","solar_cataclysm"],
["ice_shard","frost_field","glacier_wall","absolute_zero"],
["spark_shot","static_trap","overcharge","thunderstorm"],
["stone_fist","root_snare","granite_skin","earthshatter"],
["comet","nova_ring","meteor_call","starfall"],
["rift_step","phase_slice","void_trap","rift_collapse"],
["heal_pulse","sun_mark","sanctuary","radiant_revival"],
["claw_rush","dragon_breath","scale_guard","dragonfall"],
["sonic_dart","resonance","echo_clone","world_chord"],
["bulwark","shield_link","fortress","citadel"],
["venom_dart","toxic_pool","corrode","plague_storm"],
["gale_cut","wind_step","cyclone","skybreaker"],
["titan_fist","fault_line","ironhide","mountain_fall"],
["light_ray","mend","prism_ward","dawn_rebirth"],
["hex_bolt","rune_snare","mana_drain","arcane_singularity"],
["night_slash","dark_veil","soul_mark","eclipse"]
]
const HERO_POWER_NAMES := [
["Energy Lunge","Blade Arc","War Cry","Meteor Break"],["Star Bolt","Astral Ring","Gravity Well","Supernova"],["Shield Bash","Iron Wall","Ground Quake","Aegis Dome"],["Blink","Shadow Cut","Smoke Veil","Phantom Execution"],["Ember Shot","Flame Ring","Inferno Dash","Solar Cataclysm"],["Ice Shard","Frost Field","Glacier Wall","Absolute Zero"],["Spark Shot","Static Trap","Overcharge","Thunderstorm"],["Stone Fist","Root Snare","Granite Skin","Earthshatter"],["Comet","Nova Ring","Meteor Call","Starfall"],["Rift Step","Phase Slice","Void Trap","Rift Collapse"],["Heal Pulse","Sun Mark","Sanctuary","Radiant Revival"],["Claw Rush","Dragon Breath","Scale Guard","Dragonfall"],["Sonic Dart","Resonance","Echo Clone","World Chord"],["Bulwark","Shield Link","Fortress","Citadel"],["Venom Dart","Toxic Pool","Corrode","Plague Storm"],["Gale Cut","Wind Step","Cyclone","Skybreaker"],["Titan Fist","Fault Line","Ironhide","Mountain Fall"],["Light Ray","Mend","Prism Ward","Dawn Rebirth"],["Hex Bolt","Rune Snare","Mana Drain","Arcane Singularity"],["Night Slash","Dark Veil","Soul Mark","Eclipse"]
]
const LANES := [Vector2(0, 170), Vector2(0, 360), Vector2(0, 550)]
const LANE_ENDS := [Vector2(1280, 550), Vector2(1280, 360), Vector2(1280, 170)]

var hero_pos := Vector2(175, 360)
var hero_hp := 100.0
var hero_max_hp := 100.0
var hero_shield := 0.0
var hero_buff_timer := 0.0
var hero_gold := 0
var hero_level := 1
var hero_sublevel := 1
var hero_xp := 0
var hero_xp_to_next := 100
var hero_kills := 0
var zombies := []
var hero_pick := 0
var move_vector := Vector2.ZERO
var touch_id := -1
var touch_origin := Vector2(110, 590)
var attack_down := false
var skill_down := false
var active_skill_slot := 0
var skill_cds := [0.0, 0.0, 0.0, 0.0]
var attack_cd := 0.0
var wave_timer := 1.0
var elapsed := 0.0
var blue_base_hp := 1000.0
var red_base_hp := 1000.0
var blue_towers := []
var red_towers := []
var minions := []
var bots := []
var game_over := false
var result_text := ""

func _ready() -> void:
	_build_structures()
	_spawn_team_heroes()
	_spawn_wave()
	_spawn_zombies()
	queue_redraw()

func _build_structures() -> void:
	for lane_y in [170.0, 360.0, 550.0]:
		blue_towers.append({"pos": Vector2(390, lane_y), "hp": 300.0, "lane": lane_y, "team": "blue"})
		red_towers.append({"pos": Vector2(890, lane_y), "hp": 300.0, "lane": lane_y, "team": "red"})

func _spawn_team_heroes() -> void:
	for i in range(4):
		bots.append({"pos": Vector2(140.0 + (i % 2) * 35.0, 270.0 + i * 35.0), "team": "blue", "hp": 100.0, "hero": HERO_NAMES[(i + 1) % 4], "cool": 0.0})
		bots.append({"pos": Vector2(1080.0 + (i % 2) * 35.0, 270.0 + i * 35.0), "team": "red", "hp": 100.0, "hero": HERO_NAMES[(i + 2) % 4], "cool": 0.0})

func _spawn_zombies() -> void:
	var camps := [
		{"pos": Vector2(300, 265), "kind": "Runner", "hp": 75.0, "max_hp": 75.0, "xp": 55, "cool": 0.0},
		{"pos": Vector2(500, 265), "kind": "Brute", "hp": 150.0, "max_hp": 150.0, "xp": 95, "cool": 0.0},
		{"pos": Vector2(700, 455), "kind": "Runner", "hp": 75.0, "max_hp": 75.0, "xp": 55, "cool": 0.0},
		{"pos": Vector2(930, 265), "kind": "Mutant Titan", "hp": 230.0, "max_hp": 230.0, "xp": 150, "cool": 0.0},
		{"pos": Vector2(300, 455), "kind": "Brute", "hp": 150.0, "max_hp": 150.0, "xp": 95, "cool": 0.0},
		{"pos": Vector2(760, 265), "kind": "Runner", "hp": 75.0, "max_hp": 75.0, "xp": 55, "cool": 0.0}
	]
	zombies = camps

func _spawn_wave() -> void:
	for lane_y in [170.0, 360.0, 550.0]:
		for n in range(3):
			minions.append({"pos": Vector2(145.0 - n * 22.0, lane_y + (n - 1) * 17.0), "team": "blue", "hp": 45.0, "lane": lane_y, "cool": 0.0})
			minions.append({"pos": Vector2(1135.0 + n * 22.0, lane_y + (n - 1) * 17.0), "team": "red", "hp": 45.0, "lane": lane_y, "cool": 0.0})

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < 260 and event.position.y > 430:
				touch_id = event.index
				_update_stick(event.position)
			elif event.position.distance_to(Vector2(1140, 590)) < 85:
				attack_down = true
			elif event.position.distance_to(Vector2(900, 500)) < 43:
				active_skill_slot = 0
				skill_down = true
			elif event.position.distance_to(Vector2(990, 500)) < 43:
				active_skill_slot = 1
				skill_down = true
			elif event.position.distance_to(Vector2(1080, 500)) < 43:
				active_skill_slot = 2
				skill_down = true
			elif event.position.distance_to(Vector2(1170, 500)) < 43:
				active_skill_slot = 3
				skill_down = true
			elif event.position.y < 110 and event.position.x > 760:
				hero_pick = clampi(int((event.position.x - 760) / 26), 0, HERO_NAMES.size() - 1)
		else:
			if event.index == touch_id:
				touch_id = -1
				move_vector = Vector2.ZERO
			attack_down = false
			skill_down = false
	elif event is InputEventScreenDrag and event.index == touch_id:
		_update_stick(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_4:
			hero_pick = mini(event.keycode - KEY_1, HERO_NAMES.size() - 1)
		if event.keycode == KEY_SPACE:
			attack_down = true
		if event.keycode == KEY_Q:
			active_skill_slot = 0
			skill_down = true
		elif event.keycode == KEY_E:
			active_skill_slot = 1
			skill_down = true
		elif event.keycode == KEY_R:
			active_skill_slot = 2
			skill_down = true
		elif event.keycode == KEY_F:
			active_skill_slot = 3
			skill_down = true

func _update_stick(p: Vector2) -> void:
	var d := p - touch_origin
	if d.length() > 68.0:
		d = d.normalized() * 68.0
	move_vector = d / 68.0

func _process(delta: float) -> void:
	if game_over:
		queue_redraw()
		return
	elapsed += delta
	hero_buff_timer = maxf(0.0, hero_buff_timer - delta)
	var keyboard := Vector2(Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"), Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up"))
	var direction := keyboard + move_vector
	if direction.length() > 1.0:
		direction = direction.normalized()
	hero_pos += direction * 245.0 * delta
	hero_pos.x = clampf(hero_pos.x, 65, 1215)
	hero_pos.y = clampf(hero_pos.y, 115, 635)
	attack_cd = maxf(0.0, attack_cd - delta)
	for i in range(4):
		skill_cds[i] = maxf(0.0, skill_cds[i] - delta)
	if attack_down or Input.is_key_pressed(KEY_SPACE):
		if attack_cd <= 0.0:
			_attack()
			attack_cd = 0.55
	if skill_down and skill_cds[active_skill_slot] <= 0.0:
		_use_skill(active_skill_slot)
		skill_cds[active_skill_slot] = 7.0 + active_skill_slot * 2.0
	wave_timer -= delta
	if wave_timer <= 0:
		_spawn_wave()
		wave_timer = 14.0
	_update_minions(delta)
	_update_bots(delta)
	_update_zombies(delta)
	_update_towers(delta)
	if hero_hp <= 0:
		hero_hp = hero_max_hp
		hero_shield = 0
		hero_pos = Vector2(175, 360)
	queue_redraw()

func _attack() -> void:
	var target = _nearest_enemy(hero_pos, 95.0)
	if target.is_empty():
		return
	_damage_target(target, 38.0 * (1.0 + float(hero_level - 1) * 0.12 + float(hero_sublevel - 1) * 0.04))
	hero_gold += 4

func _use_skill(slot: int) -> void:
	# Every hero/slot has its own skill identity and tuned combat profile.
	var skill: String = HERO_SKILL_TYPES[hero_pick][slot]
	var base_damage := (24.0 + float(hero_pick % 5) * 3.0 + float(slot) * 7.0) * (1.0 + float(hero_level - 1) * 0.12 + float(hero_sublevel - 1) * 0.04)
	var radius := 78.0 + float((hero_pick * 3 + slot * 7) % 5) * 18.0
	match skill:
		"lunge", "inferno_dash", "rift_step", "wind_step", "claw_rush":
			hero_pos.x = minf(1215.0, hero_pos.x + 105.0)
			_damage_area(radius, base_damage * 1.25)
		"blink", "phase_slice", "night_slash":
			hero_pos.x = minf(1215.0, hero_pos.x + 145.0)
			_damage_area(radius * 0.8, base_damage * 1.65)
		"blade_arc", "shadow_cut", "gale_cut", "shield_bash", "titan_fist":
			_damage_area(radius + 24.0, base_damage * 1.45)
		"war_cry", "overcharge", "granite_skin", "scale_guard", "ironhide", "dark_veil":
			hero_shield = minf(85.0, hero_shield + 35.0 + slot * 8.0)
			hero_buff_timer = 4.0
			_damage_area(radius * 0.65, base_damage * 0.65)
		"heal_pulse", "mend", "radiant_revival":
			hero_hp = minf(hero_max_hp, hero_hp + (32.0 if slot < 3 else 55.0))
			_damage_area(radius * 0.65, base_damage * 0.45)
		"astral_ring", "flame_ring", "frost_field", "nova_ring", "sanctuary", "toxic_pool", "cyclone":
			_damage_area(radius + 55.0, base_damage * 1.1)
			if skill in ["sanctuary"]:
				hero_hp = minf(hero_max_hp, hero_hp + 24.0)
		"gravity_well", "root_snare", "static_trap", "void_trap", "rune_snare":
			_damage_area(radius + 15.0, base_damage * 1.3)
		"meteor_break", "supernova", "ground_quake", "aegis_dome", "solar_cataclysm", "absolute_zero", "thunderstorm", "earthshatter", "meteor_call", "starfall", "rift_collapse", "dragonfall", "world_chord", "citadel", "plague_storm", "skybreaker", "mountain_fall", "dawn_rebirth", "arcane_singularity", "eclipse":
			_damage_area(radius + 115.0, base_damage * 2.35)
			if HERO_ROLES[hero_pick] in ["Tank", "Support"]:
				hero_hp = minf(100.0, hero_hp + 28.0)
		"star_bolt", "ember_shot", "ice_shard", "spark_shot", "stone_fist", "comet", "sun_mark", "sonic_dart", "venom_dart", "light_ray", "hex_bolt":
			_damage_area(radius * 0.55, base_damage * 1.8)
		"iron_wall", "glacier_wall", "fortress", "prism_ward", "echo_clone", "shield_link", "smoke_veil", "resonance", "corrode", "mana_drain", "phantom_execution":
			hero_shield = minf(85.0, hero_shield + 22.0)
			_damage_area(radius + 35.0, base_damage * 1.15)
		_:
			_damage_area(radius, base_damage)

func _damage_area(radius: float, amount: float) -> void:
	for m in minions:
		if m.team == "red" and m.pos.distance_to(hero_pos) <= radius:
			m.hp -= amount
	for b in bots:
		if b.team == "red" and b.hp > 0 and b.pos.distance_to(hero_pos) <= radius:
			b.hp -= amount
	for z in zombies:
		if z.hp > 0 and z.pos.distance_to(hero_pos) <= radius:
			z.hp -= amount
			if z.hp <= 0 and not z.get("defeated", false):
				z["defeated"] = true
				hero_gold += 20
				hero_kills += 1
				_gain_hero_xp(int(z.get("xp", 60)))
	for t in red_towers:
		if t.hp > 0 and t.pos.distance_to(hero_pos) <= radius:
			t.hp -= amount * 0.35

func _nearest_enemy(origin: Vector2, radius: float) -> Dictionary:
	var best := {}
	var best_d := radius
	for m in minions:
		if m.team == "red" and m.hp > 0:
			var d: float = origin.distance_to(m.pos)
			if d < best_d:
				best = {"kind": "minion", "item": m}
				best_d = d
	for b in bots:
		if b.team == "red" and b.hp > 0:
			var d: float = origin.distance_to(b.pos)
			if d < best_d:
				best = {"kind": "bot", "item": b}
				best_d = d
	for z in zombies:
		if z.hp > 0:
			var dz: float = origin.distance_to(z.pos)
			if dz < best_d:
				best = {"kind": "zombie", "item": z}
				best_d = dz
	return best

func _damage_target(target: Dictionary, amount: float) -> void:
	if target.is_empty():
		return
	var item: Dictionary = target.item
	item.hp -= amount
	if item.hp <= 0 and not item.get("defeated", false):
		item["defeated"] = true
		if target.kind == "bot":
			hero_gold += 35
			hero_kills += 1
			_gain_hero_xp(100)
		elif target.kind == "zombie":
			hero_gold += 20
			hero_kills += 1
			_gain_hero_xp(int(item.get("xp", 60)))
		else:
			hero_gold += 8
			hero_kills += 1
			_gain_hero_xp(30)

func _gain_hero_xp(amount: int) -> void:
	if hero_level >= 4 and hero_sublevel >= 3:
		return
	hero_xp += amount
	while hero_xp >= hero_xp_to_next and not (hero_level >= 4 and hero_sublevel >= 3):
		hero_xp -= hero_xp_to_next
		if hero_sublevel < 3:
			hero_sublevel += 1
		else:
			hero_level += 1
			hero_sublevel = 1
		hero_max_hp += 8.0
		hero_hp = minf(hero_max_hp, hero_hp + 20.0)
		hero_xp_to_next = 100 + (((hero_level - 1) * 3) + (hero_sublevel - 1)) * 25
	if hero_level >= 4 and hero_sublevel >= 3:
		hero_xp = 0
		hero_xp_to_next = 0

func _update_zombies(delta: float) -> void:
	for z in zombies:
		if z.hp <= 0:
			continue
		var d: float = z.pos.distance_to(hero_pos)
		if d < 185.0:
			var dir: Vector2 = (hero_pos - z.pos).normalized()
			if d > 48.0:
				z.pos += dir * (42.0 if z.kind == "Runner" else 25.0) * delta
			else:
				z.cool -= delta
				if z.cool <= 0.0:
					hero_hp -= 7.0 if z.kind == "Runner" else 13.0
					z.cool = 1.25

func _update_minions(delta: float) -> void:
	for m in minions:
		if m.hp <= 0:
			continue
		var dir := 1.0 if m.team == "blue" else -1.0
		var enemy_team := "red" if m.team == "blue" else "blue"
		var target: Dictionary = {}
		var dist := 75.0
		for other in minions:
			if other.team == enemy_team and other.hp > 0 and absf(other.pos.y - m.pos.y) < 35:
				var d: float = m.pos.distance_to(other.pos)
				if d < dist:
					target = other
					dist = d
		if not target.is_empty():
			m.cool -= delta
			if m.cool <= 0:
				target.hp -= 12
				m.cool = 1.0
		else:
			m.pos.x += dir * 48.0 * delta
			var enemy_towers = red_towers if m.team == "blue" else blue_towers
			for tower in enemy_towers:
				if tower.hp > 0 and absf(tower.pos.y - m.pos.y) < 38 and absf(tower.pos.x - m.pos.x) < 45:
					m.pos.x -= dir * 48.0 * delta
					m.cool -= delta
					if m.cool <= 0:
						tower.hp -= 8
						m.cool = 1.0
					break
	minions = minions.filter(func(m): return m.hp > 0 and m.pos.x > 30 and m.pos.x < 1250)

func _update_bots(delta: float) -> void:
	for b in bots:
		if b.hp <= 0:
			continue
		var target_pos := hero_pos if b.team == "red" else Vector2(640, 360)
		var nearest = _nearest_enemy(b.pos, 65.0)
		if not nearest.is_empty() and ((nearest.item.team if nearest.kind == "minion" else nearest.item.team) != b.team):
			b.cool -= delta
			if b.cool <= 0:
				nearest.item.hp -= 16
				b.cool = 1.1
		else:
			var direction: Vector2 = (target_pos - b.pos).normalized()
			b.pos += direction * 28.0 * delta
		b.pos.x = clampf(b.pos.x, 90, 1190)
		b.pos.y = clampf(b.pos.y, 115, 635)

func _update_towers(delta: float) -> void:
	for tower in red_towers:
		if tower.hp <= 0:
			continue
		for m in minions:
			if m.team == "blue" and m.pos.distance_to(tower.pos) < 170:
				tower.cool = float(tower.get("cool", 0.0)) - delta
				if tower.cool <= 0:
					m.hp -= 24
					tower.cool = 1.2
				break
	if red_towers.all(func(t): return t.hp <= 0) and hero_pos.distance_to(Vector2(1190, 360)) < 100:
		red_base_hp -= 12.0 * delta
	if red_base_hp <= 0:
		game_over = true
		result_text = "VICTORY — ENEMY CORE DESTROYED"
	if blue_base_hp <= 0:
		game_over = true
		result_text = "DEFEAT — YOUR CORE WAS LOST"

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, MAP), Color("#071522"))
	# Three luminous lanes in an original orbital-colony battlefield.
	for y in [170.0, 360.0, 550.0]:
		draw_rect(Rect2(40, y - 39, 1200, 78), Color("#18364a"))
		draw_line(Vector2(40, y), Vector2(1240, y), Color("#47758b"), 2.0)
	# Jungle pockets and terrain islands.
	for p in [Vector2(300, 265), Vector2(500, 265), Vector2(700, 455), Vector2(930, 265), Vector2(300, 455), Vector2(760, 265)]:
		draw_circle(p, 48, Color("#102f32"))
		draw_arc(p, 48, 0, TAU, 36, Color("#2c6a60"), 3)
		draw_circle(p + Vector2(8, -6), 13, Color("#326b5e"))
	# Core bases.
	_draw_core(Vector2(82, 360), BLUE, blue_base_hp)
	_draw_core(Vector2(1198, 360), RED, red_base_hp)
	for t in blue_towers: _draw_tower(t, BLUE)
	for t in red_towers: _draw_tower(t, RED)
	for m in minions:
		var c := BLUE if m.team == "blue" else RED
		draw_circle(m.pos, 10, c)
		draw_arc(m.pos, 13, 0, TAU, 24, Color.WHITE, 1.5)
		draw_rect(Rect2(m.pos + Vector2(-12, -18), Vector2(24 * maxf(0, m.hp) / 45.0, 3)), Color("#9cff9c"))
	for b in bots:
		if b.hp > 0:
			var c := BLUE if b.team == "blue" else RED
			_draw_warrior(b.pos, c, 15, b.hero)
	for z in zombies:
		if z.hp > 0:
			var zsize := 13.0 if z.kind == "Runner" else (20.0 if z.kind == "Brute" else 27.0)
			var zcolor := Color("#83a36c") if z.kind == "Runner" else Color("#718b65")
			draw_circle(z.pos, zsize, zcolor)
			draw_circle(z.pos + Vector2(-4, -4), 3, Color("#ff3f52"))
			draw_circle(z.pos + Vector2(4, -4), 3, Color("#ff3f52"))
			draw_rect(Rect2(z.pos + Vector2(-zsize, -zsize - 8), Vector2(zsize * 2.0 * z.hp / z.max_hp, 4)), RED)
	_draw_warrior(hero_pos, GOLD, 23, HERO_NAMES[hero_pick])
	# Header and battle HUD.
	draw_rect(Rect2(0, 0, 1280, 78), Color(0.02, 0.06, 0.11, 0.92))
	draw_string(ThemeDB.fallback_font, Vector2(24, 31), "SPACE FALCON 5  /  ORBITAL CONFLICT", HORIZONTAL_ALIGNMENT_LEFT, 600, 22, Color("#e4f5ff"))
	draw_string(ThemeDB.fallback_font, Vector2(24, 58), "20 HEROES  •  ZOMBIE MUTANTS  •  3 LANES", HORIZONTAL_ALIGNMENT_LEFT, 720, 14, Color("#87b8d0"))
	draw_string(ThemeDB.fallback_font, Vector2(760, 58), "PICK 1-20: TAP TOP STRIP", HORIZONTAL_ALIGNMENT_LEFT, 480, 13, Color("#f5c96a"))
	draw_string(ThemeDB.fallback_font, Vector2(930, 36), "HP %d  SH %d  GOLD %d  LV %d.%d  KILLS %d" % [int(hero_hp), int(hero_shield), hero_gold, hero_level, hero_sublevel, hero_kills], HORIZONTAL_ALIGNMENT_LEFT, 340, 17, GOLD)
	draw_rect(Rect2(0, 680, 1280, 40), Color(0.02, 0.06, 0.11, 0.92))
	draw_string(ThemeDB.fallback_font, Vector2(24, 706), "HERO %02d: %s (%s)   •   JOYSTICK: MOVE   •   ATTACK   •   Q: SKILL" % [hero_pick + 1, HERO_NAMES[hero_pick], HERO_ROLES[hero_pick]], HORIZONTAL_ALIGNMENT_LEFT, 1050, 14, Color("#c5deed"))
	_draw_mobile_hud()
	if game_over:
		draw_rect(Rect2(220, 270, 840, 150), Color(0.01, 0.04, 0.08, 0.95))
		draw_string(ThemeDB.fallback_font, Vector2(310, 355), result_text, HORIZONTAL_ALIGNMENT_CENTER, 660, 26, GOLD)

func _draw_core(pos: Vector2, c: Color, hp: float) -> void:
	draw_circle(pos, 43, Color(c.r, c.g, c.b, 0.15))
	draw_arc(pos, 42, 0, TAU, 48, c, 5)
	draw_circle(pos, 23, Color("#172d42"))
	draw_circle(pos, 10, c)
	draw_string(ThemeDB.fallback_font, pos + Vector2(-35, 62), "CORE %d" % int(hp), HORIZONTAL_ALIGNMENT_CENTER, 70, 12, Color.WHITE)

func _draw_tower(t: Dictionary, c: Color) -> void:
	if t.hp <= 0:
		draw_circle(t.pos, 19, Color("#3a414a"))
		return
	draw_circle(t.pos, 28, Color(c.r, c.g, c.b, 0.15))
	draw_colored_polygon(PackedVector2Array([t.pos + Vector2(0, -25), t.pos + Vector2(20, 15), t.pos + Vector2(-20, 15)]), c)
	draw_arc(t.pos, 28, 0, TAU, 36, Color.WHITE, 2)
	draw_rect(Rect2(t.pos + Vector2(-22, -38), Vector2(44 * t.hp / 300.0, 4)), Color("#a5ffb5"))

func _draw_warrior(p: Vector2, c: Color, s: float, label: String) -> void:
	draw_circle(p + Vector2(0, 5), s + 4, Color(0, 0, 0, 0.35))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-s, -s * 0.4), p + Vector2(-s * 0.55, s), p + Vector2(s * 0.55, s), p + Vector2(s, -s * 0.4), p + Vector2(0, -s)]), c)
	draw_arc(p, s + 2, 0, TAU, 28, Color("#eaf8ff"), 2)
	draw_circle(p + Vector2(0, -s * 0.65), s * 0.43, Color("#132b40"))
	draw_line(p + Vector2(0, -s * 0.7), p + Vector2(s * 0.75, -s * 0.85), GOLD, 3)
	if s > 20:
		draw_string(ThemeDB.fallback_font, p + Vector2(-35, -s - 12), label, HORIZONTAL_ALIGNMENT_CENTER, 70, 12, Color.WHITE)

func _draw_mobile_hud() -> void:
	draw_circle(Vector2(110, 585), 72, Color(0.35, 0.6, 0.8, 0.22))
	draw_arc(Vector2(110, 585), 72, 0, TAU, 40, Color("#9ddcff"), 3)
	draw_circle(Vector2(110, 585) + move_vector * 43, 27, Color("#b8d9ef"))
	draw_circle(Vector2(1145, 585), 58, Color(0.1, 0.6, 0.8, 0.38))
	draw_arc(Vector2(1145, 585), 60, 0, TAU, 40, Color("#8feaff"), 4)
	draw_string(ThemeDB.fallback_font, Vector2(1110, 592), "ATTACK", HORIZONTAL_ALIGNMENT_LEFT, 80, 15, Color.WHITE)
	for i in range(4):
		var p := Vector2(900.0 + i * 90.0, 500.0)
		var tint := GOLD if i == 3 else Color("#d8b7ff")
		draw_circle(p, 40, Color(tint.r, tint.g, tint.b, 0.35))
		draw_arc(p, 42, 0, TAU, 36, tint, 3)
		draw_string(ThemeDB.fallback_font, p + Vector2(-25, 5), ["S1", "S2", "S3", "ULT"][i], HORIZONTAL_ALIGNMENT_CENTER, 50, 14, Color.WHITE)
		draw_string(ThemeDB.fallback_font, p + Vector2(-39, 57), HERO_POWER_NAMES[hero_pick][i], HORIZONTAL_ALIGNMENT_CENTER, 80, 10, Color.WHITE)
