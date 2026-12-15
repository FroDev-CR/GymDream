extends SceneTree

# Banco de pruebas sin render. Día, agenda, planes, desgaste, opiniones, cobros,
# ventas y personal reales. Estimaciones de recorrido, ocupación y limpieza.
const Club = preload("res://scripts/gym_build.gd")
const C = preload("res://scripts/content.gd")
const SEMILLAS = [87,741,1945]
const PLAN = ["bike","drink","plano","peso_muerto","bathroom","snack","dumbbells","jalon","triceps","rumano","militar","sumo","inclinado","extension","polea","femoral","press","pectoral","prensa","sentadilla","rower"]
var g
var s
var gastos = 0
var reparado = 0
var premios = 0
var tienda = 0
var metas = []
var maquinas = {}
var caja_min = 0
var modo = ""
var horas = 0.0

func _initialize():
	var args = OS.get_cmdline_user_args()
	var dias = 84 if args.is_empty() else int(args[0])
	for tipo in ["abandono","casual","mensual","gestion"]:
		if args.size()>2 and tipo!=args[2]: continue
		for valor in (SEMILLAS if args.size()<2 or args[1]=="todas" else [int(args[1])]):
			campana(tipo,valor,dias)
	quit()

func campana(tipo,valor,dias):
	g = Club.new()
	g.de_turno = "iris"
	g.plantilla = ["iris"]
	s = g.sim
	modo = tipo
	s.seed = valor
	s.members = s.Members.new()
	s.goals = s.Goals.pick(valor,1,1)
	for p in C.PEOPLE:
		var n = Node3D.new()
		g.add_child(n)
		g.customer_nodes[p.id] = n
	for id in C.FIXTURES: g._fixture_data(id)
	g._start_clients()
	maquinas = {}
	gastos = 0
	premios = 0
	reparado = 0
	tienda = 0
	metas = []
	horas = 0.0
	caja_min = s.coins
	var bajas = 0
	var por_precio = 0
	var regresos = 0
	var salieron = {}
	for dia in dias:
		comprar(dia)
		s.offer = g.membership_offer()
		if dia==0:
			s.build_day_schedule()
			s.skip_past_appointments()
		if (tipo=="gestion" and dia%7==0) or (tipo=="mensual" and dia%28==0): s.set_fee(s.cuota_sugerida())
		var citas = s.advance_calendar(95.99-s.day_clock,func(_id):return true).start
		var hasta = {}
		var activos = []
		var ocupado = 0.0
		var fin = 11.0 if dia==0 else 0.0
		for turno in citas:
			var inicio = turno.at
			activos = activos.filter(func(t): return t>inicio)
			if activos.size()>=g.aforo(): inicio = activos.min()
			if inicio>=96: continue
			activos = activos.filter(func(t): return t>inicio)
			var salida = visita(turno,inicio,hasta)
			activos.append(salida)
			ocupado += maxf(0,salida-maxf(fin,inicio))
			fin = maxf(fin,salida)
		horas += (ocupado+(96-ocupado)/4)*10.0/3600
		for tramo in 12:
			var ahora = dia+tramo/12.0
			var mancha = s.limpieza.toca_mancha(valor,ahora,1,maquinas.size()>0)
			if mancha!="": s.limpieza.agregar(mancha,ahora,{})
			if not s.limpieza.mensual.is_empty(): s.limpieza.manchas.clear()
		s.limpieza.secar(s.ahora())
		s.advance_calendar(0.02,func(_id):return true)
		g.admision.programar(s)
		g.liquidar_sueldos()
		s.vencer_limpieza()
		for e in s.pop_events():
			if e.type=="left":
				bajas += 1
				salieron[e.id] = true
				if "caro" in e.reason: por_precio += 1
			if e.type=="joined" and salieron.has(e.id):
				regresos += 1
				salieron.erase(e.id)
			if e.type=="goal": premios += e.goal.reward
		caja_min = mini(caja_min,s.coins)
		if dia+1 in [7,28,84,168,280,420,dias] or s.level==30:
			print("DIA ",JSON.stringify({"modo":tipo,"bajas":bajas,"por_precio":por_precio,"regresos":regresos,"semilla":valor,"dia":dia+1,"nivel":s.level,"visitas":s.visits,"socios":s.members.active_count(),"rep":roundi(s.reputation),"saldo":s.coins,"min":caja_min,"aporte":s.coins+gastos-premios-s.START_COINS-g.sueldo_pendiente,"premios":premios,"equipo":maquinas.size(),"reparado":reparado,"gasto":gastos,"ventas":tienda,"cuota":s.billing.fee,"h1x":snappedf(horas,0.1),"hitos":metas}))
		if s.level==30: break
	g.gym_audio.free()
	g.free()

