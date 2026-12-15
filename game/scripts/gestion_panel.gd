extends RefCounted

# "Gestionar gym": cuota, equipo, gastos del mes y estadísticas del club.

const UITheme = preload("res://scripts/ui_theme.gd")
const Billing = preload("res://scripts/billing.gd")
const TAMANO = Vector2(720,610)
const MAX_GASTOS = 8
const MAX_EQUIPO = 5

var ui
var game
var ventana: Panel
var nombre: Label
var lugar: Label
var fee_label: Label
var referencia: Label
var fee_down: Button
var fee_up: Button
var equipo: Array = []
var gastos: Array = []
var total: Label
var balance: Label
var datos: Dictionary = {}

func construir(interfaz):
	ui = interfaz
	game = interfaz.game
	ventana = ui.ventana("Gestionar gym",TAMANO,"trophy")
	nombre = ui.label(ventana,"",Vector2(26,72),26,ui.ink,322)
	lugar = ui.label(ventana,"",Vector2(26,106),14,ui.muted,322)
	_cuota(ui.panel(ventana,Vector2(22,138),Vector2(330,112),UITheme.CARD))
	_equipo(ui.panel(ventana,Vector2(22,262),Vector2(330,326),UITheme.CARD))
	_gastos(ui.panel(ventana,Vector2(368,72),Vector2(330,310),UITheme.CARD))
	_datos(ui.panel(ventana,Vector2(368,394),Vector2(330,194),UITheme.CARD))

func _cuota(caja: Panel):
	ui.label(caja,"Cuota mensual por socio",Vector2(16,7),15,ui.accent,298)
	referencia = ui.label(caja,"",Vector2(12,82),13,ui.muted,306)
	referencia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fee_down = ui.button(caja,"−",Vector2(16,31),Vector2(52,46),func(): _cambiar(-Billing.FEE_STEP))
	fee_label = ui.label(caja,"",Vector2(76,33),28,ui.ink,178)
	fee_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fee_up = ui.button(caja,"+",Vector2(262,31),Vector2(52,46),func(): _cambiar(Billing.FEE_STEP))

func _cambiar(paso: int):
	game.set_membership_fee(int(game.sim.billing.fee)+paso)

func _equipo(caja: Panel):
	ui.label(caja,"Tu equipo",Vector2(16,10),15,ui.accent,298)
	for i in MAX_EQUIPO:
		var fila = Control.new()
		fila.position = Vector2(16,39+i*46)
		fila.size = Vector2(298,50)
		fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caja.add_child(fila)
		var titulo = ui.label(fila,"",Vector2(0,3),15,ui.ink,180)
		var detalle = ui.label(fila,"",Vector2(0,24),12,ui.muted,180)
		var boton = ui.button(fila,"",Vector2(188,4),Vector2(110,38),func(): fila.get_meta("accion").call())
		boton.add_theme_font_size_override("font_size",13)
		equipo.append({"fila":fila,"titulo":titulo,"detalle":detalle,"boton":boton})
	ui.set_icon(ui.button(caja,"Contratar personal",Vector2(16,274),Vector2(298,40),func(): ui.open_category("staff"),true),"cart",15)

func _gastos(caja: Panel):
	ui.label(caja,"Gastos del mes",Vector2(16,10),15,ui.accent,298)
	for i in MAX_GASTOS:
		var y = 38+i*24
		var concepto = ui.label(caja,"",Vector2(16,y),14,ui.ink,194)
		var monto = ui.label(caja,"",Vector2(214,y),14,ui.ink,100)
		monto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gastos.append({"concepto":concepto,"monto":monto})
	var linea = ColorRect.new()
	linea.color = Color(UITheme.BORDER,0.5)
	linea.position = Vector2(16,236)
	linea.size = Vector2(298,1)
	caja.add_child(linea)
	total = ui.label(caja,"",Vector2(16,243),16,ui.ink,298)
	balance = ui.label(caja,"",Vector2(16,270),14,ui.muted,298)

func _datos(caja: Panel):
	ui.label(caja,"Estadísticas",Vector2(16,10),15,ui.accent,298)
	var i = 0
	for dato in ["Socios","Visitas","Satisfacción","Reputación","Fama","Limpieza"]:
		var x = 16+(i%3)*102
		var y = 40+floori(i/3.0)*74
		datos[dato] = ui.label(caja,"",Vector2(x,y),26,ui.ink,94)
		ui.label(caja,dato,Vector2(x,y+34),13,ui.muted,94)
		i += 1

