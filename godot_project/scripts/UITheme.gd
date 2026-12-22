class_name UITheme
extends RefCounted

## Erzeugt ein helles, freundliches, klassenzimmertaugliches UI-Theme
## mit hohem Kontrast für 16:9-Beamer und 4:3-iPads.

const COL_BG_PANEL := Color(0.97, 0.98, 0.96, 0.94)
const COL_BG_CARD := Color(1.0, 1.0, 1.0, 0.97)
const COL_BG_DARK := Color(0.14, 0.21, 0.19, 0.94)
const COL_BORDER := Color(0.76, 0.82, 0.78, 1.0)
const COL_TEXT := Color(0.13, 0.18, 0.16, 1.0)
const COL_TEXT_MUTED := Color(0.36, 0.43, 0.40, 1.0)
const COL_ACCENT := Color(0.22, 0.56, 0.34, 1.0)
const COL_ACCENT_HOVER := Color(0.17, 0.48, 0.28, 1.0)
const COL_WARN := Color(0.84, 0.49, 0.14, 1.0)
const COL_DANGER := Color(0.78, 0.24, 0.22, 1.0)
const COL_INFO := Color(0.18, 0.50, 0.74, 1.0)


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 15

	# Standard-Panel
	var panel_sb := make_box(COL_BG_PANEL, COL_BORDER, 12, 1, 12, 10)
	t.set_stylebox("panel", "PanelContainer", panel_sb)
	t.set_stylebox("panel", "Panel", panel_sb)

	# Buttons
	var btn_norm := make_box(Color(0.93, 0.95, 0.93, 1.0), COL_BORDER, 9, 1, 12, 7)
	var btn_hover := make_box(Color(0.86, 0.92, 0.88, 1.0), COL_ACCENT, 9, 2, 12, 7)
	var btn_pressed := make_box(COL_ACCENT, COL_ACCENT_HOVER, 9, 2, 12, 7)
	var btn_disabled := make_box(Color(0.88, 0.89, 0.88, 0.75), Color(0.80, 0.82, 0.80, 0.7), 9, 1, 12, 7)

	t.set_stylebox("normal", "Button", btn_norm)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("focus", "Button", btn_hover)
	t.set_stylebox("disabled", "Button", btn_disabled)

	t.set_color("font_color", "Button", COL_TEXT)
	t.set_color("font_hover_color", "Button", COL_TEXT)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", COL_TEXT_MUTED)
	t.set_color("font_focus_color", "Button", COL_TEXT)

	# Labels
	t.set_color("font_color", "Label", COL_TEXT)
	t.set_color("default_color", "RichTextLabel", COL_TEXT)

	# TextEdit / LineEdit
	var edit_sb := make_box(Color(1, 1, 1, 1), COL_BORDER, 8, 1, 10, 8)
	t.set_stylebox("normal", "TextEdit", edit_sb)
	t.set_stylebox("focus", "TextEdit", make_box(Color(1, 1, 1, 1), COL_ACCENT, 8, 2, 10, 8))
	t.set_color("font_color", "TextEdit", COL_TEXT)
	t.set_color("font_placeholder_color", "TextEdit", COL_TEXT_MUTED)
	t.set_color("caret_color", "TextEdit", COL_ACCENT)

	# ProgressBar
	t.set_stylebox("background", "ProgressBar", make_box(Color(0.86, 0.90, 0.87, 1.0), COL_BORDER, 6, 1, 0, 0))
	t.set_stylebox("fill", "ProgressBar", make_box(COL_ACCENT, COL_ACCENT, 6, 0, 0, 0))
	t.set_color("font_color", "ProgressBar", Color.WHITE)

	# Tooltips (z. B. Info-Hover bei Forscher-Parametern)
	t.set_stylebox("panel", "TooltipPanel", make_box(Color(0.99, 0.995, 0.98, 0.98), COL_INFO, 8, 2, 10, 8))
	t.set_color("font_color", "TooltipLabel", COL_TEXT)
	t.set_font_size("font_size", "TooltipLabel", 13)

	return t


static func make_box(
	bg: Color,
	border: Color,
	radius: int = 10,
	border_w: int = 1,
	pad_x: int = 10,
	pad_y: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func style_accent_button(btn: Button, bg: Color, text_col: Color = Color.WHITE, pad_x: int = 12, pad_y: int = 7) -> void:
	btn.add_theme_stylebox_override("normal", make_box(bg, bg.darkened(0.15), 8, 1, pad_x, pad_y))
	btn.add_theme_stylebox_override("hover", make_box(bg.lightened(0.08), bg.darkened(0.1), 8, 2, pad_x, pad_y))
	btn.add_theme_stylebox_override("pressed", make_box(bg.darkened(0.15), bg.darkened(0.25), 8, 2, pad_x, pad_y))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
