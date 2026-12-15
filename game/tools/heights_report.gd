extends SceneTree

# Prints real-world heights (metres) of the desk, machines and characters, so
# people can be checked against the furniture they use:
#   godot --headless --path game --script res://tools/heights_report.gd
const Fit = preload("res://tests/fit.gd")

func _initialize():
	call_deferred("run")

func run():
	var game = load("res://main.tscn").instantiate()
	game.save_path = "user://heights-%d.json" % Time.get_ticks_usec()
	root.add_child(game)
	game.set_process(false)
	await process_frame
	for id in game.fixture_nodes:
		var box = Fit.world_aabb(game.fixture_nodes[id])
		print("fixture %s: %.2f m tall" % [id,box.end.y])
		for part in game.fixture_nodes[id].get_children():
			if part is MeshInstance3D: print("  mesh top %.2f, size %s" % [(part.global_transform*part.get_aabb()).end.y,part.get_aabb().size])
			elif part is Node3D: print("  model top %.2f" % Fit.world_aabb(part).end.y)
	game.coins = 5000
	game.sim.level = 5
	for item in [{"uid":-901,"kind":"bike","model":"kora","x":9,"y":6,"turns":0},{"uid":-902,"kind":"rower","x":12,"y":6,"turns":0}]:
		game._spawn_decoration(item)
	await process_frame
	for uid in game.decor_nodes:
		var node = game.decor_nodes[uid]
		print("decor %s: %.2f m tall" % [node.name,Fit.world_aabb(node).end.y])
	for id in game.customer_nodes:
		print("client %s: %.2f m standing" % [id,game.customer_nodes[id].standing_height()])
	quit()
