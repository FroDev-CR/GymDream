extends RefCounted

# Game rules: calendar, visit scoring, economy and reputation.
# It holds no scene nodes, so the same rules can later be replayed on a
# server to verify a week's results.

const Content = preload("res://scripts/content.gd")
const Schedule = preload("res://scripts/schedule.gd")
const Goals = preload("res://scripts/goals.gd")
const Members = preload("res://scripts/members.gd")
const Billing = preload("res://scripts/billing.gd")
const Pricing = preload("res://scripts/pricing.gd")
const Personalities = preload("res://scripts/personalities.gd")
const Fame = preload("res://scripts/fame.gd")
const Marketing = preload("res://scripts/marketing.gd")
const MarketingContent = preload("res://scripts/marketing_content.gd")
const Influencers = preload("res://scripts/influencers.gd")
const Limpieza = preload("res://scripts/limpieza.gd")
const DAY_LENGTH = 96.0
const START_CLOCK = 11.0
const START_COINS = 2000
const START_REPUTATION = 50.0
const WALKOUT_SCORE_CAP = 23
const REPUTATION_WEIGHT = 0.085
const MAX_EXPECTATION = 12.0

var coins = START_COINS
var visits = 0
var reputation = START_REPUTATION
var reviews_count = 0
var customer_progress: Dictionary = {}
var last_visit: Dictionary = {}
var week_day = 0
var week_number = 1
var day_clock = START_CLOCK
var next_appointment = 0
var level = 1
# Saved seed for every random decision; see schedule.gd.
var seed = 0
var day_schedule: Array = []
var week_stats: Dictionary = {}
var goals: Array = []
# Closed weeks by number: score, visits, average and goals completed.
var week_history: Dictionary = {}
# Rule events (goal completed, week closed) for the scene to announce.
var events: Array = []
# Appointments that came due while their client was still in the gym.
var pending_appointments: Array = []
# Memberships and the monthly fee (docs/plan-v2.md, 4).
var members = Members.new()
var billing = Billing.new()
# Fame, 0..100 (docs/plan-v2.md, 5.1): updated when each day closes from
# the day's word of mouth (fame_day), campaigns and the street front.
var fame = Fame.START
var fame_day: Dictionary = Fame.empty_day()
# Change of fame when the last day closed, for the trend arrow.
var fame_trend = 0.0
# Running marketing actions (docs/plan-v2.md, 5.2).
var marketing = Marketing.new()
# Influencer bookings and their last visit day (docs/plan-v2.md, 5.3).
var influencers: Dictionary = Influencers.empty_state()
# Stains and cleaning services (docs/plan-v2.md, 5.4).
var limpieza = Limpieza.new()
# What the club offers today, pushed by the scene: machine kinds, average
# quality, services, the street front's appeal, the map's foot traffic and
# the receptionist's sales skill. Not saved; the scene sends it again.
var offer: Dictionary = {"machine_kinds":1,"avg_quality":65.0,"services":0,"street_appeal":0.0,"foot_traffic":1.0,"sales":50.0}

func _init():
	reset()

func reset():
	coins = START_COINS
	visits = 0
	reputation = START_REPUTATION
	reviews_count = 0
	customer_progress = {}
	last_visit = {}
	week_day = 0
	week_number = 1
	day_clock = START_CLOCK
	next_appointment = 0
	pending_appointments = []
	level = 1
	seed = new_seed()
	week_stats = Goals.empty_stats()
	goals = Goals.pick(seed,week_number,level)
	week_history = {}
	events = []
	members = Members.new()
	billing = Billing.new()
	fame = Fame.START
	fame_day = Fame.empty_day()
	fame_trend = 0.0
	marketing = Marketing.new()
	influencers = Influencers.empty_state()
	limpieza = Limpieza.new()
	build_day_schedule()

static func new_seed() -> int:
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi()

func build_day_schedule():
	day_schedule = _with_guests(Schedule.build_members(seed,week_number,week_day,level,fame,customer_progress,members.roster,visitor_draw(today())),today())

