extends SceneTree
## Génère scenes/chapter1.tscn : niveau ÉDITABLE dans l'éditeur Godot.
## Tous les objets sont de vrais nœuds (GLB instanciés, terrain, triggers),
## modifiables directement dans l'éditeur. À lancer en headless une seule fois.
##
## ATTENTION : ce script écrase TOUTES les éditions manuelles et les passes
## suivantes (ciel HDR + profondeur via upgrade_chapter1_world.gd, puis
## immersion via refine_chapter1_immersion.gd). Après une regénération, relance
## ces deux scripts dans l'ordre, sinon tu perds la végétation et l'ambiance.

const COLLECTIBLE := preload("res://scripts/collectible.gd")
const NPC := preload("res://scripts/npc_simple.gd")
const AMBIENT := preload("res://scripts/ambient_anim.gd")


func _init() -> void:
	var dir := DirAccess.open("res://")
	if dir != null and not dir.dir_exists("scenes"):
		dir.make_dir("scenes")

	var root := Node3D.new()
	root.name = "Chapter1"
	root.set_script(load("res://scripts/main.gd"))

	_build_environment(root)
	_build_terrain(root)

	var decor := Node3D.new()
	decor.name = "Decor"
	root.add_child(decor)
	_build_nest(decor)
	_build_grove(decor)
	_build_forest(decor)
	_build_rocks(decor)
	_build_clearing(decor)

	_build_collectibles(root)
	_build_npcs(root)
	_build_markers(root)
	_build_triggers(root)

	# Ciel panoramique, profondeur et limites de bord (nœuds éditables).
	WorldDepth.apply(root)

	# Important : PackedScene.pack() n'écrit que les nœuds "possédés" par la racine.
	WorldDepth.finish(root)

	var ps := PackedScene.new()
	var err := ps.pack(root)
	print("PACK_ERR=", err)
	var err2 := ResourceSaver.save(ps, "res://scenes/chapter1.tscn")
	print("SAVE_ERR=", err2, " nodes=", root.get_child_count())
	quit()


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------
func _set_owner_recursive(node: Node, owner: Node) -> void:
	for child in node.get_children():
		child.owner = owner
		_set_owner_recursive(child, owner)


func glb(parent: Node, path: String, node_name: String, pos: Vector3,
		rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Node3D:
	var packed: PackedScene = load(path)
	if packed == null:
		push_warning("GLB introuvable: " + path)
		return null
	var n := packed.instantiate() as Node3D
	if n == null:
		return null
	n.name = node_name
	n.position = pos
	n.rotation_degrees = rot
	n.scale = scl
	parent.add_child(n)
	return n


func ground(parent: Node, node_name: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.name = "Collision"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)


func slope(parent: Node, node_name: String, pos: Vector3, size: Vector3, color: Color, rot: Vector3) -> void:
	ground(parent, node_name, pos, size, color)
	var b := parent.get_node_or_null(node_name) as StaticBody3D
	if b:
		b.rotation_degrees = rot


# ----------------------------------------------------------------------------
# Environment / lumières (éditables aussi)
# ----------------------------------------------------------------------------
func _build_environment(root: Node) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.52, 0.88)
	sky_mat.sky_horizon_color = Color(0.90, 0.74, 0.58)
	sky_mat.ground_bottom_color = Color(0.28, 0.24, 0.18)
	sky_mat.ground_horizon_color = Color(0.78, 0.66, 0.52)
	sky_mat.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.78, 0.68)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.72, 0.62)
	env.fog_density = 0.0025
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-38, -35, 0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	root.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.rotation_degrees = Vector3(-18, 140, 0)
	fill.light_color = Color(0.62, 0.74, 0.95)
	fill.light_energy = 0.25
	fill.shadow_enabled = false
	root.add_child(fill)


