extends RefCounted

const Art = preload("res://scripts/art.gd")
const Detail = preload("res://scripts/art_detail.gd")
const Pesas = preload("res://scripts/strength_art.gd")
const C = preload("res://scripts/content.gd")
const TORRE = {"jalon":"E_Machine_1","polea":"E_Machine_2","pectoral":"E_Machine_3","extension":"E_Machine_4","femoral":"E_Machine_5","prensa":"E_Machine_4"}
const BANCA = {"plano":"Bench_A","inclinado":"Bench_C","militar":"Bench_D"}
const SENTADO = {"jalon":0.55,"polea":0.55,"pectoral":0.55,"extension":0.55,"femoral":0.50,"prensa":0.55,"plano":0.44,"inclinado":0.47,"militar":0.35}
const POS = {"jalon":0.30,"polea":0.38,"pectoral":0.07,"extension":-0.04,"femoral":-0.03,"prensa":-0.25,"plano":0.12,"inclinado":0.07,"militar":0.045,"triceps":0.41,"peso_muerto":0.12,"sumo":0.12,"rumano":0.12,"sentadilla":0.11}

static func puesto(k):
	return Vector3(0,0,POS[k])

static func frente(k):
	return PI if k in ["jalon","polea","triceps"] else 0.0

static func nodo(parent,nombre,pos):
	var raiz = Node3D.new()
	parent.add_child(raiz)
	raiz.name = nombre
	raiz.position = pos
	return raiz

static func tensor(n,ancla,fin):
	var cable = n.get_node_or_null("Cable")
	if cable==null:
		cable = Art.cylinder(n,Vector3.ZERO,0.009,1.0,Art.material(Color("283331")))
		cable.name = "Cable"
		cable.set_meta("fijo",true)
	var eje = fin-ancla
	cable.position = (ancla+fin)*0.5
	cable.quaternion = Quaternion(Vector3.UP,eje.normalized())
	cable.scale.y = maxf(0.001,eje.length())

static func marcar(n,k,modelo):
	var grado = C.gama(k,modelo)
	if grado==0: return
	var tono = Color("71c8c0") if grado==1 else Color("f6bd54")
	var z = C.tile_size(k,0).y*0.25-0.09
	var sello = nodo(n,"Gama",Vector3(0,0.016,z))
	Art.box(sello,Vector3.ZERO,Vector3(0.46,0.023,0.148),Art.material(Color("21423c"))).set_meta("fijo",true)
	for i in grado+1:
		var marca = Art.box(sello,Vector3((i-grado*0.5)*0.10,0.015,0),Vector3(0.057,0.008,0.093),Art.material(tono))
		marca.rotation.y = -0.25
		marca.set_meta("fijo",true)

