extends SceneTree

# Retratos de cerca y posturas en las máquinas, para revisar el arte de las
# personas. Necesita ventana:
#   godot --path game --script res://tools/persona_vistas.gd -- <carpeta> [caras|cuerpos|maquinas|limpieza]
const Visitor = preload("res://scripts/visitor.gd")
const Art = preload("res://scripts/art.gd")
const CardioMoves = preload("res://scripts/cardio_moves.gd")
const GymState = preload("res://scripts/gym_state.gd")
var vista: SubViewport
var camara: Camera3D

func _initialize(): call_deferred("run")

func run():
	var args = OS.get_cmdline_user_args()
	var solo = args[1] if args.size()>1 else ""
	vista = SubViewport.new()
	vista.own_world_3d = true
	vista.msaa_3d = Viewport.MSAA_4X
	vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vista)
	var sol = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48,-32,0)
	sol.light_energy = 1.25
	vista.add_child(sol)
	var entorno = WorldEnvironment.new()
	entorno.environment = Environment.new()
	entorno.environment.background_mode = Environment.BG_COLOR
	entorno.environment.background_color = Color("cfd8c0")
	entorno.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.environment.ambient_light_color = Color("fff0db")
	entorno.environment.ambient_light_energy = 0.7
	vista.add_child(entorno)
	camara = Camera3D.new()
	camara.projection = Camera3D.PROJECTION_ORTHOGONAL
	vista.add_child(camara)
	if solo in ["","caras"]: await _fila(args[0]+"/caras.png",0.42,1.6,0.42)
	if solo in ["","cuerpos"]: await _fila(args[0]+"/cuerpos.png",1.95,0.9,0.95)
	if solo in ["","rostro"]: await _rostro(args[0]+"/rostro.png")
	if solo in ["","maquinas"]:
		for tipo in ["bike","row","run"]: await _maquina(args[0]+"/maq-"+tipo+".png",tipo)
	if solo in ["","limpieza"]: await _limpieza(args[0]+"/limpieza.png")
	quit()

# Quien limpia: camina, descansa, trapea (dos momentos) y pasa el trapo.
func _limpieza(ruta: String):
	var Trapeador = load("res://scripts/trapeador.gd")
	var nodos = []
	for i in 10:
		var gesto = ["","","mop","mop","wipe"][i%5]
		var accion = ["walk","idle","mop","mop","wipe"][i%5]
		var p = Visitor.new()
		p.apply_look({"model":"woman-a" if i<5 else "casual"})
		p.shirt_color = Color("6fa8c9")
		var grupo = Node3D.new()
		vista.add_child(grupo)
		grupo.add_child(p)
		var t = Trapeador.new()
		p.add_child(t)
		if gesto!="": p.play_gesture(gesto)
		for k in [60,60,38,74,70][i%5]:
			p.animate(0.033,"walk" if accion=="walk" else "idle")
			t.sostener(p,accion,p.gesture_time,0.033)
		grupo.transform = Transform3D(Basis(Vector3.RIGHT,0.35)*Basis(Vector3.UP,-0.7 if i<5 else 0.75),Vector3((i%5-2)*1.2,-1.85 if i>4 else 0.1,0))
		nodos.append(grupo)
	vista.size = Vector2i(1800,1180)
	camara.size = 4.0
	camara.look_at_from_position(Vector3(0,0,8),Vector3.ZERO)
	await foto(ruta)
	for n in nodos: n.free()

# Cuatro momentos del ejercicio, de lado, y dos desde la cámara del juego.
func _maquina(ruta: String, tipo: String):
	var nodos = []
	for i in 6:
		var grupo = Node3D.new()
		vista.add_child(grupo)
		nodos.append(grupo)
		# El lienzo es de 3 × 2: los de abajo son los de la cámara del juego.
		var maquina = Art.bike(grupo,Vector3.ZERO,i%4) if tipo=="bike" else (Art.rower(grupo,Vector3.ZERO) if tipo=="row" else Art.treadmill(grupo,Vector3.ZERO))
		var p = Visitor.new()
		p.apply_look({"model":["casual","woman-a","hoodie","beach","woman-a","punk"][i],"hair_color":Color(Visitor.HAIR_COLORS[i%5]),"build":[1.0,0.96,1.04,1.0,1.02,0.98][i]})
		p.shirt_color = Color("388c86")
		grupo.add_child(p)
		p.rotation.y = PI
		p.position = _puesto(p,tipo)
		p.phase = i*0.21 if tipo=="bike" else i*0.5
		for k in 14: p.animate(0.021,tipo)
		if CardioMoves.sentado(tipo): CardioMoves.mover(maquina,p,tipo)
		var giro = Basis(Vector3.UP,-PI/2) if i<3 else Basis(Vector3.RIGHT,0.6)*Basis(Vector3.UP,[2.35,-2.35,0.8][i-3])
		grupo.transform = Transform3D(giro,Vector3((i%3-1)*2.05,-0.95 if i>2 else 1.05,0)+Vector3(0,-0.75,0))
	vista.size = Vector2i(1800,1180)
	camara.size = 4.0
	camara.look_at_from_position(Vector3(0,0,8),Vector3.ZERO)
	await foto(ruta)
	for n in nodos: n.free()
	if CardioMoves.sentado(tipo): await _manos(ruta.replace("maq-","manos-"),tipo)

