extends RefCounted

func run(t,g):
	probar_vistas(t,g)
	probar_mapas(t,g)
	probar_render(t,g)
	g.reset_demo()
	var saldo = g.coins
	t.check(g.grant_reward({"type":"item","kind":"bike","model":"nexo","count":2},"Meta"),"La recompensa entra al inventario")
	g.iniciar_desde_inventario(0)
	g.cancel_placement()
	t.check(g.inventory[0].count==2,"Cancelar conserva el lote")
	g.iniciar_desde_inventario(0)
	g._place(g.ghost_cell)
	t.check(g.inventory[0].count==1 and g.coins==saldo,"Colocar del inventario consume una unidad sin cobrar")
	var item = g.decorations.back()
	item.condition = 63.0
	g.select_item(item.uid)
	g.guardar_seleccion()
	t.check(g.inventory.size()==2 and g.inventory.back().condition==63 and g.decorations.is_empty(),"Guardar conserva el desgaste y retira la pieza")
	t.check(g.grant_reward({"type":"cosmetic","id":"pared_salvia"},"Meta") and g.coins==saldo,"Premio cosmético sin cobro")
	var copia = load("res://main.tscn").instantiate()
	g._save()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.inventory==g.inventory,"El inventario sobrevive a la recarga")
	copia.free()
	g.coins = 2600
	g.build_upper_floor()
	g._place(g.ghost_cell)
	g.iniciar_desde_inventario(1)
	g._place(g.ghost_cell)
	item = g.decorations.back()
	g.select_item(item.uid)
	g.trasladar_seleccion()
	g.cancel_placement()
	t.check(g.active_floor==1 and int(item.get("level",0))==0 and not g.decor_nodes[item.uid].visible,"Cancelar el traslado conserva la planta original")
	g.switch_floor(0)
	g.select_item(item.uid)
	g.trasladar_seleccion()
	g._place(Vector2i(3,4))
	t.check(item.get("level",0)==1 and item.condition==63,"Trasladar de planta conserva la identidad y el desgaste")
	g.set_floor(1)
	g.grant_reward({"type":"cosmetic","id":"pared_salvia"},"Estilos")
	g.equip_cosmetic("pared_salvia")
	t.check(g.acabado_alto==1 and g.floor_index==0 and g.pared_alta.albedo_color!=g.wall_material.albedo_color,"Los acabados de la planta alta son independientes")
	g.ui.open_category("wall")
	g.ui.shop.filtrar("Lo que tengo")
	t.check(g.ui.shop.articulos().size()==1,"Lo que tengo filtra los estilos comprados")
	g.ui.shop.filtrar("Comprar")
	t.check(not g.ui.shop.articulos().any(func(i): return i.id=="pared_salvia"),"Comprar excluye los estilos adquiridos")
	g.nombrar_club("  Club Horizonte  ")
	t.check(g.gym_name=="Club Horizonte" and g.sign_label.text==g.gym_name,"El letrero muestra el nombre elegido")
	t.check(g.SaveFile.encode(g).gym_name==g.gym_name and g.nombre_valido(" ")=="GymDream","El nombre se guarda y tiene un valor predeterminado")
	var cabe := true
	for grupo in [g.ui.machine_list,g.ui.services_panel,g.ui.decorations_panel]:
		for tarjeta in grupo.get_children():
			if not tarjeta is Panel: continue
			for etiqueta in tarjeta.get_children():
				if not etiqueta is Label: continue
				var ancho = etiqueta.get_theme_font("font").get_string_size(etiqueta.text,HORIZONTAL_ALIGNMENT_LEFT,-1,etiqueta.get_theme_font_size("font_size")).x
				cabe = cabe and ancho+etiqueta.position.x<=tarjeta.size.x
	t.check(cabe,"Los títulos y detalles de todas las tarjetas caben a su tamaño real")
	g.sim.level = 5
	g.coins = 900
	g.choose_decor("treadmill")
	g._place(g.ghost_cell)
	t.check(g.decorations.back().kind=="treadmill" and g.coins==414 and g.fixture_nodes.has("treadmill"),"Comprar una caminadora conserva la inicial y cobra una unidad")
	t.check(not g._placement_allowed(Vector2i(7,5),"wall_mirror",0),"El espejo de pared requiere una pared de apoyo")
	g.choose_decor("wall_mirror")
	g._place(g.ghost_cell)
	t.check(g.decorations.back().kind=="wall_mirror" and g.Content.FURNITURE.wall_mirror.mirror_quality==6,"El espejo mural se instala en una pared válida")
	g.coins = 200
	t.check(g.comprar_exterior("speaker",0) and not g.comprar_exterior("light",0) and g.coins==35,"El exterior cobra solo por una colocación válida")
	t.check(g.exterior_items()[0].music and g.exterior_items()[0].street_appeal==3,"El parlante colocado aporta música y atractivo")
	g.elegir_recepcionista("iris")
	t.check(g.receptionist_stats().speed==64 and g.sueldo_diario()==28,"Contratar a Iris activa sus estadísticas y su sueldo")
	g.week_day += 1
	g.liquidar_sueldos()
	g.liquidar_sueldos()
	t.check(g.coins==7 and g.sueldo_pendiente==0,"La nómina se cobra una sola vez al cambiar de día")
	g._save()
	copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.de_turno=="iris" and copia.exterior_items()==g.exterior_items() and copia.ultimo_dia_sueldo==g.ultimo_dia_sueldo,"La recarga conserva el turno, la nómina y el exterior")
	t.check(copia.gym_name=="Club Horizonte" and copia.acabado_alto==1 and copia.floor_index==0 and copia.cosmetics.is_equipped("pared_salvia",1),"La recarga conserva el letrero y los acabados separados")
	t.check(copia.decorations.any(func(objeto): return objeto.kind=="treadmill") and copia.decorations.any(func(objeto): return objeto.kind=="wall_mirror"),"La caminadora y el espejo siguen instalados al recargar")
	copia.free()
	g.despedir_recepcionista("iris")
	t.check(g.receptionist_stats().id=="vale" and g.sueldo_diario()==8,"Vale vuelve al turno al despedir a Iris")
	g.despedir_recepcionista("vale")
	t.check(g.receptionist_stats().id=="" and not g.receptionist.visible,"Sin personal contratado se libera el mostrador")
	g.ui.open_category("machines")
	g.ui.ajustar_textos()
	var botones_caben = true
	for boton in g.ui.drawer.find_children("*","Button",true,false):
		if not boton.is_visible_in_tree() or not boton.has_meta("ancho_boton"): continue
		if boton.get_minimum_size().x>float(boton.get_meta("ancho_boton"))+1: botones_caben = false
	for tab in [g.ui.catalog_tab,g.ui.deposit_tab,g.ui.exterior_tab]:
		botones_caben = botones_caben and tab.position.x+tab.size.x<=g.ui.drawer.size.x and tab.size.x<=140
	t.check(botones_caben,"Los botones visibles del catálogo caben con su fuente e icono")
	t.check(not g._placement_allowed(Vector2i(4,0),"wall_mirror",3),"El espejo mural deja libre la ventana")
	g.reset_demo()