static func crear(parent,pos,k):
	var n = nodo(parent,"Estacion",pos)
	var metal = Art.Acabados.metal(Color("58726f"))
	var pad = Art.Acabados.metal(Color("489f93"))
	var goma = Art.material(Color("324343"))
	var sombra = Vector2(C.tile_size(k,0))*0.46
	Detail.contact_shadow(n,sombra)
	var ancla = Vector3(0,2.10,0.05)
	if k in TORRE:
		Art.imported(n,Vector3(0,0,{"prensa":-0.25,"extension":-0.04,"femoral":-0.03,"pectoral":0.09}.get(k,0.0)),TORRE[k])
		if k in ["jalon","polea"]:
			var pila = nodo(n,"Placas",Vector3.ZERO)
			for i in 9:
				Art.box(pila,Vector3(0,0.16+i*0.058,-0.61),Vector3(0.45,0.052,0.22),metal if i==4 else goma,0.012)
			Art.badge(n,Vector3(0,0.78,-0.58),0.21,"roble",Vector3.BACK)
	elif k in BANCA:
		var banca = Art.imported(n,Vector3(0,0,0.10 if k=="militar" else 0),BANCA[k])
		banca.scale = Vector3.ONE*0.84
		for lado in [-1,1]:
			var pesa = Pesas.dumbbell(n,Vector3(lado*0.43,0.12,POS[k]),0.79)
			pesa.name = "Pesa"+str(lado)
			pesa.rotation.y = 0
	elif k=="triceps":
		var rack = Art.imported(n,Vector3(0,0,-0.57),"Pullup_Stand_2")
		rack.scale = Vector3.ONE*0.80
		Art.box(n,Vector3(0,1.03,-0.59),Vector3(0.43,2.02,0.25),metal)
		var pila = nodo(n,"Placas",Vector3.ZERO)
		for i in 10: Art.box(pila,Vector3(0,0.24+i*0.064,-0.43),Vector3(0.36,0.055,0.13),goma)
		Art.box(n,Vector3(0,2.13,-0.29),Vector3(0.10,0.098,0.75),metal)
		Art.cylinder(n,ancla,0.08,0.07,pad).rotation.z = PI/2
	else:
		Art.floor_mat(n,Vector2(1.94,1.28),Vector3.ZERO).name = "Tapete"
		if k=="sentadilla":
			Art.imported(n,Vector3.ZERO,"Sm_Machine").scale = Vector3.ONE*0.91
		else:
			for lado in [-1,1]:
				Art.box(n,Vector3(lado*0.76,0.023,0),Vector3(0.42,0.04,1.27),metal,0.012)
			Art.box(n,Vector3(0,0.022,0),Vector3(1.06,0.032,1.27),Art.Acabados.madera(Color("deb884")),0.01)
		var barra = nodo(n,"Carga",Vector3.ZERO)
		if k=="rumano":
			for lado in [-1,1]:
				var kett = Art.imported(barra,Vector3(lado*0.245,0,0),"Kettlebell")
				kett.scale = Vector3.ONE*1.25
		elif k=="sumo":
			Art.imported(barra,Vector3.ZERO,"EzBar")
			for lado in [-1,1]:
				for i in 2: Art.imported(barra,Vector3(lado*(0.56+0.085*i),0,0),"Weight_B").scale = Vector3.ONE*1.75
		else: Pesas.barbell(barra)
	if k in ["jalon","polea","triceps"]:
		var barra = Art.imported(n,Vector3.ZERO,"PullDown_Ac_2" if k=="jalon" else "PullDown_Ac_1")
		barra.name = "Tiron"
		if k!="jalon": barra.scale = Vector3.ONE*0.54
		if k=="polea":
			ancla = Vector3(0,0.71,-0.4)
			Art.cylinder(n,ancla,0.085,0.07,metal).rotation.z = PI/2
		n.set_meta("ancla",ancla)
	elif k=="pectoral":
		Art.imported(n,Vector3(0,0,0.09),"Pec_Machine_Ac_1")
		for lado in [-1,1]:
			var pivote = nodo(n,"Brazo"+str(lado),Vector3(lado*0.11,1.59,0.055))
			Art.rod(pivote,Vector3.ZERO,Vector3(0,0.47,0),0.028,metal)
			var brazo = Art.imported(pivote,Vector3.ZERO,"PecDeck_Ac_2")
			brazo.rotation.y = PI if lado<0 else 0.0
			Art.cylinder(pivote,Vector3(lado*0.46,-0.43,0),0.047,0.29,pad)
			Art.rod(n,Vector3(lado*0.11,2.06,0.055),Vector3(0,2.06,0.055),0.025,metal)
	elif k in ["extension","femoral"]:
		var giro = nodo(n,"Rodillo",Vector3(0,0.54,0.38))
		Art.imported(giro,Vector3(0,-0.30,0.01),"E_Machine_Ac_1" if k=="extension" else "E_Machine_Ac_2").rotation.z = PI
		Art.rod(giro,Vector3.ZERO,Vector3(0,-0.3,0),0.035,metal)
		Art.cylinder(giro,Vector3.ZERO,0.052,0.63,metal).rotation.z = PI/2
	elif k=="prensa":
		for lado in [-1,1]:
			Art.rod(n,Vector3(lado*0.36,0.07,-0.1),Vector3(lado*0.36,0.07,1.1),0.047,metal)
			Art.rod(n,Vector3(lado*0.36,0.07,1.1),Vector3(lado*0.36,0.86,1.1),0.035,metal)
			Art.rod(n,Vector3(lado*0.36,0.86,1.1),Vector3(lado*0.36,0.55,0.17),0.025,metal)
		var carro = nodo(n,"Carro",Vector3.ZERO)
		Art.box(carro,Vector3.ZERO,Vector3(0.75,0.55,0.078),metal)
		for lado in [-1,1]:
			Art.box(carro,Vector3(lado*0.17,0,-0.045),Vector3(0.27,0.41,0.022),goma)
			Art.imported(carro,Vector3(lado*0.42,0,0),"Weight_B")
	animar(n,k,0,0)
	return n