# Adds the influencers booked for `day`, in their personality's slot.
func _with_guests(schedule: Array, day: int) -> Array:
	var booked: Dictionary = influencers.booked
	var result = schedule.duplicate()
	var key = "%d:%d" % [floori(day/7.0)+1,posmod(day,7)]
	for id in booked:
		if int(booked[id])!=day or result.any(func(entry): return entry.id==id): continue
		result.append(Schedule._member_entry(seed,key,str(id),personality_of(str(id)),float(Content.person(str(id)).mood),"influencer"))
	result.sort_custom(func(a,b): return float(a.at)<float(b.at))
	for i in range(1,result.size()):
		if float(result[i].at)<=float(result[i-1].at): result[i].at = float(result[i-1].at)+0.5
	return result

# What brings day pass visitors on `day` besides fame and level: the map's
# foot traffic and the campaigns running then.
func visitor_draw(day: int) -> Dictionary:
	var retornos = []
	# Dar una segunda oportunidad después de dos semanas. Si el club se
	# queda sin socios también debe haber una vía para recuperarlo.
	var vacio = members.active_count()==0
	for id in members.roster:
		var socio = members.roster[id]
		if socio.active or day-int(socio.get("left_day",day))<(1 if vacio else 14): continue
		if not vacio and (reputation<55 or limpieza.nivel()<70): continue
		if price_pain(id)>0.01: continue
		if (day-int(socio.left_day))%7==0 or vacio: retornos.append(id)
	# Durante la apertura el público llega a probar el club. Cada alta
	# sustituye gradualmente estas invitaciones por visitas regulares.
	var apertura = maxi(1 if vacio else 0,4-floori(members.roster.size()/2.0))
	return {"apertura":apertura,"retornos":retornos,"traffic":float(offer.get("foot_traffic",1.0)),"prospects":marketing.prospects_per_day(day),"traits":marketing.prospect_traits(day)}

# Absolute day: 0 is Monday of week 1.
func today() -> int:
	return Billing.day_index(week_number,week_day)

func todays_schedule() -> Array:
	return day_schedule

# The next appointment still to come today, or the first one tomorrow
# (as tomorrow looks today; moods can still change it).
func next_appointment_preview() -> Dictionary:
	for i in range(next_appointment,day_schedule.size()):
		if not day_schedule[i].get("skipped",false): return {"entry":day_schedule[i],"day":week_day}
	var tomorrow = (week_day+1)%7
	var tomorrow_week = week_number+(1 if tomorrow==0 else 0)
	var upcoming = _with_guests(Schedule.build_members(seed,tomorrow_week,tomorrow,level,fame,customer_progress,members.roster,visitor_draw(today()+1)),today()+1)
	if upcoming.is_empty(): return {}
	return {"entry":upcoming[0],"day":tomorrow}

# Skips appointments whose time already passed, e.g. after loading a save.
func skip_past_appointments():
	var schedule = todays_schedule()
	next_appointment = 0
	while next_appointment<schedule.size() and float(schedule[next_appointment].at)<=day_clock:
		next_appointment += 1

# Moves the clock forward. `is_free(id)` tells whether a client is outside
# the gym. Returns the appointments to start now and whether state changed.
func advance_calendar(dt: float, is_free: Callable) -> Dictionary:
	var changed = false
	day_clock += dt
	if day_clock>=DAY_LENGTH:
		_close_day()
		day_clock = fmod(day_clock,DAY_LENGTH)
		week_day = (week_day+1)%7
		if week_day==0: _close_week()
		next_appointment = 0
		pending_appointments = []
		_start_day()
		build_day_schedule()
		changed = true
	var start: Array = []
	var claimed = {}
	var still_waiting: Array = []
	for entry in pending_appointments:
		if is_free.call(entry.id) and not claimed.has(entry.id):
			start.append(entry)
			claimed[entry.id] = true
		else: still_waiting.append(entry)
	pending_appointments = still_waiting
	var schedule = todays_schedule()
	while next_appointment<schedule.size() and float(schedule[next_appointment].at)<=day_clock:
		var entry = schedule[next_appointment]
		if entry.get("skipped",false):
			next_appointment += 1
			continue
		if is_free.call(entry.id) and not claimed.has(entry.id):
			start.append(entry)
			claimed[entry.id] = true
		else: pending_appointments.append(entry)
		next_appointment += 1
		changed = true
	return {"start":start,"changed":changed}

