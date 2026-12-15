extends RefCounted

# Pantalla de la tercera ronda: cruz, barra, avatar y sus ventanas,
# opiniones del día, ajustes y comienzo de una partida. Lo corre smoke.gd.

const Cuenta = preload("res://scripts/cuenta.gd")
const Billing = preload("res://scripts/billing.gd")

func run(t, game):
	game.reset_demo()
	_lugares(t,game)
	_opiniones(t,game)
	_ventanas(t,game)
	_catalogo(t,game)
	_gestion(t,game)
	_ajustes(t,game)
	_inicio(t,game)
	_cuenta(t)
	game.reset_demo()

func _lugares(t, game):
	var ui = game.ui
	ui.refresh()
	var pantalla = ui.root.get_global_rect()
	var cruz = ui.storey_bar.get_global_rect()
	var barra = ui.build_button.get_parent().get_global_rect()
	t.check(pantalla.end.y-barra.end.y<40 and absf(barra.get_center().x-pantalla.get_center().x)<2.0,"El día, el tiempo y Construir van abajo, al centro")
	t.check(cruz.position.x<40 and pantalla.end.y-cruz.end.y<40 and not cruz.intersects(barra),"La cruz de la vista va abajo a la izquierda")
	var vista = game.view_turns
	var flechas = ui.storey_bar.get_children().filter(func(n): return n is Button and n!=ui.storey_up and n!=ui.storey_down)
	flechas[1].pressed.emit()
	var giro = game.view_turns!=vista
	flechas[0].pressed.emit()
	t.check(flechas.size()==2 and giro and game.view_turns==vista,"Las flechas de los lados giran la vista y la devuelven")
	t.check(ui.jugador.boton.get_global_rect().position.x<40 and ui.jugador.nombre_gym.text==game.gym_name and ui.jugador.nivel.text=="Nivel 1","El avatar muestra el gimnasio y su nivel arriba a la izquierda")
	t.check(ui.happiness.mouse_filter!=Control.MOUSE_FILTER_STOP or not ui.happiness is Button,"La fama es solo un indicador")

func _opiniones(t, game):
	var ui = game.ui
	game.record_comment("mateo","Quería entrenar en la bicicleta pero esperé demasiado y me tuve que ir sin terminar mi rutina de hoy, otra vez.")
	ui.open_history()
	var tarjeta: Control = ui.history_list.get_child(0)
	var texto: Label = tarjeta.get_children().back()
	t.check(texto.get_line_count()*texto.get_line_height()<=texto.size.y+1 and texto.position.y+texto.size.y<=tarjeta.custom_minimum_size.y,"El texto de una opinión larga queda dentro de su tarjeta")
	game.week_day += 1
	ui.refresh()
	t.check(game.opiniones_de_hoy().is_empty() and ui.history_list.get_child_count()==1 and ui.history_list.get_child(0) is Label,"Al cambiar el día las opiniones empiezan de cero")
	ui.history.hide()
	game.reset_demo()

func _ventanas(t, game):
	var ui = game.ui
	ui.jugador.boton.pressed.emit()
	t.check(ui.jugador.menu.visible and ui.jugador.opciones.keys()==["perfil","gestion","ajustes"],"Tocar el avatar abre Perfil, Gestionar gym y Ajustes")
	var abiertas = {}
	for id in ["perfil","gestion","ajustes"]:
		ui.jugador.alternar()
		ui.jugador.opciones[id].pressed.emit()
		abiertas[id] = ui.ventanas.filter(func(v): return v.visible).size()==1 and not ui.jugador.menu.visible
	t.check(abiertas.values().all(func(v): return v),"Cada opción abre su ventana y siempre hay una sola")
	ui.open_drawer(true)
	t.check(not ui.ventanas.any(func(v): return v.visible),"El catálogo cierra las ventanas")
	ui.close_drawer()
	ui.jugador._abrir("perfil")
	t.check(ui.jugador.perfil_nombre.text=="Invitado" and ui.jugador.perfil_nivel.text=="Nivel 1" and ui.jugador.perfil_detalle.text.contains("nivel 2"),"Perfil muestra quién juega y lo que falta para el próximo nivel")
	t.check(ui.close_active_panel() and not ui.jugador.perfil.visible,"Escape cierra la ventana")

func _catalogo(t, game):
	var ui = game.ui
	ui.open_category("interior")
	var pequenas = ui.SUBINTERIOR.all(func(id): return ui.category_tabs[id].size.y<ui.category_tabs.interior.size.y and ui.category_tabs[id].size.x<ui.category_tabs.interior.size.x)
	t.check("floor" in ui.SUBINTERIOR and not "floor" in ui.CATEGORIES and ui.interior_tabs.visible and pequenas,"Pisos está dentro de Interior y las subcategorías son más pequeñas")
	ui.open_category("floor")
	t.check(ui.interior_tabs.visible and ui.shop_panel.visible and ui.shop.base_floors.visible,"Pisos abre sus acabados y losetas dentro de Interior")
	ui.open_category("staff")
	var seccion = ui.secciones.staff
	var recepcion = seccion.tarjetas["recepcion:nico"]
	var limpieza = seccion.tarjetas["limpieza:nelly"]
	t.check(seccion.titulos.size()==3 and seccion.tarjetas.has("instructor") and seccion.titulos[1].position.y>=recepcion.position.y+recepcion.size.y and limpieza.position.y>seccion.titulos[1].position.y,"Personal separa la recepción de la limpieza")
	ui.close_drawer()

