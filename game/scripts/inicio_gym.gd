extends Control

# Comienzo de un gimnasio nuevo: nombre (ya no cambia después), lugar y la
# primera persona de recepción. El reloj espera mientras está abierto.

const UITheme = preload("res://scripts/ui_theme.gd")
const Recepcion = preload("res://scripts/receptionists.gd")
const Retrato = preload("res://scripts/retrato.gd")
const Simulation = preload("res://scripts/simulation.gd")
const TAMANO = Vector2(760,700)
const ANCHO = 228.0
const PASO = 240.0
const RASGOS = {"ciudad":"Pasa mucha gente por la puerta.","parque":"Tranquilo, con vecinos de paso.","monte":"Poca gente, pero se va más contenta."}

var ui
var game
var ventana: Panel
var campo: LineEdit
var abrir_boton: Button
var mapa = "ciudad"
var empleado = "iris"
var tarjetas_mapa: Dictionary = {}
var tarjetas_empleado: Dictionary = {}

func construir(interfaz, padre: Control):
	ui = interfaz
	game = interfaz.game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	padre.add_child(self)
	var sombra = ColorRect.new()
	sombra.color = Color(0.07,0.13,0.11,0.5)
	sombra.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sombra)
	ventana = ui.panel(self,Vector2.ZERO,TAMANO)
	ventana.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	ui.club_sign(ventana,"Abrí tu gimnasio",Vector2(TAMANO.x-10,54),"star")
	ui.label(ventana,"¿Cómo se llama?",Vector2(26,72),16,ui.accent,350)
	campo = LineEdit.new()
	campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for estado in ["normal","focus"]: campo.add_theme_stylebox_override(estado,ui.style(UITheme.CHIP if estado=="normal" else Color.TRANSPARENT,8,UITheme.SELECTED_BORDER if estado=="focus" else Color.TRANSPARENT,2))
	campo.add_theme_color_override("font_color",ui.ink)
	campo.add_theme_color_override("font_placeholder_color",ui.muted)
	campo.add_theme_color_override("caret_color",ui.ink)
	campo.add_theme_font_size_override("font_size",18)
	campo.placeholder_text = "Escribí el nombre"
	campo.max_length = 24
	campo.position = Vector2(26,98)
	campo.size = Vector2(350,42)
	ventana.add_child(campo)
	campo.text_changed.connect(func(_texto): _refrescar())
	campo.text_submitted.connect(func(_texto): confirmar())
	ui.label(ventana,"Elegilo bien: después no se puede cambiar.",Vector2(392,110),13,ui.muted,342)
	ui.label(ventana,"¿Dónde abre?",Vector2(26,156),16,ui.accent,708)
	var i = 0
	for id in ["ciudad","parque","monte"]:
		tarjetas_mapa[id] = _tarjeta(Vector2(26+i*PASO,182),Vector2(ANCHO,158),func(): _elegir_mapa(id))
		_contenido_mapa(tarjetas_mapa[id],id)
		i += 1
	ui.label(ventana,"¿Quién atiende la recepción?",Vector2(26,356),16,ui.accent,708)
	i = 0
	for id in Recepcion.EQUIPO:
		tarjetas_empleado[id] = _tarjeta(Vector2(26+i*PASO,382),Vector2(ANCHO,226),func(): _elegir_empleado(id))
		_contenido_empleado(tarjetas_empleado[id],id)
		i += 1
	ui.label(ventana,"Empezás con %d monedas." % Simulation.START_COINS,Vector2(26,638),15,ui.ink,468)
	abrir_boton = ui.button(ventana,"Abrir gimnasio",Vector2(506,626),Vector2(228,50),confirmar,true)
	ui.gold_action(abrir_boton)
	hide()

func _tarjeta(pos: Vector2, tamano: Vector2, accion: Callable) -> Button:
	return ui.button(ventana,"",pos,tamano,accion)

func _contenido_mapa(card: Button, id: String):
	var lienzo = _lienzo(card,Rect2(7,7,ANCHO-14,80))
	lienzo.draw.connect(func(): _dibujar_mapa(lienzo,id))
	ui.label(card,str(game.Mapas.DATOS[id].nombre),Vector2(14,90),18,ui.ink,ANCHO-28)
	ui.parrafo(card,RASGOS[id],Vector2(14,114),Vector2(ANCHO-28,36),13,ui.muted)

