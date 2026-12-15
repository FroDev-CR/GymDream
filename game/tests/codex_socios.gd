extends RefCounted
const C = preload("res://scripts/content.gd")
const P = preload("res://scripts/planes_socios.gd")

func run(t,g):
	g.reset_demo()
	g.skip_tutorial()
	g.sim.level = 5
	g.coins = 10000
	var gente = C.people_for_level(5)
	var pedidos = {}
	var consistentes = true
	for p in gente:
		for dia in 14:
			var k = P.objetivo(p.id,dia,5)
			pedidos[k] = true
			consistentes = consistentes and k in C.MACHINE_KINDS and k==P.objetivo(p.id,dia,5) and P.prioridad(p.id)!=""
			for nivel in range(1,5):
				var inicial = P.objetivo(p.id,dia,nivel)
				if inicial!="" and C.unlock_level(inicial)>nivel: consistentes = false
	t.check(gente.size()==20 and consistentes and C.FUERZA.keys().all(func(k): return pedidos.has(k)),"20 socios potenciales cubren las 14 nuevas estaciones sin exigir máquinas bloqueadas")
	t.check(P.objetivo("lucia",0,1)=="bike" and "treadmill" in [P.objetivo("lucia",0,1,true),P.objetivo("lucia",1,1,true)],"Nivel 1 solo programa la caminadora si conserva la de inicio")
	var avanzada = g.Simulation.new()
	avanzada.week_number = 40
	avanzada.offer.machine_kinds = 12
	var reputacion = avanzada.reputation
	for dia in 14:
		for p in gente:
			var meta = P.objetivo(p.id,dia,30)
			var modelo = "aster" if meta=="bike" else "elite"
			var actual = {"id":p.id,"preference":meta,"machine_item":{"model":modelo,"condition":98},"profile":p,"waited":0.5,"amenity_used":true,"mood":80,"salas":[{"decoracion":3,"mezcla":false,"vecinos":0}]}
			var nota = avanzada.score_visit(actual,true).score+P.evaluar(actual,100).puntos
			reputacion = lerpf(reputacion,minf(nota,100),avanzada.REPUTATION_WEIGHT)
	t.check(reputacion>=90,"Reputación con 280 visitas ideales en semana 40, usando equipos de alta gama: %.1f"%reputacion)
	var nuevos = ["irene","nico","abril","saul","mara","oscar"]
	var agenda = g.sim.Schedule.build_members(7,2,1,5,100,{},g.sim.members.roster,{"prospects":20})
	var ids = agenda.map(func(a): return a.id)
	t.check(nuevos.all(func(id): return id in ids and not g.sim.members.is_member(id)),"Seis aspirantes reales entran en la agenda, sin altas gratuitas")
	var c = g._client("nico")
	var turno = {"machine":"jalon","routine":3}
	c.preference = "jalon"
	g._prepare_routine(c,turno)
	var sin = {"score":75,"quality":73,"comfort":70,"condition":100}
	var linea = g._visit_reason(c,true,sin)
	t.check(c.falta=="ausente" and "jalon" not in c.routine and "jalón al pecho" in linea and sin.score<75,"Una alternativa permite entrenar y se reclama el equipo concreto")
	g.toggle_build_mode()
	var ficha = g.ui.catalog_buttons.filter(func(e): return e.kind=="bike" and e.has("card"))[0]
	var compra = true
	for i in [2,1,3,0]:
		ficha.grados[i].pressed.emit()
		ficha.card.get_meta("partes").boton.pressed.emit()
		compra = compra and g.selected_decor=="bike" and g.selected_model==C.BIKES[i].id
		g.cancel_placement()
	t.check(compra,"El botón de cada gama entrega el modelo correcto al modo de construcción")
	g.expand_gym()
	g.expand_gym()
	g.choose_decor("jalon")
	g._place(Vector2i(19,6))
	var item = g.decorations.back()
	var key = g._machine_key(item)
	g.machine_users[key] = "lucia"
	g._prepare_routine(c,turno)
	var con = {"score":75,"quality":73,"comfort":70,"condition":100}
	g._visit_reason(c,true,con)
	t.check(c.routine[0]=="jalon" and c.falta=="" and con.score-sin.score==12,"El mismo equipo ocupado se espera y no resta por ausencia")
	g.machine_users[key] = ""
	item.condition = 20
	t.check(P.falta(g,"jalon")=="averia","Una avería no es una compra pendiente")
	item.condition = 100
	g.sin_paso[item.uid] = true
	t.check(P.falta(g,"jalon")=="paso","Un paso cerrado pide acceso en lugar de otra máquina")
	g.sin_paso.erase(item.uid)
	var perfil = {"id":"oscar","preference":"jalon","machine_item":item}
	var cerca = {"uid":9999,"kind":"bike","level":0,"x":21,"y":6,"turns":0}
	g.decorations.append(cerca)
	perfil.salas = [P.sala(g,perfil)]
	var estrecho = P.evaluar(perfil,100)
	perfil.id = "saul"
	var mezcla = P.evaluar(perfil,100)
	cerca.level = 1
	perfil.id = "oscar"
	perfil.salas = [P.sala(g,perfil)]
	t.check("pasillo" in estrecho.texto and "cardio" in mezcla.texto and P.evaluar(perfil,100).puntos>estrecho.puntos,"El orden y los pasillos dependen de la huella, planta y personalidad")
	g.decorations.pop_back()
	perfil.id = "abril"
	var decorado = P.evaluar(perfil,100)
	perfil.salas[0].decoracion = 0
	t.check(P.evaluar(perfil,100).puntos<decorado.puntos and "plantas" in P.evaluar(perfil,100).texto,"Abril distingue una sala sin decorar")
	perfil.id = "irene"
	t.check(P.evaluar(perfil,70).puntos<P.evaluar(perfil,100).puntos and "limpiar" in P.evaluar(perfil,70).texto,"Irene es especialmente sensible a la suciedad")
	g.reset_demo()
