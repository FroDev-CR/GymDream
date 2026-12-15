extends RefCounted

# Enamel signs, sand-colored paper and brass hardware throughout the club.
const SURFACE = Color("fff3d9")
const CARD = Color("fffaeb")
const CHIP = Color("f1dbaf")
const CHIP_HOVER = Color("ffe9b7")
const CHIP_PRESSED = Color("d6ba8d")
const SELECTED = Color("bfe4ce")
const SELECTED_BORDER = Color("478275")
const BORDER = Color("a88c67")
const ACCENT = Color("21574f")
const INK = Color("233e39")
const MUTED = Color("615d50")
const GOLD = Color("e9ae48")
const CORAL = Color("c96043")
const ON_ACCENT = Color("fff5d9")
const SHADOW = Color(0.11,0.13,0.09,0.27)
const FONT_PATH = "res://assets/fonts/Outfit.ttf"

static var enamel: StyleBoxFlat = panel_style(ACCENT,9)

static func build() -> Theme:
	var theme = Theme.new()
	theme.default_font_size = 15
	var font = FontVariation.new()
	font.base_font = load(FONT_PATH)
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"):500}
	theme.default_font = font
	var heading = FontVariation.new()
	heading.base_font = font.base_font
	heading.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"):750}
	theme.set_type_variation("ClubHeading","Label")
	theme.set_font("font","ClubHeading",heading)
	theme.set_stylebox("panel","PopupMenu",panel_style(SURFACE,9))
	theme.set_stylebox("hover","PopupMenu",button_style(SELECTED,5))
	theme.set_color("font_color","PopupMenu",INK)
	theme.set_color("font_hover_color","PopupMenu",INK)
	theme.set_constant("v_separation","PopupMenu",9)
	return theme

static func panel_style(bg: Color, radius: int = 11) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = Color("163c37") if bg==ACCENT else BORDER
	s.set_border_width_all(1)
	s.border_width_bottom = 3 if bg in [ACCENT,SURFACE] else 1
	s.shadow_color = SHADOW
	s.shadow_size = 5 if bg in [ACCENT,SURFACE] else 0
	s.shadow_offset = Vector2(0,3)
	return s

static func button_style(bg: Color, radius: int = 8, pressed: bool = false) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(mini(radius,8))
	s.border_color = bg.darkened(0.31)
	s.set_border_width_all(1)
	s.border_width_bottom = 1 if pressed else 3
	s.content_margin_left = 7
	s.content_margin_right = 7
	s.content_margin_top = 5 if pressed else 3
	s.content_margin_bottom = 4
	return s