# ----------------------------------------------------------------------------
# Terrain (long, vert, varié)
# ----------------------------------------------------------------------------
func _build_terrain(root: Node) -> void:
	var terrain := Node3D.new()
	terrain.name = "Terrain"
	root.add_child(terrain)
	var earth := Color(0.48, 0.36, 0.24)
	var grass := Color(0.34, 0.46, 0.24)
	var dark := Color(0.38, 0.29, 0.20)

	ground(terrain, "Ground_Main_1", Vector3(0, -0.6, -10), Vector3(50, 1.2, 55), earth)
	ground(terrain, "Ground_Main_2", Vector3(0, -0.6, -60), Vector3(55, 1.2, 55), earth)
	ground(terrain, "Ground_Main_3", Vector3(0, -0.6, -105), Vector3(55, 1.2, 45), earth)
	ground(terrain, "Ground_Side_West", Vector3(-20, -0.45, -25), Vector3(22, 0.9, 40), dark)
	ground(terrain, "Ground_Side_East", Vector3(20, -0.45, -28), Vector3(20, 0.9, 40), dark)

	ground(terrain, "Grass_Nest", Vector3(0, -0.02, -2), Vector3(10, 0.08, 14), grass)
	ground(terrain, "Grass_Grove", Vector3(-2, -0.02, -18), Vector3(14, 0.08, 20), grass)
	ground(terrain, "Grass_Grove_East", Vector3(8, -0.02, -32), Vector3(14, 0.08, 20), grass)
	ground(terrain, "Grass_Deep", Vector3(-4, -0.02, -48), Vector3(14, 0.08, 22), grass)
	ground(terrain, "Grass_Rocks", Vector3(0, -0.02, -72), Vector3(18, 0.08, 22), Color(0.30, 0.42, 0.22))
	ground(terrain, "Grass_Clearing", Vector3(0, -0.02, -95), Vector3(20, 0.08, 24), Color(0.28, 0.44, 0.20))
	ground(terrain, "Grass_Forest_West", Vector3(-18, -0.02, -35), Vector3(10, 0.08, 18), Color(0.32, 0.44, 0.22))
	ground(terrain, "Grass_Forest_East", Vector3(18, -0.02, -40), Vector3(10, 0.08, 18), Color(0.32, 0.44, 0.22))
	ground(terrain, "Forest_Floor_East", Vector3(10, -0.01, -40), Vector3(26, 0.08, 20), Color(0.26, 0.44, 0.20))
	ground(terrain, "Forest_Floor_Deep", Vector3(0, -0.01, -58), Vector3(30, 0.08, 22), Color(0.24, 0.42, 0.18))
	ground(terrain, "Forest_Floor_West", Vector3(-10, -0.01, -46), Vector3(16, 0.08, 18), Color(0.28, 0.46, 0.20))

	slope(terrain, "Mound_Grove", Vector3(-6, 0.25, -14), Vector3(6, 0.5, 4), earth, Vector3(0, 0, -8))
	slope(terrain, "Mound_Forest", Vector3(10, 0.3, -34), Vector3(7, 0.6, 5), earth, Vector3(0, 0, 10))
	slope(terrain, "Mound_Rocks", Vector3(-10, 0.35, -52), Vector3(8, 0.7, 5), dark, Vector3(0, 0, -10))


# ----------------------------------------------------------------------------
# Décor (noms explicites = modification facile dans l'éditeur)
# ----------------------------------------------------------------------------
func _build_nest(decor: Node) -> void:
	var g := Node3D.new(); g.name = "01_Nest"; decor.add_child(g)
	glb(g, "res://assets/nest_home.glb", "Nest_Home", Vector3(-2.8, 0, 4.2), Vector3(0, 18, 0))
	glb(g, "res://assets/baobab_hero.glb", "Baobab_Start", Vector3(-7, 0, 1), Vector3(0, -10, 0), Vector3(0.75, 0.75, 0.75))
	glb(g, "res://assets/plant_tropical_01.glb", "Plant_Start_1", Vector3(-4.5, 0, 7.0), Vector3(0, 20, 0))
	glb(g, "res://assets/plant_tropical_01.glb", "Plant_Start_2", Vector3(2.5, 0, 6.5), Vector3(0, -40, 0), Vector3(0.9, 0.9, 0.9))
	glb(g, "res://assets/plant_tropical_02.glb", "Plant_Start_3", Vector3(4.0, 0, 1.5), Vector3(0, 55, 0))
	glb(g, "res://assets/plant_tropical_01.glb", "Plant_Start_4", Vector3(-9.5, 0, 6.5), Vector3(0, 80, 0), Vector3(1.1, 1.1, 1.1))
	glb(g, "res://assets/decor/rochers_groupe.glb", "Rocks_Guide_1", Vector3(2.8, 0, -4.5), Vector3(0, 15, 0))
	glb(g, "res://assets/rock_platform_02.glb", "Rock_Guide_2", Vector3(-5.5, 0, -6.5), Vector3(0, -25, 0))


