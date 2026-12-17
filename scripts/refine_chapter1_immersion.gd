extends SceneTree
## Passe finale "immersion" sur chapter1.tscn :
## - végétation dense en clusters avec couloir de marche dégagé
## - couvre-sol instancié (MultiMesh, performant)
## - PNJ réduits et replacés selon leur rôle
## - objets remis à leur place logique
## - lumière plus feutrée (forêt, pas studio)

const PLANT_1 := "res://assets/plant_tropical_01.glb"
const PLANT_2 := "res://assets/plant_tropical_02.glb"
const BRANCH := "res://assets/branch_bridge.glb"

var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 4102
	var packed: PackedScene = load("res://scenes/chapter1.tscn")
	if packed == null:
		push_error("chapter1.tscn introuvable")
		quit()
		return
	var root := packed.instantiate() as Node3D
	# Pas besoin de l'ajouter à l'arbre : on travaille directement sur la racine,
	# ce qui évite les fuites RID à la fermeture du script headless.

	# Idempotent : on peut relancer sans doubler les lumières.
	var old_mood := root.get_node_or_null("LightingMood")
	if old_mood:
		old_mood.free()

	_refine_npcs(root)
	_refine_object_placement(root)
	_refine_terrain_patches(root)
	_refine_lighting(root)
	_build_vegetation(root)

	WorldDepth.finish(root)
	var out := PackedScene.new()
	var e := out.pack(root)
	print("PACK_ERR=", e)
	var e2 := ResourceSaver.save(out, "res://scenes/chapter1.tscn")
	print("SAVE_ERR=", e2)
	root.free()
	quit()


# ---------------------------------------------------------------------------
# PNJ : peu nombreux, étalés, chacun avec un rôle
# ---------------------------------------------------------------------------
func _refine_npcs(root: Node) -> void:
	var npcs := root.get_node_or_null("NPCs")
	if npcs == null:
		return

	# Papillons : 2 seulement, près des arbres fruitiers du verger.
	for name in ["Butterfly_3", "Butterfly_4"]:
		var b := npcs.get_node_or_null(name)
		if b:
			b.free()
	_set_pos(npcs, "Butterfly_1", Vector3(-5.4, 2.2, -16.4))
	_set_pos(npcs, "Butterfly_2", Vector3(4.6, 2.6, -22.4))

	# Sifaka : seul PNJ proche du départ, mais sur le côté (pas sur le chemin).
	_set_npc(npcs, "NPC_Sifaka", Vector3(-6.2, 0, 0.6), 1.1, 25, 0.45)
	# Tortue : plus loin, sur un chemin secondaire du verger.
	_set_npc(npcs, "NPC_TortueRadiee", Vector3(-13.8, 0, -28.5), 1.0, -35, 0.55)
	# Aye-aye : en hauteur, récompense de la grimpe.
	_set_npc(npcs, "NPC_AyeAye", Vector3(18.2, 1.15, -15.2), 1.05, 205, 0.35)
	# Caméléon : caché derrière un rocher du passage, presque un indice.
	_set_npc(npcs, "NPC_Cameleon", Vector3(5.8, 0.1, -73.5), 0.9, 70, 0.25)


func _set_pos(parent: Node, name: String, pos: Vector3) -> void:
	var n := parent.get_node_or_null(name)
	if n:
		n.position = pos


func _set_npc(parent: Node, name: String, pos: Vector3, scale: float, yaw: float, radius: float) -> void:
	var n := parent.get_node_or_null(name)
	if n:
		n.position = pos
		n.set("scale_factor", scale)
		n.set("yaw_degrees", yaw)
	var body := parent.get_node_or_null(name + "_Collision")
	if body:
		body.position = pos + Vector3(0, radius, 0)


