extends Area3D

@export var speed: float = 23.0
@export var lifetime: float = 2.2
var direction := Vector3.FORWARD
var damage := 20.0
var shooter: Node
var award_experience := true

func _ready() -> void:
	add_to_group("ranger_projectiles")
	body_entered.connect(_on_body_entered)

func launch(aim_direction: Vector3, hit_damage: float, source: Node, grant_xp: bool = true) -> void:
	direction = aim_direction.normalized()
	damage = hit_damage
	shooter = source
	award_experience = grant_xp
	var up_axis := Vector3.FORWARD if absf(direction.dot(Vector3.UP)) > 0.98 else Vector3.UP
	look_at(global_position + direction, up_axis)

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("enemies") and body.has_method("take_damage"):
		if damage > 0.0:
			body.take_damage(damage)
			if award_experience and is_instance_valid(shooter) and shooter.has_method("grant_experience"):
				shooter.grant_experience(8)
		_spawn_impact_effect()
		queue_free()

func _spawn_impact_effect() -> void:
	var effect := Node3D.new()
	effect.name = "ArrowImpactEffect"
	get_tree().current_scene.add_child(effect)
	effect.global_position = global_position
	effect.add_to_group("combat_vfx")

	var flash := MeshInstance3D.new()
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.13
	flash_mesh.height = 0.26
	flash.mesh = flash_mesh
	var flash_material := StandardMaterial3D.new()
	flash_material.albedo_color = Color(0.48, 1.0, 0.3, 0.95)
	flash_material.emission_enabled = true
	flash_material.emission = Color(0.25, 1.0, 0.12)
	flash_material.emission_energy_multiplier = 2.4
	flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.material_override = flash_material
	effect.add_child(flash)

	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.18
	ring_mesh.outer_radius = 0.3
	ring.mesh = ring_mesh
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = Color(0.42, 1.0, 0.2, 0.85)
	ring_material.emission_enabled = true
	ring_material.emission = Color(0.2, 1.0, 0.08)
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = ring_material
	ring.position.y = -0.12
	effect.add_child(ring)

	var tween := effect.create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "scale", Vector3.ONE * 2.0, 0.2)
	tween.tween_property(flash_material, "albedo_color:a", 0.0, 0.2)
	tween.tween_property(ring, "scale", Vector3.ONE * 1.8, 0.24)
	tween.tween_property(ring_material, "albedo_color:a", 0.0, 0.24)
	tween.chain().tween_callback(effect.queue_free)
