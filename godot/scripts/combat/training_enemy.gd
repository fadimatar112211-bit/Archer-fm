extends CharacterBody3D

@export var max_health: float = 120.0
@export var move_speed: float = 2.0
var health: float
var target: Node3D
var attack_cooldown := 0.0
var attack_windup := -1.0
var _attack_telegraph: MeshInstance3D
var _visual_root: Node3D
var _base_tint := Color(0.58, 0.19, 0.17, 1.0)
var _arm_limbs: Array[Node3D] = []
var _leg_limbs: Array[Node3D] = []

func _ready() -> void:
	health = max_health
	add_to_group("enemies")
	var hp_text := Label3D.new()
	hp_text.name = "HealthLabel"
	hp_text.position = Vector3(0, 2.0, 0)
	hp_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp_text.font_size = 32
	hp_text.outline_size = 8
	hp_text.text = str(roundi(health))
	add_child(hp_text)
	_visual_root = get_node_or_null("Visual") as Node3D
	# Cache this enemy's limbs once; avoid scanning global scene groups every physics tick.
	for limb in get_tree().get_nodes_in_group("enemy_arms"):
		if limb is Node3D and is_ancestor_of(limb):
			_arm_limbs.append(limb as Node3D)
	for limb in get_tree().get_nodes_in_group("enemy_legs"):
		if limb is Node3D and is_ancestor_of(limb):
			_leg_limbs.append(limb as Node3D)
	_attack_telegraph = MeshInstance3D.new()
	_attack_telegraph.name = "AttackTelegraph"
	var telegraph_mesh := TorusMesh.new()
	telegraph_mesh.inner_radius = 0.62
	telegraph_mesh.outer_radius = 0.78
	_attack_telegraph.mesh = telegraph_mesh
	_attack_telegraph.rotation_degrees.x = 90.0
	_attack_telegraph.position.y = 0.055
	var telegraph_material := StandardMaterial3D.new()
	telegraph_material.albedo_color = Color(1.0, 0.28, 0.08, 0.75)
	telegraph_material.emission_enabled = true
	telegraph_material.emission = Color(1.0, 0.12, 0.025)
	telegraph_material.emission_energy_multiplier = 1.4
	telegraph_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_attack_telegraph.material_override = telegraph_material
	_attack_telegraph.visible = false
	add_child(_attack_telegraph)

func _physics_process(delta: float) -> void:
	if health <= 0.0:
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	var moving := velocity.length_squared() > 0.08
	var attacking := attack_windup >= 0.0
	var phase := Time.get_ticks_msec() * (0.014 if moving else 0.006)
	if _visual_root != null:
		_visual_root.position.y = 0.85 + sin(phase * 1.7) * (0.045 if moving else 0.012)
		_visual_root.rotation.z = sin(phase) * (0.055 if moving else 0.012)
	# Lightweight procedural locomotion while the temporary monster rig is replaced.
	for limb in _arm_limbs:
		if not is_instance_valid(limb):
			continue
		var side := float(limb.get_meta("swing_side", 1.0))
		var base_angle := float(limb.get_meta("base_angle", 0.0))
		var swing := sin(phase + side * PI) * (0.48 if moving else 0.055)
		if attacking:
			swing += -0.72 if side < 0.0 else 0.34
		limb.rotation.z = base_angle + swing
	for limb in _leg_limbs:
		if not is_instance_valid(limb):
			continue
		var side := float(limb.get_meta("swing_side", 1.0))
		var base_angle := float(limb.get_meta("base_angle", 0.0))
		limb.rotation.x = base_angle + sin(phase + side * PI) * (0.38 if moving else 0.025)
	if is_instance_valid(target):
		var offset := target.global_position - global_position
		offset.y = 0.0
		if offset.length() > 2.0:
			velocity = offset.normalized() * move_speed
			attack_windup = -1.0
			_attack_telegraph.visible = false
			look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)
		else:
			velocity = Vector3.ZERO
			if attack_cooldown <= 0.0 and target.has_method("receive_damage"):
				if attack_windup < 0.0:
					attack_windup = 0.38
					_attack_telegraph.visible = true
				attack_windup -= delta
				var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.025) * 0.12
				_attack_telegraph.scale = Vector3.ONE * pulse
				if attack_windup <= 0.0:
					_spawn_attack_slash()
					target.receive_damage(5.0)
					attack_cooldown = 1.4
					attack_windup = -1.0
					_attack_telegraph.visible = false
	else:
		velocity = Vector3.ZERO
		attack_windup = -1.0
		_attack_telegraph.visible = false
	move_and_slide()

