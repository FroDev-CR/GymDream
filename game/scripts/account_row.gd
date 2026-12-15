extends RefCounted

# The "Cuenta" block in Ajustes. Hidden when the page has no account keys.

const Session = preload("res://scripts/session.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

var ui
var heading: Label
var who: Label
var action: Button

func build(owner, parent: Control, at: Vector2, width: float):
	ui = owner
	heading = ui.label(parent,"Cuenta",at,18,UITheme.ACCENT)
	who = ui.label(parent,"",at+Vector2(0,28),13,UITheme.MUTED)
	action = ui.button(parent,"",at+Vector2(0,56),Vector2(width,44),_act)
	refresh()

func shown() -> bool:
	return Session.transport().configured()

func refresh():
	var visible_now = shown()
	for control in [heading,who,action]: control.visible = visible_now
	if not visible_now: return
	var signed_in = Session.cloud()
	var label = "Cerrar sesión" if signed_in else "Iniciar sesión"
	if action.text==label: return
	action.text = label
	ui.set_icon(action,"return" if signed_in else "forward",15)
	if signed_in: who.text = "Conectado como "+(Session.user_label if not Session.user_label.is_empty() else "tu cuenta")
	else: who.text = "Jugando sin cuenta: tu progreso queda solo en este navegador."

func _act():
	if Session.cloud(): ui.game.sign_out_account()
	else: ui.game.open_account()
