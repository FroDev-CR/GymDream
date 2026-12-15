extends Control

signal respuesta(aciertos: int, total: int, texto: String, positivo: bool)
const ORO = Color("ffc155")
const MENTA = Color("6de7b1")
const CORAL = Color("ff835e")
const CREMA = Color("fff3d9")
const SOMBRA = Color("122f34")
const METAL = Color("91b4b7")
const FONDO = Color("20474b")
const CENTRO = Vector2(210,92)
const TINTES = [ORO,CORAL,MENTA,Color("a59cff")]
var juego: String
var modo: String
var total: int
var paso := 0
var reloj := 0.0
var fase := 0.0
var meta := 0.0
var tiempo := 0.0
var puntos := []
var patron := []
var resueltos := []
var seleccion := -1
var segundo := -1
var espera := 0.0
var presion := false
var dedo := CENTRO
var carga := 0.0
var fallo := 0.0
var brillo := 0.0
var cursor := 210.0
var pulso := 0.0
var mostrando := 0.0
var azar = RandomNumberGenerator.new()

func empezar(id,tipo,cantidad):
	juego = id
	modo = tipo
	total = cantidad
	azar.randomize()
	match modo:
		"ruta":
			puntos = [Vector2(39,142),Vector2(75,39),Vector2(152,108),Vector2(213,34),Vector2(268,145),Vector2(342,41),Vector2(389,136)]
			if juego=="militar": puntos = [Vector2(82,148),Vector2(82,91),Vector2(82,33),Vector2(338,33),Vector2(338,91),Vector2(338,148)]
			if azar.randi()%2: puntos.reverse()
		"pernos":
			for y in [35,92,149]:
				for x in [72,348]: puntos.append(Vector2(x,y))
		"pares","limpiar":
			var columnas = 3 if total==3 else 4
			for i in columnas*2:
				puntos.append(Vector2(210+(i%columnas-(columnas-1)*0.5)*92,53+78*floori(i/float(columnas))))
				patron.append(i%columnas)
			for i in patron.size():
				var j = azar.randi_range(i,patron.size()-1)
				var previo = patron[i]
				patron[i] = patron[j]
				patron[j] = previo
		"eco":
			for x in [63,161,259,357]: puntos.append(Vector2(x,98))
			for i in total: patron.append(azar.randi_range(0,3))
			mostrando = total*0.68+0.4
		"montar": puntos = [Vector2(63,55),Vector2(357,55)]
	_ronda()
	respuesta.emit(0,total,"Mirá la secuencia" if modo=="eco" else "¡Vamos!",true)
	queue_redraw()

func _ronda():
	tiempo = 0
	fase = 0
	match modo:
		"giro": meta = -PI*0.5 if juego!="polea" else PI*0.5
		"pin","angulo","tension","aire": meta = azar.randf_range(0.48,0.85) if modo!="aire" else 0.87
		"montar": meta = azar.randi_range(0,1); dedo = Vector2(210,139)
		"pernos": meta = posmod(int(meta)+azar.randi_range(1,5),6)
		"captura": meta = azar.randf_range(42,378); seleccion = -1 if azar.randf()<0.24 else 1
		"equilibrio","cinta": pulso = 0

func acierto():
	if paso>=total: return
	paso += 1
	brillo = 0.24
	fallo = 0
	if paso<total: _ronda()
	respuesta.emit(paso,total,"¡Bien!   %d de %d"%[paso,total],true)
	queue_redraw()

func error(texto):
	fallo = 0.32
	respuesta.emit(paso,total,texto,false)

func _process(dt):
	if not is_visible_in_tree() or paso>=total: return
	reloj += dt
	tiempo += dt
	brillo = maxf(0,brillo-dt)
	fallo = maxf(0,fallo-dt)
	if espera>0:
		espera -= dt
		if espera<=0: seleccion = -1; segundo = -1
	match modo:
		"giro": fase = tiempo*(2.5+paso*0.31)*(-1 if juego=="polea" and paso%2 else 1)
		"angulo","pin": fase = 0.5-0.5*cos(tiempo*(2.6+paso*0.35))
		"pernos":
			if tiempo>1.6-0.11*paso:
				error("¡Se soltó! Buscá el siguiente.")
				_ronda()
		"eco":
			if mostrando>0:
				mostrando -= dt
				if mostrando<=0: respuesta.emit(paso,total,"Tu turno · Repetí la secuencia",true)
		"tension","aire":
			if presion: carga = minf(1.0,carga+dt*(0.52 if modo=="aire" else 0.73+paso*0.08))
			else: carga = maxf(0,carga-dt*0.95)
		"cinta","equilibrio":
			fase = 210+sin(reloj*(1.35+paso*0.23))*(94 if modo=="cinta" else 120)
			if absf(cursor-fase)<38 and presion: pulso += dt
			else: pulso = maxf(0,pulso-dt*0.35)
			if pulso>=0.74: acierto()
		"captura":
			fase = tiempo*(95+paso*14)
			if fase>156:
				if absf(cursor-meta)<54:
					if seleccion==1: acierto()
					else: error("¡Esa tuerca no va!"); _ronda()
				else:
					if seleccion==1: error("Se escapó el disco")
					_ronda()
	queue_redraw()

