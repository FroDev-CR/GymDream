extends RefCounted

# La tarjeta única de la tienda: todo lo que se ofrece en el catálogo se ve
# igual. Una ficha es un Dictionary:
#   "id": String            identifica la ficha entre actualizaciones
#   "titulo": String
#   "detalle": String       hasta dos líneas
#   "dibujo": Callable      func(lienzo: Control) pinta el arte sobre el podio
#                           (lienzo de ARTE.size); también puede ser "textura"
#   "textura": Texture2D    alternativa a "dibujo"
#   "color": Color          fondo del podio
#   "etiqueta": String      chip de la esquina ("" lo oculta)
#   "boton": String         texto del botón ("Colocar · 120", "Contratar · 30")
#   "activo": bool          false deja el botón deshabilitado
#   "accion": Callable      al tocar el botón
#   "grupo": String         título bajo el que se agrupa en su sección (opcional)
#   "nota": String          ayuda al pasar el cursor (por qué está bloqueada)
# crear() arma la tarjeta una vez; actualizar() cambia solo textos y estado.

const UITheme = preload("res://scripts/ui_theme.gd")
const ClubArt = preload("res://scripts/club_art.gd")
const TAMANO = Vector2(175,204)
const ARTE = Rect2(5,5,165,80)

static func crear(ui, padre: Control, ficha: Dictionary) -> Panel:
	var card: Panel = ui.panel(padre,Vector2.ZERO,TAMANO,UITheme.CARD)
	ClubArt.place(card,ARTE.position,ARTE.size,ClubArt.Face.PODIUM,ficha.get("color",Color("a9bc7e")))
	if ficha.get("textura") is Texture2D:
		var imagen = TextureRect.new()
		imagen.texture = ficha.textura
		imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		imagen.position = ARTE.position
		imagen.size = ARTE.size
		imagen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(imagen)
	elif ficha.get("dibujo") is Callable:
		var lienzo = Control.new()
		lienzo.position = ARTE.position
		lienzo.size = ARTE.size
		lienzo.clip_contents = true
		lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(lienzo)
		ficha.dibujo.call(lienzo)
	var chip: Panel = ui.panel(card,Vector2(8,8),Vector2(70,19),UITheme.ACCENT)
	chip.add_theme_stylebox_override("panel",ui.style(UITheme.ACCENT,5))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var etiqueta: Label = ui.label(chip,"",Vector2(5,1),11,UITheme.ON_ACCENT)
	var titulo: Label = ui.label(card,"",Vector2(10,88),17,ui.ink,155)
	var detalle: Label = ui.label(card,"",Vector2(10,113),12,ui.muted,155)
	detalle.size = Vector2(155,40)
	var boton: Button = ui.button(card,"",Vector2(8,160),Vector2(159,36),func(): card.get_meta("accion").call(),true)
	ui.gold_action(boton)
	card.set_meta("partes",{"chip":chip,"etiqueta":etiqueta,"titulo":titulo,"detalle":detalle,"boton":boton})
	actualizar(ui,card,ficha)
	return card

static func actualizar(ui, card: Panel, ficha: Dictionary):
	card.set_meta("accion",ficha.get("accion",func(): pass))
	var clave = [ficha.get("titulo",""),ficha.get("detalle",""),ficha.get("etiqueta",""),ficha.get("boton",""),ficha.get("activo",true),ficha.get("nota","")]
	if card.get_meta("clave",[])==clave: return
	card.set_meta("clave",clave)
	var partes: Dictionary = card.get_meta("partes")
	partes.titulo.text = str(ficha.get("titulo",""))
	ui.ajustar_linea(partes.titulo,155,17)
	partes.detalle.text = str(ficha.get("detalle",""))
	var marca = str(ficha.get("etiqueta",""))
	partes.chip.visible = not marca.is_empty()
	partes.etiqueta.text = marca
	partes.chip.size.x = 10+partes.etiqueta.get_theme_font("font").get_string_size(marca,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
	partes.boton.text = str(ficha.get("boton",""))
	partes.boton.disabled = not bool(ficha.get("activo",true))
	partes.boton.tooltip_text = str(ficha.get("nota",""))
