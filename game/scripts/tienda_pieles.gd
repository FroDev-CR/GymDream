extends RefCounted

const Pieles = preload("res://scripts/pieles.gd")
const T = preload("res://scripts/ui_theme.gd")
const Content = preload("res://scripts/content.gd")
var ui
var g
var panel: Panel
var pieza: String
var tipo: String
var muestra: Panel
const POR_PAGINA = 12
var opciones := {}
var pagina := 0
var contador: Label
var anterior: Button
var siguiente: Button
var tinta: Shader
var actual: String
var aplicar: Button
var vender: Button
var titulo: Label
var aviso: Label
var saldo: Label
var confirma := false
var objetivo: int

func _crear():
	panel = ui.ventana("Acabados",Vector2(608,480),"star")
	titulo = ui.label(panel,"",Vector2(20,70),19,T.INK,368)
	saldo = ui.label(panel,"",Vector2(393,72),15,T.ACCENT,194)
	saldo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	muestra = ui.panel(panel,Vector2(18,106),Vector2(262,264),T.CARD)
	tinta = Shader.new()
	tinta.code = """
shader_type canvas_item;
uniform vec4 tinte : source_color;
uniform float escala;
void fragment(){
	vec2 borde = abs(UV - vec2(.5)) - vec2(.37);
	float d = length(max(borde,vec2(0.))) + min(max(borde.x,borde.y),0.) - .13;
	vec3 mapa = texture(TEXTURE,UV*escala+vec2(.017)).rgb;
	vec3 grano = clamp((mapa-vec3(.84))*2.2+vec3(.9),vec3(.4),vec3(1.1));
	COLOR = vec4(tinte.rgb*grano,1.-smoothstep(-.015,.005,d));
}
"""
	var indice = 0
	for id in Pieles.FICHAS:
		var casilla = indice%POR_PAGINA
		var pos = Vector2(294+76*(casilla%4),105+76*floori(casilla/4.0))
		var b = ui.button(panel,"",pos,Vector2(68,68),_escuchar_muestra.bind(id))
		var ficha = Pieles.FICHAS[id]
		var chip = TextureRect.new()
		chip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(chip)
		chip.position = Vector2(4,4)
		chip.size = Vector2(60,60)
		if id=="":
			chip.texture = load(ui.ICON_DIR+"return.png")
			chip.modulate = T.ACCENT
			chip.position = Vector2(13,23)
			chip.size = Vector2(32,32)
		else:
			chip.texture = ficha.mapa
			var mat = ShaderMaterial.new()
			mat.shader = tinta
			mat.set_shader_parameter("tinte",Color(ficha.tinte))
			mat.set_shader_parameter("escala",0.235 if ficha.mapa in [Pieles.A.MARMOL,Pieles.A.LAJA] else 0.53)
			chip.material = mat
		var placa = Panel.new()
		placa.add_theme_stylebox_override("panel",ui.style(Color("183832eb"),6))
		placa.position = Vector2(14,42)
		placa.size = Vector2(40,20)
		placa.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(placa)
		var precio = ui.label(placa,str(ficha.precio),Vector2(0,1),14,T.ON_ACCENT,40)
		precio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var marca = TextureRect.new()
		marca.texture = load(ui.ICON_DIR+"checkmark.png")
		marca.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		marca.size = Vector2(14,14)
		marca.position = Vector2(13,3)
		marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		placa.add_child(marca)
		opciones[id] = {"b":b,"chip":chip,"placa":placa,"precio":precio,"marca":marca,"pagina":floori(indice/float(POR_PAGINA))}
		indice += 1
	anterior = ui.set_icon(ui.button(panel,"",Vector2(294,334),Vector2(77,37),_pasar.bind(-1)),"arrowLeft",16)
	siguiente = ui.set_icon(ui.button(panel,"",Vector2(513,334),Vector2(77,37),_pasar.bind(1)),"arrowRight",16)
	for flecha in [anterior,siguiente]: flecha.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	anterior.accessibility_name = "Página anterior"
	siguiente.accessibility_name = "Página siguiente"
	contador = ui.label(panel,"",Vector2(373,342),16,T.ACCENT,138)
	contador.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso = ui.label(panel,"",Vector2(20,387),14,T.MUTED,568)
	vender = ui.button(panel,"",Vector2(20,419),Vector2(208,43),_vender)
	aplicar = ui.button(panel,"",Vector2(242,419),Vector2(346,43),_aplicar,true)
	panel.visibility_changed.connect(_limpiar)

func _escuchar_muestra(id: String):
	if comprobar() and id!=actual: g.gym_audio.cue("muestra")
	elegir(id)

func _pasar(paso: int):
	g.gym_audio.cue("pagina")
	var ids = opciones.keys()
	var index = clampi((pagina+paso)*POR_PAGINA,0,ids.size()-1)
	elegir(ids[index])

func _limpiar():
	if panel.visible: return
	if is_instance_valid(ui.piece_controls) and ui.piece_controls.is_inside_tree():
		ui.piece_controls.refresh()
	for hijo in muestra.get_children(): hijo.queue_free()

