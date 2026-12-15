extends Node

const T = preload("res://scripts/ui_theme.gd")
const Visor = preload("res://scripts/visor_pruebas.gd")
const SECCIONES = ["Partida","Clientes","Animaciones","Gimnasio","Pruebas"]
var ui
var g
var lab
var atajo: Button
var panel: Panel
var paginas := []
var pestanas := []
var resumen: Label
var aviso: Label
var numeros := []
var selector_nivel: OptionButton
var tiempo := 0.0
var visor
var actores: OptionButton
var animaciones: OptionButton
var llegadas: Button
var limite: Button
var monitor: Label
var elegido: OptionButton
var saldo: LineEdit
var extra: OptionButton
var registro := []

func preparar(interfaz):
	ui = interfaz
	g = ui.game
	lab = g.laboratorio
	if not g.Session.cloud(): set_process(false)

func _process(dt):
	tiempo -= dt
	if tiempo>0: return
	tiempo = 0.4
	actualizar()

func actualizar():
	var ok = lab.actualizar()
	if not ok:
		if is_instance_valid(atajo): atajo.hide()
		if is_instance_valid(panel): panel.hide()
		return
	if not is_instance_valid(atajo):
		atajo = ui.set_icon(ui.button(ui.root,"Modo Dios",Vector2(20,142),Vector2(153,39),abrir),"star",16)
		ui.gold_action(atajo)
	atajo.visible = not ui.drawer.visible and not ui.inicio_abierto() and not ui.ventanas.any(func(p): return p.visible)
	if is_instance_valid(panel) and panel.visible: refrescar()

func abrir():
	if not lab.permite(): return
	if not is_instance_valid(panel): construir()
	ui.abrir_ventana(panel)
	panel.move_to_front()
	atajo.hide()
	aviso.text = "Cuenta de prueba · los cambios se guardan en esta partida"
	refrescar()

func boton(p,texto,x,y,w,accion,principal := false):
	var b = ui.button(p,texto,Vector2(x,y),Vector2(w,39),accion,principal)
	b.add_theme_font_size_override("font_size",13 if w<100 else 15)
	return b

func selector(p,x,y,w,lista):
	var b = OptionButton.new()
	b.position = Vector2(x,y)
	b.size = Vector2(w,39)
	b.fit_to_longest_item = false
	b.add_theme_stylebox_override("normal",T.button_style(T.CHIP))
	b.add_theme_stylebox_override("hover",T.button_style(T.CHIP_HOVER))
	b.add_theme_color_override("font_color",T.INK)
	b.add_theme_color_override("font_hover_color",T.INK)
	b.add_theme_color_override("font_pressed_color",T.INK)
	b.add_theme_font_size_override("font_size",15)
	for nombre in lista: b.add_item(nombre)
	p.add_child(b)
	return b

func construir():
	panel = ui.ventana("Modo Dios",Vector2(612,568),"star")
	for i in SECCIONES.size():
		var pagina = Control.new()
		pagina.position = Vector2(18,156)
		pagina.size = Vector2(576,351)
		panel.add_child(pagina)
		paginas.append(pagina)
		pestanas.append(boton(panel,SECCIONES[i],18+i*116,70,111,cambiar.bind(i)))
	resumen = ui.label(panel,"",Vector2(20,121),15,T.ACCENT,570)
	var pie = ui.panel(panel,Vector2(17,511),Vector2(578,40),T.ACCENT)
	aviso = ui.label(pie,"",Vector2(13,9),14,T.ON_ACCENT,550)
	_partida(paginas[0])
	_clientes(paginas[1])
	_animar(paginas[2])
	_local(paginas[3])
	_pruebas(paginas[4])
	cambiar(0)

func cambiar(indice):
	if not lab.permite(): return
	for i in paginas.size():
		paginas[i].visible = i==indice
		ui.select_tab(pestanas[i],i==indice)
	if indice==2 and not is_instance_valid(visor.sujeto): reproducir()
	aviso.text = ["Los cambios se guardan en tu partida de prueba.","Aforo libre y llegadas continuas duran sólo esta sesión.","Elegí un personaje y una animación para probarla en bucle.","Los cambios afectan a las máquinas y objetos de esta partida.","La velocidad y la pausa duran sólo esta sesión."][indice]
	refrescar()

