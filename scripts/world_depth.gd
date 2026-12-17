class_name WorldDepth
extends RefCounted
## Ciel panoramique + profondeur + limites de bord pour Chapter 1.
## Ajoute des nœuds éditables dans scenes/chapter1.tscn (pas de gameplay).

# HDR fourni par l'utilisateur (vrai panorama lumineux).
const SKY_TEX := "res://assets/cool_sky.hdr"
const HORIZON_TEX := "res://assets/distant_forest.png"

# Position du soleil mesurée dans le HDR (pixel le plus lumineux).
const SUN_U := 0.598
const SUN_V := 0.303


static func apply(root: Node3D) -> void:
	# Idempotent : on peut relancer sans doubler les nœuds.
	for n in ["SkyAndDepth", "Boundaries", "Far_Ground_Visual", "WorldEnvironment"]:
		_remove(root, n)

	_setup_sky(root)
	_setup_far_ground(root)
	_setup_horizon_rings(root)
	_setup_borders(root)

	var sun := root.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		# Direction "vers le soleil" cohérente avec le HDR (SUN_U / SUN_V).
		var d := sun_direction()
		# look_at() ne fonctionne pas hors SceneTree : on pose la base directement.
		# Basis.looking_at() donne +Z = -cible, donc -Z pointe vers -d (direction des rayons).
		var t := sun.transform
		t.basis = Basis.looking_at(-d, Vector3.UP)
		sun.transform = t
		sun.light_color = Color(1.0, 0.94, 0.86)
		sun.light_energy = 1.05


static func sun_direction() -> Vector3:
	var u := SUN_U
	var v := SUN_V
	var azimuth := (u - 0.5) * TAU
	var theta := v * PI
	return Vector3(
		sin(theta) * sin(azimuth),
		cos(theta),
		sin(theta) * cos(azimuth)
	).normalized()


static func _remove(root: Node, name: String) -> void:
	var n := root.get_node_or_null(name)
	if n:
		n.free()  # free() immédiat (utile hors SceneTree)


static func _setup_sky(root: Node3D) -> void:
	var pano := PanoramaSkyMaterial.new()
	var tex: Texture2D = load(SKY_TEX)
	if tex:
		pano.panorama = tex
	pano.energy_multiplier = 0.78
	pano.filter = true

	var sky := Sky.new()
	sky.sky_material = pano

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.5
	env.ambient_light_color = Color(0.82, 0.79, 0.73)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.82

	# Brouillard atmosphérique : donne de la profondeur et cache les vraies limites.
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.65, 0.57)
	env.fog_light_energy = 1.0
	env.fog_density = 0.0055
	env.fog_sun_scatter = 0.35
	env.fog_sky_affect = 0.9
	env.fog_aerial_perspective = 0.35

	# Halo doux autour du soleil (très discret, pas de bloom agressif).
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.1
	env.glow_intensity = 0.06
	env.glow_bloom = 0.03

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	root.add_child(we)


static func _setup_far_ground(root: Node3D) -> void:
	# Sol lointain purement visuel : le joueur s'arrête avant, mais l'œil croit
	# que le terrain continue.
	var mi := MeshInstance3D.new()
	mi.name = "Far_Ground_Visual"
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	mi.mesh = pm
	mi.position.y = -0.68
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.40, 0.44, 0.37)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.roughness = 1.0
	mi.material_override = mat
	var terrain := root.get_node_or_null("Terrain")
	(terrain if terrain else root).add_child(mi)


