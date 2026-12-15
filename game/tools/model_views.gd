extends SceneTree

# Renders every imported model from the side (+x) with a red marker at local
# +z, to check which way each one faces. Needs a window:
#   godot --path game --script res://tools/model_views.gd -- <out_dir>
const Models = ["res://assets/models/vending/vending_machine.glb","Exercise_Bike+Exercise_Bike_Seat+Exercise_Bike_Pedal_A+Exercise_Bike_Pedal_B","Treadmill_1_Main","Stationary_Rowing_Machine","Flat_Bench","Weight_Stand_1"]

func _initialize():
	call_deferred("run")

func run():
	var out = OS.get_cmdline_user_args()[0]
	var viewport = SubViewport.new()
	viewport.size = Vector2i(480,360)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50,30,0)
	viewport.add_child(sun)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.6
	viewport.add_child(camera)
	for name in Models:
		var model = Node3D.new()
		for part in name.split("+"): model.add_child(load(part if part.begins_with("res://") else "res://assets/models/vnb/"+part+".fbx").instantiate())
		viewport.add_child(model)
		var marker = MeshInstance3D.new()
		marker.mesh = SphereMesh.new()
		marker.scale = Vector3.ONE*0.15
		var red = StandardMaterial3D.new()
		red.albedo_color = Color.RED
		marker.material_override = red
		marker.position = Vector3(0,0.1,1.0)
		viewport.add_child(marker)
		for view in [["lado",Vector3(6,0.7,0)],["arriba",Vector3(0.01,6,0)],["frente",Vector3(0,0.7,6)]]:
			camera.position = view[1]
			camera.look_at(Vector3(0,0.6 if view[0]=="lado" else 0,0),Vector3.UP if view[0]=="lado" else Vector3.FORWARD)
			for i in range(3): await process_frame
			await RenderingServer.frame_post_draw
			viewport.get_texture().get_image().save_png(out.path_join(name.get_slice("+",0).get_file().get_basename()+"-"+view[0]+".png"))
		model.queue_free()
		marker.queue_free()
		await process_frame
	quit()
