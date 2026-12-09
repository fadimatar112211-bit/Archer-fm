extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://scenes/main/main.tscn") as PackedScene
	if packed == null:
		push_error("MATAR_TEST_FAIL: main scene failed to load")
		quit(1)
		return
	var game := packed.instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	await process_frame
	var player: Variant = game.get_node_or_null("RangerPlayer")
	if player == null:
		push_error("MATAR_TEST_FAIL: RangerPlayer missing")
		quit(1)
		return
	var enemies := get_nodes_in_group("enemies")
	if enemies.size() != 4:
		push_error("MATAR_TEST_FAIL: expected 4 rigged monster types, got %d" % enemies.size())
		quit(1)
		return
	for enemy in enemies:
		if enemy.get("target") != player:
			push_error("MATAR_TEST_FAIL: spawned monster was not assigned the live Ranger target")
			quit(1)
			return
		if enemy.get_node_or_null("HealthBar/Fill") == null:
			push_error("MATAR_TEST_FAIL: monster world-space health bar is missing")
			quit(1)
			return

	var arena: Node = game.get_node_or_null("Arena")
	if arena == null or arena.get_node_or_null("SculptedGrassTerrain") == null or arena.get_node_or_null("RiverWaterSurface") == null or arena.get_node_or_null("BridgeDeck") == null:
		push_error("MATAR_TEST_FAIL: 3D arena terrain, river, or bridge is missing")
		quit(1)
		return
	# Guard the four-quadrant map contract: each biome must own visible landmark geometry.
	var volcano_landmarks := get_nodes_in_group("biome_volcano")
	var snow_landmarks := get_nodes_in_group("biome_snow")
	var forest_landmarks := get_nodes_in_group("biome_forest")
	var desert_landmarks := get_nodes_in_group("biome_desert")
	if volcano_landmarks.size() < 4 or snow_landmarks.size() < 8 or forest_landmarks.size() < 4 or desert_landmarks.size() < 4:
		push_error("MATAR_TEST_FAIL: all four distinct biome landmark groups must be present")
		quit(1)
		return
	print("MATAR_MAP_TEST: volcano, snow, forest, and desert quadrants passed")
	var paving_stones := get_nodes_in_group("arena_central_pavers")
	if paving_stones.size() < 20:
		push_error("MATAR_TEST_FAIL: segmented central stone lane is missing")
		quit(1)
		return
	var current_glints := get_nodes_in_group("river_current_glints")
	var objective_crystals := get_nodes_in_group("arena_objective_crystal")
	if current_glints.size() < 10 or objective_crystals.size() != 1:
		push_error("MATAR_TEST_FAIL: animated river current or arena objective crystal missing")
		quit(1)
		return
	var terrain_instance := arena.get_node("SculptedGrassTerrain") as MeshInstance3D
	var terrain_material := terrain_instance.material_override as ShaderMaterial
	if terrain_material == null or terrain_material.shader == null or not terrain_material.shader.code.contains("max(COLOR, vec4(0.0))"):
		push_error("MATAR_TEST_FAIL: terrain shader must consume the authored four-biome vertex splat map")
		quit(1)
		return
	var terrain_mesh := terrain_instance.mesh
	if terrain_mesh == null or terrain_mesh.get_surface_count() == 0:
		push_error("MATAR_TEST_FAIL: sculpted terrain mesh is empty")
		quit(1)
		return
	var terrain_arrays := terrain_mesh.surface_get_arrays(0)
	var terrain_vertices: PackedVector3Array = terrain_arrays[Mesh.ARRAY_VERTEX]
	var terrain_colors: PackedColorArray = terrain_arrays[Mesh.ARRAY_COLOR]
	if terrain_vertices.size() < 18000 or terrain_colors.size() != terrain_vertices.size():
		push_error("MATAR_TEST_FAIL: terrain detail mesh or vertex-color variation is missing")
		quit(1)
		return
	# Sample the complete terrain vertex-color splat map, not only its first
	# northwest cells. Require all four biomes and at least one blended seam.
	var biome_channels := [false, false, false, false]
	var blended_seam_found := false
	for color in terrain_colors:
		var channel_values := [color.r, color.g, color.b, color.a]
		var active_channels := 0
		for channel_index in range(4):
			if channel_values[channel_index] > 0.08:
				biome_channels[channel_index] = true
				active_channels += 1
		if active_channels >= 2:
			blended_seam_found = true
	if not (biome_channels[0] and biome_channels[1] and biome_channels[2] and biome_channels[3]) or not blended_seam_found:
		push_error("MATAR_TEST_FAIL: four-biome vertex splat map or smooth transition is missing; channels=%s seam=%s" % [str(biome_channels), str(blended_seam_found)])
		quit(1)
		return
	var camera := game.get_node_or_null("Camera3D") as Camera3D
	if camera == null or absf(camera.follow_offset.y - 14.0) > 0.1 or absf(camera.follow_offset.z - 10.0) > 0.1:
		push_error("MATAR_TEST_FAIL: Ranger camera must use the requested 14m height and 10m follow distance")
		quit(1)
		return
	var bridge_mesh := (arena.get_node("BridgeDeck") as MeshInstance3D).mesh as BoxMesh
	if bridge_mesh == null or bridge_mesh.size.x < 5.6:
		push_error("MATAR_TEST_FAIL: bridge is too narrow for the enemy crossing")
		quit(1)
		return
	var bridge_planks := get_nodes_in_group("bridge_timber_planks")
	if bridge_planks.size() < 18:
		push_error("MATAR_TEST_FAIL: detailed timber bridge decking is missing")
		quit(1)
		return
	var crystal_fx := get_nodes_in_group("crystal_fx")
	if crystal_fx.size() < 5:
		push_error("MATAR_TEST_FAIL: objective crystal shards and animated halo are missing")
		quit(1)
		return
	var ranger_model := player.get_node("RangerModel") as Node3D
	# Validate the resulting world-space model height, not the scale multiplier.
	# The original GLB's measured source bounds are 1.0 m high, so its fitted
	# scale is also its final height in metres; the approved gameplay target is 1.72 m.
	var ranger_mesh_nodes := ranger_model.find_children("*", "MeshInstance3D", true, false)
	var ranger_local_bounds := AABB()
	var ranger_has_bounds := false
	for mesh_node in ranger_mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var relative_transform: Transform3D = player.call("_get_transform_relative_to_model", mesh_instance)
		var mesh_bounds: AABB = mesh_instance.get_aabb() * relative_transform
		if not ranger_has_bounds:
			ranger_local_bounds = mesh_bounds
			ranger_has_bounds = true
		else:
			ranger_local_bounds = ranger_local_bounds.merge(mesh_bounds)
	var fitted_height := ranger_local_bounds.size.y * ranger_model.scale.y if ranger_has_bounds else 0.0
	if fitted_height < 1.68 or fitted_height > 1.76:
		push_error("MATAR_TEST_FAIL: original Ranger model fitted height must be 1.72 m; measured=%f scale=%s" % [fitted_height, str(ranger_model.scale)])
		quit(1)
		return
	var ranger_skeletons := ranger_model.find_children("*", "Skeleton3D", true, false)
	var ranger_skeleton: Skeleton3D = ranger_skeletons[0] as Skeleton3D if not ranger_skeletons.is_empty() else null
	var ranger_meshes := ranger_model.find_children("*", "MeshInstance3D", true, false)
	if ranger_skeleton == null or ranger_skeleton.get_bone_count() != 21 or ranger_meshes.is_empty():
		push_error("MATAR_TEST_FAIL: original 27.97 MB Ranger rig mismatch; bones=%d meshes=%d" % [ranger_skeleton.get_bone_count() if ranger_skeleton != null else 0, ranger_meshes.size()])
		quit(1)
		return
	var ranger_material_found := false
	for mesh_node in ranger_meshes:
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var surface_material := mesh_instance.get_surface_override_material(surface_index) as StandardMaterial3D
			if surface_material != null and surface_material.albedo_color.get_luminance() > 0.04:
				ranger_material_found = true
				break
		if ranger_material_found:
			break
	if not ranger_material_found:
		push_error("MATAR_TEST_FAIL: original Ranger mesh surfaces have no readable runtime materials")
		quit(1)
		return
	var original_ranger_animation: AnimationPlayer = player.get("animation_player")
	if original_ranger_animation == null:
		push_error("MATAR_TEST_FAIL: original Ranger AnimationPlayer is missing")
		quit(1)
		return
	for required_clip in ["idle", "walk", "run", "attack", "dodge", "skill", "hit", "death"]:
		var clip_found := false
		for clip_name in original_ranger_animation.get_animation_list():
			if String(clip_name).to_lower().contains(required_clip):
				clip_found = true
				break
		if not clip_found:
			push_error("MATAR_TEST_FAIL: original Ranger animation clip is missing: " + required_clip)
			quit(1)
			return
	print("MATAR_RANGER_VISUAL_TEST: original 27.97 MB asset, 21-bone rig, readable materials and all eight animation clips passed")
	# Verify joystick vector is passed through without vertical inversion.
	var directions := [
		Vector2(0.0, -1.0), Vector2(0.0, 1.0),
		Vector2(-1.0, 0.0), Vector2(1.0, 0.0)
	]
	for direction in directions:
		player.set_joystick(direction)
		var received: Vector2 = player.call("_get_move_input")
		if received.distance_to(direction) > 0.02:
			push_error("MATAR_TEST_FAIL: joystick cardinal direction was inverted or lost: " + str(direction))
			quit(1)
			return
	player.set_joystick(Vector2.ZERO)
	var neutral_input: Vector2 = player.call("_get_move_input")
	if neutral_input.length() > 0.01:
		push_error("MATAR_TEST_FAIL: joystick did not return to neutral")
		quit(1)
		return
	print("MATAR_INPUT_TEST: four joystick directions and neutral state passed")

	# Prove the same joystick input moves the real CharacterBody3D in physics,
	# rather than only changing the HUD's stored vector.
	var original_start_position: Vector3 = player.global_position
	# Isolate locomotion from the arena's sculpted ground/props so this smoke
	# test measures horizontal input response, not spawn-contact resolution.
	player.global_position = Vector3(0.0, 5.0, 0.0)
	player.velocity = Vector3.ZERO
	var start_position: Vector3 = player.global_position
	player.set_joystick(Vector2.RIGHT)
	for frame in range(30):
		await physics_frame
	var moved_distance: float = Vector2(
		player.global_position.x - start_position.x,
		player.global_position.z - start_position.z
	).length()
	if moved_distance < 0.30 or player.velocity.x < 0.1:
		push_error("MATAR_TEST_FAIL: Ranger did not physically move from joystick input; distance=%f velocity=%s" % [moved_distance, str(player.velocity)])
		quit(1)
		return
	var full_run_distance: float = moved_distance
	player.set_joystick(Vector2.ZERO)
	for frame in range(20):
		await physics_frame
	# Reset to a clear test lane. The previous run ends against the bridge rail,
	# which can block the slower analogue walk and make this test falsely fail.
	var walk_ground_y := float(arena.call("_terrain_height", -9.0, 12.0))
	player.global_position = Vector3(-9.0, walk_ground_y + 0.24, 12.0)
	player.velocity = Vector3.ZERO
	for frame in range(2):
		await physics_frame
	var walk_start_position: Vector3 = player.global_position
	player.set_joystick(Vector2(0.35, 0.0))
	for frame in range(20):
		await physics_frame
	var walk_distance: float = Vector2(
		player.global_position.x - walk_start_position.x,
		player.global_position.z - walk_start_position.z
	).length()
	if walk_distance <= 0.02 or walk_distance >= full_run_distance * 0.78:
		push_error("MATAR_TEST_FAIL: analogue joystick magnitude did not produce a slower walk; walk=%f run=%f" % [walk_distance, full_run_distance])
		quit(1)
		return
	if not ranger_current_animation(player).contains("walk"):
		push_error("MATAR_TEST_FAIL: partial joystick input did not select the dedicated Ranger walk clip")
		quit(1)
		return
	player.set_joystick(Vector2.ZERO)
	for frame in range(20):
		await physics_frame
	if not ranger_current_animation(player).contains("idle"):
		push_error("MATAR_TEST_FAIL: Ranger did not return to idle after releasing movement")
		quit(1)
		return
	player.velocity = Vector3.ZERO
	player.global_position = original_start_position
	print("MATAR_MOVEMENT_TEST: full-speed run, analogue walk, and idle recovery passed")


	# Confirm the playable Ranger is using its own imported skeletal clips.
	var ranger_animation: AnimationPlayer = player.get("animation_player")
	if ranger_animation == null:
		push_error("MATAR_TEST_FAIL: Ranger GLB AnimationPlayer was not discovered")
		quit(1)
		return
	var ranger_clips := ["idle", "walk", "run", "attack", "dodge", "skill", "hit", "death"]
	var ranger_animation_names := ranger_animation.get_animation_list()
	for clip in ranger_clips:
		var found_clip := false
		for animation_name in ranger_animation_names:
			if String(animation_name).to_lower().contains(clip):
				found_clip = true
				break
		if not found_clip:
			push_error("MATAR_TEST_FAIL: Ranger animation clip missing: " + clip)
			quit(1)
			return
	player.set_joystick(Vector2.RIGHT)
	player.call("_play_animation", "run", true)
	if not ranger_animation.is_playing() or not ranger_animation.current_animation.to_lower().contains("run"):
		push_error("MATAR_TEST_FAIL: Ranger run animation did not activate")
		quit(1)
		return
	for frame in range(150):
		await physics_frame
	if not ranger_animation.is_playing() or not ranger_animation.current_animation.to_lower().contains("run"):
		push_error("MATAR_TEST_FAIL: Ranger run animation did not loop continuously")
		quit(1)
		return
	player.set_joystick(Vector2.ZERO)
	player.call("_play_animation", "idle", true)
	var bow_release_origin: Vector3 = player.call("_get_bow_release_origin")
	var chest_origin: Vector3 = player.global_position + Vector3.UP * 1.05
	if bow_release_origin.distance_to(chest_origin) < 0.12:
		push_error("MATAR_TEST_FAIL: Ranger projectile origin is still the character chest, not the bow rig")
		quit(1)
		return
	# A stationary manual attack should rotate the Ranger toward the nearest
	# enemy and preserve that facing while the bow animation is locked.
	player.set_joystick(Vector2.ZERO)
	var nearest_attack_target: Node3D = player.call("_find_nearest_enemy", 18.0)
	if nearest_attack_target == null:
		push_error("MATAR_TEST_FAIL: no target available for Ranger facing test")
		quit(1)
		return
	player.facing = Vector3.FORWARD
	player.rotation.y = 0.0
	var projectiles_before_attack := get_nodes_in_group("ranger_projectiles").size()
	var impacts_before_attack := get_nodes_in_group("combat_vfx").size()
	player.perform_attack()
	var expected_attack_direction: Vector3 = nearest_attack_target.global_position - player.global_position
	expected_attack_direction.y = 0.0
	if expected_attack_direction.length_squared() > 0.0001 and player.facing.dot(expected_attack_direction.normalized()) < 0.98:
		push_error("MATAR_TEST_FAIL: Ranger did not turn toward nearest enemy before attacking")
		quit(1)
		return
	player.set_joystick(Vector2.RIGHT)
	for frame in range(3):
		await physics_frame
	if expected_attack_direction.length_squared() > 0.0001 and player.facing.dot(expected_attack_direction.normalized()) < 0.98:
		push_error("MATAR_TEST_FAIL: movement input overrode target-facing during Ranger attack lock")
		quit(1)
		return
	if not ranger_current_animation(player).contains("attack"):
		push_error("MATAR_TEST_FAIL: Ranger attack animation did not take control")
		quit(1)
		return
	await create_timer(0.30).timeout
	if get_nodes_in_group("ranger_projectiles").size() <= projectiles_before_attack and get_nodes_in_group("combat_vfx").size() <= impacts_before_attack:
		push_error("MATAR_TEST_FAIL: Ranger bow did not release a delayed arrow after the draw animation")
		quit(1)
		return
	for frame in range(120):
		if player.attack_lock <= 0.0:
			break
		await physics_frame
	if not ranger_current_animation(player).contains("run"):
		push_error("MATAR_TEST_FAIL: Ranger did not blend back to run after the attack recovery window")
		quit(1)
		return
	player.set_joystick(Vector2.ZERO)
	player.velocity = Vector3.ZERO
	player.attack_lock = 0.0
	player.perform_dodge()
	if not ranger_current_animation(player).contains("dodge"):
		push_error("MATAR_TEST_FAIL: Ranger dodge animation did not start")
		quit(1)
		return
	for frame in range(120):
		if player.attack_lock <= 0.0:
			break
		await physics_frame
	if not ranger_current_animation(player).contains("idle"):
		push_error("MATAR_TEST_FAIL: Ranger did not return to idle after dodge")
		quit(1)
		return
	print("MATAR_ANIMATION_TEST: Ranger action clips and locomotion recovery passed")

	# Exercise the real HUD joystick Control path, not only the player's setter.
	var joystick: Control = null
	for candidate in game.get_node("RangerHUD").find_children("*", "Control", true, false):
		if candidate.get_script() != null and candidate.get_script().resource_path.ends_with("virtual_joystick.gd"):
			joystick = candidate
			break
	if joystick == null or joystick.get_script() == null:
		push_error("MATAR_TEST_FAIL: virtual joystick Control is not mounted in the HUD")
		quit(1)
		return
	if joystick.size.x < 220.0 or joystick.size.y < 220.0:
		push_error("MATAR_TEST_FAIL: mobile joystick visual/hit area is still too small")
		quit(1)
		return
	var hud: Node = game.get_node("RangerHUD")
	var hud_root: Control = hud.get("root_control")
	var attack_button: Button = hud.get("attack_button")
	if hud_root == null or attack_button == null:
		push_error("MATAR_TEST_FAIL: responsive safe-area HUD controls are missing")
		quit(1)
		return
	if attack_button.position.x + attack_button.size.x > hud_root.size.x - 30.0 or attack_button.position.y + attack_button.size.y > hud_root.size.y - 30.0:
		push_error("MATAR_TEST_FAIL: attack button overlaps the phone screen edge")
		quit(1)
		return
	var dodge_button: Button = hud.get("dodge_button")
	var ultimate_buttons: Array = hud.get("ultimate_buttons")
	for ultimate_button in ultimate_buttons:
		if ultimate_button.size.x < 80.0 or ultimate_button.size.y < 80.0:
			push_error("MATAR_TEST_FAIL: Ultimate touch target is smaller than 80x80")
			quit(1)
			return
	for control_button in [attack_button, dodge_button] + ultimate_buttons:
		if control_button.position.x < 28.0 or control_button.position.y < 28.0 or control_button.position.x + control_button.size.x > hud_root.size.x - 28.0 or control_button.position.y + control_button.size.y > hud_root.size.y - 28.0:
			push_error("MATAR_TEST_FAIL: a combat button is outside the mobile safe-area layout")
			quit(1)
			return
	joystick.call("_update_from_position", joystick.size * 0.5 + Vector2(0.0, 110.0))
	if player.joystick_vector.y < 0.75:
		push_error("MATAR_TEST_FAIL: downward joystick drag did not produce positive screen-Y movement")
		quit(1)
		return
	joystick.call("_update_from_position", joystick.size * 0.5 + Vector2(0.0, -110.0))
	if player.joystick_vector.y > -0.75:
		push_error("MATAR_TEST_FAIL: upward joystick drag did not produce negative screen-Y movement")
		quit(1)
		return
	# Simulate a real viewport-space touch event at the lower half of the joystick.
	var local_down := joystick.size * 0.5 + Vector2(0.0, 110.0)
	var touch := InputEventScreenTouch.new()
	touch.position = joystick.get_global_transform_with_canvas() * local_down
	var converted_down: Vector2 = joystick.call("_event_local_position", touch)
	if converted_down.distance_to(local_down) > 0.5:
		push_error("MATAR_TEST_FAIL: screen touch was not converted into joystick-local coordinates")
		quit(1)
		return
	if not joystick.call("_touch_rect").has_point(local_down):
		push_error("MATAR_TEST_FAIL: expanded joystick touch target does not cover the thumb area")
		quit(1)
		return
	touch.pressed = true
	touch.index = 7
	joystick.call("_input", touch)
	if player.joystick_vector.y < 0.75:
		push_error("MATAR_TEST_FAIL: real screen-touch press did not reach Ranger movement input")
		quit(1)
		return
	var drag := InputEventScreenDrag.new()
	drag.index = 7
	drag.position = joystick.get_global_transform_with_canvas() * (joystick.size * 0.5 + Vector2(0.0, -110.0))
	joystick.call("_input", drag)
	if player.joystick_vector.y > -0.75:
		push_error("MATAR_TEST_FAIL: real screen-touch drag did not update joystick direction")
		quit(1)
		return
	touch.pressed = false
	joystick.call("_input", touch)
	if player.joystick_vector.length() > 0.01:
		push_error("MATAR_TEST_FAIL: touch release did not reset joystick movement")
		quit(1)
		return
	joystick.call("_set_vector", Vector2.ZERO)
	print("MATAR_INPUT_TEST: HUD joystick drag-to-player and viewport coordinate conversion passed")

	var expected_monsters := ["bog-monster", "werewolf", "stone-golem", "blind-stalker"]
	for index in range(enemies.size()):
		var enemy: Node = enemies[index]
		if String(enemy.get("monster_id")) != expected_monsters[index]:
			push_error("MATAR_TEST_FAIL: wrong monster type at spawn index %d" % index)
			quit(1)
			return
		if enemy.get_node_or_null("MonsterModel") == null:
			push_error("MATAR_TEST_FAIL: rigged GLB model missing for " + expected_monsters[index])
			quit(1)
			return
		if not enemy.has_required_animations():
			push_error("MATAR_TEST_FAIL: required skeletal animations missing for " + expected_monsters[index])
			quit(1)
			return
		var engage_offset: Vector3 = enemy.get("_engage_offset")
		if engage_offset.length() < 2.6:
			push_error("MATAR_TEST_FAIL: monster has no separated combat approach slot")
			quit(1)
			return
		for prior_index in range(index):
			var prior_offset: Vector3 = enemies[prior_index].get("_engage_offset")
			if engage_offset.distance_to(prior_offset) < 2.0:
				push_error("MATAR_TEST_FAIL: monster approach slots overlap")
				quit(1)
				return
		var telegraph := enemy.get_node_or_null("AttackTelegraph") as MeshInstance3D
		if telegraph == null or not (telegraph.mesh is TorusMesh):
			push_error("MATAR_TEST_FAIL: enemy attack warning telegraph mesh is missing")
			quit(1)
			return
		# Enemies already have a live Ranger target and may legitimately enter
		# their attack wind-up while earlier smoke checks run. Force a real idle
		# transition before asserting that the warning is hidden.
		var saved_target: Node3D = enemy.get("target") as Node3D
		enemy.call("set_target", null)
		enemy.call("_physics_process", 0.0)
		if telegraph.visible:
			push_error("MATAR_TEST_FAIL: enemy attack warning telegraph stayed visible after entering idle")
			quit(1)
			return
		enemy.call("set_target", saved_target)
	print("MATAR_MONSTER_TEST: all four rigged GLBs and seven animation clips passed")

	# Exercise the complete enemy attack telegraph -> hit -> slash sequence.
	var locomotion_enemy: Node3D = enemies[0] as Node3D
	locomotion_enemy.set_physics_process(false)
	var engage_offset: Vector3 = locomotion_enemy.get("_engage_offset")
	locomotion_enemy.global_position = player.global_position + player.global_transform.basis * engage_offset
	locomotion_enemy.set_target(player)
	locomotion_enemy.set("attack_cooldown", 0.0)
	locomotion_enemy.set("attack_windup", -1.0)
	player.invulnerable_timer = 0.0
	var player_health_before: float = player.health
	locomotion_enemy.call("_physics_process", 0.1)
	var attack_warning := locomotion_enemy.get_node_or_null("AttackTelegraph") as MeshInstance3D
	if attack_warning == null or not attack_warning.visible or not is_equal_approx(player.health, player_health_before):
		push_error("MATAR_TEST_FAIL: enemy attack did not telegraph before damage")
		quit(1)
		return
	locomotion_enemy.call("_physics_process", 0.6)
	if player.health > player_health_before - 4.9 or attack_warning.visible:
		push_error("MATAR_TEST_FAIL: enemy attack wind-up did not resolve into damage")
		quit(1)
		return
	if get_nodes_in_group("enemy_attack_vfx").is_empty():
		push_error("MATAR_TEST_FAIL: resolved enemy attack slash VFX missing")
		quit(1)
		return
	locomotion_enemy.set_physics_process(true)
	print("MATAR_COMBAT_TEST: enemy telegraph, animated attack timing, and slash sequence passed")

	var impact_arrow := (load("res://scenes/combat/ranger_arrow.tscn") as PackedScene).instantiate() as Area3D
	game.add_child(impact_arrow)
	impact_arrow.global_position = player.global_position + Vector3.UP
	impact_arrow.call("launch", Vector3.FORWARD, 1.0, player, false)
	impact_arrow.call("_on_body_entered", enemies[0])
	if get_nodes_in_group("combat_vfx").is_empty():
		push_error("MATAR_TEST_FAIL: arrow impact VFX was not created")
		quit(1)
		return
	print("MATAR_COMBAT_TEST: green arrow impact VFX passed")

	var first_enemy: Node = enemies[0]
	first_enemy.set("target", player)
	first_enemy.call("_spawn_attack_slash")
	if get_nodes_in_group("enemy_attack_vfx").is_empty():
		push_error("MATAR_TEST_FAIL: enemy melee slash VFX was not created")
		quit(1)
		return
	print("MATAR_COMBAT_TEST: enemy melee slash VFX passed")

	# Previous enemy-hit and VFX checks intentionally exercise combat locks.
	# Let that recovery window expire before measuring a fresh five-hit combo.
	await create_timer(0.4).timeout
	player.attack_lock = 0.0
	player.combo_timer = 0.0
	for i in range(5):
		if i > 0:
			await create_timer(0.48).timeout
		player.perform_attack()
		if player.combo_step != i + 1:
			push_error("MATAR_TEST_FAIL: combo stage %d expected %d (attack_lock=%f combo_timer=%f)" % [player.combo_step, i + 1, player.attack_lock, player.combo_timer])
			quit(1)
			return
	print("MATAR_COMBAT_TEST: five-hit combo passed")

	var expected_unlocks := [1, 2, 3, 4]
	for level in [1, 10, 20, 30]:
		player.hero_level = level
		var unlocked: Array = player.get_unlocked_ultimates()
		var level_index: int = [1, 10, 20, 30].find(level)
		var expected: int = expected_unlocks[level_index]
		if unlocked.size() != expected:
			push_error("MATAR_TEST_FAIL: ultimate unlock mismatch at level %d" % level)
			quit(1)
			return
	print("MATAR_COMBAT_TEST: ultimate unlock thresholds passed")

	player.hero_level = 30
	player.ultimate_cooldown = 0.0
	var ultimate_target: Node3D = player.call("_find_nearest_enemy", 45.0)
	if ultimate_target == null:
		push_error("MATAR_TEST_FAIL: no target available for Ranger ultimate facing test")
		quit(1)
		return
	var expected_ultimate_direction: Vector3 = ultimate_target.global_position - player.global_position
	expected_ultimate_direction.y = 0.0
	player.facing = Vector3.FORWARD
	player.rotation.y = 0.0
	player.cast_ultimate(0)
	if expected_ultimate_direction.length_squared() > 0.0001 and player.facing.dot(expected_ultimate_direction.normalized()) < 0.98:
		push_error("MATAR_TEST_FAIL: Ranger did not face target before ultimate skill")
		quit(1)
		return
	await process_frame
	if get_nodes_in_group("ranger_projectiles").is_empty():
		push_error("MATAR_TEST_FAIL: empowered arrow projectile was not spawned")
		quit(1)
		return

	var health_before_chain := _sum_enemy_health(enemies)
	player.ultimate_cooldown = 0.0
	player.cast_ultimate(1)
	await process_frame
	if _sum_enemy_health(enemies) >= health_before_chain:
		push_error("MATAR_TEST_FAIL: chain lightning did not damage arena targets")
		quit(1)
		return

	player.ultimate_cooldown = 0.0
	player.cast_ultimate(2)
	await process_frame
	var arrows_before_storm := get_nodes_in_group("ranger_projectiles").size()
	player.ultimate_cooldown = 0.0
	player.cast_ultimate(3)
	await process_frame
	var arrows_after_storm := get_nodes_in_group("ranger_projectiles").size()
	if arrows_after_storm < arrows_before_storm + 3:
		push_error("MATAR_TEST_FAIL: arrow storm did not spawn visible rain projectiles")
		quit(1)
		return
	print("MATAR_COMBAT_TEST: all four Ultimates and their combat effects passed")
	print("MATAR_COMBAT_SMOKE: PASS")
	game.queue_free()
	await process_frame
	quit(0)

func ranger_current_animation(player: Node) -> String:
	var animation_player: AnimationPlayer = player.get("animation_player")
	return animation_player.current_animation.to_lower() if animation_player != null else ""

func _sum_enemy_health(enemies: Array) -> float:
	var total := 0.0
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.get("health") != null:
			total += float(enemy.get("health"))
	return total
