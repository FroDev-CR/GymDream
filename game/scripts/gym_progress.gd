extends "res://scripts/gym_storey.gd"

const Fame = preload("res://scripts/fame.gd")
const MarketingContent = preload("res://scripts/marketing_content.gd")
const Influencers = preload("res://scripts/influencers.gd")
# Satisfaction every visit gets on maps known for calm and views (Monte),
# to make up for the fewer people passing by.
const CALM_MAP_BONUS = {"monte":3.0}
# Por puesto de parqueo: más gente de paso y visitas más cómodas, con tope.
const PARKING_TRAFFIC = 0.04
const MAX_PARKING_TRAFFIC = 0.3
const PARKING_BONUS = 0.4
const MAX_PARKING_BONUS = 3.0

# Tutorial, goal and level announcements.

# What the player reads after buying a piece: its name and what it does now.
static func placed_message(item: Dictionary) -> String:
	var kind = str(item.kind)
	if kind=="drink": return "Bebidas listas: los clientes compran una después de entrenar."
	if kind=="snack": return "Snacks listos: los clientes compran uno después de entrenar."
	if kind=="bike": return "¡Nuevo en el club! "+str(Content.bike(str(item.get("model","kora"))).name)+": ya entra en las rutinas de los clientes."
	if kind in Content.MACHINE_KINDS: return "¡Nuevo en el club! "+str(Content.machine_stats(kind).name)+": ya entra en las rutinas de los clientes."
	return "¡Listo! "+str(Content.FURNITURE.get(kind,{}).get("name","El objeto"))+" ya está en su lugar."

# Turns rule events from the simulation into player notices.
func _announce_events():
	for event in sim.pop_events():
		if event.type=="goal":
			ui.notify("Meta cumplida: "+Goals.describe(event.goal)+"  ·  +"+str(event.goal.reward)+" monedas")
			gym_audio.cue("chime")
			Celebration.confetti(ui.root,false)
			tutorial_event("goal_done")
		elif event.type=="fees":
			ui.notify("Cobraste %d %s del mes  ·  +%d monedas" % [int(event.count),"cuota" if int(event.count)==1 else "cuotas",int(event.amount)])
			gym_audio.cue("coin")
		elif event.type=="joined":
			ui.notify("¡%s se hizo socio del club!  ·  primera cuota +%d%s" % [str(Content.person(str(event.id)).name),int(event.amount)," (promo)" if event.get("promo",false) else ""])
			gym_audio.cue("chime")
		elif event.type=="left":
			record_comment(str(event.id),str(event.reason))
			ui.notify("%s dejó el club. Mirá Opiniones." % str(Content.person(str(event.id)).name))
		elif event.type=="fee":
			if event.upset.size()>0: ui.notify("Cuota en %d: %d %s quejan del aumento." % [int(event.fee),event.upset.size(),"socio se" if event.upset.size()==1 else "socios se"])
			elif int(event.pleased)>0: ui.notify("Cuota en %d: a tus socios les gustó la rebaja." % int(event.fee))
			else: ui.notify("Cuota mensual: %d monedas." % int(event.fee))
		elif event.type=="fame":
			_announce_fame(event)
		elif event.type=="campaign":
			_announce_campaign(event)
		elif str(event.type).begins_with("cleaning_"):
			_announce_cleaning(event)
		elif str(event.type).begins_with("influencer_"):
			_announce_influencer(event)
		elif event.type=="week":
			ui.notify("Semana "+str(event.week)+" cerrada  ·  puntaje "+str(event.summary.score)+"  ·  metas "+str(event.summary.goals_done)+"/"+str(Goals.GOALS_PER_WEEK))
			gym_audio.cue("chime")
		_save()
func tutorial_event(event: String):
	var advanced = tutorial.notify(event)
	if _tutorial_catch_up() or advanced: _tutorial_changed()
func skip_tutorial():
	tutorial.skip()
	_save()
	ui.refresh()
func _tutorial_catch_up() -> bool:
	var has_bike = false
	for item in decorations:
		if item.kind=="bike": has_bike = true
	var goal_done = false
	for goal in sim.goals:
		if goal.done: goal_done = true
	return tutorial.catch_up(has_bike,goal_done)
func _tutorial_changed():
	if tutorial.done: ui.notify("Tutorial completado. ¡Tu gimnasio ya está en marcha!")
	_save()
	ui.refresh()
func _announce_level(new_level: int):
	var unlocked = Content.unlocks_at(new_level)
	var newcomers = Content.people_unlocked_at(new_level)
	var partes = PackedStringArray()
	if not unlocked.is_empty(): partes.append("%d novedades en el catálogo"%unlocked.size())
	if not newcomers.is_empty(): partes.append("%d nuevos clientes"%newcomers.size() if newcomers.size()>1 else "1 cliente nuevo")
	var detalle = "   ·   ".join(partes) if not partes.is_empty() else ("¡Llegaste al nivel máximo!" if new_level==Content.MAX_LEVEL else "Tu club sigue creciendo")
	if new_level==Content.NIVEL_ENTRENADOR: detalle = "Ya podés entrar como entrenador personal"
	if new_level==Content.NIVEL_SALON: detalle = "Salón de eventos disponible en Construcción"
	gym_audio.cue("fanfare")
	Celebration.confetti(ui.root,true)
	Celebration.banner(ui,"¡Nivel %d!"%new_level,detalle)

