extends Node3D

const ARENA_SIZE := 44.0

func _ready() -> void:
	_build_ground()
	_build_paths()
	_build_river_and_bridge()
	_build_boundaries()
	_build_crystal(Vector3(0, 0, -15))
	_spawn_enemies()
	call_deferred("_assign_enemy_targets")

func _build_ground() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 36
	var step := ARENA_SIZE / float(segments)
	for z in range(segments):
		for x in range(segments):
			var x0 := -ARENA_SIZE * 0.5 + float(x) * step
			var x1 := x0 + step
			var z0 := -ARENA_SIZE * 0.5 + float(z) * step
			var z1 := z0 + step
			var p00 := Vector3(x0, _terrain_height(x0, z0), z0)
			var p10 := Vector3(x1, _terrain_height(x1, z0), z0)
			var p01 := Vector3(x0, _terrain_height(x0, z1), z1)
			var p11 := Vector3(x1, _terrain_height(x1, z1), z1)
			surface.add_vertex(p00)
			surface.add_vertex(p01)
			surface.add_vertex(p10)
			surface.add_vertex(p10)
			surface.add_vertex(p01)
			surface.add_vertex(p11)
	surface.generate_normals()
	var terrain_mesh := surface.commit()
	var terrain := MeshInstance3D.new()
	terrain.name = "SculptedGrassTerrain"
	terrain.mesh = terrain_mesh
	var grass_material := StandardMaterial3D.new()
	grass_material.albedo_color = Color(0.15, 0.28, 0.16)
	grass_material.roughness = 1.0
	# Keep the terrain visible from either side while validating generated mesh winding.
	grass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	terrain.material_override = grass_material
	add_child(terrain)
	var terrain_body := StaticBody3D.new()
	terrain_body.name = "TerrainCollision"
	add_child(terrain_body)
	var terrain_collision := CollisionShape3D.new()
	var terrain_shape := ConcavePolygonShape3D.new()
	terrain_shape.set_faces(terrain_mesh.get_faces())
	terrain_collision.shape = terrain_shape
	terrain_body.add_child(terrain_collision)
	# Split the stone lane so the river crossing is a real bridge over open water.
	_box("CentralStoneLaneNear", Vector3(0, 0.16, 7.0), Vector3(5.2, 0.12, 13.0), Color(0.37, 0.39, 0.36), false)
	_box("CentralStoneLaneFar", Vector3(0, 0.16, -11.0), Vector3(5.2, 0.12, 9.0), Color(0.37, 0.39, 0.36), false)
	for x in [-2.0, 2.0]:
		for z in range(-14, 15, 4):
			if z >= -7 and z <= 1:
				continue
			_box("PathEdge", Vector3(x, 0.23, z), Vector3(0.12, 0.12, 3.6), Color(0.52, 0.49, 0.4), false)
	for i in range(34):
		var x := randf_range(-19.0, 19.0)
		var z := randf_range(-19.0, 19.0)
		if absf(x) < 4.0 or absf(z) < 3.0:
			continue
		_box("GrassPatch", Vector3(x, _terrain_height(x, z) + 0.035, z), Vector3(randf_range(0.5, 1.8), 0.025, randf_range(0.5, 1.8)), Color(0.23, randf_range(0.36, 0.43), 0.2), false)

func _terrain_height(x: float, z: float) -> float:
	var rolling_ground := sin(x * 0.19) * 0.16 + cos(z * 0.17) * 0.13 + sin((x + z) * 0.11) * 0.08
	# Carve a shallow, sloped river channel into the terrain instead of laying
	# the water plane over the unmodified ground.
	var river_profile := clampf(1.0 - absf(z + 3.0) / 3.5, 0.0, 1.0)
	return rolling_ground - river_profile * 0.78

func _build_paths() -> void:
	for side in [-1.0, 1.0]:
		for i in range(5):
			var z := -12.0 + float(i) * 6.0
			var slab_x: float = float(side) * 8.0
			var slab_y := _terrain_height(slab_x, z)
			_box("StoneSlab", Vector3(slab_x, slab_y + 0.09, z), Vector3(2.8, 0.18, 2.4), Color(0.39, 0.41, 0.4), true)
		for i in range(4):
			var z := -10.0 + float(i) * 7.0
			var cover_x: float = float(side) * 13.0
			var cover_y := _terrain_height(cover_x, z)
			_box("LowCover", Vector3(cover_x, cover_y + 0.75, z), Vector3(2.4, 1.5, 0.9), Color(0.31, 0.34, 0.31), true)

