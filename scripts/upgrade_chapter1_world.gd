extends SceneTree
## Ajoute ciel réaliste + profondeur + limites à la scène existante
## SANS écraser les modifications manuelles déjà faites dans chapter1.tscn.

func _init() -> void:
	var packed: PackedScene = load("res://scenes/chapter1.tscn")
	if packed == null:
		push_error("chapter1.tscn introuvable")
		quit()
		return
	var root := packed.instantiate() as Node3D
	if root == null:
		push_error("Racine invalide")
		quit()
		return

	WorldDepth.apply(root)
	WorldDepth.finish(root)

	var out := PackedScene.new()
	var e := out.pack(root)
	print("PACK_ERR=", e)
	var e2 := ResourceSaver.save(out, "res://scenes/chapter1.tscn")
	print("SAVE_ERR=", e2)
	quit()
