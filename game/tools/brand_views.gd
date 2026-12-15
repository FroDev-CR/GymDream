extends SceneTree

# Close-ups of every branded machine, lit like the gym, from the game's camera
# angle and from the opposite side. Needs a window (no --headless):
#   godot --path game --resolution 1200x800 --script res://tools/brand_views.gd -- <out_dir> [prefix] [filter]
const Art = preload("res://scripts/art.gd")
const Room = preload("res://scripts/room.gd")
const Brands = preload("res://scripts/brands.gd")
const Strength = preload("res://scripts/strength_art.gd")

const VIEWS = {"juego":Vector3(11,9.43,11),"lado":Vector3(-11,7.0,8)}

func _initialize():
	call_deferred("run")

func _machines() -> Array:
	var list = []
	for i in range(4): list.append({"name":"bici-"+str(Brands.brand_for("bike",["kora","nexo","vertice","aster"][i])),"build":func(at): return Art.bike(at,Vector3.ZERO,i)})
	list.append({"name":"caminadora","build":func(at): return Art.treadmill(at,Vector3.ZERO)})
	list.append({"name":"remo","build":func(at): return Art.rower(at,Vector3.ZERO)})
	list.append({"name":"banca","build":func(at): return Art.bench(at,Vector3.ZERO,Art.material(Color("c97b5f")),Art.material(Color("4a4e57")))})
	list.append({"name":"pesas","build":func(at):
		var holder = Node3D.new()
		at.add_child(holder)
		Art.weight_rack(holder,Vector3.ZERO)
		return holder})
	list.append({"name":"mancuernas","build":func(at): return Strength.dumbbell_station(at,Vector3.ZERO)})
	list.append({"name":"press","build":func(at): return Strength.bench_press(at,Vector3.ZERO)})
	list.append({"name":"bebidas","build":func(at): return Art.vending(at,Vector3.ZERO,"drink")})
	list.append({"name":"snacks","build":func(at): return Art.vending(at,Vector3.ZERO,"snack")})
	return list

func run():
	var args = OS.get_cmdline_user_args()
	var out = args[0] if args.size()>0 else ProjectSettings.globalize_path("user://")
	var prefix = args[1] if args.size()>1 else "marcas"
	var only = args[2] if args.size()>2 else ""
	RenderingServer.set_default_clear_color(Color("e9dfcf"))
	var stage = Node3D.new()
	root.add_child(stage)
	Room.lighting(stage)
	Art.box(stage,Vector3(0,-0.02,0),Vector3(4,0.04,4),Art.material(Color("e3d6bf")),0.01)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	for entry in _machines():
		if not only.is_empty() and not str(entry.name).contains(only): continue
		var machine: Node3D = entry.build.call(stage)
		var bounds = _bounds(machine)
		for view in VIEWS:
			camera.position = bounds.get_center()+VIEWS[view]
			camera.look_at(bounds.get_center())
			camera.size = bounds.get_longest_axis_size()*1.4
			for i in range(4): await process_frame
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_png(out.path_join("%s-%s-%s.png" % [prefix,entry.name,view]))
		machine.queue_free()
		await process_frame
	quit()

func _bounds(node: Node3D) -> AABB:
	var box = AABB()
	var first = true
	for mesh in node.find_children("*","MeshInstance3D",true,false):
		var world: AABB = mesh.global_transform*mesh.get_aabb()
		box = world if first else box.merge(world)
		first = false
	return box
