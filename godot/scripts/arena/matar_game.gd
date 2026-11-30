extends Node3D

func _ready() -> void:
	var ranger := get_node_or_null("RangerPlayer")
	if ranger == null:
		push_error("MATAR: RangerPlayer scene missing.")
		return
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_method("set_target"):
			enemy.set_target(ranger)
	print("MATAR_VERTICAL_SLICE: Ranger arena ready")
	print("MATAR_VERTICAL_SLICE: enemies=", get_tree().get_nodes_in_group("enemies").size())
