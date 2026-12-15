extends RefCounted

func run(t,g):
	preload("res://tests/codex_balance.gd").new().run(t,g)
	preload("res://tests/codex_socios.gd").new().run(t,g)
	preload("res://tests/codex_fuerza.gd").new().run(t,g)
	preload("res://tests/codex_dios.gd").new().run(t,g)
	_ampliaciones(t,g)
	_eventos(t,g)
	preload("res://tests/accion.gd").new().run(t,g)
	_banos(t,g)
	_muros(t,g)
	_construccion(t,g)
	_encaje(t,g)
	_cierre(t,g)
	_grupo(t,g)
	_paseo(t,g)
	_perimetro(t,g)
	_sala(t,g)
	_iniciales(t,g)
	_murales(t,g)
	_ritmo(t,g)
	_sonidos(t,g)
	_acabados(t,g)
	_aforo(t,g)
	_publico(t,g)
	_pieles(t,g)
	var terreno = g.entorno.get_node("TerrenoContinuo")
	t.check(terreno.get_aabb().size.x>=200 and terreno.get_aabb().size.z>=200,"El terreno cubre el panorama de ambas plantas")
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 6000
	g.expand_gym()
	g.expand_gym()
	g.build_upper_floor()
	g.switch_floor(1)
	g.camera.size = 16
	var cubierto = true
	for i in 4:
		g.girar_vista(1,false)
		for x in [-7,7]:
			for z in [-7,7]:
				g.camera.position = g.view_home+g.floor_offset(1)+Vector3(x,0,z)
				for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]:
					var pixel = uv*g.get_viewport().get_visible_rect().size
					var punto = Plane(Vector3.UP,-0.325).intersects_ray(g.camera.project_ray_origin(pixel),g.camera.project_ray_normal(pixel))
					cubierto = cubierto and punto!=null and absf(punto.x)<120 and absf(punto.z)<120
	t.check(cubierto,"El terreno llega a las esquinas con ambas ampliaciones, planta alta y arrastre máximo")
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 2000
	t.check(g.comprar_parqueo() and g.parqueo_puestos()==4 and g.coins==1350,"El parqueo construye cuatro puestos por 650")
	_validar_recarga(t,g,4)
	t.check(g.SaveFile.encode(g).parqueo==4 and g.comprar_parqueo() and not g.comprar_parqueo(),"La capacidad guardada solo admite una mejora")
	_validar_recarga(t,g,8)
	g.reset_demo()
	t.check(g.parqueo_puestos()==0,"Reiniciar retira el parqueo")
	g.toggle_build_mode()
	var punto = g.camera.unproject_position(g.wall_clock.global_position)
	t.check(g._fixture_at(punto)=="reloj","El clic sobre el reloj selecciona el soporte")
	t.check(g.reloj.colocar("Oeste",-1.65,1.77) and g.wall_clock.get_parent().position==g.reloj.punto("Oeste",-1.65,1.77),"El reloj se monta en la pared oeste")
	t.check(not g._placement_allowed(Vector2i(0,1),"wall_mirror",0) and g.reloj.choca(Vector3(-4,0,-1.65),0),"El reloj reserva su tramo de pared frente al espejo mural")
	g._save()
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.reloj.lado=="Oeste" and is_equal_approx(copia.reloj.a,-1.65),"La partida restaura la posición de pared")
	copia.free()
	for i in 4:
		g.girar_vista(1,false)
		t.check(g.wall_clock.get_parent().visible==(g.view_home.x>0),"El reloj respeta el corte en el ángulo %d"%i)
	g.reset_demo()

func _acabados(t,g):
	var floors = preload("res://scripts/floors.gd")
	var acabados = preload("res://scripts/acabados.gd")
	var madera = floors.brush_material(0)
	var textura = madera.albedo_texture
	var equipado = g.cosmetics.equipped.duplicate()
	var clave = g.cosmetics.clave("floor",0)
	g.cosmetics.equipped[clave] = "piso_marmol"
	g._acabar_madera(madera,0,0)
	t.check(madera.albedo_texture==acabados.MARMOL and not madera.normal_enabled and madera.uv1_scale.x==0.25,"El mármol tiene su propia escala y no hereda el relieve del roble")
	g.cosmetics.equipped[clave] = "piso_pizarra"
	g._acabar_madera(madera,0,0)
	t.check(madera.albedo_texture==acabados.LAJA,"La pizarra tiene un corte distinto del mármol")
	g.cosmetics.equipped.erase(clave)
	g._acabar_madera(madera,0,0)
	g.cosmetics.equipped = equipado
	t.check(madera.albedo_texture==textura and madera.normal_enabled and is_equal_approx(madera.uv1_scale.x,1.0/floors.WOOD_TILE),"Volver al roble recupera la escala y el relieve originales")
	var grupo := Node3D.new()
	var completa = floors.plane(grupo,Rect2(-4,-3,8,6),0,madera)
	var celda = floors.painted_cell(grupo,Vector3(-3.75,0,-2.75))
	var juntas := true
	for pieza in [completa,celda]:
		var datos = pieza.mesh.surface_get_arrays(0)
		for i in datos[Mesh.ARRAY_VERTEX].size():
			var punto = datos[Mesh.ARRAY_VERTEX][i]+pieza.position
			juntas = juntas and datos[Mesh.ARRAY_TEX_UV][i].is_equal_approx(Vector2(punto.x,punto.z))
	t.check(juntas,"Al pintar una celda continúa la veta del piso completo")
	grupo.free()

func _validar_recarga(t,g,puestos):
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.parqueo_puestos()==puestos and copia.coins==g.coins,"El parqueo de %d puestos vuelve del archivo JSON sin cobrar otra vez"%puestos)
	copia.free()
	var oferta = g.membership_offer()
	var factor = 1.16 if puestos==4 else 1.30
	t.check(is_equal_approx(oferta.transito,g.map_traits().foot_traffic*factor),"Los %d puestos atraen visitantes con el tope de tránsito"%puestos)

func _aforo(t,g):
	g.reset_demo()
	g.skip_tutorial()
	g.sim.day_schedule = g.Content.WEEK[0].duplicate(true)
	g.sim.next_appointment = 0
	g.sim.day_clock = 0.0
	g._advance_calendar(71.0)
	t.check(g.aforo()==2 and g.visitas_presentes()==2 and g.admision.fila.size()==2,"Cuatro citas juntas respetan el aforo de la caminadora inicial")
	t.check(g._client("lucia").node.visible and g.admision.fila[0].id=="lucia" and g.admision.hoy.pico==2,"En la puerta esperan los clientes reales sin ocupar una máquina")
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.admision.fila.size()==2 and copia.admision.fila[0].id=="lucia" and copia.admision.hoy.entradas==2,"La fila de entrada y las estadísticas se recuperan en orden")
	copia.free()
	g.decorations.append({"kind":"bike","uid":95,"model":"kora","condition":20.0,"x":6,"y":3,"turns":0})
	t.check(g.aforo()==2,"Una máquina averiada no abre cupos")
	g.decorations.back().condition = 100.0
	g._advance_calendar(0.1)
	t.check(g.visitas_presentes()==3 and g.admision.fila.size()==1 and g.admision.fila[0].id=="diego","Reparar abre un lugar para la siguiente cita en orden")
	var lucia = g._client("lucia")
	t.check(lucia.waited>0 and g.admision.hoy.esperaron==1 and g.sim.score_visit(lucia,true).wait<100,"La espera en la puerta afecta la satisfacción de la visita")
	g.decorations.clear()
	g._reroute_clients()
	t.check(g._placement_allowed(Vector2i(14,10),"stool",0) and not lucia.route.is_empty() and lucia.route.front().z>3,"Editar mientras alguien entra desde la fila mantiene libre el piso y conserva su ruta")
	g._advance_calendar(0.1)
	t.check(g.visitas_presentes()==3 and g.aforo()==2,"Retirar máquinas no expulsa a los clientes actuales")
	for i in 120:
		if lucia.stage!="arriving": break
		g._update_client(lucia,0.1)
	t.check(lucia.stage=="waiting" and lucia.node.position.z<3.0,"Después de editar, el cliente de la fila llega a recepción")
	g._advance_calendar(25.0)
	t.check(g.admision.fila.is_empty() and g.admision.ayer.sin_cupo==1 and g.admision.ayer.entradas==3 and not g._client("diego").node.visible,"Al cerrar se registra quién no entró sin inventar visitas")
	g.reset_demo()
	t.check(g.admision.ayer.is_empty() and g.admision.hoy.entradas==0,"Reiniciar limpia la fila y los balances")

