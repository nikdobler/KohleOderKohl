class_name GameMenu
extends Control
## GameMenu — Titelbild mit Hauptmenue, Kapitelwahl und freien Szenarien.
## Waehrend eines Spiels dient es zugleich als Pausemenue.

var _started := false  # laeuft schon ein Spiel? (dann "Weiterspielen")
var _chapters: Array = []
var _backdrop: TextureRect
var _shade: ColorRect
var _logo: VBoxContainer
var _main: VBoxContainer
var _page: PanelContainer
var _page_title: Label
var _list: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop = TextureRect.new()
	_backdrop.texture = load("res://assets/ui_title.jpg")
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	_shade = ColorRect.new()
	_shade.color = Color(0.06, 0.04, 0.02, 0.82)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.visible = false
	add_child(_shade)
	_logo = VBoxContainer.new()
	_logo.position = Vector2(110, 60)
	_logo.add_theme_constant_override(&"separation", -18)
	for l: Label in [UiKit.title("Krone und Kohl", 136, UiKit.CREAM),
			UiKit.label("Ein Lehen im Sumpf und andere Karriereschritte", 32, UiKit.CREAM, true)]:
		l.add_theme_color_override(&"font_outline_color", UiKit.INK)
		l.add_theme_constant_override(&"outline_size", 14)
		_logo.add_child(l)
	add_child(_logo)
	_main = VBoxContainer.new()
	_main.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 110)
	_main.grow_vertical = Control.GROW_DIRECTION_BOTH
	_main.offset_top = 40
	_main.add_theme_constant_override(&"separation", 12)
	add_child(_main)
	_build_page()
	EventBus.campaign_state_changed.connect(func(chapters: Array) -> void: _chapters = chapters)
	open()

func _build_page() -> void:
	_page = PanelContainer.new()
	_page.custom_minimum_size = Vector2(1120, 780)
	_page.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_page.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_page.grow_vertical = Control.GROW_DIRECTION_BOTH
	_page.visible = false
	add_child(_page)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_page.add_child(column)
	_page_title = UiKit.title("", 48)
	_page_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_page_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 10)
	scroll.add_child(_list)
	var back := UiKit.button("Zurück", _show_main)
	back.name = "BackButton"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size = Vector2(220, 54)
	column.add_child(back)

## Hauptmenue zeigen und die Zeit anhalten.
func open() -> void:
	visible = true
	_backdrop.visible = not _started
	_shade.visible = _started
	_show_main()
	EventBus.scenario_menu_visible.emit.call_deferred(true)

func open_campaign() -> void:
	open()
	_show_campaign()

func close() -> void:
	visible = false
	EventBus.scenario_menu_visible.emit(false)

func mark_started() -> void:
	_started = true

func _show_main() -> void:
	_page.visible = false
	_logo.visible = true
	_main.visible = true
	UiKit.clear(_main)
	if _started:
		_add_main("ContinueButton", "Weiterspielen", close)
	_add_main("CampaignButton", "Kampagne", _show_campaign)
	_add_main("ScenarioButton", "Freie Szenarien", _show_scenarios)
	if _started:
		_add_main("SaveButton", "Speichern", func() -> void:
			EventBus.save_requested.emit()
			close())
	var load_button := _add_main("LoadButton", "Spielstand laden", func() -> void:
		close()
		EventBus.load_requested.emit())
	load_button.disabled = not SaveManager.has_save()
	_add_main("SoundButton", "Ton", _show_sound)
	_add_main("FullscreenButton", "Vollbild ein/aus", func() -> void:
		var full := get_window().mode == Window.MODE_FULLSCREEN
		get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN)
	_add_main("QuitButton", "Beenden", func() -> void: get_tree().quit())

func _add_main(node_name: String, text: String, action: Callable) -> Button:
	var b := UiKit.button(text, action)
	b.name = node_name
	b.custom_minimum_size = Vector2(380, 66)
	b.add_theme_font_size_override(&"font_size", 28)
	_main.add_child(b)
	return b

func _show_page(title: String) -> void:
	_main.visible = false
	_logo.visible = false
	_page.visible = true
	_page_title.text = title
	UiKit.clear(_list)

func _show_campaign() -> void:
	_show_page("Die Kampagne")
	for entry: Dictionary in _chapters:
		var open_chapter: bool = entry.get("unlocked", false)
		var state := "Abgeschlossen" if entry.get("completed", false) else ("Bereit" if open_chapter else "Noch verschlossen")
		var id: String = entry.get("id", "")
		var scenario: Dictionary = Database.scenarios.get(_scenario_of(id), {})
		# Erst schliessen, dann starten: der Controller zeigt sofort die Geschichte,
		# die ihrerseits die Zeit anhaelt.
		var card := _entry(entry.get("title", ""), scenario.get("description", "") if open_chapter else "", state, func() -> void:
			close()
			EventBus.campaign_chapter_selected.emit(id))
		card.name = "Chapter_%s" % id
		card.disabled = not open_chapter

func _scenario_of(chapter_id: String) -> String:
	for chapter: Dictionary in Database.campaign.get("chapters", []):
		if chapter.get("id", "") == chapter_id:
			return chapter.get("scenario", "")
	return ""

func _show_sound() -> void:
	_show_page("Ton")
	for bus: StringName in GameAudio.BUSES:
		_list.add_child(UiKit.label(GameAudio.BUSES[bus], 26, UiKit.INK, true))
		var slider := HSlider.new()
		slider.name = "Volume_%s" % bus
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = GameAudio.volume(bus)
		slider.custom_minimum_size.y = 48
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(func(value: float) -> void:
			GameAudio.set_volume(bus, value)
			GameAudio.save_volumes())
		_list.add_child(slider)

func _show_scenarios() -> void:
	_show_page("Freie Szenarien")
	for id: String in Database.scenarios:
		var def: Dictionary = Database.scenarios[id]
		if def.get("campaign_only", false):
			continue
		var card := _entry(def.get("display_name", id), def.get("description", ""), "", func() -> void:
			close()
			EventBus.scenario_selected.emit(id))
		card.name = "Scenario_%s" % id

func _entry(title: String, description: String, state: String, action: Callable) -> Button:
	var card := UiKit.button("", action)
	card.custom_minimum_size.y = 92
	var frames := {"normal": "card", "hover": "card_hover", "pressed": "card_hover", "disabled": "card_off"}
	for key: String in frames:
		card.add_theme_stylebox_override(key, UiKit.box(frames[key]))
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(line)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 0)
	column.add_child(UiKit.label(title, 26, UiKit.INK, true))
	if description != "":
		column.add_child(UiKit.text(description, 21, UiKit.INK_SOFT))
	line.add_child(column)
	if state != "":
		line.add_child(UiKit.label(state, 21, UiKit.GREEN if state == "Abgeschlossen" else UiKit.INK_SOFT, true))
	_list.add_child(card)
	return card
