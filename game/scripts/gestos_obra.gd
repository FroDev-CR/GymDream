extends Node

# Hijo del juego, recibe los gestos del mundo antes que el manejador general
# y después de los controles GUI. Godot también emula ratón desde el tacto.
var g
var puntos := {}
var origen := Vector2.ZERO
var arrastre := false
var fijado := false
var destino := Vector2i(-1,-1)
const RATON := -10
const UMBRAL := 10.0

func activo() -> bool:
	return g.build_mode and g.selected_decor in ["partition","glass_wall","door","reloj","letrero","wall_mirror"] and not g.dragging_object

func reiniciar():
	puntos.clear()
	arrastre = false
	fijado = false
	destino = Vector2i(-1,-1)

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT: puntos.clear()

func _input(e):
	if not activo(): return
	# Un segundo dedo incluso sobre un botón anula el toque anterior.
	if e is InputEventScreenTouch:
		if e.pressed and not puntos.is_empty(): arrastre = true
		if not e.pressed: _limpiar.call_deferred(e.index,puntos.get(e.index))
	elif e is InputEventMouseButton and not e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		_limpiar.call_deferred(RATON,puntos.get(RATON))

func _limpiar(id, pos):
	if puntos.get(id)==pos: puntos.erase(id)

func _unhandled_input(e):
	if not activo(): return
	if g.ui.drawer.visible or not g.ui.piece_controls.visible or g.ui.ventanas.any(func(v): return v.visible):
		if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouse:
		if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT: return
		if e.device!=InputEvent.DEVICE_ID_EMULATION:
			if e is InputEventMouseButton: pulsar(RATON,e.position,e.pressed,e.canceled)
			elif puntos.has(RATON): mover(RATON,e.position)
			elif not fijado and puntos.is_empty():
				if g.selected_decor in g.Murales.TIPOS:
					g.apuntar_mural(e.position)
					get_viewport().set_input_as_handled()
					return
				var casilla = celda(e.position) if g.selected_decor=="door" else g._cell(g._floor_position(e.position))
				if casilla!=g.ghost_cell or not g.ghost.visible: g._update_ghost(casilla)
	elif e is InputEventScreenTouch: pulsar(e.index,e.position,e.pressed,e.canceled)
	elif e is InputEventScreenDrag: mover(e.index,e.position)
	else: return
	get_viewport().set_input_as_handled()

func celda(pos: Vector2) -> Vector2i:
	if not g.desplazando and (g.selected_decor=="door" or g.trazando()):
		var pieza = g._item_by_id(g._item_at(pos))
		if pieza.get("kind","") in g.Arquitectura.MUROS:
			return Vector2i(pieza.x,pieza.y)
	return g._cell(g._floor_position(pos))

func pulsar(id: int, pos: Vector2, pulsado: bool, cancelado := false):
	if pulsado:
		if puntos.is_empty():
			origen = pos
			arrastre = false
		else: arrastre = true
		puntos[id] = pos
		return
	if not puntos.has(id): return
	puntos.erase(id)
	if cancelado or arrastre or not puntos.is_empty() or origen.distance_to(pos)>UMBRAL: return
	if g.selected_decor in g.Murales.TIPOS:
		fijado = true
		g.apuntar_mural(pos)
		destino = g.ghost_cell
		g.gym_audio.cue("tomar" if g.ghost_valid else "bloqueado")
		return
	var casilla = celda(pos)
	if not g.astar.is_in_boundsv(casilla): return
	if g.trazando() and g.inicio_muro.x<0:
		g._trazar_muro(casilla)
		return
	fijado = true
	g._update_ghost(casilla)
	destino = g.ghost_cell
	g.gym_audio.cue("tomar" if g.ghost_valid else "bloqueado")
	g.ui.refresh()

func mover(id: int, pos: Vector2):
	if not puntos.has(id): return
	var anterior = puntos[id]
	puntos[id] = pos
	if puntos.size()==2:
		var otro = puntos.values()[0] if puntos.keys()[1]==id else puntos.values()[1]
		g.zoom((anterior.distance_to(otro)-pos.distance_to(otro))*0.012,(pos+otro)*0.5)
	elif puntos.size()==1:
		if origen.distance_to(pos)>UMBRAL: arrastre = true
		if arrastre: g._pan_pixels(pos-anterior)

func confirmar():
	if not activo() or not fijado or not g.ghost_valid: return
	var fin = destino
	g._place(fin)
	if g.inicio_muro.x<0 and g.trazando():
		reiniciar()
		g.ui.refresh()

func deshacer():
	if not activo(): return
	reiniciar()
	g.giro_manual = Vector2i(-1,-1)
	g.inicio_muro = Vector2i(-1,-1)
	g.celdas_muro.clear()
	g.ghost.hide()
	g.ghost_valid = false
	g._refresh_footprint_preview()
	g.ui.refresh()