# Rower and free-weight fans switch to their equipment whenever a usable one
# is installed; everyone else (and fans in a gym without one) keeps the
# scheduled machine. `ready` maps a kind to whether one is usable; a bare
# bool means the rower alone.
func preferred_machine(id: String, scheduled: String, ready) -> String:
	var usable: Dictionary = ready if ready is Dictionary else {"rower":bool(ready)}
	if usable.get("rower",false) and id in Content.ROWER_FANS: return "rower"
	for kind in Content.STRENGTH_FANS:
		if usable.get(kind,false) and id in Content.STRENGTH_FANS[kind]: return kind
	return scheduled

# Scores one visit. `c` carries the client's profile, mood, wait time and
# the bike used; the result is the satisfaction breakdown shown to players.
func score_visit(c: Dictionary, trained: bool) -> Dictionary:
	var wait_score = clampf(100.0-float(c.waited)*70.0/float(c.profile.patience),0.0,100.0)
	var comfort = 0.0
	var quality = 0.0
	var condition = 0.0
	var steps: Array = c.get("step_stats",[])
	if trained and not steps.is_empty():
		# A routine: the machines used weigh the same.
		for step in steps:
			comfort += float(step.comfort)/steps.size()
			quality += float(step.quality)/steps.size()
			condition += float(step.condition)/steps.size()
	elif trained:
		if c.preference in Content.MACHINE_KINDS:
			var model = Content.machine_stats(c.preference,str(c.machine_item.get("model","kora")))
			comfort = float(model.comfort)
			quality = float(model.quality)
			condition = float(c.machine_item.get("condition",100))
		else:
			comfort = 68.0
			quality = 65.0
			condition = 85.0
	var amenity_score = 95.0 if c.amenity_used else 35.0
	var score = clampi(roundi(wait_score*float(c.profile.wait)+comfort*float(c.profile.comfort)+quality*float(c.profile.quality)+amenity_score*float(c.profile.amenity)+condition*0.10+(float(c.get("mood_today",c.mood))-50.0)*0.08+_routine_bonus(c)+float(offer.get("visit_bonus",0.0))+limpieza.puntos_visita()),0,100)
	if trained:
		# La variedad cuenta por tipo utilizable, no por copias ni por precio.
		var tipos = int(offer.get("machine_kinds",1))
		var variedad = [15,12,8,4,2,0][clampi(tipos,0,5)]
		score -= variedad
		# From week two, better equipment absorbs higher client expectations.
		score = clampi(score-roundi(expectation_penalty(comfort,quality)),0,100)
	if not trained: score = mini(score,WALKOUT_SCORE_CAP)
	return {"score":score,"wait":wait_score,"comfort":comfort,"quality":quality,"condition":condition,"amenity":amenity_score}

# Routine extras: vain clients enjoy the mirror; every step skipped for a
# queue hurts.
const MIRROR_BONUS = 6.0
const SKIPPED_STEP_PENALTY = 8.0
func _routine_bonus(c: Dictionary) -> float:
	var bonus = -SKIPPED_STEP_PENALTY*float(c.get("skipped_steps",0))
	if c.get("mirror_used",false): bonus += MIRROR_BONUS*float(personality_of(str(c.id)).get("vanity",0.0))
	return bonus

func expectation_pressure() -> float:
	return minf(MAX_EXPECTATION,maxf(0.0,float(week_number-1)*1.25))

func expectation_penalty(comfort: float, quality: float) -> float:
	var equipment_relief = maxf(0.0,(comfort+quality)*0.5-50.0)*0.35
	return maxf(0.0,expectation_pressure()-equipment_relief)

