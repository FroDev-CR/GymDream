extends Control

# Los identificadores y tonos guardados se validan contra la colección local.
const Visitante = preload("res://scripts/visitor.gd")
const T = preload("res://scripts/ui_theme.gd")
const MODELOS = {"woman-a":"Deportivo","casual":"Clásico","beach":"Verano","hoodie":"Urbano","punk":"Rebelde"}
const TONOS = {
	"piel":["f4ceb1","e5ae80","c58b62","aa6947","834f37","593729"],
	"pelo":["302722","694332","a9613a","d9ac65","c5c5be","663e61"],
	"camisa":["148477","26425b","d85643","eda736","8055a5","f9efdf"],
	"pantalon":["263943","197772","5c729c","793f57","886149","b7af97"],
	"calzado":["fff4df","303744","288e7a","f9a333","e85d56","78a9ed"]
}
const ROTULOS = ["Piel","Cabello","Camiseta","Pantalón","Calzado"]
var ui
var personaje: Node3D
var borrador := {}
var tonos := {}
var nombre: Label
var confirmar: Button
var cerrar: Button
var siguiente: Button
var fondo: Panel
var marco: SubViewportContainer
var giro := -0.28
var pausa := false

static func validar(datos) -> Dictionary:
	if not datos is Dictionary or not datos.get("modelo") is String or not MODELOS.has(datos.modelo): return {}
	var estilo = {"modelo":datos.modelo}
	for k in TONOS:
		estilo[k] = datos.get(k) if datos.get(k) in TONOS[k] else TONOS[k][0]
	return estilo

static func crear(estilo: Dictionary):
	var v = Visitante.new()
	v.apply_look({"model":estilo.modelo,"hair_color":Color(estilo.pelo),"shoe_color":Color(estilo.calzado),"face":27})
	v.skin_color = Color(estilo.piel)
	v.shirt_color = Color(estilo.camisa)
	v.pants_color = Color(estilo.pantalon)
	return v

func montar(interfaz):
	ui = interfaz
	ui.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var velo = ColorRect.new()
	velo.color = Color("0c272bc9")
	add_child(velo)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ficha = ui.panel(self,Vector2.ZERO,Vector2(722,504))
	ficha.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	ui.club_sign(ficha,"Tu entrenador",Vector2(712,52),"medal1")
	cerrar = ui.set_icon(ui.button(ficha,"",Vector2(668,12),Vector2(39,35),cancelar),"cross",16)
	fondo = ui.panel(ficha,Vector2(18,72),Vector2(277,414),T.SELECTED)
	fondo.add_theme_stylebox_override("panel",ui.style(Color("c1e5d4"),13,Color("8bbca8"),2))
	var base = Control.new()
	fondo.add_child(base)
	base.size = fondo.size
	base.mouse_filter = MOUSE_FILTER_IGNORE
	base.draw.connect(_escenario.bind(base))
	ui.parrafo(fondo,"MODELO",Vector2(43,10),Vector2(191,21),12,T.ACCENT)
	nombre = ui.parrafo(fondo,"",Vector2(53,29),Vector2(171,30),21,T.INK)
	ui.set_icon(ui.button(fondo,"",Vector2(10,14),Vector2(45,43),cambiar.bind(-1),true),"arrowLeft",21)
	siguiente = ui.set_icon(ui.button(fondo,"",Vector2(222,14),Vector2(45,43),cambiar.bind(1),true),"arrowRight",21)
	ui.button(fondo,"Girar",Vector2(13,354),Vector2(118,44),rotar,true)
	ui.button(fondo,"Al azar",Vector2(144,354),Vector2(120,44),azar)
	ui.parrafo(ficha,"Elegí tus colores",Vector2(312,72),Vector2(392,34),20,T.ACCENT)
	for i in TONOS.size():
		var k = TONOS.keys()[i]
		var y = 112+i*59
		var fila = ui.panel(ficha,Vector2(311,y),Vector2(393,54),T.CARD)
		ui.parrafo(fila,ROTULOS[i],Vector2(3,6),Vector2(89,42),15,T.INK)
		tonos[k] = []
		for j in TONOS[k].size():
			var b = ui.button(fila,"",Vector2(93+j*49,6),Vector2(43,42),elegir.bind(k,j))
			var color = Color(TONOS[k][j])
			b.add_theme_stylebox_override("hover",ui.style(color,13,T.GOLD,3))
			b.add_theme_stylebox_override("pressed",ui.style(color,13,T.ACCENT,4))
			b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_theme_constant_override("icon_max_width",17)
			for estado in ["normal","hover","pressed","focus"]:
				b.add_theme_color_override("icon_"+estado+"_color",T.SURFACE if color.get_luminance()<0.36 else T.INK)
			tonos[k].append(b)
	ui.parrafo(ficha,"Podés cambiarlo después en Mi estilo.",Vector2(313,407),Vector2(389,26),14,T.MUTED)
	confirmar = ui.button(ficha,"",Vector2(311,438),Vector2(393,48),aceptar,true)
	ui.gold_action(confirmar)

