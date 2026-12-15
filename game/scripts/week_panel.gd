extends Panel

# "Tu semana": the three weekly goals with their progress and reward, the
# road to the next gym level with what it unlocks, and who comes next today.
# Opened from the button under Opiniones; refreshed with the rest of the UI.
# Uses ui.gd's helpers.

const UITheme = preload("res://scripts/ui_theme.gd")
const Content = preload("res://scripts/content.gd")
const Goals = preload("res://scripts/goals.gd")
const WIDTH = 520.0
const HEIGHT = 536.0
const DONE = Color("5f9e72")
const NEXT_VISITS = 3

var ui
var game
var heading: Label
var goal_rows: Array = []
var level_title: Label
var visit_bar: Panel
var visit_text: Label
var reputation_bar: Panel
var reputation_text: Label
var unlock_text: Label
var agenda: Array = []
var last_week: Label

var alternar: Button
var agenda_card: Panel
var detalle := false

func build(owner_ui, parent: Control):
	ui = owner_ui
	game = owner_ui.game
	size = Vector2(WIDTH,HEIGHT)
	add_theme_stylebox_override("panel",UITheme.panel_style(UITheme.SURFACE))
	parent.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	heading = ui.club_sign(self,"Tu semana",Vector2(WIDTH-10,52),"target")
	ui.set_icon(ui.button(self,"",Vector2(WIDTH-55,12),Vector2(41,37),hide),"cross",16)
	for i in range(Goals.GOALS_PER_WEEK):
		goal_rows.append(_goal_row(Vector2(18,68+i*59)))
	var progreso = ui.panel(self,Vector2(18,250),Vector2(484,94),UITheme.CARD)
	level_title = ui.label(progreso,"",Vector2(12,13),17,ui.accent,208)
	alternar = ui.button(progreso,"Ver desbloqueos",Vector2(248,7),Vector2(220,34),_alternar)
	visit_text = ui.label(progreso,"",Vector2(18,45),14,ui.ink,211)
	visit_bar = ui._progress_bar(progreso,Vector2(18,70),Vector2(211,9),UITheme.GOLD)
	reputation_text = ui.label(progreso,"",Vector2(255,45),14,ui.ink,211)
	reputation_bar = ui._progress_bar(progreso,Vector2(255,70),Vector2(211,9),UITheme.ACCENT)
	agenda_card = ui.panel(self,Vector2(18,356),Vector2(484,134),UITheme.CARD)
	ui.label(agenda_card,"Próximas visitas",Vector2(12,10),17,ui.accent,460)
	for i in range(NEXT_VISITS):
		agenda.append(ui.label(agenda_card,"",Vector2(12,41+i*27),14,ui.ink,460))
	unlock_text = ui.parrafo(self,"",Vector2(30,354),Vector2(460,134),15,ui.ink)
	last_week = ui.label(self,"",Vector2(12,501),13,ui.muted,496)
	hide()

func _alternar():
	detalle = not detalle
	refresh()

func _goal_row(pos: Vector2) -> Dictionary:
	var card = ui.panel(self,pos,Vector2(WIDTH-36,52),UITheme.CARD)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark = TextureRect.new()
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.position = Vector2(14,14)
	mark.size = Vector2(24,24)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(mark)
	var text = ui.label(card,"",Vector2(46,6),15,ui.ink,342)
	var reward = ui.label(card,"",Vector2(394,5),15,Color("a44b26"),82)
	var bar = ui._progress_bar(card,Vector2(52,33),Vector2(330,8),UITheme.GOLD)
	var count = ui.label(card,"",Vector2(394,26),13,ui.muted,82)
	return {"card":card,"mark":mark,"text":text,"reward":reward,"bar":bar,"count":count}

func toggle():
	if visible:
		hide()
		return
	ui.close_drawer()
	ui.cerrar_ventanas()
	detalle = false
	show()
	refresh()

# Goals done this week, for the button label.
func done_count() -> int:
	var count = 0
	for goal in game.sim.goals:
		if goal.done: count += 1
	return count

