extends Node3D

const FiveDBattlefield = preload("res://scripts/five_d_battlefield.gd")
# Space Falcon 5 — first true-3D gameplay slice.
# Procedural placeholder models/effects are original geometry; replace with authored rigged assets in later art passes.

const HERO_COLOR := Color(0.18, 0.72, 1.0)
const ENEMY_COLOR := Color(0.42, 0.68, 0.34)
const SKILL_NAMES := ["ENERGY LANCE", "PLASMA RING", "PHASE DASH", "NOVA BURST"]
const SKILL_COOLDOWNS := [3.0, 7.0, 9.0, 18.0]

var player: Node3D
var camera: Camera3D
var enemies: Array[Node3D] = []
var cooldowns := [0.0, 0.0, 0.0, 0.0]
var move_input := Vector2.ZERO
var attack_requested := false
var skill_requested := -1
var elapsed := 0.0
var kills := 0
var hero_level := 1
var xp := 0
var hud_label: Label
var player_parts: Array[Node3D] = []
var hero_roster: Array = []
var selected_hero_name := "Vanguard"
var impact_shake := 0.0
var impact_strength := 0.0
var hero_visual_root: Node3D

func _ready() -> void:
	_load_hero_roster()
	_build_world()
	FiveDBattlefield.apply(self)
	_build_player()
	_build_enemies()
	_build_camera()
	_build_mobile_hud()

func _process(delta: float) -> void:
	elapsed += delta
	for i in range(4):
		cooldowns[i] = maxf(0.0, cooldowns[i] - delta)
	_update_player(delta)
	_update_enemies(delta)
	_update_camera(delta)
	_animate_player()
	impact_shake = move_toward(impact_shake, 0.0, delta * 2.8)
	if attack_requested:
		_attack()
		attack_requested = false
	if skill_requested >= 0:
		_cast_skill(skill_requested)
		skill_requested = -1
	if hud_label:
		hud_label.text = "%s  |  KILLS %d  |  LV %d  |  XP %d  |  HEROES %d" % [selected_hero_name, kills, hero_level, xp, hero_roster.size()]

func _load_hero_roster() -> void:
	var file := FileAccess.open("res://data/hero_roster_3d.json", FileAccess.READ)
	if file:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary and parsed.has("heroes"):
			hero_roster = parsed["heroes"]