func _publico(t,g):
	var extra = [{"kind":"bike","level":1,"condition":90},{"kind":"plant"},{"kind":"snack"}]
	var a = g.admision
	var base = a.calcular(extra,Vector2i(16,12),0,false)
	var amplia = a.calcular(extra,Vector2i(20,12),1,false)
	var doble = a.calcular(extra,Vector2i(20,12),1,true)
	t.check(base.alcance==50 and amplia.alcance==56 and doble.alcance==67 and doble.aforo==3,"Las ampliaciones, el acceso al segundo piso y sus máquinas suman público")
	for i in 12: extra.append({"kind":"treadmill"})
	t.check(a.calcular(extra,Vector2i(16,12),0,false).aforo==8 and a.calcular(extra,Vector2i(24,12),2,true).alcance==100,"El área limita el aforo y el alcance nunca supera el cien por ciento")
	var serie = []
	for etapa in [[0,0,0],[4,0,0],[4,3,0],[4,3,1],[8,3,1]]:
		var sim = g.Simulation.new()
		sim.seed = 87
		sim.level = 1
		sim.members.roster.clear()
		sim.members.seed_members(87,g.Content.people_for_level(1),0,sim.Personalities.of_profile)
		var control = preload("res://scripts/admision.gd").new()
		g.puestos = etapa[0]
		g.expansion_stage = etapa[2]
		for i in etapa[1]: g.decorations.append({"kind":"bike","model":"kora","condition":100})
		sim.offer = g.membership_offer()
		var visitas = 0
		var unicas = true
		for dia in 28:
			sim.week_number = 1+floori(dia/7.0)
			sim.week_day = dia%7
			sim.build_day_schedule()
			control.programar(sim)
			var ids = {}
			for cita in sim.day_schedule:
				if ids.has(cita.id): unicas = false
				ids[cita.id] = true
				visitas += 1
		serie.append(visitas)
		t.check(unicas,"Nadie recibe dos citas el mismo día con las mejoras %s"%str(etapa))
		g.decorations.clear()
	print("CITAS 28 días · ",g.map_id," · ",serie)
	t.check(serie[0]<serie[1] and serie[1]<serie[2] and serie[2]<serie[3] and serie[3]<serie[4],"El parqueo, los equipos y las ampliaciones aumentan la asistencia prevista en cuatro semanas")
	g.puestos = 0
	g.expansion_stage = 0
	g.reset_demo()

func _pieles(t,g):
	g.reset_demo()
	g.skip_tutorial()
	g.sim.level = 5
	g.select_fixture("treadmill")
	g.ui.close_drawer()
	g.coins = 50
	t.check(not g.aplicar_diseno("noche") and not g.aplicar_diseno("no_existe") and g.coins==50,"Se rechazan diseños desconocidos y compras sin monedas")
	g.coins = 3000
	var tienda = g.ui.piece_controls.tienda
	tienda.abrir(g.ui)
	var visibles = tienda.opciones.values().filter(func(o): return o.b.visible)
	t.check(visibles.size()==12 and tienda.anterior.disabled and tienda.opciones.brasa.b.text.is_empty() and tienda.opciones.brasa.precio.text=="189","La cuadrícula muestra doce muestras sin nombres y el precio de cada diseño")
	tienda.siguiente.pressed.emit()
	tienda.opciones.oro.b.pressed.emit()
	t.check(tienda.actual=="oro" and tienda.siguiente.disabled and not tienda.opciones.brasa.b.visible and tienda.opciones.oro.chip.texture==g.Art.Acabados.SATINADO and g.coins==3000,"Pasar de página cambia la previsualización sin comprar")
	tienda.anterior.pressed.emit()
	tienda.opciones.brasa.b.pressed.emit()
	t.check(tienda.panel.visible and g.acabado_actual()=="" and g.coins==3000,"La vista previa no cobra ni modifica la caminadora")
	tienda.aplicar.pressed.emit()
	var cinta = g.fixture_nodes.treadmill.find_child("Banda",true,false)
	var cuerpo = g.fixture_nodes.treadmill.find_children("Treadmill_1_Main","MeshInstance3D",true,false)[0]
	t.check(g.acabado_actual()=="brasa" and g.coins==2811 and cuerpo.get_surface_override_material(0).detail_albedo==g.Art.Acabados.SARGA and cinta.material_override==g.belt_mat,"El acabado respeta la animación de la cinta y cambia el material del armazón")
	g.choose_decor("bike","kora")
	g.aplicar_diseno("brasa")
	t.check(g.coins==2811 and g.ghost.get_meta("piel_actual","")=="brasa","Un diseño comprado se reutiliza antes de colocar otro equipo")
	g._place(g.ghost_cell)
	var primera = g.decorations.back().uid
	g.choose_decor("bike","kora")
	g._place(g.ghost_cell)
	var segunda = g.decorations.back().uid
	var m1 = g.decor_nodes[primera].find_children("Exercise_Bike","MeshInstance3D",true,false)[0]
	var m2 = g.decor_nodes[segunda].find_children("Exercise_Bike","MeshInstance3D",true,false)[0]
	t.check(m1.get_surface_override_material(0)!=m2.get_surface_override_material(0) and g.cosmetics.acabado(str(segunda))=="","Dos bicicletas iguales conservan materiales independientes")
	g.select_item(primera)
	g.guardar_seleccion()
	g.select_fixture("treadmill")
	g.aplicar_diseno("")
	t.check(not g.vender_diseno("brasa") and g.inventory.back().estilo=="brasa","El inventario retiene el diseño y bloquea su reventa")
	g.aplicar_diseno("laguna")
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.cosmetics.acabado("treadmill")=="laguna" and copia.inventory.back().estilo=="brasa" and copia.coins==g.coins,"La compra y las asignaciones se recuperan desde JSON")
	copia.free()
	g.iniciar_desde_inventario(g.inventory.size()-1)
	g._place(g.ghost_cell)
	var uid = g.decorations.back().uid
	t.check(g.cosmetics.acabado(str(uid))=="brasa" and g.cosmetics.acabado(str(primera))=="","Al recolocar una pieza la piel sigue su nuevo identificador")
	g.select_item(uid)
	g.aplicar_diseno("")
	var saldo = g.coins
	tienda.abrir(g.ui)
	tienda.elegir("brasa")
	t.check(tienda.opciones.brasa.marca.visible and not tienda.opciones.brasa.precio.visible,"La marca de propiedad reemplaza al precio")
	tienda.vender.pressed.emit()
	t.check(g.coins==saldo and tienda.confirma,"La venta de un diseño requiere confirmación")
	tienda.vender.pressed.emit()
	t.check(g.coins==saldo+94 and not g.vender_diseno("brasa"),"Vender devuelve la mitad del precio una sola vez")
	tienda.panel.hide()
	var texturas = {}
	for id in g.cosmetics.Pieles.FICHAS:
		if id=="": continue
		var ficha = g.cosmetics.Pieles.FICHAS[id]
		var muestra = tienda.opciones[id].chip
		if muestra.texture==ficha.mapa and muestra.material.get_shader_parameter("tinte")==Color(ficha.tinte):
			texturas[[muestra.texture,ficha.tinte]] = true
	t.check(texturas.size()==g.cosmetics.Pieles.FICHAS.size()-1,"Cada muestra usa la textura y el tinte del modelo, sin combinaciones duplicadas")
	for tipo in g.Content.MACHINE_KINDS:
		g.choose_decor(tipo)
		var materiales = []
		for m in g.ghost.find_children("*","MeshInstance3D",true,false):
			if m.mesh: materiales.append(m.get_active_material(0))
		g.aplicar_diseno("laguna")
		var cambio = false
		var i = 0
		for m in g.ghost.find_children("*","MeshInstance3D",true,false):
			if not m.mesh: continue
			if m.get_active_material(0)!=materiales[i]: cambio = true
			i += 1
		t.check(cambio,"El acabado modifica el material de "+tipo)
		g.cancel_placement()
	g.buy_cosmetic("pared_marfil")
	t.check(g.wall_material.albedo_texture==g.Art.Acabados.MARMOL,"El revestimiento marfil usa mármol")
	g.reset_demo()
	t.check(g.wall_material.albedo_texture==g.Art.Acabados.ESTUCO and g.cosmetics.estilos.is_empty() and g.cosmetics.disenos.is_empty() and g.fixture_nodes.treadmill.get_meta("piel_actual","")=="","Reiniciar devuelve los materiales originales y borra los diseños")

