extends RefCounted

# Esquina superior izquierda: la foto de la cuenta con el nivel del gimnasio.
# Al tocarla se abren Perfil, Gestionar gym y Ajustes.

const UITheme = preload("res://scripts/ui_theme.gd")
const Avatar = preload("res://scripts/avatar.gd")
const HudIcon = preload("res://scripts/hud_icon.gd")
const Cuenta = preload("res://scripts/cuenta.gd")
const FICHA = Vector2(276,72)

var ui
var game
var cuenta = Cuenta.new()
var boton: Button
var menu: Panel
var opciones: Dictionary = {}
var avatar: Control
var nombre_gym: Label
var nivel: Label
var barra: Panel
# Ventana Perfil.
var perfil: Panel
var perfil_avatar: Control
var perfil_nombre: Label
var perfil_correo: Label
var perfil_datos: Dictionary = {}
var perfil_nivel: Label
var perfil_barra: Panel
var perfil_detalle: Label

func construir(interfaz, padre: Control):
	ui = interfaz
	game = interfaz.game
	cuenta.leer()
	boton = ui.button(padre,"",Vector2(20,20),FICHA,alternar)
	for estado in ["normal","hover","pressed"]:
		boton.add_theme_stylebox_override(estado,UITheme.panel_style(UITheme.SURFACE if estado!="hover" else UITheme.CARD,36))
	boton.tooltip_text = "Perfil, gimnasio y ajustes"
	avatar = Avatar.place(boton,Vector2(5,4),62)
	nombre_gym = ui.label(boton,"",Vector2(78,9),16,ui.ink,176)
	nivel = ui.label(boton,"",Vector2(78,30),12,ui.accent,176)
	barra = ui._progress_bar(boton,Vector2(78,51),Vector2(176,8),UITheme.GOLD)
	menu = ui.panel(padre,Vector2(20,102),Vector2(230,170))
	_opcion("perfil","Perfil","persona",0)
	_opcion("gestion","Gestionar gym","local",1)
	_opcion("ajustes","Ajustes","",2)
	menu.hide()
	_construir_perfil()

func _opcion(id: String, texto: String, dibujo: String, fila: int):
	var b: Button = ui.button(menu,texto,Vector2(10,10+fila*51),Vector2(210,46),func(): _abrir(id))
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for estado in ["normal","hover","pressed"]:
		var estilo: StyleBoxFlat = b.get_theme_stylebox(estado).duplicate()
		estilo.content_margin_left = 50
		b.add_theme_stylebox_override(estado,estilo)
	opciones[id] = b
	if not dibujo.is_empty():
		HudIcon.place(b,Vector2(13,10),Vector2(26,26),dibujo,ui.accent,UITheme.CHIP)
		return
	var engranaje = TextureRect.new()
	engranaje.texture = load(ui.ICON_DIR+"gear.png")
	engranaje.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	engranaje.modulate = ui.accent
	engranaje.position = Vector2(11,8)
	engranaje.size = Vector2(30,30)
	engranaje.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(engranaje)

func alternar():
	var abrir = not menu.visible
	ui.close_drawer()
	ui.cerrar_ventanas()
	menu.visible = abrir

func _abrir(id: String):
	match id:
		"perfil": ui.abrir_ventana(perfil)
		"gestion": ui.abrir_ventana(ui.gestion.ventana)
		"ajustes": ui.open_settings()

func _construir_perfil():
	perfil = ui.ventana("Perfil",Vector2(470,430),"medal1")
	perfil_avatar = Avatar.place(perfil,Vector2(26,82),104)
	perfil_nombre = ui.label(perfil,"",Vector2(150,92),24,ui.ink,296)
	perfil_correo = ui.label(perfil,"",Vector2(150,126),14,ui.muted,296)
	perfil_datos.desde = ui.label(perfil,"",Vector2(150,150),14,ui.muted,296)
	var caja = ui.panel(perfil,Vector2(26,208),Vector2(418,84),UITheme.CARD)
	perfil_nivel = ui.label(caja,"",Vector2(16,10),18,ui.accent,386)
	perfil_barra = ui._progress_bar(caja,Vector2(16,40),Vector2(386,10),UITheme.GOLD)
	perfil_detalle = ui.label(caja,"",Vector2(16,56),13,ui.muted,386)
	var i = 0
	for id in ["visitas","semanas","fama"]:
		var dato = ui.panel(perfil,Vector2(26+i*143,306),Vector2(132,92),UITheme.CARD)
		var numero = ui.label(dato,"",Vector2(0,12),26,ui.ink,132)
		numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var pie = ui.label(dato,{"visitas":"visitas recibidas","semanas":"semanas abierto","fama":"de fama"}[id],Vector2(0,54),13,ui.muted,132)
		pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		perfil_datos[id] = numero
		i += 1

# 0..100: el promedio de visitas y reputación que pide el próximo nivel.
func progreso() -> float:
	var datos: Dictionary = game.sim.level_progress()
	return 50.0*(float(datos.visits)+float(datos.reputation))

func actualizar():
	nombre_gym.text = game.gym_name
	ui.ajustar_linea(nombre_gym,176,16)
	nivel.text = "Nivel %d" % game.sim.level
	ui.set_bar(barra,progreso())
	avatar.show_user(cuenta.nombre,cuenta.foto)
	if perfil.visible: _actualizar_perfil()

func _actualizar_perfil():
	perfil_avatar.show_user(cuenta.nombre,cuenta.foto)
	perfil_nombre.text = cuenta.nombre_visible()
	ui.ajustar_linea(perfil_nombre,296,24)
	perfil_correo.text = cuenta.correo if cuenta.conectada() else "Tu partida se guarda en este navegador."
	ui.ajustar_linea(perfil_correo,296,14)
	perfil_datos.desde.text = "" if cuenta.desde.is_empty() else "Te uniste el "+cuenta.desde
	var datos: Dictionary = game.sim.level_progress()
	perfil_nivel.text = "Nivel %d" % game.sim.level
	ui.set_bar(perfil_barra,progreso())
	perfil_detalle.text = "Llegaste al nivel máximo del club." if int(datos.next)==0 else "Para el nivel %d: visitas %d/%d · reputación %d/%d" % [datos.next,mini(game.sim.visits,int(datos.need_visits)),datos.need_visits,roundi(game.sim.reputation),roundi(datos.need_reputation)]
	perfil_datos.visitas.text = str(game.sim.visits)
	perfil_datos.semanas.text = str(game.sim.week_number)
	perfil_datos.fama.text = str(roundi(game.sim.fame))

func avanzar(delta: float):
	if cuenta.actualizar(delta): actualizar()
