extends RefCounted

# Las manos sobre los agarres y los pies sobre los apoyos, con todos los
# cuerpos del juego y durante todo el movimiento.
const Visitor = preload("res://scripts/visitor.gd")
const Art = preload("res://scripts/art.gd")
const CardioMoves = preload("res://scripts/cardio_moves.gd")
const MachineDetail = preload("res://scripts/machine_detail.gd")
const StrengthMoves = preload("res://scripts/strength_moves.gd")
const Trapeador = preload("res://scripts/trapeador.gd")
const CUERPOS = ["casual","woman-a","hoodie","beach","punk"]
const ANCHOS = [0.96,1.04]
const TOQUE = 0.03

func run(t):
	_maquinas(t)
	_subir(t)
	_trapear(t)
	_mancuernas(t)
	_codos(t)
	_rostros(t)

func _persona(t, modelo: String, ancho: float) -> Node3D:
	var p = Visitor.new()
	p.apply_look({"model":modelo,"build":ancho})
	t.root.add_child(p)
	return p

func _maquinas(t):
	var sala = Node3D.new()
	t.root.add_child(sala)
	var bici = Art.bike(sala,Vector3.ZERO,0)
	var remo = Art.rower(sala,Vector3.ZERO)
	var peor = {"mano bike":0.0,"pie bike":0.0,"mano row":0.0,"pie row":0.0}
	var quien = {}
	var recorrido = [INF,-INF]
	for modelo in CUERPOS:
		for ancho in ANCHOS:
			var p = _persona(t,modelo,ancho)
			p.rotation.y = PI
			for tipo in ["bike","row"]:
				var maquina = bici if tipo=="bike" else remo
				p.position = CardioMoves.puesto(p,tipo)
				for i in 30:
					p.animate(0.1,tipo)
					CardioMoves.mover(maquina,p,tipo)
					for lado in ["L","R"]:
						var x = -1.0 if lado=="L" else 1.0
						var agarre = CardioMoves.AGARRE_BICI*Vector3(x,1,1) if tipo=="bike" else maquina.get_node("Manillar").position+Vector3(x*CardioMoves.AGARRE_REMO,0,0)
						var apoyo = MachineDetail.pedal_point(maquina,lado=="L") if tipo=="bike" else CardioMoves.APOYO*Vector3(x,1,1)
						for par in [["mano ",p.fist(lado).distance_to(agarre)],["pie ",p.ball(lado).distance_to(apoyo)]]:
							if par[1]>peor[par[0]+tipo]:
								peor[par[0]+tipo] = par[1]
								quien[par[0]+tipo] = modelo
					if tipo=="row":
						var z = maquina.get_node("RemoAsiento").position.z
						recorrido = [minf(recorrido[0],z),maxf(recorrido[1],z)]
			p.free()
	for caso in peor: t.check(peor[caso]<TOQUE,"Con cualquier cuerpo, %s en su lugar (peor %.3f m, %s)" % [caso,peor[caso],quien.get(caso,"")])
	t.check(recorrido[1]-recorrido[0]>0.3,"El asiento del remo rueda con la persona (%.2f m)" % (recorrido[1]-recorrido[0]))
	CardioMoves.soltar(remo,"row")
	t.check(remo.get_node("Manillar").position.is_equal_approx(CardioMoves.MANILLAR_REPOSO),"Sin nadie, el manillar del remo vuelve a su gancho")
	sala.free()

# Al subirse la pose pasa poco a poco de caminar a estar sentado.
func _subir(t):
	var p = _persona(t,"casual",1.0)
	var antes = Vector3.INF
	var salto = 0.0
	for i in 41:
		p.settle(1.0/60.0,"bike",smoothstep(0.0,1.0,i/40.0))
		var pie = p.ball("L")
		if antes!=Vector3.INF: salto = maxf(salto,pie.distance_to(antes))
		antes = pie
	p.animate(0.0,"bike")
	t.check(salto<0.09 and p.ball("L").distance_to(antes)<0.01,"Subirse a la bici no da saltos (máximo %.3f m por cuadro)" % salto)
	p.free()

