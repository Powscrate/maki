extends Node3D
## Chapter 1 - "The Mango Valley" (Tany - The Secret of Madagascar)
##
## Le niveau est un VRAI scène éditable : scenes/chapter1.tscn.
## Ce script ne fait que le "gameplay" : joueur, objectifs, mangues, fosa, fin.
## Tu peux déplacer/ajouter/supprimer n'importe quel décor directement dans Godot.

const PlayerScript = preload("res://scripts/player.gd")
const FosaScript = preload("res://scripts/fosa_enemy.gd")

var _collected := 0
var _total := 0
var _label: Label
var _objective: Label
var _player: CharacterBody3D
var _chapter_state := "collect" # collect -> predator -> clearing -> done
var _fosa: CharacterBody3D
var _fosa_spawned := false
var _ending_triggered := false


func _ready() -> void:
	# Corrige les matériaux des GLB (couleurs par sommet) y compris ceux ajoutés à la main.
	_prepare_scene_materials(self)

	# Marque les décors comme grimparent (troncs, falaises, rochers, ruines).
	var decor := get_node_or_null("Decor")
	if decor:
		for body in decor.find_children("*", "StaticBody3D", true, false):
			if not (body as StaticBody3D).is_in_group("climbable"):
				body.add_to_group("climbable")

	# Joueur au marqueur PlayerSpawn (déplaçable dans l'éditeur).
	var spawn := get_node_or_null("Markers/PlayerSpawn") as Node3D
	_player = PlayerScript.new()
	_player.position = spawn.global_position if spawn else Vector3(0, 1, 4.5)
	add_child(_player)

	# Mangues : connexion des signaux.
	var collected_root := get_node_or_null("Collectibles")
	if collected_root:
		for c in collected_root.get_children():
			if c.has_signal("collected"):
				c.collected.connect(_on_collected)
		_total = collected_root.get_child_count()
	else:
		_total = 5

	# Trigger de fin (déplaçable dans l'éditeur).
	var end := get_node_or_null("Triggers/ClearingEnd") as Area3D
	if end:
		if not end.body_entered.is_connected(_on_clearing_entered):
			end.body_entered.connect(_on_clearing_entered)

	_build_hud()
	_update_objective("Objectif : Récolte 5 mangues pour la famille.")


# ----------------------------------------------------------------------------
# Progression
# ----------------------------------------------------------------------------
func _on_collected() -> void:
	_collected += 1
	_update_hud()
	if _player and _player.has_method("play_pickup"):
		_player.play_pickup()
	if _collected >= _total and _chapter_state == "collect":
		_chapter_state = "predator"
		_update_objective("Les mangues sont récoltées... mais la vallée est trop silencieuse. Avance prudemment.")
		_spawn_fosa_encounter()


func _spawn_fosa_encounter() -> void:
	if _fosa_spawned:
		return
	_fosa_spawned = true
	_fosa = FosaScript.new()
	var marker := get_node_or_null("Markers/FosaSpawn") as Node3D
	_fosa.position = marker.global_position if marker else Vector3(0, 0.5, -86)
	add_child(_fosa)
	if _player:
		_fosa.activate(_player)
	if _fosa.has_signal("defeated"):
		_fosa.defeated.connect(_on_fosa_defeated)


func _on_fosa_defeated() -> void:
	_chapter_state = "clearing"
	_update_objective("Le fosa est repoussé. Rejoins la clairière ancienne.")


func _on_clearing_entered(body: Node) -> void:
	if _ending_triggered:
		return
	if not body.is_in_group("player"):
		return
	if _chapter_state == "collect":
		_update_objective("Tu sens une présence étrange... mais il te faut d'abord les 5 mangues.")
		return
	_ending_triggered = true
	_chapter_state = "done"
	_update_objective("Chapitre 1 terminé : la clairière ancienne révèle un mystère... (à suivre)")


# ----------------------------------------------------------------------------
# Matériaux (corrige le rendu blanc des GLB à couleurs par sommet)
# ----------------------------------------------------------------------------
func _prepare_scene_materials(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if not (mi.mesh is ArrayMesh):
			continue  # terrain primitif : garde sa couleur
		var surface_count := mi.mesh.get_surface_count()
		for i in range(surface_count):
			var arrays := (mi.mesh as ArrayMesh).surface_get_arrays(i)
			if not arrays.has(Mesh.ARRAY_COLOR):
				continue  # pas de couleurs par sommet → rien à corriger
			var mat := mi.get_active_material(i)
			if mat is BaseMaterial3D:
				var m := (mat as BaseMaterial3D).duplicate()
				m.vertex_color_use_as_albedo = true
				mi.set_surface_override_material(i, m)
			elif mat == null:
				var m2 := StandardMaterial3D.new()
				m2.vertex_color_use_as_albedo = true
				m2.roughness = 0.9
				mi.set_surface_override_material(i, m2)


# ----------------------------------------------------------------------------
# HUD
# ----------------------------------------------------------------------------
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	_label = Label.new()
	_label.position = Vector2(16, 12)
	layer.add_child(_label)
	_objective = Label.new()
	_objective.position = Vector2(16, 44)
	_objective.modulate = Color(1.0, 0.96, 0.82)
	layer.add_child(_objective)
	add_child(layer)
	_update_hud()


func _update_hud() -> void:
	var counts := "Mangues : %d/%d" % [_collected, _total]
	_label.text = counts + "   |   Chapitre 1 : The Mango Valley\nZQSD/WASD : bouger | Shift : courir | Espace : sauter | E : attaque | F : grimper/lâcher\nClic : caméra | Echap : libérer souris"


func _update_objective(text: String) -> void:
	if _objective:
		_objective.text = text
