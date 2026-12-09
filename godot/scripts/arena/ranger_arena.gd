extends Node3D

const ARENA_SIZE := 44.0

var _wood_shader: Shader

func _process(delta: float) -> void:
	# Subtle river current: move the surface glints downstream and recycle them.
	var elapsed := Time.get_ticks_msec() * 0.001
	for streak in get_tree().get_nodes_in_group("river_current_glints"):
		streak.position.x += delta * 1.35
		if streak.position.x > 21.0:
			streak.position.x = -21.0
		streak.position.z += sin(elapsed * 0.7 + streak.position.x) * delta * 0.025
	for crystal in get_tree().get_nodes_in_group("arena_objective_crystal"):
		crystal.rotation.y += delta * 0.32
		crystal.scale.y = 1.0 + sin(elapsed * 1.8) * 0.035
	for crystal_fx in get_tree().get_nodes_in_group("crystal_fx"):
		crystal_fx.rotation.y += delta * 0.22

func _ready() -> void:
	_build_ground()
	_build_trees()
	_build_snow_drifts()
	_build_biome_ground_details()
	_build_biome_landmarks()
	_build_paths()
	_build_central_stone_lane()
	_build_river_and_bridge()
	_build_boundaries()
	_build_crystal(Vector3(0, 0, -15))
	_spawn_enemies()
	call_deferred("_assign_enemy_targets")

func _build_ground() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 96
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
			# Per-vertex tinting avoids the hard triangular color patches of flat per-face tinting.
			surface.set_color(_terrain_color(p00))
			surface.add_vertex(p00)
			surface.set_color(_terrain_color(p01))
			surface.add_vertex(p01)
			surface.set_color(_terrain_color(p10))
			surface.add_vertex(p10)
			surface.set_color(_terrain_color(p10))
			surface.add_vertex(p10)
			surface.set_color(_terrain_color(p01))
			surface.add_vertex(p01)
			surface.set_color(_terrain_color(p11))
			surface.add_vertex(p11)
	surface.generate_normals()
	var terrain_mesh := surface.commit()
	var terrain := MeshInstance3D.new()
	terrain.name = "SculptedGrassTerrain"
	terrain.mesh = terrain_mesh
	var terrain_shader := load("res://shaders/terrain/four_biome_blend.gdshader") as Shader
	if terrain_shader == null:
		push_error("MATAR: four-biome terrain shader failed to load.")
		return
	var terrain_material := ShaderMaterial.new()
	terrain_material.shader = terrain_shader
	terrain.material_override = terrain_material
	add_child(terrain)
	var terrain_body := StaticBody3D.new()
	terrain_body.name = "TerrainCollision"
	add_child(terrain_body)
	var terrain_collision := CollisionShape3D.new()
	var terrain_shape := ConcavePolygonShape3D.new()
	terrain_shape.set_faces(terrain_mesh.get_faces())
	terrain_collision.shape = terrain_shape
	terrain_body.add_child(terrain_collision)
	# Safety foundation beneath the sculpted mesh. The visual terrain remains the
	# walkable surface; this prevents a missed triangle/import edge from letting
	# the player fall indefinitely and dragging the follow camera below the arena.
	var foundation_body := StaticBody3D.new()
	foundation_body.name = "ArenaSafetyFoundation"
	foundation_body.collision_layer = 1
	foundation_body.collision_mask = 1
	add_child(foundation_body)
	var foundation_collision := CollisionShape3D.new()
	var foundation_shape := BoxShape3D.new()
	foundation_shape.size = Vector3(ARENA_SIZE, 1.0, ARENA_SIZE)
	foundation_collision.shape = foundation_shape
	foundation_body.add_child(foundation_collision)
	foundation_body.position = Vector3(0.0, -0.48, 0.0)
	# Keep the central combat lanes free of repeated rectangular paving slabs.
	# Natural stepping stones are authored separately by _build_paths().
	_build_grass_tufts()

func _terrain_color(point: Vector3) -> Color:
	# Four-channel vertex splat map. A small organic warp prevents ruler-straight biome borders.
	var seam_warp := sin(point.x * 0.43 + point.z * 0.28) * 0.48 + cos(point.z * 0.67 - point.x * 0.19) * 0.32
	var warped_x := point.x + seam_warp
	var warped_z := point.z + sin(point.x * 0.31 - point.z * 0.22) * 0.38
	var east_blend := _smooth_biome_blend(-2.2, 2.2, warped_x)
	var south_blend := _smooth_biome_blend(-5.0, -1.0, warped_z)

	# RGBA channels encode volcano, snow, forest and desert respectively.
	var volcano_weight := (1.0 - east_blend) * (1.0 - south_blend)
	var snow_weight := east_blend * (1.0 - south_blend)
	var forest_weight := (1.0 - east_blend) * south_blend
	var desert_weight := east_blend * south_blend
	return Color(volcano_weight, snow_weight, forest_weight, desert_weight)

