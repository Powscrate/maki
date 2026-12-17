extends Node3D
## Chapter 1 - "The Mango Valley" (Tany - The Secret of Madagascar)
##
## Le niveau est un VRAI scène éditable : scenes/chapter1.tscn.
## Runtime chapter flow: exploration, predator encounter, and stream-source finale.
## Tu peux déplacer/ajouter/supprimer n'importe quel décor directement dans Godot.

const PlayerScript = preload("res://scripts/player.gd")
const FosaScript = preload("res://scripts/fosa_enemy.gd")
const LANDMARK_NOTES := [
	"LISTENING STONE 01 / 04  ·  Old accounts remember hira beside the stream.",
	"LISTENING STONE 02 / 04  ·  One account says the stream lent its name to a Bara settlement.",
	'LISTENING STONE 03 / 04  ·  Another recorded explanation is "water of the hira."',
	"LISTENING STONE 04 / 04  ·  Accounts vary; both connect water and lemurs."
]

var _objective: Label
var _health_label: Label
var _health_fill: ProgressBar
var _chapter_progress: ProgressBar
var _player: CharacterBody3D
var _fosa: CharacterBody3D
var _fosa_spawned := false
var _fosa_defeated := false
var _ending_triggered := false
var _landmarks: Array[Area3D] = []
var _active_landmark: Area3D
var _interaction_hint: Label
var _activated_landmarks: Dictionary = {}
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

	# Trigger de fin (déplaçable dans l'éditeur).
	var end := get_node_or_null("Triggers/ClearingEnd") as Area3D
	if end:
		if not end.body_entered.is_connected(_on_clearing_entered):
			end.body_entered.connect(_on_clearing_entered)

	_build_hud()
	_update_objective("FOLLOW THE STREAM  ·  Find the water source")
	_player.hp_changed.connect(_on_player_hp_changed)
	_on_player_hp_changed(_player.hp, _player.max_hp)
	for node in get_tree().get_nodes_in_group("story_landmark"):
		if node is Area3D:
			_landmarks.append(node as Area3D)
	_landmarks.sort_custom(
		func(a: Area3D, b: Area3D) -> bool:
			return a.global_position.z > b.global_position.z
	)
	_update_landmark_objective()


# ----------------------------------------------------------------------------
# Progression
# ----------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and _active_landmark and not _ending_triggered:
		_activate_landmark(_active_landmark)
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _player == null or _ending_triggered:
		return
	var travel := clampf((4.5 - _player.global_position.z) / 113.5, 0.0, 1.0)
	var landmark_progress := float(_activated_landmarks.size()) / maxf(float(_landmarks.size()), 1.0)
	if _chapter_progress:
		_chapter_progress.value = (travel * 0.58 + landmark_progress * 0.42) * 100.0
	if travel >= 0.42 and not _fosa_spawned:
		_spawn_fosa_encounter()

	_active_landmark = null
	var nearest := 3.1
	for landmark in _landmarks:
		if not is_instance_valid(landmark) or _activated_landmarks.has(landmark.get_instance_id()):
			continue
		var distance := _player.global_position.distance_to(landmark.global_position)
		if distance < nearest:
			nearest = distance
			_active_landmark = landmark
	if _interaction_hint:
		_interaction_hint.visible = _active_landmark != null
		if _active_landmark:
			_interaction_hint.text = "Q  ·  LISTEN"


func _activate_landmark(landmark: Area3D) -> void:
	if _activated_landmarks.has(landmark.get_instance_id()):
		return
	_activated_landmarks[landmark.get_instance_id()] = true
	var glow := landmark.get_parent().get_node_or_null("StoryGlow") as OmniLight3D
	if glow:
		glow.light_color = Color(0.49, 0.88, 0.58, 1)
		glow.light_energy = 1.2
	if _player:
		_player.spawn_point = _player.global_position
	_update_landmark_objective()
	if _chapter_progress:
		var travel := clampf((4.5 - _player.global_position.z) / 113.5, 0.0, 1.0)
		var landmark_progress := float(_activated_landmarks.size()) / maxf(float(_landmarks.size()), 1.0)
		_chapter_progress.value = (travel * 0.58 + landmark_progress * 0.42) * 100.0