func probar_vistas(t,g):
	g.reset_demo()
	g.coins = 5000
	g.toggle_build_mode()
	g.expand_gym()
	var origen = g.camera.transform
	for i in 4:
		g.girar_vista(1,false)
		g.choose_decor("plant")
		# El ala ampliada ofrece una línea de visión libre en los cuatro giros.
		var celda = Vector2i(18,6)
		g._place(celda)
		var pieza = g.decorations.back()
		var nodo = g.decor_nodes[pieza.uid]
		var punto = g.camera.unproject_position(nodo.to_global(Vector3(0,0.24,0)))
		t.check(g._item_at(punto)==pieza.uid,"La pieza colocada se selecciona en el ángulo %d" % g.view_turns)
		g.undo_decoration()
		if g.build_mode: g.toggle_build_mode()
		var persona = g.customer_nodes["sofia"]
		persona.position = g._point(Vector2i(18,6))
		persona.visible = true
		g._inspect_at(g.camera.unproject_position(persona.global_position+Vector3.UP))
		t.check(g.inspected_person=="sofia","La cámara identifica a la clienta en el ángulo %d" % g.view_turns)
		g.close_inspection()
		g.ui.visitor_says("sofia","Probando la vista.")
		var cabeza = g.camera.unproject_position(persona.global_position+Vector3.UP*1.82)
		var globo = g.ui.speech["sofia"].card
		var esperada = Vector2(clampf(cabeza.x-125,6,g.ui.root.size.x-254),maxf(6,cabeza.y-85))
		t.check(globo.visible and globo.position.is_equal_approx(esperada),"El diálogo sigue la cabeza en el ángulo %d" % g.view_turns)
		persona.visible = false
		var correcto = true
		for lado in g.Room.NORMALES:
			var cerca = g.view_home.dot(g.Room.NORMALES[lado])>0
			var muros = g.room_shell.get_node("Perimetro")
			correcto = correcto and muros.get_node(lado+"Baja").visible==cerca and muros.get_node(lado+"Alta").visible!=cerca
		t.check(correcto,"El corte del local corresponde al ángulo %d" % g.view_turns)
	t.check(g.view_turns==0 and origen.is_equal_approx(g.camera.transform),"Cuatro giros restauran la cámara")
	if not g.build_mode: g.toggle_build_mode()
	g.build_upper_floor()
	g._place(g.ghost_cell)
	var descansos = [g._landing(0),g._landing(1)]
	g.switch_floor(1)
	for i in 4:
		g.girar_vista(1,false)
		var arriba = g._point(descansos[1])+g.floor_offset(1)
		var pixel = g.camera.unproject_position(arriba)
		var proyectada = g._cell(g._floor_position(pixel))
		t.check(g.has_stairs() and proyectada==descansos[1] and g._landing(0)==descansos[0] and g._landing(1)==descansos[1],"La escalera conserva sus accesos y se proyecta en planta alta en el ángulo %d" % g.view_turns)
	g.reset_demo()

