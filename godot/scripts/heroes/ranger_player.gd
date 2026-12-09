extends CharacterBody3D

signal health_changed(current: float, maximum: float)
signal combo_changed(hit_count: int)
signal level_changed(level: int, experience: int)
signal ultimate_changed(unlocked: Array[int], active_slot: int)
signal ultimate_cooldown_changed(remaining: float)

const ARROW_SCENE: PackedScene = preload("res://scenes/combat/ranger_arrow.tscn")

@export var move_speed: float = 6.0
@export var acceleration: float = 18.0
@export var jump_velocity: float = 8.5
@export var max_health: float = 150.0
@export var attack_damage: float = 24.0
@export var hero_level: int = 1

@onready var model: Node3D = $RangerModel
@onready var animation_player: AnimationPlayer = _find_animation_player(model)

var health: float
var experience := 0
var combo_step := 0
var combo_timer := 0.0
var attack_lock := 0.0
var dodge_timer := 0.0
var invulnerable_timer := 0.0
var ultimate_cooldown := 0.0
var facing := Vector3.FORWARD
var joystick_vector := Vector2.ZERO
var _hit_ids: Dictionary = {}
var _is_dead := false
var _locomotion_fragment := ""

const COMBO_WINDOW := 1.6
const COMBO_DAMAGE := [1.0, 1.12, 1.28, 1.5, 2.15]
const DODGE_DURATION := 0.34
const DODGE_SPEED := 12.0
const JUMP_GRAVITY := 22.0
const ATTACK_ANIMATION_SPEED := 4.0
const DODGE_ANIMATION_SPEED := 3.0
const HIT_ANIMATION_SPEED := 2.2
const SKILL_ANIMATION_SPEED := 2.4
const ULTIMATE_LEVELS := [1, 10, 20, 30]
const ULTIMATE_NAMES := ["السهم الخارق", "وابل الصواعق", "قنّاص الظلال", "عاصفة السهام"]

func _ready() -> void:
	_setup_input_actions()
	add_to_group("ranger_player")
	health = max_health
	_apply_ranger_material_palette()
	_fit_model_to_height()
	_configure_ranger_animations()
	_update_locomotion_animation(0.0, true)
	_log_ranger_model_diagnostics()
	health_changed.emit(health, max_health)
	combo_changed.emit(combo_step)
	_emit_progression()

const MODEL_TARGET_HEIGHT := 1.72

func _fit_model_to_height() -> void:
	# Reset first so fitting is idempotent and never compounds an earlier scale
	# or vertical offset when a preview/test scene reinitializes the Ranger.
	model.position = Vector3.ZERO
	model.scale = Vector3.ONE
	model.force_update_transform()
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var combined_bounds := AABB()
	var has_bounds := false
	for node in meshes:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		mesh_instance.force_update_transform()
		var relative_transform := _get_transform_relative_to_model(mesh_instance)
		var mesh_bounds := mesh_instance.get_aabb() * relative_transform
		if not has_bounds:
			combined_bounds = mesh_bounds
			has_bounds = true
		else:
			combined_bounds = combined_bounds.merge(mesh_bounds)
	if not has_bounds or combined_bounds.size.y <= 0.001:
		push_warning("MATAR: Ranger model bounds unavailable; keeping imported scale.")
		return
	var scale_factor := MODEL_TARGET_HEIGHT / combined_bounds.size.y
	model.scale = Vector3.ONE * scale_factor
	model.position.y = -combined_bounds.position.y * scale_factor
	model.force_update_transform()
	print("MATAR_MODEL_FIT: source_bounds=", combined_bounds, " scale=", scale_factor, " target_height=", MODEL_TARGET_HEIGHT, " fitted_position=", model.position)

func _get_transform_relative_to_model(node: Node3D) -> Transform3D:
	var relative_transform := node.transform
	var parent := node.get_parent()
	while parent != null and parent != model:
		if parent is Node3D:
			relative_transform = (parent as Node3D).transform * relative_transform
		parent = parent.get_parent()
	return relative_transform

