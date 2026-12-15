extends Control

# Iconos del HUD que no están en el paquete de Kenney, dibujados a mano.

var kind = "persona"
var color = Color("233e39")
var fondo = Color("fff3d9")

static func place(parent: Control, at: Vector2, extent: Vector2, name: String, tint: Color, back: Color = Color("fff3d9")) -> Control:
	var icon = new()
	icon.kind = name
	icon.color = tint
	icon.fondo = back
	icon.position = at
	icon.size = extent
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon

func _draw():
	var u = minf(size.x,size.y)/24.0
	draw_set_transform(size*0.5-Vector2(12,12)*u,0.0,Vector2.ONE*u)
	match kind:
		"persona":
			draw_circle(Vector2(12,7.5),4.6,color,true,-1,true)
			draw_circle(Vector2(12,21),8.2,color,true,-1,true)
			draw_rect(Rect2(2,21.5,20,9),fondo)
		"local":
			draw_rect(Rect2(3,10,18,11),color)
			draw_colored_polygon(PackedVector2Array([Vector2(1,10),Vector2(4,3),Vector2(20,3),Vector2(23,10)]),color)
			draw_rect(Rect2(13.5,14,4.5,7),fondo)
			draw_rect(Rect2(5.5,13.5,5.5,4),fondo)
		"calendario":
			draw_rect(Rect2(2,4,20,18),color)
			draw_rect(Rect2(4,9.5,16,10.5),fondo)
			for x in [7,17]: draw_rect(Rect2(x-1.2,1.5,2.4,5),color)
			# Símbolo de moneda: una S con su barra.
			draw_line(Vector2(12,10),Vector2(12,19.6),color,1.3,true)
			draw_polyline(PackedVector2Array([Vector2(14.6,12.2),Vector2(13.4,11.3),Vector2(10.6,11.3),Vector2(9.4,12.4),Vector2(9.8,14),Vector2(14.2,15.5),Vector2(14.6,17),Vector2(13.4,18.3),Vector2(10.6,18.3),Vector2(9.3,17.4)]),color,1.5,true)
