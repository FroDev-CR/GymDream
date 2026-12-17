extends CanvasLayer

# Base de la interfaz: ventanas, textos, botones e iconos que usan todas las
# pantallas. La interfaz se arma en capas, como la escena:
#   ui_base -> ui_catalogo (Codex: tienda, inventario y construcción)
#   -> ui (Claude: HUD, opiniones, perfil y ventanas de gestión)

const UITheme = preload("res://scripts/ui_theme.gd")
const ClubArt = preload("res://scripts/club_art.gd")
const Content = preload("res://scripts/content.gd")
var game
var root: Control
var accent = UITheme.ACCENT
var ink = UITheme.INK
var muted = UITheme.MUTED
var botones_visibles := {}
var toast_label: Label
var toast_panel: Panel

# --- Lo implementa una capa superior (ui.gd) ---

func refresh():
	pass

func toast(_message: String):
	pass

# Cierra opiniones, semana, perfil y las demás ventanas del HUD antes de
# abrir otra.
func cerrar_ventanas():
	pass

# --- Ayudas comunes ---

# Ventanas centradas del HUD; cerrar_ventanas() las cierra todas.
var ventanas: Array[Panel] = []

# Ventana centrada con su cartel y su botón de cerrar. Nace oculta.
func ventana(titulo: String, tamano: Vector2, icono: String, con_cierre: bool = true) -> Panel:
	var p = panel(root,Vector2.ZERO,tamano)
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.offset_left = -tamano.x*0.5
	p.offset_right = tamano.x*0.5
	p.offset_top = -tamano.y*0.5
	p.offset_bottom = tamano.y*0.5
	club_sign(p,titulo,Vector2(tamano.x-10,54),icono)
	if con_cierre: set_icon(button(p,"",Vector2(tamano.x-55,12),Vector2(41,37),p.hide),"cross",16)
	p.hide()
	ventanas.append(p)
	return p

# Texto de varias líneas con su ancho fijo. Un Label dentro de un panel
# puede tomar el ancho del padre; aquí se fija después de crearlo.
func parrafo(padre: Control, texto: String, pos: Vector2, tamano: Vector2, fuente: int, color: Color) -> Label:
	var l = label(padre,texto,pos,fuente,color,tamano.x)
	l.size = tamano
	return l

# Alto que ocupa un texto con ajuste de línea.
func alto_texto(texto: String, ancho: float, fuente: int) -> float:
	return root.theme.default_font.get_multiline_string_size(texto,HORIZONTAL_ALIGNMENT_LEFT,ancho,fuente).y

func style(bg: Color, radius: int = 16, border: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(width)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 9
	s.content_margin_bottom = 9
	return s

func panel(parent: Control, pos: Vector2, size_v: Vector2, color: Color = UITheme.SURFACE) -> Panel:
	var p = Panel.new()
	p.position = pos
	p.size = size_v
	p.add_theme_stylebox_override("panel",UITheme.panel_style(color))
	parent.add_child(p)
	return p

func label(parent: Control, text: String, pos: Vector2, font_size: int = 16, color: Color = Color("293e36"), width: float = 0) -> Label:
	var l = Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if font_size >= 18: l.theme_type_variation = "ClubHeading"
	l.position = pos
	l.add_theme_font_size_override("font_size",maxi(font_size,11))
	l.add_theme_color_override("font_color",color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width>0:
		l.size = Vector2(width,0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	l.text = text
	return l

func ajustar_linea(etiqueta: Label,ancho: float,tamano: int):
	var fuente = etiqueta.get_theme_font("font")
	while tamano>11 and fuente.get_string_size(etiqueta.text,HORIZONTAL_ALIGNMENT_LEFT,-1,tamano).x>ancho:
		tamano -= 1
	etiqueta.add_theme_font_size_override("font_size",tamano)

func button(parent: Control, text: String, pos: Vector2, size_v: Vector2, callable: Callable, primary: bool = false) -> Button:
	var b = Button.new()
	b.text = text
	b.position = pos
	b.size = size_v
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_color_override("font_color",UITheme.ON_ACCENT if primary else ink)
	b.add_theme_color_override("font_hover_color",UITheme.ON_ACCENT if primary else ink)
	b.add_theme_color_override("font_pressed_color",UITheme.ON_ACCENT if primary else ink)
	b.add_theme_stylebox_override("normal",UITheme.button_style(accent if primary else UITheme.CHIP))
	b.add_theme_stylebox_override("hover",UITheme.button_style(accent.lightened(0.1) if primary else UITheme.CHIP_HOVER))
	b.add_theme_stylebox_override("pressed",UITheme.button_style(accent.darkened(0.08) if primary else UITheme.CHIP_PRESSED,12,true))
	b.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,12,UITheme.GOLD,2))
	b.add_theme_stylebox_override("disabled",UITheme.button_style(Color("ebe5d7")))
	b.add_theme_color_override("font_disabled_color",muted)
	b.pressed.connect(func(): game.gym_audio.cue("tap"))
	b.pressed.connect(callable)
	parent.add_child(b)
	b.set_meta("ancho_boton",size_v.x)
	b.visibility_changed.connect(_registrar_boton.bind(b))
	b.tree_exiting.connect(_quitar_boton.bind(b))
	_registrar_boton(b)
	return b

# Kenney Game Icons (CC0), white PNGs tinted to the button's text color.
const ICON_DIR = "res://assets/icons/"

func set_icon(b: Button, name: String, size_px: int = 18) -> Button:
	var path = ICON_DIR+name+".png"
	if not ResourceLoader.exists(path):
		push_warning("Icono no encontrado: "+path)
		return b
	b.icon = load(path)
	b.add_theme_constant_override("icon_max_width",size_px)
	b.add_theme_constant_override("h_separation",7)
	for state in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]:
		b.add_theme_color_override(state,b.get_theme_color("font_color"))
	b.add_theme_color_override("icon_disabled_color",muted)
	return b

