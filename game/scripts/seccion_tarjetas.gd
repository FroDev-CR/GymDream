extends RefCounted

# Una sección del catálogo hecha de fichas (ver tarjetas.gd): tres tarjetas
# por fila con desplazamiento. Las fichas con "grupo" van bajo su título. `fuente` devuelve la lista de fichas de ahora.

const Tarjetas = preload("res://scripts/tarjetas.gd")
const PASO = Vector2(187,214)
const ALTO_TITULO = 30.0
const UITheme = preload("res://scripts/ui_theme.gd")

var ui
var grupo: Control
var fuente: Callable
var lista: Control
var tarjetas: Dictionary = {}
var orden: Array = []
var titulos: Array = []

func _init(interfaz, padre: Control, fichas: Callable):
	ui = interfaz
	grupo = padre
	fuente = fichas
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grupo.add_child(scroll)
	scroll.position = Vector2(16,4)
	scroll.size = Vector2(572,grupo.size.y+92)
	lista = Control.new()
	lista.custom_minimum_size.x = 551
	scroll.add_child(lista)
	actualizar()

func actualizar():
	var fichas: Array = fuente.call()
	var ids = fichas.map(func(ficha): return str(ficha.id))
	if ids!=orden: _armar(fichas,ids)
	else:
		for ficha in fichas: Tarjetas.actualizar(ui,tarjetas[str(ficha.id)],ficha)

func _armar(fichas: Array, ids: Array):
	for nodo in tarjetas.values()+titulos: nodo.queue_free()
	tarjetas = {}
	titulos = []
	orden = ids
	var grupo_actual = ""
	var columna = 0
	var y = 0.0
	for i in fichas.size():
		var nuevo = str(fichas[i].get("grupo",""))
		if nuevo!=grupo_actual:
			if columna>0: y += PASO.y
			columna = 0
			grupo_actual = nuevo
			_titulo(nuevo,y)
			y += ALTO_TITULO
		elif columna==3:
			columna = 0
			y += PASO.y
		var card = Tarjetas.crear(ui,lista,fichas[i])
		card.position = Vector2(columna*PASO.x,y)
		tarjetas[ids[i]] = card
		columna += 1
	lista.custom_minimum_size.y = y+(PASO.y-10 if columna>0 else 0.0)

# Nombre del grupo con una línea hasta el borde.
func _titulo(texto: String, y: float):
	var fila = Control.new()
	fila.position = Vector2(0,y)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lista.add_child(fila)
	titulos.append(fila)
	var nombre: Label = ui.label(fila,texto,Vector2(2,2),16,UITheme.ACCENT)
	var linea = ColorRect.new()
	linea.color = Color(UITheme.BORDER,0.5)
	linea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linea.position = Vector2(nombre.get_minimum_size().x+14,13)
	linea.size = Vector2(549-linea.position.x,1)
	fila.add_child(linea)
