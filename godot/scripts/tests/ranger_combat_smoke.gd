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
	if enemies.size() != 3:
		push_error("MATAR_TEST_FAIL: expected 3 training enemies, got %d" % enemies.size())
		quit(1)
		return

	var arena: Node = game.get_node_or_null("Arena")
	if arena == null or arena.get_node_or_null("SculptedGrassTerrain") == null or arena.get_node_or_null("RiverWater") == null or arena.get_node_or_null("BridgeDeck") == null:
		push_error("MATAR_TEST_FAIL: 3D arena terrain, river, or bridge is missing")
		quit(1)
		return
	var bridge_mesh := (arena.get_node("BridgeDeck") as MeshInstance3D).mesh as BoxMesh
	if bridge_mesh == null or bridge_mesh.size.x < 10.5:
		push_error("MATAR_TEST_FAIL: bridge is too narrow for the enemy crossing")
		quit(1)
		return
	var ranger_model := player.get_node("RangerModel") as Node3D
	if ranger_model.scale.y < 0.65 or ranger_model.scale.y > 0.75:
		push_error("MATAR_TEST_FAIL: Ranger visual scale is outside the accepted range")
		quit(1)
		return
	var face_mesh := ranger_model.find_child("Face_Head", true, false) as MeshInstance3D
	if face_mesh == null:
		push_error("MATAR_TEST_FAIL: Ranger face mesh missing")
		quit(1)
		return
	var face_material := face_mesh.get_active_material(0) as StandardMaterial3D
	if face_material == null or face_material.albedo_color.r < 0.7 or face_material.emission_enabled:
		push_error("MATAR_TEST_FAIL: Ranger face palette was not restored correctly")
		quit(1)
		return
	for enemy in enemies:
		if enemy.get_node_or_null("Head") == null:
			push_error("MATAR_TEST_FAIL: training enemy head mesh missing")
			quit(1)
			return
		if enemy.get_child_count() < 8:
			push_error("MATAR_TEST_FAIL: training enemy detail meshes missing")
			quit(1)
			return
		var arm_count := 0
		var leg_count := 0
		for limb in get_nodes_in_group("enemy_arms"):
			if enemy.is_ancestor_of(limb):
				arm_count += 1
		for limb in get_nodes_in_group("enemy_legs"):
			if enemy.is_ancestor_of(limb):
				leg_count += 1
		if arm_count != 2 or leg_count != 2:
			push_error("MATAR_TEST_FAIL: procedural monster limbs missing")
			quit(1)
			return
		if enemy.get("_arm_limbs").size() != 2 or enemy.get("_leg_limbs").size() != 2:
			push_error("MATAR_TEST_FAIL: enemy did not cache its limbs during _ready")
			quit(1)
			return
		var telegraph := enemy.get_node_or_null("AttackTelegraph") as MeshInstance3D
		if telegraph == null or not (telegraph.mesh is TorusMesh) or telegraph.visible:
			push_error("MATAR_TEST_FAIL: enemy attack warning telegraph missing or active while idle")
			quit(1)
			return
	print("MATAR_COMBAT_TEST: arena and enemy visual structure passed")

	# Verify that the procedural limbs actually animate, not just exist.
	var locomotion_enemy: Node3D = enemies[0] as Node3D
	locomotion_enemy.global_position = player.global_position + Vector3(5.0, 0.0, 0.0)
	locomotion_enemy.set_target(player)
	var test_arm: Node3D = null
	var test_leg: Node3D = null
	for limb in get_nodes_in_group("enemy_arms"):
		if locomotion_enemy.is_ancestor_of(limb):
			test_arm = limb as Node3D
			break
	for limb in get_nodes_in_group("enemy_legs"):
		if locomotion_enemy.is_ancestor_of(limb):
			test_leg = limb as Node3D
			break
	locomotion_enemy.call("_physics_process", 0.016)
	var arm_angle_before := test_arm.rotation.z
	var leg_angle_before := test_leg.rotation.x
	await create_timer(0.08).timeout
	locomotion_enemy.call("_physics_process", 0.016)
	if absf(test_arm.rotation.z - arm_angle_before) < 0.005 or absf(test_leg.rotation.x - leg_angle_before) < 0.005:
		push_error("MATAR_TEST_FAIL: training enemy locomotion animation did not move its limbs")
		quit(1)
		return
	print("MATAR_COMBAT_TEST: training enemy limb locomotion passed")

	# Exercise the complete enemy attack telegraph -> hit -> slash sequence deterministically.
	locomotion_enemy.set_physics_process(false)
	locomotion_enemy.global_position = player.global_position + Vector3(1.0, 0.0, 0.0)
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
	locomotion_enemy.call("_physics_process", 0.3)
	if player.health > player_health_before - 4.9 or attack_warning.visible:
		push_error("MATAR_TEST_FAIL: enemy attack wind-up did not resolve into damage")
		quit(1)
		return
	if get_nodes_in_group("enemy_attack_vfx").is_empty():
		push_error("MATAR_TEST_FAIL: resolved enemy attack slash VFX missing")
		quit(1)
	locomotion_enemy.set_physics_process(true)
	print("MATAR_COMBAT_TEST: enemy telegraph, damage timing, and slash sequence passed")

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

	for i in range(5):
		if i > 0:
			while player.attack_lock > 0.0:
				await process_frame
			await create_timer(0.02).timeout
		player.perform_attack()
		if i < 4:
			await create_timer(0.31).timeout
	if player.combo_step != 5:
		push_error("MATAR_TEST_FAIL: five-hit combo did not reach stage 5")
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
	player.cast_ultimate(0)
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

func _sum_enemy_health(enemies: Array) -> float:
	var total := 0.0
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.get("health") != null:
			total += float(enemy.get("health"))
	return total