func _apply_ranger_material_palette() -> void:
	# The Blender source uses Shader-to-RGB toon nodes. Those nodes are not
	# portable through glTF on every renderer, so the imported materials can
	# arrive nearly black. Rebuild them as explicit mobile-friendly PBR colors
	# from the authored material names and Ranger part names.
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var part_name := mesh_instance.name.to_lower()
		var glow_part := _is_ranger_glow_part(part_name)
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index)
			var source_name := source_material.resource_name.to_lower() if source_material != null else ""
			var tint := _ranger_source_material_color(source_name, part_name)
			var material := StandardMaterial3D.new()
			material.albedo_color = tint
			material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			material.roughness = 0.76
			material.metallic = 0.0
			if source_name.contains("metal plate") or source_name.contains("metal edge") or source_name.contains("brass accent") or _is_ranger_metal_part(part_name):
				# Layered bronze armour should catch a controlled highlight without
				# looking like polished plastic on the Mobile renderer.
				material.metallic = 0.56
				material.roughness = 0.34
				material.clearcoat_enabled = true
				material.clearcoat = 0.18
				material.clearcoat_roughness = 0.32
			elif part_name.contains("eye"):
				# Keep the blue irises glossy and readable at the gameplay camera distance.
				material.roughness = 0.22
				material.metallic = 0.04
				material.specular = 0.72
			elif part_name.contains("face") or part_name.contains("hair"):
				material.roughness = 0.52
				material.specular = 0.42
				material.clearcoat_enabled = true
				material.clearcoat = 0.08
				material.clearcoat_roughness = 0.46
			elif part_name.contains("leather") or part_name.contains("boot") or part_name.contains("bracer"):
				material.roughness = 0.84
				material.specular = 0.24
			if source_name.contains("energy") or source_name.contains("eye sparkle") or glow_part:
				material.emission_enabled = true
				material.emission = tint
				material.emission_energy_multiplier = 1.35 if source_name.contains("energy") or glow_part else 0.55
			if source_material is BaseMaterial3D:
				var source_base := source_material as BaseMaterial3D
				# Preserve the original GLB image maps while replacing only its
				# unsupported toon shading/color treatment for the Mobile renderer.
				material.albedo_texture = source_base.albedo_texture
				material.normal_enabled = source_base.normal_enabled
				material.normal_texture = source_base.normal_texture
				material.roughness_texture = source_base.roughness_texture
			mesh_instance.set_surface_override_material(surface_index, material)

func _ranger_source_material_color(source_name: String, part_name: String) -> Color:
	if source_name.contains("cloth primary"):
		return Color(0.20, 0.50, 0.23)
	if source_name.contains("cloth lit"):
		return Color(0.39, 0.68, 0.25)
	if source_name.contains("cloth deep"):
		return Color(0.075, 0.27, 0.12)
	if source_name.contains("cloth accent"):
		return Color(0.58, 0.83, 0.25)
	if source_name.contains("cloth trousers"):
		return Color(0.25, 0.32, 0.15)
	if source_name.contains("boot leather"):
		return Color(0.39, 0.22, 0.12)
	if source_name.contains("leather gear"):
		return Color(0.47, 0.29, 0.17)
	if source_name.contains("leather dark"):
		return Color(0.20, 0.105, 0.065)
	if source_name.contains("metal plate"):
		return Color(0.57, 0.34, 0.17)
	if source_name.contains("metal edge"):
		return Color(0.83, 0.66, 0.34)
	if source_name.contains("brass accent"):
		return Color(0.86, 0.62, 0.20)
	if source_name.contains("warm skin"):
		return Color(0.90, 0.62, 0.43)
	if source_name.contains("skin shadow"):
		return Color(0.63, 0.34, 0.22)
	if source_name.contains("hair roots"):
		return Color(0.20, 0.085, 0.035)
	if source_name.contains("hair body"):
		return Color(0.40, 0.19, 0.085)
	if source_name.contains("hair tips") or source_name.contains("hair highlight"):
		return Color(0.62, 0.34, 0.13)
	if source_name.contains("iris glow"):
		return Color(0.36, 0.72, 1.0)
	if source_name.contains("iris") and not source_name.contains("rim"):
		return Color(0.10, 0.52, 0.92)
	if source_name.contains("pupil") or source_name.contains("iris rim"):
		return Color(0.035, 0.12, 0.24)
	if source_name.contains("eye white") or source_name.contains("eye sparkle"):
		return Color(0.96, 0.98, 1.0)
	if source_name.contains("energy core"):
		return Color(0.72, 1.0, 0.30)
	if source_name.contains("energy streak") or source_name.contains("energy glow") or source_name.contains("energy string"):
		return Color(0.28, 0.92, 0.20)
	return _ranger_part_color(part_name)

