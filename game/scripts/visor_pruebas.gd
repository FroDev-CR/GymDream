extends SubViewportContainer

const Content = preload("res://scripts/content.gd")
const Gestos = preload("res://scripts/gestures.gd")
const NOMBRES = {"idle":"En reposo","walk":"Caminar","run":"Correr","treadmill":"Caminadora","bike":"Bicicleta","rower":"Remo","press":"Press de banca","dumbbells":"Mancuernas","escalera":"Subir escaleras","bajar":"Bajar escaleras","look_around":"Mirar alrededor","phone":"Celular","stretch_arms":"Estirar brazos","check_watch":"Ver reloj","hands_on_hips":"Impaciencia","talk":"Conversar","flex":"Flexionar","twist":"Girar el torso","wave":"Saludar","interact":"Interactuar","mop":"Trapear","wipe":"Limpiar","sick":"Mareo"}
var g
var mundo: Node3D
var cam: Camera3D
var sujeto: Node3D
var equipo: Node3D
var escenario: Node3D
var modo = "idle"
var reloj := 0.0
var ritmo := 1.0
var angulo := 0.65

static func opciones() -> Array:
	var ids = ["idle","walk","run","treadmill","bike","rower","press","dumbbells","escalera","bajar"]
	ids.append_array(Content.FUERZA.keys())
	ids.append_array(Gestos.LENGTH.keys())
	return ids

func preparar(juego):
	g = juego
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vista = SubViewport.new()
	vista.own_world_3d = true
	vista.transparent_bg = true
	vista.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	vista.size = Vector2i(size)
	add_child(vista)
	mundo = Node3D.new()
	vista.add_child(mundo)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	mundo.add_child(cam)
	var luz = DirectionalLight3D.new()
	mundo.add_child(luz)
	luz.rotation_degrees = Vector3(-48,-35,0)
	var ambiente = Environment.new()
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color("fff4df")
	ambiente.ambient_light_energy = 0.8
	cam.environment = ambiente

func ver(perfil: Dictionary, accion: String):
	if is_instance_valid(escenario):
		# Retirar las mallas antes de liberar los materiales de las piezas.
		for m in escenario.find_children("*","MeshInstance3D",true,false):
			m.mesh = null
		escenario.free()
	escenario = Node3D.new()
	mundo.add_child(escenario)
	modo = accion
	reloj = 0.0
	equipo = null
	sujeto = g.Visitor.new()
	sujeto.skin_color = Color(perfil.skin)
	sujeto.shirt_color = Color(perfil.shirt)
	sujeto.pants_color = Color(perfil.pants)
	sujeto.apply_look(g.Visitor.look_for(perfil.id))
	escenario.add_child(sujeto)
	if modo in g.Content.MACHINE_KINDS:
		match modo:
			_ when modo in Content.FUERZA: equipo = g.Estaciones.crear(escenario,Vector3.ZERO,modo)
			"bike": equipo = g.Art.bike(escenario,Vector3.ZERO)
			"rower": equipo = g.Art.rower(escenario,Vector3.ZERO)
			"treadmill": equipo = g.Art.treadmill(escenario,Vector3.ZERO)
			"press": equipo = g.StrengthArt.bench_press(escenario,Vector3.ZERO)
			"dumbbells": equipo = g.StrengthArt.dumbbell_station(escenario,Vector3.ZERO)
		var c = {"node":sujeto,"preference":modo,"machine_key":"visor","machine_item":{"kind":modo,"x":4,"y":6,"turns":0}}
		sujeto.position = g._machine_workout(c)-g._item_position(c.machine_item)
		sujeto.rotation.y = g._training_yaw(c)
		if modo not in Content.FUERZA: g.CardioMoves.empezar(equipo,sujeto,g.training_action(modo))
	elif modo in ["escalera","bajar"]:
		equipo = g.Upper.stairs(escenario,Vector3.ZERO)
	elif Gestos.LENGTH.has(modo): sujeto.play_gesture(modo)
	reencuadrar()
	paso(0.001)

func reencuadrar():
	var escalera = modo in ["escalera","bajar"]
	var centro = Vector3.UP*(2.38 if escalera else 0.88)
	cam.size = 5.65 if escalera else (2.92 if equipo else 2.27)
	var giro = angulo+(PI if modo in ["treadmill","bike","rower","dumbbells","jalon","polea","triceps"] else 0.0)
	cam.position = centro+Vector3(4.0*sin(giro),1.55,4.0*cos(giro))
	cam.look_at(centro)

func _process(dt):
	if is_visible_in_tree() and is_instance_valid(sujeto) and ritmo>0: paso(dt*ritmo)

func paso(dt: float):
	reloj += dt
	if modo in ["escalera","bajar"]:
		var sube = modo=="escalera"
		var t = fmod(reloj*2.9,float(g.Upper.STEPS))
		var altura = t if sube else g.Upper.STEPS-t
		sujeto.position = Vector3(0,g.Upper.WALK_Y+g.Upper.RISE*g.Upper.stair_height(altura),g.Upper.STAIR_RUN/2.0-altura*g.Upper.RUN)
		sujeto.rotation.y = PI if sube else 0
		sujeto.climb(dt,t,sube,g.Upper.RISE,g.Upper.RUN)
	elif modo in Content.FUERZA:
		sujeto.animate(dt,"dumbbells")
		g.Estaciones.animar(equipo,modo,fmod(reloj,12.0),12.0,sujeto)
	elif is_instance_valid(equipo):
		var accion = g.training_action(modo)
		sujeto.animate(dt,accion)
		if modo in g.STRENGTH_KINDS:
			var t = fmod(reloj,12.0)
			g.StrengthMoves.pose(sujeto,modo,t,12.0)
			g.StrengthMoves.carry(equipo,sujeto,modo,g.StrengthMoves.holds(modo,t,12.0))
		else: g.CardioMoves.mover(equipo,sujeto,accion)
	elif Gestos.LENGTH.has(modo):
		if sujeto.gesture.is_empty(): sujeto.play_gesture(modo)
		sujeto.animate(dt,"idle")
	else: sujeto.animate(dt,modo)
