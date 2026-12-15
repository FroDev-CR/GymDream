extends SceneTree

# Renders a client in each pose from the side (+x) and front (+z), with a red
# marker at +z, to check facing, proportions and seated poses. Needs a window:
#   godot --path game --script res://tools/character_views.gd -- <out_dir>
const Visitor = preload("res://scripts/visitor.gd")

func _initialize():
	call_deferred("run")

func run():
	var out = OS.get_cmdline_user_args()[0]
	var viewport = SubViewport.new()
	viewport.size = Vector2i(360,420)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50,30,0)
	viewport.add_child(sun)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.2
	viewport.add_child(camera)
	var marker = MeshInstance3D.new()
	marker.mesh = SphereMesh.new()
	marker.scale = Vector3.ONE*0.1
	marker.position = Vector3(0,0.05,0.7)
	viewport.add_child(marker)
	var person = Visitor.new()
	var who = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size()>1 else "sofia"
	var look = Visitor.look_for(who.trim_prefix("model:"))
	if who.begins_with("model:"): look.model = who.trim_prefix("model:")
	person.apply_look(look)
	viewport.add_child(person)
	for action in ["idle","walk","run","bike","row"]:
		for i in range(12):
			person.animate(1.0/30.0,action)
			await process_frame
		for view in [["lado",Vector3(6,0.9,0)],["frente",Vector3(0,0.9,6)]]:
			camera.position = view[1]
			camera.look_at(Vector3(0,0.9,0),Vector3.UP)
			person.animate(0.0,action)
			await process_frame
			await RenderingServer.frame_post_draw
			viewport.get_texture().get_image().save_png(out.path_join(action+"-"+view[0]+".png"))
	quit()
