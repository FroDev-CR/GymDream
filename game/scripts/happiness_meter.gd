extends Control

# Client happiness under the coin counter: a face whose color and mouth
# follow the average satisfaction, a bar and the number itself. Below it,
# the club's fame with its trend (docs/plan-v2.md, 5.1) and how clean it is
# (5.4). Only an indicator: nothing here can be pressed.

const UITheme = preload("res://scripts/ui_theme.gd")
const HAPPY = 78
const CALM = 45
const HAPPY_COLOR = Color("6fae7e")
const FACE_RADIUS = 17.0
const FACE_CENTER = Vector2(27,27)
const BAR = Rect2(56,32,80,8)
const FAME_BAR = Rect2(96,62,66,6)
const CLEAN_BAR = Rect2(96,84,66,6)
const CLEAN_COLOR = Color("6fa8c9")
const FAME_COLOR = Color("d9a441")
# Trend arrows only for changes the player can feel.
const TREND_STEP = 0.05

var value = 50
var title: Label
var number: Label
var fame = 0.0
var tendencia := 0
var fame_label: Label
var clean = 100
var clean_label: Label

func _init():
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func setup(font_title: Label, font_number: Label):
	title = font_title
	number = font_number

static func tone(score: int) -> Color:
	if score>=HAPPY: return HAPPY_COLOR
	if score>=CALM: return UITheme.GOLD
	return UITheme.CORAL

static func mood_word(score: int) -> String:
	if score>=HAPPY: return "Clientes felices"
	if score>=CALM: return "Clientes tranquilos"
	return "Clientes molestos"

func show_value(score: int, from_visits: bool):
	score = clampi(score,0,100)
	if title!=null: title.text = mood_word(score)
	get_parent().tooltip_text = "Promedio de satisfacción de la última visita de cada cliente" if from_visits else "Ánimo de los clientes antes de su primera visita"
	if number!=null: number.text = str(score)
	if score==value: return
	value = score
	queue_redraw()

func setup_fame(font_label: Label):
	fame_label = font_label

func show_fame(value: float, trend: float):
	var sentido = 1 if trend>=TREND_STEP else (-1 if trend<=-TREND_STEP else 0)
	if fame_label!=null: fame_label.text = "Fama %d" % roundi(value)
	if is_equal_approx(value,fame) and sentido==tendencia: return
	tendencia = sentido
	fame = value
	queue_redraw()

func setup_clean(font_label: Label):
	clean_label = font_label

func show_clean(score: int):
	if clean_label!=null: clean_label.text = "Limpieza %d" % score
	if score==clean: return
	clean = score
	queue_redraw()

func _draw():
	if tendencia!=0:
		var punta = Vector2(80,64)
		var dy = Vector2(0,tendencia*3.5)
		draw_colored_polygon(PackedVector2Array([punta-dy,punta+dy+Vector2(5,0),punta+dy-Vector2(5,0)]),UITheme.ACCENT if tendencia>0 else UITheme.CORAL)
	var color = tone(value)
	draw_circle(FACE_CENTER,FACE_RADIUS,color)
	draw_arc(FACE_CENTER,FACE_RADIUS,0,TAU,40,color.darkened(0.25),2.0,true)
	var eye = UITheme.INK
	draw_circle(FACE_CENTER+Vector2(-6,-4),2.4,eye)
	draw_circle(FACE_CENTER+Vector2(6,-4),2.4,eye)
	if value>=HAPPY: draw_arc(FACE_CENTER+Vector2(0,1),8.0,0.25*PI,0.75*PI,14,eye,2.4,true)
	elif value>=CALM: draw_line(FACE_CENTER+Vector2(-6,7),FACE_CENTER+Vector2(6,7),eye,2.4,true)
	else: draw_arc(FACE_CENTER+Vector2(0,14),8.0,1.25*PI,1.75*PI,14,eye,2.4,true)
	draw_rect(BAR,Color("e0e4d8"))
	draw_rect(Rect2(BAR.position,Vector2(BAR.size.x*value/100.0,BAR.size.y)),color)
	if fame_label==null: return
	draw_line(Vector2(10,51),Vector2(size.x-10,51),Color("e0e4d8"),1.0)
	draw_rect(FAME_BAR,Color("e0e4d8"))
	draw_rect(Rect2(FAME_BAR.position,Vector2(FAME_BAR.size.x*clampf(fame,0.0,100.0)/100.0,FAME_BAR.size.y)),FAME_COLOR)
	draw_rect(CLEAN_BAR,Color("e0e4d8"))
	draw_rect(Rect2(CLEAN_BAR.position,Vector2(CLEAN_BAR.size.x*clean/100.0,CLEAN_BAR.size.y)),CLEAN_COLOR if clean>=50 else UITheme.CORAL)