func _build_grove(decor: Node) -> void:
	var g := Node3D.new(); g.name = "02_MangoGrove"; decor.add_child(g)
	glb(g, "res://assets/decor/arbre_fruitier_mangue.glb", "MangoTree_1", Vector3(-6, 0, -16), Vector3(0, 15, 0))
	glb(g, "res://assets/decor/arbre_fruitier_mangue.glb", "MangoTree_2", Vector3(4, 0, -22), Vector3(0, -35, 0), Vector3(1.05, 1.05, 1.05))
	glb(g, "res://assets/decor/arbre_fruitier_litchi.glb", "LitchiTree_1", Vector3(-14, 0, -24), Vector3(0, 60, 0))
	glb(g, "res://assets/decor/arbre_fruitier_mangue.glb", "MangoTree_3", Vector3(12, 0, -16), Vector3(0, 120, 0), Vector3(0.95, 0.95, 0.95))
	glb(g, "res://assets/plant_tropical_01.glb", "Bush_1", Vector3(-2, 0, -13), Vector3(0, 20, 0))
	glb(g, "res://assets/plant_tropical_01.glb", "Bush_2", Vector3(8, 0, -18), Vector3(0, -50, 0), Vector3(1.1, 1.1, 1.1))
	glb(g, "res://assets/plant_tropical_02.glb", "Bush_3", Vector3(-10, 0, -18), Vector3(0, 30, 0))
	glb(g, "res://assets/plant_tropical_02.glb", "Bush_4", Vector3(14, 0, -26), Vector3(0, -20, 0))
	glb(g, "res://assets/plant_tropical_01.glb", "Bush_5", Vector3(-16, 0, -30), Vector3(0, 90, 0))
	glb(g, "res://assets/decor/rochers_groupe.glb", "Rocks_Grove_1", Vector3(-1, 0, -27), Vector3(0, -10, 0))
	glb(g, "res://assets/rock_platform_01.glb", "Rock_Grove_2", Vector3(9, 0, -30), Vector3(0, 35, 0))
	glb(g, "res://assets/rock_platform_02.glb", "Rock_Grove_3", Vector3(-18, 0, -14), Vector3(0, 10, 0))
	glb(g, "res://assets/branch_bridge.glb", "FallenBranch_Grove", Vector3(-10.5, 0.35, -20.5), Vector3(0, 75, 0), Vector3(0.9, 0.9, 0.9))
	glb(g, "res://assets/mango_prop.glb", "FallenMango_1", Vector3(-3.8, 0.05, -12.5), Vector3(0, 0, 0), Vector3(0.8, 0.8, 0.8))
	glb(g, "res://assets/mango_prop.glb", "FallenMango_2", Vector3(-4.2, 0.05, -12.0), Vector3(20, 40, 0), Vector3(0.7, 0.7, 0.7))


