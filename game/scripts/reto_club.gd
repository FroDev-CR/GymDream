extends Control

signal manual_repair(id: int)
signal dismissed

# Cada estación define su propio objetivo. Las piezas comparten controles
# táctiles, feedback y el cierre del reto, nunca los efectos en la partida.
const T = preload("res://scripts/ui_theme.gd")
const Tablero = preload("res://scripts/tablero_reto.gd")
# Nombre, mecánica, consigna y número de aciertos.
const RETOS = {
	"bike":["Engrasá la cadena","giro","Tocá al pasar el eslabón dorado por la aceitera.",4],
	"treadmill":["Centrar la cinta","cinta","Arrastrá la cinta y mantenela entre las guías verdes.",3],
	"rower":["Tensor del remo","tension","Mantené presionado para tirar. Soltá en la franja verde.",3],
	"dumbbells":["El rack mezclado","pares","Destapá las mancuernas y reuní los pares del mismo color.",4],
	"press":["Nivelá la barra","equilibrio","Deslizá el soporte bajo la barra para nivelarla.",3],
	"jalon":["Cable del jalón","ruta","Pasá el cable por las ruedas doradas en orden.",7],
	"polea":["Doble polea","giro","Enganchá el cable en la marca. Cada enganche invierte el giro.",5],
	"pectoral":["Brazos del peck deck","eco","Observá el destello de los brazos y repetí la secuencia.",4],
	"triceps":["Pasador de tríceps","pin","Tocá cuando el pasador señale el hueco dorado.",4],
	"peso_muerto":["Discos a la barra","montar","Arrastrá cada disco al extremo de su color.",4],
	"sumo":["Plataforma de sumo","pernos","Ajustá cada tornillo que tiembla antes de que salte.",6],
	"rumano":["Apoyos del peso muerto","pares","Buscá los pares de topes iguales para ambos soportes.",3],
	"sentadilla":["Seguros del rack","pernos","Trabá los seguros que se sueltan en los dos postes.",5],
	"extension":["Rodillo de piernas","pin","Fijá el rodillo cuando coincida con el anclaje dorado.",3],
	"femoral":["Respaldo de femoral","tension","Mantené para elevar el respaldo y soltá en el ángulo verde.",4],
	"prensa":["Cargá el trineo","captura","Deslizá el trineo para recoger discos. Esquivá las tuercas.",5],
	"inclinado":["Banco inclinado","angulo","Tocá cuando el respaldo cruce la marca verde.",4],
	"plano":["Restaurá el tapizado","limpiar","Frotá las manchas del banco hasta que desaparezcan.",8],
	"militar":["Topes de hombros","ruta","Uní las fijaciones iluminadas de los dos lados del rack.",6],
	"guiar":["Ritmo de piernas","eco","Mirá la secuencia de apoyos y repetila con los pies.",5],
	"respirar":["Una pausa para respirar","aire","Mantené para inhalar y soltá en el aro verde. Dejá salir el aire.",3],
	"serie":["Prepará la serie","montar","Arrastrá los discos de cada serie a su lado de la barra.",6],
	"postura":["Postura estable","equilibrio","Acomodá el apoyo con el dedo para mantener el equilibrio.",4],
	"pedal":["Cadencia en bici","giro","Marcá cada pedalada cuando el pie entre al arco verde.",5],
	"tirar":["Remá en equipo","tension","Mantené para tirar del remo y soltá en verde al final de cada palada.",4]
}
var tablero
var ui
var juego := ""
var tipo := ""
var completado := false
var acabado: Callable
var titulo: Label
var pista: Label
var mensaje: Label
var zona: Control
var progreso: ColorRect
var fondo: ColorRect
var ficha: Panel
var salida: Button
var pausa_anterior := false
var equipo := -2
var cobro: Button

func montar(interfaz):
	ui = interfaz
	ui.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	fondo = ColorRect.new()
	fondo.color = Color("0c2426a6")
	add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ficha = ui.panel(self,Vector2.ZERO,Vector2(456,358))
	ficha.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	titulo = ui.club_sign(ficha,"Taller",Vector2(446,49),"wrench")
	salida = ui.set_icon(ui.button(ficha,"",Vector2(404,11),Vector2(37,35),cerrar),"cross",14)
	pista = ui.parrafo(ficha,"",Vector2(20,59),Vector2(416,47),16,T.INK)
	zona = Control.new()
	ficha.add_child(zona)
	zona.position = Vector2(18,110)
	zona.size = Vector2(420,184)
	mensaje = ui.parrafo(ficha,"",Vector2(12,300),Vector2(432,38),14,T.ACCENT)
	progreso = ColorRect.new()
	ficha.add_child(progreso)
	progreso.position = Vector2(22,340)
	progreso.color = T.ACCENT

