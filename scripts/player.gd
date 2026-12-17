extends CharacterBody3D
## Contrôleur du lémurien : marche, course, saut, caméra 3e personne.

const LemurModelScript = preload("res://scripts/lemur_model.gd")

const S_IDLE := 0
const S_WALK := 1
const S_RUN := 2
const S_JUMP := 3
const S_FALL := 4

@export var walk_speed := 2.8
@export var run_speed := 6.5
@export var acceleration := 25.0
@export var air_control := 0.6
@export var jump_velocity := 6.5
@export var max_jumps := 1
@export var gravity := 20.0
@export var turn_speed := 12.0
@export var mouse_sensitivity := 0.003
@export var stick_sensitivity := 2.5
@export var max_hp := 5

var model: Node3D
var cam_pivot: Node3D
var camera: Camera3D
var yaw := 0.0
var pitch := -0.35
var jumps_left := 0
var coyote := 0.0
var jump_buffer := 0.0
var spawn_point := Vector3(0, 1, 0)
var _was_on_floor := false
var _land_timer := 0.0
var _pickup_timer := 0.0
var hp := 5
var invuln := 0.0
var _attack_cd := 0.0
signal hp_changed(current: int, max_hp: int)
signal died()


func _ready() -> void:
	add_to_group("player")
	_setup_inputs()

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.30
	cap.height = 1.28
	col.shape = cap
	col.position.y = 0.64
	add_child(col)

	model = LemurModelScript.new()
	add_child(model)

	cam_pivot = Node3D.new()
	cam_pivot.top_level = true
	add_child(cam_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 0, 4.0)
	cam_pivot.add_child(camera)
	camera.current = true
	cam_pivot.global_position = global_position + Vector3(0, 1.0, 0)

	spawn_point = global_position
	hp = max_hp
	emit_signal("hp_changed", hp, max_hp)

	# Escalade (spider climb) ajoutée par escalade.gd
	add_child(preload("res://scripts/escalade.gd").new())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion:
		var orbiting: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if orbiting:
			yaw -= event.relative.x * mouse_sensitivity
			pitch = clampf(pitch - event.relative.y * mouse_sensitivity, -1.3, 0.4)


func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()
	_land_timer = maxf(_land_timer - delta, 0.0)
	_pickup_timer = maxf(_pickup_timer - delta, 0.0)
	invuln = maxf(invuln - delta, 0.0)
	_attack_cd = maxf(_attack_cd - delta, 0.0)

	if on_floor:
		if not _was_on_floor and velocity.y < -2.0:
			_land_timer = 0.28
			if model and model.has_method("play_anim"):
				model.play_anim("land", 1.0, 0.06)
		coyote = 0.12
		jumps_left = max_jumps
	else:
		coyote = maxf(coyote - delta, 0.0)
		if coyote <= 0.0 and jumps_left == max_jumps:
			jumps_left = max_jumps - 1
		velocity.y -= gravity * delta
	_was_on_floor = on_floor

	jump_buffer = maxf(jump_buffer - delta, 0.0)
	if Input.is_action_just_pressed("jump"):
		jump_buffer = 0.12
	if Input.is_action_just_released("jump") and velocity.y > 0.0:
		velocity.y *= 0.5

	if Input.is_action_just_pressed("attack"):
		_do_attack()

	# Caméra à la manette (stick droit)
	yaw -= Input.get_axis("cam_left", "cam_right") * stick_sensitivity * delta
	pitch = clampf(pitch - Input.get_axis("cam_up", "cam_down") * stick_sensitivity * delta, -1.3, 0.4)

	# Déplacement relatif à la caméra
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var running := Input.is_action_pressed("run")
	var target_speed := run_speed if running else walk_speed
	var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, input.y)
	var target := dir * target_speed
	var accel := acceleration if on_floor else acceleration * air_control
	var hv := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, accel * delta)
	velocity.x = hv.x
	velocity.z = hv.z

	# Saut (avec petit "coyote time")
	if jump_buffer > 0.0 and coyote > 0.0:
		velocity.y = jump_velocity
		jumps_left = max_jumps - 1
		coyote = 0.0
		jump_buffer = 0.0

	# Orientation du modèle vers la direction du mouvement
	var hspeed := Vector3(velocity.x, 0.0, velocity.z).length()
	if hspeed > 0.2:
		var target_yaw := atan2(-velocity.x, -velocity.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))

	move_and_slide()

	# État d'animation
	var state := S_IDLE
	if not is_on_floor():
		state = S_JUMP if velocity.y > 0.5 else S_FALL
	elif hspeed > 0.1:
		state = S_RUN if hspeed > (walk_speed + run_speed) * 0.5 else S_WALK

	# Laisse jouer brièvement l'anim de réception/pickup si active.
	if _pickup_timer <= 0.0 and _land_timer <= 0.0:
		model.animate(state, hspeed, delta)

	# Respawn si on tombe dans le vide
	if global_position.y < -15.0:
		global_position = spawn_point
		velocity = Vector3.ZERO