func _contenido_empleado(card: Button, id: String):
	var datos: Dictionary = Recepcion.EQUIPO[id]
	var lienzo = _lienzo(card,Rect2(7,7,ANCHO-14,92))
	lienzo.draw.connect(func(): lienzo.draw_rect(Rect2(Vector2.ZERO,lienzo.size),Color("bfd3b2")))
	var figura = _lienzo(lienzo,Rect2(Vector2.ZERO,lienzo.size))
	Retrato.pintar(figura,func(): return Retrato.recepcion(datos))
	ui.label(card,str(datos.nombre),Vector2(14,102),18,ui.ink,80)
	var sueldo = ui.label(card,"%d por mes" % Recepcion.sueldo_mensual(id),Vector2(94,105),13,UITheme.CORAL,ANCHO-108)
	sueldo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fila = 0
	for dato in [["Velocidad","speed"],["Encanto","charm"],["Ventas","sales"]]:
		ui.label(card,dato[0],Vector2(14,127+fila*18),12,ui.muted,66)
		var barra = ui._progress_bar(card,Vector2(84,133+fila*18),Vector2(104,7),UITheme.GOLD)
		ui.set_bar(barra,float(datos[dato[1]]))
		ui.label(card,str(int(datos[dato[1]])),Vector2(196,127+fila*18),12,ui.ink,26)
		fila += 1
	ui.parrafo(card,str(datos.lema),Vector2(14,184),Vector2(ANCHO-28,34),12,ui.muted)

func _lienzo(padre: Control, zona: Rect2) -> Control:
	var lienzo = Control.new()
	lienzo.position = zona.position
	lienzo.size = zona.size
	lienzo.clip_contents = true
	lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(lienzo)
	return lienzo

func _dibujar_mapa(l: Control, id: String):
	var w = l.size.x
	var h = l.size.y
	l.draw_rect(Rect2(0,0,w,h),Color({"ciudad":"cfdcea","parque":"d3e8dc","monte":"c9ddf0"}[id]))
	l.draw_circle(Vector2(w-30,20),10,Color("f3d27a"),true,-1,true)
	match id:
		"ciudad":
			var colores = [Color("ccb397"),Color("d9bbab"),Color("a4b7b1"),Color("c2b6cf")]
			for i in 6:
				var alto = [38.0,54.0,30.0,60.0,44.0,34.0][i]
				var x = 4.0+i*36.0
				l.draw_rect(Rect2(x,h-12-alto,32,alto),colores[i%4])
				for fila in floori(alto/13.0):
					for columna in 3: l.draw_rect(Rect2(x+5+columna*8.5,h-7-alto+fila*12,5,6),Color("607e7c"))
			l.draw_rect(Rect2(0,h-12,w,12),Color("656c6a"))
			for i in 8: l.draw_rect(Rect2(6+i*28,h-7,14,2),Color("dac89c"))
		"parque":
			l.draw_rect(Rect2(0,h-26,w,26),Color("8fb780"))
			l.draw_colored_polygon(PackedVector2Array([Vector2(w*0.42,h-26),Vector2(w*0.5,h-26),Vector2(w*0.66,h),Vector2(w*0.36,h)]),Color("dccba4"))
			for arbol in [Vector2(28,h-18),Vector2(66,h-24),Vector2(150,h-22),Vector2(188,h-14)]:
				l.draw_rect(Rect2(arbol.x-2.5,arbol.y-16,5,18),Color("87735b"))
				for copa in [[Vector2(-8,-22),11.0,Color("668e70")],[Vector2(8,-22),11.0,Color("83a580")],[Vector2(0,-32),12.0,Color("98ad81")]]: l.draw_circle(arbol+copa[0],copa[1],copa[2],true,-1,true)
		"monte":
			l.draw_colored_polygon(PackedVector2Array([Vector2(20,h),Vector2(78,14),Vector2(140,h)]),Color("8fa3ad"))
			l.draw_colored_polygon(PackedVector2Array([Vector2(62,32),Vector2(78,14),Vector2(94,32),Vector2(84,28),Vector2(76,36)]),Color("f7f7f0"))
			l.draw_colored_polygon(PackedVector2Array([Vector2(96,h),Vector2(150,28),Vector2(212,h)]),Color("728a8e"))
			l.draw_rect(Rect2(0,h-14,w,14),Color("96aa8d"))
			for x in [16,44,168,194]: l.draw_colored_polygon(PackedVector2Array([Vector2(x-10,h-8),Vector2(x,h-38),Vector2(x+10,h-8)]),Color("557a62"))

func _elegir_mapa(id: String):
	mapa = id
	game.elegir_mapa(id)
	_refrescar()

func _elegir_empleado(id: String):
	empleado = id
	_refrescar()

func _refrescar():
	for grupo in [[tarjetas_mapa,mapa],[tarjetas_empleado,empleado]]:
		for id in grupo[0]:
			var elegida = id==grupo[1]
			for estado in ["normal","hover","pressed"]: grupo[0][id].add_theme_stylebox_override(estado,ui.style(UITheme.SELECTED if elegida else UITheme.CARD,10,UITheme.SELECTED_BORDER if elegida else UITheme.BORDER,3 if elegida else 1))
	abrir_boton.disabled = campo.text.strip_edges().is_empty()
	abrir_boton.tooltip_text = "Escribí el nombre para abrir" if abrir_boton.disabled else ""

func abrir():
	if visible: return
	mapa = game.map_id
	show()
	_refrescar()
	campo.grab_focus()

func confirmar():
	if campo.text.strip_edges().is_empty(): return
	hide()
	game.abrir_gimnasio(campo.text,mapa,empleado)
	campo.clear()
