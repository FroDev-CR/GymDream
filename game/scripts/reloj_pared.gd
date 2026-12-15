extends RefCounted

# El reloj del club: cuelga de cualquier pared, a la altura que se quiera, y
# se mueve como los demás objetos (arrastrándolo, o con Mover y un toque).
# `lado` es la pared, `a` la posición a lo largo de ella y `y` la altura.

const Room = preload("res://scripts/room.gd")
const MITAD = Vector2(0.69,0.37)
const ALTURA = Vector2(1.0,2.1)
const FRENTE = 0.01
# Medio espejo mural más medio reloj.
const ESPEJO = 1.44
const PUERTA = Vector2(-1.01,1.68)
# Puntos fijos de las partidas guardadas antes de poder moverlo libremente.
const SITIOS_VIEJOS = [
	["Norte",1.35],["Norte",3.1],["Oeste",-1.65],["Oeste",2.16],
	["Sur",-2.65],["Sur",2.85],["Este",-1.65],["Este",1.65]]
const ALTURA_VIEJA = 1.77
const GIROS = {"Norte":0.0,"Sur":PI,"Oeste":PI/2,"Este":-PI/2}

var game
var lado = "Norte"
var a = 1.35
var y = ALTURA_VIEJA
var elegido = false
var moviendo = false
# Con el botón apretado (true) o siguiendo al puntero hasta el próximo toque.
var arrastrando = false
var valido = true
var antes = []
var desfase = Vector2.ZERO
var tabique := {}
var tinte: StandardMaterial3D

func _init(escena): game = escena

func reiniciar():
	_soltar()
	_poner("Norte",1.35,ALTURA_VIEJA)

func soporte() -> Node3D:
	return game.wall_clock.get_parent()

# --- Paredes ---

func _ancho_extra() -> float:
	return (game.grid_size().x-game.BASE_GRID.x)*0.5

# Desde dónde hasta dónde cabe el reloj en una pared.
func limites(pared: String) -> Vector2:
	if pared in ["Norte","Sur"]: return Vector2(-4.0+MITAD.x,4.0+_ancho_extra()-MITAD.x)
	return Vector2(-3.0-game.metros_fondo()+MITAD.x,3.0-MITAD.x)

func punto(pared: String, largo: float, altura: float) -> Vector3:
	match pared:
		"Norte": return Vector3(largo,altura,-3.0-game.metros_fondo()+FRENTE)
		"Sur": return Vector3(largo,altura,3.0-FRENTE)
		"Oeste": return Vector3(-4.0+FRENTE,altura,largo)
		_: return Vector3(4.0-FRENTE+_ancho_extra(),altura,largo)

func _ajustar(pared: String, largo: float, altura: float) -> Array:
	var fin = limites(pared)
	return [pared,clampf(largo,fin.x,fin.y),clampf(altura,ALTURA.x,ALTURA.y)]

# Libre de la ventana, la puerta, el rótulo y los espejos murales.
func libre(pared: String, largo: float, altura: float) -> bool:
	var sitio = Rect2(Vector2(largo,altura)-MITAD,MITAD*2.0)
	if pared=="Norte" and sitio.intersects(Room.WINDOW.grow(0.07)): return false
	if pared=="Sur" and sitio.position.x<PUERTA.y and sitio.end.x>PUERTA.x: return false
	if not game.retirados.has("letrero") and pared=="Oeste" and sitio.intersects(Rect2(-0.21,1.67,1.62,0.42)): return false
	for pieza in game.decorations:
		if pieza.get("fila",-2)!=-1 or int(pieza.get("level",0))!=0: continue
		if game.Murales.LADOS[pieza.turns]==pared and sitio.intersects(game.Murales.rect(pieza).grow(0.015)): return false
	return true

func _topa(pared: String, largo: float, centro: Vector3, giros: int) -> bool:
	return (giros==3 and pared=="Norte" and absf(centro.x-largo)<ESPEJO) or (giros==0 and pared=="Oeste" and absf(centro.z-largo)<ESPEJO)

# Si un espejo mural colocado ahí taparía el reloj.
func choca(centro: Vector3, giros: int) -> bool:
	return _topa(lado,a,centro,giros)

func a_la_vista(pared: String) -> bool:
	return game.view_home.dot(Room.NORMALES[pared])<0

func _poner(pared: String, largo: float, altura: float):
	lado = pared
	a = largo
	y = altura
	aplicar()

func aplicar():
	if not is_instance_valid(game.wall_clock): return
	var nodo = soporte()
	nodo.position = punto(lado,a,y)
	nodo.rotation.y = GIROS[lado]
	nodo.visible = not game.retirados.has("reloj") and game.active_floor==0 and a_la_vista(lado)

