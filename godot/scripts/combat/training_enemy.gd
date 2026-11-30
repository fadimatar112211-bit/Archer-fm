extends CharacterBody3D

@export var max_health: float = 120.0
@export var move_speed: float = 2.0
var health: float
var target: Node3D
var attack_cooldown := 0.0

func _ready() -> void:
	health = max_health
	add_to_group("enemies")

func _physics_process(delta: float) -> void:
	if health <= 0.0:
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	if is_instance_valid(target):
		var offset := target.global_position - global_position
		offset.y = 0.0
		if offset.length() > 2.0:
			velocity = offset.normalized() * move_speed
			look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)
		else:
			velocity = Vector3.ZERO
			if attack_cooldown <= 0.0 and target.has_method("receive_damage"):
				target.receive_damage(5.0)
				attack_cooldown = 1.4
	else:
		velocity = Vector3.ZERO
	move_and_slide()

func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	print("MATAR_COMBAT: enemy_hp=", health)
	if health <= 0.0:
		queue_free()

func set_target(value: Node3D) -> void:
	target = value
