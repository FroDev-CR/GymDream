extends RefCounted

# Cuatro golpes en medio segundo. Cada grupo de paneles se asienta
# coincidiendo con un golpe, sin alterar la huella ni el guardado.
const PASO := 0.145
const GOLPES := 4

static func montar(piezas: Array, audio: Node):
	if piezas.is_empty(): return
	var golpes = mini(GOLPES,piezas.size())
	for i in piezas.size():
		var nodo: Node3D = piezas[i]
		var grupo = floori(i*float(golpes)/piezas.size())
		var anim = nodo.create_tween()
		nodo.scale.y = 0.035
		if grupo>0: anim.tween_interval(grupo*PASO)
		anim.tween_property(nodo,"scale:y",1.0,0.125).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		anim.tween_property(nodo,"scale:y",0.976,0.045)
		anim.tween_property(nodo,"scale:y",1.0,0.055)
	ritmo(audio,GOLPES if piezas.size()==1 else golpes)

static func ritmo(audio: Node, cantidad: int):
	if not audio.is_inside_tree(): return
	var anterior = audio.get_meta("ritmo_obra",null) if audio.has_meta("ritmo_obra") else null
	if anterior is Tween and anterior.is_valid(): anterior.kill()
	var secuencia = audio.create_tween()
	audio.set_meta("ritmo_obra",secuencia)
	for i in cantidad:
		secuencia.tween_interval(0.11 if i==0 else PASO)
		secuencia.tween_callback(audio.cue.bind("place"))

# Barrido sólo en las cuatro hileras nuevas de la planta visible.
static func terreno(game, fondo: bool):
	var tamano = Vector2(game.grid_size())*0.5
	var centro = game.centro_local()+game.floor_offset(game.active_floor)
	var base = game.upper_deck if game.active_floor==1 else game.room_shell
	for i in GOLPES:
		var mat = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0,0.79,0.32,0)
		var pos = centro+Vector3.UP*0.091
		var medida = Vector3(tamano.x,0.006,0.48) if fondo else Vector3(0.48,0.006,tamano.y)
		if fondo: pos.z -= tamano.y*0.5-1.75+i*0.5
		else: pos.x += tamano.x*0.5-1.75+i*0.5
		var hilera = game.Art.box(base,pos-game.floor_offset(game.active_floor),medida,mat,0)
		var anim = hilera.create_tween()
		if i>0: anim.tween_interval(i*PASO)
		anim.tween_property(mat,"albedo_color:a",0.62,0.11)
		anim.tween_property(mat,"albedo_color:a",0.0,0.28)
		anim.tween_callback(hilera.queue_free)
	ritmo(game.gym_audio,GOLPES)