# Godot emula el ratón con el primer toque en el proyecto web.
func _gui_input(event):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed: pulsar(event.position)
		else: soltar(event.position)
		accept_event()
	elif event is InputEventMouseMotion and presion:
		arrastrar(event.position)
		accept_event()

func pulsar(p: Vector2):
	if paso>=total or espera>0 or mostrando>0: return
	if modo=="montar" and p.distance_to(dedo)>45: return
	if modo=="aire" and carga>0.1: return
	presion = true
	arrastrar(p)
	match modo:
		"giro":
			if absf(angle_difference(fase,meta))<0.51: acierto()
			else: error("Esperá a que llegue a la marca verde")
		"pin","angulo":
			if absf(fase-meta)<0.105: acierto()
			else: error("¡Casi! Probá de nuevo")
		"pernos","pares","eco":
			for i in puntos.size():
				if p.distance_to(puntos[i])>37: continue
				if modo=="pernos":
					if i==int(meta): acierto()
					else: error("Buscá el que tiembla")
				elif modo=="eco":
					if patron[paso]==i: acierto()
					else:
						paso = 0
						mostrando = total*0.68+0.4
						error("Mirá otra vez")
				elif i not in resueltos and i!=seleccion:
					if seleccion<0: seleccion = i
					elif patron[seleccion]==patron[i]:
						resueltos.append_array([seleccion,i])
						seleccion = -1
						acierto()
					else: segundo = i; espera = 0.65; error("Probá con otra pareja")
				break

func arrastrar(p: Vector2):
	if not presion or paso>=total: return
	dedo = p
	cursor = clampf(p.x,38,382)
	if modo=="ruta" and p.distance_to(puntos[paso])<30: acierto()
	if modo=="limpiar":
		for i in puntos.size():
			if i not in resueltos and p.distance_to(puntos[i])<34:
				resueltos.append(i)
				acierto()
				break

func soltar(p: Vector2):
	if not presion or paso>=total: return
	presion = false
	if modo=="montar":
		if p.distance_to(puntos[int(meta)])<43: acierto()
		else: dedo = Vector2(210,139); error("Buscá el lado del mismo color")
	if modo in ["tension","aire"]:
		if absf(carga-meta)<0.105: acierto()
		else: error("Soltá al llegar a la zona verde")
	queue_redraw()

func bola(p,r,color):
	draw_circle(p,r,color,true,-1,true)

func linea(a,b,color,grosor):
	draw_line(a,b,color,grosor,true)

func disco(p,r,color):
	bola(p+Vector2.DOWN*4,r,SOMBRA)
	bola(p,r,color)
	draw_arc(p,r*0.78,0,TAU,40,color.darkened(0.26),2,true)
	bola(p,r*0.31,CREMA)
	bola(p,r*0.17,SOMBRA)

func perno(p,color):
	bola(p+Vector2.DOWN*3,21,SOMBRA)
	bola(p,20,color)
	linea(p-Vector2(8,0),p+Vector2(8,0),SOMBRA,4)
	linea(p-Vector2(0,8),p+Vector2(0,8),SOMBRA,4)

