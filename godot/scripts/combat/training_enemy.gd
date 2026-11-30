extends CharacterBody3D

const MONSTER_CONFIG := {
	"bog-monster": {
		"path": "res://assets/monsters/bog-monster.glb",
		"height": 1.51,
		"speed": 2.0,
		"health": 120.0,
		"attack_impact": 0.62,
		"engage_offset": Vector3(-2.05, 0.0, 1.85)
	},
	"werewolf": {
		"path": "res://assets/monsters/werewolf.glb",
		"height": 1.4,
		"speed": 3.6,
		"health": 90.0,
		"attack_impact": 0.62,
		"engage_offset": Vector3(2.05, 0.0, 1.85)
	},
	"stone-golem": {
		"path": "res://assets/monsters/stone-golem.glb",
		"height": 1.9,
		"speed": 1.35,
		"health": 220.0,
		"attack_impact": 0.78,
		"engage_offset": Vector3(-2.05, 0.0, -1.85)
	},
	"blind-stalker": {
		"path": "res://assets/monsters/blind-stalker.glb",
		"height": 1.3,
		"speed": 4.0,
		"health": 85.0,
		"attack_impact": 0.64,
		"engage_offset": Vector3(2.05, 0.0, -1.85)
	}
}

@export var monster_id: String = "bog-monster"
@export var max_health: float = 120.0
@export var move_speed: float = 2.0

var health: float
var target: Node3D
var attack_cooldown := 0.0
var attack_windup := -1.0
var _attack_impact_time := 0.62
var _engage_offset := Vector3.ZERO
var _model_height := 1.5
var _attack_telegraph: MeshInstance3D
var monster_model: Node3D
var monster_animation_player: AnimationPlayer
var _last_model_animation := ""
var _hit_reaction_timer := 0.0

func _ready() -> void:
	var config: Dictionary = MONSTER_CONFIG.get(monster_id, MONSTER_CONFIG["bog-monster"])
	max_health = float(config["health"])
	move_speed = float(config["speed"])
	_model_height = float(config["height"])
	_attack_impact_time = float(config["attack_impact"])
	_engage_offset = config["engage_offset"]
	health = max_health
	add_to_group("enemies")
	_load_monster_model(String(config["path"]))
	_create_health_label()
	_create_attack_telegraph()

func _load_monster_model(resource_path: String) -> void:
	var packed := load(resource_path) as PackedScene
	if packed == null:
		push_error("MATAR_MONSTER: failed to load " + resource_path)
		return
	monster_model = packed.instantiate() as Node3D
	if monster_model == null:
		push_error("MATAR_MONSTER: imported GLB root is not Node3D: " + resource_path)
		return
	monster_model.name = "MonsterModel"
	# The source models face +Z; the gameplay character faces -Z by default.
	monster_model.rotation.y = PI
	add_child(monster_model)
	_fit_monster_model()
	monster_animation_player = _find_animation_player(monster_model)
	if monster_animation_player == null:
		push_error("MATAR_MONSTER: AnimationPlayer missing in " + monster_id)
	else:
		_play_model_animation("Idle")

func _fit_monster_model() -> void:
	var meshes := monster_model.find_children("*", "MeshInstance3D", true, false)
	var combined_bounds := AABB()
	var has_bounds := false
	var model_inverse := monster_model.global_transform.affine_inverse()
	for node in meshes:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var relative_transform := model_inverse * mesh_instance.global_transform
		var mesh_bounds := mesh_instance.get_aabb() * relative_transform
		if not has_bounds:
			combined_bounds = mesh_bounds
			has_bounds = true
		else:
			combined_bounds = combined_bounds.merge(mesh_bounds)
	if not has_bounds or combined_bounds.size.y <= 0.001:
		push_warning("MATAR_MONSTER: bounds unavailable for " + monster_id)
		return
	var scale_factor := _model_height / combined_bounds.size.y
	monster_model.scale = Vector3.ONE * scale_factor
	monster_model.position.y = -combined_bounds.position.y * scale_factor
	print("MATAR_MONSTER_MODEL: id=", monster_id, " source_height=", combined_bounds.size.y, " scale=", scale_factor)

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null

func _play_model_animation(fragment: String, force_restart: bool = false) -> void:
	if monster_animation_player == null:
		return
	for animation_name in monster_animation_player.get_animation_list():
		if String(animation_name).to_lower().contains(fragment.to_lower()):
			var selected := String(animation_name)
			if force_restart or _last_model_animation != selected or not monster_animation_player.is_playing():
				monster_animation_player.play(selected, 0.12)
				_last_model_animation = selected
			return

func has_required_animations() -> bool:
	if monster_animation_player == null:
		return false
	var required := ["Idle", "Walk", "Run", "Attack", "Roar", "Die", "Hit"]
	for fragment in required:
		var found := false
		for animation_name in monster_animation_player.get_animation_list():
			if String(animation_name).to_lower().contains(fragment.to_lower()):
				found = true
				break
		if not found:
			return false
	return true