func _escenario(c):
	c.draw_circle(Vector2(138,198),113,Color("dbefe0"),true,-1,true)
	c.draw_set_transform(Vector2(138,317),0,Vector2(1,0.18))
	c.draw_circle(Vector2(0,30),102,Color("589789"),true,-1,true)
	c.draw_circle(Vector2.ZERO,102,Color("fbefd2"),true,-1,true)
	c.draw_arc(Vector2.ZERO,91,0,TAU,64,Color("e9ad50"),3,true)

func abrir():
	if visible or ui.taller.reto.visible: return
	var e = ui.game.entrenador
	e._soltar()
	pausa = ui.game.paused
	ui.game.paused = true
	ui.game.pointer_down = false
	ui.game.touches.clear()
	confirmar.text = "Guardar cambios" if e.activo else "Guardar y entrar"
	borrador = e.estilo.duplicate() if not e.estilo.is_empty() else validar({"modelo":"woman-a","piel":"c58b62"})
	giro = -0.28
	move_to_front()
	show()
	marco = SubViewportContainer.new()
	marco.position = Vector2(15,61)
	marco.size = Vector2(247,283)
	marco.stretch = true
	marco.mouse_filter = MOUSE_FILTER_IGNORE
	fondo.add_child(marco)
	var vista = SubViewport.new()
	vista.own_world_3d = true
	vista.transparent_bg = true
	vista.msaa_3d = Viewport.MSAA_2X
	vista.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	marco.add_child(vista)
	var camara = Camera3D.new()
	camara.projection = Camera3D.PROJECTION_ORTHOGONAL
	camara.size = 2.03
	vista.add_child(camara)
	camara.look_at_from_position(Vector3(0,1.22,4),Vector3(0,0.84,0))
	camara.environment = Environment.new()
	camara.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camara.environment.ambient_light_color = Color("fff8eb")
	camara.environment.ambient_light_energy = 0.83
	var luz = DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-36,-30,0)
	luz.light_energy = 1.24
	vista.add_child(luz)
	_actualizar()

func _retirar():
	if not is_instance_valid(personaje): return
	personaje.hide()
	# Desvincular las mallas antes de soltar el viewport y sus materiales.
	for m in personaje.find_children("*","MeshInstance3D",true,false): m.mesh = null
	personaje.queue_free()
	personaje = null

func _actualizar():
	_retirar()
	personaje = crear(borrador)
	marco.get_child(0).add_child(personaje)
	personaje.rotation.y = giro
	nombre.text = MODELOS[borrador.modelo]
	for k in TONOS:
		for i in TONOS[k].size():
			var b = tonos[k][i]
			var elegido = TONOS[k][i]==borrador[k]
			b.icon = load(ui.ICON_DIR+"checkmark.png") if elegido else null
			b.add_theme_stylebox_override("normal",ui.style(Color(TONOS[k][i]),13,T.ACCENT if elegido else Color("92765c77"),3 if elegido else 1))

func cambiar(paso):
	var claves = MODELOS.keys()
	borrador.modelo = claves[posmod(claves.find(borrador.modelo)+paso,claves.size())]
	_actualizar()

func rotar():
	giro += PI/2

func elegir(k,i):
	if borrador[k]==TONOS[k][i]: return
	borrador[k] = TONOS[k][i]
	_actualizar()

func azar():
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	borrador.modelo = MODELOS.keys()[rng.randi_range(0,MODELOS.size()-1)]
	for k in TONOS: borrador[k] = TONOS[k][rng.randi_range(0,TONOS[k].size()-1)]
	_actualizar()

func _process(dt):
	if not visible or not is_instance_valid(personaje): return
	personaje.rotation.y = lerp_angle(personaje.rotation.y,giro,minf(1,dt*11))
	personaje.animate(dt,"idle")

func cancelar():
	if not visible: return
	hide()
	_retirar()
	marco.hide()
	marco.queue_free()
	ui.game.paused = pausa

func aceptar():
	if not visible: return
	var e = ui.game.entrenador
	e.estilo = borrador.duplicate()
	cancelar()
	ui.game._save()
	if e.activo: e.renovar()
	else: e.entrar()