func _draw():
	var caja = StyleBoxFlat.new()
	caja.set_corner_radius_all(16)
	caja.bg_color = FONDO
	caja.border_color = CORAL if fallo>0 else (MENTA if brillo>0 else SOMBRA)
	caja.set_border_width_all(3)
	draw_style_box(caja,Rect2(Vector2.ZERO,size))
	for x in range(16,416,20):
		for y in range(13,181,20): bola(Vector2(x,y),1,Color("386062"))
	if paso>=total: return
	match modo:
		"giro":
			var centro = CENTRO
			if juego!="pedal":
				centro.x = 124
				var derecha = Vector2(306,92)
				for dy in [-1,1]: linea(centro+Vector2(0,54*dy),derecha+Vector2(0,35*dy),METAL,8)
				disco(derecha,38,CORAL)
				linea(derecha,derecha+Vector2.from_angle(fase*1.5)*48,CREMA,8)
			disco(centro,57,METAL)
			draw_arc(centro,73,meta-0.51,meta+0.51,24,MENTA,13,true)
			var p = centro+Vector2.from_angle(fase)*61
			linea(centro,p,SOMBRA,9)
			bola(p,13,ORO)
			if juego=="pedal": linea(p-Vector2(18,0),p+Vector2(18,0),ORO,11)
		"ruta","pernos":
			if modo=="pernos" and juego=="sumo": draw_rect(Rect2(44,13,332,158),Color("936744"))
			for x in [72,348]:
				if modo=="pernos": linea(Vector2(x,14),Vector2(x,170),METAL,26)
			for i in puntos.size():
				var p = puntos[i]
				if modo=="ruta":
					if i>0: linea(puntos[i-1],p,MENTA if i<paso else SOMBRA,7)
					disco(p,21,ORO if i==paso else (MENTA if i<paso else METAL))
				else:
					var suelto = int(meta)==i
					if suelto: p.x += sin(reloj*55)*3
					perno(p,ORO if suelto else CREMA)
					if suelto: draw_arc(p,26,0,TAU*maxf(0,1-tiempo/(1.6-0.11*paso)),32,MENTA,3,true)
		"limpiar":
			linea(Vector2(29,92),Vector2(391,92),SOMBRA,154)
			linea(Vector2(35,92),Vector2(385,92),Color("328c85"),144)
			for i in puntos.size():
				if i in resueltos: continue
				for j in 6: bola(puntos[i]+Vector2.from_angle(j*2.3+i)*j*4,14-j,Color("72583edd"))
			if presion: bola(dedo,20,ORO)
		"pares","eco":
			for i in puntos.size():
				var p = puntos[i]
				var color = TINTES[i] if modo=="eco" else TINTES[patron[i]]
				var luz = false
				if mostrando>0:
					var t = total*0.68-mostrando
					luz = t>=0 and fmod(t,0.68)<0.49 and patron[mini(total-1,floori(t/0.68))]==i
				if luz: bola(p,45,CREMA)
				bola(p,36,MENTA if i in resueltos else SOMBRA)
				if modo=="pares" and not (i in resueltos or i in [seleccion,segundo]):
					perno(p,METAL)
				elif juego=="rumano": disco(p,26,color)
				elif juego=="guiar":
					bola(p+Vector2(2,13),9,color)
					bola(p-Vector2(1,6),13,color)
					bola(p-Vector2(-6,20),5,color)
				else:
					linea(p-Vector2(18,0),p+Vector2(18,0),CREMA,7)
					for x in [-19,19]: linea(p+Vector2(x,-15),p+Vector2(x,15),color,12)
		"montar":
			linea(puntos[0],puntos[1],METAL,13)
			for i in 2:
				var p = puntos[i]
				disco(p,34,TINTES[i])
				linea(p,p+Vector2(35 if i==0 else -35,0),TINTES[i],6)
			disco(dedo,32,TINTES[int(meta)])
		"aire":
			for i in 12: bola(CENTRO+Vector2.from_angle(i*TAU/12+reloj)*78,2,CREMA)
			draw_arc(CENTRO,21+meta*60,0,TAU,64,MENTA,12,true)
			bola(CENTRO,21+carga*60,Color("55bcca"))
			bola(CENTRO-Vector2(7,6),10+carga*35,CREMA)
		"angulo","tension":
			if juego in ["femoral","inclinado"]:
				var base = Vector2(146,154)
				var fin = base+Vector2.from_angle(-fase*1.5)*130
				linea(Vector2(52,154),base,METAL,19)
				draw_arc(base,143,-(meta+0.105)*1.5,-(meta-0.105)*1.5,25,MENTA,11,true)
				if modo=="tension": fin = base+Vector2.from_angle(-carga*1.5)*130
				linea(base,fin,ORO,19)
				perno(base,CREMA)
			else:
				for y in [65,117]: linea(Vector2(46,y),Vector2(374,y),SOMBRA,9)
				var x = 72+carga*295
				draw_rect(Rect2(72+(meta-0.105)*295,35,62,114),MENTA)
				linea(Vector2(45,91),Vector2(x,91),CREMA,6)
				disco(Vector2(47,91),32,METAL)
				linea(Vector2(x,46),Vector2(x,136),ORO,19)
		"pin":
			for i in 8:
				var y = 22+20*i
				linea(Vector2(137,y),Vector2(306,y),METAL,16)
				bola(Vector2(166,y),6,SOMBRA)
			bola(Vector2(166,22+140*meta),14,ORO)
			var pos = Vector2(118,22+140*fase)
			linea(pos-Vector2(44,0),pos+Vector2(48,0),MENTA,8)
			disco(pos-Vector2(35,0),23,CORAL)
		"captura":
			var p = Vector2(meta,fase)
			if seleccion>0: disco(p,18,ORO)
			else: perno(p,CORAL)
			linea(Vector2(cursor-44,156),Vector2(cursor+44,156),MENTA,13)
			for x in [-42,42]: linea(Vector2(cursor+x,156),Vector2(cursor+x,135),MENTA,9)
		"cinta","equilibrio":
			draw_rect(Rect2(fase-38,12,76,158),Color("6de7b13d"))
			for x in [fase-38,fase+38]: linea(Vector2(x,17),Vector2(x,164),MENTA,3)
			if modo=="cinta":
				draw_rect(Rect2(cursor-30,17,60,147),SOMBRA)
				for j in 6:
					var p = Vector2(cursor,22+23*j+fmod(reloj*85,22))
					linea(p-Vector2(24,0),p+Vector2(24,0),METAL,5)
			else:
				var eje = Vector2.from_angle(clampf((fase-cursor)/240,-0.46,0.46))*125
				var apoyo = Vector2(cursor,137)
				linea(CENTRO-eje,CENTRO+eje,METAL,10)
				for signo in [-1,1]: disco(CENTRO+signo*eje,23,ORO)
				bola(apoyo,21,MENTA)
			linea(Vector2(32,174),Vector2(33+350*pulso/0.74,174),ORO,6)