# ---------------------------------------------------------------------------
# Objets : chaque chose à sa place
# ---------------------------------------------------------------------------
func _refine_object_placement(root: Node) -> void:
	var decor := root.get_node_or_null("Decor")
	if decor:
		# Nid au pied du baobab, pas au milieu de la clairière de départ.
		_set_pos(decor.get_node_or_null("01_Nest"), "Nest_Home", Vector3(-5.2, 0, 2.6))
		_set_pos(decor.get_node_or_null("01_Nest"), "Baobab_Start", Vector3(-6.6, 0, 1.0))
		_spawn_glb(decor.get_node_or_null("01_Nest"), BRANCH, "Nest_Root_Branch",
			Vector3(-4.6, 0.45, 3.2), Vector3(0, 35, 0), Vector3(0.55, 0.55, 0.55), false)

		# La mangue "haut dans les arbres" repose maintenant sur une vraie branche.
		_set_pos(decor.get_node_or_null("03_ElevatedForest"), "Baobab_Forest_2", Vector3(10, 0, -44))
		_spawn_glb(decor.get_node_or_null("03_ElevatedForest"), BRANCH, "Climb_Branch_Mango4",
			Vector3(9.5, 2.0, -44), Vector3(0, 0, 0), Vector3(0.7, 0.7, 0.7), true)
		var m4 := root.get_node_or_null("Collectibles/Mango_4")
		if m4:
			m4.position = Vector3(9.5, 2.45, -44)

		# Ruines : arche orientée vers l'arrivée, orbe derrière elle.
		var arch := decor.get_node_or_null("05_AncientClearing/Ruin_Arch")
		if arch:
			arch.rotation_degrees.y = 180.0


func _spawn_glb(parent: Node, path: String, name: String, pos: Vector3,
		rot: Vector3, scl: Vector3, keep_collision: bool) -> Node3D:
	if parent == null:
		return null
	var existing := parent.get_node_or_null(name)
	if existing:
		existing.free()  # relançable sans doubler les branches
	var ps: PackedScene = load(path)
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	if n == null:
		return null
	n.name = name
	n.position = pos
	n.rotation_degrees = rot
	n.scale = scl
	if not keep_collision:
		_strip_collisions(n)
	parent.add_child(n)
	return n


func _strip_collisions(node: Node) -> void:
	for c in node.find_children("*", "StaticBody3D", true, false):
		c.free()
	for c in node.find_children("*", "Area3D", true, false):
		c.free()


# ---------------------------------------------------------------------------
# Sol : remplacer les grandes plaques vertes plates par des parcelles
# irrégulières, bigarrées (terre + mousse), pour casser l'effet "tapis plat".
# ---------------------------------------------------------------------------
func _refine_terrain_patches(root: Node) -> void:
	var terrain := root.get_node_or_null("Terrain")
	if terrain == null:
		return
	for child in terrain.get_children():
		if not child.name.begins_with("Grass_"):
			continue
		var old := child.get_node_or_null("Mesh") as MeshInstance3D
		if old == null or not (old.mesh is BoxMesh):
			continue
		var box_size: Vector3 = (old.mesh as BoxMesh).size
		old.free()

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segments := 28
		var inner: Array[Vector3] = []
		var outer: Array[Vector3] = []
		var inner_col: Array[Color] = []
		var outer_col: Array[Color] = []
		for i in range(segments):
			var a := TAU * float(i) / float(segments)
			var jitter_in := rng.randf_range(0.55, 0.68)
			var jitter_out := rng.randf_range(0.82, 1.0)
			inner.append(Vector3(cos(a) * box_size.x * 0.5 * jitter_in, 0.05,
					sin(a) * box_size.z * 0.5 * jitter_in))
			outer.append(Vector3(cos(a) * box_size.x * 0.5 * jitter_out, 0.045,
					sin(a) * box_size.z * 0.5 * jitter_out))
			inner_col.append(_soil_color())
			outer_col.append(_soil_color())

		var center := Vector3(0, 0.055, 0)
		var center_col := _soil_color()
		for i in range(segments):
			var j := (i + 1) % segments
			# Triangle central
			st.set_color(center_col); st.add_vertex(center)
			st.set_color(inner_col[i]); st.add_vertex(inner[i])
			st.set_color(inner_col[j]); st.add_vertex(inner[j])
			# Deux triangles pour la bordure irrégulière
			st.set_color(inner_col[i]); st.add_vertex(inner[i])
			st.set_color(outer_col[i]); st.add_vertex(outer[i])
			st.set_color(outer_col[j]); st.add_vertex(outer[j])
			st.set_color(inner_col[i]); st.add_vertex(inner[i])
			st.set_color(outer_col[j]); st.add_vertex(outer[j])
			st.set_color(inner_col[j]); st.add_vertex(inner[j])

		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 1.0
		mi.material_override = mat
		child.add_child(mi)