func _ampliaciones(t,g):
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 40000
	var mostrador = g._fixture_position("reception")
	g.choose_decor("plant")
	g._place(Vector2i(12,10))
	var planta = g._item_position(g.decorations.back())
	g.build_upper_floor()
	g._place(g.ghost_cell)
	var escalera = g._stairs_geometry().hole
	g.floor_tiles = {"1:0:2":2,"3:10":1}
	g._apply_floor()
	g.ui.build_cards.cards.fondo.buy.pressed.emit()
	t.check(g.grid_size()==Vector2i(16,16) and g._cell(g.ENTRANCE)==Vector2i(8,14),"El botón de fondo agrega cuatro filas manteniendo la puerta")
	for i in 6: g.expand_gym()
	for i in 5: g.expand_gym(true)
	var saldo = g.coins
	g.expand_gym()
	g.expand_gym(true)
	t.check(g.grid_size()==Vector2i(40,36) and g.coins==saldo and g.upper_grid.region.size==g.grid_size(),"Seis compras por eje en ambas plantas sin cobro al llegar al límite")
	t.check(g._fixture_position("reception")==mostrador and g._item_position(g.decorations.back())==planta and g._stairs_geometry().hole==escalera,"Crecer no desplaza muebles, recepción ni hueco de escalera")
	t.check(g._construction_reserved(Vector2i(8,34)) and not g._construction_reserved(Vector2i(8,10)) and g._cell(g._point(Vector2i(39,0)))==Vector2i(39,0),"El pasillo sigue frente a la puerta y la esquina nueva se puede seleccionar")
	g.choose_decor("plant")
	g._place(Vector2i(39,0))
	g._save()
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.grid_size()==g.grid_size() and copia.floor_tiles=={"1:0:26":2,"3:34":1} and copia.decorations.size()==2 and copia._stairs_geometry().hole==escalera,"Recargar conserva ambas dimensiones, losetas y muebles nuevos y anteriores")
	copia.free()
	g.reset_demo()
	t.check(g.grid_size()==g.BASE_GRID and g._fixture_position("reception")==mostrador,"Reiniciar restaura el plano inicial")

func _banos(t,g):
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 2000
	g.expand_gym()
	var cliente = {"index":posmod(-g.sim.today(),3),"waited":0.0}
	var nota = {"condition":100,"score":70}
	t.check("baño" in g._visit_reason(cliente,true,nota) and nota.score==67,"La falta de baño afecta a quienes valoran ese servicio")
	var celda = Vector2i(18,2)
	g.choose_decor("bathroom")
	t.check(not g._placement_allowed(Vector2i(18,10)) and g._placement_allowed(Vector2i(18,10),"bathroom",2),"La puerta del baño necesita una casilla accesible según el giro")
	g._place(celda)
	t.check(g.coins==1310 and not g._placement_allowed(Vector2i(18,4),"plant") and g.astar.is_point_solid(celda),"La cabina cobra una vez y protege la entrada contra obstrucciones")
	nota.score = 70
	t.check("limpio" in g._visit_reason(cliente,true,nota) and nota.score==74,"Un baño limpio mejora la opinión y la nota de la visita")
	for i in 2: g.sim.limpieza.manchas.append({"tipo":"vomito"})
	nota.score = 70
	t.check("limpieza" in g._visit_reason(cliente,true,nota) and nota.score==66,"Un club descuidado recibe críticas por el baño")
	g.sim.limpieza.manchas.clear()
	g.select_item(g.decorations.back().uid)
	g.rotate_selected()
	t.check(g.decorations.back().turns==0 and not g._placement_allowed(Vector2i(18,4),"plant"),"Se rechaza un giro con la puerta contra la pared")
	g.sell_selected()
	t.check(g.decorations.is_empty() and not g.astar.is_point_solid(celda),"Vender la cabina libera sus nueve casillas")
	g.reset_demo()

func _muros(t,g):
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 5000
	g.expand_gym()
	g.expand_gym(true)
	g.expand_gym(true)
	g.choose_decor("bathroom")
	g._place(Vector2i(18,2))
	var saldo = g.coins
	g.choose_decor("partition")
	g._place(Vector2i(15,0))
	g._update_ghost(Vector2i(15,5))
	t.check(g.ghost_valid and g.coste_muro()==72 and g.celdas_muro.size()==6,"Dos extremos anticipan seis módulos y su coste")
	g._place(Vector2i(15,5))
	t.check(g.coins==saldo-72 and g.decorations.size()==7 and g.astar.is_point_solid(Vector2i(15,3)),"La pared bloquea el camino y cobra sólo el tramo construido")
	g._place(Vector2i(16,4))
	g._place(Vector2i(19,4))
	t.check(g.coins==saldo-72 and g.decorations.size()==7 and not g.ghost_valid,"No se cobra un tramo que tape físicamente la puerta del baño")
	g.cancel_placement()
	g.choose_decor("glass_wall")
	g._place(Vector2i(16,5))
	g._place(Vector2i(17,5))
	g.cancel_placement()
	t.check(g.decor_nodes[g.decorations[6].uid].has_node("UnionDerecha"),"La esquina entre yeso y vidrio recibe un remate sin ocupar más casillas")
	t.check(g.coins==saldo-112 and not g.astar.get_id_path(g._cell(g.ENTRANCE),Vector2i(18,4)).is_empty(),"El ventanal deja un paso transitable hacia el baño")
	g.choose_decor("partition")
	g._place(Vector2i(13,5))
	g._place(Vector2i(16,5))
	t.check(not g.ghost_valid and g.coins==saldo-112,"Un cruce con otra pared anula toda la compra")
	g.cancel_placement()
	g.coins = 15
	g.choose_decor("partition")
	g._place(Vector2i(12,1))
	g._place(Vector2i(13,1))
	t.check(g.coins==15 and not g.ghost_valid and g.decorations.size()==9,"Con saldo insuficiente no se construyen fragmentos")
	g.cancel_placement()
	g._save()
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.decorations.size()==9 and copia.decorations[1].turns==1 and copia.decorations[-1].kind=="glass_wall","Recargar conserva los tramos, su orientación y la cabina")
	copia.free()
	g.coins = 5000
	g.choose_decor("partition")
	g._place(Vector2i(17,5))
	g._place(Vector2i(19,5))
	g.cancel_placement()
	t.check(g.sin_paso.has(g.decorations[0].uid) and g.decorations.size()==11,"Se puede cerrar el baño sin puerta, queda fuera de servicio")
	for i in 2:
		g.select_item(g.decorations.back().uid)
		g.sell_selected()
	t.check(g.sin_paso.is_empty(),"El baño vuelve a estar disponible al abrir el paso")
	g.select_item(g.decorations[1].uid)
	g.sell_selected()
	t.check(not g.astar.is_point_solid(Vector2i(15,0)) and g.astar.is_point_solid(Vector2i(15,1)),"Se puede quitar una sola sección para abrir un paso")
	g.coins = 5000
	g.build_upper_floor()
	g._place(g.ghost_cell)
	g.switch_floor(1)
	g.choose_decor("partition")
	g._place(Vector2i(15,1))
	g._place(Vector2i(13,1))
	g.cancel_placement()
	t.check(g.upper_grid.is_point_solid(Vector2i(13,1)) and not g.astar.is_point_solid(Vector2i(13,1)),"Los tabiques del segundo piso no cortan rutas de planta baja")
	g.reset_demo()

