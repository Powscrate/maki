extends Node
# Escalade façon Spider-Man. À ajouter comme ENFANT du CharacterBody3D du lémurien.
# F : s'accrocher / lâcher   ZQSD ou flèches : grimper   Espace : sauter du mur

@export var vitesse_montee := 0.65
@export var vitesse_cote := 0.35
@export var distance_mur := 0.29
@export var rythme := 1.6          # vitesse des animations de grimpe

var accroche := false
var normale := Vector3.ZERO
@onready var corps: CharacterBody3D = get_parent()
var modele: Node3D
var anim: AnimationPlayer

func _ready() -> void:
	anim = corps.find_children("*", "AnimationPlayer", true, false)[0]
	modele = anim.get_parent()
	while modele.get_parent() != corps:
		modele = modele.get_parent()
	for nom in ["spider_up", "spider_down", "spider_left", "spider_right", "spider_idle"]:
		anim.get_animation(nom).loop_mode = Animation.LOOP_LINEAR

func chercher_mur(direction: Vector3, hauteur := 0.9) -> Dictionary:
	var depart := corps.global_position + Vector3(0, hauteur, 0)
	var rayon := PhysicsRayQueryParameters3D.create(depart, depart + direction * 0.8)
	rayon.exclude = [corps.get_rid()]
	var touche := corps.get_world_3d().direct_space_state.intersect_ray(rayon)
	if touche and abs(touche.normal.y) < 0.3:
		return touche
	return {}

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
		if accroche:
			lacher(Vector3.ZERO)
		else:
			var mur := chercher_mur(modele.global_basis.z.normalized())
			if mur:
				accrocher(mur)

func accrocher(mur: Dictionary) -> void:
	accroche = true
	normale = mur.normal
	corps.velocity = Vector3.ZERO
	corps.set_physics_process(false)   # met en pause le script de marche
	var p: Vector3 = mur.position + normale * distance_mur
	corps.global_position = Vector3(p.x, corps.global_position.y + 0.05, p.z)
	modele.global_rotation.y = atan2(-normale.x, -normale.z)
	anim.play("spider_idle", 0.2)

func lacher(elan: Vector3) -> void:
	accroche = false
	corps.velocity = elan
	corps.set_physics_process(true)

func touche(a: Key, b: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0

func _physics_process(_delta: float) -> void:
	if not accroche:
		return
	var x := touche(KEY_D, KEY_RIGHT) - touche(KEY_A, KEY_LEFT)
	var y := touche(KEY_W, KEY_UP) - touche(KEY_S, KEY_DOWN)
	var droite := (-normale).cross(Vector3.UP).normalized()
	var nom := "spider_idle"
	var vitesse := Vector3.ZERO
	if y != 0:
		nom = "spider_up" if y > 0 else "spider_down"
		vitesse = Vector3.UP * y * vitesse_montee
	elif x != 0:
		nom = "spider_right" if x > 0 else "spider_left"
		vitesse = droite * x * vitesse_cote

	if anim.current_animation != nom:
		anim.play(nom, 0.2, 1.0 if nom == "spider_idle" else rythme)
	# suit les surfaces arrondies (tronc du baobab)
	var proche := chercher_mur(-normale, 0.3)
	if proche:
		normale = Vector3(proche.normal.x, 0, proche.normal.z).normalized()
		var p: Vector3 = proche.position + normale * distance_mur
		corps.global_position.x = p.x
		corps.global_position.z = p.z
		modele.global_rotation.y = atan2(-normale.x, -normale.z)
	corps.velocity = vitesse
	corps.move_and_slide()

	# la caméra continue de suivre pendant la grimpe
	var pivot = corps.get("pivot")
	if pivot:
		pivot.global_position = corps.global_position + Vector3(0, 1.3, 0)

	if Input.is_physical_key_pressed(KEY_SPACE):
		lacher(normale * 3.0 + Vector3.UP * 4.0)
	elif not chercher_mur(-normale, 0.3):
		# plus de mur devant : en haut on se hisse, sinon on lâche
		lacher(-normale * 2.5 + Vector3.UP * 5.0 if y > 0 else Vector3.ZERO)
	elif y < 0 and corps.is_on_floor():
		lacher(Vector3.ZERO)