func play_pickup() -> void:
	_pickup_timer = 0.45
	if model and model.has_method("play_anim"):
		model.play_anim("pickup", 1.2, 0.08)


func take_damage(amount: int = 1, from_pos: Vector3 = Vector3.ZERO) -> void:
	if invuln > 0.0 or hp <= 0:
		return
	hp -= amount
	invuln = 0.8
	emit_signal("hp_changed", hp, max_hp)
	if from_pos != Vector3.ZERO:
		var dir := (global_position - from_pos)
		dir.y = 0.0
		if dir.length() > 0.01:
			dir = dir.normalized()
			velocity += dir * 6.0 + Vector3.UP * 2.5
	if model and model.has_method("play_anim"):
		model.play_anim("hit", 1.0, 0.05)
	_pickup_timer = 0.25
	if hp <= 0:
		emit_signal("died")
		global_position = spawn_point
		velocity = Vector3.ZERO
		hp = max_hp
		invuln = 1.0
		emit_signal("hp_changed", hp, max_hp)


func _do_attack() -> void:
	if _attack_cd > 0.0:
		return
	_attack_cd = 0.55
	_pickup_timer = 0.28
	if model and model.has_method("play_anim"):
		model.play_anim("hit", 1.4, 0.05)
	# Attaque simple : frappe les ennemis proches devant/autour.
	var best: Node = null
	var best_d := 2.2
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D):
			continue
		var d := global_position.distance_to((e as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = e
	if best and best.has_method("take_damage"):
		best.take_damage(1)


func _process(delta: float) -> void:
	var goal := global_position + Vector3(0, 1.0, 0)
	cam_pivot.global_position = cam_pivot.global_position.lerp(goal, clampf(12.0 * delta, 0.0, 1.0))
	cam_pivot.rotation = Vector3(pitch, yaw, 0.0)


# --- Configuration des touches (en code, donc rien à régler dans l'éditeur) ---

func _setup_inputs() -> void:
	# physical_keycode : W/A/S/D = positions ZQSD sur un clavier AZERTY
	_key_action("move_forward", [KEY_W, KEY_UP])
	_key_action("move_back", [KEY_S, KEY_DOWN])
	_key_action("move_left", [KEY_A, KEY_LEFT])
	_key_action("move_right", [KEY_D, KEY_RIGHT])
	_key_action("jump", [KEY_SPACE])
	_key_action("run", [KEY_SHIFT])
	_key_action("attack", [KEY_E])
	_key_action("interact", [KEY_Q])
	_key_action("cam_left", [])
	_key_action("cam_right", [])
	_key_action("cam_up", [])
	_key_action("cam_down", [])
	# Manette
	_axis_action("move_left", JOY_AXIS_LEFT_X, -1.0)
	_axis_action("move_right", JOY_AXIS_LEFT_X, 1.0)
	_axis_action("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_axis_action("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_axis_action("cam_left", JOY_AXIS_RIGHT_X, -1.0)
	_axis_action("cam_right", JOY_AXIS_RIGHT_X, 1.0)
	_axis_action("cam_up", JOY_AXIS_RIGHT_Y, -1.0)
	_axis_action("cam_down", JOY_AXIS_RIGHT_Y, 1.0)
	_button_action("jump", JOY_BUTTON_A)
	_button_action("run", JOY_BUTTON_X)
	_button_action("attack", JOY_BUTTON_B)
	_button_action("interact", JOY_BUTTON_Y)


func _key_action(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _axis_action(action: StringName, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


func _button_action(action: StringName, button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