# El origen del cliente está al pie del asiento. Entrada y salida usan
# la misma curva en sentidos opuestos. Los objetivos de IK son locales.
static func animar(n,k,t,duracion,v=null):
	var u = minf(t,duracion-t)
	var sentado = smoothstep(0,0.96,u)
	var agarre = smoothstep(0.55,1.45,u)
	var rep = 0.5-0.5*cos(TAU*clampf((t-1.45)/maxf(0.1,duracion-2.9),0,1)*clampi(roundi((duracion-4.4)/1.58),4,6))
	var manos = Vector3(0.23,0.88,0.3)
	var pie = Vector3(0.14,0.0,0.17)
	var pole = Vector3(0.6,-1,0)
	var normal = Vector3(-1,0,0)
	var bajo = 0.0
	var inclinar = 0.0
	var pitch = 0.0
	if k in SENTADO:
		pie.z = lerpf(0.14,0.57,sentado)
		if v: bajo = (v.joint_height()-SENTADO[k]-0.095)*sentado
	match k:
		"jalon","polea","triceps":
			if k=="jalon":
				manos = Vector3(0.34,1.55-rep*0.41,0.20)
				pie.x = 0.285
				pole = Vector3(1,-0.6,0)
			elif k=="polea":
				manos = Vector3(0.19,0.91,0.56-rep*0.39)
				inclinar = (0.13-rep*0.26)*sentado
				pie.x = 0.29
			else: manos = Vector3(0.18,1.17-rep*0.43,0.35-rep*0.15)
			n.get_node("Placas").position.y = rep*0.28
			var barra = n.get_node("Tiron")
			barra.position = puesto(k)+Vector3(0,manos.y,-manos.z)
			tensor(n,n.get_meta("ancla"),barra.position)
		"pectoral":
			var angulo = 0.18+rep*1.25
			for lado in [-1,1]: n.get_node("Brazo"+str(lado)).rotation.y = -lado*angulo
			manos = Vector3(0.11+0.46*cos(angulo),1.16,0.46*sin(angulo)-0.015)
			normal = Vector3(0,1,0)
		"peso_muerto","sumo","rumano","sentadilla":
			var sentadilla = k=="sentadilla"
			var altura = 0.73
			if v: altura = v.joint_height()-0.13
			var esfuerzo = (rep if sentadilla else 1.0-rep)*sentado
			bajo = esfuerzo*(0.4 if sentadilla else (0.15 if k=="rumano" else 0.325))
			inclinar = esfuerzo*(0.31 if sentadilla else (0.69 if k=="sumo" else 0.98))
			pie.x = 0.295 if k=="sumo" else 0.17
			pie.y = 0.04
			if sentadilla:
				manos = Vector3(0.43,lerpf(1.34,altura+0.61,agarre)-bajo,-0.05)
				pole = Vector3(0.65,-1,0.32)
			else:
				var piso = 0.31 if k!="rumano" else lerpf(0.37,0.45,agarre)
				manos = Vector3(0.18 if k=="sumo" else 0.25,lerpf(piso,altura,rep),0.24-rep*0.08)
			n.get_node("Carga").position = puesto(k)+Vector3(0,manos.y-(0.20 if k=="rumano" else 0.0),manos.z)
		"extension","femoral","prensa":
			manos = Vector3(0.235,0.59,0.12)
			if k=="prensa":
				pie = Vector3(0.155,0.6+0.1*rep,0.53+0.25*rep)
				n.get_node("Carro").position = puesto(k)+Vector3(0,pie.y,pie.z+0.055)
				pitch = -1.08
			else:
				var angulo = (rep if k=="extension" else 1.0-rep)*1.18
				n.get_node("Rodillo").rotation.x = -angulo
				pie = Vector3(0.154,0.52-0.435*cos(angulo),0.53+0.38*sin(angulo))
				pitch = -angulo*0.66
		"militar","inclinado","plano":
			pie.x = 0.265
			manos = Vector3(0.4-0.18*rep,1.13+rep*0.42,0.08)
			if k!="militar":
				pie.z = 0.41
				var ang = 0.87 if k=="inclinado" else 1.0
				if v: v.lie(Vector3(0,SENTADO[k]+0.125,0),sentado*ang)
				manos = Vector3(0.42-0.19*rep,0.82+rep*0.47+(1.0-ang)*0.65,-0.34)
			else: inclinar = -0.19*sentado
			for lado in [-1,1]:
				var pesa = n.get_node("Pesa"+str(lado))
				pesa.position = puesto(k)+Vector3(lado*0.43,0.12,0).lerp(manos*Vector3(lado,1,1),agarre)
	if not v or v.skeleton==null: return
	if k not in ["plano","inclinado"]: v.crouch(bajo)
	v._bend("Torso",inclinar)
	for lado in [-1,1]:
		var s = "L" if lado==1 else "R"
		var eje = Vector3(lado,1,1)
		var suelo = Vector3(pie.x,0.0,0.18)
		if k in ["plano","inclinado"]:
			v.reach_leg_at(s,Vector3(0.275,v.foot_height(),0.42)*eje,Vector3(lado*0.2,1,0.6))
		else:
			v.plant(s,suelo.lerp(pie,sentado)*eje,pitch*sentado,Vector3(lado*0.22,0.45,1))
		var reposo = Vector3(0.27,v.hip_height()-0.015,0.10)
		v.clasp(s,reposo.lerp(manos,agarre)*eje,normal*eje,0.18+agarre*0.82,pole*eje)
		if k in BANCA and agarre>0.0:
			var pesa = n.get_node("Pesa"+str(lado))
			pesa.global_position = pesa.global_position.lerp(v.fist(s),agarre)
	if agarre>0.0:
		var centro = n.to_local((v.fist("L")+v.fist("R"))*0.5)
		if k in ["jalon","polea","triceps"]:
			var barra = n.get_node("Tiron")
			barra.position = barra.position.lerp(centro+Vector3.UP*0.02,agarre)
			tensor(n,n.get_meta("ancla"),barra.position)
		elif k in ["peso_muerto","sumo","rumano"]:
			var carga = n.get_node("Carga")
			carga.position = carga.position.lerp(centro-Vector3.UP*(0.19 if k=="rumano" else 0.0),agarre)