func _partida(p):
	var dinero = ui.panel(p,Vector2.ZERO,Vector2(576,108),T.CARD)
	ui.label(dinero,"Monedas de prueba",Vector2(14,10),18,T.INK)
	saldo = LineEdit.new()
	saldo.placeholder_text = "Monto exacto"
	saldo.max_length = 7
	saldo.add_theme_stylebox_override("normal",ui.style(T.SURFACE,8,T.BORDER,1))
	saldo.add_theme_stylebox_override("focus",ui.style(T.CARD,8,T.ACCENT,2))
	saldo.add_theme_color_override("font_color",T.INK)
	saldo.add_theme_color_override("caret_color",T.ACCENT)
	saldo.add_theme_color_override("font_placeholder_color",T.MUTED)
	saldo.position = Vector2(13,49)
	saldo.size = Vector2(146,40)
	saldo.add_theme_font_size_override("font_size",16)
	saldo.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	saldo.text_submitted.connect(func(_s): fijar_saldo())
	dinero.add_child(saldo)
	boton(dinero,"Fijar saldo",167,49,112,fijar_saldo,true)
	boton(dinero,"−1.000",287,49,84,actuar.bind("sumar",-1000))
	boton(dinero,"+1.000",379,49,84,actuar.bind("sumar",1000))
	boton(dinero,"+50.000",471,49,92,actuar.bind("sumar",50000))
	for i in 3:
		var fila = ui.panel(p,Vector2(0,119+i*65),Vector2(576,58),T.CARD)
		numeros.append(ui.label(fila,"",Vector2(14,16),17,T.INK,185))
		if i==0:
			var niveles = range(1,g.Content.MAX_LEVEL+1).map(func(n): return "Nivel "+str(n))
			selector_nivel = selector(fila,199,8,143,niveles)
			selector_nivel.item_selected.connect(func(n): actuar("nivel",n+1))
			boton(fila,"−1",347,8,67,func(): actuar("nivel",g.sim.level-1))
			boton(fila,"+1",421,8,67,func(): actuar("nivel",g.sim.level+1))
			boton(fila,"Máx.",495,8,67,actuar.bind("nivel",g.Content.MAX_LEVEL))
			continue
		var valores = [0,25,50,75,100]
		for j in valores.size():
			boton(fila,str(valores[j]),199+j*74,8,67,actuar.bind(["nivel","fama","reputacion"][i],valores[j]))
	ui.label(p,"El nivel mínimo depende de las visitas y la reputación.",Vector2(6,323),14,T.MUTED)

func fijar_saldo():
	if not saldo.text.is_valid_int() or int(saldo.text)<0:
		aviso.text = "Escribí un monto de 0 a 9.999.999"
		return
	actuar("saldo",int(saldo.text))
	saldo.clear()
	saldo.release_focus()

func _clientes(p):
	var cuadro = ui.panel(p,Vector2.ZERO,Vector2(576,119),T.CARD)
	ui.label(cuadro,"Enviar al gimnasio",Vector2(13,9),18,T.INK)
	elegido = selector(cuadro,14,46,176,g.Content.PEOPLE.map(func(c): return c.name))
	boton(cuadro,"Enviar",198,46,96,func(): actuar("persona",g.Content.PEOPLE[elegido.selected].id),true)
	for i in 3:
		boton(cuadro,["+1","+5","Todos"][i],302+87*i,46,80,actuar.bind("clientes",[1,5,g.clients.size()][i]))
	ui.label(cuadro,"Cada personaje tiene un solo turno activo.",Vector2(14,92),13,T.MUTED)
	llegadas = boton(p,"",0,134,284,actuar.bind("demanda"))
	limite = boton(p,"",292,134,284,actuar.bind("aforo"))
	boton(p,"Vaciar fila y detener llegadas",0,185,576,actuar.bind("fila"))
	ui.label(p,"Ánimo de todos los clientes",Vector2(4,248),17,T.INK)
	for i in 3:
		boton(p,["Molestos","Neutros","Felices"][i],193*i,284,186,actuar.bind("animo",[10,50,100][i]))

func _animar(p):
	var lienzo = ui.panel(p,Vector2.ZERO,Vector2(289,335),T.ACCENT)
	visor = Visor.new()
	visor.position = Vector2(4,4)
	visor.size = Vector2(281,327)
	lienzo.add_child(visor)
	visor.preparar(g)
	ui.label(p,"Personaje",Vector2(308,0),15,T.MUTED)
	actores = selector(p,306,25,267,g.Content.PEOPLE.map(func(c): return c.name))
	ui.label(p,"Animación",Vector2(308,80),15,T.MUTED)
	animaciones = selector(p,306,105,267,Visor.opciones().map(func(id): return Visor.Content.FUERZA[id].name if id in Visor.Content.FUERZA else Visor.NOMBRES.get(id,id)))
	actores.item_selected.connect(func(_i): reproducir())
	animaciones.item_selected.connect(func(_i): reproducir())
	boton(p,"Girar",306,164,128,func(): visor.angulo += PI/2; visor.reencuadrar())
	boton(p,"Repetir",442,164,131,reproducir,true)
	ui.label(p,"Velocidad del visor",Vector2(308,226),15,T.MUTED)
	for i in 4:
		boton(p,["Pausa","½×","1×","2×"][i],306+i*68,254,63,poner_ritmo.bind([0,0.5,1,2][i]))
	ui.label(p,"El visor no reserva máquinas del club.",Vector2(306,307),13,T.MUTED)