func _build_forest(decor: Node) -> void:
	var g := Node3D.new(); g.name = "03_ElevatedForest"; decor.add_child(g)
	glb(g, "res://assets/baobab_hero.glb", "Baobab_Forest_1", Vector3(18, 0, -24), Vector3(0, -30, 0))
	glb(g, "res://assets/decor/arbre_fruitier_mangue.glb", "MangoTree_F1", Vector3(22, 0, -14), Vector3(0, 10, 0))
	glb(g, "res://assets/decor/arbre_fruitier_litchi.glb", "LitchiTree_F1", Vector3(24, 0, -34), Vector3(0, -40, 0))
	glb(g, "res://assets/decor/arbre_fruitier_mangue.glb", "MangoTree_F2", Vector3(6, 0, -34), Vector3(0, 20, 0), Vector3(0.95, 0.95, 0.95))
	glb(g, "res://assets/baobab_hero.glb", "Baobab_Forest_2", Vector3(10, 0, -44), Vector3(0, 40, 0), Vector3(0.95, 0.95, 0.95))
	glb(g, "res://assets/decor/arbre_fruitier_mangue.glb", "MangoTree_F3", Vector3(-6, 0, -42), Vector3(0, -15, 0))
	glb(g, "res://assets/decor/arbre_fruitier_litchi.glb", "LitchiTree_F2", Vector3(16, 0, -54), Vector3(0, 70, 0))
	glb(g, "res://assets/baobab_hero.glb", "Baobab_Forest_3", Vector3(-14, 0, -58), Vector3(0, 15, 0), Vector3(0.85, 0.85, 0.85))
	glb(g, "res://assets/decor/arbre_fruitier_mangue.glb", "MangoTree_F4", Vector3(8, 0, -62), Vector3(0, -25, 0))
	glb(g, "res://assets/decor/arbre_fruitier_litchi.glb", "LitchiTree_F3", Vector3(-2, 0, -66), Vector3(0, 35, 0))

	# Pont 1 : entre deux rochers
	glb(g, "res://assets/rock_platform_01.glb", "Bridge_1_Rock_A", Vector3(14.5, 0, -16), Vector3(0, 15, 0))
	glb(g, "res://assets/rock_platform_01.glb", "Bridge_1_Rock_B", Vector3(20.5, 0, -16), Vector3(0, -10, 0))
	glb(g, "res://assets/decor/pont_branches_long.glb", "Bridge_1_Long", Vector3(17.5, 1.15, -16))
	# Pont 2 : vers la forêt profonde
	glb(g, "res://assets/rock_platform_02.glb", "Bridge_2_Rock_A", Vector3(12, 0, -33), Vector3(0, 10, 0))
	glb(g, "res://assets/rock_platform_02.glb", "Bridge_2_Rock_B", Vector3(16.8, 0, -38.5), Vector3(0, -15, 0))
	glb(g, "res://assets/decor/pont_branches_courbe.glb", "Bridge_2_Curve", Vector3(14.4, 0.95, -35.8), Vector3(0, -40, 0))
	# Pont 3 : traversée plus loin
	glb(g, "res://assets/rock_platform_01.glb", "Bridge_3_Rock_A", Vector3(-8, 0, -50), Vector3(0, 25, 0))
	glb(g, "res://assets/rock_platform_01.glb", "Bridge_3_Rock_B", Vector3(-2, 0, -50), Vector3(0, -10, 0))
	glb(g, "res://assets/branch_bridge.glb", "Bridge_3_Branch", Vector3(-5, 1.0, -50), Vector3(0, 90, 0), Vector3(0.95, 0.95, 0.95))

	glb(g, "res://assets/rock_platform_01.glb", "ClimbRock_1", Vector3(20, 0, -30), Vector3(0, 15, 0))
	glb(g, "res://assets/decor/rochers_groupe.glb", "ClimbRocks_2", Vector3(6.5, 0, -46.5), Vector3(0, 40, 0))
	glb(g, "res://assets/decor/rochers_groupe.glb", "ClimbRocks_3", Vector3(24, 0, -48), Vector3(0, -10, 0))
	glb(g, "res://assets/rock_platform_02.glb", "ClimbRock_4", Vector3(-16, 0, -44), Vector3(0, 20, 0))
	glb(g, "res://assets/decor/rochers_groupe.glb", "ClimbRocks_5", Vector3(14, 0, -60), Vector3(0, 10, 0))

	var plants2 := [Vector3(22,0,-22), Vector3(13,0,-12), Vector3(9,0,-44), Vector3(26,0,-28), Vector3(17,0,-44), Vector3(5,0,-28),
		Vector3(-10,0,-40), Vector3(-18,0,-52), Vector3(20,0,-56), Vector3(4,0,-58), Vector3(-6,0,-62), Vector3(12,0,-66)]
	for i in range(plants2.size()):
		var p: Vector3 = plants2[i]
		glb(g, "res://assets/plant_tropical_02.glb", "Fern_%02d" % (i + 1), p,
			Vector3(0, fmod(absf(p.x * 7.0 + p.z), 360.0), 0))
	var plants1 := [Vector3(13,0,-20), Vector3(25,0,-18), Vector3(21,0,-38), Vector3(8,0,-24), Vector3(15,0,-46), Vector3(27,0,-40),
		Vector3(-14,0,-36), Vector3(-20,0,-46), Vector3(18,0,-50), Vector3(2,0,-52), Vector3(-8,0,-66), Vector3(16,0,-64),
		Vector3(24,0,-60), Vector3(-22,0,-60)]
	for i in range(plants1.size()):
		var p: Vector3 = plants1[i]
		glb(g, "res://assets/plant_tropical_01.glb", "Bush_F_%02d" % (i + 1), p,
			Vector3(0, fmod(absf(p.z * 3.0 + p.x), 360.0), 0), Vector3(1.1, 1.1, 1.1))
	glb(g, "res://assets/checkpoint_totem.glb", "Checkpoint_Totem", Vector3(12.5, 0, -12.5), Vector3(0, 20, 0))