func probar_mapas(t,g):
	g.reset_demo()
	var transito = {"ciudad":1.3,"parque":0.8,"monte":0.6}
	for id in transito:
		g.nombre_pendiente = true
		g.elegir_mapa(id)
		g.nombrar_club("Prueba")
		var rutas = g.street_paths()
		var anterior = g.grid_size()
		g.girar_vista(1,false)
		t.check(g.map_traits().foot_traffic==transito[id] and g.street_paths()==rutas and is_equal_approx(rutas.front()[1].x,0.38) and g.grid_size()==anterior,"El mapa %s mantiene la vereda y su tránsito al girar" % id)
		g.elegir_mapa("parque" if id!="parque" else "ciudad")
		t.check(g.map_id==id,"El mapa %s queda fijado tras la apertura" % id)
		var copia = load("res://main.tscn").instantiate()
		copia.save_path = g.save_path
		copia._load_save()
		t.check(copia.map_id==id and copia.view_turns==g.view_turns,"Recargar conserva el mapa %s y su ángulo" % id)
		copia.free()
	var antigua = g.SaveFile.encode(g)
	antigua.erase("map_id")
	antigua.erase("view_turns")
	g.SaveFile._read_codex(g,antigua)
	t.check(g.map_id=="ciudad" and g.view_turns==0,"Una partida anterior abre en Ciudad con la cámara inicial")
	g.reset_demo()

func probar_render(t,g):
	t.check(g.floor_grid_root.get_child_count()==1,"La cuadrícula se dibuja como una sola superficie")
	var lotes = g.entorno.find_children("*","MultiMeshInstance3D",true,false)
	t.check(not lotes.is_empty() and lotes.all(func(n): return n.multimesh.instance_count>=2 and n.material_override!=null),"El exterior agrupa piezas con materiales compatibles")
	var referencia = g.floor_grid_material
	g.toggle_build_mode()
	t.check(g.floor_grid_root.get_child(0).material_override==referencia and referencia.albedo_color.a>0.4,"La cuadrícula compartida sigue resaltando la construcción")
	g.toggle_build_mode()