func reproducir():
	if lab.permite(): visor.ver(g.Content.PEOPLE[actores.selected],Visor.opciones()[animaciones.selected])

func poner_ritmo(valor):
	visor.ritmo = valor

func _local(p):
	ui.label(p,"Estado de máquinas libres",Vector2(4,0),17,T.INK)
	for i in 3:
		boton(p,["Averiar","Desgastar","Reparar"][i],i*193,31,186,actuar.bind("estado",[0,45,100][i]))
	ui.label(p,"Limpieza del local",Vector2(4,92),17,T.INK)
	for i in 3:
		boton(p,["Charco","Pared sucia","Mareo"][i],i*193,122,186,actuar.bind("mancha",["charco","pared","vomito"][i]))
	boton(p,"Limpiar todo",0,172,576,actuar.bind("limpiar"),true)
	ui.label(p,"Catálogo",Vector2(4,231),17,T.INK)
	boton(p,"Dar todos los estilos",0,263,282,actuar.bind("estilos"))
	boton(p,"Dar lote de muebles",292,263,282,actuar.bind("inventario"))
	ui.label(p,"El lote incluye cada mueble y cada modelo de bicicleta.",Vector2(4,317),14,T.MUTED)

func _pruebas(p):
	monitor = ui.label(ui.panel(p,Vector2.ZERO,Vector2(576,71),T.ACCENT),"",Vector2(14,10),16,T.ON_ACCENT,546)
	ui.label(p,"Velocidad del juego",Vector2(4,87),17,T.INK)
	for i in 6: boton(p,["Pausa","1×","2×","3×","4×","8×"][i],i*96,114,90,actuar.bind("velocidad",[0,1,2,3,4,8][i]))
	boton(p,"Avanzar 1 hora",0,170,180,actuar.bind("tiempo",60))
	boton(p,"Siguiente día",189,170,180,actuar.bind("dia"))
	boton(p,"Guardar ahora",378,170,192,actuar.bind("guardar"),true)
	ui.label(p,"Herramientas extra",Vector2(4,234),17,T.INK)
	extra = selector(p,0,265,374,[])
	boton(p,"Ejecutar",385,265,185,ejecutar_extra,true)
	ui.label(p,"Avanzar el reloj procesa citas y cierres de jornada.",Vector2(4,317),14,T.MUTED)

func ejecutar_extra():
	if extra.selected>=0: actuar("extra",registro[extra.selected])

func actuar(accion,valor=0):
	if not lab.permite():
		panel.hide()
		return
	aviso.text = lab.ejecutar(accion,valor)
	ui.ajustar_linea(aviso,550,14)
	g.gym_audio.cue("acabado")
	ui.refresh()
	refrescar()

func refrescar():
	var estado = g.capacidad()
	resumen.text = "%d monedas     ·     %d / %d dentro     ·     %d en fila     ·     %s"%[g.coins,g.visitas_presentes(),estado.aforo,g.admision.fila.size(),g.Content.clock(g.day_clock)]
	numeros[0].text = "Nivel del club"
	selector_nivel.select(g.sim.level-1)
	numeros[1].text = "Fama   %d"%roundi(g.sim.fame)
	numeros[2].text = "Reputación   %d"%roundi(g.reputation)
	llegadas.text = "Llegadas continuas · "+("Sí" if lab.alta_demanda else "No")
	limite.text = "Aforo · "+("Sin límite" if lab.sin_limite else "Normal")
	monitor.text = "%d FPS     ·     Semana %d     ·     Día %d     ·     %s\nEquipos activos  %d     ·     %d %% de limpieza     ·     %d en espera"%[Engine.get_frames_per_second(),g.week_number,g.week_day+1,"Pausa" if g.paused else str(g.speed)+"×",estado.maquinas,g.sim.limpieza.nivel(),g.admision.fila.size()]
	if registro!=lab.extensiones.keys():
		registro = lab.extensiones.keys()
		extra.clear()
		for nombre in registro: extra.add_item(nombre)