# Applies a scored visit to the client, reputation and economy.
# Returns the coins paid for the visit (0 when the client left).
func record_visit(c: Dictionary, trained: bool, result: Dictionary, review: String) -> int:
	var score = int(result.score)
	c.last_score = score
	# Una buena visita sostiene el ánimo. Una nota mediocre repetida ya no
	# lleva a todos al máximo. El humor reacciona antes que la lealtad.
	var objetivo = clampf((score-60)*1.6+60,0,100)
	c.mood = clampi(roundi(lerpf(float(c.mood),objetivo,0.30)),0,100)
	c.loyalty = clampi(roundi(lerpf(float(c.loyalty),objetivo,0.13)),0,100)
	customer_progress[c.id] = {"mood":c.mood,"loyalty":c.loyalty,"last_score":score}
	reviews_count += 1
	reputation = lerpf(reputation,float(score),0.18 if reviews_count<=10 else REPUTATION_WEIGHT)
	fame_day = Fame.count_visit(fame_day,score)
	if influencers.booked.has(str(c.id)): _influencer_posts(str(c.id),score)
	last_visit = {"id":c.id,"name":c.profile.name,"score":score,"wait":roundi(result.wait),"comfort":roundi(result.comfort),"quality":roundi(result.quality),"condition":roundi(result.condition),"amenity":roundi(result.amenity),"review":review,"trained":trained}
	week_stats.reviews += 1
	week_stats.score_total += score
	if not trained:
		week_stats.walkouts += 1
		_check_goals(false)
		return 0
	week_stats.visits += 1
	if score>=Goals.HAPPY_SCORE: week_stats.happy += 1
	# Guests are paid by the club; they neither pay nor sign up.
	if Content.is_guest(str(c.id)):
		visits += 1
		_check_goals(false)
		return 0
	# Members already paid the month; everyone else pays a day pass and may
	# sign up afterwards, paying their first month right away.
	var pay = 0
	if not members.is_member(c.id):
		pay = int(Content.VISIT_PAY.get(c.preference,Content.VISIT_PAY.treadmill))+maxi(0,(score-60)/10)
		coins += pay
		pay += _consider_joining(c.id,score)
		c.mood = mood_of(c.id)
	visits += 1
	_check_goals(false)
	return pay

# --- Memberships (docs/plan-v2.md, 4) ---

func personality_of(id: String) -> Dictionary:
	var record: Dictionary = members.member(id)
	if not record.is_empty(): return Personalities.get_personality(str(record.personality))
	return Personalities.get_personality(Personalities.of_profile(Content.person(id)))

# The offer as clients see it today, with fame and reputation.
func club_offer() -> Dictionary:
	var result = offer.duplicate()
	result.fame = fame
	result.reputation = reputation
	return result

func reference_price() -> int:
	return roundi(Pricing.reference_price(club_offer()))

# Una guía conservadora en los mismos pasos que el control de cuota.
func cuota_sugerida() -> int:
	return Billing.clamp_fee(floori(Pricing.reference_price(club_offer())*0.90/Billing.FEE_STEP)*Billing.FEE_STEP)

# How much the current fee hurts this person (0 = within their tolerance).
func price_pain(id: String, fee_value: float = -1.0) -> float:
	var tolerance = Pricing.tolerance(Pricing.reference_price(club_offer()),float(personality_of(id).price))
	return Pricing.pain(float(billing.fee) if fee_value<0.0 else fee_value,tolerance)

func mood_of(id: String) -> float:
	return float(customer_progress.get(id,{}).get("mood",Content.person(id).mood))

func _set_mood(id: String, value: float):
	var entry: Dictionary = customer_progress.get(id,{"mood":Content.person(id).mood,"loyalty":50,"last_score":-1}).duplicate()
	entry.mood = clampi(roundi(value),0,100)
	customer_progress[id] = entry

# A day-pass visitor decides whether to sign up after the visit. Returns
# the first month's fee when they do.
func _consider_joining(id: String, score: int) -> int:
	var day = today()
	var retorno = members.roster.has(id) and not members.is_member(id)
	if retorno and score<60: return 0
	var chance = Pricing.join_chance(float(score),price_pain(id),marketing.join_multiplier(day),float(offer.get("sales",50.0)))
	if Schedule.roll(seed,"join:%d:%s" % [day,id])>=chance: return 0
	if retorno: _set_mood(id,maxf(mood_of(id),float(score)))
	members.join(id,Personalities.of_profile(Content.person(id)),day)
	var amount = roundi(billing.fee*marketing.first_charge(day))
	_charge(id,day,amount)
	events.append({"type":"joined","id":id,"amount":amount,"promo":amount<billing.fee})
	return amount

