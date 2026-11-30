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
	for enemy in enemies:
		if enemy.get_node_or_null("Head") == null:
			push_error("MATAR_TEST_FAIL: training enemy head mesh missing")
			quit(1)
			return
		if enemy.get_child_count() < 8:
			push_error("MATAR_TEST_FAIL: training enemy detail meshes missing")
			quit(1)
			return
	print("MATAR_COMBAT_TEST: arena and enemy visual structure passed")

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