func _create_health_label() -> void:
	# A compact world-space health bar stays readable from the elevated camera.
	var bar_root := Node3D.new()
	bar_root.name = "HealthBar"
	bar_root.position = Vector3(0.0, _model_height + 0.22, 0.0)
	add_child(bar_root)

	var background := MeshInstance3D.new()
	background.name = "Background"
	var background_mesh := BoxMesh.new()
	background_mesh.size = Vector3(1.22, 0.105, 0.035)
	background.mesh = background_mesh
	var background_material := StandardMaterial3D.new()
	background_material.albedo_color = Color(0.055, 0.045, 0.04, 0.92)
	background_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	background_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	background_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	background.material_override = background_material
	bar_root.add_child(background)

	var fill := MeshInstance3D.new()
	fill.name = "Fill"
	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3(1.12, 0.065, 0.045)
	fill.mesh = fill_mesh
	var fill_material := StandardMaterial3D.new()
	fill_material.albedo_color = Color(0.22, 0.86, 0.31, 1.0)
	fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fill.material_override = fill_material
	fill.position.z = -0.025
	bar_root.add_child(fill)

	var hp_text := Label3D.new()
	hp_text.name = "HealthLabel"
	hp_text.position.y = 0.16
	hp_text.position.z = -0.045
	hp_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp_text.font_size = 25
	hp_text.outline_size = 7
	hp_text.text = str(roundi(health))
	bar_root.add_child(hp_text)
	_update_health_bar()
	
func _update_health_bar() -> void:
	var bar_root := get_node_or_null("HealthBar")
	if bar_root == null:
		return
	var fill := bar_root.get_node_or_null("Fill") as MeshInstance3D
	var hp_text := bar_root.get_node_or_null("HealthLabel") as Label3D
	var ratio := clampf(health / maxf(1.0, max_health), 0.0, 1.0)
	if fill != null:
		fill.scale.x = maxf(0.001, ratio)
		fill.position.x = -0.56 * (1.0 - ratio)
		var material := fill.material_override as StandardMaterial3D
		if material != null:
			material.albedo_color = Color(0.22, 0.86, 0.31) if ratio > 0.55 else (Color(1.0, 0.68, 0.16) if ratio > 0.25 else Color(0.95, 0.20, 0.14))
	if hp_text != null:
		hp_text.text = "%d / %d" % [roundi(health), roundi(max_health)]

func _create_attack_telegraph() -> void:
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
	_hit_reaction_timer = maxf(0.0, _hit_reaction_timer - delta)
	if is_instance_valid(target):
		# Each monster claims a distinct point around the Ranger instead of stacking at one point.
		var desired_position := target.global_position + target.global_transform.basis * _engage_offset
		var offset := desired_position - global_position
		offset.y = 0.0
		look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)
		if _hit_reaction_timer > 0.0:
			_play_model_animation("Hit")
			velocity = Vector3.ZERO
			attack_windup = -1.0
			_attack_telegraph.visible = false
		elif offset.length() > 0.95:
			velocity = offset.normalized() * move_speed
			attack_windup = -1.0
			_attack_telegraph.visible = false
			var locomotion := "Run" if move_speed >= 3.0 else "Walk"
			_play_model_animation(locomotion)
		else:
			velocity = Vector3.ZERO
			if attack_cooldown > 0.0:
				_play_model_animation("Idle")
			elif target.has_method("receive_damage"):
				if attack_windup < 0.0:
					attack_windup = _attack_impact_time
					_attack_telegraph.visible = true
					_play_model_animation("Attack", true)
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
		if _last_model_animation != "Idle":
			_play_model_animation("Idle")
	move_and_slide()

func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	_hit_reaction_timer = 0.32
	_update_health_bar()
	print("MATAR_COMBAT: enemy_hp=", health)
	_spawn_damage_number(amount)
	_play_model_animation("Hit", true)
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
	slash.global_position = global_position + Vector3.UP * (_model_height * 0.72)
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
	number.position = Vector3(randf_range(-0.25, 0.25), _model_height + 0.55, 0)
	add_child(number)
	var tween := create_tween()
	tween.tween_property(number, "position:y", _model_height + 1.45, 0.55)
	tween.parallel().tween_property(number, "modulate:a", 0.0, 0.55)
	tween.tween_callback(number.queue_free)

func _die() -> void:
	_play_model_animation("Die", true)
	set_physics_process(false)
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
	burst.global_position = global_position + Vector3.UP * (_model_height * 0.55)
	var tween := create_tween()
	tween.tween_property(burst, "scale", Vector3.ONE * 2.2, 0.28)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, 0.28)
	tween.tween_callback(burst.queue_free)
	await get_tree().create_timer(1.15).timeout
	queue_free()

func set_target(value: Node3D) -> void:
	target = value
