extends Node3D
## Chapter 1 - "The Mango Valley" (Tany - The Secret of Madagascar)
##
## Le niveau est un VRAI scène éditable : scenes/chapter1.tscn.
## Runtime chapter flow: exploration, predator encounter, and stream-source finale.
## Tu peux déplacer/ajouter/supprimer n'importe quel décor directement dans Godot.

const PlayerScript = preload("res://scripts/player.gd")
const FosaScript = preload("res://scripts/fosa_enemy.gd")

var _objective: Label
var _health_label: Label
var _health_fill: ProgressBar
var _chapter_progress: ProgressBar
var _stage := 0
var _player: CharacterBody3D
var _fosa: CharacterBody3D
var _fosa_spawned := false
var _ending_triggered := false
var _intro_layer: CanvasLayer
var _intro_open := true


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

	# Fallback floor closes collision gaps between the authored terrain slabs.
	_add_continuous_safety_floor()

	# Trigger de fin (déplaçable dans l'éditeur).
	var end := get_node_or_null("Triggers/ClearingEnd") as Area3D
	if end:
		if not end.body_entered.is_connected(_on_clearing_entered):
			end.body_entered.connect(_on_clearing_entered)

	_build_hud()
	_update_objective("FOLLOW THE STREAM  ·  Find the water source")
	_player.hp_changed.connect(_on_player_hp_changed)
	_on_player_hp_changed(_player.hp, _player.max_hp)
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
	story.text = "At Isalo, an old account speaks of a stream bordered by forest where hira—ring-tailed lemurs—came to drink. The stream was called Ranohira, and a nearby Bara settlement later bore the same name. Madagascar National Parks also records the name as ‘water of the hira’.\n\nYou are Tany. Trace the stream to its hidden source, cross the forest and face the danger guarding the way. The journey is an original adventure inspired by local accounts, not a claim to tell one definitive version of the name’s origin."
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.add_theme_font_size_override("font_size", 17)
	story.add_theme_color_override("font_color", Color(0.92, 0.94, 0.86))
	box.add_child(story)
	var controls := Label.new()
	controls.text = "MOVE  WASD / arrows     JUMP  Space     RUN  Shift     ATTACK  E     CLIMB  F\nPress Enter or click to begin"
	controls.add_theme_font_size_override("font_size", 15)
	controls.add_theme_color_override("font_color", Color(0.98, 0.76, 0.38))
	box.add_child(controls)


func _process(_delta: float) -> void:
	if _player == null or _ending_triggered:
		return
	var progress := clampf((4.5 - _player.global_position.z) / 104.5, 0.0, 1.0)
	if _chapter_progress:
		_chapter_progress.value = progress * 100.0
	if progress >= 0.22 and _stage < 1:
		_stage = 1
		_update_objective("THE OLD STREAM  ·  Follow its bend through the grove")
	if progress >= 0.42 and not _fosa_spawned:
		_stage = 2
		_update_objective("A SHADOW IN THE FOREST  ·  Evade or drive it back")
		_spawn_fosa_encounter()
	if progress >= 0.68 and _stage < 3:
		_stage = 3
		_update_objective("UPSTREAM  ·  Reach the hidden source")


func _add_continuous_safety_floor() -> void:
	var body := StaticBody3D.new()
	body.name = "ContinuousSafetyFloor"
	body.position = Vector3(0, -0.14, -50)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(40, 0.2, 135)
	collision.shape = shape
	body.add_child(collision)
	get_node_or_null("Terrain").add_child(body)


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
	_fosa.position = Vector3(0, 0.5, -43)
	add_child(_fosa)
	if _player:
		_fosa.activate(_player)
	if _fosa.has_signal("defeated"):
		_fosa.defeated.connect(_on_fosa_defeated)


func _on_fosa_defeated() -> void:
	_update_objective("Le fosa est repoussé. Rejoins la clairière ancienne.")


func _on_clearing_entered(body: Node) -> void:
	if _ending_triggered:
		return
	if not body.is_in_group("player"):
		return
	_ending_triggered = true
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
	label.text = "THE WATER OF THE HIRA\n\nThe old name carries the memory of a stream and the lemurs who came to drink. Your journey through Bara country has only just begun."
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
	_chapter_progress.add_theme_stylebox_override("background", _hud_bar_style(Color(0.18, 0.22, 0.18)))
	_chapter_progress.add_theme_stylebox_override("fill", _hud_bar_style(Color(0.85, 0.67, 0.34)))
	box.add_child(_chapter_progress)


func _hud_bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	return style


func _update_objective(text: String) -> void:
	if _objective:
		_objective.text = text
