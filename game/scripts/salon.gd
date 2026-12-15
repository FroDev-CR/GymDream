extends RefCounted

# Las inscripciones a clases son entradas de invitados, independientes de la
# agenda de los socios. El día reservado permanece aunque termine la clase.
const Retrato = preload("res://scripts/retrato.gd")
const PRECIO = 2400
const DURACION = 6.0
const ENTRADA = 5
const CLASES = ["Zumba","Pilates"]
var comprado := false
var dia := -1
var clase := ""
var fin := 0.0
var cupos := 0
var liquidada := false
var sala: Node3D
var grupo := []
var obstaculos := []
var tiempo := 0.0

func guardar() -> Dictionary:
	return {"comprado":comprado,"dia":dia,"clase":clase,"fin":fin,"cupos":cupos,"liquidada":liquidada}

func leer(g,d):
	ocultar()
	comprado = g.has_upper_floor and d is Dictionary and d.get("comprado")==true
	dia = -1
	clase = ""
	fin = 0
	cupos = 0
	liquidada = false
	if not comprado or d.get("clase") not in CLASES: return
	for k in ["dia","fin","cupos"]:
		if typeof(d.get(k)) not in [TYPE_INT,TYPE_FLOAT]: return
	if int(d.dia)!=g.sim.today() or d.fin<DURACION or d.fin>g.sim.DAY_LENGTH: return
	dia = int(d.dia)
	clase = d.clase
	fin = d.fin
	cupos = clampi(int(d.cupos),1,capacidad(g))
	liquidada = d.get("liquidada",true)==true

func en_curso() -> bool:
	return clase!="" and not liquidada

func columnas(g) -> int:
	return 4 if g.expansion_stage>0 else 3

func filas(g) -> int:
	return 3 if g.etapas_fondo>0 else 2

func capacidad(g) -> int:
	return columnas(g)*filas(g)

func demanda(g) -> int:
	var interes = clampf((g.sim.reputation+g.sim.fame*0.6)/150.0,0,1)
	return 2+roundi((capacidad(g)-2)*interes)

func distancia(g) -> Vector2:
	return Vector2(minf(3.25,(g.grid_size().x*0.5-1.52)/columnas(g)),minf(2.8,(g.grid_size().y*0.5-2.24)/filas(g)))

func disponible(g) -> bool:
	return comprado and g.has_stairs() and g.active_floor==2 and not en_curso() and dia!=g.sim.today() and g.sim.day_clock+DURACION<=g.sim.DAY_LENGTH

func iniciar(g,tipo: String):
	if tipo not in CLASES or not disponible(g): return
	dia = g.sim.today()
	fin = g.sim.day_clock+DURACION
	clase = tipo
	cupos = demanda(g)
	liquidada = false
	tiempo = 0
	_alumnos(g)
	g.gym_audio.cue("entrada")
	g.ui.refresh()
	g._save()

func avanzar(g) -> bool:
	if not en_curso() or (g.sim.today()==dia and g.sim.day_clock<fin): return false
	liquidada = true
	g.coins += ENTRADA*cupos
	_despejar()
	g.gym_audio.cue("fanfare")
	g.ui.toast("%s · %d entradas · +%d monedas"%[clase,cupos,cupos*ENTRADA])
	return true

func ocultar():
	if is_instance_valid(sala):
		sala.hide()
		sala.queue_free()
	sala = null
	grupo.clear()
	obstaculos.clear()

func _despejar():
	while grupo.size()>1:
		var alumno = grupo.pop_back()
		alumno.hide()
		alumno.queue_free()

func _sitio(g,i: int) -> Vector3:
	var paso = distancia(g)
	var x = (i%columnas(g)-(columnas(g)-1)*0.5)*paso.x
	var z = 1.0+(floorf(i/float(columnas(g)))-(filas(g)-1)*0.5)*paso.y
	return Vector3(x,0.077,z)

