class_name UiKit
extends RefCounted
## UiKit — Aussehen und Bausteine der Oberflaeche (Thema, Beschriftungen, Symbole).

const INK := Color("#3a2614")
const INK_SOFT := Color("#7a5c3c")
const CREAM := Color("#f6e8c8")
const GOLD := Color("#ffd878")
const RED := Color("#a02c1c")
const GREEN := Color("#3f7a26")

const _BODY_FILE := preload("res://assets/fonts/AlegreyaSans-Medium.ttf")
const _BOLD_FILE := preload("res://assets/fonts/AlegreyaSans-Bold.ttf")
const _TITLE := preload("res://assets/fonts/GrenzeGotisch.ttf")

static var _BODY := _lining(_BODY_FILE)
static var _BOLD := _lining(_BOLD_FILE)

## Ziffern gleich hoch und gleich breit, damit Bestaende ruhig stehen.
static func _lining(file: Font) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = file
	var server := TextServerManager.get_primary_interface()
	font.opentype_features = {server.name_to_tag("lnum"): 1, server.name_to_tag("tnum"): 1}
	return font

## Rahmen aus assets/ui_<name>.png (Nine-Patch, siehe tools/art/ui.py).
static func box(name: String, padding: int = 14) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load("res://assets/ui_%s.png" % name)
	style.set_texture_margin_all(16)
	style.set_content_margin_all(padding)
	return style

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = _BODY
	t.default_font_size = 23
	t.set_color(&"font_color", &"Label", INK)
	t.set_stylebox(&"panel", &"PanelContainer", box("panel", 24))
	var frames := {"normal": "button", "hover": "button_hover", "pressed": "button_pressed",
		"disabled": "button_off", "hover_pressed": "button_pressed"}
	for state: String in frames:
		var style := box(frames[state], 8)
		style.content_margin_left = 16
		style.content_margin_right = 16
		t.set_stylebox(state, &"Button", style)
	t.set_stylebox(&"focus", &"Button", StyleBoxEmpty.new())
	t.set_font(&"font", &"Button", _BOLD)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, &"Button", CREAM)
	t.set_color(&"font_disabled_color", &"Button", Color("#c8bca8"))
	t.set_stylebox(&"panel", &"TooltipPanel", box("dark", 14))
	t.set_color(&"font_color", &"TooltipLabel", CREAM)
	t.set_font_size(&"font_size", &"TooltipLabel", 21)
	for part in ["scroll", "scroll_focus"]:
		t.set_stylebox(part, &"VScrollBar", _flat(Color(0.23, 0.15, 0.08, 0.25), 5))
	# Schieberegler: dunkle Rille, goldene Fuellung, Holzgriff
	t.set_stylebox(&"slider", &"HSlider", _flat(Color("#5a3c22"), 5))
	for part in ["grabber_area", "grabber_area_highlight"]:
		t.set_stylebox(part, &"HSlider", _flat(GOLD, 5))
	var knob := Image.create_empty(22, 40, false, Image.FORMAT_RGBA8)
	knob.fill(Color("#3a2614"))
	knob.fill_rect(Rect2i(3, 3, 16, 34), CREAM)
	for part in ["grabber", "grabber_highlight"]:
		t.set_icon(part, &"HSlider", ImageTexture.create_from_image(knob))
	for part in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(part, &"VScrollBar", _flat(Color("#865a32"), 5))
	t.set_stylebox(&"background", &"ProgressBar", _flat(Color("#5a3c22"), 0))
	t.set_stylebox(&"fill", &"ProgressBar", _flat(Color("#c8902c"), 0))
	return t

static func _flat(color: Color, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	style.set_content_margin_all(margin)
	return style

static func label(text: String, size: int = 23, color: Color = INK, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	if bold:
		l.add_theme_font_override(&"font", _BOLD)
	return l

## Umbrechender Fliesstext.
static func text(content: String, size: int = 23, color: Color = INK) -> Label:
	var l := label(content, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func title(content: String, size: int = 40, color: Color = INK) -> Label:
	var l := label(content, size, color)
	var font := FontVariation.new()
	font.base_font = _TITLE
	var server := TextServerManager.get_primary_interface()
	font.variation_opentype = {server.name_to_tag("wght"): 600}
	font.opentype_features = {server.name_to_tag("lnum"): 1}
	l.add_theme_font_override(&"font", font)
	return l

## Knopf ohne Tastaturfokus: die Leertaste gehoert der Pause.
static func button(content: String, action: Callable, tooltip: String = "") -> Button:
	var b := Button.new()
	b.text = content
	b.tooltip_text = tooltip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b

static func icon(id: StringName, size: Vector2 = Vector2(36, 36)) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = AssetRegistry.get_texture(id)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

## Kostenzeile aus Symbolen und Zahlen; Fehlendes ist rot ([param stock]: StringName -> int).
static func cost_row(cost: Dictionary, stock: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for res in cost:
		var enough: bool = int(stock.get(StringName(res), 0)) >= int(cost[res])
		row.add_child(icon(StringName("resource_%s" % res), Vector2(26, 26)))
		row.add_child(label(str(int(cost[res])), 21, INK if enough else RED, true))
	return row

static func affordable(cost: Dictionary, stock: Dictionary) -> bool:
	for res in cost:
		if int(stock.get(StringName(res), 0)) < int(cost[res]):
			return false
	return true

static func resource_name(id: String) -> String:
	return Database.get_resource_def(StringName(id)).get("display_name", id)

## Aufzaehlung wie "10 Holz, 8 Brot".
static func amounts(values: Dictionary) -> String:
	var parts: Array = []
	for res in values:
		parts.append("%d %s" % [int(values[res]), resource_name(String(res))])
	return ", ".join(parts)

## Kinder entfernen; nie free(), ein geklickter Knopf steckt evtl. noch im Signal.
static func clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