func _ranger_part_color(part_name: String) -> Color:
	if part_name.contains("eye_iris_glow"):
		return Color(0.40, 0.76, 1.0)
	if part_name.contains("eye_iris"):
		return Color(0.10, 0.52, 0.92)
	if part_name.contains("eye_pupil"):
		return Color(0.025, 0.07, 0.14)
	if part_name.contains("eye_white") or part_name.contains("eye_glint"):
		return Color(0.96, 0.98, 1.0)
	if part_name.contains("face") or part_name.contains("ear") or part_name.contains("nose"):
		return Color(0.90, 0.62, 0.43)
	if part_name.contains("mouth") or part_name.contains("lash") or part_name.contains("outline") or part_name.contains("brow"):
		return Color(0.12, 0.045, 0.025)
	if part_name.contains("hair"):
		return Color(0.40, 0.19, 0.085)
	if part_name.contains("cloak") or part_name.contains("hood") or part_name.contains("cape") or part_name.contains("tabard") or part_name.contains("mantle") or part_name.contains("sleeve") or part_name.contains("forearm_cloth") or part_name.contains("torso_upper") or part_name == "collar":
		return Color(0.20, 0.50, 0.23)
	if part_name.contains("bow_frame") or part_name.contains("bow_blade"):
		return Color(0.78, 0.52, 0.20)
	if part_name.contains("bow_limb") or part_name.contains("bow_glow") or part_name.contains("bow_gem") or part_name.contains("aura") or part_name.contains("release") or part_name.contains("draw_glow") or part_name.contains("draw_spark") or part_name.contains("string_drawn") or part_name.contains("nocked_arrow") or part_name.contains("arrow_head"):
		return Color(0.34, 0.96, 0.22)
	if part_name.contains("bow_grip"):
		return Color(0.28, 0.15, 0.08)
	if part_name.contains("bow"):
		return Color(0.20, 0.42, 0.18)
	if part_name.contains("gold") or part_name.contains("gem") or part_name.contains("rim") or part_name.contains("buckle") or part_name.contains("stud") or part_name.contains("clasp"):
		return Color(0.86, 0.62, 0.20)
	if part_name.contains("plate") or part_name.contains("pauldron") or part_name.contains("shin") or part_name.contains("knee") or part_name.contains("hip"):
		return Color(0.62, 0.38, 0.19)
	if part_name.contains("bracer") or part_name.contains("arrow") or part_name.contains("fletch") or part_name.contains("quiver") or part_name.contains("boot") or part_name.contains("glove") or part_name.contains("belt") or part_name.contains("baldric") or part_name.contains("strap") or part_name.contains("sole") or part_name.contains("pelvis") or part_name.contains("thigh") or part_name.contains("torso_lower"):
		return Color(0.39, 0.23, 0.13)
	if part_name.contains("string"):
		return Color(0.62, 0.90, 0.42)
	return Color(0.48, 0.38, 0.25)