func _charge(id: String, day: int, amount: int = -1):
	var paid = billing.fee if amount<0 else amount
	coins += paid
	billing.record(day,id,paid)

# --- Fame and marketing (docs/plan-v2.md, 5) ---

# Street appeal of the club's front: what the scene reports plus rented signs.
func street_appeal() -> float:
	return float(offer.get("street_appeal",0.0))+marketing.street_appeal(today())

func music_outside() -> bool:
	return marketing.music(today())

# End of a day: word of mouth, campaigns and the front turn into fame.
func _close_day():
	var before = fame
	fame = Fame.next_value(fame,reputation,marketing.fame_per_day(today()),street_appeal(),fame_day)
	fame = clampf(fame+limpieza.fama_del_dia(),0.0,100.0)
	fame_trend = fame-before
	fame_day = Fame.empty_day()
	events.append({"type":"fame","value":fame,"delta":fame_trend,"before":before})

# "" when the action can start (or renew) now, else the reason.
func campaign_blocker(id: String) -> String:
	return marketing.blocker(id,today(),coins,fame,level)

# Starts or renews a marketing action and pays for it. Prospects it brings
# start with tomorrow's schedule. Returns {"ok":bool,"reason":text}.
func start_campaign(id: String) -> Dictionary:
	var reason = campaign_blocker(id)
	if not reason.is_empty(): return {"ok":false,"reason":reason}
	var renewing = marketing.is_active(id,today())
	coins -= marketing.start(id,today())
	events.append({"type":"campaign","id":id,"active":true,"renewed":renewing})
	return {"ok":true,"reason":""}

# Switches off an action that runs until stopped (music); paid ones that
# last a fixed time keep running.
func stop_campaign(id: String) -> bool:
	if not marketing.is_active(id,today()) or int(MarketingContent.action(id).get("days",0))>0: return false
	marketing.stop(id)
	events.append({"type":"campaign","id":id,"active":false})
	return true

# Morning bills: ended actions drop out and daily ones are paid, or switched
# off when the coins do not reach.
func _run_marketing(day: int):
	for id in marketing.expire(day): events.append({"type":"campaign","id":id,"active":false,"ended":true})
	var bills: Dictionary = marketing.daily_cost(day)
	for id in bills:
		if coins>=int(bills[id]):
			coins -= int(bills[id])
		else:
			marketing.stop(id)
			events.append({"type":"campaign","id":id,"active":false,"unpaid":true})

# --- Influencers (docs/plan-v2.md, 5.3) ---

func influencer_blocker(id: String) -> String:
	return Influencers.blocker(id,today(),coins,fame,level,club_offer(),influencers)

# Books a visit for tomorrow and pays for it. Returns {"ok","reason","day"}.
func book_influencer(id: String) -> Dictionary:
	var reason = influencer_blocker(id)
	if not reason.is_empty(): return {"ok":false,"reason":reason}
	coins -= int(Influencers.get_influencer(id).cost)
	influencers.booked[id] = today()+1
	events.append({"type":"influencer_booked","id":id})
	return {"ok":true,"reason":"","day":today()+1}

# The post after the visit: fame by how it went, and the buzz of the
# demanding ones.
func _influencer_posts(id: String, score: int):
	influencers.booked.erase(id)
	influencers.last[id] = today()
	var gain = Influencers.fame_gain(id,score)
	fame = clampf(fame+gain,0.0,100.0)
	var buzz = str(Influencers.get_influencer(id).get("buzz",""))
	if not buzz.is_empty() and gain>0.0: marketing.start(buzz,today()+1)
	events.append({"type":"influencer_post","id":id,"score":score,"fame":gain,"buzz":not buzz.is_empty() and gain>0.0})

