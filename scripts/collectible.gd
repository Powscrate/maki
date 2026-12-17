extends Area3D
## Mangue collectible : flotte, tourne, se ramasse au contact du joueur.

signal collected

@export var bob_height := 0.10
@export var bob_speed := 2.2
@export var spin_speed := 1.8

var _time := 0.0
var _base_y := 0.0
var _taken := false


func _ready() -> void:
	_base_y = position.y
	monitoring = true
	monitorable = true

	# Visuel (GLB mangue)
	var scene: PackedScene = load("res://assets/mango.glb")
	if scene:
		var v: Node3D = scene.instantiate()
		v.scale = Vector3.ONE * 0.75
		add_child(v)
	else:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.18
		sm.height = 0.36
		mi.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.55, 0.05)
		mi.material_override = mat
		add_child(mi)

	# Halo/repère visuel (utile pour l'alignement et la lisibilité)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.18
	torus.outer_radius = 0.32
	ring.mesh = torus
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.85, 0.2, 0.9)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.8, 0.2)
	rmat.emission_energy_multiplier = 1.2
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rmat
	ring.position.y = -0.25
	add_child(ring)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.3)
	light.light_energy = 0.6
	light.omni_range = 2.5
	light.position.y = 0.1
	add_child(light)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.6
	col.shape = sph
	add_child(col)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _taken:
		return
	_time += delta
	position.y = _base_y + sin(_time * bob_speed) * bob_height
	rotation.y += spin_speed * delta


func _on_body_entered(body: Node) -> void:
	if _taken:
		return
	if body.is_in_group("player"):
		_taken = true
		collected.emit()
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3.ONE * 1.35, 0.08)
		tw.tween_property(self, "scale", Vector3.ZERO, 0.12)
		tw.tween_callback(queue_free)