func _soil_color() -> Color:
	var t := rng.randf()
	if t < 0.45:
		return Color(0.30, 0.26, 0.18)  # terre brune
	if t < 0.75:
		return Color(0.22, 0.30, 0.15)  # mousse
	return Color(0.36, 0.32, 0.22)      # terre sèche


# ---------------------------------------------------------------------------
# Lumière : moins "studio", plus sous-bois
# ---------------------------------------------------------------------------
func _refine_lighting(root: Node) -> void:
	var we := root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we and we.environment:
		var env := we.environment
		env.ambient_light_energy = 0.30
		env.fog_density = 0.0062
		env.fog_light_color = Color(0.66, 0.69, 0.61)
		env.tonemap_exposure = 0.78
		var sky := env.sky
		if sky and sky.sky_material is PanoramaSkyMaterial:
			(sky.sky_material as PanoramaSkyMaterial).energy_multiplier = 0.72

	var sun := root.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.light_energy = 0.95

	# Deux taches de lumière chaude sous la canopée.
	var mood := Node3D.new()
	mood.name = "LightingMood"
	root.add_child(mood)
	for data in [
		{"pos": Vector3(-4, 9, -18), "energy": 2.4},
		{"pos": Vector3(10, 9, -42), "energy": 2.0},
	]:
		var spot := SpotLight3D.new()
		spot.name = "DappledLight_%d" % mood.get_child_count()
		spot.position = data["pos"]
		spot.rotation_degrees.x = -90.0
		spot.light_color = Color(1.0, 0.88, 0.66)
		spot.light_energy = data["energy"]
		spot.spot_range = 24.0
		spot.spot_angle = 0.55
		spot.shadow_enabled = false
		mood.add_child(spot)


# ---------------------------------------------------------------------------
# Végétation : groupes denses sur les bords, couloir dégagé au centre
# ---------------------------------------------------------------------------
var _path: Array[Vector2] = []


