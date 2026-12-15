extends Control

const Art = preload("res://scripts/art.gd")
const Room = preload("res://scripts/room.gd")
const PIEZAS = {
	"planter":{"nombre":"Jardinera de flores","precio":65,"atractivo":3},
	"bench":{"nombre":"Banco de paseo","precio":95,"atractivo":4},
	"sign":{"nombre":"Cartel de bienvenida","precio":140,"atractivo":6},
	"speaker":{"nombre":"Parlante exterior","precio":165,"atractivo":3},
	"light":{"nombre":"Baliza cálida","precio":85,"atractivo":4}
}
# Cuartos de metro. Dos bandas delante de la entrada y otra paralela al
# costado derecho. Las rutas peatonales quedan fuera de esas bandas.
const INICIALES = {"5":"bench","6":"bench","7":"light","8":"light","9":"planter","10":"planter"}
const ORIGEN = [Vector2i(-20,24),Vector2i(-13,24),Vector2i(16,24),Vector2i(23,24),Vector2i(31,24),Vector2i(-12,15),Vector2i(13,15),Vector2i(-19,15),Vector2i(19,15),Vector2i(-6,24),Vector2i(9,24)]
const TAM = {"bench":Vector2(1.60,0.49),"planter":Vector2(1.38,0.68),"sign":Vector2(1.62,0.45),"light":Vector2(0.41,0.41),"speaker":Vector2(0.54,0.55)}
const Y = -0.274
var ui
var seccion
var g
var elegido := ""
var tipo := ""
var punto := Vector2i.ZERO
var giro := 0
var modelo: Node3D
var marca: MeshInstance3D
var valido := false
var desde := -1
var agarre := Vector2i.ZERO

static func original(i: int,extra: int) -> Dictionary:
	var p = ORIGEN[i]
	if i in [2,3,4,6,8]: p.x += extra
	return {"x":p.x,"z":p.y,"giro":0}

static func mundo(p):
	return Vector3(p.x*0.25,Y,p.y*0.25)

static func centro(d):
	return Vector2i(d.x,d.z)

static func area(k,p,r):
	var medidas = TAM[k] if r%2==0 else Vector2(TAM[k].y,TAM[k].x)
	return Rect2(Vector2(p)*0.25-medidas*0.5,medidas)

static func cabe(juego,k,p,r,omitir := "") -> bool:
	var a = area(k,p,r)
	var extra = (juego.grid_size().x-16)*0.5
	var franjas = [
		Rect2(-6.45,5.12,5.74,1.76),Rect2(1.48,5.12,7.31+extra,1.76),
		Rect2(-4.99,3.38,3.2,0.63),Rect2(2.39,3.38,2.65+extra,0.63),
		Rect2(6.14+extra,-3-juego.metros_fondo(),2.64,6+juego.metros_fondo())]
	if not franjas.any(func(b): return b.encloses(a)): return false
	for id in juego.pos_paseo:
		if id==omitir: continue
		var d = juego.pos_paseo[id]
		if a.grow(0.02).intersects(area(juego.frente[id],centro(d),d.giro)): return false
	return true

static func serie(juego):
	juego.frente = INICIALES.duplicate()
	juego.pos_paseo.clear()
	for id in INICIALES: juego.pos_paseo[id] = original(int(id),(juego.grid_size().x-16)*2)

static func leer(juego,data):
	var compras = data.get("exterior",{})
	var sitios = data.get("paseo",null)
	juego.frente.clear()
	juego.pos_paseo.clear()
	if not sitios is Dictionary: serie(juego)
	if not compras is Dictionary: return
	for id in compras:
		if not id is String or not id.is_valid_int() or str(int(id))!=id or int(id)<0: continue
		var k = compras[id]
		if not k is String or not PIEZAS.has(k): continue
		var d
		if sitios is Dictionary:
			d = sitios.get(id)
			if not d is Dictionary or not ["x","z","giro"].all(func(c): return d.get(c) is float or d.get(c) is int): continue
			d = {"x":int(d.x),"z":int(d.z),"giro":posmod(int(d.giro),4)}
		elif int(id)<5: d = original(int(id),(juego.grid_size().x-16)*2)
		else: continue
		if not cabe(juego,k,centro(d),d.giro): continue
		juego.frente[id] = k
		juego.pos_paseo[id] = d

func construir(interfaz,padre):
	ui = interfaz
	g = ui.game
	padre.add_child(self)
	position = Vector2(0,162)
	size = Vector2(595,358)
	seccion = preload("res://scripts/seccion_tarjetas.gd").new(self.ui,self,fichas)
	hide()