func _is_ranger_glow_part(part_name: String) -> bool:
	return part_name.contains("aura") or part_name.contains("release") or part_name.contains("draw_glow") or part_name.contains("draw_spark") or part_name.contains("bow_glow") or part_name.contains("eye_iris_glow") or part_name.contains("string_drawn") or part_name.contains("nocked_arrow") or part_name.contains("arrow_head")

func _is_ranger_metal_part(part_name: String) -> bool:
	return part_name.contains("plate") or part_name.contains("pauldron") or part_name.contains("shin") or part_name.contains("knee") or part_name.contains("hip") or part_name.contains("rim") or part_name.contains("gold") or part_name.contains("gem") or part_name.contains("buckle")

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	combo_timer = maxf(0.0, combo_timer - delta)
	attack_lock = maxf(0.0, attack_lock - delta)
	dodge_timer = maxf(0.0, dodge_timer - delta)
	invulnerable_timer = maxf(0.0, invulnerable_timer - delta)
	var previous_cooldown_second := ceili(ultimate_cooldown)
	ultimate_cooldown = maxf(0.0, ultimate_cooldown - delta)
	if ceili(ultimate_cooldown) != previous_cooldown_second:
		ultimate_cooldown_changed.emit(ultimate_cooldown)
	if combo_timer <= 0.0 and combo_step != 0:
		combo_step = 0
		combo_changed.emit(combo_step)

	var input_vector := _get_move_input()
	var move_strength := minf(input_vector.length(), 1.0)
	# Interpret the stick in camera space so screen-up always moves away
	# from the camera, regardless of camera pitch or a future arena yaw change.
	var move_direction := Vector3(input_vector.x, 0.0, -input_vector.y)
	var gameplay_camera := get_viewport().get_camera_3d()
	if gameplay_camera != null:
		var camera_right := gameplay_camera.global_transform.basis.x
		camera_right.y = 0.0
		camera_right = camera_right.normalized()
		var camera_forward := -gameplay_camera.global_transform.basis.z
		camera_forward.y = 0.0
		camera_forward = camera_forward.normalized()
		move_direction = camera_right * input_vector.x + camera_forward * -input_vector.y
	if move_strength > 0.01:
		move_direction = move_direction.normalized()
		# Keep the target-facing pose during bow attacks, hits and dodge actions.
		# Movement still follows the stick, but locomotion must not turn the bow
		# away from the enemy halfway through its authored attack animation.
		if attack_lock <= 0.0 and dodge_timer <= 0.0:
			facing = move_direction
			rotation.y = atan2(-facing.x, -facing.z)

	if dodge_timer > 0.0:
		velocity.x = facing.x * DODGE_SPEED
		velocity.z = facing.z * DODGE_SPEED
	else:
		# Preserve analogue stick magnitude: a slight thumb movement is a walk,
		# a full deflection is a run. Do not normalize away the player's input.
		var desired := move_direction * move_speed * move_strength
		velocity.x = move_toward(velocity.x, desired.x, acceleration * delta)
		velocity.z = move_toward(velocity.z, desired.z, acceleration * delta)
		if attack_lock <= 0.0:
			_update_locomotion_animation(move_strength)
	if not is_on_floor():
		velocity.y -= JUMP_GRAVITY * delta
	else:
		velocity.y = 0.0
	move_and_slide()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ranger_jump"):
		perform_jump()
	elif event.is_action_pressed("ranger_attack"):
		perform_attack()
	elif event.is_action_pressed("ranger_dodge"):
		perform_dodge()
	elif event.is_action_pressed("ranger_ultimate"):
		cast_ultimate(0)

func perform_jump() -> void:
	if _is_dead or not is_on_floor():
		return
	velocity.y = jump_velocity
	print("MATAR_MOVEMENT: ranger_jump")

func set_joystick(value: Vector2) -> void:
	joystick_vector = value.limit_length(1.0)

