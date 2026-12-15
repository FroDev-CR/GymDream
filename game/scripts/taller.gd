extends Control

var ui
var g
var reto
var marcas := {}
var revision := 0.0

func preparar(interfaz):
	ui = interfaz
	g = ui.game
	ui.root.add_child(self)
	ui.root.move_child(self,0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	reto = preload("res://scripts/reto_club.gd").new()
	reto.montar(ui)

func actualizar():
	var lista = {}
	if g.estado_cinta<=20 and not g.retirados.has("treadmill"): lista[-1] = true
	for p in g.decorations:
		if p.kind in g.Content.MACHINE_KINDS and p.get("condition",100)<=20: lista[int(p.uid)] = true
	for id in marcas.keys():
		if not lista.has(id):
			marcas[id].hide()
			marcas[id].queue_free()
			marcas.erase(id)
	for id in lista:
		if marcas.has(id): continue
		var b = ui.set_icon(ui.button(self,"",Vector2.ZERO,Vector2(44,44),reto.opciones.bind(id),true),"exclamation",26)
		b.add_theme_stylebox_override("normal",ui.style(Color("ba4731"),21,ui.UITheme.SURFACE,3))
		b.add_theme_stylebox_override("hover",ui.style(Color("df643e"),21,ui.UITheme.GOLD,3))
		b.add_theme_constant_override("icon_max_width",19)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = "Reparar "+g.Content.machine_name(g.pieza_taller(id).kind)
		marcas[id] = b

func _process(dt):
	visible = not (g.build_mode or g.nombre_pendiente or g.start_screen_open() or ui.drawer.visible or reto.visible or not g.inspected_person.is_empty() or ui.ventanas.any(func(p): return p.visible))
	if not visible: return
	revision -= dt
	if revision<=0:
		revision = 0.22
		actualizar()
	for id in marcas:
		var b = marcas[id]
		var p = g.pieza_taller(id)
		b.visible = not p.is_empty() and int(p.get("level",0))==g.active_floor and p.get("condition",100)<=20
		if not b.visible: continue
		var at = g._fixture_position("treadmill") if id==-1 else g._item_position(p)
		var alto = 1.95 if p.kind in ["jalon","polea","triceps","sentadilla","pectoral"] else (0.92 if p.kind in ["rower","peso_muerto","sumo","rumano","plano"] else 1.42)
		b.position = g.camera.unproject_position(at+Vector3.UP*alto)-Vector2(22,46+3*sin(Time.get_ticks_msec()*0.005))