# Bookings whose day passed without a visit are dropped (no refund: the
# influencer came and found nobody to let them in, or never showed).
func _drop_missed_bookings(day: int):
	for id in influencers.booked.keys():
		if int(influencers.booked[id])<day:
			influencers.booked.erase(id)
			influencers.last[id] = day-1
			events.append({"type":"influencer_missed","id":id})

# --- Cleaning (docs/plan-v2.md, 5.4) ---

# Absolute time in days, with the hour as a fraction.
func ahora() -> float:
	return float(today())+day_clock/DAY_LENGTH

func bloqueo_limpieza(id: String) -> String:
	return limpieza.bloqueo(id,ahora(),coins)

func contratar_limpieza(id: String) -> Dictionary:
	var reason = bloqueo_limpieza(id)
	if not reason.is_empty(): return {"ok":false,"reason":reason}
	coins -= limpieza.contratar(id,ahora())
	events.append({"type":"cleaning_on","id":id,"renewed":false})
	return {"ok":true,"reason":""}

# Services that ran out: the monthly one renews while there are coins.
func vencer_limpieza():
	var result = limpieza.vencer(ahora(),coins)
	coins -= int(result.cobro)
	if not str(result.renovado).is_empty(): events.append({"type":"cleaning_on","id":result.renovado,"renewed":true})
	for ended in result.terminados: events.append({"type":"cleaning_off","id":ended.id,"unpaid":ended.sin_pago})

# Start of a day: members due today renew (or cancel) and pay.
func _start_day():
	var day = today()
	_run_marketing(day)
	_drop_missed_bookings(day)
	var paid = 0
	var total = 0
	for id in members.due_on(day):
		if billing.paid(day,id): continue
		var record: Dictionary = members.member(id)
		if day>int(record.joined_day):
			var chance = Pricing.leave_chance(mood_of(id),price_pain(id))
			if Schedule.roll(seed,"renew:%d:%s" % [day,id])<chance:
				members.leave(id,day)
				events.append({"type":"left","id":id,"reason":_leaving_reason(id)})
				continue
		_charge(id,day)
		paid += 1
		total += billing.fee
	if paid>0: events.append({"type":"fees","count":paid,"amount":total})

func _leaving_reason(id: String) -> String:
	if price_pain(id)>0 and mood_of(id)>=50: return "Dejo el club: está muy caro para lo que ofrece."
	return "Dejo el club: no me sentía a gusto entrenando ahí."

# Changes the monthly fee. Members react to the change against what the
# club offers. Returns {"fee","upset":[ids],"pleased":n}.
func set_fee(value: int) -> Dictionary:
	var old_fee = billing.fee
	var new_fee = billing.set_fee(value)
	var upset: Array = []
	var pleased = 0
	if new_fee!=old_fee:
		for id in members.active():
			var change = Pricing.fee_change_mood(price_pain(id,float(old_fee)),price_pain(id,float(new_fee)))
			if is_zero_approx(change): continue
			var antes = mood_of(id)
			if change>0: change = minf(change,maxf(0,75-antes))
			if is_zero_approx(change): continue
			_set_mood(id,antes+change)
			if change<0.0: upset.append(id)
			else: pleased += 1
		events.append({"type":"fee","fee":new_fee,"old":old_fee,"upset":upset,"pleased":pleased})
	return {"fee":new_fee,"upset":upset,"pleased":pleased}

# Income calendar of `month` (1-based); the current month by default.
func month_calendar(month: int = 0) -> Array:
	return billing.month_calendar(month if month>0 else Billing.month_of(today()),members.active(),today())

func weekly_score() -> int:
	return Goals.weekly_score(week_stats)

func pop_events() -> Array:
	var result = events
	events = []
	return result

func _check_goals(week_over: bool):
	for goal in Goals.update(goals,week_stats,reputation,week_over):
		coins += int(goal.reward)
		events.append({"type":"goal","goal":goal})