func fichas() -> Array:
	var lista = []
	for tipo in PIEZAS:
		var datos = PIEZAS[tipo]
		lista.append({"id":tipo,"titulo":datos.nombre,"detalle":"Atractivo +%d"%datos.atractivo,"boton":"Colocar · %d"%datos.precio,"activo":ui.game.coins>=datos.precio,"accion":func(): elegir(tipo),"dibujo":func(lienzo): ui._preview(lienzo,Vector2.ZERO,lienzo.size,"exterior:"+tipo)})
	return lista

func actualizar():
	if seccion: seccion.actualizar()

func seleccionar(id):
	g.select_item(-1)
	if not g.frente.has(id): return
	elegido = id
	g.gym_audio.cue("tomar")
	ui.refresh()

func limpiar():
	if is_instance_valid(modelo):
		modelo.hide()
		modelo.queue_free()
	if elegido!="" and g and g.nodos_paseo.has(elegido): g.nodos_paseo[elegido].show()
	modelo = null
	marca = null
	elegido = ""
	tipo = ""
	desde = -1
	agarre = Vector2i.ZERO
	valido = false

func precio():
	return 0 if elegido!="" or desde>=0 else PIEZAS[tipo].precio

func elegir(k,actual := "",lote := -1):
	if not PIEZAS.has(k): return
	if not g.build_mode: g.toggle_build_mode()
	if g.active_floor!=0: g.switch_floor(0)
	g.select_item(-1)
	ui.close_drawer()
	tipo = k
	desde = lote
	elegido = actual
	giro = 0
	var estilo = ""
	if actual!="":
		var d = g.pos_paseo[actual]
		punto = centro(d)
		giro = d.giro
		g.nodos_paseo[actual].hide()
		estilo = g.cosmetics.acabado("paseo:"+actual)
	else:
		if lote>=0: estilo = g.inventory[lote].get("estilo","")
		punto = Vector2i(-12,24)
		for z in [24,23,25,15,8,0,-8,-16,-24,-32,-40]:
			for x in range(-24,34+int((g.grid_size().x-16)*2)):
				if cabe(g,k,Vector2i(x,z),giro):
					punto = Vector2i(x,z)
					break
			if cabe(g,k,punto,giro): break
		g.camera.position = g.view_home+mundo(punto)+Vector3(1,0,0)
		g.camera.size = clampf(g.camera.size,6,9)
	modelo = crear(g.jardin,k)
	g.cosmetics.Pieles.aplicar(modelo,estilo)
	var pintura = Art.material(Color.WHITE).duplicate()
	pintura.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pintura.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marca = Art.box(modelo,Vector3.UP*0.013,Vector3(TAM[k].x+0.07,0.014,TAM[k].y+0.07),pintura,0.006)
	mostrar()
	ui.refresh()

func mostrar():
	modelo.position = mundo(punto)
	modelo.rotation.y = giro*PI/2
	valido = cabe(g,tipo,punto,giro,elegido)
	marca.material_override.albedo_color = Color("38b88fba") if valido else Color("e25741c9")
	ui.piece_controls.refresh()

func casilla(pixel):
	var pos = Plane(Vector3.UP,Y).intersects_ray(g.camera.project_ray_origin(pixel),g.camera.project_ray_normal(pixel))
	if pos==null: return Vector2i(1000,1000)
	return Vector2i(roundi(pos.x*4),roundi(pos.z*4))

func apuntar(pixel):
	var destino = casilla(pixel)+agarre
	if punto==destino: return
	punto = destino
	mostrar()

func iniciar_arrastre(id,pixel):
	elegir(g.frente[id],id)
	agarre = punto-casilla(pixel)
	g.dragging_object = true

func rotar(dir):
	if tipo!="":
		giro = posmod(giro+dir,4)
		mostrar()
	elif elegido!="":
		var d = g.pos_paseo[elegido]
		var nuevo = posmod(d.giro+dir,4)
		if not cabe(g,g.frente[elegido],centro(d),nuevo,elegido):
			ui.toast("No cabe al girar. Mové la pieza a una zona más amplia.")
			g.gym_audio.cue("bloqueado")
			return
		d.giro = nuevo
		g.nodos_paseo[elegido].rotation.y = nuevo*PI/2
		g._save()
	g.gym_audio.cue("giro")

