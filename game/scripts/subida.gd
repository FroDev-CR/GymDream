extends RefCounted

# Camino para subirse a una máquina sin atravesarla: desde donde la persona
# llegó, por el costado libre, hasta quedar a la altura de su puesto. Se
# calcula una sola vez por subida; para bajarse se recorre al revés.

# Distancia al asiento desde la que se pasa la pierna al otro lado.
const PASAR_PIERNA = 0.44
const VELOCIDAD = 0.85
# Con más desvío que este se gira en el sitio antes de seguir caminando.
const DESVIO = 0.6
const PROHIBIDO = 1000

# `celdas` son las que ocupa la máquina, `medio` la mitad de su huella sin
# girar (ancho y fondo) y `acceso` y `puesto` los extremos del camino.
static func camino(game, celdas: Array, centro: Vector3, giros: int, medio: Vector2, acceso: Vector3, puesto: Vector3, sentado: bool) -> Array:
	var angulo = float(giros)*PI/2.0
	var desde = (acceso-centro).rotated(Vector3.UP,-angulo)
	var hasta = (puesto-centro).rotated(Vector3.UP,-angulo)
	# Las que se usan de pie se abordan de frente por el lado del usuario.
	if not sentado and desde.z>medio.y: return [acceso,puesto]
	var cerca = 1.0 if desde.x>=0.0 else -1.0
	var lados = [cerca] if absf(desde.x)>medio.x else [cerca,-cerca]
	var mejor = cerca
	var estorbos = INF
	for lado in lados:
		var borde = lado*(medio.x+0.25)
		var cuenta = _estorbos(game,celdas,centro,angulo,[desde,Vector3(borde,0,desde.z),Vector3(borde,0,hasta.z)])
		if cuenta<estorbos:
			mejor = lado
			estorbos = cuenta
	# Entre dos máquinas pegadas se pasa justo por la línea que las separa.
	var carril = mejor*(medio.x+(0.25 if estorbos==0 else 0.0))
	var puntos = [desde,Vector3(carril,0,desde.z),Vector3(carril,0,hasta.z)]
	if sentado: puntos.append(Vector3(mejor*PASAR_PIERNA,0,hasta.z))
	var ruta = [acceso]
	for punto in puntos.slice(1):
		var lugar = centro+punto.rotated(Vector3.UP,angulo)
		lugar.y = acceso.y
		if lugar.distance_to(ruta[-1])>0.03: ruta.append(lugar)
	ruta.append(puesto)
	return ruta

# Casillas ocupadas por otros muebles a lo largo del camino; la propia
# máquina y las paredes lo descartan.
static func _estorbos(game, celdas: Array, centro: Vector3, angulo: float, puntos: Array) -> int:
	var nivel = game.floor_of(centro)
	var mapa = game.navigation(nivel)
	var vistas = {}
	for i in range(1,puntos.size()):
		var pasos = maxi(1,ceili(puntos[i].distance_to(puntos[i-1])/0.2))
		for n in pasos+1:
			vistas[game._cell(centro+puntos[i-1].lerp(puntos[i],float(n)/pasos).rotated(Vector3.UP,angulo))] = true
	var cuenta = 0
	for celda in vistas:
		if celda in celdas or not mapa.is_in_boundsv(celda): cuenta += PROHIBIDO
		elif mapa.is_point_solid(celda): cuenta += 1
	return cuenta

static func largo(ruta: Array) -> float:
	var total = 0.0
	for i in range(1,ruta.size()): total += ruta[i].distance_to(ruta[i-1])
	return total

# Tramo en el que se está a `avance` metros del inicio, yendo hacia el
# puesto (sentido 1) o volviendo (-1).
static func tramo(ruta: Array, avance: float, sentido: float) -> Dictionary:
	var inicio = 0.0
	for i in range(1,ruta.size()):
		var fin = inicio+ruta[i].distance_to(ruta[i-1])
		if i==ruta.size()-1 or (avance<fin-0.0001 if sentido>0.0 else avance<=fin+0.0001):
			return {"indice":i,"inicio":inicio,"fin":fin,"rumbo":(ruta[i]-ruta[i-1])*sentido}
		inicio = fin
	return {}