static func _make_ring(radius: float, height: float, tint: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 72
	for i in range(segments):
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var b0 := Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var b1 := Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var t0 := Vector3(b0.x, height, b0.z)
		var t1 := Vector3(b1.x, height, b1.z)
		var u0 := float(i) / float(segments)
		var u1 := float(i + 1) / float(segments)
		# bas -> haut ; UV v=1 en bas (partie opaque de la texture)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(b0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b1)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(t1)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(b0)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(t1)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(t0)

	var mesh: ArrayMesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	var tex: Texture2D = load(HORIZON_TEX)
	if tex:
		mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.position.y = -0.5
	return mi


static func _setup_horizon_rings(root: Node3D) -> void:
	var g := Node3D.new()
	g.name = "SkyAndDepth"
	root.add_child(g)

	var far_ring := _make_ring(300.0, 150.0, Color(0.88, 0.92, 0.94))
	far_ring.name = "Far_Hills"
	g.add_child(far_ring)

	var near_ring := _make_ring(185.0, 92.0, Color(0.68, 0.78, 0.70))
	near_ring.name = "Near_Forest_Line"
	g.add_child(near_ring)

	# Quelques arbres à mi-distance : cascade de plans, l'horizon paraît infini.
	var baobab: PackedScene = load("res://assets/baobab_hero.glb")
	if baobab:
		var spots := [
			Vector3(-95, 0, -30), Vector3(100, 0, -45), Vector3(-88, 0, -85),
			Vector3(92, 0, -105), Vector3(-35, 0, -145), Vector3(25, 0, -150),
			Vector3(-120, 0, 20), Vector3(115, 0, -10)
		]
		for i in range(spots.size()):
			var n := baobab.instantiate() as Node3D
			if n == null:
				continue
			n.name = "Far_Tree_%02d" % (i + 1)
			n.position = spots[i]
			n.scale = Vector3.ONE * 1.35
			g.add_child(n)


static func _add_wall(parent: Node, name: String, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = name
	body.position = pos
	var cs := CollisionShape3D.new()
	cs.name = "Collision"
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	body.set_meta("role", "Limite invisible du chapitre 1")
	parent.add_child(body)


static func _setup_borders(root: Node3D) -> void:
	var g := Node3D.new()
	g.name = "Boundaries"
	root.add_child(g)

	# Zone jouable : x [-30, 30], z [-128, 14]. Murs invisibles tout autour.
	_add_wall(g, "Border_West", Vector3(-31, 19, -57), Vector3(2, 40, 150))
	_add_wall(g, "Border_East", Vector3(31, 19, -57), Vector3(2, 40, 150))
	_add_wall(g, "Border_North", Vector3(0, 19, 15), Vector3(64, 40, 2))
	_add_wall(g, "Border_South", Vector3(0, 19, -129), Vector3(64, 40, 2))

	# Barrières naturelles visibles : on "voit" pourquoi on ne peut pas passer.
	var cliff_a: PackedScene = load("res://assets/decor/falaise_01.glb")
	var cliff_b: PackedScene = load("res://assets/decor/falaise_02.glb")
	var rocks: PackedScene = load("res://assets/decor/rochers_groupe.glb")
	for i in range(11):
		var z := 10.0 - float(i) * 13.0
		var ca := (cliff_a if i % 2 == 0 else cliff_b)
		if ca:
			var left := ca.instantiate() as Node3D
			if left:
				left.name = "Edge_Cliff_W_%02d" % i
				left.position = Vector3(-31.5, 0, z)
				left.rotation_degrees.y = 90.0
				g.add_child(left)
			var right := ca.instantiate() as Node3D
			if right:
				right.name = "Edge_Cliff_E_%02d" % i
				right.position = Vector3(31.5, 0, z)
				right.rotation_degrees.y = -90.0
				g.add_child(right)
	for i in range(7):
		var x := -27.0 + float(i) * 9.0
		if not rocks:
			break
		for pair in [Vector3(x, 0, 14.0), Vector3(x, 0, -128.0)]:
			var n := rocks.instantiate() as Node3D
			if n == null:
				continue
			n.name = "Edge_Rocks_%d_%s" % [i, "N" if pair.z > 0 else "S"]
			n.position = pair
			g.add_child(n)


static func _set_owner_recursive(node: Node, owner: Node) -> void:
	for child in node.get_children():
		child.owner = owner
		_set_owner_recursive(child, owner)


static func finish(root: Node3D) -> void:
	_set_owner_recursive(root, root)
