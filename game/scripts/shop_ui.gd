extends RefCounted

# Style categories of the catalog (upholstery, walls, floors, Vale's uniform
# and signs): cosmetics by slot, with a color preview and one action per item
# (buy, equip or remove). The included finishes and the per-tile floor tools
# sit under the cards of their category. Uses ui.gd's style helpers.

const ClubArt = preload("res://scripts/club_art.gd")
const UITheme = preload("res://scripts/ui_theme.gd")
const Content = preload("res://scripts/content.gd")
const MAX_ITEMS = 3
const CARD_TOP = 40
const CARD_SIZE = Vector2(183,226)

var ui
var game
var root: Control
var desplazable: ScrollContainer
var cards: Array = []
var base_finishes: Control
var base_floors: Control
var tile_tools: Control
var slot = "upholstery"
var seccion := "Todos"
var filtros := {}
var page = 0
var vacio: Label
var page_label: Label
var previous_button: Button
var next_button: Button

func build(owner_ui, parent: Control, at: Vector2) -> Control:
	ui = owner_ui
	game = owner_ui.game
	root = Control.new()
	root.position = at
	root.size = Vector2(600,410)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(root)
	for texto in ["Todos","Lo que tengo","Comprar"]:
		var pos = {"Todos":16,"Lo que tengo":112,"Comprar":246}
		filtros[texto] = ui.button(root,texto,Vector2(pos[texto],0),Vector2(126 if texto=="Lo que tengo" else 88,34),func(): filtrar(texto))
	previous_button = ui.set_icon(ui.button(root,"",Vector2(404,0),Vector2(40,34),func(): turn_page(-1)),"arrowLeft",14)
	page_label = ui.label(root,"",Vector2(446,8),13,ui.muted,92)
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next_button = ui.set_icon(ui.button(root,"",Vector2(540,0),Vector2(40,34),func(): turn_page(1)),"arrowRight",14)
	var scroll = ScrollContainer.new()
	scroll.position = Vector2(0,40)
	scroll.size = Vector2(594,408)
	desplazable = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var contenido = Control.new()
	contenido.custom_minimum_size = Vector2(563,930)
	scroll.add_child(contenido)
	for i in range(MAX_ITEMS):
		var index = i
		var card = preload("res://scripts/tarjetas.gd").crear(ui,contenido,{"accion":func(): _act(index)})
		card.position = Vector2(16+i*187,0)
		var swatch = ClubArt.place(card,Vector2(5,5),Vector2(165,80),ClubArt.Face.SAMPLE,Color("c6a269"),"upholstery|c99a3e")
		var partes = card.get_meta("partes")
		cards.append({"card":card,"swatch":swatch,"name":partes.titulo,"status":partes.detalle,"action":partes.boton,"id":""})
	vacio = ui.label(root,"",Vector2(18,105),17,ui.muted,554)
	vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	base_finishes = _options(contenido,"Acabados incluidos",212)
	base_floors = _options(contenido,"Suelo base incluido",212)
	tile_tools = _options(contenido,"Losetas por casilla",455)
	root.visible = false
	return root

func _options(contenido: Control,title: String, top: float) -> Control:
	var options = Control.new()
	options.position = Vector2(17,top)
	options.size = Vector2(562,58)
	options.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenido.add_child(options)
	ui.label(options,title,Vector2.ZERO,13,ui.muted)
	return options

# Alto donde empieza, debajo de las subpestañas de Interior.
func ubicar(y: float):
	root.position.y = y
	desplazable.size.y = 500.0-y

func select_slot(id: String):
	slot = id
	seccion = "Todos"
	page = 0
	refresh()

func filtrar(texto: String):
	seccion = texto
	page = 0
	refresh()

func articulos() -> Array:
	var lista = Content.cosmetics_in(slot)
	if seccion=="Todos": return lista
	return lista.filter(func(item): return game.cosmetics.owns(item.id)==(seccion=="Lo que tengo"))

func turn_page(direction: int):
	var pages = maxi(1,ceili(float(articulos().size())/float(MAX_ITEMS)))
	page = clampi(page+direction,0,pages-1)
	refresh()

func refresh():
	if not root.visible: return
	base_finishes.visible = slot=="upholstery"
	base_floors.visible = slot=="floor"
	tile_tools.visible = slot=="floor"
	for texto in filtros: ui.select_tab(filtros[texto],texto==seccion)
	var items = articulos()
	vacio.visible = items.is_empty()
	vacio.text = "Todavía no tenés estilos de esta categoría." if seccion=="Lo que tengo" else "Ya tenés todos los estilos de esta categoría."
	var pages = maxi(1,ceili(float(items.size())/float(MAX_ITEMS)))
	page = clampi(page,0,pages-1)
	page_label.text = "Página "+str(page+1)+"/"+str(pages)
	previous_button.disabled = page==0
	next_button.disabled = page>=pages-1
	for i in range(cards.size()):
		var entry = cards[i]
		entry.card.visible = page*MAX_ITEMS+i<items.size()
		if not entry.card.visible: continue
		var item = items[page*MAX_ITEMS+i]
		entry.id = str(item.id)
		var motif = slot+"|"+str(item.color)
		if entry.swatch.motif!=motif or entry.id!=entry.get("drawn_id",""):
			entry.drawn_id = entry.id
			entry.swatch.motif = motif
			entry.swatch.tint = Color("91b59f") if i==0 else (Color("d9b077") if i==1 else Color("d4a895"))
			entry.swatch.queue_redraw()
		entry.name.text = str(item.name)
		ui.ajustar_linea(entry.name,164,15)
		var owned = game.cosmetics.owns(item.id)
		var equipped = game.cosmetics.is_equipped(item.id,game.active_floor)
		var locked = int(item.level)>game.sim.level
		entry.status.text = "Equipado" if equipped else ("Tuyo · equipalo gratis" if owned else ("Se desbloquea en el nivel "+str(item.level) if locked else "Disponible"))
		entry.action.text = "Quitar" if equipped else ("Equipar" if owned else ("Nivel "+str(item.level) if locked else "Comprar · "+str(item.price)))
		entry.action.disabled = not owned and (locked or game.coins<int(item.price))

func _act(index: int):
	var id = str(cards[index].id)
	if id.is_empty(): return
	if game.cosmetics.is_equipped(id,game.active_floor): game.unequip_cosmetic(Content.cosmetic(id).slot)
	elif game.cosmetics.owns(id): game.equip_cosmetic(id)
	else: game.buy_cosmetic(id)