class Contador extends Node:
	var golpes = 0
	func cue(tipo):
		if tipo=="place": golpes += 1

func _ritmo(t,g):
	var contador = Contador.new()
	g.add_child(contador)
	g.ObraFx.ritmo(contador,4)
	var secuencia = contador.get_meta("ritmo_obra")
	for i in 4:
		secuencia.custom_step(0.145)
		t.check(contador.golpes==i+1,"Golpe de construcción %d sincronizado con el tramo"%(i+1))
	contador.free()

class ReproductorPrueba extends RefCounted:
	var veces := 0
	var volume_db := 0.0
	func play(): veces += 1
	func stop(): pass

func _sonidos(t,g):
	var a = g.gym_audio
	var clips = true
	for sonido in a.CLUB_DB:
		var clip = load(a.ruta(sonido))
		clips = clips and clip is AudioStreamWAV and clip.get_length()>0.04 and clip.get_length()<0.7 and clip.loop_mode==AudioStreamWAV.LOOP_DISABLED
	t.check(clips and a.CLUB_DB.size()==20,"Se cargan los 20 efectos del club sin bucles")
	t.check(a.apoyo("press")=="pesas" and a.apoyo("bike")=="equipo" and a.apoyo("desk")=="madera" and a.apoyo("mirror")=="cristal","El sonido distingue las pesas, el equipo, la madera y el vidrio")
	var previos = [a.players,a.unlocked,a.muted,a.volume,a.ultimos]
	a.players = {}
	a.ultimos = {}
	for sonido in a.CLUB_DB.keys()+a.BASE_DB.keys(): a.players[sonido] = ReproductorPrueba.new()
	a.unlocked = false
	a.muted = false
	a.volume = 0.5
	a.cue("equipo")
	a.unlocked = true
	a.muted = true
	a.cue("equipo")
	a.muted = false
	a.volume = 0
	a.cue("equipo")
	t.check(a.players.equipo.veces==0,"Sin interacción, silenciado o a volumen cero no suenan los efectos nuevos")
	a.volume = 0.5
	a._apply_gain()
	t.check(is_equal_approx(a.players.equipo.volume_db,a.CLUB_DB.equipo+linear_to_db(0.5)),"Los sonidos nuevos obedecen el volumen de efectos")
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 1200
	g.choose_decor("bike","kora")
	g._place(Vector2i(8,10))
	t.check(a.players.bloqueado.veces==1 and a.players.equipo.veces==0,"Intentar ocupar la puerta produce aviso sin golpe de compra")
	g._place(g.ghost_cell)
	t.check(a.players.equipo.veces==1,"Colocar una bicicleta produce un solo golpe metálico")
	g.select_item(g.decorations.back().uid)
	var tienda = g.ui.piece_controls.tienda
	tienda.abrir(g.ui)
	tienda.opciones.brasa.b.pressed.emit()
	a._toque()
	t.check(a.players.muestra.veces==1 and a.players.tap.veces==0 and a.players.comprar.veces==0,"Previsualizar una muestra evita superponer el clic o la compra")
	tienda.aplicar.pressed.emit()
	g.aplicar_diseno("brasa")
	t.check(a.players.comprar.veces==1 and a.players.acabado.veces==0,"Repetir el mismo acabado evita cobros y sonidos de más")
	g.aplicar_diseno("")
	g.set_color((g.color_index+1)%g.COLORS.size())
	g.set_color(g.color_index)
	t.check(a.players.acabado.veces==2,"Volver al original y cambiar de color producen confirmaciones separadas")
	g.select_floor()
	g.choose_floor_brush(1)
	g.paint_floor(Vector2i(4,6))
	t.check(a.players.pintar.veces==1 and a.ultimos.has("pintar"),"Pintar la primera casilla produce un sonido")
	# Simular el intervalo del gesto sin contar el tiempo de guardar en disco.
	a.ultimos.pintar = Time.get_ticks_msec()
	a.cue("pintar")
	t.check(a.players.pintar.veces==1,"El pincel limita los sonidos al arrastrar")
	a.ultimos.pintar = Time.get_ticks_msec()-a.PAUSA_MS.pintar
	a.cue("pintar")
	t.check(a.players.pintar.veces==2,"Al terminar el intervalo del pincel puede sonar otra casilla")
	a._toque()
	a.players = previos[0]
	a.unlocked = previos[1]
	a.muted = previos[2]
	a.volume = previos[3]
	a.ultimos = previos[4]
	g.reset_demo()

func _toque(g, pos: Vector2, pulsado: bool, id := 0):
	var e = InputEventScreenTouch.new()
	e.index = id
	e.position = pos
	e.pressed = pulsado
	g.get_viewport().push_input(e,true)

func _arrastre(g,pos: Vector2, id := 0):
	var e = InputEventScreenDrag.new()
	e.index = id
	e.position = pos
	g.get_viewport().push_input(e,true)