func club_sign(parent: Control, title: String, extent: Vector2, icon: String) -> Label:
	var slab = ClubArt.place(parent,Vector2(5,5),extent,ClubArt.Face.SIGN,accent)
	var symbol = TextureRect.new()
	symbol.texture = load(ICON_DIR+icon+".png")
	symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	symbol.modulate = UITheme.GOLD
	symbol.position = Vector2(14,9)
	symbol.size = Vector2(26,26)
	symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slab.add_child(symbol)
	var heading = parrafo(slab,title,Vector2(48,0),Vector2(extent.x-96,extent.y-3),23,UITheme.ON_ACCENT)
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	ajustar_linea(heading,extent.x-96,23)
	return heading

# Keeps a control in the top-right column under the coin counter.
func _pin_right(control: Control, width: float, top: float):
	var height = control.size.y
	control.anchor_left = 1
	control.anchor_right = 1
	control.offset_left = -24-width
	control.offset_right = -24
	control.offset_top = top
	control.offset_bottom = top+height

# Thin progress bar drawn with two panels; ProgressBar keeps a font-sized
# minimum height that is too tall for these meters.
func _progress_bar(parent: Control, pos: Vector2, size_v: Vector2, fill: Color) -> Panel:
	var bar = Panel.new()
	bar.position = pos
	bar.size = size_v
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel",_bar_style(Color("e0e4d8")))
	parent.add_child(bar)
	var filled = Panel.new()
	filled.size = Vector2(0,size_v.y)
	filled.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filled.add_theme_stylebox_override("panel",_bar_style(fill))
	bar.add_child(filled)
	return bar

func set_bar(bar: Panel, percent: float):
	bar.get_child(0).size.x = bar.size.x*clampf(percent,0.0,100.0)/100.0

# Thin bar style: no content margins, so the bar keeps its few pixels of height.
func _bar_style(color: Color) -> StyleBoxFlat:
	var s = style(color,3)
	s.content_margin_left = 0
	s.content_margin_right = 0
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	return s

# The catalog has hundreds of controls. Track only buttons in visible panels.
func _registrar_boton(b: Button):
	if b.is_visible_in_tree(): botones_visibles[b.get_instance_id()] = b
	else: _quitar_boton(b)

func _quitar_boton(b: Button):
	botones_visibles.erase(b.get_instance_id())

func ajustar_textos():
	# La fuente y el icono determinan el ancho real del texto, incluso al
	# cambiar el precio o el nombre de una acción ya visible.
	for control in botones_visibles.values():
		var ancho = float(control.get_meta("ancho_boton"))
		var clave = [control.text,control.icon,ancho]
		if control.get_meta("medida",[])==clave: continue
		control.set_meta("medida",clave)
		var fuente = control.get_theme_font("font")
		var base = control.get_meta("fuente_base",control.get_theme_font_size("font_size"))
		control.set_meta("fuente_base",base)
		var disponible = ancho-control.get_theme_stylebox("normal").get_minimum_size().x
		if control.icon:
			disponible -= control.get_theme_constant("icon_max_width")
			if not control.text.is_empty(): disponible -= control.get_theme_constant("h_separation")
		var puntos = int(base)
		while puntos>11 and fuente.get_string_size(control.text,HORIZONTAL_ALIGNMENT_LEFT,-1,puntos).x>disponible:
			puntos -= 1
		control.add_theme_font_size_override("font_size",puntos)
		control.size.x = ancho

func select_tab(b: Button, selected: bool):
	if b.has_meta("active_tab") and b.get_meta("active_tab")==selected: return
	b.set_meta("active_tab",selected)
	for state in ["normal","hover","pressed"]:
		var bg = accent if selected else UITheme.CHIP
		if state=="hover": bg = bg.lightened(0.09)
		b.add_theme_stylebox_override(state,UITheme.button_style(bg,8,state=="pressed"))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,UITheme.ON_ACCENT if selected else ink)

func gold_action(b: Button):
	for state in ["normal","hover","pressed"]:
		var bg = UITheme.GOLD.lightened(0.12) if state=="hover" else UITheme.GOLD
		b.add_theme_stylebox_override(state,UITheme.button_style(bg,8,state=="pressed"))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","icon_normal_color","icon_hover_color","icon_pressed_color"]:
		b.add_theme_color_override(state,ink)

# Sets a control's "normal" style only when its look changed (`key`):
# re-applying theme overrides every refresh relayouts the HUD (Claude,
# rendimiento).
func _restyle(control: Control, key, build: Callable):
	if control.has_meta("estilo_normal") and control.get_meta("estilo_normal")==key: return
	control.set_meta("estilo_normal",key)
	control.add_theme_stylebox_override("normal",build.call())
