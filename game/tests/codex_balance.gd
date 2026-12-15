extends RefCounted

const Sim = preload("res://scripts/simulation.gd")
const C = preload("res://scripts/content.gd")

func run(t,g):
	var s = Sim.new()
	s.members.seed_members(87,C.people_for_level(1),0,s.Personalities.of_profile)
	var sugerida = s.cuota_sugerida()
	t.check(s.members.active().keys().all(func(id): return s.price_pain(id,sugerida)==0),"La cuota sugerida respeta a todos los socios iniciales")
	var escalones = Sim.new()
	escalones.members.seed_members(87,C.people_for_level(1),0,s.Personalities.of_profile)
	s.set_fee(300)
	for valor in range(130,301,10): escalones.set_fee(valor)
	t.check(s.members.active().keys().all(func(id): return s.mood_of(id)==escalones.mood_of(id)),"Mismo ánimo al subir la cuota de golpe o en pasos de diez")
	var previo = s.mood_of("elias")
	s.set_fee(290)
	s.set_fee(300)
	t.check(s.mood_of("elias")==previo,"Alternar precios no aumenta el ánimo")
	s.set_fee(120)
	s.reputation = 65
	s.members.leave("elias",0)
	t.check("elias" not in s.visitor_draw(13).retornos and "elias" in s.visitor_draw(14).retornos,"Los exsocios esperan dos semanas antes de volver a probar el club")
	var agenda = s.Schedule.build_members(22,3,0,1,65,{},s.members.roster,s.visitor_draw(14))
	t.check(agenda.filter(func(x): return x.id=="elias").size()==1 and not s.members.is_member("elias"),"Volver es una visita de prueba, sin renovar ni duplicar la cita")
	s.set_fee(600)
	t.check("elias" not in s.visitor_draw(14).retornos,"Un exsocio no regresa si sigue siendo demasiado caro")
	for id in s.members.active(): s.members.leave(id,0)
	s.set_fee(90)
	s.reputation = 10
	s.fame = 0
	var retorno = s.Schedule.build_members(22,1,1,1,0,{},s.members.roster,s.visitor_draw(1))
	t.check(retorno.size()==1,"Sin socios ni fama, una cuota razonable permite recuperarse")
	var inicio = Sim.new()
	var prueba = {"profile":C.PEOPLE[0],"waited":0,"preference":"treadmill","machine_item":{},"mood":70,"amenity_used":false}
	inicio.offer.machine_kinds = 2
	var escasa = inicio.score_visit(prueba,true).score
	inicio.offer.machine_kinds = 5
	t.check(escasa<78 and inicio.score_visit(prueba,true).score==escasa+8,"Dos tipos de máquina dan menos satisfacción que cinco")
	var tarifas = {"treadmill":360,"dumbbells":280,"press":380,"rower":520,"jalon":370,"polea":420,"pectoral":460,"triceps":320,"peso_muerto":260,"sumo":330,"rumano":290,"sentadilla":580,"extension":410,"femoral":430,"prensa":620,"inclinado":370,"plano":230,"militar":360}
	var intactas = true
	for k in tarifas:
		for i in 3:
			var base = roundi(tarifas[k]*[1,1.65,2.55][i]/5.0)*5
			if C.base_taller(k,C.MODELOS[i])!=base: intactas = false
	for i in 4:
		if C.base_taller("bike",C.BIKES[i].id)!=[120,240,420,680][i]: intactas = false
	t.check(intactas and g.REPAIR_RATE==0.005,"Las 58 variantes mantienen su base y tasa de reparación")
	t.check(C.price("plano")==250 and C.price("sentadilla","elite")==1600 and C.price("peso_muerto","pro")==412,"Precios de Inicio, Pro y Élite en el catálogo")
	var planes = g.Planes
	var c = {"id":"nico","falta":"ausente","objetivo":"jalon","adaptacion":true}
	var temprano = planes.evaluar(c,100)
	c.adaptacion = false
	t.check(temprano.puntos==-6 and planes.evaluar(c,100).puntos==-12,"La primera semana da margen al club nuevo sin esconder la máquina solicitada")
	var base = Sim.new()
	base.visits = 1999
	base.reputation = 100
	t.check(base.earned_level()==29,"El nivel final requiere 2000 visitas")
	base.visits = 2000
	base.reputation = 85
	t.check(base.update_level()==30,"Se alcanza el nivel 30 con 2000 visitas y 85 de reputación")
	base.reputation = 5
	var restaurada = Sim.new()
	restaurada.from_dict(JSON.parse_string(JSON.stringify(base.to_dict())))
	t.check(restaurada.level==30,"El nivel ganado se conserva cuando baja la reputación")
