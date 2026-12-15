extends RefCounted

# Retrato de una persona del juego (recepción, limpieza, influencers) para
# tarjetas y ventanas: su modelo real, encuadrado de la cintura para arriba.
# Se arma la primera vez que se ve y, ya dibujado, deja de gastar cuadros.

const Visitor = preload("res://scripts/visitor.gd")
const CUADROS = 3

# `persona` es un Callable que crea el Visitor (todavía fuera de la escena).
static func pintar(lienzo: Control, persona: Callable, gesto: String = ""):
	lienzo.draw.connect(func(): _armar.call_deferred(lienzo,persona,gesto),CONNECT_ONE_SHOT)
	lienzo.queue_redraw()

static func recepcion(datos: Dictionary, uniforme: Color = Color("518f80")) -> Node3D:
	var node = Visitor.new()
	if datos.has("aspecto"):
		node.apply_look(datos.aspecto)
		node.skin_color = Color(str(datos.aspecto.piel))
	node.shirt_color = uniforme
	node.pants_color = Color("4d5751")
	return node

static func cliente(perfil: Dictionary) -> Node3D:
	var node = Visitor.new()
	node.apply_look(Visitor.look_for(str(perfil.id)))
	node.skin_color = Color(str(perfil.skin))
	node.shirt_color = Color(str(perfil.shirt))
	node.pants_color = Color(str(perfil.pants))
	return node

static func _armar(lienzo: Control, persona: Callable, gesto: String):
	if not is_instance_valid(lienzo) or not lienzo.is_inside_tree(): return
	var marco = SubViewportContainer.new()
	marco.size = lienzo.size
	marco.stretch = true
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lienzo.add_child(marco)
	var vista = SubViewport.new()
	vista.transparent_bg = true
	vista.own_world_3d = true
	vista.msaa_3d = Viewport.MSAA_4X
	vista.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	marco.add_child(vista)
	var node: Node3D = persona.call()
	vista.add_child(node)
	node.rotation.y = -0.28
	if not gesto.is_empty():
		node.play_gesture(gesto,4.0)
		for i in 12: node.animate(0.1,"idle")
	var camara = Camera3D.new()
	camara.projection = Camera3D.PROJECTION_ORTHOGONAL
	camara.size = 0.92
	vista.add_child(camara)
	camara.look_at_from_position(Vector3(0,1.5,3),Vector3(0,1.38,0))
	var luz = DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-38,-28,0)
	luz.light_energy = 1.4
	vista.add_child(luz)
	var entorno = WorldEnvironment.new()
	entorno.environment = Environment.new()
	entorno.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.environment.ambient_light_color = Color("fff0db")
	entorno.environment.ambient_light_energy = 0.75
	vista.add_child(entorno)
	_congelar(marco,vista)

static func _congelar(marco: Control, vista: SubViewport):
	var estado = {"cuadros":0}
	estado.mirar = func():
		if not is_instance_valid(vista):
			RenderingServer.frame_post_draw.disconnect(estado.mirar)
			return
		if not marco.is_visible_in_tree(): return
		estado.cuadros += 1
		if estado.cuadros<CUADROS: return
		vista.render_target_update_mode = SubViewport.UPDATE_DISABLED
		RenderingServer.frame_post_draw.disconnect(estado.mirar)
	RenderingServer.frame_post_draw.connect(estado.mirar)
