extends RefCounted

# Dibujos originales de las campañas para sus tarjetas del catálogo. Cada
# función pinta sobre un lienzo del tamaño de tarjetas.gd (165 × 80).

const TINTA = Color("233e39")
const PAPEL = Color("fff8e6")
const CORAL = Color("c96043")
const ORO = Color("e9ae48")
const VERDE = Color("3f8476")

# Deja `dibujo` conectado al lienzo: func(l: Control).
static func pintor(dibujo: Callable) -> Callable:
	return func(lienzo: Control):
		lienzo.draw.connect(dibujo.bind(lienzo))
		lienzo.queue_redraw()

static func de_campana(id: String) -> Callable:
	match id:
		"social": return pintor(_redes)
		"promo": return pintor(_promo)
		"billboard": return pintor(_cartel)
	return pintor(_musica)

static func _caja(l: Control, zona: Rect2, color: Color, radio: int = 5, borde: Color = TINTA, grosor: int = 2):
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radio)
	s.border_color = borde
	s.set_border_width_all(grosor)
	s.anti_aliasing = true
	l.draw_style_box(s,zona)

static func _corazon(l: Control, c: Vector2, r: float, color: Color):
	l.draw_circle(c+Vector2(-r*0.48,-r*0.25),r*0.56,color,true,-1,true)
	l.draw_circle(c+Vector2(r*0.48,-r*0.25),r*0.56,color,true,-1,true)
	l.draw_colored_polygon(PackedVector2Array([c+Vector2(-r*0.98,-r*0.02),c+Vector2(r*0.98,-r*0.02),c+Vector2(0,r*1.05)]),color)

static func _mancuerna(l: Control, c: Vector2, ancho: float, color: Color):
	l.draw_line(c-Vector2(ancho*0.5,0),c+Vector2(ancho*0.5,0),color,ancho*0.09,true)
	for lado in [-1,1]:
		l.draw_rect(Rect2(c.x+lado*ancho*0.31-ancho*0.055,c.y-ancho*0.24,ancho*0.11,ancho*0.48),color)
		l.draw_rect(Rect2(c.x+lado*ancho*0.44-ancho*0.04,c.y-ancho*0.16,ancho*0.08,ancho*0.32),color)

static func _redes(l: Control):
	_caja(l,Rect2(62,6,41,70),TINTA,7)
	_caja(l,Rect2(65,11,35,58),PAPEL,3,PAPEL,0)
	l.draw_rect(Rect2(65,21,35,28),Color("8fc0b0"))
	_mancuerna(l,Vector2(82.5,35),26,TINTA)
	l.draw_circle(Vector2(70,16),3,ORO,true,-1,true)
	l.draw_line(Vector2(76,16),Vector2(94,16),Color("c9bfa6"),2)
	_corazon(l,Vector2(72,57),4.5,CORAL)
	l.draw_line(Vector2(80,57),Vector2(96,57),Color("c9bfa6"),2)
	l.draw_line(Vector2(68,64),Vector2(90,64),Color("c9bfa6"),2)
	# Reacciones que salen del teléfono.
	for globo in [[Vector2(126,24),14.0,CORAL],[Vector2(38,34),12.0,VERDE]]:
		l.draw_circle(globo[0],globo[1],globo[2],true,-1,true)
	l.draw_colored_polygon(PackedVector2Array([Vector2(113,29),Vector2(122,36),Vector2(108,40)]),CORAL)
	l.draw_colored_polygon(PackedVector2Array([Vector2(49,38),Vector2(41,44),Vector2(55,47)]),VERDE)
	_corazon(l,Vector2(126,24),7,PAPEL)
	l.draw_line(Vector2(32,34),Vector2(44,34),PAPEL,3,true)
	l.draw_line(Vector2(38,28),Vector2(38,40),PAPEL,3,true)
	_corazon(l,Vector2(141,52),5,CORAL)

static func _promo(l: Control):
	var fuente = l.get_theme_default_font()
	# Boleto con muescas y la mitad de descuento.
	l.draw_set_transform(Vector2(82,42),-0.1)
	_caja(l,Rect2(-56,-25,112,50),CORAL,6)
	for y in [-25,25]: l.draw_circle(Vector2(20,y),6,Color("a9bc7e"),true,-1,true)
	for i in 5: l.draw_line(Vector2(20,-16+i*8),Vector2(20,-12+i*8),PAPEL,2)
	l.draw_string(fuente,Vector2(-52,8),"50%",HORIZONTAL_ALIGNMENT_CENTER,70,27,PAPEL)
	l.draw_string(fuente,Vector2(22,-2),"1er",HORIZONTAL_ALIGNMENT_CENTER,32,13,PAPEL)
	l.draw_string(fuente,Vector2(22,13),"mes",HORIZONTAL_ALIGNMENT_CENTER,32,13,PAPEL)
	l.draw_set_transform(Vector2.ZERO)

static func _cartel(l: Control):
	for x in [58,107]: l.draw_rect(Rect2(x-2.5,50,5,27),Color("5d6f69"))
	_caja(l,Rect2(26,9,113,46),VERDE,4)
	_mancuerna(l,Vector2(50,32),30,ORO)
	var fuente = l.get_theme_default_font()
	l.draw_string(fuente,Vector2(68,29),"Entrená",HORIZONTAL_ALIGNMENT_CENTER,68,14,PAPEL)
	l.draw_string(fuente,Vector2(68,45),"acá",HORIZONTAL_ALIGNMENT_CENTER,68,14,PAPEL)
	for x in [45,82,119]:
		l.draw_line(Vector2(x,3),Vector2(x,9),Color("5d6f69"),2)
		l.draw_circle(Vector2(x,4),3,ORO,true,-1,true)

static func _musica(l: Control):
	_caja(l,Rect2(54,12,37,64),Color("39504a"),5)
	l.draw_circle(Vector2(72.5,27),7,Color("a7b8ad"),true,-1,true)
	l.draw_circle(Vector2(72.5,27),3,TINTA,true,-1,true)
	l.draw_circle(Vector2(72.5,53),13.5,Color("a7b8ad"),true,-1,true)
	l.draw_circle(Vector2(72.5,53),8,Color("566e66"),true,-1,true)
	l.draw_circle(Vector2(72.5,53),3.5,TINTA,true,-1,true)
	for i in 3: l.draw_arc(Vector2(88,42),12.0+i*8.0,-0.6,0.6,16,Color(ORO,1.0-i*0.25),3,true)
	for nota in [[Vector2(127,40),CORAL],[Vector2(34,32),VERDE]]:
		var p: Vector2 = nota[0]
		l.draw_circle(p,4.5,nota[1],true,-1,true)
		l.draw_line(p+Vector2(4,0),p+Vector2(4,-18),nota[1],2.4,true)
		l.draw_line(p+Vector2(4,-18),p+Vector2(12,-13),nota[1],3.2,true)