func abrir(interfaz):
	ui = interfaz
	g = ui.game
	pieza = g.clave_pieza()
	if pieza=="": return
	if not is_instance_valid(panel): _crear()
	objetivo = g.ghost.get_instance_id() if pieza=="nueva" else 0
	var item = g._item_by_id(g.selected_item_id)
	if pieza.begins_with("paseo:"):
		var exterior = g.frente[ui.exterior.elegido]
		tipo = "exterior:"+exterior
		titulo.text = g.Frente.PIEZAS[exterior].nombre
	else:
		tipo = "partition" if g.muro_base!="" else (g.selected_decor if pieza=="nueva" else (pieza if g.fixture_nodes.has(pieza) else item.kind))
		titulo.text = Content.construction_spec(tipo).get("name",tipo)
	if g.muro_base!="": titulo.text = "Perímetro de la planta" if g.perimetro_entero else "Pared "+g.muro_base.to_lower()
	if tipo=="treadmill" and pieza!="treadmill": titulo.text = "Caminadora"
	if tipo=="bike":
		var modelo = g.selected_model if pieza=="nueva" else item.get("model","kora")
		tipo = "bike:"+modelo
		titulo.text = Content.bike(modelo).name
	ui.ajustar_linea(titulo,324,19)
	ui.abrir_ventana(panel)
	ui.toast_panel.hide()
	panel.move_to_front()
	elegir(g.acabado_actual())

func comprobar() -> bool:
	if not is_instance_valid(panel) or not panel.visible: return false
	if pieza!=g.clave_pieza() or (pieza=="nueva" and objetivo!=g.ghost.get_instance_id()):
		panel.hide()
		return false
	return true

func elegir(id: String):
	if not comprobar(): return
	actual = id
	pagina = opciones[id].pagina
	confirma = false
	for hijo in muestra.get_children():
		hijo.hide()
		hijo.queue_free()
	ui._preview(muestra,Vector2(7,7),Vector2(248,250),tipo,id)
	_refrescar()

func _refrescar():
	var equipado = g.acabado_actual()
	saldo.text = "%d monedas"%g.coins
	var paginas = ceili(opciones.size()/float(POR_PAGINA))
	contador.text = "%d / %d"%[pagina+1,paginas]
	anterior.disabled = pagina==0
	siguiente.disabled = pagina==paginas-1
	for id in opciones:
		var ficha = opciones[id]
		var b = ficha.b
		b.visible = ficha.pagina==pagina
		if not b.visible: continue
		var activo = id==equipado
		var comprado = id=="" or g.cosmetics.disenos.has(id)
		ficha.precio.visible = not comprado
		ficha.placa.visible = id!="" or activo
		ficha.marca.visible = comprado
		ficha.placa.position = Vector2(39,5) if comprado else Vector2(14,42)
		ficha.placa.size = Vector2(24,22) if comprado else Vector2(40,20)
		ficha.marca.position = Vector2(5,4)
		ficha.placa.add_theme_stylebox_override("panel",ui.style(T.ACCENT if activo else Color("183832e0"),6,T.GOLD if activo else Color.TRANSPARENT,2 if activo else 0))
		b.accessibility_name = Pieles.FICHAS[id].nombre
		b.accessibility_description = "En uso" if activo else ("Disponible" if comprado else "%d monedas"%Pieles.FICHAS[id].precio)
		b.add_theme_stylebox_override("normal",ui.style(T.CARD,11,T.ACCENT if id==actual else T.BORDER,4 if id==actual else 1))
		b.add_theme_stylebox_override("hover",ui.style(T.CARD,11,T.ACCENT if id==actual else T.GOLD,4))
		b.add_theme_stylebox_override("pressed",ui.style(T.CHIP,11,T.ACCENT,4))
		b.add_theme_stylebox_override("focus",ui.style(Color.TRANSPARENT,11,T.GOLD,1))
	var precio = Pieles.FICHAS[actual].precio
	var propio = actual=="" or g.cosmetics.disenos.has(actual)
	var ocupado = g.diseno_ocupado(actual)
	var falta = precio-g.coins
	vender.visible = propio and actual!=""
	vender.disabled = ocupado
	vender.text = "En otra pieza" if ocupado and actual!=equipado else "En uso" if ocupado else ("Confirmar venta" if confirma else "Vender")+" · +%d"%floori(precio*g.SELL_REFUND_RATE)
	var uniforme = actual==equipado and g.conjunto.values().all(func(p): return g.cosmetics.acabado(str(p.uid))==actual)
	if g.perimetro_entero:
		uniforme = g.Room.NORMALES.keys().all(func(lado): return g.cosmetics.acabado("perimetro:%d:%s"%[g.active_floor,lado])==actual)
	aplicar.disabled = uniforme or (not propio and falta>0)
	aplicar.text = "Ya está aplicado" if uniforme else ("Aplicar gratis" if propio else "Comprar y aplicar · %d"%precio)
	if not propio and falta>0: aplicar.text = "Faltan %d monedas"%falta
	aviso.text = "Una compra para todas tus piezas. El equipo se paga por separado."
	if propio: aviso.text = "El cambio solo afecta a esta pieza. Podés volver al original gratis."
	if actual=="": aviso.text = "Volvé al aspecto original sin perder los acabados que compraste."
	if vender.visible and ocupado: aviso.text = "Para venderlo, quitá el acabado de tus piezas y del inventario."
	if not g.conjunto.is_empty(): aviso.text = "Se aplicará a las %d piezas seleccionadas."%g.conjunto.size()
	if g.perimetro_entero: aviso.text = "Se aplicará a los cuatro lados de esta planta."
	if confirma: aviso.text = "Al vender perdés el diseño. Recuperás la mitad de su precio."
	ui.ajustar_linea(aviso,566,14)
	ui.ajustar_textos()

func _aplicar():
	if not comprobar() or aplicar.disabled: return
	if g.aplicar_diseno(actual):
		panel.hide()
		ui.toast("Acabado aplicado. Lo podés reutilizar gratis.")

func _vender():
	if not comprobar() or vender.disabled: return
	if not confirma:
		confirma = true
		_refrescar()
	elif g.vender_diseno(actual):
		elegir(g.acabado_actual())
		ui.toast("Vendiste el diseño y recuperaste la mitad de su precio.")
