extends Node3D
## NPC animal simple : joue une animation en boucle (idle/walk/etc.).

@export var glb_path := ""
@export var anim_name := "idle"
@export var scale_factor := 1.0
@export var yaw_degrees := 0.0

var anim: AnimationPlayer


func _ready() -> void:
	if glb_path == "":
		return
	var ps: PackedScene = load(glb_path)
	if ps == null:
		push_warning("NPC GLB introuvable: " + glb_path)
		return
	var n := ps.instantiate()
	add_child(n)
	n.scale = Vector3.ONE * scale_factor
	rotation_degrees.y = yaw_degrees
	_enable_vertex_colors(n)
	anim = n.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim == null:
		return
	# Boucle sur idle/walk/run/...
	for candidate in [anim_name, "idle", "walk"]:
		if anim.has_animation(candidate):
			var a := anim.get_animation(candidate)
			if a:
				a.loop_mode = Animation.LOOP_LINEAR
			anim.play(candidate)
			return


func _enable_vertex_colors(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var surface_count := mi.mesh.get_surface_count() if mi.mesh else 0
		for i in range(surface_count):
			var mat := mi.get_active_material(i)
			if mat is BaseMaterial3D:
				var m := (mat as BaseMaterial3D).duplicate()
				m.vertex_color_use_as_albedo = true
				mi.set_surface_override_material(i, m)
