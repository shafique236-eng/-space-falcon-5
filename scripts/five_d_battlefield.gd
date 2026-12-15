extends RefCounted
# Space Falcon 5: whole-arena immersive presentation layer.
# Software-side 5D-style effects: atmosphere, depth, motion, particles and lighting.
# Physical wind, water, moving seats and scent require external hardware.

static func apply(arena: Node3D) -> void:
	_enhance_environment(arena)
	_build_battlefield(arena)
	_add_ambient_particles(arena)

static func _enhance_environment(arena: Node3D) -> void:
	for child in arena.get_children():
		if child is WorldEnvironment:
			var env: Environment = child.environment
			if env:
				env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
				env.glow_enabled = true
				env.glow_intensity = 0.7
				env.glow_bloom = 0.18
				env.fog_enabled = true
				env.fog_light_color = Color(0.12, 0.27, 0.38)
				env.fog_density = 0.008
				env.fog_sky_affect = 0.45
			break

static func _build_battlefield(arena: Node3D) -> void:
	# Large fractured energy pylons around the combat zone.
	for i in range(16):
		var angle := TAU * float(i) / 16.0
		var radius := 16.5 + float(i % 3) * 1.1
		var pylon := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.05
		mesh.bottom_radius = 0.62
		mesh.height = 3.8 + float(i % 4) * 0.7
		pylon.mesh = mesh
		pylon.position = Vector3(cos(angle) * radius, mesh.height * 0.5, sin(angle) * radius)
		pylon.rotation = Vector3(0.12 * sin(angle), angle, 0.16 * cos(angle))
		pylon.material_override = _material(Color(0.04, 0.22, 0.31), Color(0.02, 0.48, 0.72))
		arena.add_child(pylon)
		var beacon := MeshInstance3D.new()
		var orb := SphereMesh.new()
		orb.radius = 0.22
		orb.height = 0.44
		beacon.mesh = orb
		beacon.position = pylon.position + Vector3(0, mesh.height * 0.48, 0)
		beacon.material_override = _material(Color(0.25, 0.85, 1.0), Color(0.12, 0.8, 1.0))
		arena.add_child(beacon)

	# Broken terrain plates and glowing fissures add scale and battlefield depth.
	for i in range(22):
		var angle := TAU * float(i) / 22.0
		var radius := 7.0 + float((i * 7) % 9)
		var shard := MeshInstance3D.new()
		var shard_mesh := BoxMesh.new()
		shard_mesh.size = Vector3(1.0 + float(i % 3) * 0.5, 0.18, 0.45)
		shard.mesh = shard_mesh
		shard.position = Vector3(cos(angle) * radius, 0.12, sin(angle) * radius)
		shard.rotation.y = angle
		shard.rotation.z = 0.08 * sin(float(i))
		shard.material_override = _material(Color(0.025, 0.09, 0.14), Color(0.0, 0.16, 0.25))
		arena.add_child(shard)

	# Energy conduits trace a few paths through the arena floor.
	for z in [-10.0, 0.0, 10.0]:
		var line := MeshInstance3D.new()
		var line_mesh := BoxMesh.new()
		line_mesh.size = Vector3(30.0, 0.035, 0.07)
		line.mesh = line_mesh
		line.position = Vector3(0, 0.055, z)
		line.material_override = _material(Color(0.08, 0.4, 0.55), Color(0.03, 0.28, 0.48))
		arena.add_child(line)

static func _add_ambient_particles(arena: Node3D) -> void:
	# Drifting battlefield dust and embers. Particle count kept modest for mobile GPUs.
	for i in range(4):
		var particles := GPUParticles3D.new()
		particles.name = "FiveD_AmbientParticles_%d" % i
		particles.position = Vector3(-12.0 + float(i) * 8.0, 2.0, -8.0 + float(i % 2) * 16.0)
		particles.amount = 36
		particles.lifetime = 5.0
		particles.visibility_aabb = AABB(Vector3(-24, -2, -24), Vector3(48, 12, 48))
		var process := ParticleProcessMaterial.new()
		process.direction = Vector3(0.15, 0.8, 0.08)
		process.spread = 65.0
		process.initial_velocity_min = 0.12
		process.initial_velocity_max = 0.55
		process.gravity = Vector3(0, 0.08, 0)
		process.scale_min = 0.025
		process.scale_max = 0.075
		process.color = Color(0.25, 0.75, 1.0, 0.7) if i % 2 == 0 else Color(1.0, 0.38, 0.12, 0.65)
		particles.process_material = process
		var draw_mesh := SphereMesh.new()
		draw_mesh.radius = 0.045
		draw_mesh.height = 0.09
		var draw := MeshInstance3D.new()
		draw.mesh = draw_mesh
		draw.material_override = _material(Color(0.35, 0.8, 1.0), Color(0.35, 0.8, 1.0))
		particles.draw_pass_1 = draw
		particles.emitting = true
		arena.add_child(particles)

static func _material(base: Color, glow: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = base
	material.metallic = 0.68
	material.roughness = 0.28
	material.emission_enabled = true
	material.emission = glow
	return material