func _construccion(t,g):
	g.reset_demo()
	g.skip_tutorial()
	g.nombre_pendiente = false
	g.ui.inicio.hide()
	g.toggle_build_mode()
	g.coins = 20000
	g.expand_gym()
	g.expand_gym(true)
	g.expand_gym(true)
	g.ui.open_category("expansiones")
	t.check(g.ui.category_tabs.expansiones.text=="Construcción" and g.ui.boton_parqueo.is_visible_in_tree(),"Construcción agrupa parqueo, ampliaciones y divisiones")
	g.choose_decor("partition")
	t.check(not g.ghost.visible and g.ui.piece_controls.confirmar.disabled,"El catálogo abre el trazado sin proponer una compra automática")
	g.camera.position = g.view_home+g._point(Vector2i(15,3))
	g.camera.size = 7
	var centro = g.camera.unproject_position(g._point(Vector2i(15,3)))
	var saldo = g.coins
	var inicial = g.camera.position
	_toque(g,centro,true)
	_arrastre(g,centro+Vector2(65,10))
	_toque(g,centro+Vector2(65,10),false)
	t.check(g.inicio_muro.x<0 and not g.camera.position.is_equal_approx(inicial),"Arrastrar desplaza la cámara sin marcar el inicio")
	var primero = g.camera.unproject_position(g._point(Vector2i(15,0)))
	_toque(g,primero,true)
	_toque(g,primero,false)
	var ultimo = g.camera.unproject_position(g._point(Vector2i(15,5)))
	_toque(g,ultimo,true)
	_toque(g,ultimo,false)
	t.check(g.gestos.fijado and g.celdas_muro.size()==6 and g.coins==saldo and g.decorations.is_empty(),"Dos toques fijan el borrador sin gastar")
	var tamano = g.camera.size
	_toque(g,centro,true)
	_toque(g,centro+Vector2(50,0),true,1)
	_arrastre(g,centro+Vector2(95,0),1)
	_toque(g,centro+Vector2(95,0),false,1)
	_toque(g,centro,false)
	t.check(g.camera.size<tamano and g.celdas_muro.size()==6 and g.coins==saldo,"Pellizcar no mueve los extremos ni cobra")
	_toque(g,centro,true)
	_arrastre(g,centro+Vector2(40,0))
	_toque(g,centro+Vector2(40,0),false)
	t.check(g.gestos.destino==Vector2i(15,5) and g.celdas_muro.size()==6 and g.coins==saldo,"El trazo fijado sobrevive a otro arrastre de un dedo")
	g.ui.piece_controls.confirmar.pressed.emit()
	t.check(g.decorations.size()==6 and g.coins==saldo-72 and not g.gestos.fijado,"Construir cobra una sola vez por el tramo fijado")
	if g.decorations.size()!=6:
		g.reset_demo()
		return
	g._place(Vector2i(15,5))
	g._place(Vector2i(19,5))
	t.check(g.coins==saldo-120 and g.decorations.size()==10,"Continuar en la esquina conserva el tramo anterior sin repetir el cobro")
	g.cancel_placement()
	g.drag_target = {"item":g.decorations[5].uid}
	g.drag_last = g.get_viewport().get_mouse_position()
	g._start_object_drag()
	t.check(g.dragging_view and not g.dragging_object and g.selected_decor.is_empty(),"Arrastrar desde la pared existente mueve la vista y conserva el panel")
	g.dragging_view = false
	var esquina = g.decor_nodes[g.decorations[5].uid]
	var junta = esquina.get_node_or_null("UnionDerecha")
	t.check(junta and junta.get_child_count()==6 and esquina.get_child(0).get_aabb().size.x<0.4,"La esquina continúa las seis capas y recorta el extremo saliente")
	var interior = Vector2i(18,3)
	var fuera = g._cell(g.ENTRANCE)
	t.check(g.astar.get_id_path(fuera,interior).is_empty(),"El cuarto sin puerta queda cerrado")
	var centro_puerta = Vector2i(18,5)
	g.choose_decor("door")
	g._update_ghost(centro_puerta)
	var antes = g.coins
	g.coins = 0
	g._place(centro_puerta)
	t.check(g.decorations.size()==10 and g.inventory.is_empty() and g.coins==0,"Sin saldo la puerta conserva los paneles y no genera inventario")
	g.coins = antes
	g.cancel_placement()
	t.check(g.decor_nodes[g.decorations[-1].uid].get_child(0).visible,"Cancelar restituye la pared completa")
	g.choose_decor("door")
	g.camera.position = g.view_home+g._point(centro_puerta)
	# El test síncrono no avanza los tweens de montaje. Tocar el paño ya levantado.
	for nodo in g.decor_nodes.values(): nodo.scale.y = 1.0
	var pared = g.camera.unproject_position(g._point(centro_puerta)+Vector3.UP*1.0)
	_toque(g,pared,true)
	_toque(g,pared,false)
	t.check(g.gestos.fijado and g.ghost_cell==centro_puerta and g.coins==antes,"Tocar la cara de la pared centra la puerta sin cobrar")
	g.ui.piece_controls.confirmar.pressed.emit()
	t.check(g.coins==antes-55 and g.inventory.size()==1 and g.inventory[0].count==3 and g.puertas.size()==1,"Una puerta guarda los tres paneles y cobra una vez")
	if g.puertas.is_empty():
		g.reset_demo()
		return
	var paso = g.astar.get_id_path(fuera,interior)
	t.check(centro_puerta in paso and g.astar.is_point_solid(Vector2i(17,5)) and g.astar.is_point_solid(Vector2i(19,5)),"El camino cruza el centro y evita las jambas")
	t.check(not g._placement_allowed(centro_puerta,"plant") and not g._placement_allowed(Vector2i(18,6),"partition"),"La puerta y sus accesos no pueden quedar tapados")
	var c = g.clients[0]
	c.stage = "leaving"
	c.node.position = g._point(Vector2i(18,3))
	var ruta = g._route_client(c,g._point(Vector2i(18,9)))
	var abrio = false
	var hoja = g.puertas[0].get_node("Derecha")
	for i in 600:
		g._walk_route(c,0.02)
		g._actualizar_puertas(0.02)
		if g._cell(c.node.position)==centro_puerta and hoja.position.x>0.3: abrio = true
	t.check(ruta and abrio and is_zero_approx(hoja.position.x) and g._cell(c.node.position)==Vector2i(18,9),"El cliente cruza la puerta y las hojas vuelven a cerrarse")
	c.stage = "offsite"
	var personal = g.Limpiador.new(g,"nelly")
	g.limpiadores["nelly"] = personal
	personal.c.node.position = g._point(Vector2i(18,9))
	var va = personal._ir(g._point(Vector2i(18,2)),"ronda_ir")
	var cruzo = false
	var cerrada = false
	for i in 600:
		g._actualizar_puertas(0.02)
		if personal.fase=="ronda_ir": personal.actualizar(0.02)
		if g._cell(personal.c.node.position)==centro_puerta:
			cruzo = true
			if hoja.position.x<0.3: cerrada = true
	t.check(va and cruzo and not cerrada and is_zero_approx(hoja.position.x),"Limpieza abre la puerta sin clientes y las hojas cierran al salir")
	var vuelta = personal._ir(g._point(Vector2i(18,9)),"ronda_ir")
	var paso_rapido = false
	for i in 100:
		var rapido = g.SPEEDS.back()*g.IDLE_RUSH/30.0
		g._actualizar_puertas(rapido)
		if personal.fase=="ronda_ir": personal.actualizar(rapido)
		if g._cell(personal.c.node.position)==centro_puerta:
			paso_rapido = true
			if hoja.position.x<0.3: cerrada = true
	t.check(vuelta and paso_rapido and not cerrada and is_zero_approx(hoja.position.x),"Limpieza cruza con el reloj acelerado a 3× y sin clientes")
	personal.retirar()
	g.limpiadores.clear()
	g._save()
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	copia._setup_grid()
	copia._rebuild_obstacles()
	t.check(copia.decorations[-1].kind=="door" and centro_puerta in copia.astar.get_id_path(fuera,interior) and copia.inventory[0].count==3,"Recargar mantiene el paso y los paneles retirados")
	copia.free()
	g.build_upper_floor()
	g._place(g.ghost_cell)
	g.switch_floor(1)
	g.choose_decor("partition")
	g._place(Vector2i(15,2))
	g._place(Vector2i(15,4))
	g.cancel_placement()
	g.choose_decor("door")
	var punta = g.camera.unproject_position(g._point(Vector2i(15,2))+g.floor_offset(1)+Vector3.UP)
	for nodo in g.decor_nodes.values(): nodo.scale.y = 1.0
	g.gestos.pulsar(0,punta,true)
	g.gestos.pulsar(0,punta,false)
	t.check(g.gestos.destino==Vector2i(15,3) and g.ghost_valid and g.placement_turns%2==1 and g.ghost_cell==Vector2i(15,3),"El extremo del muro vertical encaja la puerta hacia dentro sin girarla a mano")
	g.gestos.confirmar()
	t.check(not g.upper_grid.is_point_solid(Vector2i(15,3)) and g.upper_grid.is_point_solid(Vector2i(15,2)) and g.astar.is_point_solid(Vector2i(15,3)),"La puerta girada sólo abre el paso de su planta")
	g.reset_demo()

