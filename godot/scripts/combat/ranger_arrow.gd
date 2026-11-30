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
		queue_free()
