extends RefCounted

# Fichas (tarjetas.gd) de las secciones "Marketing" y "Personal" del
# catálogo: campañas, influencers, recepción y limpieza.

const MarketingContent = preload("res://scripts/marketing_content.gd")
const Influencers = preload("res://scripts/influencers.gd")
const Limpieza = preload("res://scripts/limpieza.gd")
const Limpiador = preload("res://scripts/limpiador.gd")
const Recepcion = preload("res://scripts/receptionists.gd")
const ArteMarketing = preload("res://scripts/arte_marketing.gd")
const Retrato = preload("res://scripts/retrato.gd")
const Content = preload("res://scripts/content.gd")
const EFECTO = {"social":"Más fama y 1 visitante\nnuevo por día, 7 días","promo":"Mitad de cuota el primer\nmes: se anotan más","billboard":"Fama diaria y un frente\nmás atractivo, 28 días","music":"Atrae miradas y mejora\nel ánimo al llegar"}
const EFECTO_INFLUENCER = {"luli":"Va a cualquier gimnasio\ny lo cuenta en sus redes","titan":"Exigente. Si le gusta,\nllega gente 7 días"}
const FONDO_CAMPANA = {"social":Color("b4cfe0"),"promo":Color("a9bc7e"),"billboard":Color("c7d9e6"),"music":Color("dcc1d6")}

var game

func _init(escena):
	game = escena

static func _mayuscula(texto: String) -> String:
	return texto.left(1).to_upper()+texto.substr(1)

# --- Marketing ---

func marketing() -> Array:
	return MarketingContent.listed().map(_campana)+Influencers.ALL.map(_influencer)

func _campana(entry: Dictionary) -> Dictionary:
	var id = str(entry.id)
	var dia = game.sim.today()
	var activa = game.sim.marketing.is_active(id,dia)
	var bloqueo = game.sim.campaign_blocker(id)
	var sin_fin = int(entry.get("days",0))==0
	var costo = MarketingContent.cost_text(entry)
	var ficha = {"id":"marketing:"+id,"titulo":entry.name,"detalle":EFECTO.get(id,entry.blurb),"color":FONDO_CAMPANA.get(id,Color("a9bc7e")),"dibujo":ArteMarketing.de_campana(id),"nota":entry.blurb,"accion":func(): game.start_campaign(id)}
	if activa and sin_fin:
		ficha.merge({"etiqueta":"Encendida","boton":"Apagar","activo":true,"accion":func(): game.stop_campaign(id)},true)
		return ficha
	var quedan = game.sim.marketing.days_left(id,dia)
	ficha.etiqueta = "Quedan %d días" % quedan if activa and quedan!=1 else ("Último día" if activa else "Campaña")
	ficha.activo = bloqueo.is_empty()
	if activa: ficha.boton = "Renovar · %d" % int(entry.cost) if ficha.activo else "En marcha"
	else: ficha.boton = costo if ficha.activo else _mayuscula(bloqueo)
	return ficha

func _influencer(entry: Dictionary) -> Dictionary:
	var id = str(entry.id)
	var bloqueo = game.sim.influencer_blocker(id)
	var ficha = {"id":"influencer:"+id,"titulo":entry.name,"detalle":EFECTO_INFLUENCER.get(id,entry.blurb),"color":Color("e3bfa6") if id=="luli" else Color("b7b3cf"),"etiqueta":"Influencer","boton":"Invitar · %d" % int(entry.cost) if bloqueo.is_empty() else _mayuscula(bloqueo),"activo":bloqueo.is_empty(),"nota":entry.blurb,"dibujo":func(lienzo): Retrato.pintar(lienzo,func(): return Retrato.cliente(Content.person(id)),"wave" if id=="luli" else "flex"),"accion":func(): game.book_influencer(id)}
	if game.sim.influencers.booked.has(id): ficha.boton = "Viene hoy" if int(game.sim.influencers.booked[id])<=game.sim.today() else "Viene mañana"
	return ficha

# --- Personal ---

func personal() -> Array:
	return Recepcion.EQUIPO.keys().map(_recepcion)+Limpieza.SERVICIOS.map(_limpieza)+[_instructor()]

func _instructor():
	var t = game.tecnico
	return {"id":"instructor","grupo":"Entrenamiento","titulo":"Leo","detalle":"Asiste a tus clientes\n%d monedas por día"%t.SUELDO,
		"color":Color("f6cb83"),"etiqueta":"De turno" if t.contratado else "Entrenador",
		"boton":"Despedir" if t.contratado else "Contratar","activo":true,"nota":"Pueden entrenar juntos. Leo atiende las consultas pendientes.",
		"dibujo":func(lienzo): Retrato.pintar(lienzo,t.persona),"accion":func(): t.alternar(game)}

func _recepcion(id: String) -> Dictionary:
	var perfil: Dictionary = Recepcion.EQUIPO[id]
	var de_turno = id==game.de_turno
	var boton = "De turno" if de_turno else ("Asignar turno" if id in game.plantilla else "Contratar · %d/día" % perfil.sueldo)
	return {"id":"recepcion:"+id,"grupo":"Recepción","titulo":perfil.nombre,"detalle":"Velocidad %d · Encanto %d\nVentas %d" % [perfil.speed,perfil.charm,perfil.sales],"color":Color("a9bc7e"),"etiqueta":"De turno" if de_turno else "Recepción","boton":boton,"activo":not de_turno,"nota":perfil.lema,"dibujo":func(lienzo): Retrato.pintar(lienzo,func(): return Retrato.recepcion(perfil)),"accion":func(): game.elegir_recepcionista(id)}

func _limpieza(entry: Dictionary) -> Dictionary:
	var id = str(entry.id)
	var limpieza = game.sim.limpieza
	var bloqueo = game.sim.bloqueo_limpieza(id)
	var contratado = id in limpieza.activos()
	var precio = limpieza.precio(id,game.sim.ahora())
	var boton = "%d %s" % [precio,"por mes" if entry.mensual else "por un día"]
	if entry.mensual and not limpieza.mensual.is_empty(): boton = "Cambiar · %d" % precio if precio>0 else "Cambiar sin costo"
	if contratado: boton = "Trabajando"
	elif not bloqueo.is_empty(): boton = _mayuscula(bloqueo)
	var nota = "Limpia todos los días; se paga una vez por mes." if entry.mensual else "Una jornada suelta: sale más cara por día que el servicio mensual."
	return {"id":"limpieza:"+id,"grupo":"Limpieza","titulo":entry.nombre,"detalle":"Rapidez %d · Detalle %d\n%s" % [entry.rapidez,entry.detalle,"Siempre limpiando" if entry.mensual else "Solo por un día"],"color":Color("a9cfd6") if entry.mensual else Color("e6cf98"),"etiqueta":"Contratada" if contratado else ("Limpieza mensual" if entry.mensual else "Limpieza de un día"),"boton":boton,"activo":bloqueo.is_empty(),"nota":nota,"dibujo":func(lienzo): Retrato.pintar(lienzo,func(): return Limpiador.persona(id)),"accion":func(): game.contratar_limpieza(id)}