func _encaje(t,g):
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 5000
	g.expand_gym()
	g.expand_gym(true)
	g.expand_gym(true)
	var centro = Vector2i(15,5)
	g.choose_decor("door")
	var saldo = g.coins
	g._update_ghost(centro)
	g._place(centro)
	t.check(not g.ghost_valid and not g.ghost.visible and g.decorations.is_empty() and g.coins==saldo,"No se coloca ni cobra una puerta en el piso libre")
	g.choose_decor("partition")
	g._place(centro-Vector2i.RIGHT*3)
	g._place(centro)
	var extremo = g.decor_nodes[g.decorations[-1].uid]
	saldo = g.coins
	for lado in [Vector2i.UP,Vector2i.DOWN]:
		var destino = centro+lado
		g._update_ghost(destino)
		var remate = "UnionIzquierda" if lado.y<0 else "UnionDerecha"
		t.check(g.placement_turns%2==1 and extremo.has_node(remate) and g.ghost_valid,"El primer módulo dobla y une el remate en vista previa hacia "+str(lado))
		g._place(destino)
		g.gestos.deshacer()
		t.check(not extremo.has_node(remate) and g.decorations.size()==4 and g.coins==saldo and not g.astar.is_point_solid(destino),"Reiniciar restaura la esquina y conserva el saldo")
	g._update_ghost(centro+Vector2i.RIGHT)
	t.check(g.placement_turns%2==0,"Una prolongación en línea recta conserva el eje")
	g._update_ghost(centro+Vector2i.UP)
	g.rotate_selected()
	g._place(centro+Vector2i.UP)
	t.check(g.placement_turns%2==0,"El giro manual de una casilla prevalece sobre el encaje")
	g.gestos.deshacer()
	g._place(centro+Vector2i.UP)
	g._place(centro+Vector2i.UP)
	t.check(g.decorations[-1].turns%2==1 and extremo.has_node("UnionIzquierda") and g.coins==saldo-12,"La confirmación de un solo módulo coincide con la esquina previsualizada")
	g.cancel_placement()
	g.choose_decor("glass_wall")
	g._update_ghost(centro+Vector2i.UP+Vector2i.RIGHT)
	t.check(g.placement_turns%2==0 and g.ghost_valid,"Un ventanal también dobla junto a la pared vertical")
	g.cancel_placement()
	g.select_item(g.decorations[1].uid)
	g.guardar_seleccion()
	g.choose_decor("door")
	g._update_ghost(centro-Vector2i.RIGHT*2)
	t.check(not g.ghost_valid and not g.ghost.visible and g.inventory.size()==1,"Una pared con hueco no puede recibir la puerta")
	g.reset_demo()

func _cierre(t,g):
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 8000
	g.expand_gym()
	g.expand_gym(true)
	g.expand_gym(true)
	for par in [[7,10],[13,17]]:
		g.choose_decor("partition")
		g._place(Vector2i(par[0],5))
		g._place(Vector2i(par[1],5))
		g.cancel_placement()
	var saldo = g.coins
	g.choose_decor("partition")
	g._place(Vector2i(13,5))
	g._place(Vector2i(10,5))
	t.check(g.coins==saldo-24 and g.decorations.size()==11,"Unir dos paños alineados cobra sólo el hueco de dos casillas")
	g.cancel_placement()
	for par in [[7,10],[12,17]]:
		g.choose_decor("partition")
		g._place(Vector2i(par[0],0))
		g._place(Vector2i(par[1],0))
		g.cancel_placement()
	g.choose_decor("partition")
	g._place(Vector2i(10,0))
	g._place(Vector2i(12,0))
	t.check(g.astar.is_point_solid(Vector2i(11,0)),"También se completa una sola casilla sin colocar una puerta")
	g.cancel_placement()
	g.build_upper_floor()
	g._place(g.ghost_cell)
	for piso in [g.room_shell,g.upper_deck]:
		var norte = piso.get_node("Perimetro/NorteAlta")
		var repisa = norte.get_child(-1)
		t.check(absf(repisa.position.z+3+g.metros_fondo())<0.1,"La repisa sigue a la ventana al ampliar al fondo")
	g.reset_demo()

func _grupo(t,g):
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 6000
	g.expand_gym(true)
	g.expand_gym(true)
	g.choose_decor("partition")
	g._place(Vector2i(4,1))
	g._place(Vector2i(9,1))
	g._place(Vector2i(9,1))
	g._place(Vector2i(9,3))
	g.cancel_placement()
	g.choose_decor("door")
	g._place(Vector2i(6,1))
	g.select_item(g.decorations[0].uid)
	g.alternar_conjunto()
	t.check(g.conjunto.size()==6,"La selección sigue las esquinas y atraviesa las puertas")
	g.aplicar_diseno("laguna")
	t.check(g.decorations.all(func(p): return g.cosmetics.acabado(str(p.uid))=="laguna"),"Un solo acabado se aplica a la pared completa")
	g.move_selected()
	g._place(Vector2i(15,1))
	t.check(g.desplazando and g.decorations[0].x==4,"Un traslado fuera de los límites no mueve ningún panel")
	g.cancel_placement()
	g.select_item(g.decorations[0].uid)
	g.alternar_conjunto()
	g.move_selected()
	g._place(Vector2i(5,3))
	t.check(g.decorations[0].x==5 and g.decorations[-1].y==3 and not g.astar.is_point_solid(Vector2i(7,3)),"El conjunto se traslada con su puerta transitable")
	g.select_item(g.decorations[0].uid)
	g.alternar_conjunto()
	var saldo = g.coins+g.valor_conjunto()
	g.sell_selected()
	t.check(g.decorations.is_empty() and g.coins==saldo,"La venta conjunta devuelve exactamente lo anunciado")
	g.reset_demo()

func _iniciales(t,g):
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 9000
	g.build_upper_floor()
	g._place(g.ghost_cell)
	var saldo = g.coins
	g.select_fixture("rack")
	var casilla = g._fixture_cells("rack")[0]
	g.trasladar_seleccion()
	g.cancel_placement()
	t.check(g.retirados.is_empty() and g.astar.is_point_solid(casilla),"Cancelar el traslado conserva las pesas originales")
	g.select_fixture("rack")
	g.trasladar_seleccion()
	g._place(g.ghost_cell)
	t.check(g.coins==saldo and not g.astar.is_point_solid(casilla) and g.decorations.back().level==1,"Subir las pesas libera su huella y no cobra")
	g.switch_floor(0)
	for id in ["bench","club_mirror","water","plant_left","plant_right","treadmill","reception"]:
		g.select_fixture(id)
		g.guardar_seleccion()
	t.check(g.retirados.size()==8 and g._machines_of("treadmill").is_empty() and g._mirrors().is_empty() and not g._routine_options().water and g.capacidad().maquinas==0,"Las piezas guardadas no se ofrecen a clientes ni cuentan para el aforo")
	g.choose_decor("rack")
	g._place(Vector2i(casilla.x+1,casilla.y))
	t.check(g.coins==saldo-125 and g.decorations.size()==2,"Se pueden comprar más pesas y reutilizar su sitio inicial")
	g._save()
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.retirados.size()==8 and copia.decorations.size()==2 and copia.inventory.size()==6,"La recarga no duplica el mobiliario inicial")
	copia.free()
	g.reset_demo()
	t.check(g.retirados.is_empty() and g.fixture_nodes.rack.visible and g._machines_of("treadmill").size()==1,"Reiniciar repone las piezas de serie")

