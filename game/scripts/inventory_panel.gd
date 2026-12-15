extends Control

const Tarjetas = preload("res://scripts/tarjetas.gd")
const PAGINA = 6
var pagina = 0
var total: Label
var anterior: Button
var siguiente: Button

const Content = preload("res://scripts/content.gd")
var ui
var lista: GridContainer

func construir(interfaz, padre):
	ui = interfaz
	padre.add_child(self)
	ui.game.reward_granted.connect(func(_premio): if is_visible_in_tree(): actualizar())
	position = Vector2(20,76)
	size = Vector2(558,545)
	lista = GridContainer.new()
	lista.columns = 3
	lista.position = Vector2(4,20)
	lista.add_theme_constant_override("h_separation",10)
	lista.add_theme_constant_override("v_separation",12)
	add_child(lista)
	anterior = ui.set_icon(ui.button(self,"",Vector2(122,470),Vector2(52,45),pasar.bind(-1),true),"arrowLeft",18)
	siguiente = ui.set_icon(ui.button(self,"",Vector2(381,470),Vector2(52,45),pasar.bind(1),true),"arrowRight",18)
	total = ui.parrafo(self,"",Vector2(176,470),Vector2(202,45),16,ui.accent)
	hide()

func pasar(delta):
	pagina += delta
	actualizar()

func actualizar():
	for hijo in lista.get_children():
		lista.remove_child(hijo)
		hijo.queue_free()
	var items = ui.game.inventory
	var paginas = maxi(1,ceili(items.size()/float(PAGINA)))
	pagina = clampi(pagina,0,paginas-1)
	anterior.visible = paginas>1
	siguiente.visible = paginas>1
	anterior.disabled = pagina==0
	siguiente.disabled = pagina==paginas-1
	total.text = "Página %d de %d"%[pagina+1,paginas] if paginas>1 else ""
	if items.is_empty():
		ui.parrafo(lista,"Guardá un objeto para verlo acá.",Vector2.ZERO,Vector2(530,80),17,ui.ink).custom_minimum_size = Vector2(530,80)
	for i in range(pagina*PAGINA,mini(items.size(),(pagina+1)*PAGINA)):
		var lote = items[i]
		var tipo = lote.kind
		var exterior = tipo.begins_with("exterior:")
		var nombre = ui.game.Frente.PIEZAS[tipo.trim_prefix("exterior:")].nombre if exterior else Content.FURNITURE[tipo].name
		var equipo = tipo in Content.MACHINE_KINDS
		var estilo = lote.get("estilo","")
		if equipo: nombre = Content.nombre_equipo(tipo,lote.model)
		var detalle = "Estado %d %%"%roundi(lote.condition) if equipo else lote.source
		if estilo!="": detalle += "\n"+ui.game.cosmetics.Pieles.FICHAS[estilo].nombre
		var modelo = "bike:"+lote.model if tipo=="bike" else tipo
		var tarjeta = Tarjetas.crear(ui,lista,{"titulo":nombre,"detalle":detalle,"etiqueta":"× %d"%lote.count,
			"color":Color("a9cfd6") if equipo else Color("a9bc7e"),"boton":"Colocar","nota":lote.source,
			"accion":ui.game.iniciar_desde_inventario.bind(i),"dibujo":_vista.bind(modelo,estilo)})
		tarjeta.custom_minimum_size = Tarjetas.TAMANO

func _vista(lienzo,tipo,estilo):
	ui._preview(lienzo,Vector2.ZERO,lienzo.size,tipo,estilo)