# Lo cuelga en un punto exacto; false si no cabe.
func colocar(pared: String, largo: float, altura: float) -> bool:
	var sitio = _ajustar(pared,largo,altura)
	if not libre(sitio[0],sitio[1],sitio[2]): return false
	_poner(sitio[0],sitio[1],sitio[2])
	return true

# --- Moverlo ---

func elegir():
	elegido = true

# `desde` es el punto de la pantalla donde se agarró.
func empezar(desde: Vector2, con_arrastre: bool):
	elegido = true
	moviendo = true
	arrastrando = con_arrastre
	antes = [lado,a,y]
	desfase = game.camera.unproject_position(soporte().global_position)-desde if con_arrastre else Vector2.ZERO
	_pintar()

# Va a la pared visible que queda más cerca del puntero.
func seguir(pantalla: Vector2):
	var meta = pantalla+desfase
	tabique = game.Murales.apuntar(game,meta,"reloj")
	if tabique.get("fila",-1)>=0:
		game.Murales.orientar(game,soporte(),tabique)
		valido = game.Murales.libre(game,tabique,-1,"reloj")
		_pintar()
		game.ui.refresh()
		return
	var origen = game.camera.project_ray_origin(meta)
	var rumbo = game.camera.project_ray_normal(meta)
	var cerca = INF
	var mejor = []
	for pared in Room.NORMALES:
		if not a_la_vista(pared): continue
		var normal: Vector3 = Room.NORMALES[pared]
		var toque = Plane(normal,punto(pared,0.0,0.0)).intersects_ray(origen,rumbo)
		if toque==null: continue
		var sitio = _ajustar(pared,toque.x if pared in ["Norte","Sur"] else toque.z,toque.y)
		var lejos = game.camera.unproject_position(punto(sitio[0],sitio[1],sitio[2])).distance_to(meta)
		if lejos<cerca:
			cerca = lejos
			mejor = sitio
	if mejor.is_empty(): return
	_poner(mejor[0],mejor[1],mejor[2])
	var cabe = libre(lado,a,y)
	if cabe==valido: return
	valido = cabe
	_pintar()
	game.ui.refresh()

# Lo deja donde está; si ahí no cabe, sigue en la mano o vuelve a su lugar.
func terminar():
	if tabique.get("fila",-1)>=0:
		if valido:
			var p = tabique
			_soltar()
			elegido = false
			game.instalar_reloj(p)
		elif arrastrando: cancelar()
		else: game.ui.toast("Buscá un tramo de pared libre.")
		game.ui.refresh()
		return
	if libre(lado,a,y):
		_soltar()
		game._save()
		game.gym_audio.cue("madera")
		game.ui.toast("Reloj movido.")
	elif arrastrando:
		game.gym_audio.cue("bloqueado")
		cancelar()
		game.ui.toast("Ahí no cabe el reloj: volvió a su lugar.")
	else:
		game.gym_audio.cue("bloqueado")
		game.ui.toast("Ahí no cabe el reloj.")
	game.ui.refresh()

func cancelar():
	if moviendo: _poner(antes[0],antes[1],antes[2])
	_soltar()

func _soltar():
	tabique = {}
	moviendo = false
	arrastrando = false
	valido = true
	_pintar()

func _pintar():
	if not is_instance_valid(game.wall_clock): return
	if tinte==null:
		tinte = StandardMaterial3D.new()
		tinte.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tinte.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tinte.albedo_color = Color(0.56,0.82,0.6,0.28) if valido else Color(0.86,0.32,0.26,0.5)
	for malla in soporte().find_children("*","MeshInstance3D",true,false): malla.material_overlay = tinte if moviendo else null

# --- Guardado ---

func guardar() -> Dictionary:
	var sitio = antes if moviendo else [lado,a,y]
	return {"lado":sitio[0],"a":sitio[1],"y":sitio[2]}

func leer(data: Dictionary):
	_soltar()
	var guardado = data.get("reloj")
	if guardado is Dictionary and Room.NORMALES.has(str(guardado.get("lado",""))):
		var largo = guardado.get("a")
		var altura = guardado.get("y")
		if (largo is float or largo is int) and (altura is float or altura is int) and is_finite(largo) and is_finite(altura) and colocar(str(guardado.lado),float(largo),float(altura)): return
	var viejo = data.get("reloj_sitio",0)
	var primero = clampi(int(viejo),0,SITIOS_VIEJOS.size()-1) if viejo is float or viejo is int else 0
	for i in SITIOS_VIEJOS.size():
		var sitio = SITIOS_VIEJOS[(primero+i)%SITIOS_VIEJOS.size()]
		if colocar(sitio[0],sitio[1],ALTURA_VIEJA): return
	_poner("Norte",1.35,ALTURA_VIEJA)
