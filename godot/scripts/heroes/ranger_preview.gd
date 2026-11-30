extends Node3D

@onready var ranger: Node = $Ranger


func _ready() -> void:
	var animation_player := _find_animation_player(ranger)
	if animation_player == null:
		_fail("No AnimationPlayer was found in the imported Ranger GLB.")
		return

	var skeleton := _find_skeleton(ranger)
	if skeleton == null:
		_fail("No Skeleton3D was found in the imported Ranger GLB.")
		return

	var bone_count := skeleton.get_bone_count()
	if bone_count <= 0:
		_fail("Ranger Skeleton3D contains no bones.")
		return

	var animation_names := animation_player.get_animation_list()
	if animation_names.is_empty():
		_fail("Ranger AnimationPlayer contains no imported animations.")
		return

	var idle_animation := ""
	for animation_name in animation_names:
		if String(animation_name).to_lower().contains("idle"):
			idle_animation = String(animation_name)
			break

	if idle_animation.is_empty():
		_fail("No animation containing 'idle' was found in Ranger.")
		return

	animation_player.play(idle_animation)
	if not animation_player.is_playing():
		_fail("Ranger Idle animation did not start playing.")
		return

	var animation_list := ", ".join(animation_names)
	print("MATAR_RANGER_AUDIT: bones=", bone_count)
	print("MATAR_RANGER_AUDIT: animation_count=", animation_names.size())
	print("MATAR_RANGER_AUDIT: animations=", animation_list)
	print("MATAR_RANGER_AUDIT: idle=", idle_animation)
	print("MATAR_RANGER_AUDIT: playback=playing")

	var report_dir := ProjectSettings.globalize_path("res://reports")
	var mkdir_error := DirAccess.make_dir_recursive_absolute(report_dir)
	if mkdir_error != OK:
		_fail("Could not create Ranger audit report directory.")
		return

	var report := FileAccess.open("res://reports/ranger_audit.txt", FileAccess.WRITE)
	if report == null:
		_fail("Could not write Ranger audit report.")
		return

	report.store_line("MATAR Ranger Godot import audit")
	report.store_line("bones=%d" % bone_count)
	report.store_line("animation_count=%d" % animation_names.size())
	report.store_line("animations=%s" % animation_list)
	report.store_line("idle=%s" % idle_animation)
	report.store_line("playback=playing")
	report.close()


func _fail(message: String) -> void:
	push_error("MATAR_RANGER_AUDIT_FAILED: " + message)
	get_tree().quit(1)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer

	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found

	return null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D

	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found

	return null
