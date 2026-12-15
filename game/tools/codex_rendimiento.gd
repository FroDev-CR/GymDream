extends SceneTree

# Ejecutar con renderizador gráfico y --disable-vsync, a la misma resolución.
# Se congela el calendario para que no cambie la población entre muestras.
const CALENTAMIENTO = 30
const MUESTRAS = 120

func _initialize():
	call_deferred("medir")

func medir():
	if DisplayServer.get_name()=="headless":
		push_error("El medidor necesita una ventana con renderizado 3D.")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var g = load("res://main.tscn").instantiate()
	g.save_path = "user://rendimiento-%d.json" % Time.get_ticks_usec()
	root.add_child(g)
	g.set_process(false)
	g.skip_tutorial()
	g.camera.size = 9.4
	g.ui.toast_panel.hide()
	var personas = g.customer_nodes.values()
	var filas = PackedStringArray()
	for cantidad in [0,5,10]:
		for i in personas.size():
			personas[i].visible = i<cantidad
			personas[i].position = Vector3(-1.3+(i%5)*0.65,0.06,0.45+floori(i/5.0)*0.85)
		var milis: Array[float] = []
		var llamadas: Array[int] = []
		var anterior = Time.get_ticks_usec()
		for cuadro in CALENTAMIENTO+MUESTRAS:
			for i in cantidad: personas[i].animate(1.0/60.0,"idle")
			# Las actualizaciones del HUD, cámara de espejo y dibujo siguen activas.
			if cuadro%12==0: g.ui.refresh()
			await process_frame
			var ahora = Time.get_ticks_usec()
			if cuadro>=CALENTAMIENTO:
				milis.append((ahora-anterior)/1000.0)
				llamadas.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			anterior = ahora
		milis.sort()
		llamadas.sort()
		var materiales = {}
		for nodo in g.find_children("*","MeshInstance3D",true,false):
			if nodo.mesh:
				for i in nodo.mesh.get_surface_count():
					var mat = nodo.get_active_material(i)
					if mat: materiales[mat.get_rid()] = true
		for nodo in g.find_children("*","MultiMeshInstance3D",true,false):
			if nodo.material_override: materiales[nodo.material_override.get_rid()] = true
		var linea = "%d | %.2f | %.2f | %d | %d | %d" % [cantidad,milis[MUESTRAS/2],milis[ceili(MUESTRAS*0.95)-1],llamadas[MUESTRAS/2],g.find_children("*","",true,false).size()+1,materiales.size()]
		print("MEDICION ",linea)
		filas.append(linea)
	var etiqueta = Label.new()
	g.ui.root.add_child(etiqueta)
	etiqueta.add_theme_stylebox_override("normal",g.ui.style(Color("244e43"),12))
	etiqueta.position = Vector2(25,100)
	etiqueta.text = "Rendimiento · %s\nClientes | ms mediana | ms p95 | dibujos | nodos | materiales\n%s" % [g.map_traits().name,"\n".join(filas)]
	for i in 4: await process_frame
	RenderingServer.force_draw(false)
	var args = OS.get_cmdline_user_args()
	var etapa = "antes" if "antes" in args else "despues"
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../docs/screens/codex-rendimiento-"+etapa+".png"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	quit()