# --- Memberships (docs/plan-v2.md, 4) ---

# What the club offers, as clients judge the monthly fee: kinds of usable
# machines (the starting treadmill counts), their average quality and the
# services on sale.
func membership_offer() -> Dictionary:
	var kinds = {"treadmill":true}
	var quality_total = 65.0
	var machines = 1
	var services = {}
	for item in decorations:
		var kind = str(item.kind)
		if kind in ["drink","snack"]: services[kind] = true
		if not kind in Content.MACHINE_KINDS or float(item.get("condition",100))<=20.0: continue
		kinds[kind] = true
		quality_total += float(_machine_stats(item).quality)
		machines += 1
	var appeal = 0.0
	for item in exterior_items(): appeal += float(item.get("street_appeal",0.0))
	# El parqueo trae gente de más lejos y la deja más contenta.
	var puestos = parqueo_puestos()
	var transito = float(map_traits().get("foot_traffic",1.0))*(1.0+minf(MAX_PARKING_TRAFFIC,puestos*PARKING_TRAFFIC))
	var bono = float(CALM_MAP_BONUS.get(str(map_traits().get("id","")),0.0))+minf(MAX_PARKING_BONUS,puestos*PARKING_BONUS)
	return {"machine_kinds":kinds.size(),"avg_quality":quality_total/float(machines),"services":services.size(),"street_appeal":appeal,"foot_traffic":transito,"sales":float(receptionist_stats().get("sales",50)),"visit_bonus":bono}

# --- Fame and marketing (docs/plan-v2.md, 5) ---

# Starts (or renews) a marketing action from the panel.
func start_campaign(id: String) -> Dictionary:
	sim.offer = membership_offer()
	var result = sim.start_campaign(id)
	if not result.ok: ui.notify(str(MarketingContent.action(id).get("name",id))+": "+str(result.reason)+".")
	_announce_events()
	_save()
	ui.refresh()
	return result

# Books an influencer for tomorrow from the panel.
func book_influencer(id: String) -> Dictionary:
	sim.offer = membership_offer()
	var result = sim.book_influencer(id)
	if not result.ok: ui.notify(str(Influencers.get_influencer(id).get("name",id))+": "+str(result.reason)+".")
	_announce_events()
	_save()
	ui.refresh()
	return result

func _announce_cleaning(event: Dictionary):
	var entry = Simulation.Limpieza.servicio(str(event.id))
	var name = str(entry.get("nombre",event.id))
	if str(event.type)=="cleaning_on":
		ui.notify(("Se renovó el servicio de limpieza de %s." if event.renewed else ("%s empieza a limpiar el club." if entry.mensual else "%s en marcha por un día.")) % name)
		gym_audio.cue("coin")
	elif event.unpaid: ui.notify("%s dejó de limpiar: no alcanzaron las monedas del mes." % name)
	else: ui.notify("%s terminó su trabajo en el club." % name)

func _announce_influencer(event: Dictionary):
	var name = str(Influencers.get_influencer(str(event.id)).get("name",event.id))
	match str(event.type):
		"influencer_booked":
			ui.notify(name+" viene mañana. Que encuentre el club impecable.")
			gym_audio.cue("coin")
		"influencer_missed": ui.notify(name+" no pudo entrenar en el club y canceló la publicación.")
		"influencer_post":
			var gain = float(event.fame)
			if gain>0.0:
				ui.notify("%s publicó su visita: +%d de fama%s." % [name,roundi(gain)," y llega gente nueva toda la semana" if event.get("buzz",false) else ""])
				gym_audio.cue("chime")
			else: ui.notify("%s publicó una mala reseña: %d de fama." % [name,roundi(gain)])
			fame_changed.emit(sim.fame)

func stop_campaign(id: String) -> bool:
	var stopped = sim.stop_campaign(id)
	_announce_events()
	_save()
	ui.refresh()
	return stopped

# Music plays outside when a speaker stands on the front or the marketing
# action is on.
func music_outside() -> bool:
	return sim.music_outside() or exterior_items().any(func(item): return bool(item.get("music",false)))

func _announce_campaign(event: Dictionary):
	var entry = MarketingContent.action(str(event.id))
	var name = str(entry.get("name",event.id))
	campaign_changed.emit(str(event.id),bool(event.active))
	if event.active:
		ui.notify(("Renovaste: " if event.get("renewed",false) else "En marcha: ")+name+".")
		gym_audio.cue("coin")
	elif event.get("unpaid",false): ui.notify(name+" se apagó: no alcanzaron las monedas.")
	elif event.get("ended",false): ui.notify(name+" terminó. Podés repetirla desde Marketing.")
	else: ui.notify(name+" apagada.")

func _announce_fame(event: Dictionary):
	fame_changed.emit(float(event.value))
	var before = Fame.describe(float(event.before))
	var now = Fame.describe(float(event.value))
	if before!=now: ui.notify(("La fama del club sube: " if float(event.delta)>0.0 else "La fama del club baja: ")+now.to_lower()+".")

# Sets the monthly fee; members' moods react and the clients in the scene
# pick up the new mood.
func set_membership_fee(value: int) -> Dictionary:
	sim.offer = membership_offer()
	var result = sim.set_fee(value)
	for c in clients:
		if sim.customer_progress.has(c.id): c.mood = int(sim.customer_progress[c.id].mood)
	_announce_events()
	_save()
	ui.refresh()
	return result
