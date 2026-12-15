extends Control

# Foto redonda del jugador (la de su cuenta, ya recortada por
# web/gym-auth.js) o la inicial de su nombre mientras no haya foto.

const UITheme = preload("res://scripts/ui_theme.gd")
var foto: Texture2D
var inicial = "G"

static func place(parent: Control, at: Vector2, diameter: float) -> Control:
	var avatar = new()
	avatar.position = at
	avatar.size = Vector2.ONE*diameter
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(avatar)
	return avatar

func show_user(name: String, texture: Texture2D):
	var letter = name.strip_edges().left(1).to_upper()
	if letter.is_empty(): letter = "G"
	if letter==inicial and texture==foto: return
	inicial = letter
	foto = texture
	queue_redraw()

func _draw():
	var center = size*0.5
	var radius = size.x*0.5
	draw_circle(center,radius,UITheme.GOLD,true,-1,true)
	draw_circle(center,radius-2.5,UITheme.ACCENT,true,-1,true)
	if foto!=null:
		draw_texture_rect(foto,Rect2(Vector2.ONE*2.5,size-Vector2.ONE*5.0),false)
		return
	var font = get_theme_default_font()
	var points = roundi(size.x*0.5)
	var extent = font.get_string_size(inicial,HORIZONTAL_ALIGNMENT_LEFT,-1,points)
	draw_string(font,Vector2(center.x-extent.x*0.5,center.y+points*0.35),inicial,HORIZONTAL_ALIGNMENT_LEFT,-1,points,UITheme.ON_ACCENT)
