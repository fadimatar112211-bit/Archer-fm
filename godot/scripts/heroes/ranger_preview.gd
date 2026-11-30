extends Node3D

@onready var ranger: Node = $Ranger


func _ready() -> void:
	var animation_player := _find_animation_player(ranger)
	if animation_player == null:
		push_error("MATAR Ranger preview: no AnimationPlayer was found in the imported GLB.")
		get_tree().quit(1)
		return

	var idle_animation := ""
	for animation_name in animation_player.get_animation_list():
		if String(animation_name).to_lower().contains("idle"):
			idle_animation = String(animation_name)
			break

	if idle_animation.is_empty():
		push_error("MATAR Ranger preview: no animation containing 'idle' was found.")
		get_tree().quit(1)
		return

	animation_player.play(idle_animation)
	print("MATAR Ranger preview playing animation: ", idle_animation)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer

	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found

	return null