func perform_attack() -> void:
	if _is_dead or attack_lock > 0.0:
		return
	# Turn the Ranger into the target before the authored bow-draw animation
	# begins. This keeps the body, bow, and projectile aim visually aligned.
	var attack_target := _find_nearest_enemy(18.0)
	if attack_target != null:
		_face_toward(attack_target.global_position)
	if combo_timer <= 0.0:
		combo_step = 0
	combo_step = mini(combo_step + 1, 5)
	combo_timer = COMBO_WINDOW
	var attack_playback_duration := _animation_duration("attack") / ATTACK_ANIMATION_SPEED
	attack_lock = maxf(0.30, attack_playback_duration * 0.88)
	combo_changed.emit(combo_step)
	_play_animation("attack", true, ATTACK_ANIMATION_SPEED)
	var multiplier: float = COMBO_DAMAGE[combo_step - 1]
	var damage := attack_damage * multiplier
	# The projectile is released part-way through the bow-draw animation,
	# rather than appearing at the instant the button is tapped.
	var release_delay := clampf(attack_playback_duration * 0.52, 0.10, 0.28)
	get_tree().create_timer(release_delay).timeout.connect(_fire_combo_arrow.bind(damage), CONNECT_ONE_SHOT)
	print("MATAR_COMBAT: ranger_combo_hit=", combo_step, " damage=", damage)

func _get_bow_release_origin() -> Vector3:
	# The production Ranger rig has a dedicated animated bow control bone.
	# Spawn shots from that world-space bone so arrows visibly leave the bow,
	# not the centre of the character's chest.
	var skeleton := _find_skeleton(model)
	if skeleton != null:
		# Prefer a dedicated bow control if a future approved rig adds one.
		# The original 27.97 MB Ranger rig has no bow bone; its bow grip is
		# attached to the right hand, so launch from that animated hand pose.
		for bone_name in ["bow", "bow_control", "hand_R", "hand_r", "RightHand"]:
			var bone_index := skeleton.find_bone(bone_name)
			if bone_index >= 0:
				var bone_world_transform := skeleton.global_transform * skeleton.get_bone_global_pose(bone_index)
				return bone_world_transform.origin + facing * 0.20 + Vector3.UP * 0.06
	return global_position + Vector3.UP * 1.05 + facing * 0.35

func _fire_combo_arrow(damage: float) -> void:
	if not is_inside_tree() or _is_dead:
		return
	var origin := _get_bow_release_origin()
	var target := _find_nearest_enemy(18.0)
	var aim_direction := facing
	if target != null:
		aim_direction = (target.global_position + Vector3.UP * 0.9 - origin).normalized()
	var arrow := ARROW_SCENE.instantiate() as Area3D
	get_tree().current_scene.add_child(arrow)
	arrow.global_position = origin + aim_direction * 0.55
	arrow.call("launch", aim_direction, damage, self)

func perform_dodge() -> void:
	if _is_dead or dodge_timer > 0.0 or attack_lock > 0.18:
		return
	var dodge_playback := maxf(DODGE_DURATION, _animation_duration("dodge") / DODGE_ANIMATION_SPEED * 0.88)
	dodge_timer = dodge_playback
	attack_lock = dodge_playback
	invulnerable_timer = dodge_playback
	_play_animation("dodge", true, DODGE_ANIMATION_SPEED)