func _trapear(t):
	var peor = {"walk":0.0,"idle":0.0,"mop":0.0}
	var quien = {}
	var piso = 0.0
	for modelo in ["casual","woman-a"]:
		for accion in peor:
			var p = _persona(t,modelo,1.0)
			var herramienta = Trapeador.new()
			p.add_child(herramienta)
			if accion=="mop": p.play_gesture("mop")
			for i in 150:
				p.animate(1.0/30.0,"walk" if accion=="walk" else "idle")
				herramienta.sostener(p,accion,p.gesture_time,1.0/30.0)
				if i<60: continue
				var eje = herramienta.mopa.global_basis.y.normalized()
				var base = herramienta.mopa.global_position
				for lado in (["L","R"] if accion=="mop" else ["R"]):
					var mano = p.fist(lado)-base
					var lejos = (mano-eje*mano.dot(eje)).length()
					if lejos>peor[accion]:
						peor[accion] = lejos
						quien[accion] = modelo+" "+lado
				if accion=="mop": piso = maxf(piso,absf(base.y))
			p.free()
	t.check(peor.values().max()<TOQUE,"El trapeador va en las manos al limpiar, caminar y descansar (%s %s)" % [peor,quien])
	t.check(piso<0.02,"La mopa toca el piso mientras trapea")

# Girar con la mano no cambia el tamaño de la mancuerna.
func _mancuernas(t):
	var sala = Node3D.new()
	t.root.add_child(sala)
	var rack = Node3D.new()
	sala.add_child(rack)
	var pesas = Node3D.new()
	pesas.name = "Mancuernas"
	rack.add_child(pesas)
	var pesa = Node3D.new()
	pesa.name = "Par0_L"
	pesas.add_child(pesa)
	pesa.scale = Vector3.ONE*0.6
	var p = _persona(t,"casual",1.0)
	StrengthMoves.pose(p,"dumbbells",3.0,12.0,0)
	StrengthMoves.carry(rack,p,"dumbbells",true,0)
	t.check(pesa.scale.is_equal_approx(Vector3.ONE*0.6) and absf(pesa.global_basis.z.normalized().dot(p.fist_axis("L")))>0.99,"La mancuerna gira dentro del puño y conserva su tamaño")
	p.free()
	sala.free()

# Con mancuernas los codos van a los lados, nunca detrás de la espalda.
func _codos(t):
	var peor = INF
	var salto = 0.0
	var quien = ""
	for modelo in CUERPOS:
		for ancho in ANCHOS:
			var p = _persona(t,modelo,ancho)
			var antes = {}
			for i in 721:
				p.animate(0.0,"dumbbells")
				StrengthMoves.pose(p,"dumbbells",i/60.0,12.0,0)
				for lado in ["L","R"]:
					var codo = p.to_local(p.skeleton.global_transform*p._pose_global(p.skeleton.find_bone("LowerArm."+lado)).origin)
					var afuera = (codo.x-p.shoulder(lado).x)*(1.0 if lado=="L" else -1.0)
					if afuera<peor:
						peor = afuera
						quien = "%s a los %.1f s" % [modelo,i/60.0]
					if antes.has(lado): salto = maxf(salto,codo.distance_to(antes[lado]))
					antes[lado] = codo
			p.free()
	t.check(peor>-0.03,"Con mancuernas los codos quedan a los lados del cuerpo (peor %.3f m, %s)" % [peor,quien])
	t.check(salto<0.05,"Los codos se mueven sin saltos (máximo %.3f m por cuadro)" % salto)

func _rostros(t):
	var con_cara = 0
	for modelo in CUERPOS:
		var p = _persona(t,modelo,1.0)
		var materiales = []
		for malla in p.find_children("*","MeshInstance3D",true,false):
			for i in malla.mesh.get_surface_count():
				var mat = malla.get_surface_override_material(i)
				if mat is StandardMaterial3D and mat.detail_enabled and mat.detail_albedo!=null: materiales.append(mat)
		if materiales.size()==1: con_cara += 1
		p.free()
	t.check(con_cara==CUERPOS.size(),"Cada persona tiene su rostro dibujado")
