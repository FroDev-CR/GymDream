extends RefCounted

# Personal y limpieza (docs/plan-v2.md, 5.4): reglas, escena, mareos y
# comienzo de una partida. Lo corre smoke.gd, dueño de check().

const Limpieza = preload("res://scripts/limpieza.gd")
const Simulation = preload("res://scripts/simulation.gd")
const Content = preload("res://scripts/content.gd")
const FRAME = 1.0/20.0

func run(t, game):
	_reglas(t)
	_contratos(t)
	_guardado(t)
	_pesa_en_el_club(t)
	_escena(t,game)
	_equipo(t,game)
	_mareo(t,game)
	game.reset_demo()

func _sucio(n: int) -> Limpieza:
	var l = Limpieza.new()
	for i in n: l.agregar("charco",1.0,{"x":0.0,"y":0.0,"z":0.0,"nivel":0})
	return l

func _reglas(t):
	var l = Limpieza.new()
	t.check(l.nivel()==100 and l.palabra()=="Impecable" and l.puntos_visita()==0.0,"Un club limpio está en 100 y no molesta a nadie")
	l.agregar("vomito",1.0,{})
	l.agregar("charco",1.0,{})
	t.check(l.nivel()==75 and l.puntos_visita()<0.0,"Cada mancha baja la limpieza según lo fea que es")
	t.check(l.secar(3.1) and l.manchas.size()==1 and l.manchas[0].tipo=="vomito","El agua se seca sola en dos días; el vómito no")
	var apariciones = 0
	var por_dia = {}
	var sim = Limpieza.new()
	for dia in 60:
		for tramo in 12:
			var tipo = sim.toca_mancha(7,dia+(tramo+0.5)/12.0,3,true)
			if tipo.is_empty(): continue
			apariciones += 1
			por_dia[dia] = int(por_dia.get(dia,0))+1
	t.check(apariciones>60 and apariciones<360 and por_dia.size()>40,"Con tres personas adentro aparecen varias manchas por día, a horas sueltas: %d en 60 días" % apariciones)
	var lleno = _sucio(Limpieza.MAX_MANCHAS)
	lleno.ultimo_tramo = 0
	var agrego = false
	for tramo in range(1,200): agrego = agrego or not lleno.toca_mancha(3,tramo/12.0,10,true).is_empty()
	t.check(not agrego,"Nunca se acumulan más de doce manchas")
	var mareos = []
	var m = Limpieza.new()
	for dia in 200:
		for id in ["ana","leo","sofia","mateo"]:
			if m.toca_vomito(11,dia+0.5,id):
				m.ultimo_vomito = dia+0.5
				mareos.append(dia)
	var separados = true
	for i in range(1,mareos.size()): separados = separados and mareos[i]-mareos[i-1]>=4
	t.check(mareos.size()>3 and mareos.size()<40 and separados,"Un mareo es raro y nunca se repite antes de cuatro días: %d en 200 días" % mareos.size())

func _contratos(t):
	var l = Limpieza.new()
	var jornada_mas_cara = true
	for entry in Limpieza.SERVICIOS:
		if not entry.mensual: jornada_mas_cara = jornada_mas_cara and entry.precio>760/28.0
	t.check(jornada_mas_cara,"Una limpieza de un día sale más cara por día que cualquier servicio mensual")
	t.check(l.bloqueo("nelly",1.0,100).contains("monedas") and l.contratar("nelly",1.0)==220 and l.bloqueo("nelly",1.0,9999).contains("contratado"),"El servicio mensual se paga al contratarlo, una sola vez")
	t.check(l.precio("alma",15.0)==760-110,"Al cambiar de servicio se descuentan los días ya pagados")
	t.check(l.contratar("rapida",2.0)==35 and l.activos()==["nelly","rapida"] and l.bloqueo("profunda",2.0,999).contains("en marcha"),"Una limpieza de un día se suma al servicio mensual")
	var corte = l.vencer(3.1,1000)
	t.check(corte.terminados[0].id=="rapida" and corte.cobro==0 and l.activos()==["nelly"],"La limpieza de un día termina al día siguiente")
	corte = l.vencer(29.1,1000)
	t.check(corte.cobro==220 and corte.renovado=="nelly" and float(l.mensual.hasta)==57.0,"El mes se renueva solo si alcanza")
	corte = l.vencer(57.1,10)
	t.check(corte.cobro==0 and corte.terminados[0].sin_pago and l.mensual.is_empty(),"Sin monedas el servicio se va en vez de dejar deuda")
	l.contratar("bruno",60.0)
	l.mensual.renovar = false
	corte = l.vencer(88.1,5000)
	t.check(corte.cobro==0 and not corte.terminados[0].sin_pago and l.mensual.is_empty(),"Con «No renovar» termina al completar el mes")

func _guardado(t):
	var sim = Simulation.new()
	sim.coins = 2000
	sim.contratar_limpieza("bruno")
	sim.limpieza.agregar("charco",sim.ahora(),{"x":1.0,"y":0.1,"z":0.5,"nivel":0})
	var copia = Simulation.new()
	copia.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	t.check(copia.coins==1580 and copia.limpieza.mensual.id=="bruno" and copia.limpieza.manchas.size()==1 and copia.limpieza.nivel()==93,"Las manchas y el contrato sobreviven al guardado")
	var vieja = sim.to_dict()
	vieja.erase("cleaning")
	copia.from_dict(JSON.parse_string(JSON.stringify(vieja)))
	t.check(copia.limpieza.nivel()==100 and copia.limpieza.activos().is_empty(),"Una partida anterior empieza limpia y sin servicio")
	var rota = Limpieza.new()
	rota.from_dict({"stains":[{"tipo":"lava"},7,{"tipo":"pared"}],"monthly":{"id":"rapida"},"daily":"x"},3.0)
	t.check(rota.manchas.is_empty() and rota.activos().is_empty(),"Datos dañados no rompen la limpieza")