func cast_ultimate(slot: int) -> void:
	if _is_dead or ultimate_cooldown > 0.0:
		return
	var unlocked := get_unlocked_ultimates()
	if slot < 0 or slot >= unlocked.size():
		return
	# Face the first valid target before the skill animation starts. The facing
	# lock in _physics_process then keeps the Ranger, bow and skill VFX aligned.
	var skill_target := _find_nearest_enemy(45.0)
	if skill_target != null:
		_face_toward(skill_target.global_position)
	ultimate_cooldown = 8.0
	ultimate_cooldown_changed.emit(ultimate_cooldown)
	attack_lock = maxf(0.72, _animation_duration("skill") / SKILL_ANIMATION_SPEED * 0.84)
	_play_animation("skill", true, SKILL_ANIMATION_SPEED)
	var origin := _get_bow_release_origin()
	var enemies := get_tree().get_nodes_in_group("enemies")
	match slot:
		0:
			# Ultimate 1: a high-damage piercing shot at the nearest enemy.
			var primary_target := _find_nearest_enemy(42.0)
			var aim := facing
			if primary_target != null:
				aim = (primary_target.global_position + Vector3.UP - origin).normalized()
			var arrow := ARROW_SCENE.instantiate() as Area3D
			get_tree().current_scene.add_child(arrow)
			arrow.global_position = origin + aim * 0.65
			arrow.call("launch", aim, attack_damage * 4.0, self)
			_spawn_ultimate_effect(1.7, Color(0.15, 0.78, 1.0))
		1:
			# Ultimate 2: lightning jumps from one nearby target to the next.
			var remaining_targets: Array = enemies.duplicate()
			var chain_origin := origin
			for jump in range(5):
				var nearest_index := -1
				var nearest_distance := 14.0 if jump == 0 else 8.0
				for index in range(remaining_targets.size()):
					var candidate := remaining_targets[index] as Node3D
					if candidate == null:
						continue
					var candidate_point := candidate.global_position + Vector3.UP * 0.9
					var candidate_distance := chain_origin.distance_to(candidate_point)
					if candidate_distance < nearest_distance:
						nearest_distance = candidate_distance
						nearest_index = index
				if nearest_index < 0:
					break
				var chained_enemy := remaining_targets[nearest_index] as Node3D
				remaining_targets.remove_at(nearest_index)
				var chain_point := chained_enemy.global_position + Vector3.UP * 0.9
				_spawn_ultimate_beam(chain_origin, chain_point, Color(0.25, 0.78, 1.0), 0.12)
				if chained_enemy.has_method("take_damage"):
					chained_enemy.take_damage(attack_damage * 2.2)
					grant_experience(5)
				chain_origin = chain_point
			_spawn_ultimate_effect(8.0, Color(0.25, 0.78, 1.0))
		2:
			# Ultimate 3: shadow execution focuses the closest target at long range.
			var target := _find_nearest_enemy(45.0)
			if target != null:
				var target_point: Vector3 = target.global_position + Vector3.UP * 0.9
				_spawn_ultimate_beam(origin, target_point, Color(0.55, 0.22, 0.92), 0.2)
				if target.has_method("take_damage"):
					target.take_damage(attack_damage * 6.5)
					grant_experience(10)
			_spawn_ultimate_effect(3.0, Color(0.55, 0.22, 0.92))
		3:
			# Ultimate 4: arrows visibly rain down around every enemy in range.
			for enemy in enemies:
				if enemy is Node3D and global_position.distance_to(enemy.global_position) <= 15.0:
					if enemy.has_method("take_damage"):
						enemy.take_damage(attack_damage * 9.0)
						grant_experience(8)
					for rain_arrow in range(3):
						var spread := Vector3(randf_range(-0.7, 0.7), 0.0, randf_range(-0.7, 0.7))
						var rain_direction := Vector3(randf_range(-0.06, 0.06), -1.0, randf_range(-0.06, 0.06)).normalized()
						var arrow := ARROW_SCENE.instantiate() as Area3D
						get_tree().current_scene.add_child(arrow)
						arrow.global_position = enemy.global_position + Vector3.UP * 5.0 + spread
						arrow.call("launch", rain_direction, 0.0, self, false)
			_spawn_ultimate_effect(10.0, Color(0.2, 0.85, 1.0))
	print("MATAR_ULTIMATE: ", ULTIMATE_NAMES[slot])