func _gestion(t, game):
	var ui = game.ui
	var panel = ui.gestion
	game.coins = 2000
	ui.jugador._abrir("gestion")
	var cuota = int(game.sim.billing.fee)
	panel.fee_up.pressed.emit()
	t.check(int(game.sim.billing.fee)==cuota+Billing.FEE_STEP and panel.fee_label.text==str(cuota+Billing.FEE_STEP),"La cuota se sube desde Gestionar gym")
	panel.fee_down.pressed.emit()
	t.check(int(game.sim.billing.fee)==cuota,"Y se baja")
	t.check(panel.nombre.text==game.gym_name and panel.ventana.find_children("*","LineEdit",true,false).is_empty(),"El nombre del gimnasio se ve y no se puede cambiar")
	game.contratar_limpieza("bruno")
	ui.refresh()
	t.check(panel.total.text.contains(str(224+420)) and panel.equipo[1].titulo.text=="Bruno","Los gastos suman los salarios y el equipo muestra a cada uno")
	panel.equipo[1].boton.pressed.emit()
	t.check(not game.sim.limpieza.mensual.renovar and panel.equipo[1].boton.text=="Renovar","El servicio de limpieza se puede dejar de renovar")
	panel.equipo[0].boton.pressed.emit()
	t.check(game.plantilla.is_empty() and panel.equipo[0].titulo.text=="Bruno","Despedir a alguien lo saca de la lista")
	game.reset_demo()

func _ajustes(t, game):
	var ui = game.ui
	var audio = game.gym_audio
	var antes = [audio.volume,audio.music_volume,audio.muted]
	ui.open_settings()
	ui.ajustes.efectos.value = 30
	ui.ajustes.musica.value = 80
	t.check(is_equal_approx(audio.volume,0.3) and is_equal_approx(audio.music_volume,0.8),"Efectos y música tienen su propio volumen")
	ui.ajustes.musica.value = 0
	t.check(audio.music_volume==0.0 and is_equal_approx(audio.volume,0.3),"Apagar la música no toca los efectos")
	audio.settings_changed(antes[0],antes[2])
	audio.music_changed(antes[1])
	if game.quality!=null:
		ui.ajustes.calidades[2].pressed.emit()
		t.check(game.quality.level==2 and not game.quality.automatic,"La calidad de los gráficos se puede elegir")
		ui.ajustes.calidades[-1].pressed.emit()
		t.check(game.quality.automatic,"Y volver a automática")
	game.coins = 77
	ui.ajustes.reiniciar.pressed.emit()
	t.check(game.coins==77 and ui.ajustes.reiniciar.text.contains("otra vez"),"Empezar de nuevo pide confirmar")
	ui.cerrar_ventanas()
	t.check(ui.ajustes.reiniciar.text=="Empezar de nuevo","Cerrar Ajustes cancela el reinicio")

func _inicio(t, game):
	var ui = game.ui
	game.reset_demo()
	var inicio = ui.inicio
	inicio.abrir()
	t.check(ui.inicio_abierto() and game.coins==2000,"Una partida nueva empieza con 2000 monedas y sus preguntas")
	var reloj = game.day_clock
	game._process(0.5)
	t.check(game.day_clock==reloj,"El tiempo espera las respuestas")
	inicio.campo.text = "  "
	inicio.confirmar()
	var espera = ui.inicio_abierto()
	inicio.campo.text = "La Estación"
	inicio._elegir_mapa("monte")
	inicio._elegir_empleado("nico")
	inicio.confirmar()
	t.check(espera and not ui.inicio_abierto() and game.gym_name=="La Estación" and str(game.map_traits().id)=="monte" and game.plantilla==["nico"] and game.receptionist_stats().speed==90,"El gimnasio abre con su nombre, su lugar y su primera persona")
	var sueldos = game.Recepcion.EQUIPO.values().map(func(p): return int(p.sueldo))
	t.check(sueldos[0]<sueldos[1] and sueldos[1]<sueldos[2],"Hay una opción barata, una media y una excelente más cara")
	game.elegir_mapa("ciudad")

func _cuenta(t):
	t.check(Cuenta.fecha("2026-12-09T10:00:00Z")=="9 de diciembre de 2026" and Cuenta.fecha("ayer").is_empty(),"La fecha de ingreso se lee en español")
	var imagen = Image.create(8,8,false,Image.FORMAT_RGBA8)
	imagen.fill(Color.RED)
	t.check(Cuenta.textura(Marshalls.raw_to_base64(imagen.save_png_to_buffer()))!=null and Cuenta.textura("bm8gc295IHVuYSBpbWFnZW4=")==null,"La foto de la cuenta se convierte en imagen y los datos malos se ignoran")