func mostrar(g):
	ocultar()
	var pared = g.wall_material.duplicate()
	pared.albedo_color = Color("f3e1c8")
	sala = g.Upper.build(g,g.grid_size().x,g.floor_materials[0],pared,null,Rect2(),Vector2.ZERO,g.metros_fondo())
	sala.name = "SalonEventos"
	sala.position.y = g.Upper.HEIGHT*2
	var centro = g.centro_local()
	var corcho = g.Art.Acabados.madera(Color("bf805a"))
	var tarima = centro+Vector3(0,0.117,_sitio(g,0).z-distancia(g).y)
	g.Art.box(sala,tarima,Vector3(3.68,0.14,1.64),corcho,0.035).name = "Tarima"
	g.Art.box(sala,tarima+Vector3(0,0,0.819),Vector3(3.55,0.047,0.009),g.Art.material(Color("f0c36f")),0.002)
	for signo in [-1,1]:
		_planta(g,tarima+Vector3(2.61*signo,-0.066,0))
	var colores = ["257773","c76151","35607b"]
	if g.etapas_fondo>=3:
		for lado in [-1,1]:
			var banco = centro+Vector3(lado*1.35,0.05,-g.grid_size().y*0.25+0.54)
			obstaculos.append(Rect2(banco.x-0.8,banco.z-0.26,1.6,0.52))
			g.Room._outdoor_bench(sala,banco,corcho)
			_planta(g,banco+Vector3(lado*1.4,0,0))
	if g.expansion_stage>=3:
		for lado in [-1,1]:
			var borde = centro+Vector3(lado*(g.grid_size().x*0.25-0.66),0.05,0)
			var espera = Node3D.new()
			sala.add_child(espera)
			espera.position = borde
			espera.rotation.y = -lado*PI/2
			obstaculos.append(Rect2(borde.x-0.26,borde.z-0.8,0.52,1.6))
			g.Room._outdoor_bench(espera,Vector3.ZERO,corcho)
			for extremo in [-1,1]: _planta(g,borde+Vector3(0,0,extremo*1.85))
	for i in capacidad(g):
		var base = centro+_sitio(g,i)-Vector3.UP*0.016
		var mat = g.Art.Acabados.superficie(g.Art.Acabados.SARGA,Color(colores[i%3]),Vector3.ONE*2)
		g.Art.box(sala,base,Vector3(0.91,0.03,1.63),mat,0.01)
		for signo in [-1,1]:
			g.Art.box(sala,base+Vector3(0,0.016,0.72*signo),Vector3(0.8,0.002,0.022),g.Art.material(Color("efe1c3")),0.0)
	var guia = Retrato.recepcion(g.Recepcionistas.EQUIPO.iris,Color("e19a35"))
	sala.add_child(guia)
	guia.position = tarima+Vector3.UP*0.071
	grupo.append(guia)
	if en_curso(): _alumnos(g)
	animar(0)

func _alumnos(g):
	if not is_instance_valid(sala): return
	for i in cupos:
		var alumno = Retrato.cliente(g.Content.PEOPLE[(dia+i)%g.Content.PEOPLE.size()])
		sala.add_child(alumno)
		var orden = [1,2,0,3] if columnas(g)==4 else [1,0,2]
		var puesto = i-i%columnas(g)+orden[i%columnas(g)]
		alumno.position = g.centro_local()+_sitio(g,puesto)
		alumno.rotation.y = PI
		grupo.append(alumno)

func animar(dt: float):
	tiempo += dt
	for i in grupo.size():
		var persona = grupo[i]
		persona.animate(dt,"idle")
		if not en_curso() or persona.skeleton==null: continue
		var ritmo = clase=="Zumba"
		var fase = (tiempo-0.032*i)*TAU*(0.93 if ritmo else 0.19)
		var paso = sin(fase)*(1.0 if i==0 else -1.0)
		persona._turn("Torso",paso*(0.33 if ritmo else 0.52))
		for lado in ["L","R"]:
			var signo = 1 if lado=="L" else -1
			if ritmo:
				var impulso = paso*signo
				persona._swing(lado,maxf(0,impulso)*0.62)
				persona._reach_arm(lado,Vector3(signo*(0.48+0.12*cos(fase)),0.44-0.48*impulso,0.32))
			else:
				var arco = 1.26*cos(fase)
				persona._reach_arm(lado,Vector3(signo*(0.19+0.56*cos(arco)),0.44+0.56*sin(arco),0.09))

func _planta(g, lugar: Vector3):
	g.Art.plant(sala,lugar)
	obstaculos.append(Rect2(lugar.x-0.31,lugar.z-0.31,0.62,0.62))