# Settles the week: last goals, saved score, then a fresh set of goals.
func _close_week():
	_check_goals(true)
	var done = 0
	for goal in goals:
		if goal.done: done += 1
	var average = float(week_stats.score_total)/maxf(1.0,float(week_stats.reviews))
	var summary = {"score":weekly_score(),"visits":int(week_stats.visits),"average":roundi(average),"goals_done":done}
	week_history[str(week_number)] = summary
	events.append({"type":"week","week":week_number,"summary":summary})
	week_number += 1
	week_stats = Goals.empty_stats()
	goals = Goals.pick(seed,week_number,level)

# Highest level whose visit and reputation requirements are met.
func earned_level() -> int:
	var result = 1
	for i in range(Content.LEVELS.size()):
		if visits>=int(Content.LEVELS[i].visits) and reputation>=float(Content.LEVELS[i].reputation): result = i+1
	return result

# Raises the gym level if earned. Returns the new level, or 0 if unchanged.
func update_level() -> int:
	var earned = earned_level()
	if earned<=level: return 0
	level = earned
	return level

func is_unlocked(kind: String, model_id: String = "kora") -> bool:
	return Content.unlock_level(kind,model_id)<=level

# Progress toward the next level, 0..1 for each requirement.
func level_progress() -> Dictionary:
	if level>=Content.MAX_LEVEL: return {"next":0,"visits":1.0,"reputation":1.0,"need_visits":0,"need_reputation":0.0}
	var goal = Content.LEVELS[level]
	return {"next":level+1,"visits":clampf(float(visits)/maxf(1.0,float(goal.visits)),0.0,1.0),"reputation":clampf(reputation/maxf(1.0,float(goal.reputation)),0.0,1.0),"need_visits":int(goal.visits),"need_reputation":float(goal.reputation)}

func amenity_sale(kind: String) -> int:
	var earned = int(Content.AMENITY_SALE.get(kind,0))
	coins += earned
	week_stats.amenities += 1
	_check_goals(false)
	return earned

func to_dict() -> Dictionary:
	return {"coins":coins,"visits":visits,"week_day":week_day,"week_number":week_number,"day_clock":day_clock,"reputation":reputation,"reviews_count":reviews_count,"customer_progress":customer_progress,"last_visit":last_visit,"pending_appointments":pending_appointments,"level":level,"seed":seed,"day_schedule":day_schedule,"week_stats":week_stats,"goals":goals,"week_history":week_history,"members":members.to_dict(),"billing":billing.to_dict(),"fame":fame,"fame_day":fame_day,"fame_trend":fame_trend,"marketing":marketing.to_dict(),"influencers":influencers,"cleaning":limpieza.to_dict()}

func from_dict(data: Dictionary):
	coins = maxi(0,int(data.get("coins",START_COINS)))
	visits = maxi(0,int(data.get("visits",0)))
	week_day = clampi(int(data.get("week_day",0)),0,6)
	week_number = maxi(1,int(data.get("week_number",1)))
	day_clock = clampf(float(data.get("day_clock",START_CLOCK)),0.0,DAY_LENGTH-0.01)
	reputation = clampf(float(data.get("reputation",START_REPUTATION)),0.0,100.0)
	reviews_count = maxi(0,int(data.get("reviews_count",0)))
	if data.get("customer_progress",{}) is Dictionary: customer_progress = data.get("customer_progress",{})
	if data.get("last_visit",{}) is Dictionary: last_visit = data.get("last_visit",{})
	level = clampi(maxi(int(data.get("level",1)),earned_level()),1,Content.MAX_LEVEL)
	seed = int(data.get("seed",new_seed()))
	_read_memberships(data)
	_read_marketing(data)
	day_schedule = _clean_schedule(data.get("day_schedule",null))
	pending_appointments = _clean_pending(data.get("pending_appointments",[]))
	week_stats = _clean_stats(data.get("week_stats",{}))
	goals = _clean_goals(data.get("goals",null))
	week_history = {}
	var saved_history = data.get("week_history",{})
	if saved_history is Dictionary:
		for key in saved_history:
			var entry = saved_history[key]
			if str(key).is_valid_int() and entry is Dictionary:
				week_history[str(key)] = {"score":int(entry.get("score",0)),"visits":int(entry.get("visits",0)),"average":int(entry.get("average",0)),"goals_done":int(entry.get("goals_done",0))}
	events = []