func actualizar():
	if not ventana.visible: return
	var sim = game.sim
	nombre.text = game.gym_name
	ui.ajustar_linea(nombre,326,26)
	lugar.text = "%s · nivel %d · %s" % [str(game.map_traits().get("name","")),sim.level,Billing.month_name(Billing.month_of(sim.today()))]
	sim.offer = game.membership_offer()
	fee_label.text = str(int(sim.billing.fee))
	var sugerida = sim.cuota_sugerida()
	var caros = 0
	for id in sim.members.active():
		if sim.price_pain(id)>0: caros += 1
	referencia.text = "Sugerida · %d"%sugerida
	if caros>0: referencia.text += "    ·    Cara para %d %s"%[caros,"socio" if caros==1 else "socios"]
	elif sim.billing.fee<sugerida-10: referencia.text += "    ·    Podés subir la cuota"
	referencia.add_theme_color_override("font_color",Color("a44031") if caros>0 else ui.accent)
	fee_down.disabled = int(sim.billing.fee)<=Billing.MIN_FEE
	fee_up.disabled = int(sim.billing.fee)>=Billing.MAX_FEE
	_actualizar_equipo()
	_actualizar_gastos()
	datos["Socios"].text = str(sim.members.active_count())
	datos["Visitas"].text = str(sim.visits)
	datos["Satisfacción"].text = str(int(game.client_happiness().value))
	datos["Reputación"].text = str(roundi(sim.reputation))
	datos["Fama"].text = str(roundi(sim.fame))
	datos["Limpieza"].text = str(sim.limpieza.nivel())

func _actualizar_equipo():
	var filas = []
	for id in game.plantilla:
		var perfil = game.Recepcion.EQUIPO[id]
		filas.append({"titulo":perfil.nombre,"detalle":"Recepción"+(" · de turno" if id==game.de_turno else ""),"boton":"Despedir","accion":func(): game.despedir_recepcionista(id)})
	var limpieza = game.sim.limpieza
	if not limpieza.mensual.is_empty():
		var quedan = maxi(1,ceili(float(limpieza.mensual.hasta)-game.sim.ahora()))
		var renueva = bool(limpieza.mensual.renovar)
		filas.append({"titulo":game.sim.Limpieza.servicio(str(limpieza.mensual.id)).nombre,"detalle":"Limpieza · %s en %d %s" % ["renueva" if renueva else "termina",quedan,"día" if quedan==1 else "días"],"boton":"No renovar" if renueva else "Renovar","accion":func(): game.renovar_limpieza(not renueva)})
	if game.tecnico.contratado:
		filas.append({"titulo":"Leo","detalle":"Entrenador · %d al día"%game.tecnico.SUELDO,"boton":"Despedir","accion":game.tecnico.alternar.bind(game)})
	for i in equipo.size():
		var fila = equipo[i]
		fila.fila.visible = i<filas.size()
		if i>=filas.size(): continue
		fila.titulo.text = filas[i].titulo
		fila.detalle.text = filas[i].detalle
		fila.boton.text = filas[i].boton
		fila.fila.set_meta("accion",filas[i].accion)

func _actualizar_gastos():
	var lista: Array = game.gastos_mensuales()
	var suma = 0
	for gasto in lista: suma += int(gasto.monto)
	# Los servicios básicos tienen su lugar; todavía no se cobran.
	lista.append({"nombre":"Agua, luz e internet","monto":0})
	for i in gastos.size():
		gastos[i].concepto.text = str(lista[i].nombre) if i<lista.size() else ""
		gastos[i].monto.text = ("—" if int(lista[i].monto)==0 else str(int(lista[i].monto))) if i<lista.size() else ""
	var ingresos = Billing.month_total(game.sim.month_calendar())
	total.text = "Total: %d monedas" % suma
	balance.text = "Cuotas previstas %d · saldo %s%d" % [ingresos,"+" if ingresos>=suma else "−",absi(ingresos-suma)]
	balance.add_theme_color_override("font_color",ui.accent if ingresos>=suma else UITheme.CORAL)