# Las manos en los agarres, muy de cerca: de arriba, de lado y de frente.
func _manos(ruta: String, tipo: String):
	var grupo = Node3D.new()
	vista.add_child(grupo)
	var maquina = Art.bike(grupo,Vector3.ZERO,0) if tipo=="bike" else Art.rower(grupo,Vector3.ZERO)
	var p = Visitor.new()
	p.apply_look({"model":"casual"})
	grupo.add_child(p)
	p.rotation.y = PI
	p.position = _puesto(p,tipo)
	for k in 40: p.animate(0.021,tipo)
	CardioMoves.mover(maquina,p,tipo)
	var mano = p.palm("L")
	vista.size = Vector2i(900,700)
	camara.size = 0.42
	var hoja: Image
	var i = 0
	for desde in [Vector3(0.01,1,0.02),Vector3(-1,0.1,0),Vector3(-0.3,0.4,-1)]:
		camara.look_at_from_position(mano+desde*2.0,mano)
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		var toma = vista.get_texture().get_image()
		if hoja==null: hoja = Image.create(900*3,700,false,toma.get_format())
		hoja.blit_rect(toma,Rect2i(0,0,900,700),Vector2i(i*900,0))
		i += 1
	hoja.save_png(ruta)
	grupo.free()

func _puesto(p: Node3D, tipo: String) -> Vector3:
	if tipo=="run": return GymState.TREADMILL_RUNNER-Vector3(0,0.09,0)
	return CardioMoves.puesto(p,tipo)

# De frente y de tres cuartos, a la altura de los ojos.
func _rostro(ruta: String):
	var gente = [["casual","f0c6a4"],["hoodie","8f5f43"],["punk","dda982"],["woman-a","c68863"]]
	var nodos = []
	for i in 8:
		var p = Visitor.new()
		p.apply_look({"model":gente[i%4][0],"hair_color":Color(Visitor.HAIR_COLORS[(i%4+1)%5])})
		p.skin_color = Color(gente[i%4][1])
		vista.add_child(p)
		p.position.x = (i%4-1.5)*0.32
		p.position.y = -0.42 if i>3 else 0.0
		p.rotation.y = 0.6 if i>3 else 0.0
		p.animate(0.1,"idle")
		nodos.append(p)
	vista.size = Vector2i(1800,1200)
	camara.size = 0.84
	camara.look_at_from_position(Vector3(0,1.40,5),Vector3(0,1.40,0))
	await foto(ruta)
	for p in nodos: p.free()

func _fila(ruta: String, alto: float, y: float, paso: float):
	var gente = [["casual","f0c6a4"],["beach","bc8767"],["hoodie","8f5f43"],["punk","dda982"],["woman-a","c68863"],["woman-a","6f4630"]]
	var nodos = []
	for i in gente.size():
		var p = Visitor.new()
		p.apply_look({"model":gente[i][0],"hair_color":Color(Visitor.HAIR_COLORS[i%5])})
		p.skin_color = Color(gente[i][1])
		p.shirt_color = Color(["388c86","d4a24c","8fa98a","d78067","6fa8c9","c9a1c4"][i])
		vista.add_child(p)
		p.position.x = (i-2.5)*paso
		p.rotation.y = 0.45
		for k in 5: p.animate(0.1,"idle")
		nodos.append(p)
	vista.size = Vector2i(1800,int(1800*alto/(paso*6)))
	camara.size = alto
	camara.look_at_from_position(Vector3(0,y+1.0,5),Vector3(0,y,0))
	await foto(ruta)
	for p in nodos: p.free()

func foto(ruta: String):
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	vista.get_texture().get_image().save_png(ruta)