func _build_vegetation(root: Node) -> void:
	var old := root.get_node_or_null("Vegetation")
	if old:
		old.free()
	var veg := Node3D.new()
	veg.name = "Vegetation"
	root.add_child(veg)

	_path = [
		Vector2(0, 5), Vector2(-2, -16), Vector2(6, -34), Vector2(0, -52),
		Vector2(0, -76), Vector2(0, -100), Vector2(0, -112)
	]

	var clusters := Node3D.new()
	clusters.name = "ShrubClusters"
	veg.add_child(clusters)

	var counter := 0
	for i in range(_path.size() - 1):
		var a: Vector2 = _path[i]
		var b: Vector2 = _path[i + 1]
		var len_ab := a.distance_to(b)
		var steps := maxi(2, int(len_ab / 7.0))
		var dir := (b - a).normalized()
		var perp := Vector2(-dir.y, dir.x)
		for s in range(steps):
			var t := (float(s) + rng.randf_range(0.15, 0.85)) / float(steps)
			var base := a.lerp(b, t)
			var side := 1.0 if rng.randf() > 0.5 else -1.0
			var offset := rng.randf_range(3.6, 8.5)
			var center := base + perp * side * offset
			if not _in_bounds(center):
				continue
			var amount := rng.randi_range(3, 7)
			for k in range(amount):
				var p := center + Vector2(rng.randf_range(-1.7, 1.7), rng.randf_range(-1.7, 1.7))
				if not _in_bounds(p) or _dist_to_path(p) < 1.9:
					continue
				var path_glb := PLANT_1 if rng.randf() > 0.45 else PLANT_2
				var n := _spawn_glb(clusters, path_glb, "Shrub_%03d" % counter,
					Vector3(p.x, 0, p.y), Vector3(0, rng.randf_range(0, 360), 0),
					Vector3.ONE * rng.randf_range(0.8, 1.35), false)
				if n:
					counter += 1

	# Pockets intentionnels : zones cachées / coins explorables.
	var pockets: Array[Vector2] = [
		Vector2(-16, -24), Vector2(22, -18), Vector2(-18, -58),
		Vector2(15, -64), Vector2(-9, -92), Vector2(11, -94), Vector2(-11, 6)
	]
	for center in pockets:
		for k in range(6):
			var p: Vector2 = center + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5))
			if not _in_bounds(p) or _dist_to_path(p) < 1.9:
				continue
			var n := _spawn_glb(clusters, PLANT_2 if k % 2 == 0 else PLANT_1,
				"Shrub_%03d" % counter, Vector3(p.x, 0, p.y),
				Vector3(0, rng.randf_range(0, 360), 0),
				Vector3.ONE * rng.randf_range(0.85, 1.4), false)
			if n:
				counter += 1

	_build_ground_cover(veg)
	print("SHRUBS=", counter)


func _in_bounds(p: Vector2) -> bool:
	return p.x > -29.0 and p.x < 29.0 and p.y > -124.0 and p.y < 13.0


func _dist_to_path(p: Vector2) -> float:
	var best := 9999.0
	for i in range(_path.size() - 1):
		best = minf(best, _dist_to_segment(p, _path[i], _path[i + 1]))
	return best


func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _build_ground_cover(parent: Node) -> void:
	# IMPORTANT : les instance transforms d'un MultiMesh ne sont PAS sérialisées
	# dans un .tscn (elles vivent côté serveur de rendu). On cuit donc toutes les
	# briques d'herbe dans un seul ArrayMesh, qui lui est bien sauvegardé/éditable.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.16
	var h := 0.42
	var quad: Array[Vector3] = [
		Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(w, h, 0),
		Vector3(-w, 0, 0), Vector3(w, h, 0), Vector3(-w, h, 0),
		Vector3(0, 0, -w), Vector3(0, 0, w), Vector3(0, h, w),
		Vector3(0, 0, -w), Vector3(0, h, w), Vector3(0, h, -w),
	]

	for i in range(650):
		var x := rng.randf_range(-28, 28)
		var z := rng.randf_range(-123, 12)
		var p := Vector2(x, z)
		if _dist_to_path(p) < 1.5:
			# on le repousse hors du couloir plutôt que de le supprimer
			p += Vector2(2.6 if x > 0 else -2.6, 0)
		var s := rng.randf_range(0.6, 1.5)
		var a := rng.randf_range(0, TAU)
		var ca := cos(a)
		var sa := sin(a)
		var origin := Vector3(p.x, 0.02, p.y)
		var tint := Color(
			rng.randf_range(0.14, 0.26),
			rng.randf_range(0.26, 0.42),
			rng.randf_range(0.09, 0.18)
		)
		for v in quad:
			var rv := Vector3(v.x * ca - v.z * sa, v.y, v.x * sa + v.z * ca)
			st.set_color(tint)
			st.add_vertex(origin + rv * s)

	var mesh := st.commit()

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mi := MeshInstance3D.new()
	mi.name = "GroundCover"
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
