extends RefCounted

# Ajustes: volumen de efectos y de música por separado, calidad gráfica,
# cuenta y partida nueva.

const UITheme = preload("res://scripts/ui_theme.gd")
const Quality = preload("res://scripts/quality.gd")
const AccountRow = preload("res://scripts/account_row.gd")
const ANCHO = 508.0

var ui
var game
var ventana: Panel
var cuenta = AccountRow.new()
var efectos: HSlider
var musica: HSlider
# -1 es la calidad automática.
var calidades: Dictionary = {}
var calidad_nota: Label
var reiniciar: Button
var confirmando = false

func construir(interfaz):
	ui = interfaz
	game = interfaz.game
	ventana = ui.ventana("Ajustes",Vector2(560,560),"gear")
	ventana.visibility_changed.connect(_olvidar_reinicio)
	ui.label(ventana,"Sonido",Vector2(26,74),18,ui.accent,ANCHO)
	var audio = game.gym_audio
	efectos = _volumen("Efectos",106,0.0 if audio.muted else audio.volume,func(valor): audio.settings_changed(valor,valor<=0.0))
	musica = _volumen("Música",146,audio.music_volume,audio.music_changed)
	ui.label(ventana,"Calidad de los gráficos",Vector2(26,200),18,ui.accent,ANCHO)
	var ancho = (ANCHO-4*8)/5.0
	for i in range(-1,Quality.LEVELS.size()):
		var nivel = i
		var b = ui.button(ventana,"Automática" if i<0 else str(Quality.LEVELS[i].name),Vector2(26+(i+1)*(ancho+8),234),Vector2(ancho,42),func(): _elegir(nivel))
		b.add_theme_font_size_override("font_size",14)
		calidades[i] = b
	calidad_nota = ui.label(ventana,"",Vector2(26,284),13,ui.muted,ANCHO)
	cuenta.build(ui,ventana,Vector2(26,326),ANCHO)
	ui.label(ventana,"Partida",Vector2(26,456),18,ui.accent,ANCHO)
	reiniciar = ui.button(ventana,"",Vector2(26,490),Vector2(ANCHO,44),_reiniciar)
	ui.set_icon(reiniciar,"power",15)
	_olvidar_reinicio()

func _volumen(nombre: String, y: float, valor: float, cambio: Callable) -> HSlider:
	ui.label(ventana,nombre,Vector2(26,y),15,ui.ink,80)
	var barra = HSlider.new()
	barra.position = Vector2(116,y)
	barra.size = Vector2(354,26)
	barra.max_value = 100
	barra.value = roundi(valor*100)
	var carril = ui.style(Color("e0d3b4"),5)
	carril.content_margin_top = 5
	carril.content_margin_bottom = 5
	var lleno = carril.duplicate()
	lleno.bg_color = ui.accent
	barra.add_theme_stylebox_override("slider",carril)
	barra.add_theme_stylebox_override("grabber_area",lleno)
	barra.add_theme_stylebox_override("grabber_area_highlight",lleno)
	ventana.add_child(barra)
	var numero = ui.label(ventana,str(int(barra.value)),Vector2(484,y+1),15,ui.ink,50)
	barra.value_changed.connect(func(nuevo):
		numero.text = str(int(nuevo))
		cambio.call(nuevo/100.0))
	return barra

func _elegir(nivel: int):
	if game.quality!=null: game.quality.choose(nivel)
	actualizar()

# Borra la partida: pide un segundo toque.
func _reiniciar():
	if not confirmando:
		confirmando = true
		reiniciar.text = "¿Borrar este gimnasio? Tocá otra vez"
		reiniciar.add_theme_color_override("font_color",UITheme.CORAL)
		return
	ui.cerrar_ventanas()
	game.reset_demo()

func _olvidar_reinicio():
	if reiniciar==null: return
	confirmando = false
	reiniciar.text = "Empezar de nuevo"
	reiniciar.add_theme_color_override("font_color",ui.ink)

func actualizar():
	if not ventana.visible: return
	cuenta.refresh()
	if game.quality==null: return
	var elegida = -1 if game.quality.automatic else int(game.quality.level)
	for i in calidades: ui.select_tab(calidades[i],i==elegida)
	calidad_nota.text = "Se adapta a tu equipo. Ahora usa %s." % str(game.quality.current().name).to_lower() if elegida<0 else "Menos calidad hace que el juego vaya más fluido."
