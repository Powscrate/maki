extends Node
# Escalade "Spider-Man" + mantle propre en haut du mur.
# À ajouter comme ENFANT du CharacterBody3D du lémurien.
# F : s'accrocher / lâcher   ZQSD/flèches : grimper   Espace : sauter du mur

@export var vitesse_montee := 0.65
@export var vitesse_cote := 0.35
@export var distance_mur := 0.29
@export var rythme := 1.6

var accroche := false
var normale := Vector3.ZERO
@onready var corps: CharacterBody3D = get_parent()
var modele: Node3D
var anim: AnimationPlayer

# Mantle (montée sur le rebord)
var mantling := false
var mantle_t := 0.0
var mantle_dur := 0.75
var mantle_start := Vector3.ZERO
var mantle_mid := Vector3.ZERO
var mantle_end := Vector3.ZERO
var mantle_yaw := 0.0


func _ready() -> void:
	anim = corps.find_children("*", "AnimationPlayer", true, false)[0]
	modele = anim.get_parent()
	while modele.get_parent() != corps:
		modele = modele.get_parent()
	for nom in ["spider_up", "spider_down", "spider_left", "spider_right", "spider_idle"]:
		if anim.has_animation(nom):
			var a := anim.get_animation(nom)
			if a:
				a.loop_mode = Animation.LOOP_LINEAR
	for nom in ["ledge_pullup", "ledge_grab", "ledge_hang"]:
		if anim.has_animation(nom):
			var a2 := anim.get_animation(nom)
			if a2:
				a2.loop_mode = Animation.LOOP_NONE


func chercher_mur(direction: Vector3, hauteur := 0.9) -> Dictionary:
	var dir := Vector3(direction.x, 0.0, direction.z)
	if dir.length() < 0.01:
		return {}
	dir = dir.normalized()
	var depart := corps.global_position + Vector3(0, hauteur, 0)
	var rayon := PhysicsRayQueryParameters3D.create(depart, depart + dir * 1.0)
	rayon.exclude = [corps.get_rid()]
	var touche := corps.get_world_3d().direct_space_state.intersect_ray(rayon)
	if touche and abs(touche.normal.y) < 0.35:
		return touche
	return {}


func chercher_dessus(direction_vers_mur: Vector3) -> Dictionary:
	# Cherche une surface marchable au-dessus du bord du mur.
	var dir := Vector3(direction_vers_mur.x, 0.0, direction_vers_mur.z)
	if dir.length() < 0.01:
		return {}
	dir = dir.normalized()
	var origin := corps.global_position + Vector3(0, 2.2, 0) + dir * 0.75
	var target := origin + Vector3.DOWN * 2.6
	var rayon := PhysicsRayQueryParameters3D.create(origin, target)
	rayon.exclude = [corps.get_rid()]
	var hit := corps.get_world_3d().direct_space_state.intersect_ray(rayon)
	if hit and hit.normal.y > 0.65:
		# Le point doit être au-dessus du perso (un vrai rebord/plateforme).
		if hit.position.y > corps.global_position.y + 0.35:
			return hit
	return {}


func _direction_avant() -> Vector3:
	# Direction "face" fiable (visuel avec offset PI).
	var fwd := -modele.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = -corps.global_transform.basis.z
		fwd.y = 0.0
	if fwd.length() < 0.01:
		return Vector3(0, 0, -1)
	return fwd.normalized()


func _unhandled_input(event: InputEvent) -> void:
	if mantling:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
		if accroche:
			lacher(Vector3.ZERO)
		else:
			var fwd := _direction_avant()
			for dir in [fwd, -fwd, fwd.rotated(Vector3.UP, 0.5), fwd.rotated(Vector3.UP, -0.5)]:
				var mur := chercher_mur(dir)
				if mur.is_empty():
					mur = chercher_mur(dir, 0.4)
				if mur.is_empty():
					mur = chercher_mur(dir, 1.3)
				if not mur.is_empty():
					accrocher(mur)
					return


func accrocher(mur: Dictionary) -> void:
	accroche = true
	normale = mur.normal
	corps.velocity = Vector3.ZERO
	corps.set_physics_process(false)   # met en pause le script de marche
	var p: Vector3 = mur.position + normale * distance_mur
	corps.global_position = Vector3(p.x, corps.global_position.y + 0.05, p.z)
	# Face vers le mur (front contre le mur).
	var face := -normale
	modele.global_rotation.y = atan2(-face.x, -face.z)
	if anim.has_animation("spider_idle"):
		anim.play("spider_idle", 0.2)


func lacher(elan: Vector3) -> void:
	accroche = false
	mantling = false
	corps.velocity = elan
	corps.set_physics_process(true)