func _spawn_ultimate_beam(from: Vector3, to: Vector3, tint: Color, width: float) -> void:
	var beam := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, width, maxf(0.1, from.distance_to(to)))
	beam.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = tint
	beam.material_override = material
	get_tree().current_scene.add_child(beam)
	beam.global_position = (from + to) * 0.5
	beam.look_at(to, Vector3.UP)
	var tween := create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, 0.24)
	tween.tween_callback(beam.queue_free)


func receive_damage(amount: float) -> void:
	if _is_dead or invulnerable_timer > 0.0:
		return
	health = maxf(0.0, health - amount)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		_is_dead = true
		_play_animation("death")
		print("MATAR_GAME: ranger_defeated")
	else:
		attack_lock = maxf(0.28, _animation_duration("hit") / HIT_ANIMATION_SPEED * 0.84)
		_play_animation("hit", true, HIT_ANIMATION_SPEED)

func get_unlocked_ultimates() -> Array[int]:
	var result: Array[int] = []
	for i in range(ULTIMATE_LEVELS.size()):
		if hero_level >= ULTIMATE_LEVELS[i]:
			result.append(i)
	return result

func grant_experience(amount: int) -> void:
	_gain_experience(amount)

func _gain_experience(amount: int) -> void:
	experience += amount
	var needed := hero_level * 100
	while experience >= needed and hero_level < 40:
		experience -= needed
		hero_level += 1
		needed = hero_level * 100
		level_changed.emit(hero_level, experience)
	_emit_progression()

func _emit_progression() -> void:
	ultimate_changed.emit(get_unlocked_ultimates(), -1)
	ultimate_cooldown_changed.emit(ultimate_cooldown)
	level_changed.emit(hero_level, experience)

func _setup_input_actions() -> void:
	_add_key_action("move_left", [KEY_A, KEY_LEFT])
	_add_key_action("move_right", [KEY_D, KEY_RIGHT])
	_add_key_action("move_up", [KEY_W, KEY_UP])
	_add_key_action("move_down", [KEY_S, KEY_DOWN])
	_add_key_action("ranger_dodge", [KEY_SPACE])
	_add_key_action("ranger_jump", [KEY_SHIFT, KEY_J])
	_add_key_action("ranger_ultimate", [KEY_Q])
	if not InputMap.has_action("ranger_attack"):
		InputMap.add_action("ranger_attack")
		var mouse_event := InputEventMouseButton.new()
		mouse_event.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("ranger_attack", mouse_event)

func _add_key_action(action_name: String, keys: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action_name, event)

func _find_nearest_enemy(max_distance: float) -> Node3D:
	var nearest: Node3D
	var nearest_distance := max_distance
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node3D:
			var distance := global_position.distance_to(enemy.global_position)
			if distance < nearest_distance:
				nearest = enemy
				nearest_distance = distance
	return nearest

func _face_toward(world_position: Vector3) -> void:
	var direction := world_position - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	facing = direction.normalized()
	rotation.y = atan2(-facing.x, -facing.z)

func _get_move_input() -> Vector2:
	var keyboard := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var selected := keyboard if keyboard.length_squared() > 0.01 else joystick_vector
	return selected.limit_length(1.0) if selected.length() >= 0.12 else Vector2.ZERO

func _configure_ranger_animations() -> void:
	if animation_player == null:
		return
	# The imported GLB marks its root bone for motion extraction. Disable it:
	# CharacterBody3D already owns movement, and extracted motion drifts the
	# complete skinned model away from its collision body during clip changes.
	animation_player.root_motion_track = NodePath()
	print("MATAR_RANGER_ROOT_MOTION: extraction disabled")
	for animation_name in animation_player.get_animation_list():
		var clip := animation_player.get_animation(String(animation_name))
		var clip_name := String(animation_name).to_lower()
		# CharacterBody3D owns all world movement. The source GLB root-bone
		# tracks contain accumulated translation that moves the complete skinned
		# model below the floor when clips are sampled or switched. Remove only
		# those root tracks; keep every authored limb, face, cloak, bow and
		# equipment track intact.
		for track_index in range(clip.get_track_count() - 1, -1, -1):
			var track_path := String(clip.track_get_path(track_index)).to_lower()
			if track_path.ends_with(":root"):
				print("MATAR_RANGER_ROOT_MOTION: removed drifting root-bone track from ", clip_name,
					" type=", clip.track_get_type(track_index))
				clip.remove_track(track_index)
		if clip_name.contains("idle") or clip_name.contains("walk") or clip_name.contains("run"):
			clip.loop_mode = Animation.LOOP_LINEAR
		else:
			clip.loop_mode = Animation.LOOP_NONE

