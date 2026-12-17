extends CharacterBody3D
## Fosa (prédateur) : rencontre simple chapitre 1.
## États: idle -> warning (growl proxy) -> chase/attack -> defeated/flee.

signal defeated

@export var speed := 3.2
@export var chase_speed := 5.2
@export var max_hp := 3
@export var attack_range := 1.8
@export var detect_range := 10.0

var hp := 3
var player: Node3D
var model_root: Node3D
var anim: AnimationPlayer
var active := false
var dead := false
var _attack_cd := 0.0
var _hit_cd := 0.0
var _gravity := 20.0


func _ready() -> void:
	hp = max_hp
	var ps: PackedScene = load("res://assets/characters/fosa.glb")
	if ps:
		model_root = ps.instantiate()
		# The imported animal faces +Z, while this controller steers its forward along -Z.
		# Rotate only the visual root so chase movement and facing direction agree.
		model_root.rotation.y = PI
		model_root.scale = Vector3.ONE * 0.75
		add_child(model_root)
		_enable_vertex_colors(model_root)
		anim = model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim:
			for n in ["idle", "walk", "run"]:
				if anim.has_animation(n):
					anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
			for n in ["attack", "hit", "death"]:
				if anim.has_animation(n):
					anim.get_animation(n).loop_mode = Animation.LOOP_NONE
			_play("idle")

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.2
	col.shape = cap
	col.position = Vector3(0, 0.6, 0)
	add_child(col)

	add_to_group("enemy")


func activate(p: Node3D) -> void:
	player = p
	active = true


func _physics_process(delta: float) -> void:
	if dead:
		if not is_on_floor():
			velocity.y -= _gravity * delta
			move_and_slide()
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_hit_cd = maxf(_hit_cd - delta, 0.0)

	if not active or player == null:
		_play("idle")
		move_and_slide()
		return

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	if dist > 0.1:
		var dir := to_player.normalized()
		var target_yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(6.0 * delta, 0.0, 1.0))

	if dist > detect_range * 1.8:
		velocity.x = move_toward(velocity.x, 0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 8.0 * delta)
		_play("idle")
	elif dist > attack_range:
		var dir2 := to_player.normalized()
		var sp := chase_speed if dist > 4.0 else speed
		velocity.x = dir2.x * sp
		velocity.z = dir2.z * sp
		_play("run" if dist > 4.0 else "walk")
	else:
		velocity.x = move_toward(velocity.x, 0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 10.0 * delta)
		if _attack_cd <= 0.0:
			_attack_cd = 1.2
			_play("attack")
			_try_hit_player()

	move_and_slide()


func _try_hit_player() -> void:
	if player == null:
		return
	var d := global_position.distance_to(player.global_position)
	if d <= attack_range + 0.4 and player.has_method("take_damage"):
		player.take_damage(1, global_position)


func take_damage(amount: int = 1) -> void:
	if dead or _hit_cd > 0.0:
		return
	hp -= amount
	_hit_cd = 0.4
	if hp <= 0:
		dead = true
		velocity = Vector3.ZERO
		_play("death")
		emit_signal("defeated")
		# laisse l'anim puis fige
		await get_tree().create_timer(1.2).timeout
		_play("idle")
	else:
		_play("hit")


func _play(name: String) -> void:
	if anim == null or not anim.has_animation(name):
		return
	if anim.current_animation == name and anim.is_playing():
		return
	anim.play(name, 0.15)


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