func _smooth_biome_blend(edge_start: float, edge_end: float, value: float) -> float:
	var t := clampf((value - edge_start) / (edge_end - edge_start), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func _terrain_height(x: float, z: float) -> float:
	var rolling_ground := sin(x * 0.19) * 0.16 + cos(z * 0.17) * 0.13 + sin((x + z) * 0.11) * 0.08
	# Biome-specific landforms: rough volcanic shelves and soft desert dunes.
	if z < -3.0 and x < 0.0:
		rolling_ground += absf(sin(x * 0.43) * cos(z * 0.37)) * 0.38 + sin(x * 0.31 + z * 0.17) * 0.12
	elif z >= -3.0 and x >= 0.0:
		# Broad, offset dune bands are part of the terrain itself, not just decorative meshes.
		# Their crests run diagonally across the south-east quadrant and vary with x,
		# producing readable rolling sand even when small props are hidden by the camera.
		var dune_phase := (z - sin(x * 0.17) * 2.4 + cos(x * 0.11) * 1.1) * 0.72
		var dune_bands := sin(dune_phase) * 0.62 + sin(dune_phase * 0.52 + x * 0.08) * 0.20
		var cross_wind := sin(x * 0.31 + z * 0.16) * 0.10
		rolling_ground += dune_bands + cross_wind + sin(x * 0.24 + z * 0.12) * 0.08 + cos(z * 0.31) * 0.06
	# Carve a shallow, sloped river channel into the terrain instead of laying
	# the water plane over the unmodified ground.
	var river_profile := clampf(1.0 - absf(z + 3.0) / 1.95, 0.0, 1.0)
	return rolling_ground - river_profile * 0.42

func _build_central_stone_lane() -> void:
	# A broken, organic stone track preserves the readable central route without
	# returning to the old grid of oversized rectangular paving slabs.
	var stone_tones := [
		Color(0.31, 0.34, 0.32), Color(0.38, 0.39, 0.35),
		Color(0.43, 0.42, 0.37), Color(0.34, 0.36, 0.34)
	]
	for lane_z in [7.0, -11.0]:
		for row in range(5):
			for column in range(3):
				var x := -1.72 + float(column) * 1.68 + (0.42 if row % 2 == 1 else 0.0)
				var z: float = float(lane_z) - 4.7 + float(row) * 2.35 + randf_range(-0.34, 0.34)
				var stone := MeshInstance3D.new()
				var stone_mesh := CylinderMesh.new()
				stone_mesh.top_radius = randf_range(0.19, 0.27)
				stone_mesh.bottom_radius = randf_range(0.28, 0.36)
				stone_mesh.height = randf_range(0.24, 0.34)
				stone_mesh.radial_segments = 7
				stone.mesh = stone_mesh
				stone.name = "CentralStonePaver"
				stone.add_to_group("arena_central_pavers")
				stone.scale = Vector3(randf_range(0.92, 1.16), randf_range(0.76, 0.92), randf_range(0.90, 1.14))
				stone.rotation_degrees = Vector3(randf_range(-5.0, 5.0), randf_range(-32.0, 32.0), randf_range(-5.0, 5.0))
				var material := StandardMaterial3D.new()
				material.albedo_color = stone_tones[randi_range(0, stone_tones.size() - 1)].darkened(0.24)
				material.roughness = 1.0
				stone.material_override = material
				add_child(stone)
				stone.position = Vector3(x, _terrain_height(x, z) + stone_mesh.height * stone.scale.y * 0.48, z)


func _build_paths() -> void:
	# Short, chunky, low-poly stepping stones read as worn rock rather than flat discs.
	for side in [-1.0, 1.0]:
		for row in range(4):
			var z := -9.5 + float(row) * 6.3
			for stone_index in range(3):
				var x := float(side) * (6.8 + float(stone_index) * 0.92) + (0.28 if row % 2 == 1 else 0.0)
				var stone := MeshInstance3D.new()
				var stone_mesh := CylinderMesh.new()
				stone_mesh.top_radius = randf_range(0.16, 0.23)
				stone_mesh.bottom_radius = randf_range(0.25, 0.33)
				stone_mesh.height = randf_range(0.20, 0.30)
				stone_mesh.radial_segments = 7
				stone.mesh = stone_mesh
				stone.scale = Vector3(randf_range(0.88, 1.18), randf_range(0.82, 1.0), randf_range(0.86, 1.16))
				stone.rotation_degrees = Vector3(randf_range(-4.0, 4.0), randf_range(-28.0, 28.0), randf_range(-4.0, 4.0))
				var material := StandardMaterial3D.new()
				var path_tint := Color(0.15, 0.14, 0.13) if z < -3.0 and side < 0.0 else Color(0.34, 0.42, 0.46) if z < -3.0 else Color(0.16, 0.23, 0.15) if side < 0.0 else Color(0.34, 0.25, 0.16)
				material.albedo_color = path_tint.lerp(Color(0.24, 0.24, 0.22), randf() * 0.22)
				material.roughness = 1.0
				stone.material_override = material
				stone.position = Vector3(x, _terrain_height(x, z) + stone_mesh.height * stone.scale.y * 0.38, z + randf_range(-0.4, 0.4))
				stone.add_to_group("arena_path_stones")
				add_child(stone)
		for row in range(4):
			var z := -10.0 + float(row) * 7.0
			var cover_x := float(side) * 13.0
			var cover_y := _terrain_height(cover_x, z)
			var cover_tint := Color(0.12, 0.11, 0.10) if z < -3.0 and side < 0.0 else Color(0.38, 0.47, 0.51) if z < -3.0 else Color(0.17, 0.25, 0.15) if side < 0.0 else Color(0.43, 0.31, 0.18)
			_box("LowCover", Vector3(cover_x, cover_y + 0.34, z), Vector3(1.42, 0.68, 0.58), cover_tint, true)

func _build_river_and_bridge() -> void:
	_build_water_surface()
	# Small, irregular shoreline stones replace the repeated rectangular bank slabs.
	for index in range(20):
		var shore_x := randf_range(-20.0, 20.0)
		var shore_z := -4.28 if index % 2 == 0 else -1.72
		var stone := MeshInstance3D.new()
		var stone_mesh := CylinderMesh.new()
		stone_mesh.top_radius = randf_range(0.15, 0.22)
		stone_mesh.bottom_radius = randf_range(0.23, 0.31)
		stone_mesh.height = randf_range(0.12, 0.19)
		stone_mesh.radial_segments = 7
		stone.mesh = stone_mesh
		stone.scale = Vector3(randf_range(0.9, 1.22), randf_range(0.82, 1.0), randf_range(0.88, 1.18))
		stone.rotation.y = randf_range(-0.65, 0.65)
		stone.position = Vector3(shore_x, _terrain_height(shore_x, shore_z) + stone_mesh.height * stone.scale.y * 0.42, shore_z)
		var stone_material := StandardMaterial3D.new()
		var shore_tint := Color(0.13, 0.12, 0.12) if shore_x < 0.0 and shore_z < -3.0 else Color(0.32, 0.40, 0.44) if shore_x >= 0.0 and shore_z < -3.0 else Color(0.15, 0.23, 0.15) if shore_x < 0.0 else Color(0.35, 0.26, 0.17)
		stone_material.albedo_color = shore_tint.lerp(Color(0.23, 0.23, 0.21), randf() * 0.18)
		stone_material.roughness = 1.0
		stone.material_override = stone_material
		add_child(stone)
	for index in range(16):
		var reed_x := randf_range(-19.0, 19.0)
		var reed_z := -4.62 if index % 2 == 0 else -1.38
		var reed := MeshInstance3D.new()
		var reed_mesh := CylinderMesh.new()
		reed_mesh.top_radius = 0.025
		reed_mesh.bottom_radius = 0.045
		reed_mesh.height = randf_range(0.45, 0.82)
		reed.mesh = reed_mesh
		reed.position = Vector3(reed_x, _terrain_height(reed_x, reed_z) + reed_mesh.height * 0.5, reed_z)
		reed.rotation_degrees.z = randf_range(-12.0, 12.0)
		var reed_material := StandardMaterial3D.new()
		reed_material.albedo_color = Color(0.30, 0.39, 0.18)
		reed.material_override = reed_material
		add_child(reed)
	# Compact timber crossing: maintain clearance and collision while reducing its visual footprint.
	_box("BridgeDeck", Vector3(0, 0.13, -3.0), Vector3(5.8, 0.32, 3.1), Color(0.16, 0.19, 0.19), true)
	var timber_tones := [
		Color(0.30, 0.19, 0.105), Color(0.36, 0.23, 0.125),
		Color(0.27, 0.17, 0.095), Color(0.40, 0.27, 0.15)
	]
	for plank in range(18):
		var plank_z := -4.34 + float(plank) * 0.158
		var plank_y := 0.34 + randf_range(-0.008, 0.008)
		_box("BridgePlank", Vector3(randf_range(-0.02, 0.02), plank_y, plank_z), Vector3(randf_range(5.95, 6.08), 0.075, 0.15), timber_tones[plank % timber_tones.size()], false)
	for beam_z in [-4.32, -3.0, -1.68]:
		_box("BridgeCrossBeam", Vector3(0, 0.22, beam_z), Vector3(6.0, 0.18, 0.18), Color(0.20, 0.15, 0.10), false)
	for x in [-2.72, 2.72]:
		for plank in range(16):
			var bolt := MeshInstance3D.new()
			var bolt_mesh := SphereMesh.new()
			bolt_mesh.radius = 0.042
			bolt_mesh.height = 0.032
			bolt.mesh = bolt_mesh
			var iron := StandardMaterial3D.new()
			iron.albedo_color = Color(0.13, 0.16, 0.17)
			iron.metallic = 0.72
			iron.roughness = 0.38
			bolt.material_override = iron
			add_child(bolt)
			bolt.position = Vector3(x, 0.385, -4.31 + float(plank) * 0.174)
	for x in [-2.72, 2.72]:
		_box("BridgeRail", Vector3(x, 0.58, -3.0), Vector3(0.18, 0.48, 3.18), Color(0.20, 0.23, 0.23), true)
		for z in [-4.35, -3.0, -1.65]:
			_box("BridgeRailPost", Vector3(x, 0.89, z), Vector3(0.25, 0.78, 0.25), Color(0.28, 0.19, 0.11), true)
		_box("BridgeHandrail", Vector3(x, 1.24, -3.0), Vector3(0.25, 0.14, 3.38), Color(0.38, 0.24, 0.12), true)
	for x in [-2.64, 2.64]:
		for z in [-4.42, -1.58]:
			_box("BridgeStoneFooting", Vector3(x, -0.02, z), Vector3(0.72, 0.40, 0.62), Color(0.31, 0.33, 0.31), true)


func _build_water_surface() -> void:
	var water := MeshInstance3D.new()
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(ARENA_SIZE, 2.45)
	water.mesh = water_mesh
	water.name = "RiverWaterSurface"
	water.position = Vector3(0, -0.19, -3.0)
	var water_shader := Shader.new()
	water_shader.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled;
void fragment() {
	float long_wave = sin(UV.x * 54.0 + TIME * 1.45 + sin(UV.y * 18.0) * 0.7);
	float cross_wave = sin(UV.x * 91.0 - TIME * 1.9 + UV.y * 31.0);
	float ripple = long_wave * 0.5 + cross_wave * 0.22;
	float shimmer = smoothstep(0.48, 0.94, ripple + 0.5);
	vec3 deep_water = vec3(0.012, 0.075, 0.13);
	vec3 reflected_sky = vec3(0.045, 0.19, 0.27);
	ALBEDO = mix(deep_water, reflected_sky, shimmer * 0.42);
	METALLIC = 0.24;
	ROUGHNESS = 0.2;
	SPECULAR = 0.72;
	ALPHA = 0.9;
}
"""
	var water_material := ShaderMaterial.new()
	water_material.shader = water_shader
	water.material_override = water_material
	add_child(water)
	for index in range(24):
		var streak := MeshInstance3D.new()
		var streak_mesh := BoxMesh.new()
		streak_mesh.size = Vector3(randf_range(0.65, 2.2), 0.016, randf_range(0.025, 0.055))
		streak.mesh = streak_mesh
		streak.add_to_group("river_current_glints")
		streak.position = Vector3(randf_range(-19.0, 19.0), -0.145, randf_range(-4.18, -1.82))
		streak.rotation.y = randf_range(-0.12, 0.12)
		var streak_material := StandardMaterial3D.new()
		streak_material.albedo_color = Color(0.62, 0.84, 0.88, 0.34)
		streak_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		streak_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		streak.material_override = streak_material
		add_child(streak)

func _build_boundaries() -> void:
	for x in [-22.0, 22.0]:
		_box("ArenaWall", Vector3(x, 1.0, 0), Vector3(1.0, 2.0, 44.0), Color(0.26, 0.29, 0.27), true)
	for z in [-22.0, 22.0]:
		_box("ArenaWall", Vector3(0, 1.0, z), Vector3(44.0, 2.0, 1.0), Color(0.26, 0.29, 0.27), true)
	for i in range(18):
		var x := randf_range(-19.0, 19.0)
		var z := randf_range(-19.0, 19.0)
		# Keep the playable combat lane and immediate camera foreground clear.
		if absf(x) < 8.0 and absf(z) < 13.0:
			continue
		var rock_size := Vector3(randf_range(0.42, 0.86), randf_range(0.34, 0.66), randf_range(0.42, 0.84))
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
		# Smaller broken fragments make the boulders read as natural rock clusters.
		for fragment_index in range(2):
			var fragment := MeshInstance3D.new()
			var fragment_mesh := SphereMesh.new()
			fragment_mesh.radius = randf_range(0.12, 0.24)
			fragment_mesh.height = fragment_mesh.radius * 1.45
			fragment.mesh = fragment_mesh
			fragment.scale = Vector3(randf_range(1.0, 1.6), 0.75, randf_range(0.9, 1.4))
			fragment.material_override = rock_material
			add_child(fragment)
			var fragment_side := -1.0 if fragment_index == 0 else 1.0
			fragment.position = rock.position + Vector3(fragment_side * rock_size.x * 0.48, -rock_size.y * 0.2, randf_range(-0.35, 0.35))
	_build_ruins_and_biome_frames()


func _build_trees() -> void:
	# Layered canopy clusters, visible branch structure and real cast shadows
	# replace the old two-sphere placeholder trees in the forest quadrant.
	for point in [Vector3(-12, 0, 5), Vector3(-17, 0, 15), Vector3(-10, 0, 18), Vector3(-15, 0, 8), Vector3(-7, 0, 13), Vector3(-15, 0, -1), Vector3(-5.5, 0, 17), Vector3(-19, 0, 18), Vector3(-9, 0, 9), Vector3(-16, 0, 3), Vector3(-6.5, 0, 6), Vector3(-16, 0, 12), Vector3(-11, 0, 20), Vector3(-4.8, 0, 19)]:
		var ground_y := _terrain_height(point.x, point.z)
		var tree_height := randf_range(2.7, 3.35)
		var trunk := MeshInstance3D.new()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.13
		trunk_mesh.bottom_radius = 0.29
		trunk_mesh.height = tree_height
		trunk.mesh = trunk_mesh
		var bark := StandardMaterial3D.new()
		bark.albedo_color = Color(0.22, 0.135, 0.075)
		bark.roughness = 0.96
		trunk.material_override = bark
		add_child(trunk)
		trunk.position = Vector3(point.x, ground_y + tree_height * 0.5, point.z)
		trunk.rotation_degrees.z = randf_range(-4.0, 4.0)
		for branch_side in [-1.0, 1.0]:
			var branch := MeshInstance3D.new()
			var branch_mesh := CylinderMesh.new()
			branch_mesh.top_radius = 0.045
			branch_mesh.bottom_radius = 0.095
			branch_mesh.height = 1.12
			branch.mesh = branch_mesh
			branch.material_override = bark
			add_child(branch)
			branch.position = Vector3(point.x + branch_side * 0.32, ground_y + tree_height * 0.66, point.z)
			branch.rotation_degrees.z = -branch_side * 48.0
		var canopy_colors := [
			Color(0.12, 0.34, 0.16), Color(0.17, 0.43, 0.19),
			Color(0.23, 0.49, 0.22), Color(0.29, 0.53, 0.25)
		]
		for cluster_index in range(6):
			var angle := float(cluster_index) * TAU / 5.0
			var canopy := MeshInstance3D.new()
			var canopy_mesh := SphereMesh.new()
			canopy_mesh.radius = randf_range(0.58, 0.78)
			canopy_mesh.height = randf_range(1.05, 1.42)
			canopy.mesh = canopy_mesh
			canopy.scale = Vector3(randf_range(0.88, 1.18), randf_range(0.86, 1.12), randf_range(0.88, 1.18))
			canopy.add_to_group("biome_forest")
			var leaves := StandardMaterial3D.new()
			leaves.albedo_color = canopy_colors[randi_range(0, canopy_colors.size() - 1)]
			leaves.roughness = 0.92
			canopy.material_override = leaves
			add_child(canopy)
			var ring_radius := 0.48 if cluster_index < 5 else 0.12
			var cluster_y := ground_y + tree_height + (0.18 if cluster_index < 5 else 0.72)
			canopy.position = Vector3(
				point.x + cos(angle) * ring_radius,
				cluster_y + randf_range(-0.12, 0.18),
				point.z + sin(angle) * ring_radius
			)

func _build_biome_landmarks() -> void:
	# VOLCANO — basalt spires and glowing lava fissures in the north-west.
	for point in [Vector2(-15, -14), Vector2(-8, -18), Vector2(-18, -6), Vector2(-6, -9)]:
		var x: float = point.x
		var z: float = point.y
		var y := _terrain_height(x, z)
		var basalt_rock := MeshInstance3D.new()
		var basalt_mesh := SphereMesh.new()
		basalt_mesh.radius = 1.0
		basalt_mesh.height = 1.8
		basalt_mesh.radial_segments = 9
		basalt_mesh.rings = 5
		basalt_rock.mesh = basalt_mesh
		basalt_rock.scale = Vector3(randf_range(0.9, 1.35), randf_range(0.85, 1.2), randf_range(0.8, 1.25))
		basalt_rock.name = "VolcanicBasaltRock"
		basalt_rock.add_to_group("biome_volcano")
		var basalt_rock_material := StandardMaterial3D.new()
		basalt_rock_material.albedo_color = Color(0.14, 0.105, 0.095)
		basalt_rock_material.roughness = 1.0
		basalt_rock.material_override = basalt_rock_material
		add_child(basalt_rock)
		basalt_rock.position = Vector3(x, y + 0.7, z)
		basalt_rock.rotation_degrees = Vector3(randf_range(-8.0, 8.0), randf_range(-35.0, 35.0), randf_range(-8.0, 8.0))
		var basalt_spire := MeshInstance3D.new()
		var basalt_spire_mesh := CylinderMesh.new()
		basalt_spire_mesh.top_radius = 0.16
		basalt_spire_mesh.bottom_radius = 0.58
		basalt_spire_mesh.height = 1.8
		basalt_spire.mesh = basalt_spire_mesh
		basalt_spire.add_to_group("biome_volcano")
		basalt_spire.material_override = basalt_rock_material
		add_child(basalt_spire)
		basalt_spire.position = Vector3(x + 0.35, y + 1.2, z - 0.25)
		var lava := MeshInstance3D.new()
		var lava_mesh := BoxMesh.new()
		lava_mesh.size = Vector3(1.15, 0.035, 0.22)
		lava.mesh = lava_mesh
		lava.add_to_group("biome_volcano")
		var lava_mat := StandardMaterial3D.new()
		lava_mat.albedo_color = Color(1.0, 0.19, 0.025)
		lava_mat.emission_enabled = true
		lava_mat.emission = Color(1.0, 0.075, 0.005)
		lava_mat.emission_energy_multiplier = 2.2
		lava.material_override = lava_mat
		add_child(lava)
		lava.position = Vector3(x, y + 1.1, z + 0.82)
	# SNOW — ice monoliths and frosted pines in the north-east.
	for point in [Vector2(8, -13), Vector2(15, -17), Vector2(18, -7), Vector2(7, -19)]:
		var x: float = point.x
		var z: float = point.y
		var y := _terrain_height(x, z)
		var ice := MeshInstance3D.new()
		var ice_mesh := PrismMesh.new()
		ice_mesh.size = Vector3(1.25, 3.0, 1.1)
		ice.mesh = ice_mesh
		ice.add_to_group("biome_snow")
		var ice_mat := StandardMaterial3D.new()
		ice_mat.albedo_color = Color(0.28, 0.62, 0.78)
		ice_mat.metallic = 0.12
		ice_mat.roughness = 0.2
		ice_mat.emission_enabled = true
		ice_mat.emission = Color(0.035, 0.12, 0.2)
		ice.material_override = ice_mat
		add_child(ice)
		ice.position = Vector3(x, y + 1.5, z)
	# Frosted pine forest edge: layered conifers make the snow biome read as a cold forest, not only ice pillars.
	for point in [Vector2(7, -7), Vector2(12, -10), Vector2(18, -4), Vector2(19, -19), Vector2(5, -18)]:
		var px: float = point.x
		var pz: float = point.y
		var py := _terrain_height(px, pz)
		var trunk := MeshInstance3D.new()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.08
		trunk_mesh.bottom_radius = 0.16
		trunk_mesh.height = 1.7
		trunk.mesh = trunk_mesh
		var bark := StandardMaterial3D.new()
		bark.albedo_color = Color(0.24, 0.19, 0.15)
		trunk.material_override = bark
		add_child(trunk)
		trunk.position = Vector3(px, py + 0.85, pz)
		for tier in range(2):
			var foliage := MeshInstance3D.new()
			var foliage_mesh := CylinderMesh.new()
			foliage_mesh.top_radius = 0.02
			foliage_mesh.bottom_radius = 1.02 - float(tier) * 0.30
			foliage_mesh.height = 2.35 - float(tier) * 0.25
			foliage.mesh = foliage_mesh
			foliage.add_to_group("biome_snow")
			var needles := StandardMaterial3D.new()
			needles.albedo_color = Color(0.09, 0.23, 0.27) if tier == 0 else Color(0.48, 0.66, 0.73)
			needles.roughness = 0.9
			foliage.material_override = needles
			add_child(foliage)
			foliage.position = Vector3(px, py + 1.35 + float(tier) * 0.72, pz)
	# Volcano vents and a molten crater pool reinforce the volcanic quadrant silhouette.
	for point in [Vector2(-19, -19), Vector2(-7, -14), Vector2(-18, -4)]:
		var vx: float = point.x
		var vz: float = point.y
		var vy := _terrain_height(vx, vz)
		var cone := MeshInstance3D.new()
		var cone_mesh := CylinderMesh.new()
		cone_mesh.top_radius = 0.12
		cone_mesh.bottom_radius = 1.75
		cone_mesh.height = 2.8
		cone.mesh = cone_mesh
		cone.add_to_group("biome_volcano")
		var basalt := StandardMaterial3D.new()
		basalt.albedo_color = Color(0.095, 0.085, 0.08)
		basalt.roughness = 1.0
		cone.material_override = basalt
		add_child(cone)
		cone.position = Vector3(vx, vy + 1.35, vz)
		var crater := MeshInstance3D.new()
		var crater_mesh := CylinderMesh.new()
		crater_mesh.top_radius = 0.72
		crater_mesh.bottom_radius = 0.9
		crater_mesh.height = 0.09
		crater.mesh = crater_mesh
		var molten := StandardMaterial3D.new()
		molten.albedo_color = Color(1.0, 0.12, 0.015)
		molten.emission_enabled = true
		molten.emission = Color(1.0, 0.055, 0.005)
		molten.emission_energy_multiplier = 2.8
		crater.material_override = molten
		add_child(crater)
		crater.position = Vector3(vx, vy + 2.73, vz)
	# Forest floor roots and layered crowns make this quadrant feel like a dense woodland.
	for point in [Vector3(-12, 0, 5), Vector3(-17, 0, 15), Vector3(-10, 0, 18), Vector3(-19, 0, 8), Vector3(-7, 0, 13), Vector3(-15, 0, -1), Vector3(-5.5, 0, 17), Vector3(-19, 0, 18), Vector3(-9, 0, 9), Vector3(-16, 0, 3)]:
		var root_y := _terrain_height(point.x, point.z)
		for side in [-1.0, 1.0]:
			var root := MeshInstance3D.new()
			var root_mesh := CylinderMesh.new()
			root_mesh.top_radius = 0.045
			root_mesh.bottom_radius = 0.13
			root_mesh.height = 1.25
			root.mesh = root_mesh
			root.add_to_group("biome_forest")
			var root_mat := StandardMaterial3D.new()
			root_mat.albedo_color = Color(0.22, 0.14, 0.085)
			root.material_override = root_mat
			add_child(root)
			root.position = Vector3(point.x + side * 0.48, root_y + 0.22, point.z + 0.18)
			root.rotation_degrees.z = side * 62.0
	# Desert oasis palms and sandstone pillars add a distinct landmark silhouette.
	for point in [Vector2(18, 17)]:
		var palm_x: float = point.x
		var palm_z: float = point.y
		var palm_y := _terrain_height(palm_x, palm_z)
		var palm_trunk := MeshInstance3D.new()
		var palm_trunk_mesh := CylinderMesh.new()
		palm_trunk_mesh.top_radius = 0.09
		palm_trunk_mesh.bottom_radius = 0.17
		palm_trunk_mesh.height = 2.9
		palm_trunk.mesh = palm_trunk_mesh
		palm_trunk.add_to_group("biome_desert")
		var palm_bark := StandardMaterial3D.new()
		palm_bark.albedo_color = Color(0.36, 0.24, 0.14)
		palm_bark.roughness = 0.96
		palm_trunk.material_override = palm_bark
		add_child(palm_trunk)
		palm_trunk.position = Vector3(palm_x, palm_y + 1.45, palm_z)
		var frond_material := StandardMaterial3D.new()
		frond_material.vertex_color_use_as_albedo = true
		frond_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		frond_material.roughness = 0.94
		for frond in range(8):
			var leaf_surface := SurfaceTool.new()
			leaf_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			var leaf_tint := Color(0.22, 0.38, 0.13).lightened(float(frond % 3) * 0.045)
			for segment in range(8):
				var t0 := float(segment) / 8.0
				var t1 := float(segment + 1) / 8.0
				var center0 := Vector3(t0 * 1.68, -0.32 * t0 * t0, 0.0)
				var center1 := Vector3(t1 * 1.68, -0.32 * t1 * t1, 0.0)
				var half_width0 := sin(t0 * PI) * 0.19
				var half_width1 := sin(t1 * PI) * 0.19
				var left0 := center0 + Vector3(0.0, 0.0, -half_width0)
				var right0 := center0 + Vector3(0.0, 0.0, half_width0)
				var left1 := center1 + Vector3(0.0, 0.0, -half_width1)
				var right1 := center1 + Vector3(0.0, 0.0, half_width1)
				leaf_surface.set_color(leaf_tint.darkened(0.10))
				leaf_surface.add_vertex(left0)
				leaf_surface.set_color(leaf_tint.lightened(0.08))
				leaf_surface.add_vertex(right0)
				leaf_surface.set_color(leaf_tint)
				leaf_surface.add_vertex(left1)
				leaf_surface.set_color(leaf_tint.lightened(0.08))
				leaf_surface.add_vertex(right0)
				leaf_surface.set_color(leaf_tint.lightened(0.04))
				leaf_surface.add_vertex(right1)
				leaf_surface.set_color(leaf_tint)
				leaf_surface.add_vertex(left1)
			leaf_surface.generate_normals()
			var leaf := MeshInstance3D.new()
			leaf.mesh = leaf_surface.commit()
			leaf.material_override = frond_material
			leaf.add_to_group("biome_desert")
			leaf.name = "PalmFrond"
			add_child(leaf)
			leaf.position = Vector3(palm_x, palm_y + 2.72, palm_z)
			leaf.rotation.y = float(frond) * TAU / 8.0
			leaf.rotation.z = deg_to_rad(-7.0)
	for point in [Vector2(7, 15), Vector2(19, 8), Vector2(11, 19)]:
		var pillar_y := _terrain_height(point.x, point.y)
		var pillar := MeshInstance3D.new()
		var pillar_mesh := CylinderMesh.new()
		pillar_mesh.top_radius = 0.24
		pillar_mesh.bottom_radius = 0.38
		pillar_mesh.height = 2.6
		pillar.mesh = pillar_mesh
		pillar.add_to_group("biome_desert")
		var sandstone := StandardMaterial3D.new()
		sandstone.albedo_color = Color(0.68, 0.46, 0.27)
		pillar.material_override = sandstone
		add_child(pillar)
		pillar.position = Vector3(point.x, pillar_y + 1.3, point.y)
		pillar.rotation_degrees.y = randf_range(-16.0, 16.0)
	# Small oasis pool gives the desert quadrant a clear cool-water landmark.
	var oasis_x := 18.0
	var oasis_z := 17.0
	var oasis := MeshInstance3D.new()
	var oasis_mesh := CylinderMesh.new()
	oasis_mesh.top_radius = 1.02
	oasis_mesh.bottom_radius = 1.02
	oasis_mesh.height = 0.04
	oasis.mesh = oasis_mesh
	oasis.name = "DesertOasisPool"
	oasis.add_to_group("biome_desert")
	var oasis_material := StandardMaterial3D.new()
	oasis_material.albedo_color = Color(0.045, 0.34, 0.38)
	oasis_material.metallic = 0.18
	oasis_material.roughness = 0.28
	oasis_material.emission_enabled = true
	oasis_material.emission = Color(0.015, 0.12, 0.14)
	oasis.material_override = oasis_material
	add_child(oasis)
	oasis.position = Vector3(oasis_x, _terrain_height(oasis_x, oasis_z) + 0.04, oasis_z)
	var oasis_rim := MeshInstance3D.new()
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 1.00
	rim_mesh.outer_radius = 1.18
	rim_mesh.rings = 24
	rim_mesh.ring_segments = 12
	oasis_rim.mesh = rim_mesh
	oasis_rim.add_to_group("biome_desert")
	var rim_material := StandardMaterial3D.new()
	rim_material.albedo_color = Color(0.66, 0.48, 0.27)
	rim_material.roughness = 0.95
	oasis_rim.material_override = rim_material
	add_child(oasis_rim)
	oasis_rim.position = Vector3(oasis_x, _terrain_height(oasis_x, oasis_z) + 0.055, oasis_z)
	# DESERT — dunes, sandstone ruins and sparse cactus silhouettes in the south-east.
	for point in [Vector2(10, 13), Vector2(15, 7), Vector2(7, 18)]:
		var x: float = point.x
		var z: float = point.y
		var y := _terrain_height(x, z)
		var ruin := MeshInstance3D.new()
		var ruin_mesh := CylinderMesh.new()
		ruin_mesh.top_radius = 0.34
		ruin_mesh.bottom_radius = 0.58
		ruin_mesh.height = 1.0
		ruin.mesh = ruin_mesh
		ruin.name = "DesertRuins"
		ruin.add_to_group("biome_desert")
		var ruin_mat := StandardMaterial3D.new()
		ruin_mat.albedo_color = Color(0.58, 0.39, 0.2)
		ruin_mat.roughness = 1.0
		ruin.material_override = ruin_mat
		add_child(ruin)
		ruin.position = Vector3(x, y + 0.65, z)
		ruin.rotation_degrees.y = randf_range(-18.0, 18.0)
		var cactus := MeshInstance3D.new()
		var cactus_mesh := CylinderMesh.new()
		cactus_mesh.top_radius = 0.10
		cactus_mesh.bottom_radius = 0.15
		cactus_mesh.height = 1.45
		cactus.mesh = cactus_mesh
		cactus.add_to_group("biome_desert")
		var cactus_mat := StandardMaterial3D.new()
		cactus_mat.albedo_color = Color(0.16, 0.35, 0.19)
		cactus.material_override = cactus_mat
		add_child(cactus)
		cactus.position = Vector3(x + 1.1, y + 0.85, z + 0.6)
		# Two raised arms make each cactus read clearly at gameplay camera distance.
		for arm_side in [-1.0, 1.0]:
			# Vertical elbow joins the trunk; the upper segment grows outward.
			var elbow := MeshInstance3D.new()
			var elbow_mesh := CylinderMesh.new()
			elbow_mesh.top_radius = 0.085
			elbow_mesh.bottom_radius = 0.105
			elbow_mesh.height = 0.48
			elbow.mesh = elbow_mesh
			elbow.add_to_group("biome_desert")
			elbow.material_override = cactus_mat
			add_child(elbow)
			elbow.position = Vector3(x + 1.1 + arm_side * 0.28, y + 1.12, z + 0.6)
			var arm := MeshInstance3D.new()
			var arm_mesh := CylinderMesh.new()
			arm_mesh.top_radius = 0.075
			arm_mesh.bottom_radius = 0.095
			arm_mesh.height = 0.62
			arm.mesh = arm_mesh
			arm.add_to_group("biome_desert")
			arm.material_override = cactus_mat
			add_child(arm)
			arm.position = Vector3(x + 1.1 + arm_side * 0.55, y + 1.34, z + 0.6)
			arm.rotation_degrees.z = 90.0

	_build_lava_fissures()

func _build_lava_fissures() -> void:
	# Thin branching molten seams sit directly on the ash terrain.
	var fissures := [
		[Vector2(-19.0, -10.0), 0.28, 2.8],
		[Vector2(-16.0, -17.0), -0.62, 2.2],
		[Vector2(-12.0, -7.0), 0.82, 2.5],
		[Vector2(-8.0, -15.0), -0.22, 2.0],
		[Vector2(-20.0, -18.0), 0.48, 2.4],
		[Vector2(-7.0, -5.0), -0.75, 1.8]
	]
	for fissure in fissures:
		var start: Vector2 = fissure[0]
		var angle: float = fissure[1]
		var length: float = fissure[2]
		for branch in range(3):
			var seam := MeshInstance3D.new()
			var seam_mesh := BoxMesh.new()
			seam_mesh.size = Vector3(length * (1.0 - float(branch) * 0.18), 0.025, 0.075 if branch == 0 else 0.045)
			seam.mesh = seam_mesh
			var molten := StandardMaterial3D.new()
			molten.albedo_color = Color(1.0, 0.16 + float(branch) * 0.08, 0.018)
			molten.emission_enabled = true
			molten.emission = Color(1.0, 0.055, 0.004)
			molten.emission_energy_multiplier = 1.7
			molten.roughness = 0.5
			seam.material_override = molten
			add_child(seam)
			var branch_angle := angle + (float(branch) - 1.0) * 0.34
			var offset := Vector2(cos(branch_angle), sin(branch_angle)) * (length * 0.18)
			var x := start.x + offset.x
			var z := start.y + offset.y
			seam.position = Vector3(x, _terrain_height(x, z) + 0.045, z)
			seam.rotation.y = -branch_angle

func _build_crystal(at: Vector3) -> void:
	# Multi-shard objective crystal with a stepped plinth, animated halo and
	# local colored light; it should read as a magical objective, not a cyan box.
	_box("CrystalPedestal", at + Vector3.UP * 0.28, Vector3(3.25, 0.56, 3.25), Color(0.17, 0.21, 0.25), true)
	var lower_plinth := MeshInstance3D.new()
	var lower_mesh := CylinderMesh.new()
	lower_mesh.top_radius = 1.38
	lower_mesh.bottom_radius = 1.58
	lower_mesh.height = 0.24
	lower_mesh.radial_segments = 8
	lower_plinth.mesh = lower_mesh
	var plinth_material := StandardMaterial3D.new()
	plinth_material.albedo_color = Color(0.28, 0.34, 0.38)
	plinth_material.metallic = 0.42
	plinth_material.roughness = 0.52
	lower_plinth.material_override = plinth_material
	add_child(lower_plinth)
	lower_plinth.position = at + Vector3.UP * 0.66
	var halo := MeshInstance3D.new()
	var halo_mesh := TorusMesh.new()
	halo_mesh.inner_radius = 1.12
	halo_mesh.outer_radius = 1.22
	halo_mesh.rings = 32
	halo_mesh.ring_segments = 12
	halo.mesh = halo_mesh
	var halo_material := StandardMaterial3D.new()
	halo_material.albedo_color = Color(0.10, 0.72, 1.0)
	halo_material.emission_enabled = true
	halo_material.emission = Color(0.025, 0.38, 0.95)
	halo_material.emission_energy_multiplier = 2.2
	halo.material_override = halo_material
	halo.add_to_group("crystal_fx")
	add_child(halo)
	halo.position = at + Vector3.UP * 0.83

	var crystal := MeshInstance3D.new()
	var mesh := PrismMesh.new()
	mesh.size = Vector3(1.45, 3.0, 1.45)
	crystal.mesh = mesh
	crystal.add_to_group("arena_objective_crystal")
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.12, 0.67, 0.94)
	material.metallic = 0.24
	material.roughness = 0.16
	material.emission_enabled = true
	material.emission = Color(0.025, 0.31, 0.78)
	material.emission_energy_multiplier = 1.45
	crystal.material_override = material
	add_child(crystal)
	crystal.position = at + Vector3.UP * 2.55

	for shard_index in range(4):
		var angle := float(shard_index) * TAU / 4.0 + PI * 0.25
		var shard := MeshInstance3D.new()
		var shard_mesh := PrismMesh.new()
		shard_mesh.size = Vector3(0.46, 1.55 + float(shard_index % 2) * 0.32, 0.46)
		shard.mesh = shard_mesh
		var shard_material := material.duplicate() as StandardMaterial3D
		shard_material.albedo_color = Color(0.28, 0.86, 1.0)
		shard_material.emission = Color(0.08, 0.46, 1.0)
		shard_material.emission_energy_multiplier = 1.8
		shard.material_override = shard_material
		shard.add_to_group("crystal_fx")
		add_child(shard)
		shard.position = at + Vector3(cos(angle) * 1.02, 1.35 + float(shard_index % 2) * 0.18, sin(angle) * 1.02)
		shard.rotation.z = deg_to_rad(12.0 if shard_index % 2 == 0 else -12.0)

	var crystal_light := OmniLight3D.new()
	crystal_light.light_color = Color(0.12, 0.56, 1.0)
	crystal_light.light_energy = 1.25
	crystal_light.omni_range = 7.5
	crystal_light.shadow_enabled = false
	add_child(crystal_light)
	crystal_light.position = at + Vector3.UP * 2.0

func _assign_enemy_targets() -> void:
	var ranger := get_tree().get_first_node_in_group("ranger_player")
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_method("set_target"):
			enemy.set_target(ranger)


func _build_grass_tufts() -> void:
	# Dense green blades are restricted to the forest quadrant only.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(1400):
		var x := randf_range(-20.0, -4.2)
		var z := randf_range(1.0, 20.0)
		if absf(x) < 5.0 and absf(z) < 13.0:
			continue
		var base := Vector3(x, _terrain_height(x, z) + 0.025, z)
		var height := randf_range(0.16, 0.31)
		var width := randf_range(0.04, 0.075)
		var tint := Color(randf_range(0.13, 0.23), randf_range(0.32, 0.47), randf_range(0.10, 0.18))
		var angle := randf_range(0.0, TAU)
		for blade in range(3):
			var direction := angle + float(blade) * TAU / 3.0
			var side := Vector3(cos(direction), 0.0, sin(direction)) * width
			var lean := Vector3(cos(direction + 0.8), 0.0, sin(direction + 0.8)) * height * 0.28
			surface.set_color(tint.darkened(0.12))
			surface.add_vertex(base - side)
			surface.set_color(tint)
			surface.add_vertex(base + side)
			surface.set_color(tint.lightened(0.16))
			surface.add_vertex(base + Vector3.UP * height + lean)
	surface.generate_normals()
	var grass := MeshInstance3D.new()
	grass.name = "ForestGrassTufts"
	grass.mesh = surface.commit()
	var grass_shader := Shader.new()
	grass_shader.code = """
shader_type spatial;
render_mode cull_disabled;
void vertex() {
	float wind = sin(TIME * 1.65 + VERTEX.x * 1.8 + VERTEX.z * 2.4);
	float gust = sin(TIME * 0.72 + VERTEX.x * 0.42 - VERTEX.z * 0.31);
	float sway = (wind * 0.035 + gust * 0.045) * clamp(VERTEX.y * 2.8, 0.0, 1.0);
	VERTEX.x += sway;
	VERTEX.z += sway * 0.62;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.96;
	SPECULAR = 0.04;
}
"""
	var grass_material := ShaderMaterial.new()
	grass_material.shader = grass_shader
	grass.material_override = grass_material
	add_child(grass)

func _build_snow_drifts() -> void:
	# Wind-shaped snow mounds have a real rounded profile instead of flat coin-like blobs.
	for index in range(7):
		var x := randf_range(5.0, 20.0)
		var z := randf_range(-20.0, -5.0)
		var drift := MeshInstance3D.new()
		var drift_mesh := SphereMesh.new()
		drift_mesh.radius = randf_range(0.58, 0.78)
		drift_mesh.height = randf_range(0.96, 1.28)
		drift_mesh.radial_segments = 10
		drift_mesh.rings = 5
		drift.mesh = drift_mesh
		drift.scale = Vector3(randf_range(1.08, 1.42), randf_range(0.62, 0.78), randf_range(0.86, 1.18))
		drift.rotation.y = randf_range(-0.5, 0.5)
		drift.add_to_group("biome_snow")
		var snow := StandardMaterial3D.new()
		snow.albedo_color = Color(0.42, 0.57, 0.65)
		snow.roughness = 0.98
		drift.material_override = snow
		add_child(drift)
		drift.position = Vector3(x, _terrain_height(x, z) + drift_mesh.height * drift.scale.y * 0.5, z)

func _build_desert_dune_ridges() -> void:
	# Continuous sculpted dune crests replace the old round mound blobs.
	for ridge_index in range(6):
		var center_z := 5.2 + float(ridge_index) * 2.75
		var center_x := 11.5 + sin(float(ridge_index) * 0.9) * 2.8
		var ridge_width := 1.28 + float(ridge_index % 2) * 0.26
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var longitudinal_segments := 18
		var cross_segments := 6
		for along in range(longitudinal_segments):
			for across in range(cross_segments):
				var t0 := float(along) / float(longitudinal_segments)
				var t1 := float(along + 1) / float(longitudinal_segments)
				var v0 := -1.0 + 2.0 * float(across) / float(cross_segments)
				var v1 := -1.0 + 2.0 * float(across + 1) / float(cross_segments)
				var p00 := _dune_point(center_x, center_z, ridge_width, t0, v0)
				var p10 := _dune_point(center_x, center_z, ridge_width, t1, v0)
				var p01 := _dune_point(center_x, center_z, ridge_width, t0, v1)
				var p11 := _dune_point(center_x, center_z, ridge_width, t1, v1)
				var shade := 0.88 + (1.0 - absf(v0)) * 0.16 + sin(t0 * PI) * 0.05
				var dune_tint := Color(0.47 * shade, 0.34 * shade, 0.20 * shade)
				surface.set_color(dune_tint)
				surface.add_vertex(p00)
				surface.set_color(dune_tint.lightened(0.04))
				surface.add_vertex(p01)
				surface.set_color(dune_tint)
				surface.add_vertex(p10)
				surface.set_color(dune_tint)
				surface.add_vertex(p10)
				surface.set_color(dune_tint.lightened(0.04))
				surface.add_vertex(p01)
				surface.set_color(dune_tint.lightened(0.02))
				surface.add_vertex(p11)
		surface.generate_normals()
		var dune := MeshInstance3D.new()
		dune.name = "SculptedDesertDune"
		dune.mesh = surface.commit()
		dune.add_to_group("biome_desert")
		var sand := StandardMaterial3D.new()
		sand.vertex_color_use_as_albedo = true
		sand.roughness = 1.0
		sand.cull_mode = BaseMaterial3D.CULL_DISABLED
		dune.material_override = sand
		add_child(dune)


func _dune_point(center_x: float, center_z: float, width: float, along: float, across: float) -> Vector3:
	var x := center_x - 7.5 + along * 15.0
	var z := center_z + across * width + sin(along * PI * 1.8) * 0.55
	var crest := pow(maxf(sin(along * PI), 0.0), 0.72) * pow(maxf(cos(across * PI * 0.5), 0.0), 1.35)
	var y := _terrain_height(x, z) + maxf(crest, 0.0) * 0.72
	return Vector3(x, y + 0.035, z)


func _build_ruins_and_biome_frames() -> void:
	# Broken masonry and faceted landmarks frame each biome without primitive blobs.
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color(0.48, 0.70, 0.82)
	ice.roughness = 0.3
	ice.emission_enabled = true
	ice.emission = Color(0.035, 0.12, 0.18)
	ice.emission_energy_multiplier = 0.45

	# Mossy forest ruins.
	for point in [Vector2(-20, 10), Vector2(-19, 18), Vector2(-5, 18)]:
		var x: float = point.x
		var z: float = point.y
		var y := _terrain_height(x, z)
		_box("ForestRuinBase", Vector3(x, y + 0.28, z), Vector3(2.0, 0.56, 0.72), Color(0.28, 0.34, 0.29), false)
		_box("ForestRuinBrokenWall", Vector3(x + 0.18, y + 0.92, z), Vector3(1.45, 0.82, 0.38), Color(0.35, 0.39, 0.34), false)

	# Wind-cut ice outcrops: varied tapered shards replace identical prism monoliths.
	for point in [Vector2(7, -18), Vector2(17, -14), Vector2(19, -6)]:
		var x: float = point.x
		var z: float = point.y
		var y := _terrain_height(x, z)
		var crystal := MeshInstance3D.new()
		var crystal_mesh := CylinderMesh.new()
		crystal_mesh.top_radius = randf_range(0.08, 0.18)
		crystal_mesh.bottom_radius = randf_range(0.32, 0.48)
		crystal_mesh.height = randf_range(1.65, 2.35)
		crystal_mesh.radial_segments = 5
		crystal.mesh = crystal_mesh
		crystal.material_override = ice
		crystal.add_to_group("biome_snow")
		crystal.position = Vector3(x, y + crystal_mesh.height * 0.5, z)
		crystal.rotation_degrees = Vector3(randf_range(-7.0, 7.0), randf_range(-24.0, 24.0), randf_range(-7.0, 7.0))
		add_child(crystal)

	# Basalt pillars and glowing fissures.
	for point in [Vector2(-19, -18), Vector2(-8, -18), Vector2(-19, -7)]:
		var x: float = point.x
		var z: float = point.y
		var y := _terrain_height(x, z)
		var pillar := MeshInstance3D.new()
		var pillar_mesh := CylinderMesh.new()
		pillar_mesh.top_radius = 0.24
		pillar_mesh.bottom_radius = 0.58
		pillar_mesh.height = 1.9
		pillar.mesh = pillar_mesh
		pillar.name = "VolcanicBasaltPillar"
		pillar.add_to_group("biome_volcano")
		var basalt_material := StandardMaterial3D.new()
		basalt_material.albedo_color = Color(0.12, 0.10, 0.095)
		basalt_material.roughness = 1.0
		pillar.material_override = basalt_material
		pillar.position = Vector3(x, y + 0.95, z)
		pillar.rotation_degrees.y = randf_range(-18.0, 18.0)
		add_child(pillar)
		var lava_line := MeshInstance3D.new()
		var lava_mesh := BoxMesh.new()
		lava_mesh.size = Vector3(0.055, 0.025, 1.2)
		lava_line.mesh = lava_mesh
		var lava_material := StandardMaterial3D.new()
		lava_material.albedo_color = Color(1.0, 0.16, 0.015)
		lava_material.emission_enabled = true
		lava_material.emission = Color(1.0, 0.055, 0.002)
		lava_material.emission_energy_multiplier = 1.8
		lava_line.material_override = lava_material
		lava_line.position = Vector3(x + 0.43, y + 0.34, z)
		add_child(lava_line)

func _spawn_enemies() -> void:
	var enemy_script: Script = load("res://scripts/combat/training_enemy.gd")
	var monster_spawns := [
		{"id": "bog-monster", "position": Vector3(-5, 0, -7)},
		{"id": "werewolf", "position": Vector3(5, 0, -8)},
		{"id": "stone-golem", "position": Vector3(-5, 0, -12)},
		{"id": "blind-stalker", "position": Vector3(5, 0, -13)}
	]
	for spawn in monster_spawns:
		var point: Vector3 = spawn["position"]
		var enemy := CharacterBody3D.new()
		enemy.set_script(enemy_script)
		enemy.name = String(spawn["id"]).to_pascal_case()
		enemy.set("monster_id", String(spawn["id"]))
		enemy.position = Vector3(point.x, maxf(_terrain_height(point.x, point.z), 0.22), point.z)
		enemy.add_to_group("enemies")
		enemy.collision_layer = 2
		enemy.collision_mask = 1
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.48
		capsule.height = 2.05 if String(spawn["id"]) == "stone-golem" else 1.65
		shape.shape = capsule
		shape.position.y = capsule.height * 0.5
		enemy.add_child(shape)
		# Add only after the ID and collision are configured; _ready() imports the matching GLB.
		add_child(enemy)

func _box(label: String, at: Vector3, dimensions: Vector3, tint: Color, collision: bool, transparent: bool = false) -> void:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh_instance.mesh = mesh
	if label == "BridgePlank" or label == "BridgeCrossBeam" or label == "BridgeHandrail" or label == "BridgeRailPost":
		if _wood_shader == null:
			_wood_shader = Shader.new()
			_wood_shader.code = """
shader_type spatial;
uniform vec4 wood_tint : source_color = vec4(0.34, 0.22, 0.12, 1.0);
varying vec3 local_position;
void vertex() {
	local_position = VERTEX;
}
void fragment() {
	float long_grain = sin(local_position.x * 23.0 + sin(local_position.z * 11.0) * 2.0);
	float ring_grain = sin(local_position.x * 4.2 + local_position.z * 1.7);
	float grain = 0.86 + long_grain * 0.045 + ring_grain * 0.035;
	ALBEDO = wood_tint.rgb * grain;
	ROUGHNESS = 0.88;
	METALLIC = 0.015;
	SPECULAR = 0.12;
}
"""
		var wood_material := ShaderMaterial.new()
		wood_material.shader = _wood_shader
		wood_material.set_shader_parameter("wood_tint", tint)
		mesh_instance.material_override = wood_material
	else:
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = 0.92
		if transparent:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.metallic = 0.15
		mesh_instance.material_override = material
	mesh_instance.name = label
	if label.begins_with("Forest"):
		mesh_instance.add_to_group("biome_forest")
	elif label.begins_with("Desert"):
		mesh_instance.add_to_group("biome_desert")
	elif label.begins_with("Volcanic"):
		mesh_instance.add_to_group("biome_volcano")
	if label == "BridgePlank":
		mesh_instance.add_to_group("bridge_timber_planks")
	if label == "CentralStonePaver":
		mesh_instance.add_to_group("arena_central_pavers")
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


func _build_biome_ground_details() -> void:
	# Ground-level dressing gives every quadrant a readable identity from the
	# elevated mobile camera. Keep the central combat lane and bridge clear.
	var forest_points := [
		Vector2(-19, 5), Vector2(-7, 7), Vector2(-19, 13), Vector2(-11, 19),
		Vector2(-4, 15), Vector2(-17, 19), Vector2(-8, 10), Vector2(-20, 1)
	]
	for point in forest_points:
		var y := _terrain_height(point.x, point.y)
		for shrub_index in range(3):
			var shrub := MeshInstance3D.new()
			var shrub_mesh := SphereMesh.new()
			shrub_mesh.radius = randf_range(0.42, 0.68)
			shrub_mesh.height = randf_range(0.42, 0.72)
			shrub.mesh = shrub_mesh
			shrub.scale = Vector3(1.25, 0.72, 1.0)
			var leaves := StandardMaterial3D.new()
			leaves.albedo_color = [Color(0.10, 0.28, 0.09), Color(0.16, 0.37, 0.10), Color(0.25, 0.43, 0.13)][shrub_index]
			leaves.roughness = 0.96
			shrub.material_override = leaves
			shrub.add_to_group("biome_forest")
			add_child(shrub)
			shrub.position = Vector3(point.x + randf_range(-0.75, 0.75), y + 0.22, point.y + randf_range(-0.65, 0.65))
		var log := MeshInstance3D.new()
		var log_mesh := CylinderMesh.new()
		log_mesh.top_radius = 0.16
		log_mesh.bottom_radius = 0.22
		log_mesh.height = randf_range(1.2, 1.8)
		log.mesh = log_mesh
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.25, 0.16, 0.09)
		wood.roughness = 1.0
		log.material_override = wood
		log.add_to_group("biome_forest")
		add_child(log)
		log.position = Vector3(point.x + 1.0, y + 0.16, point.y - 0.75)
		log.rotation_degrees.z = 90.0
	# SNOW: low snow banks and blue ice shards make the cold region visible
	# even where the tall pines and monoliths are outside the camera crop.
	var snow_points := [
		Vector2(6, -18), Vector2(13, -14), Vector2(19, -10), Vector2(7, -8),
		Vector2(16, -20), Vector2(20, -3), Vector2(10, -5), Vector2(4, -16)
	]
	for point in snow_points:
		var y := _terrain_height(point.x, point.y)
		var shard := MeshInstance3D.new()
		var shard_mesh := PrismMesh.new()
		shard_mesh.size = Vector3(randf_range(0.28, 0.38), randf_range(0.62, 1.0), randf_range(0.26, 0.34))
		shard.mesh = shard_mesh
		var ice_mat := StandardMaterial3D.new()
		ice_mat.albedo_color = Color(0.35, 0.68, 0.82)
		ice_mat.metallic = 0.12
		ice_mat.roughness = 0.24
		ice_mat.emission_enabled = true
		ice_mat.emission = Color(0.025, 0.11, 0.17)
		ice_mat.emission_energy_multiplier = 0.7
		shard.material_override = ice_mat
		shard.add_to_group("biome_snow")
		add_child(shard)
		shard.position = Vector3(point.x + 0.7, y + shard_mesh.size.y * 0.5, point.y + 0.35)
		shard.rotation_degrees = Vector3(randf_range(-8.0, 8.0), randf_range(-25.0, 25.0), randf_range(-8.0, 8.0))
	# DESERT: warm sandstone boulders and dry scrub provide scale against the dunes.
	var desert_points := [
		Vector2(6, 6), Vector2(13, 10), Vector2(19, 15), Vector2(9, 19),
		Vector2(20, 5), Vector2(5, 13)
	]
	for point in desert_points:
		var y := _terrain_height(point.x, point.y)
		var boulder := MeshInstance3D.new()
		var boulder_mesh := SphereMesh.new()
		boulder_mesh.radius = randf_range(0.36, 0.58)
		boulder_mesh.height = randf_range(0.58, 0.88)
		boulder_mesh.radial_segments = 9
		boulder_mesh.rings = 5
		boulder.mesh = boulder_mesh
		boulder.scale = Vector3(1.04, 0.72, 0.92)
		var sandstone := StandardMaterial3D.new()
		sandstone.albedo_color = Color(0.55, 0.36, 0.20)
		sandstone.roughness = 1.0
		boulder.material_override = sandstone
		boulder.add_to_group("biome_desert")
		add_child(boulder)
		boulder.position = Vector3(point.x, y + boulder_mesh.height * boulder.scale.y * 0.5, point.y)
		var scrub := MeshInstance3D.new()
		var scrub_mesh := SphereMesh.new()
		scrub_mesh.radius = 0.38
		scrub_mesh.height = 0.62
		scrub.mesh = scrub_mesh
		scrub.scale = Vector3(1.15, 0.78, 0.92)
		var dry_mat := StandardMaterial3D.new()
		dry_mat.albedo_color = Color(0.43, 0.35, 0.16)
		scrub.material_override = dry_mat
		scrub.add_to_group("biome_desert")
		add_child(scrub)
		scrub.position = Vector3(point.x - 0.9, y + scrub_mesh.height * scrub.scale.y * 0.5, point.y + 0.65)
	# VOLCANO: clustered basalt chunks and bright molten pools establish a
	# strong dark-versus-orange contrast without expensive dynamic lights.
	var volcano_points := [
		Vector2(-20, -18), Vector2(-13, -19), Vector2(-6, -16), Vector2(-19, -9),
		Vector2(-9, -5), Vector2(-5, -12), Vector2(-16, -3), Vector2(-21, -14)
	]
	for point in volcano_points:
		var y := _terrain_height(point.x, point.y)
		var basalt := MeshInstance3D.new()
		var basalt_mesh := SphereMesh.new()
		basalt_mesh.radius = randf_range(0.5, 0.85)
		basalt_mesh.height = randf_range(0.65, 1.1)
		basalt_mesh.radial_segments = 8
		basalt_mesh.rings = 5
		basalt.mesh = basalt_mesh
		basalt.scale = Vector3(1.15, 0.9, 1.0)
		var basalt_mat := StandardMaterial3D.new()
		basalt_mat.albedo_color = Color(0.105, 0.085, 0.08)
		basalt_mat.roughness = 1.0
		basalt.material_override = basalt_mat
		basalt.add_to_group("biome_volcano")
		add_child(basalt)
		basalt.position = Vector3(point.x, y + basalt_mesh.height * basalt.scale.y * 0.5, point.y)
		var ember_pool := MeshInstance3D.new()
		var pool_mesh := CylinderMesh.new()
		pool_mesh.top_radius = 0.34
		pool_mesh.bottom_radius = 0.42
		pool_mesh.height = 0.045
		ember_pool.mesh = pool_mesh
		var ember_mat := StandardMaterial3D.new()
		ember_mat.albedo_color = Color(1.0, 0.16, 0.018)
		ember_mat.emission_enabled = true
		ember_mat.emission = Color(1.0, 0.055, 0.002)
		ember_mat.emission_energy_multiplier = 2.4
		ember_pool.material_override = ember_mat
		ember_pool.add_to_group("biome_volcano")
		add_child(ember_pool)
		ember_pool.position = Vector3(point.x + 0.9, y + 0.035, point.y + 0.25)