func _update_landmark_objective() -> void:
	var next_index := _activated_landmarks.size()
	if next_index < LANDMARK_NOTES.size():
		_update_objective(LANDMARK_NOTES[next_index])
	else:
		_update_objective("ALL FOUR LISTENING STONES HEARD  ·  Follow the stream to its source")


func _on_player_hp_changed(current: int, maximum: int) -> void:
	if _health_label:
		_health_label.text = "VITALITY    %02d / %02d" % [current, maximum]
	if _health_fill:
		_health_fill.max_value = maximum
		_health_fill.value = current


func _spawn_fosa_encounter() -> void:
	if _fosa_spawned:
		return
	_fosa_spawned = true
	_fosa = FosaScript.new()
	var marker := get_node_or_null("Markers/FosaSpawn") as Node3D
	_fosa.position = marker.position if marker else Vector3(0, 0, -43)
	add_child(_fosa)
	if _player:
		_fosa.activate(_player)
	if _fosa.has_signal("defeated"):
		_fosa.defeated.connect(_on_fosa_defeated)


func _on_fosa_defeated() -> void:
	_fosa_defeated = true
	_update_objective("The fosa has retreated. Continue tracing the stream.")


func _on_clearing_entered(body: Node) -> void:
	if _ending_triggered:
		return
	if not body.is_in_group("player"):
		return
	if _activated_landmarks.size() < _landmarks.size():
		_update_objective("The spring is quiet. Trace every listening stone first.")
		return
	if not _fosa_defeated:
		_update_objective("The spring remains guarded. Face the fosa in the forest.")
		return
	_ending_triggered = true
	_update_objective("")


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
	layer.layer = 5
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	margin.position = Vector2(26, 22)
	margin.add_theme_constant_override("margin_left", 0)
	margin.add_theme_constant_override("margin_top", 0)
	layer.add_child(margin)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(330, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.075, 0.07, 0.82)
	style.border_color = Color(0.65, 0.78, 0.56, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	margin.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var chapter := Label.new()
	chapter.text = "RANOHIRA   /   CHAPTER 01"
	chapter.add_theme_font_size_override("font_size", 12)
	chapter.add_theme_color_override("font_color", Color(0.78, 0.83, 0.64))
	box.add_child(chapter)
	_objective = Label.new()
	_objective.text = "FOLLOW THE STREAM"
	_objective.add_theme_font_size_override("font_size", 16)
	_objective.add_theme_color_override("font_color", Color(0.98, 0.91, 0.70))
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_objective)
	_health_label = Label.new()
	_health_label.add_theme_font_size_override("font_size", 12)
	_health_label.add_theme_color_override("font_color", Color(0.90, 0.94, 0.87))
	box.add_child(_health_label)
	_health_fill = ProgressBar.new()
	_health_fill.custom_minimum_size = Vector2(0, 7)
	_health_fill.show_percentage = false
	_health_fill.add_theme_stylebox_override("background", _hud_bar_style(Color(0.2, 0.24, 0.20)))
	_health_fill.add_theme_stylebox_override("fill", _hud_bar_style(Color(0.65, 0.83, 0.48)))
	box.add_child(_health_fill)
	_chapter_progress = ProgressBar.new()
	_chapter_progress.custom_minimum_size = Vector2(0, 3)
	_chapter_progress.show_percentage = false
	var progress_bg := _hud_bar_style(Color(0.18, 0.22, 0.18))
	var progress_fill := _hud_bar_style(Color(0.85, 0.67, 0.34))
	_chapter_progress.add_theme_stylebox_override("background", progress_bg)
	_chapter_progress.add_theme_stylebox_override("fill", progress_fill)
	box.add_child(_chapter_progress)
	_interaction_hint = Label.new()
	_interaction_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_interaction_hint.position = Vector2(-160, -92)
	_interaction_hint.size = Vector2(320, 42)
	_interaction_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interaction_hint.add_theme_font_size_override("font_size", 18)
	_interaction_hint.add_theme_color_override("font_color", Color(1.0, 0.89, 0.62))
	_interaction_hint.visible = false
	layer.add_child(_interaction_hint)


func _hud_bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	return style


func _update_objective(text: String) -> void:
	if _objective:
		_objective.text = text