# Antes del formato 10 no había matrículas ni recibos.
func _read_memberships(data: Dictionary):
	members = Members.new()
	billing = Billing.new()
	if data.has("members"):
		members.from_dict(data.get("members"))
		billing.from_dict(data.get("billing"))
		# En el primer mes, las altas negativas sin primer cobro eran ficticias.
		# Mantener las renovadas, las altas reales y todo el historial de pagos.
		if today()<Billing.MONTH_DAYS:
			for id in members.roster.keys():
				var ficha = members.member(id)
				if ficha.active and ficha.joined_day<0 and not billing.ledger.any(func(p): return p.id==id):
					members.roster.erase(id)
		fame = clampf(float(data.get("fame",10.0)),0.0,100.0)
	else:
		fame = clampf(10.0+(reputation-50.0)*0.3,0.0,100.0)

# Saves before marketing have none running and an empty day of word of mouth.
func _read_marketing(data: Dictionary):
	marketing = Marketing.new()
	marketing.from_dict(data.get("marketing",{}))
	fame_day = Fame.clean_day(data.get("fame_day",{}))
	fame_trend = clampf(float(data.get("fame_trend",0.0)),-100.0,100.0)
	influencers = Influencers.clean_state(data.get("influencers",{}))
	limpieza = Limpieza.new()
	limpieza.from_dict(data.get("cleaning",null),ahora())

func _clean_stats(saved) -> Dictionary:
	var result = Goals.empty_stats()
	if saved is Dictionary:
		for key in result: result[key] = maxi(0,int(saved.get(key,0)))
	return result

# Keeps saved goals if they are well formed; otherwise picks this week's set.
func _clean_goals(saved) -> Array:
	if not saved is Array or saved.size()!=Goals.GOALS_PER_WEEK: return Goals.pick(seed,week_number,level)
	var result = []
	for goal in saved:
		if not goal is Dictionary or not (str(goal.get("id","")) in Goals.OPTIONAL or str(goal.get("id",""))==Goals.ALWAYS): return Goals.pick(seed,week_number,level)
		result.append({"id":str(goal.id),"target":maxi(0,int(goal.get("target",0))),"progress":maxi(0,int(goal.get("progress",0))),"done":bool(goal.get("done",false)),"failed":bool(goal.get("failed",false)),"reward":maxi(0,int(goal.get("reward",0)))})
	return result

# Uses the saved schedule when every entry is a known client, else rebuilds.
func _clean_schedule(saved) -> Array:
	if not saved is Array or saved.size()>members.roster.size()+Content.PEOPLE.size():
		return Schedule.build_members(seed,week_number,week_day,level,fame,customer_progress,members.roster,visitor_draw(today()))
	var known = {}
	for profile in Content.PEOPLE: known[profile.id] = true
	var result: Array = []
	for entry in saved:
		if not entry is Dictionary or not known.has(str(entry.get("id",""))): return Schedule.build_members(seed,week_number,week_day,level,fame,customer_progress,members.roster,visitor_draw(today()))
		var machine = str(entry.get("machine",""))
		var clean = {"id":str(entry.id),"at":clampf(float(entry.get("at",0.0)),0.0,DAY_LENGTH),"machine":machine if machine in ["bike","rower","dumbbells","press"] else "treadmill","amenity":"drink" if entry.get("amenity","")=="drink" else "snack"}
		if entry.has("routine"): clean.routine = clampi(int(entry.routine),1,6)
		if entry.get("skipped",false): clean.skipped = true
		if entry.has("extra"): clean.extra = str(entry.extra)
		result.append(clean)
	result.sort_custom(func(a,b): return float(a.at)<float(b.at))
	return result

# Keeps only queued appointments that match today's schedule, once each.
func _clean_pending(saved) -> Array:
	var result: Array = []
	if not saved is Array: return result
	for entry in saved:
		if not entry is Dictionary: continue
		for scheduled in todays_schedule():
			if scheduled.id==str(entry.get("id","")) and is_equal_approx(float(scheduled.at),float(entry.get("at",-1.0))) and not result.has(scheduled):
				result.append(scheduled)
	return result