func _build_world() -> void:
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.015, 0.035, 0.12)
	sky_material.sky_horizon_color = Color(0.08, 0.18, 0.26)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.38, 0.5, 0.68)
	environment.ambient_light_energy = 0.7
	environment_node.environment = environment
	add_child(environment_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(42, 42)
	ground.mesh = plane
	ground.material_override = _mat(Color(0.025, 0.07, 0.11))
	add_child(ground)
	for x in range(-20, 21, 2):
		_add_box(Vector3(x, 0.015, 0), Vector3(0.025, 0.02, 40), Color(0.08, 0.24, 0.31))
	for z in range(-20, 21, 2):
		_add_box(Vector3(0, 0.016, z), Vector3(40, 0.02, 0.025), Color(0.08, 0.24, 0.31))
	_add_box(Vector3(0, 0.2, -20), Vector3(42, 0.4, 0.5), Color(0.08, 0.3, 0.42))
	_add_box(Vector3(0, 0.2, 20), Vector3(42, 0.4, 0.5), Color(0.08, 0.3, 0.42))
	for i in range(12):
		var pillar := _add_box(Vector3(-16 + i * 2.9, 1.0, -17 if i % 2 == 0 else 17), Vector3(0.7, 2.0, 0.7), Color(0.08, 0.28, 0.36))
		pillar.rotation.y = float(i) * 0.21
	_add_box(Vector3(0, 0.1, 0), Vector3(8, 0.18, 8), Color(0.04, 0.16, 0.22))

func _build_player() -> void:
	player = Node3D.new()
	player.name = "FalconHero3D"
	player.position = Vector3(0, 0, 5)
	add_child(player)
	hero_visual_root = Node3D.new()
	player.add_child(hero_visual_root)
	_build_hero_model(hero_visual_root, selected_hero_name, _hero_role(selected_hero_name))


func _build_enemies() -> void:
	for i in range(5):
		var enemy := Node3D.new()
		enemy.name = "MutantZombie3D_%d" % i
		enemy.position = Vector3(-8 + i * 4, 0, -8 - (i % 2) * 3)
		add_child(enemy)
		_build_humanoid(enemy, ENEMY_COLOR, true)
		enemies.append(enemy)


# Space Falcon 5 original procedural 3D hero armor set.
# This creates detailed real-time 3D meshes; it is not physical 5D or a scanned/rigged AAA asset.
func _hero_role(hero_name: String) -> String:
	for hero in hero_roster:
		if String(hero.get("name", "")) == hero_name:
			return String(hero.get("role", "Fighter"))
	return "Fighter"

func _hero_color(hero_name: String) -> Color:
	var palette := {
		"Vanguard": Color(0.12, 0.62, 0.95), "Astra": Color(0.55, 0.32, 1.0),
		"Bulwark": Color(0.24, 0.42, 0.62), "Wraith": Color(0.24, 0.16, 0.38),
		"Pyra": Color(0.95, 0.24, 0.07), "Frostbyte": Color(0.25, 0.82, 1.0),
		"Volt": Color(0.95, 0.78, 0.12), "Terra": Color(0.36, 0.52, 0.25),
		"Nova": Color(0.95, 0.48, 0.12), "Rift": Color(0.42, 0.18, 0.72),
		"Solara": Color(1.0, 0.72, 0.22), "Drakon": Color(0.55, 0.16, 0.12),
		"Echo": Color(0.15, 0.82, 0.72), "Aegis": Color(0.48, 0.68, 0.82),
		"Venom": Color(0.28, 0.72, 0.22), "Zephyr": Color(0.48, 0.82, 0.9),
		"Titan": Color(0.48, 0.42, 0.34), "Lumen": Color(0.9, 0.88, 0.58),
		"Cipher": Color(0.35, 0.28, 0.82), "Onyx": Color(0.12, 0.13, 0.2)
	}
	return palette.get(hero_name, HERO_COLOR)

func _build_hero_model(root: Node3D, hero_name: String, role: String) -> void:
	var tint := _hero_color(hero_name)
	var dark := tint.darkened(0.48)
	var glow := tint.lightened(0.62)
	# Layered undersuit, chest plate, reactor core, helmet and visor.
	_hero_capsule(root, Vector3(0, 1.12, 0), Vector3(0.46, 0.78, 0.32), dark)
	_hero_box(root, Vector3(0, 1.58, -0.015), Vector3(0.94, 0.68, 0.42), tint)
	_hero_box(root, Vector3(0, 1.57, -0.245), Vector3(0.48, 0.42, 0.075), tint.lightened(0.24))
	_hero_sphere(root, Vector3(0, 1.58, -0.30), Vector3(0.17, 0.17, 0.08), glow, true)
	_hero_capsule(root, Vector3(0, 2.02, 0), Vector3(0.18, 0.24, 0.18), dark)
	_hero_sphere(root, Vector3(0, 2.28, 0), Vector3(0.34, 0.40, 0.31), tint.darkened(0.12))
	_hero_box(root, Vector3(0, 2.30, -0.275), Vector3(0.43, 0.13, 0.075), glow)
	_hero_box(root, Vector3(0, 2.53, 0), Vector3(0.40, 0.10, 0.35), dark)
	# Shoulder armor, gauntlets, knee plates and boots.
	for side in [-1.0, 1.0]:
		_hero_sphere(root, Vector3(side * 0.55, 1.78, 0), Vector3(0.34, 0.30, 0.34), tint.lightened(0.12))
		_hero_capsule(root, Vector3(side * 0.67, 1.42, 0), Vector3(0.18, 0.52, 0.19), dark)
		_hero_box(root, Vector3(side * 0.68, 1.20, -0.035), Vector3(0.25, 0.22, 0.25), tint)
		_hero_capsule(root, Vector3(side * 0.23, 0.62, 0), Vector3(0.20, 0.68, 0.22), dark)
		_hero_box(root, Vector3(side * 0.23, 0.18, -0.09), Vector3(0.29, 0.22, 0.44), tint)
		_hero_box(root, Vector3(side * 0.23, 0.89, -0.13), Vector3(0.24, 0.22, 0.27), tint.lightened(0.18))
	# Role-based silhouettes: heavy tanks, agile assassins, arcane mages and healers.
	match role:
		"Tank":
			for side in [-1.0, 1.0]:
				_hero_box(root, Vector3(side * 0.78, 1.78, 0), Vector3(0.34, 0.48, 0.48), tint.lightened(0.18))
			_hero_box(root, Vector3(0, 2.78, 0.05), Vector3(0.20, 0.42, 0.18), glow)
			_hero_box(root, Vector3(0, 1.42, 0.30), Vector3(0.82, 0.72, 0.12), dark)
		"Assassin":
			_hero_box(root, Vector3(0, 2.62, 0.08), Vector3(0.18, 0.46, 0.20), tint)
			_hero_box(root, Vector3(-0.82, 1.82, 0.12), Vector3(0.12, 0.62, 0.12), glow, Vector3(0, 0, -0.5))
			_hero_box(root, Vector3(0.82, 1.82, 0.12), Vector3(0.12, 0.62, 0.12), glow, Vector3(0, 0, 0.5))
		"Mage":
			_hero_sphere(root, Vector3(0, 2.82, 0), Vector3(0.22, 0.22, 0.22), glow, true)
			_hero_box(root, Vector3(0, 0.98, 0.24), Vector3(0.72, 0.12, 0.12), glow)
		"Support":
			_hero_box(root, Vector3(0, 2.70, 0.05), Vector3(0.12, 0.32, 0.12), glow)
			_hero_sphere(root, Vector3(0, 2.88, 0.05), Vector3(0.25, 0.25, 0.25), glow, true)
		_:
			_hero_box(root, Vector3(0, 2.67, 0.02), Vector3(0.16, 0.28, 0.16), glow)
	# Back fins, signature energy weapon and glowing armor seams.
	_hero_box(root, Vector3(-0.38, 1.78, 0.34), Vector3(0.22, 0.82, 0.12), dark, Vector3(0, 0, -0.28))
	_hero_box(root, Vector3(0.38, 1.78, 0.34), Vector3(0.22, 0.82, 0.12), dark, Vector3(0, 0, 0.28))
	_hero_box(root, Vector3(0.78, 1.22, -0.10), Vector3(0.10, 0.78, 0.10), glow, Vector3(0, 0, -0.18))
	_hero_sphere(root, Vector3(0.78, 1.66, -0.10), Vector3(0.19, 0.19, 0.19), tint, true)
	for y in [1.35, 1.72, 2.12]:
		_hero_box(root, Vector3(0, y, -0.31), Vector3(0.54, 0.035, 0.025), glow)

func _hero_box(parent: Node3D, at: Vector3, dimensions: Vector3, tint: Color, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	node.mesh = mesh
	node.position = at
	node.rotation = rotation
	node.material_override = _hero_material(tint)
	parent.add_child(node)
	return node

func _hero_sphere(parent: Node3D, at: Vector3, dimensions: Vector3, tint: Color, emissive: bool = false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	node.mesh = mesh
	node.position = at
	node.scale = dimensions
	node.material_override = _hero_material(tint, emissive)
	parent.add_child(node)
	return node

func _hero_capsule(parent: Node3D, at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	node.mesh = mesh
	node.position = at
	node.scale = dimensions
	node.material_override = _hero_material(tint)
	parent.add_child(node)
	return node

func _hero_material(tint: Color, emissive: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = 0.72
	material.roughness = 0.24
	if emissive:
		material.emission_enabled = true
		material.emission = tint
	return material


func _build_humanoid(root: Node3D, tint: Color, monster: bool) -> void:
	var body := _add_sphere(root, Vector3(0, 1.25, 0), Vector3(0.52, 0.72, 0.34), tint)
	var chest := _add_sphere(root, Vector3(0, 1.65, -0.02), Vector3(0.62, 0.48, 0.38), tint.lightened(0.15))
	var head := _add_sphere(root, Vector3(0, 2.25, -0.02), Vector3(0.34, 0.38, 0.32), Color(0.72, 0.82, 0.9) if not monster else Color(0.55, 0.72, 0.4))
	var visor := _add_sphere(root, Vector3(0, 2.28, -0.31), Vector3(0.25, 0.12, 0.08), Color(0.15, 0.92, 1.0) if not monster else Color(1.0, 0.12, 0.08))
	var left_arm := _add_capsule(root, Vector3(-0.66, 1.48, 0), Vector3(0.16, 0.58, 0.16), tint.darkened(0.1))
	var right_arm := _add_capsule(root, Vector3(0.66, 1.48, 0), Vector3(0.16, 0.58, 0.16), tint.darkened(0.1))
	var left_leg := _add_capsule(root, Vector3(-0.23, 0.55, 0), Vector3(0.19, 0.62, 0.19), tint.darkened(0.25))
	var right_leg := _add_capsule(root, Vector3(0.23, 0.55, 0), Vector3(0.19, 0.62, 0.19), tint.darkened(0.25))
	if root == player:
		player_parts = [left_arm, right_arm, left_leg, right_leg]
	if monster:
		_add_sphere(root, Vector3(-0.16, 2.3, -0.29), Vector3(0.055, 0.055, 0.04), Color.RED)
		_add_sphere(root, Vector3(0.16, 2.3, -0.29), Vector3(0.055, 0.055, 0.04), Color.RED)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0, 13, 18)
	camera.rotation_degrees = Vector3(-34, 0, 0)
	camera.current = true
	add_child(camera)

func _build_mobile_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_label = Label.new()
	hud_label.position = Vector2(18, 12)
	hud_label.add_theme_font_size_override("font_size", 22)
	hud_label.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	layer.add_child(hud_label)
	var controls := HBoxContainer.new()
	controls.anchor_left = 0.0
	controls.anchor_top = 1.0
	controls.anchor_right = 1.0
	controls.anchor_bottom = 1.0
	controls.offset_left = 12
	controls.offset_top = -82
	controls.offset_right = -12
	controls.offset_bottom = -10
	controls.add_theme_constant_override("separation", 8)
	layer.add_child(controls)
	for label in ["◀", "▲", "▼", "▶", "ATTACK", "S1", "S2", "S3", "ULT"]:
		var button := Button.new()
		button.text = label
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(48, 58)
		button.add_theme_font_size_override("font_size", 17)
		controls.add_child(button)
		if label == "◀":
			button.button_down.connect(_set_move_x.bind(-1))
			button.button_up.connect(_clear_move_x.bind(-1))
		elif label == "▶":
			button.button_down.connect(_set_move_x.bind(1))
			button.button_up.connect(_clear_move_x.bind(1))
		elif label == "▲":
			button.button_down.connect(_set_move_y.bind(-1))
			button.button_up.connect(_clear_move_y.bind(-1))
		elif label == "▼":
			button.button_down.connect(_set_move_y.bind(1))
			button.button_up.connect(_clear_move_y.bind(1))
		elif label == "ATTACK":
			button.pressed.connect(func(): attack_requested = true)
		else:
			var slot := ["S1", "S2", "S3", "ULT"].find(label)
			button.pressed.connect(func(): skill_requested = slot)

func _update_player(delta: float) -> void:
	var axis := Vector2(Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"), Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up"))
	axis += move_input
	if axis.length() > 1.0:
		axis = axis.normalized()
	player.position.x += axis.x * 7.0 * delta
	player.position.z += axis.y * 7.0 * delta
	player.position.x = clampf(player.position.x, -18, 18)
	player.position.z = clampf(player.position.z, -18, 18)
	if axis.length() > 0.05:
		player.rotation.y = atan2(axis.x, axis.y)

func _update_enemies(delta: float) -> void:
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var direction := player.position - enemy.position
		direction.y = 0
		if direction.length() > 1.5:
			enemy.position += direction.normalized() * 1.5 * delta
			enemy.rotation.y = atan2(direction.x, direction.z)

func _update_camera(delta: float) -> void:
	var target := player.global_position + Vector3(0, 12, 16)
	if impact_shake > 0.01:
		var shake_offset := Vector3(sin(elapsed * 71.0), cos(elapsed * 83.0), sin(elapsed * 59.0)) * impact_shake * impact_strength
		target += shake_offset
	camera.global_position = camera.global_position.lerp(target, minf(1.0, delta * 4.0))
	camera.look_at(player.global_position + Vector3(0, 0.8, 0), Vector3.UP)

func _animate_player() -> void:
	var moving := move_input.length() > 0.05 or Input.is_action_pressed("ui_up") or Input.is_action_pressed("ui_down") or Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right")
	var swing := sin(elapsed * (10.0 if moving else 2.0)) * (0.42 if moving else 0.035)
	if player_parts.size() == 4:
		player_parts[0].rotation.x = swing
		player_parts[1].rotation.x = -swing
		player_parts[2].rotation.x = -swing
		player_parts[3].rotation.x = swing
	if is_instance_valid(hero_visual_root):
		hero_visual_root.position.y = 0.035 * sin(elapsed * (10.0 if moving else 2.0))
		hero_visual_root.rotation.z = sin(elapsed * 5.0) * (0.035 if moving else 0.012)

func _attack() -> void:
	var target := _nearest_enemy(3.0)
	if target:
		_damage_enemy(target, 35.0)
		_spawn_burst(player.global_position + Vector3(0, 1.2, -1.2), Color(0.2, 0.85, 1.0), 0.7)
		_trigger_impact_feedback(0.32, 0.16)

func _cast_skill(slot: int) -> void:
	if slot < 0 or slot > 3 or cooldowns[slot] > 0:
		return
	cooldowns[slot] = SKILL_COOLDOWNS[slot]
	_trigger_impact_feedback(0.55 if slot < 3 else 0.95, 0.22 if slot < 3 else 0.42)
	match slot:
		0:
			_spawn_projectile()
			_damage_nearby(4.5, 55.0)
		1:
			_spawn_ring()
			_damage_nearby(6.0, 45.0)
		2:
			var forward := -player.global_basis.z
			player.position += forward * 5.0
			_spawn_burst(player.global_position, Color(0.55, 0.3, 1.0), 1.8)
			_damage_nearby(2.5, 65.0)
		3:
			_spawn_nova()
			_damage_nearby(10.0, 130.0)

func _nearest_enemy(radius: float) -> Node3D:
	var best: Node3D
	var best_distance := radius
	for enemy in enemies:
		if is_instance_valid(enemy):
			var d := player.global_position.distance_to(enemy.global_position)
			if d < best_distance:
				best = enemy
				best_distance = d
	return best

func _damage_nearby(radius: float, damage: float) -> void:
	for enemy in enemies.duplicate():
		if is_instance_valid(enemy) and player.global_position.distance_to(enemy.global_position) <= radius:
			_damage_enemy(enemy, damage)

func _damage_enemy(enemy: Node3D, damage: float) -> void:
	if not is_instance_valid(enemy):
		return
	var health := float(enemy.get_meta("health", 100.0)) - damage
	enemy.set_meta("health", health)
	_trigger_impact_feedback(0.48, 0.14)
	if health <= 0:
		_trigger_impact_feedback(0.72, 0.26)
		kills += 1
		xp += 100
		if xp >= hero_level * 100 and hero_level < 12:
			xp -= hero_level * 100
			hero_level += 1
		enemies.erase(enemy)
		_spawn_burst(enemy.global_position + Vector3(0, 1, 0), Color(0.5, 1.0, 0.35), 2.0)
		enemy.queue_free()


# Mobile sensory feedback: camera impact and device vibration where supported.
func _trigger_impact_feedback(strength: float, duration: float) -> void:
	impact_strength = maxf(impact_strength, strength)
	impact_shake = maxf(impact_shake, duration * 3.2)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(duration)

func _spawn_projectile() -> void:
	var orb := _add_sphere(self, player.global_position + Vector3(0, 1.4, -1), Vector3.ONE * 0.3, Color(0.1, 0.8, 1.0))
	var target := _nearest_enemy(14.0)
	var destination := target.global_position + Vector3(0, 1, 0) if target else player.global_position + Vector3(0, 1, -10)
	var tween := create_tween()
	tween.tween_property(orb, "global_position", destination, 0.38)
	tween.parallel().tween_property(orb, "scale", Vector3.ONE * 1.3, 0.38)
	tween.tween_callback(_free_if_valid.bind(orb))

func _spawn_ring() -> void:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.12
	mesh.outer_radius = 0.28
	ring.mesh = mesh
	ring.material_override = _mat(Color(1.0, 0.35, 0.08))
	ring.position = player.global_position + Vector3(0, 0.12, 0)
	add_child(ring)
	var tween := create_tween()
	tween.tween_property(ring, "scale", Vector3.ONE * 12.0, 0.55)
	tween.parallel().tween_property(ring, "position:y", 1.4, 0.55)
	tween.tween_callback(_free_if_valid.bind(ring))

func _spawn_nova() -> void:
	_spawn_burst(player.global_position + Vector3(0, 1.5, 0), Color(0.35, 0.7, 1.0), 5.5)
	var flash := _add_sphere(self, player.global_position + Vector3(0, 1.5, 0), Vector3.ONE * 0.5, Color(0.65, 0.9, 1.0, 0.7))
	var tween := create_tween()
	tween.tween_property(flash, "scale", Vector3.ONE * 11.0, 0.5)
	tween.parallel().tween_property(flash, "transparency", 1.0, 0.5)
	tween.tween_callback(_free_if_valid.bind(flash))

func _spawn_burst(at: Vector3, tint: Color, size: float) -> void:
	var burst := _add_sphere(self, at, Vector3.ONE * 0.15, tint)
	var tween := create_tween()
	tween.tween_property(burst, "scale", Vector3.ONE * size, 0.32)
	tween.parallel().tween_property(burst, "transparency", 1.0, 0.32)
	tween.tween_callback(_free_if_valid.bind(burst))

func _add_box(at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	node.mesh = mesh
	node.material_override = _mat(tint)
	node.position = at
	add_child(node)
	return node

func _add_sphere(parent: Node3D, at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	node.mesh = mesh
	node.scale = dimensions
	node.material_override = _mat(tint)
	node.position = at
	parent.add_child(node)
	return node

func _add_capsule(parent: Node3D, at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.5
	mesh.height = 2.0
	node.mesh = mesh
	node.scale = dimensions
	node.material_override = _mat(tint)
	node.position = at
	parent.add_child(node)
	return node

func _mat(tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = 0.28
	material.roughness = 0.42
	material.emission_enabled = tint.get_luminance() > 0.55
	material.emission = tint * 0.35 if material.emission_enabled else Color.BLACK
	return material

func _set_move_x(value: float) -> void:
	move_input.x = value

func _clear_move_x(value: float) -> void:
	if is_equal_approx(move_input.x, value):
		move_input.x = 0.0

func _set_move_y(value: float) -> void:
	move_input.y = value

func _clear_move_y(value: float) -> void:
	if is_equal_approx(move_input.y, value):
		move_input.y = 0.0

func _free_if_valid(node: Node) -> void:
	if is_instance_valid(node):
		node.queue_free()
