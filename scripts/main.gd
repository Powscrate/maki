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
var _intro_layer: CanvasLayer
var _intro_open := true
var _story_panel: PanelContainer
var _story_label: Label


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
	_show_chapter_intro()


# ----------------------------------------------------------------------------
# Progression
# ----------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if _intro_open and (event.is_action_pressed("ui_accept") or event is InputEventMouseButton and event.pressed):
		_intro_open = false
		if _intro_layer:
			_intro_layer.queue_free()
		get_viewport().set_input_as_handled()


func _show_chapter_intro() -> void:
	_intro_layer = CanvasLayer.new()
	_intro_layer.layer = 10
	add_child(_intro_layer)
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.055, 0.045, 0.94)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_layer.add_child(shade)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-390, -245)
	panel.size = Vector2(780, 490)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.16, 0.12, 0.98)
	style.border_color = Color(0.82, 0.62, 0.28)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 28
	style.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", style)
	_intro_layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 15)
	panel.add_child(box)
	var title := Label.new()
	title.text = "CHAPTER 1  ·  THE WATER OF THE HIRA"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.43))
	box.add_child(title)
	var story := Label.new()
	story.text = "At the foot of Isalo, a stream runs from a deep valley toward the Manamaty. Hira—ring-tailed lemurs—gathered in the forest along its banks.\n\nA historical account collected in Ranohira tells that the stream took its name from those lemurs; the nearby Bara settlement later took the stream’s name. Another account recorded by Madagascar National Parks explains Ranohira as ‘water of the hira’. The stories differ in detail, but both connect this place-name to water, lemurs and the land of the Bara.\n\nYou are Tany, a young lemur. Follow the old stream, gather fruit for your family, and learn why this valley is remembered. This is a dramatized adventure inspired by those accounts—not a retelling of a single confirmed origin."
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.add_theme_font_size_override("font_size", 17)
	story.add_theme_color_override("font_color", Color(0.92, 0.94, 0.86))
	box.add_child(story)
	var controls := Label.new()
	controls.text = "MOVE  WASD / arrows     JUMP  Space     RUN  Shift     ATTACK  E     CLIMB  F\nPress Enter or click to begin"
	controls.add_theme_font_size_override("font_size", 15)
	controls.add_theme_color_override("font_color", Color(0.98, 0.76, 0.38))
	box.add_child(controls)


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
	_update_objective("CHAPTER COMPLETE — The stream gave Ranohira its name; the hira gave the stream its story. The trail continues beyond Isalo…")
	_show_ending_card()


func _show_ending_card() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(-310, -100)
	card.size = Vector2(620, 200)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.13, 0.10, 0.96)
	style.border_color = Color(0.82, 0.62, 0.28)
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", style)
	layer.add_child(card)
	var label := Label.new()
	label.text = "THE WATER OF THE HIRA\\n\\nThe old name carries the memory of a stream and the lemurs who came to drink. Your journey through Bara country has only just begun."
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.78))
	card.add_child(label)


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