func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	var hp_text := get_node_or_null("HealthLabel") as Label3D
	if hp_text != null:
		hp_text.text = str(roundi(health))
	print("MATAR_COMBAT: enemy_hp=", health)
	_spawn_damage_number(amount)
	var visual := get_node_or_null("Visual") as MeshInstance3D
	if visual != null and visual.material_override is StandardMaterial3D:
		var material := visual.material_override as StandardMaterial3D
		material.albedo_color = Color(1.0, 0.55, 0.42, 1.0)
		var flash := create_tween()
		flash.tween_property(material, "albedo_color", _base_tint, 0.18)
	if health <= 0.0:
		_die()


func _spawn_attack_slash() -> void:
	if not is_instance_valid(target):
		return
	var slash := MeshInstance3D.new()
	slash.name = "EnemyAttackSlash"
	var slash_mesh := BoxMesh.new()
	slash_mesh.size = Vector3(1.8, 0.055, 0.16)
	slash.mesh = slash_mesh
	var slash_material := StandardMaterial3D.new()
	slash_material.albedo_color = Color(1.0, 0.34, 0.08, 0.9)
	slash_material.emission_enabled = true
	slash_material.emission = Color(1.0, 0.12, 0.025)
	slash_material.emission_energy_multiplier = 2.4
	slash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	slash.material_override = slash_material
	slash.add_to_group("enemy_attack_vfx")
	get_tree().current_scene.add_child(slash)
	slash.global_position = global_position + Vector3.UP * 1.05
	slash.look_at(Vector3(target.global_position.x, slash.global_position.y, target.global_position.z), Vector3.UP)
	slash.rotate_object_local(Vector3.FORWARD, deg_to_rad(-28.0))
	slash.scale = Vector3(0.25, 1.0, 1.0)
	var tween := create_tween()
	tween.tween_property(slash, "scale", Vector3(1.0, 1.0, 1.0), 0.09)
	tween.parallel().tween_property(slash_material, "albedo_color:a", 0.0, 0.22)
	tween.tween_callback(slash.queue_free)

func _spawn_damage_number(amount: float) -> void:
	var number := Label3D.new()
	number.text = "-%d" % roundi(amount)
	number.font_size = 40
	number.outline_size = 10
	number.modulate = Color(1.0, 0.72, 0.32, 1.0)
	number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	number.position = Vector3(randf_range(-0.25, 0.25), 2.35, 0)
	add_child(number)
	var tween := create_tween()
	tween.tween_property(number, "position:y", 3.25, 0.55)
	tween.parallel().tween_property(number, "modulate:a", 0.0, 0.55)
	tween.tween_callback(number.queue_free)

func _die() -> void:
	var burst := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.35
	sphere.height = 0.7
	burst.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.35, 0.16, 0.8)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.22, 0.08, 1.0)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	burst.material_override = material
	get_tree().current_scene.add_child(burst)
	burst.global_position = global_position + Vector3.UP * 0.85
	var tween := create_tween()
	tween.tween_property(burst, "scale", Vector3.ONE * 2.2, 0.28)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, 0.28)
	tween.tween_callback(burst.queue_free)
	queue_free()

func set_target(value: Node3D) -> void:
	target = value