func abrir():
	if visible: return
	pausa_anterior = ui.game.paused
	ui.game.paused = true
	ui.game.pointer_down = false
	ui.game.touches.clear()
	move_to_front()
	show()

func cerrar():
	if not visible: return
	hide()
	ui.game.paused = pausa_anterior
	dismissed.emit()
	equipo = -2
	acabado = Callable()
	ui.game.ui.refresh()

func _limpiar():
	for n in zona.get_children():
		zona.remove_child(n)
		n.queue_free()
	tablero = null
	completado = false
	progreso.size = Vector2(0,5)
	mensaje.text = ""

func opciones(id: int):
	var g = ui.game
	var p = g.pieza_taller(id)
	if visible or p.is_empty() or p.get("condition",100)>20 or g.active_floor!=int(p.get("level",0)): return
	abrir()
	_limpiar()
	equipo = id
	juego = p.kind
	tipo = ""
	titulo.text = "Fuera de servicio"
	var precio = g.coste_reparacion(id)
	pista.text = "%s   ·   Estado %d %%"%[g.Content.nombre_equipo(p.kind,p.get("model","kora")),ceili(p.condition)]
	cobro = ui.button(zona,"Pagar %d"%precio,Vector2(8,10),Vector2(195,150),_pagar)
	var jugar = ui.button(zona,"Reparar manualmente",Vector2(217,10),Vector2(195,150),iniciar.bind(juego,_premio),true)
	ui.gold_action(cobro)
	for b in [cobro,jugar]:
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_font_size_override("font_size",15 if b==jugar else 18)
		b.add_theme_stylebox_override("normal",ui.style(T.GOLD if b==cobro else T.ACCENT,14))
		b.add_theme_constant_override("outline_size",0)
		b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
		b.text = "\n\n\n"+b.text
	ui.ClubArt.place(cobro,Vector2(70,22),Vector2(55,55),ui.ClubArt.Face.COIN,T.GOLD)
	var mando = Control.new()
	mando.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jugar.add_child(mando)
	mando.position = Vector2(98,51)
	mando.draw.connect(_mando.bind(mando))
	cobro.disabled = g.coins<precio
	mensaje.text = ("Te faltan %d monedas. Podés reparar a mano."%(precio-g.coins)) if cobro.disabled else "Elegí cómo reparar esta máquina."
	ui.parrafo(zona,RETOS[juego][0],Vector2(0,162),Vector2(420,22),13,T.MUTED)

func _mando(m):
	m.draw_line(Vector2(-20,-4),Vector2(20,-4),T.SURFACE,25,true)
	for lado in [-1,1]:
		m.draw_circle(Vector2(18*lado,-4),16,T.SURFACE,true,-1,true)
		m.draw_circle(Vector2(25*lado,10),11,T.SURFACE,true,-1,true)
		m.draw_line(Vector2(18*lado,-4),Vector2(25*lado,10),T.SURFACE,23,true)
	m.draw_line(Vector2(-25,-4),Vector2(-11,-4),T.ACCENT,5)
	m.draw_line(Vector2(-18,-11),Vector2(-18,3),T.ACCENT,5)
	m.draw_circle(Vector2(14,-1),4,T.CORAL)
	m.draw_circle(Vector2(22,-8),4,T.GOLD)

func _pagar():
	if visible and tipo=="" and ui.game.reparar_individual(equipo,false): _confirmar()

func _premio():
	if ui.game.reparar_individual(equipo,true):
		manual_repair.emit(equipo)
		_confirmar()
	else: cerrar()

func _confirmar():
	cerrar()
	ui.toast("¡Reparada! Estado al 100 %.")

func iniciar(id: String,al_ganar: Callable):
	abrir()
	_limpiar()
	juego = id
	var reto = RETOS[id]
	titulo.text = reto[0]
	tipo = reto[1]
	pista.text = reto[2]
	acabado = al_ganar
	tablero = Tablero.new()
	zona.add_child(tablero)
	tablero.size = zona.size
	tablero.respuesta.connect(_resultado)
	tablero.empezar(id,tipo,reto[3])

func _resultado(paso,total,texto,exito):
	if not visible or completado: return
	mensaje.text = texto
	progreso.size.x = 412.0*paso/total
	if paso>=total:
		completado = true
		if acabado.is_valid(): acabado.call()
	elif paso>0 or not exito:
		ui.game.gym_audio.cue("muestra" if exito else "bloqueado")
