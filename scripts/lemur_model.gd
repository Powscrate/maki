extends Node3D
## Lémurien 3D (GLB riggé) + pilotage des animations clippées.
##
## Le GLB contient les clips "idle", "walk", "run", "jump" et "fall".
## Ce script garde la même interface que l'ancien modèle procédural :
## `animate(state, hspeed, delta)` est appelé par player.gd à chaque frame.

const LEMUR_SCENE := preload("res://assets/lemur.glb")

## Le GLB fait 1,87 m de haut ; on le ramène à ~1,46 m pour coller au gabarit du jeu.
const MODEL_SCALE := 0.78
## Le modèle source regarde vers +Z ; on le retourne pour qu'il regarde vers -Z,
## comme l'ancien lémurien procédural (et comme la caméra de player.gd).
const MODEL_YAW_OFFSET := PI

const ANIM_IDLE := "idle"
const ANIM_WALK := "walk"
const ANIM_RUN := "run"
const ANIM_JUMP := "jump"
const ANIM_FALL := "fall"

# Extra clips available in the GLB (use via animation_player.play(...))
const ANIM_LAND := "land"
const ANIM_CLIMB_IDLE := "climb_idle"
const ANIM_CLIMB_UP := "climb_up"
const ANIM_CLIMB_DOWN := "climb_down"
const ANIM_CLIMB_SHIMMY := "climb_shimmy"
const ANIM_LEDGE_GRAB := "ledge_grab"
const ANIM_LEDGE_HANG := "ledge_hang"
const ANIM_LEDGE_PULLUP := "ledge_pullup"
const ANIM_TURN_LEFT := "turn_left"
const ANIM_TURN_RIGHT := "turn_right"
const ANIM_RUN_STOP := "run_stop"
const ANIM_INTERACT := "interact"
const ANIM_PICKUP := "pickup"
const ANIM_EAT := "eat"
const ANIM_HIT := "hit"
const ANIM_KNOCKBACK := "knockback"
const ANIM_DEATH := "death"
const ANIM_RESPAWN := "respawn"
const ANIM_LOOK_AROUND := "look_around"
const ANIM_CALL := "call"
const ANIM_SCENT := "scent"
const ANIM_SIT := "sit"
const ANIM_GROOM := "groom"
const ANIM_SUN_BASK := "sun_bask"
const ANIM_BALANCE := "balance"

## Vitesses "naturelles" des cycles, pour caler la cadence sur la vitesse réelle.
const WALK_ANIM_SPEED := 1.6
const RUN_ANIM_SPEED := 3.6

const BLEND_TIME := 0.16

var animation_player: AnimationPlayer
var mesh_instance: MeshInstance3D
var current_animation := ""


func _ready() -> void:
	var visual: Node3D = LEMUR_SCENE.instantiate()
	visual.name = "LemurVisual"
	visual.rotation.y = MODEL_YAW_OFFSET
	visual.scale = Vector3.ONE * MODEL_SCALE
	add_child(visual)

	mesh_instance = _find_mesh(visual)
	if mesh_instance != null:
		_enable_vertex_colors(mesh_instance)

	animation_player = visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player == null:
		push_error("LemurModel : AnimationPlayer introuvable dans le GLB.")
		return

	_setup_loops()
	_play(ANIM_IDLE, 1.0, 0.0)


func _find_mesh(root: Node) -> MeshInstance3D:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		return node as MeshInstance3D
	return null


## Certains matériaux du GLB n'utilisent pas les couleurs de sommets (COLOR_0)
## après l'import Godot ; on force leur utilisation pour retrouver le pelage.
func _enable_vertex_colors(mesh: MeshInstance3D) -> void:
	for i in mesh.get_surface_override_material_count():
		var material := mesh.get_active_material(i)
		if material is StandardMaterial3D:
			var mat: StandardMaterial3D = material.duplicate()
			mat.vertex_color_use_as_albedo = true
			mesh.set_surface_override_material(i, mat)


func _setup_loops() -> void:
	var looped := [
		ANIM_IDLE, ANIM_WALK, ANIM_RUN, ANIM_FALL,
		ANIM_CLIMB_IDLE, ANIM_CLIMB_UP, ANIM_CLIMB_DOWN, ANIM_CLIMB_SHIMMY,
		ANIM_LEDGE_HANG, ANIM_EAT, ANIM_LOOK_AROUND, ANIM_CALL, ANIM_SCENT,
		ANIM_SIT, ANIM_GROOM, ANIM_SUN_BASK, ANIM_BALANCE,
	]
	for library_name in animation_player.get_animation_library_list():
		var library: AnimationLibrary = animation_player.get_animation_library(library_name)
		for anim_name in library.get_animation_list():
			var anim: Animation = library.get_animation(anim_name)
			anim.loop_mode = Animation.LOOP_LINEAR if looped.has(anim_name) else Animation.LOOP_NONE


func animate(state: int, hspeed: float, _delta: float) -> void:
	match state:
		1: # WALK
			_play(ANIM_WALK, clampf(hspeed / WALK_ANIM_SPEED, 0.85, 1.8))
		2: # RUN
			_play(ANIM_RUN, clampf(hspeed / RUN_ANIM_SPEED, 0.9, 1.8))
		3: # JUMP
			_play(ANIM_JUMP, 1.0)
		4: # FALL
			_play(ANIM_FALL, 1.0)
		_: # IDLE
			_play(ANIM_IDLE, 1.0)


func play_anim(anim_name: String, speed: float = 1.0, blend := BLEND_TIME) -> void:
	## Public helper to play any clip by name (used by climb/ledge/etc.).
	_play(anim_name, speed, blend)


func _play(anim_name: String, speed: float, blend := BLEND_TIME) -> void:
	if animation_player == null:
		return
	animation_player.speed_scale = speed
	if current_animation == anim_name:
		return
	animation_player.play(anim_name, blend)
	current_animation = anim_name
