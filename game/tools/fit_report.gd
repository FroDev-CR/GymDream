extends SceneTree

# Prints how each fixture and catalog item fits its construction footprint,
# in every orientation. Headless:
#   godot --headless --path game --script res://tools/fit_report.gd
const Fit = preload("res://tests/fit.gd")

func _initialize():
	call_deferred("run")

func run():
	var game = load("res://main.tscn").instantiate()
	game.save_path = "user://fit-report.json"
	root.add_child(game)
	game.set_process(false)
	for line in Fit.report(game): print(line)
	var files = Array(DirAccess.get_files_at("res://assets/models/vnb")).map(func(f): return "res://assets/models/vnb/"+f)
	files.append("res://assets/models/vending/vending_machine.glb")
	for path in files:
		var file = str(path).get_file()
		if not (file.ends_with(".fbx") or file.ends_with(".glb")): continue
		var model: Node3D = load(path).instantiate()
		root.add_child(model)
		var box = Fit.world_aabb(model)
		print("%-36s nativo %.2f × %.2f × %.2f m, centro (%.2f, %.2f), piso %.2f" % [file,box.size.x,box.size.z,box.size.y,box.get_center().x,box.get_center().z,box.position.y])
		model.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	quit()
