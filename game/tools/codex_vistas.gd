extends SceneTree

# Escenas reproducibles para comparar las tarjetas y la colocación de ambas plantas.
func _initialize():
	call_deferred("run")

func run():
	var args = OS.get_cmdline_user_args()
	var g = load("res://main.tscn").instantiate()
	g.save_path = "user://codex-vista-%d.json" % Time.get_ticks_usec()
	root.add_child(g)
	g.set_process(false)
	g.sim.level = 5
	g.coins = 8000
	g.skip_tutorial()
	g.camera.size = 8
	print("Vista inicializada")
	var u = g.ui
	if u.has_method("cerrar_nombre"): u.cerrar_nombre()
	for caso in args.slice(1):
		print("Preparando ",caso)
		u.close_drawer()
		if g.build_mode: g.toggle_build_mode()
		if g.active_floor: g.switch_floor(0)
		match caso:
			"fachada":
				for i in g.Frente.PIEZAS.size(): g.comprar_exterior(g.Frente.PIEZAS.keys()[i],i)
				g.camera.size = 8.9
				g.camera.position = g.view_home+Vector3(0,0,4.6)
			"mural":
				if not g.build_mode: g.toggle_build_mode()
				g.choose_decor("wall_mirror")
				g._place(g.ghost_cell)
				if g.decorations.is_empty():
					push_error("No se pudo colocar el espejo para la captura")
					quit(1)
					return
				var espejo = g.decor_nodes[int(g.decorations.back().uid)]
				if g.build_mode: g.toggle_build_mode()
				g.camera.position = g.view_home+espejo.position
				g.camera.size = 3.6
			"inventario","plantas":
				if g.has_method("iniciar_desde_inventario"):
					if g.inventory.is_empty(): g.grant_reward({"type":"item","kind":"bike","model":"nexo","count":2},"Meta semanal")
					if caso=="plantas":
						if not g.build_mode: g.toggle_build_mode()
						if not g.has_upper_floor: g.build_upper_floor()
						if not g.has_stairs():
							g.place_stairs()
							g._place(g.ghost_cell)
						g.switch_floor(1)
						g.iniciar_desde_inventario(0)
					else:
						u.open_drawer(true)
						u._tab("inventory")
				else: u.open_drawer(true)
			"estilos": u.open_category("wall")
			"nombre","personal":
				u.open_drawer(false)
				if caso=="nombre" and g.has_method("nombrar_club"):
					g.nombrar_club("Club Horizonte")
					u.abrir_nombre()
				if caso=="personal" and u.has_method("abrir_personal"): u.abrir_personal()
			"caminadora","textos":
				u.open_category("machines")
				if caso=="caminadora":
					u._filter_machines(1)
				elif caso=="textos":
					u._filter_machines(4)
			"espejo": u.open_category("decorations")
			"exterior":
				u.open_drawer(true)
				if u.has_method("abrir_exterior"): u.abrir_exterior()
		u.toast_panel.hide()
		for i in 4: await process_frame
		RenderingServer.force_draw(false)
		var imagen = root.get_texture().get_image()
		if caso=="nombre" and u.has_method("abrir_nombre") and u.dialogo_nombre and u.dialogo_nombre.visible:
			var dialogo = u.dialogo_nombre
			imagen = imagen.get_region(Rect2i(dialogo.position,dialogo.size).grow(8).intersection(Rect2i(Vector2i.ZERO,imagen.get_size())))
			dialogo.hide()
		elif u.drawer.visible:
			var escala = Vector2(imagen.get_size()) / u.root.size
			var rect = u.drawer.get_global_rect().grow(6)
			imagen = imagen.get_region(Rect2i(rect.position*escala,rect.size*escala).intersection(Rect2i(Vector2i.ZERO,imagen.get_size())))
		print("Guardando ",caso)
		imagen.save_png(ProjectSettings.globalize_path("res://../docs/screens/codex-%s-%s.png" % [caso,args[0]]))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	quit()