func _build_rocks(decor: Node) -> void:
	var g := Node3D.new(); g.name = "04_RockyPassage"; decor.add_child(g)
	glb(g, "res://assets/decor/falaise_01.glb", "Cliff_1", Vector3(-12, 0, -78), Vector3(0, 20, 0))
	glb(g, "res://assets/decor/falaise_02.glb", "Cliff_2", Vector3(12, 0, -82), Vector3(0, -15, 0))
	glb(g, "res://assets/decor/rochers_groupe.glb", "Rocks_Pass_1", Vector3(0, 0, -72))
	glb(g, "res://assets/decor/rochers_groupe.glb", "Rocks_Pass_2", Vector3(3.5, 0, -84), Vector3(0, 90, 0), Vector3(0.9, 0.9, 0.9))
	glb(g, "res://assets/rock_platform_01.glb", "Rock_Pass_3", Vector3(-4.5, 0, -86), Vector3(0, -10, 0))
	glb(g, "res://assets/rock_platform_02.glb", "Rock_Pass_4", Vector3(6, 0, -74), Vector3(0, 25, 0))
	glb(g, "res://assets/plant_tropical_01.glb", "Pass_Bush_1", Vector3(-6, 0, -72), Vector3(0, 50, 0), Vector3(1.1, 1.1, 1.1))
	glb(g, "res://assets/plant_tropical_02.glb", "Pass_Fern_1", Vector3(8, 0, -74), Vector3(0, -40, 0))
	glb(g, "res://assets/plant_tropical_01.glb", "Pass_Bush_2", Vector3(-9, 0, -84), Vector3(0, 15, 0))
	glb(g, "res://assets/plant_tropical_02.glb", "Pass_Fern_2", Vector3(10, 0, -88), Vector3(0, -20, 0))
	glb(g, "res://assets/mango_prop.glb", "Clue_FallenMango", Vector3(-0.8, 0.05, -76.5), Vector3(0, 10, 0), Vector3(0.7, 0.7, 0.7))
	glb(g, "res://assets/branch_bridge.glb", "Clue_BrokenBranch", Vector3(3.5, 0.1, -76), Vector3(90, 15, 0), Vector3(0.35, 0.35, 0.35))
	glb(g, "res://assets/rock_platform_02.glb", "Clue_ScratchRock", Vector3(-2.5, 0, -80), Vector3(0, 35, 0), Vector3(0.7, 0.7, 0.7))


func _build_clearing(decor: Node) -> void:
	var g := Node3D.new(); g.name = "05_AncientClearing"; decor.add_child(g)
	glb(g, "res://assets/decor/ruine_arche.glb", "Ruin_Arch", Vector3(0, 0, -100))
	glb(g, "res://assets/decor/ruine_colonne.glb", "Ruin_Column_1", Vector3(-6, 0, -96), Vector3(0, 25, 0))
	glb(g, "res://assets/decor/ruine_colonne.glb", "Ruin_Column_2", Vector3(7, 0, -104), Vector3(0, -35, 0), Vector3(1, 1, 0.9))
	glb(g, "res://assets/decor/ruine_mur.glb", "Ruin_Wall_1", Vector3(-9, 0, -104), Vector3(0, 30, 0))
	glb(g, "res://assets/decor/ruine_mur.glb", "Ruin_Wall_2", Vector3(9, 0, -95), Vector3(0, -20, 0))
	glb(g, "res://assets/decor/rochers_groupe.glb", "Clearing_Rocks_1", Vector3(4, 0, -90), Vector3(0, 15, 0))
	glb(g, "res://assets/decor/rochers_groupe.glb", "Clearing_Rocks_2", Vector3(-5, 0, -108), Vector3(0, -30, 0))
	glb(g, "res://assets/plant_tropical_02.glb", "Clearing_Fern_1", Vector3(-11, 0, -92), Vector3(0, 20, 0), Vector3(1.1, 1.1, 1.1))
	glb(g, "res://assets/plant_tropical_01.glb", "Clearing_Bush_1", Vector3(11, 0, -100), Vector3(0, -60, 0), Vector3(1.1, 1.1, 1.1))
	glb(g, "res://assets/plant_tropical_02.glb", "Clearing_Fern_2", Vector3(2, 0, -108), Vector3(0, 45, 0))
	glb(g, "res://assets/baobab_hero.glb", "Baobab_Clearing", Vector3(-15, 0, -102), Vector3(0, 40, 0), Vector3(0.8, 0.8, 0.8))

	# Marqueur mystérieux
	var glow := MeshInstance3D.new()
	glow.name = "Mystery_Orb"
	var sm := SphereMesh.new(); sm.radius = 0.35; sm.height = 0.7
	glow.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.9, 1.0, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.8, 1.0)
	mat.emission_energy_multiplier = 2.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.material_override = mat
	glow.position = Vector3(0, 1.2, -102)
	g.add_child(glow)
	var om := OmniLight3D.new()
	om.name = "Mystery_Light"
	om.light_color = Color(0.4, 0.85, 1.0)
	om.light_energy = 1.2
	om.omni_range = 6.0
	om.position = Vector3(0, 1.4, -102)
	g.add_child(om)


