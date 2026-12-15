extends RefCounted

# Screen-space celebrations: confetti in the club's palette when a goal is
# met, and for a new level a banner that drops in under the clock with what
# it unlocks. Pure presentation; uses ui.gd's helpers.

const UITheme = preload("res://scripts/ui_theme.gd")
const COLORS = [Color("e9ae48"),Color("c96043"),Color("3fa7a0"),Color("f3e0ac"),Color("7fc0cf")]
const BANNER_SIZE = Vector2(422,166)
const BANNER_SECONDS = 3.1

static var _piece: ImageTexture

# One-shot confetti from the top of the screen. `big` doubles the burst.
static func confetti(parent: Control, big: bool) -> CPUParticles2D:
	var burst = CPUParticles2D.new()
	burst.name = "Confeti"
	burst.texture = _confetti_piece()
	burst.one_shot = true
	burst.explosiveness = 0.85
	burst.amount = 140 if big else 60
	burst.lifetime = 2.6
	burst.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	var width = parent.get_viewport_rect().size.x
	burst.emission_rect_extents = Vector2(width*0.32,6)
	burst.position = Vector2(width*0.5,-12)
	burst.direction = Vector2(0,1)
	burst.spread = 35.0
	burst.initial_velocity_min = 120.0
	burst.initial_velocity_max = 320.0
	burst.gravity = Vector2(0,260)
	burst.angular_velocity_min = -420.0
	burst.angular_velocity_max = 420.0
	burst.scale_amount_min = 0.7
	burst.scale_amount_max = 1.3
	var ramp = Gradient.new()
	ramp.colors = PackedColorArray(COLORS)
	ramp.offsets = PackedFloat32Array([0.0,0.25,0.5,0.75,1.0])
	burst.color_initial_ramp = ramp
	var fade = Gradient.new()
	fade.set_color(0,Color.WHITE)
	fade.set_color(1,Color(1,1,1,0))
	fade.add_point(0.75,Color.WHITE)
	burst.color_ramp = fade
	parent.add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)
	return burst

static func _confetti_piece() -> ImageTexture:
	if _piece!=null: return _piece
	var image = Image.create(6,10,false,Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	_piece = ImageTexture.create_from_image(image)
	return _piece

# Una sola medalla por ascenso, sin repetir el anuncio en el pie de pantalla.
static func banner(ui, title: String, detail: String) -> Panel:
	var previa = ui.root.get_node_or_null("Festejo")
	if previa:
		ui.root.remove_child(previa)
		previa.queue_free()
	var card = ui.panel(ui.root,Vector2.ZERO,BANNER_SIZE,UITheme.ACCENT)
	card.name = "Festejo"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	card.pivot_offset = BANNER_SIZE*0.5
	var marco = UITheme.panel_style(UITheme.ACCENT,22)
	marco.border_color = UITheme.GOLD
	marco.set_border_width_all(3)
	card.add_theme_stylebox_override("panel",marco)
	var insignia = ui.panel(card,Vector2(172,-43),Vector2(78,78),UITheme.GOLD)
	insignia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	insignia.add_theme_stylebox_override("panel",ui.style(UITheme.GOLD,39,UITheme.ON_ACCENT,4))
	insignia.pivot_offset = Vector2(39,39)
	var copa = TextureRect.new()
	copa.texture = load(ui.ICON_DIR+"trophy.png")
	copa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	copa.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	copa.position = Vector2(16,16)
	copa.size = Vector2(46,46)
	copa.modulate = UITheme.ACCENT
	copa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	insignia.add_child(copa)
	ui.parrafo(card,"SUBISTE DE NIVEL",Vector2(10,39),Vector2(402,22),14,UITheme.GOLD)
	ui.parrafo(card,title,Vector2(10,57),Vector2(402,56),45,UITheme.ON_ACCENT)
	var pie = ui.parrafo(card,detail,Vector2(12,119),Vector2(398,28),16,UITheme.ON_ACCENT)
	ui.ajustar_linea(pie,394,16)
	card.scale = Vector2.ONE*0.32
	card.modulate.a = 0.0
	insignia.rotation = -0.55
	var tween = card.create_tween()
	tween.set_parallel(true)
	tween.tween_property(card,"scale",Vector2.ONE,0.43).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(card,"modulate:a",1.0,0.16)
	tween.tween_property(insignia,"rotation",0.0,0.72).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.chain().tween_interval(BANNER_SECONDS)
	tween.chain().tween_property(card,"modulate:a",0.0,0.28)
	tween.tween_property(card,"scale",Vector2.ONE*0.88,0.28)
	tween.chain().tween_callback(card.queue_free)
	return card