func _build_river_and_bridge() -> void:
	_box("RiverWater", Vector3(0, -0.24, -3.0), Vector3(ARENA_SIZE, 0.07, 4.7), Color(0.06, 0.31, 0.48, 0.92), false, true)
	for x in range(-20, 21, 4):
		_box("RiverBank", Vector3(float(x), _terrain_height(float(x), -6.3) + 0.05, -6.3), Vector3(3.7, 0.2, 0.45), Color(0.45, 0.42, 0.31), false)
		_box("RiverBank", Vector3(float(x), _terrain_height(float(x), 0.3) + 0.05, 0.3), Vector3(3.7, 0.2, 0.45), Color(0.45, 0.42, 0.31), false)
	_box("BridgeDeck", Vector3(0, 0.18, -3.0), Vector3(11.0, 0.42, 5.6), Color(0.48, 0.44, 0.37), true)
	for plank in range(8):
		_box("BridgePlank", Vector3(0, 0.405, -5.3 + float(plank) * 0.66), Vector3(10.7, 0.07, 0.12), Color(0.34, 0.29, 0.23), false)
	for x in [-5.2, 5.2]:
		_box("BridgeRail", Vector3(x, 0.68, -3.0), Vector3(0.25, 0.7, 5.5), Color(0.3, 0.31, 0.3), true)

func _build_boundaries() -> void:
	for x in [-22.0, 22.0]:
		_box("ArenaWall", Vector3(x, 1.0, 0), Vector3(1.0, 2.0, 44.0), Color(0.26, 0.29, 0.27), true)
	for z in [-22.0, 22.0]:
		_box("ArenaWall", Vector3(0, 1.0, z), Vector3(44.0, 2.0, 1.0), Color(0.26, 0.29, 0.27), true)
	for i in range(18):
		var x := randf_range(-19.0, 19.0)
		var z := randf_range(-19.0, 19.0)
		if absf(x) < 5.0 and absf(z) < 5.0:
			continue
		var rock_size := Vector3(randf_range(0.7, 1.35), randf_range(0.5, 0.95), randf_range(0.7, 1.3))
		var rock := MeshInstance3D.new()
		var rock_mesh := SphereMesh.new()
		rock_mesh.radius = 0.5
		rock_mesh.height = 1.0
		rock.mesh = rock_mesh
		rock.scale = rock_size
		rock.rotation_degrees = Vector3(randf_range(-12.0, 12.0), randf_range(0.0, 360.0), randf_range(-12.0, 12.0))
		var rock_material := StandardMaterial3D.new()
		rock_material.albedo_color = Color(0.29, 0.32, 0.27)
		rock_material.roughness = 1.0
		rock.material_override = rock_material
		rock.position = Vector3(x, _terrain_height(x, z) + rock_size.y * 0.5, z)
		add_child(rock)
		var rock_body := StaticBody3D.new()
		rock_body.position = rock.position
		add_child(rock_body)
		var rock_collision := CollisionShape3D.new()
		var rock_shape := BoxShape3D.new()
		rock_shape.size = rock_size
		rock_collision.shape = rock_shape
		rock_body.add_child(rock_collision)
	_build_trees()


func _build_trees() -> void:
	for point in [Vector3(-12, 0, -12), Vector3(12, 0, -12), Vector3(-13, 0, -4), Vector3(13, 0, -4), Vector3(-17, 0, 15), Vector3(17, 0, 16), Vector3(-10, 0, 18), Vector3(10, 0, 18), Vector3(-19, 0, 8), Vector3(19, 0, 8)]:
		var ground_y := _terrain_height(point.x, point.z)
		var trunk := MeshInstance3D.new()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.18
		trunk_mesh.bottom_radius = 0.3
		trunk_mesh.height = 2.8
		trunk.mesh = trunk_mesh
		var bark := StandardMaterial3D.new()
		bark.albedo_color = Color(0.25, 0.16, 0.1)
		trunk.material_override = bark
		add_child(trunk)
		trunk.position = Vector3(point.x, ground_y + 1.4, point.z)
		var crown := MeshInstance3D.new()
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 1.35
		crown_mesh.height = 2.5
		crown.mesh = crown_mesh
		var leaves := StandardMaterial3D.new()
		leaves.albedo_color = Color(0.12, 0.29, 0.16)
		leaves.roughness = 1.0
		crown.material_override = leaves
		add_child(crown)
		crown.position = Vector3(point.x, ground_y + 3.0, point.z)