func refresh():
	if not visible: return
	heading.text = "Semana %d   ·   Metas %d/%d"%[game.sim.week_number,done_count(),Goals.GOALS_PER_WEEK]
	for i in range(goal_rows.size()):
		var row = goal_rows[i]
		var goal: Dictionary = game.sim.goals[i] if i<game.sim.goals.size() else {}
		row.card.visible = not goal.is_empty()
		if goal.is_empty(): continue
		_fill_goal(row,goal)
	_fill_level()
	_fill_agenda()
	agenda_card.visible = not detalle
	unlock_text.visible = detalle
	alternar.text = "Ver visitas" if detalle else ("Ver desbloqueos" if unlock_text.text!="" and game.sim.level<Content.MAX_LEVEL else "Ver progreso")

	var previous = game.sim.week_history.get(str(game.sim.week_number-1),{})
	last_week.text = "" if previous.is_empty() else "Semana anterior: puntaje %d · satisfacción %d · metas %d/%d" % [int(previous.score),int(previous.average),int(previous.goals_done),Goals.GOALS_PER_WEEK]

func _fill_goal(row: Dictionary, goal: Dictionary):
	row.text.text = Goals.describe(goal)
	ui.ajustar_linea(row.text,342,15)
	row.reward.text = "+"+str(goal.reward)
	var target = maxi(1,int(goal.target))
	var progress = int(goal.progress)
	if str(goal.id)=="no_walkout":
		row.count.text = "fallida" if goal.failed else ("lograda" if goal.done else "en curso")
		ui.set_bar(row.bar,0.0 if goal.failed else 100.0*float(game.sim.week_day+1)/7.0)
	else:
		row.count.text = "%d/%d" % [mini(progress,target),target]
		ui.set_bar(row.bar,100.0*float(progress)/float(target))
	var icon = "checkmark" if goal.done else ("cross" if goal.failed else "target")
	row.mark.texture = load(ui.ICON_DIR+icon+".png")
	row.mark.modulate = DONE if goal.done else (UITheme.CORAL if goal.failed else UITheme.GOLD)
	row.card.modulate.a = 0.72 if goal.failed else 1.0

func _fill_level():
	var progress = game.sim.level_progress()
	if int(progress.next)==0:
		level_title.text = "Nivel %d · el máximo del club" % game.sim.level
		visit_text.text = "Visitas: %d" % game.sim.visits
		reputation_text.text = "Reputación: %d" % roundi(game.sim.reputation)
		ui.set_bar(visit_bar,100.0)
		ui.set_bar(reputation_bar,100.0)
		unlock_text.text = "Todo el catálogo está desbloqueado."
		return
	level_title.text = "Nivel %d  ·  Próximo %d" % [game.sim.level,int(progress.next)]
	visit_text.text = "Visitas %d/%d" % [mini(game.sim.visits,int(progress.need_visits)),int(progress.need_visits)]
	reputation_text.text = "Reputación %d/%d" % [roundi(game.sim.reputation),roundi(float(progress.need_reputation))]
	ui.set_bar(visit_bar,100.0*float(progress.visits))
	ui.set_bar(reputation_bar,100.0*float(progress.reputation))
	var parts = PackedStringArray()
	var unlocked = Content.unlocks_at(int(progress.next))
	var newcomers = Content.people_unlocked_at(int(progress.next))
	if not unlocked.is_empty(): parts.append("Desbloquea: "+", ".join(unlocked)+".")
	if not newcomers.is_empty(): parts.append("Llegan: "+", ".join(newcomers)+".")
	unlock_text.text = "\n\n".join(parts) if not parts.is_empty() else "Seguí recibiendo visitas y cuidá la reputación para alcanzar el nivel %d."%progress.next

func _fill_agenda():
	var schedule: Array = game.sim.todays_schedule()
	var shown = 0
	for i in range(game.sim.next_appointment,schedule.size()):
		if shown>=agenda.size(): break
		var entry: Dictionary = schedule[i]
		if entry.get("skipped",false): continue
		var kind = game.sim.preferred_machine(str(entry.id),str(entry.machine),game.usable_equipment())
		var steps = int(entry.get("routine",1))
		var plan = Content.machine_name(kind)+("" if steps<=1 else " +%d" % (steps-1))
		agenda[shown].text = "%s · %s · %s" % [Content.clock(float(entry.at)),str(Content.person(str(entry.id)).name),plan]
		shown += 1
	for i in range(shown,agenda.size()): agenda[i].text = ""
	if shown>0: return
	var upcoming: Dictionary = game.sim.next_appointment_preview()
	if upcoming.is_empty(): agenda[0].text = "Sin más visitas hoy ni citas para mañana."
	else: agenda[0].text = "No quedan visitas hoy. Mañana la primera llega a las "+Content.clock(float(upcoming.entry.at))+"."
