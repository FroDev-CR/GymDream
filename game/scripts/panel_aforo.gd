extends RefCounted

const T = preload("res://scripts/ui_theme.gd")
const Content = preload("res://scripts/content.gd")
var ui
var panel: Panel
var numeros := []
var alcance: Label
var barra: Panel
var desglose: Label
var entorno: Label
var cola: Label
var balance: Label
var anterior: Label
var ver: Button

func abrir(interfaz):
	ui = interfaz
	if not is_instance_valid(panel): _crear()
	ui.abrir_ventana(panel)
	panel.move_to_front()

func _crear():
	panel = ui.ventana("Aforo y visitas",Vector2(564,476),"target")
	var titulos = ["Dentro","En la fila","Máquinas activas","Área abierta"]
	for i in 4:
		var ficha = ui.panel(panel,Vector2(18+134*i,70),Vector2(126,70),T.ACCENT if i==0 else T.CARD)
		var color = T.ON_ACCENT if i==0 else T.INK
		ui.label(ficha,titulos[i],Vector2(12,9),13,color)
		numeros.append(ui.label(ficha,"",Vector2(12,26),23,color))
	alcance = ui.label(panel,"",Vector2(22,154),19,T.INK)
	barra = ui._progress_bar(panel,Vector2(22,185),Vector2(518,9),T.SELECTED_BORDER)
	desglose = ui.label(panel,"",Vector2(22,201),14,T.MUTED)
	entorno = ui.label(panel,"",Vector2(22,225),15,T.ACCENT)
	ui.parrafo(panel,"Las mejoras atraen visitas desde mañana. Hay un lugar de espera por cada tres máquinas, hasta tres, y un máximo de una persona por 6 m².",Vector2(22,252),Vector2(516,48),14,T.MUTED)
	var resumen = ui.panel(panel,Vector2(18,301),Vector2(528,102),T.CARD)
	cola = ui.label(resumen,"",Vector2(14,10),16,T.ACCENT)
	balance = ui.label(resumen,"",Vector2(14,41),14,T.INK)
	anterior = ui.label(resumen,"",Vector2(14,67),14,T.MUTED)
	ver = ui.button(panel,"Ver parqueo",Vector2(19,416),Vector2(157,41),_ver_parqueo)
	ui.button(panel,"Ver entrada",Vector2(383,416),Vector2(161,41),_ver_entrada,true)
	ui.label(panel,"La espera afecta la satisfacción.",Vector2(184,428),12,T.MUTED)

func _ver_parqueo():
	_centrar(Vector3(-5.6,0,0),10.8)

func _ver_entrada():
	_centrar(Vector3(0,0,3.2),6.5)

func _centrar(pos: Vector3, tamano: float):
	panel.hide()
	var g = ui.game
	if g.active_floor!=0: g.switch_floor(0)
	g.camera.position = g.view_home+pos
	g.camera.size = tamano

func _linea(dia: String, datos: Dictionary) -> String:
	var media = roundi(datos.minutos/maxi(1,datos.esperaron))
	return "%s    %d entradas   ·   Fila máx. %d   ·   Espera media %d min%s" % [dia,datos.entradas,datos.pico,media,"   ·   Sin cupo %d"%datos.sin_cupo if dia=="Ayer" else ""]

func actualizar():
	if not is_instance_valid(panel) or not panel.visible: return
	var g = ui.game
	var cap = g.capacidad()
	var fila = g.admision.fila
	var valores = ["%d / %d" % [g.visitas_presentes(),cap.aforo],str(fila.size()),str(cap.maquinas),"%d m²"%cap.area]
	for i in 4: numeros[i].text = valores[i]
	alcance.text = "Público potencial   %d %%"%cap.alcance
	ui.set_bar(barra,cap.alcance)
	desglose.text = "Base 50 %%    ·    Equipos +%d    ·    Terreno +%d    ·    Planta alta +%d" % [cap.equipos,cap.terreno,cap.planta]
	var bono = roundi(minf(g.MAX_PARKING_TRAFFIC,g.puestos*g.PARKING_TRAFFIC)*100)
	entorno.text = "%s    ·    Parqueo de %d puestos    ·    +%d %% de tránsito" % [g.map_traits().name,g.puestos,bono]
	ver.disabled = g.puestos==0
	var nombres = PackedStringArray()
	for i in mini(4,fila.size()): nombres.append(Content.person(fila[i].id).name)
	cola.text = "Entrada libre de filas" if fila.is_empty() else "En orden   ·   "+", ".join(nombres)+(" y %d más"%(fila.size()-4) if fila.size()>4 else "")
	balance.text = _linea("Hoy",g.admision.hoy)
	anterior.text = "Al cierre vas a ver acá el resumen del día." if g.admision.ayer.is_empty() else _linea("Ayer",g.admision.ayer)
	for texto in [cola,balance,anterior,desglose,entorno]: ui.ajustar_linea(texto,500,15)
