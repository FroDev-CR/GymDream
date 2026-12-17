extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().size()!=2:
		push_error("Run with --resolution 390x800 --script res://tools/phone_check.gd -- --phone-preview movil-vertical")
		quit(1)
		return
	var g = load("res://main.tscn").instantiate()
	g.save_path = "user://movil-test-%d.json"%Time.get_ticks_usec()
	root.add_child(g)
	await process_frame
	g.reset_demo()
	g.nombre_pendiente = false
	g.skip_tutorial()
	g.ui.toast_panel.hide()
	g.ui.refresh()
	assert(g.ui.phone)
	assert(g.ui.root.get_rect().encloses(g.ui.pause_button.get_parent().get_global_rect()))
	assert(not g.ui.shopping.get_global_rect().intersects(g.ui.pause_button.get_parent().get_global_rect()))
	await snap(g,"gym")
	g.toggle_build_mode()
	g.ui.open_drawer(true)
	assert(g.ui.root.get_rect().encloses(g.ui.drawer.get_global_rect()))
	assert(not g.ui.business.button.is_visible_in_tree())
	assert(not g.ui.pause_button.is_visible_in_tree())
	await snap(g,"store")
	g.ui.close_drawer()
	assert(g.ui.pause_button.is_visible_in_tree())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	quit()
func snap(g,etapa):
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	print("UI ",g.ui.root.size, " panel ",g.ui.drawer.get_global_rect())
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../docs/screens/"+OS.get_cmdline_user_args()[1]+"-"+etapa+".png"))