func commencer_mantle(ledge: Dictionary) -> void:
	mantling = true
	mantle_t = 0.0
	mantle_start = corps.global_position
	var top: Vector3 = ledge.position
	var face := -normale
	face.y = 0.0
	if face.length() < 0.01:
		face = _direction_avant()
	face = face.normalized()
	# Monte au-dessus du bord puis avance un peu sur la plateforme.
	mantle_mid = Vector3(top.x, top.y + 0.95, top.z) - face * 0.10
	mantle_end = Vector3(top.x, top.y + 0.02, top.z) + face * 0.38
	mantle_yaw = atan2(-face.x, -face.z)

	# Durée basée sur l'anim si dispo.
	mantle_dur = 0.75
	if anim.has_animation("ledge_pullup"):
		var a := anim.get_animation("ledge_pullup")
		if a and a.length > 0.1:
			mantle_dur = maxf(0.55, a.length)
		anim.play("ledge_pullup", 0.1, 1.0)
	elif anim.has_animation("spider_up"):
		anim.play("spider_up", 0.1, 1.2)

	corps.velocity = Vector3.ZERO


func _finir_mantle() -> void:
	mantling = false
	accroche = false
	corps.global_position = mantle_end
	corps.velocity = Vector3.ZERO
	corps.set_physics_process(true)
	# Laisse le contrôleur reprendre (idle au sol).
	if anim.has_animation("idle"):
		anim.play("idle", 0.15, 1.0)


func _update_mantle(delta: float) -> void:
	mantle_t += delta
	var p: float = clampf(mantle_t / mantle_dur, 0.0, 1.0)
	# Ease-in-out doux.
	var e := p * p * (3.0 - 2.0 * p)
	var pos: Vector3
	if e < 0.55:
		var t := e / 0.55
		var te := t * t * (3.0 - 2.0 * t)
		pos = mantle_start.lerp(mantle_mid, te)
	else:
		var t2 := (e - 0.55) / 0.45
		var te2 := t2 * t2 * (3.0 - 2.0 * t2)
		pos = mantle_mid.lerp(mantle_end, te2)
	corps.global_position = pos
	modele.global_rotation.y = lerp_angle(modele.global_rotation.y, mantle_yaw, clampf(10.0 * delta, 0.0, 1.0))
	corps.velocity = Vector3.ZERO

	var pivot = corps.get("cam_pivot")
	if pivot == null:
		pivot = corps.get("pivot")
	if pivot:
		pivot.global_position = corps.global_position + Vector3(0, 1.3, 0)

	if p >= 1.0:
		_finir_mantle()


func touche(a: Key, b: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0


func _physics_process(delta: float) -> void:
	if mantling:
		_update_mantle(delta)
		return
	if not accroche:
		return

	var x := touche(KEY_D, KEY_RIGHT) - touche(KEY_A, KEY_LEFT)
	var y := touche(KEY_W, KEY_UP) - touche(KEY_S, KEY_DOWN)
	var droite := (-normale).cross(Vector3.UP).normalized()
	var nom := "spider_idle"
	var vitesse := Vector3.ZERO

	var wall_low := chercher_mur(-normale, 0.9)
	var wall_high := chercher_mur(-normale, 1.55)

	# Saut du mur (prioritaire).
	if Input.is_physical_key_pressed(KEY_SPACE):
		lacher(normale * 3.0 + Vector3.UP * 4.0)
		return

	if y > 0 and not wall_low.is_empty() and wall_high.is_empty():
		# Proche du haut du mur : tenter un mantle propre.
		var ledge := chercher_dessus(-normale)
		if not ledge.is_empty():
			commencer_mantle(ledge)
			return
		# Pas de surface montable : bloquer la montée (évite le "mime" dans le vide),
		# mais autoriser le déplacement latéral / descente.
		if x != 0:
			nom = "spider_right" if x > 0 else "spider_left"
			vitesse = droite * x * vitesse_cote
		else:
			nom = "spider_idle"
			vitesse = Vector3.ZERO
	elif y > 0:
		nom = "spider_up"
		vitesse = Vector3.UP * y * vitesse_montee
	elif y < 0:
		nom = "spider_down"
		vitesse = Vector3.UP * y * vitesse_montee
	elif x != 0:
		nom = "spider_right" if x > 0 else "spider_left"
		vitesse = droite * x * vitesse_cote

	if anim.current_animation != nom and anim.has_animation(nom):
		anim.play(nom, 0.2, 1.0 if nom == "spider_idle" else rythme)
	corps.velocity = vitesse
	corps.move_and_slide()

	# La caméra continue de suivre pendant la grimpe.
	var pivot = corps.get("cam_pivot")
	if pivot == null:
		pivot = corps.get("pivot")
	if pivot:
		pivot.global_position = corps.global_position + Vector3(0, 1.3, 0)

	# Plus de mur du tout : décrocher.
	if chercher_mur(-normale, 0.4).is_empty() and chercher_mur(-normale, 0.9).is_empty() and chercher_mur(-normale, 1.4).is_empty():
		lacher(Vector3.ZERO)
		return

	# Descente au sol.
	if y < 0 and corps.is_on_floor():
		lacher(Vector3.ZERO)
