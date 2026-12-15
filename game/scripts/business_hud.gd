extends RefCounted

# Calendario de cobros (docs/plan-v2.md, 4): un botón con forma de
# calendario sobre la cruz de la vista y su ventana con lo que entra cada
# día del mes. La cuota se cambia en gestion_panel.gd.

const UITheme = preload("res://scripts/ui_theme.gd")
const Billing = preload("res://scripts/billing.gd")
const Content = preload("res://scripts/content.gd")
const HudIcon = preload("res://scripts/hud_icon.gd")
const TAMANO = Vector2(500,480)
const CELL = Vector2(60,62)
const PASO = Vector2(65,67)
const WEEKDAYS = ["Lun","Mar","Mié","Jue","Vie","Sáb","Dom"]

var ui
var game
var button: Button
var panel: Panel
var calendar_title: Label
var members_label: Label
var cells: Array = []
var total_label: Label
var detail_label: Label
var selected_day = -1

func build(owner_ui, parent: Control, at: Rect2):
	ui = owner_ui
	game = owner_ui.game
	button = ui.button(parent,"",at.position,at.size,toggle)
	button.anchor_top = 1
	button.anchor_bottom = 1
	button.offset_top = at.position.y
	button.offset_bottom = at.end.y
	button.tooltip_text = "Calendario de cobros"
	HudIcon.place(button,Vector2((at.size.x-34)*0.5,(at.size.y-36)*0.5),Vector2(34,34),"calendario",ui.accent,UITheme.SURFACE)
	panel = ui.ventana("Calendario de cobros",TAMANO,"medal1")
	calendar_title = ui.label(panel,"",Vector2(24,68),20,ui.accent,206)
	members_label = ui.label(panel,"",Vector2(296,72),14,ui.muted,180)
	members_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in range(7):
		var head = ui.label(panel,WEEKDAYS[i],Vector2(24+i*PASO.x,100),12,ui.muted,CELL.x)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in range(Billing.MONTH_DAYS):
		var pos = Vector2(24+(i%7)*PASO.x,120+floori(i/7.0)*PASO.y)
		var index = i
		var cell = ui.button(panel,"",pos,CELL,func(): _select(index))
		cell.add_theme_font_size_override("font_size",15)
		cell.clip_text = true
		cells.append(cell)
	total_label = ui.label(panel,"",Vector2(24,396),17,ui.ink,452)
	detail_label = ui.parrafo(panel,"",Vector2(24,424),Vector2(452,40),14,ui.muted)

func toggle():
	if panel.visible:
		close()
		return
	selected_day = -1
	ui.abrir_ventana(panel)

func close() -> bool:
	if panel==null or not panel.visible: return false
	panel.hide()
	return true

func _select(index: int):
	selected_day = index
	refresh()

func refresh():
	if panel==null or not panel.visible: return
	var socios = game.sim.members.active_count()
	members_label.text = "1 socio activo" if socios==1 else "%d socios activos" % socios
	var month = Billing.month_of(game.sim.today())
	var calendar: Array = game.sim.month_calendar(month)
	calendar_title.text = Billing.month_name(month)
	var cobrado = 0
	var pendiente = 0
	for i in range(cells.size()):
		var entry: Dictionary = calendar[i]
		cobrado += entry.collected
		pendiente += entry.due
		var amount = Billing.day_amount(entry)
		var cell: Button = cells[i]
		cell.text = "%d\n%s" % [int(entry.date),(("+" if entry.collected>0 else "~")+str(amount)) if amount>0 else "·"]
		var color = UITheme.SELECTED if entry.today else (UITheme.CARD if entry.past else UITheme.CHIP)
		ui._restyle(cell,[color,i==selected_day],func(): return _cell_style(color,i==selected_day))
		cell.add_theme_color_override("font_color",ui.muted if entry.past else ui.ink)
	total_label.text = "Cobrado  %d     ·     Por renovar  %d" % [cobrado,pendiente]
	detail_label.text = _day_detail(calendar[selected_day]) if selected_day>=0 else ("Las cuotas aparecen cuando alguien se matricula." if socios==0 else "Tocá un día para ver los cobros. Las renovaciones son estimadas.")

func _cell_style(color: Color, selected: bool) -> StyleBoxFlat:
	var s = ui.style(color,8,UITheme.SELECTED_BORDER if selected else Color.TRANSPARENT,2 if selected else 0)
	s.content_margin_left = 2
	s.content_margin_right = 2
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	return s

func _day_detail(entry: Dictionary) -> String:
	if entry.past or (entry.payers.is_empty() and int(entry.collected)>0): return "Día %d: cobraste %d." % [int(entry.date),int(entry.collected)]
	if entry.payers.is_empty(): return "Día %d: no vence ninguna cuota." % int(entry.date)
	var names = PackedStringArray()
	for id in entry.payers: names.append(str(Content.person(str(id)).name))
	return "Día %d · Si renuevan, pagan %s." % [int(entry.date),", ".join(names)]