func _pesa_en_el_club(t):
	var sim = Simulation.new()
	var c = {"id":"sofia","profile":Content.person("sofia"),"mood":70,"waited":0.0,"preference":"bike","machine_item":{},"amenity_used":true}
	var limpio = sim.score_visit(c,true).score
	for i in 5: sim.limpieza.agregar("vomito",sim.ahora(),{})
	var sucio = sim.score_visit(c,true).score
	t.check(sucio<=limpio-10,"Un club sucio baja la calificación de cada visita: %d a %d" % [limpio,sucio])
	t.check(sim.limpieza.fama_del_dia()<-1.0 and Limpieza.new().fama_del_dia()==0.0,"Cerrar el día con el club sucio cuesta fama")
	var sucia = Simulation.new()
	var limpia = Simulation.new()
	for s in [sucia,limpia]: s.fame = 40.0
	for i in 5: sucia.limpieza.agregar("vomito",sucia.ahora(),{})
	for s in [sucia,limpia]: s.advance_calendar(Simulation.DAY_LENGTH-s.day_clock+0.01,func(_id): return true)
	t.check(sucia.fame<limpia.fame,"La fama baja más rápido en el club sucio")

func _escena(t, game):
	game.reset_demo()
	var bien = true
	for tipo in ["charco","pared","maquina","charco","pared"]: bien = game.ensuciar(tipo) and bien
	game.suciedad.sincronizar()
	game.ui.refresh()
	t.check(bien and game.suciedad.nodos.size()==5 and game.ui.happiness.clean==game.sim.limpieza.nivel() and game.ui.happiness.clean<100,"Cada mancha se ve en la escena y en el indicador")
	var libres = true
	for m in game.sim.limpieza.manchas:
		if m.tipo=="charco": libres = libres and not game.astar.is_point_solid(game._cell(Vector3(m.x,0,m.z)))
	t.check(libres,"Los charcos salen en piso libre")
	var maquina = game.sim.limpieza.manchas.filter(func(m): return m.tipo=="maquina")[0]
	t.check(game.suciedad.sucia(int(maquina.item)),"La máquina sucia queda marcada y es menos cómoda")
	game.sim.limpieza.manchas.clear()
	game.suciedad.sincronizar()
	t.check(game.suciedad.nodos.is_empty() and not game.suciedad.sucia(int(maquina.item)),"Al limpiarla se quita la mugre")

func _equipo(t, game):
	game.reset_demo()
	game.coins = 2000
	for tipo in ["charco","pared","maquina","charco"]: game.ensuciar(tipo)
	t.check(game.contratar_limpieza("alma").ok and game.coins==1240,"Contratar a Alma cobra su mes")
	var gesto = {}
	var pisa = false
	for i in int(240.0/FRAME):
		game.actualizar_limpieza(FRAME)
		var alma = game.limpiadores.alma
		gesto[alma.c.node.gesture] = true
		if alma.fase in ["ir","ronda_ir"]: pisa = pisa or game.astar.is_point_solid(game._cell(alma.c.node.position))
		if game.sim.limpieza.manchas.is_empty(): break
	t.check(game.sim.limpieza.manchas.is_empty() and gesto.has("mop") and gesto.has("wipe"),"Alma recorre el club y deja todo limpio, con trapeador y con trapo")
	t.check(not pisa,"Camina por los pasillos, sin atravesar las máquinas")
	var gastos = game.gastos_mensuales()
	t.check(gastos.any(func(g): return g.monto==760) and gastos.any(func(g): return g.monto==224),"Los gastos del mes suman recepción y limpieza")
	game.sim.limpieza.mensual = {}
	for i in int(60.0/FRAME): game.actualizar_limpieza(FRAME)
	t.check(game.limpiadores.is_empty(),"Al terminar el contrato se va por la puerta")
	game.contratar_limpieza("profunda")
	game.actualizar_limpieza(FRAME)
	game.reset_demo()
	t.check(game.limpiadores.is_empty() and game.sim.limpieza.nivel()==100,"Empezar de nuevo no deja manchas ni personal de limpieza")

func _mareo(t, game):
	game.reset_demo()
	var c = game._client("diego")
	game._begin_client(c,{"id":"diego","at":0.0,"machine":"treadmill","amenity":"drink","routine":2})
	c.node.position = Vector3(1.25,0.06,1.25)
	game.marear(c)
	t.check(c.stage=="mareo" and c.node.gesture=="sick" and game.sim.limpieza.manchas.is_empty(),"El mareo empieza con la persona doblada")
	for i in int(1.2/FRAME): game._update_client(c,FRAME)
	t.check(game.sim.limpieza.manchas.size()==1 and game.sim.limpieza.manchas[0].tipo=="vomito","Y deja el vómito en el piso")
	for i in int(3.0/FRAME): game._update_client(c,FRAME)
	t.check(c.stage=="leaving" and game.rating.contains("vomitando"),"Después se va y lo cuenta en su opinión: "+game.rating)
	t.check(not game.sim.limpieza.toca_vomito(game.sim.seed,game.sim.ahora(),"sofia"),"Nadie más se marea enseguida")