func _build_crystal(at: Vector3) -> void:
	var crystal := MeshInstance3D.new()
	var mesh := PrismMesh.new()
	mesh.size = Vector3(1.8, 3.4, 1.8)
	crystal.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.15, 0.78, 1.0)
	material.emission_enabled = true
	material.emission = Color(0.05, 0.42, 0.85)
	crystal.material_override = material
	add_child(crystal)
	crystal.position = at + Vector3.UP * 1.8
	_box("CrystalPedestal", at + Vector3.UP * 0.35, Vector3(3.2, 0.7, 3.2), Color(0.28, 0.31, 0.35), true)

func _assign_enemy_targets() -> void:
	var ranger := get_tree().get_first_node_in_group("ranger_player")
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_method("set_target"):
			enemy.set_target(ranger)

func _spawn_enemies() -> void:
	var enemy_script: Script = load("res://scripts/combat/training_enemy.gd")
	for point in [Vector3(-5, 0, -7), Vector3(5, 0, -8), Vector3(0, 0, -12)]:
		var enemy := CharacterBody3D.new()
		enemy.set_script(enemy_script)
		enemy.name = "TrainingEnemy"
		enemy.position = Vector3(point.x, maxf(_terrain_height(point.x, point.z), 0.22), point.z)
		enemy.add_to_group("enemies")
		enemy.collision_layer = 2
		enemy.collision_mask = 1
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.48
		capsule.height = 1.7
		shape.shape = capsule
		shape.position.y = 0.85
		enemy.add_child(shape)
		var visual := MeshInstance3D.new()
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.48
		mesh.height = 1.7
		visual.mesh = mesh
		visual.name = "Visual"
		visual.position.y = 0.85
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.58, 0.19, 0.17)
		visual.material_override = mat
		enemy.add_child(visual)

		# Temporary monster prototype: a readable horned brute, not a plain capsule.
		visual.position.y = 0.78
		var body_mesh := CapsuleMesh.new()
		body_mesh.radius = 0.39
		body_mesh.height = 1.42
		visual.mesh = body_mesh

		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.34
		head_mesh.height = 0.68
		head.mesh = head_mesh
		head.name = "Head"
		head.position = Vector3(0, 1.62, 0)
		var head_material := StandardMaterial3D.new()
		head_material.albedo_color = Color(0.72, 0.31, 0.23)
		head_material.roughness = 0.88
		head.material_override = head_material
		enemy.add_child(head)

		var eye_material := StandardMaterial3D.new()
		eye_material.albedo_color = Color(1.0, 0.82, 0.36)
		eye_material.emission_enabled = true
		eye_material.emission = Color(0.9, 0.32, 0.06)
		eye_material.emission_energy_multiplier = 1.8
		for eye_x in [-0.13, 0.13]:
			var eye := MeshInstance3D.new()
			var eye_mesh := SphereMesh.new()
			eye_mesh.radius = 0.075
			eye_mesh.height = 0.15
			eye.mesh = eye_mesh
			eye.position = Vector3(eye_x, 1.66, -0.29)
			eye.material_override = eye_material
			enemy.add_child(eye)

		var mouth := MeshInstance3D.new()
		var mouth_mesh := BoxMesh.new()
		mouth_mesh.size = Vector3(0.2, 0.045, 0.045)
		mouth.mesh = mouth_mesh
		mouth.position = Vector3(0, 1.43, -0.315)
		var mouth_material := StandardMaterial3D.new()
		mouth_material.albedo_color = Color(0.16, 0.055, 0.045)
		mouth.material_override = mouth_material
		enemy.add_child(mouth)

		var horn_material := StandardMaterial3D.new()
		horn_material.albedo_color = Color(0.23, 0.19, 0.16)
		for horn_x in [-0.23, 0.23]:
			var horn := MeshInstance3D.new()
			var horn_mesh := CylinderMesh.new()
			horn_mesh.top_radius = 0.012
			horn_mesh.bottom_radius = 0.115
			horn_mesh.height = 0.4
			horn.mesh = horn_mesh
			horn.position = Vector3(horn_x, 1.98, 0.02)
			horn.rotation_degrees.z = -22.0 if horn_x < 0.0 else 22.0
			horn.material_override = horn_material
			enemy.add_child(horn)

		var armor_material := StandardMaterial3D.new()
		armor_material.albedo_color = Color(0.29, 0.24, 0.2)
		armor_material.roughness = 0.72
		var belly := MeshInstance3D.new()
		var belly_mesh := SphereMesh.new()
		belly_mesh.radius = 0.27
		belly_mesh.height = 0.54
		belly.mesh = belly_mesh
		belly.scale = Vector3(1.0, 1.0, 0.35)
		belly.position = Vector3(0, 0.88, -0.34)
		belly.material_override = armor_material
		enemy.add_child(belly)

		var shoulder_material := StandardMaterial3D.new()
		shoulder_material.albedo_color = Color(0.27, 0.22, 0.2)
		for shoulder_x in [-0.43, 0.43]:
			var shoulder := MeshInstance3D.new()
			var shoulder_mesh := SphereMesh.new()
			shoulder_mesh.radius = 0.23
			shoulder_mesh.height = 0.46
			shoulder.mesh = shoulder_mesh
			shoulder.position = Vector3(shoulder_x, 1.22, 0.0)
			shoulder.material_override = shoulder_material
			enemy.add_child(shoulder)

			var arm := MeshInstance3D.new()
			var arm_mesh := CapsuleMesh.new()
			arm_mesh.radius = 0.13
			arm_mesh.height = 0.62
			arm.mesh = arm_mesh
			arm.position = Vector3(shoulder_x * 1.12, 0.83, -0.015)
			arm.rotation_degrees.z = -18.0 if shoulder_x < 0.0 else 18.0
			arm.set_meta("base_angle", arm.rotation.z)
			arm.set_meta("swing_side", signf(shoulder_x))
			arm.add_to_group("enemy_arms")
			arm.material_override = head_material
			enemy.add_child(arm)

			var claw := MeshInstance3D.new()
			var claw_mesh := SphereMesh.new()
			claw_mesh.radius = 0.14
			claw_mesh.height = 0.28
			claw.mesh = claw_mesh
			claw.position = Vector3(shoulder_x * 1.18, 0.52, -0.04)
			claw.material_override = horn_material
			enemy.add_child(claw)

		var foot_material := StandardMaterial3D.new()
		foot_material.albedo_color = Color(0.22, 0.16, 0.14)
		for foot_x in [-0.22, 0.22]:
			var foot := MeshInstance3D.new()
			var foot_mesh := SphereMesh.new()
			foot_mesh.radius = 0.19
			foot_mesh.height = 0.25
			foot.mesh = foot_mesh
			foot.position = Vector3(foot_x, 0.16, -0.06)
			foot.material_override = foot_material
			enemy.add_child(foot)

			var leg := MeshInstance3D.new()
			var leg_mesh := CapsuleMesh.new()
			leg_mesh.radius = 0.15
			leg_mesh.height = 0.55
			leg.mesh = leg_mesh
			leg.position = Vector3(foot_x, 0.38, 0.02)
			leg.rotation_degrees.x = -8.0
			leg.set_meta("base_angle", leg.rotation.x)
			leg.set_meta("swing_side", signf(foot_x))
			leg.add_to_group("enemy_legs")
			leg.material_override = head_material
			enemy.add_child(leg)

		# Enter the tree only after all visual limbs exist so _ready() can cache them.
		add_child(enemy)

func _box(label: String, at: Vector3, dimensions: Vector3, tint: Color, collision: bool, transparent: bool = false) -> void:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.92
	if transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.metallic = 0.15
	mesh_instance.material_override = material
	mesh_instance.name = label
	add_child(mesh_instance)
	mesh_instance.position = at
	if collision:
		var body := StaticBody3D.new()
		body.name = label + "Collision"
		add_child(body)
		body.position = at
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = dimensions
		shape.shape = box_shape
		body.add_child(shape)