func _update_locomotion_animation(input_strength: float, force_restart: bool = false) -> void:
	var next_fragment := "idle"
	if input_strength > 0.08:
		# Blend between the dedicated walk and run clips using real stick input.
		next_fragment = "walk" if input_strength < 0.72 else "run"
	var current_matches := animation_player != null and animation_player.current_animation.to_lower().contains(next_fragment)
	var playback_stopped := animation_player == null or not animation_player.is_playing()
	if next_fragment != _locomotion_fragment or force_restart or playback_stopped or not current_matches:
		_locomotion_fragment = next_fragment
		var locomotion_speed := 1.0
		if next_fragment == "walk":
			locomotion_speed = 2.1
		elif next_fragment == "run":
			locomotion_speed = 3.2
		_play_animation(next_fragment, force_restart, locomotion_speed)

func _log_ranger_model_diagnostics() -> void:
	var skeleton := _find_skeleton(model)
	var mesh_nodes := model.find_children("*", "MeshInstance3D", true, false)
	var animation_names: Array[String] = []
	var bone_names: Array[String] = []
	if skeleton != null:
		for bone_index in range(skeleton.get_bone_count()):
			bone_names.append(skeleton.get_bone_name(bone_index))
	if animation_player != null:
		for animation_name in animation_player.get_animation_list():
			animation_names.append(String(animation_name))
	print("MATAR_RANGER_RUNTIME: skeleton_bones=", skeleton.get_bone_count() if skeleton != null else 0,
		" mesh_parts=", mesh_nodes.size(), " bones=", bone_names, " animations=", animation_names)
	if skeleton == null:
		push_warning("MATAR_RANGER_RUNTIME: Ranger GLB has no Skeleton3D")
	if animation_player == null:
		push_warning("MATAR_RANGER_RUNTIME: Ranger GLB has no AnimationPlayer")

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _animation_duration(fragment: String) -> float:
	if animation_player == null:
		return 0.0
	for animation_name in animation_player.get_animation_list():
		if String(animation_name).to_lower().contains(fragment):
			return animation_player.get_animation(String(animation_name)).length
	return 0.0

func _play_animation(fragment: String, force_restart: bool = false, playback_speed: float = 1.0) -> void:
	if animation_player == null:
		return
	if fragment != "idle" and fragment != "walk" and fragment != "run":
		# An action temporarily overrides locomotion. Clear the cached locomotion
		# state so the correct walk/run/idle clip is restored after recovery.
		_locomotion_fragment = ""
	var names := animation_player.get_animation_list()
	for animation_name in names:
		if String(animation_name).to_lower().contains(fragment):
			if force_restart or animation_player.current_animation != String(animation_name) or not animation_player.is_playing():
				animation_player.play(String(animation_name), 0.08, playback_speed)
			return

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null

func _spawn_ultimate_effect(radius: float, tint: Color) -> void:
	var ring := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.08
	ring.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(tint.r, tint.g, tint.b, 0.42)
	material.emission_enabled = true
	material.emission = tint
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = material
	get_tree().current_scene.add_child(ring)
	ring.global_position = global_position + Vector3.UP * 0.08
	var tween := create_tween()
	tween.tween_property(ring, "scale", Vector3(1.35, 1.0, 1.35), 0.35)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, 0.35)
	tween.tween_callback(ring.queue_free)
