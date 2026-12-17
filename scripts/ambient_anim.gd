extends Node3D
## Petit helper : joue une animation de décor en boucle (papillons, ambiance).

@export var anim_name := "fly"
@export var speed_scale := 1.0


func _ready() -> void:
	var a := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if a == null:
		return
	if a.has_animation(anim_name):
		var anim := a.get_animation(anim_name)
		if anim:
			anim.loop_mode = Animation.LOOP_LINEAR
		a.play(anim_name)