func confirmar():
	if not g.build_mode or tipo=="" or not cabe(g,tipo,punto,giro,elegido) or g.coins<precio(): return
	var id = elegido
	if id=="":
		var i = 11
		while g.frente.has(str(i)): i += 1
		id = str(i)
		if desde>=0:
			if desde>=g.inventory.size(): return
			var lote = g.inventory[desde]
			if lote.kind!="exterior:"+tipo: return
			g.cosmetics.elegir("paseo:"+id,lote.estilo)
			lote.count -= 1
			if lote.count==0: g.inventory.remove_at(desde)
		else: g.coins -= precio()
	g.frente[id] = tipo
	g.pos_paseo[id] = {"x":punto.x,"z":punto.y,"giro":giro}
	limpiar()
	g.actualizar_frente()
	g.gym_audio.cue("madera")
	g._save()
	seleccionar(id)

func retirar(guardar):
	if tipo!="" or not g.frente.has(elegido): return
	var k = g.frente[elegido]
	if guardar:
		if not g._guardar_lote("exterior:"+k,"",1,100,"Del paseo",g.cosmetics.acabado("paseo:"+elegido)): return
		g.gym_audio.cue("guardar")
	else:
		g.coins += floori(PIEZAS[k].precio*g.SELL_REFUND_RATE)
		g.gym_audio.cue("coin")
	g.frente.erase(elegido)
	g.pos_paseo.erase(elegido)
	g.cosmetics.estilos.erase("paseo:"+elegido)
	limpiar()
	g.actualizar_frente()
	g._save()
	ui.refresh()

static func crear(padre,k):
	var raiz = Node3D.new()
	padre.add_child(raiz)
	var madera = Art.Acabados.madera(Color("ebceac"))
	var hierro = Art.Acabados.metal(Color("466960"))
	var sombra = preload("res://scripts/art_detail.gd")
	sombra.contact_shadow(raiz,TAM[k])
	match k:
		"planter":
			Room._planter(raiz,Vector3.ZERO,Vector2(1.36,0.66),1)
			for m in raiz.get_children():
				if m.position.y>0.17: m.set_meta("fijo",true)
			for lado in [-1,1]:
				Art.box(raiz,Vector3(lado*0.52,0.14,0),Vector3(0.055,0.27,0.675),hierro,0.01)
		"bench":
			Room._outdoor_bench(raiz,Vector3.ZERO,madera)
			for x in [-0.68,0.68]:
				Art.rod(raiz,Vector3(x,0.44,0.16),Vector3(x,0.59,0.16),0.022,hierro)
				Art.rod(raiz,Vector3(x,0.59,0.16),Vector3(x,0.59,-0.19),0.025,hierro)
		"light":
			Art.cylinder(raiz,Vector3.UP*0.05,0.2,0.10,hierro)
			Art.cylinder(raiz,Vector3.UP*0.52,0.092,0.98,hierro)
			Art.cylinder(raiz,Vector3.UP*1.08,0.138,0.26,Art.screen_material(Color("ffdc91")))
			for h in [0.94,1.22]: Art.cylinder(raiz,Vector3.UP*h,0.171,0.054,hierro)
			Art.cylinder(raiz,Vector3.UP*1.29,0.2,0.10,hierro,0.075)
		"sign":
			for x in [-0.48,0.48]:
				Art.box(raiz,Vector3(x,0.62,0),Vector3(0.09,1.24,0.09),madera)
				Art.box(raiz,Vector3(x,0.06,0),Vector3(0.21,0.12,0.41),hierro)
			Art.box(raiz,Vector3.UP*1.1,Vector3(1.6,0.58,0.14),madera)
			Art.box(raiz,Vector3.UP*1.1,Vector3(1.52,0.49,0.16),Art.material(Color("214841"))).set_meta("fijo",true)
			var texto = Label3D.new()
			texto.double_sided = false
			texto.text = "BIENVENIDOS"
			texto.font = preload("res://assets/fonts/Fredoka.ttf")
			texto.font_size = 68
			texto.pixel_size = 0.0029
			texto.outline_size = 0
			texto.position = Vector3(0,1.1,0.083)
			raiz.add_child(texto)
		"speaker":
			Art.cylinder(raiz,Vector3.UP*0.43,0.045,0.86,hierro)
			Art.cylinder(raiz,Vector3.UP*0.05,0.25,0.10,hierro)
			var caja = Art.box(raiz,Vector3.UP*1.14,Vector3(0.46,0.67,0.33),hierro)
			for y in [-0.12,0.15]:
				var cono = Art.cylinder(caja,Vector3(0,y,0.17),0.13 if y<0 else 0.08,0.035,Art.material(Color("293632")))
				cono.rotation.x = PI/2
				Art.cylinder(cono,Vector3.UP*0.022,0.043,0.015,Art.material(Color("d4c2a3")))
	return raiz