func _murales(t,g):
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 12000
	g.expand_gym()
	g.expand_gym(true)
	g.expand_gym(true)
	g.reset_view()
	var saldo = g.coins
	g.select_fixture("letrero")
	g.move_selected()
	g.apuntar_mural(g.camera.unproject_position(g.reloj.punto("Norte",3.45,1.65)))
	g._place(g.ghost_cell)
	t.check(g.coins==saldo and g.retirados.has("letrero") and not g.sign_label.visible,"Mover el letrero de serie no cobra ni deja la placa vieja")
	g.nombrar_club("Cumbre")
	t.check(g.decor_nodes[g.decorations[-1].uid].get_meta("texto").text=="Cumbre","El rótulo trasladado refleja el nombre actual")
	g.select_fixture("reloj")
	g.guardar_seleccion()
	t.check(g.inventory.back().kind=="reloj" and not g.reloj.soporte().visible,"Se puede guardar el reloj original")
	for i in 4:
		var lado = ["Norte","Oeste","Sur","Este"][i]
		for j in 4:
			if g.reloj.a_la_vista(lado): break
			g.girar_vista(1,false)
		g.choose_decor("wall_mirror")
		var largo = 2.95 if lado=="Sur" else 0.4
		var punto = g.camera.unproject_position(g.reloj.punto(lado,largo,1.25))
		g.gestos.pulsar(0,punto,true)
		g.gestos.pulsar(0,punto,false)
		t.check(g.ghost_valid and g.Murales.LADOS[g.placement_turns]==lado,"El espejo se orienta sin giro manual en la cara "+lado)
		g.gestos.confirmar()
		g.cancel_placement()
	g.reset_view()
	g.choose_decor("partition")
	g._place(Vector2i(10,4))
	g._place(Vector2i(16,4))
	g.cancel_placement()
	g.choose_decor("wall_mirror")
	var cara = g.camera.unproject_position(g._point(Vector2i(13,4))+Vector3.UP*1.3)
	g.apuntar_mural(cara)
	t.check(g.ghost_valid and g.borrador_mural.fila==4,"El espejo se fija al tabique interior")
	g._place(g.ghost_cell)
	var espejo = g.decorations.back()
	g.choose_decor("reloj")
	g.apuntar_mural(cara)
	t.check(not g.ghost_valid,"No se superponen dos objetos sobre la misma cara")
	g.cancel_placement()
	g.select_item(g.decorations[-2].uid)
	g.alternar_conjunto()
	g.move_selected()
	g._place(Vector2i(16,5))
	t.check(espejo.fila==5 and g.decorations.has(espejo),"La pared se lleva su espejo al moverla")
	g.build_upper_floor()
	g._place(g.ghost_cell)
	g.switch_floor(1)
	g.iniciar_desde_inventario(0)
	g.apuntar_mural(g.camera.unproject_position(g.reloj.punto("Norte",2.4,1.72)+g.floor_offset(1)))
	g._place(g.ghost_cell)
	t.check(g.inventory.is_empty() and g.decorations.back().kind=="reloj" and g.decorations.back().level==1,"El segundo piso admite un reloj del inventario")
	g.expand_gym()
	g.expand_gym(true)
	g._save()
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.decorations.size()==g.decorations.size() and copia.retirados.has("reloj") and copia.retirados.has("letrero"),"Los soportes se recuperan tras ampliar y recargar")
	copia.free()
	g.switch_floor(0)
	g.select_item(g.decorations.filter(func(p): return p.kind=="partition")[0].uid)
	g.alternar_conjunto()
	g.sell_selected()
	t.check(g.inventory.any(func(lote): return lote.kind=="wall_mirror"),"Al vender el soporte se recupera el espejo")
	g.reset_demo()

func _sala(t,g):
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 20000
	g.expand_gym()
	g.expand_gym(true)
	g.expand_gym(true)
	g.choose_decor("bike")
	g._place(Vector2i(17,3))
	g.choose_decor("partition")
	g._place(Vector2i(14,0))
	g._place(Vector2i(14,5))
	g._place(Vector2i(14,5))
	g._place(Vector2i(16,5))
	g._place(Vector2i(19,5))
	g._place(Vector2i(18,5))
	var saldo = g.coins
	g._place(Vector2i(16,5))
	g._place(Vector2i(18,5))
	g.cancel_placement()
	t.check(g.coins==saldo-12 and g.capacidad().maquinas==1 and g._machines_of("bike").is_empty(),"Se completa el último hueco aunque haya una bicicleta en la sala")
	g.choose_decor("door")
	g._place(Vector2i(17,5))
	t.check(g.capacidad().maquinas==2 and g._machines_of("bike").size()==1 and not g.astar.is_point_solid(Vector2i(17,5)),"Abrir la puerta vuelve a habilitar la bici y el aforo")
	g.reset_demo()

func _perimetro(t,g):
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 15000
	var pos = Vector3(2.96,1.7,-3)
	var impacto = g._build_object_at(g.camera.unproject_position(pos))
	t.check(impacto.get("muro","")=="Norte","Se selecciona la pared original sobre el yeso")
	g.elegir_pared("Norte",pos)
	var saldo = g.coins
	var panel = g.ui.piece_controls
	t.check(panel.acabados.visible and panel.conectar.visible and not panel.sell_button.visible,"El perímetro permite pintar, sin vender la estructura")
	panel.tienda.abrir(g.ui)
	panel.tienda.elegir("laguna")
	panel.tienda._aplicar()
	t.check(g.coins==saldo-122 and g.cosmetics.acabado("perimetro:0:Norte")=="laguna" and g.cosmetics.acabado("perimetro:0:Sur")=="","Pintar un lado conserva el opuesto")
	g.alternar_conjunto()
	g.aplicar_diseno("laguna")
	g.expand_gym(true)
	t.check(g.coins==saldo-122-g.COSTES_OBRA[0] and g.room_shell.get_node("Perimetro/SurBaja").get_meta("piel_actual","")=="laguna","El perímetro se pinta una sola vez y persiste al ampliar")
	g.build_upper_floor()
	g.switch_floor(1)
	g.elegir_pared("Norte",pos)
	g.aplicar_diseno("noche")
	t.check(g.upper_deck.get_node("Perimetro/NorteAlta").get_meta("piel_actual","")=="noche" and g.room_shell.get_node("Perimetro/NorteAlta").get_meta("piel_actual","")=="laguna","Los pisos conservan acabados de pared independientes")
	g.reset_demo()