# ----------------------------------------------------------------------------
# Collectibles / PNJ / marqueurs / triggers
# ----------------------------------------------------------------------------
func _build_collectibles(root: Node) -> void:
	var g := Node3D.new(); g.name = "Collectibles"; root.add_child(g)
	var spots := [Vector3(-5.8, 0.85, -15.8), Vector3(4.2, 0.85, -21.8),
		Vector3(17.5, 1.65, -16.0), Vector3(9.5, 6.2, -44.0), Vector3(-2.5, 0.85, -72.0)]
	for i in range(spots.size()):
		var c := Area3D.new()
		c.name = "Mango_%d" % (i + 1)
		c.position = spots[i]
		c.set_script(COLLECTIBLE)
		g.add_child(c)


func _add_npc(parent: Node, node_name: String, path: String, anim: String,
		scale: float, pos: Vector3, yaw: float, radius: float) -> void:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	n.set_script(NPC)
	n.set("glb_path", path)
	n.set("anim_name", anim)
	n.set("scale_factor", scale)
	n.set("yaw_degrees", yaw)
	parent.add_child(n)

	var body := StaticBody3D.new()
	body.name = node_name + "_Collision"
	body.position = pos + Vector3(0, radius, 0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = maxf(radius * 2.0, 0.8)
	cs.shape = cap
	body.add_child(cs)
	parent.add_child(body)


func _build_npcs(root: Node) -> void:
	var g := Node3D.new(); g.name = "NPCs"; root.add_child(g)
	_add_npc(g, "NPC_Sifaka", "res://assets/characters/sifaka.glb", "idle", 1.25, Vector3(-8.5, 0, -10.5), 35, 0.45)
	_add_npc(g, "NPC_TortueRadiee", "res://assets/characters/tortue_radiee.glb", "walk", 1.1, Vector3(-12.5, 0, -30), -20, 0.55)
	_add_npc(g, "NPC_AyeAye", "res://assets/characters/aye_aye.glb", "idle", 1.15, Vector3(18.2, 1.15, -15.2), 210, 0.35)
	_add_npc(g, "NPC_Cameleon", "res://assets/characters/cameleon.glb", "idle", 1.1, Vector3(-4.0, 0.1, -56.5), 80, 0.25)

	var butterflies := [Vector3(-1.5, 1.8, 2.5), Vector3(-8.0, 2.2, -14.0), Vector3(7.5, 2.8, -24.0), Vector3(0.0, 2.2, -78.0)]
	for i in range(butterflies.size()):
		var holder := Node3D.new()
		holder.name = "Butterfly_%d" % (i + 1)
		holder.position = butterflies[i]
		holder.scale = Vector3.ONE * (0.9 if i != 2 else 1.0)
		holder.set_script(AMBIENT)
		var b: Node3D = glb(holder, "res://assets/butterfly.glb", "Model", Vector3.ZERO)
		if b:
			b.position = Vector3.ZERO
		g.add_child(holder)


func _build_markers(root: Node) -> void:
	var g := Node3D.new(); g.name = "Markers"; root.add_child(g)
	var spawn := Marker3D.new(); spawn.name = "PlayerSpawn"; spawn.position = Vector3(0, 1.0, 4.5); g.add_child(spawn)
	var fosa := Marker3D.new(); fosa.name = "FosaSpawn"; fosa.position = Vector3(0, 0.5, -86); g.add_child(fosa)


func _build_triggers(root: Node) -> void:
	var g := Node3D.new(); g.name = "Triggers"; root.add_child(g)
	var area := Area3D.new()
	area.name = "ClearingEnd"
	area.position = Vector3(0, 1.0, -100)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 3, 8)
	cs.shape = box
	area.add_child(cs)
	# Connexion au script racine (main.gd) après chargement de la scène
	area.add_to_group("chapter_end_trigger")
	g.add_child(area)