func comprar(dia):
	if modo!="abandono":
		var deuda = 0
		for p in g.decorations:
			if p.kind in C.MACHINE_KINDS and p.condition<99:
				deuda += ceili((100-p.condition)*C.base_taller(p.kind,p.model)*g.REPAIR_RATE)
		if deuda>0 and s.coins>=deuda and (dia%3==0 or g.decorations.any(func(p): return p.get("condition",100)<=25)):
			reparado += deuda
			s.coins -= deuda
			for p in g.decorations: p.condition = 100.0
		if s.limpieza.mensual.is_empty() and s.coins>=370: s.contratar_limpieza("nelly")
	for k in PLAN:
		if maquinas.has(k) or not s.is_unlocked(k): continue
		if modo=="abandono" and k!="bike": continue
		var modelo = "kora" if k=="bike" else ""
		if modo in ["gestion","mensual"] and k in C.MACHINE_KINDS and k!="bike" and s.is_unlocked(k,"pro") and s.level>=3: modelo = "pro"
		var precio = C.price(k,modelo)
		if s.coins<precio+200: break
		var i = maquinas.size()
		if i in [6,10,14,18]:
			var obra = [450,450,850,850][(i-6)/4]
			if s.coins<precio+obra+200: break
			s.coins -= obra
			gastos += obra
			if i in [6,14]: g.expansion_stage += 1
			else: g.etapas_fondo += 1
		var p = {"kind":k,"uid":i+1,"x":10+6*(i%5),"y":4+6*(i/5),"turns":0,"level":0,"model":modelo,"price":precio,"condition":100.0}
		g.decorations.append(p)
		maquinas[k] = p
		s.coins -= precio
		gastos += precio
		if dia>0: break

func visita(turno,inicio,hasta):
	var c = g._client(turno.id)
	c.preference = s.preferred_machine(c.id,turno.machine,g.usable_equipment())
	c.amenity = turno.amenity
	c.amenity_used = false
	c.waited = 0.0
	c.mood = s.mood_of(c.id)
	c.node.position = Vector3(0.5,0,2.25)
	g._prepare_routine(c,turno)
	var reloj = inicio*10+5
	for k in c.routine:
		reloj += 3.5
		if g.Routine.is_activity(k):
			reloj += g.Routine.ACTIVITY_TIME[k]
			c.mirror_used = c.mirror_used or k=="mirror"
			continue
		var maquina = g._machines_of(k)
		if maquina.is_empty(): continue
		var m = maquina[0]
		var espera = maxf(0,hasta.get(k,0)-reloj)
		var limite = 1.0/g.Mood.annoyance_rate(c.profile.patience,c.mood_today,s.week_number)
		reloj += minf(limite,espera)
		c.waited += minf(limite,espera)
		if espera>limite:
			c.skipped_steps += 1
			c.abandonos_fila += 1
			if c.skipped_steps*2>=c.routine.size(): break
			continue
		c.preference = k
		c.machine_key = m.key
		c.machine_item = m.item
		reloj += g._training_time(c)+2
		hasta[k] = reloj
		if m.key!="treadmill": m.item.condition = maxf(0,m.condition-g.machine_wear(m.stats.reliability))
		c.step_stats.append(g._step_stats(c))
	var entreno = not c.step_stats.is_empty()
	if entreno and maquinas.has(c.amenity):
		c.amenity_used = true
		tienda += s.amenity_sale(c.amenity)
		reloj += 5
	var nota = s.score_visit(c,entreno)
	var linea = g._visit_reason(c,entreno,nota)
	s.record_visit(c,entreno,nota,linea)
	if s.update_level()>0: metas.append(s.today()+1)
	return (reloj+4)/10