func _paseo(t,g):
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 4000
	var e = g.ui.exterior
	var panel = g.ui.piece_controls
	var antiguos = {"0":"bench","1":"sign","2":"bench","3":"sign","4":"bench"}
	g.Frente.leer(g,{"exterior":antiguos})
	t.check(g.frente.size()==11 and g.exterior_items().size()==5,"Las cinco compras del paseo anterior se conservan sin cobrar")
	g.reset_demo()
	g.toggle_build_mode()
	g.coins = 4000
	var b = g.nodos_paseo["5"]
	var pixel = g.camera.unproject_position(b.global_position+Vector3.UP*0.4)
	t.check(g._build_object_at(pixel).get("paseo","")=="5","Se puede tocar el banco inicial")
	g.drag_target = {"paseo":"5"}
	g.drag_start = pixel
	g._start_object_drag()
	g._finish_object_drag(pixel+Vector2(300,200),false)
	t.check(g.nodos_paseo["5"].visible and g.nodos_paseo["5"].position==b.position and not g.dragging_object,"Cancelar el arrastre devuelve el banco al paseo")
	g.drag_target = {"paseo":"5"}
	g.drag_start = pixel
	g._start_object_drag()
	g._finish_object_drag(pixel+g.camera.unproject_position(b.position+Vector3(-0.25,0,2.25))-g.camera.unproject_position(b.position),true)
	t.check(g.pos_paseo["5"].z==24 and e.elegido=="5","Arrastrar desde el respaldo conserva el punto de agarre")
	e.seleccionar("5")
	t.check(panel.acabados.visible and panel.guardar.visible and panel.sell_button.visible and not panel.traslado.visible,"El menú del paseo ofrece acabados, venta e inventario")
	g.move_selected()
	e.apuntar(g.camera.unproject_position(Vector3(0.25,-0.274,6)))
	t.check(not e.valido and panel.confirmar.disabled,"El acceso del club queda libre")
	e.apuntar(g.camera.unproject_position(Vector3(-3.25,-0.274,6)))
	g.rotate_selected()
	t.check(e.valido and e.giro==1,"El banco cabe de lado en el paseo")
	e.confirmar()
	t.check(g.pos_paseo["5"].giro==1 and g.coins==4000,"Se cambia el banco de lugar sin cobrarlo")
	panel.tienda.abrir(g.ui)
	panel.tienda.elegir("brasa")
	panel.tienda._aplicar()
	g.guardar_seleccion()
	t.check(g.inventory.size()==1 and not g.frente.has("5") and g.coins==3811,"El mueble exterior se guarda con su diseño")
	if g.inventory.is_empty(): return
	g.iniciar_desde_inventario(0)
	e.apuntar(g.camera.unproject_position(Vector3(7.5,-0.274,0)))
	e.confirmar()
	t.check(g.inventory.is_empty() and g.coins==3811 and g.acabado_actual()=="brasa","El inventario devuelve el mueble al lateral con su acabado")
	var id = e.elegido
	if id=="": return
	g.expand_gym()
	t.check(g.pos_paseo[id].x==38 and g.nodos_paseo[id].position.x==9.5,"El mobiliario lateral acompaña la ampliación")
	g._save()
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.frente==g.frente and copia.pos_paseo==g.pos_paseo and copia.cosmetics.acabado("paseo:"+id)=="brasa","Ubicaciones, bajas y estilos vuelven tras recargar")
	copia.free()
	e.seleccionar(id)
	var saldo = g.coins
	g.sell_selected()
	t.check(g.coins==saldo+47 and not g.frente.has(id) and not g.diseno_ocupado("brasa"),"Vender quita el mueble exterior y libera el diseño")
	e.elegir("speaker")
	e.apuntar(g.camera.unproject_position(Vector3(-1.5,-0.274,6)))
	e.confirmar()
	t.check(not e.valido and g.coins==saldo+47,"La colisión entre objetos del paseo no descuenta monedas")
	e.apuntar(g.camera.unproject_position(Vector3(-3,-0.274,6)))
	e.confirmar()
	t.check(g.coins==saldo+47-165 and g.exterior_items().back().music,"La compra confirmada del parlante sí aporta música")
	g.comprar_parqueo()
	g.comprar_parqueo()
	g.aparcamiento.actualizar(6)
	g.aparcamiento._terminar()
	t.check(g.aparcamiento.autos.size()==8 and g.aparcamiento.autos.filter(func(n): return n.visible).size()==6,"El estacionamiento conserva ocho puestos y refleja las visitas")
	g.reset_demo()

func _eventos(t,g):
	g.reset_demo()
	g.toggle_build_mode()
	g.sim.level = 15
	g.coins = 8000
	g.build_upper_floor()
	g.comprar_salon()
	t.check(not g.salon.comprado,"El salón necesita acceso por las escaleras")
	g._place(g.ghost_cell)
	g.sim.level = 14
	g.comprar_salon()
	g.ui.build_cards.refresh()
	t.check(not g.salon.comprado and g.ui.storey_buy.disabled,"El salón sigue bloqueado al nivel 14")
	g.sim.level = 15
	g.coins = g.salon.PRECIO-1
	g.comprar_salon()
	t.check(not g.salon.comprado and g.coins==2399,"El tercer piso exige saldo suficiente")
	g.coins = 2600
	g.ui.build_cards.refresh()
	g.ui.storey_buy.pressed.emit()
	g.comprar_salon()
	t.check(g.coins==200 and g.active_floor==2 and not g.build_mode and g.ui.horario.visible,"Una compra al nivel 15 abre el salón y cierra la obra")
	g.toggle_build_mode()
	t.check(not g.build_mode and not g._placement_allowed(Vector2i(5,5),"plant"),"Piso 3 queda reservado a las clases")
	g.sim.day_clock = 30
	g.ui.opciones[0].pressed.emit()
	g.salon.iniciar(g,"Pilates")
	g.salon.animar(0.25)
	t.check(g.salon.grupo.size()==g.salon.cupos+1 and g.salon.clase=="Zumba" and not g.rushing(),"Hay guía y asistentes en una sola clase sin adelantar el reloj")
	g.ui.storey_down.pressed.emit()
	t.check(g.active_floor==1 and not g.ui.horario.visible and g.upper_deck.visible and g.salon.en_curso(),"La clase sigue al bajar al segundo piso")
	g.ui.storey_up.pressed.emit()
	t.check(g.active_floor==2 and g.salon.grupo.size()==g.salon.cupos+1,"Volver al salón recupera el grupo")
	g.sim.day_clock = 33
	g._save()
	var copia = load("res://main.tscn").instantiate()
	copia.save_path = g.save_path
	copia._load_save()
	t.check(copia.salon.guardar()==g.salon.guardar(),"Al recargar se mantienen salón, horario e inscripciones")
	copia.free()
	g.switch_floor(0)
	g.sim.day_clock = 35.9
	g.sim.day_schedule.clear()
	var saldo = g.coins
	g._advance_calendar(0.2)
	g._advance_calendar(0.1)
	g.switch_floor(2)
	g.salon.iniciar(g,"Pilates")
	t.check(g.coins==saldo+g.salon.cupos*5 and not g.salon.en_curso() and g.salon.clase=="Zumba","Se pagan solo las entradas de una clase por día, incluso fuera de la sala")
	g.sim.week_day += 1
	g.sim.day_clock = 91
	g.salon.iniciar(g,"Pilates")
	t.check(not g.salon.en_curso(),"No se permite iniciar una clase que siga tras el cierre")
	g.sim.day_clock = 20
	g.salon.iniciar(g,"Pilates")
	g.salon.animar(1.0)
	t.check(g.salon.clase=="Pilates" and g.salon.en_curso(),"Al día siguiente se puede iniciar pilates")
	g.switch_floor(0)
	g.toggle_build_mode()
	g.coins = 3200
	g.expand_gym()
	g.expand_gym(true)
	g.switch_floor(2)
	t.check(g.salon.capacidad(g)==12 and g.salon.grupo.size()==g.salon.cupos+1,"Ampliar aumenta la capacidad del salón sin cambiar las entradas ya emitidas")
	g.reset_demo()
	t.check(not g.salon.comprado and not g.salon.en_curso() and g.active_floor==0 and g.world.visible,"Una partida nueva recupera planta baja sin salón ni entradas")
