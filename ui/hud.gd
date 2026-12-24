extends Control
## HUD — Spieloberflaeche: Kopfleiste, Auftragstafel, Meldungen, Chronik, Dialoge,
## Geschichte und Einfuehrung. Bauleiste siehe [Drawer], Menues siehe [GameMenu].
## Das HUD kennt weder Controller noch Modelle, alles laeuft ueber den EventBus.

const _SPEEDS: Array = [1.0, 2.0, 4.0, 8.0]
## Maximale Eintraege der Chronik (aelteste fliegen raus).
const _LOG_MAX: int = 80
const _TOAST_SECONDS: float = 6.0
const _LOG_COLORS: Dictionary = {"Kampf": UiKit.RED, "Ereignis": UiKit.INK, "Hinweis": UiKit.INK_SOFT, "System": UiKit.GREEN}

var _menu: GameMenu
var _drawer: Drawer
var _bars: Array = []  # erst nach dem Spielstart sichtbar
var _resources_box: HFlowContainer
var _resource_labels: Dictionary = {}
var _housing_label: Label
var _idle_label: Label
var _mood_label: Label
var _date_label: Label
var _day_label: Label
var _weather_label: Label
var _speed_box: HBoxContainer
var _pause_button: Button
var _speed_buttons: Array = []
var _goal_card: PanelContainer
var _goal_title: Label
var _goal_stage: Label
var _goal_text: Label
var _goal_bar: ProgressBar
var _goal_count: Label
var _quest_box: VBoxContainer
var _toasts: VBoxContainer
var _log_panel: PanelContainer
var _log_scroll: ScrollContainer
var _log_list: VBoxContainer
var _build_hint: PanelContainer
var _dialogue_panel: PanelContainer
var _dialogue_portrait: TextureRect
var _dialogue_speaker: Label
var _dialogue_text: Label
var _dialogue_choices: VBoxContainer
var _story: Control
var _story_title: Label
var _story_text: Label
var _story_opens_menu := false
var _result: Control
var _result_title: Label
var _result_text: Label
var _combat_over := false
var _chapter := ""  # laufendes Kapitel ("" = freies Szenario)
var _retry_button: Button
var _tutorial_panel: PanelContainer
var _tutorial_text: Label
var _tutorial_task: Label
var _tutorial_count: Label
var _tutorial_done: Button
var _tutorial_step: Dictionary = {}
var _highlight: Panel

func _ready() -> void:
	theme = UiKit.theme()
	_build_top_bar()
	_build_goal_card()
	_drawer = Drawer.new()
	_drawer.name = "Drawer"
	_drawer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drawer.offset_bottom = -10
	add_child(_drawer)
	_bars.append(_drawer)
	_build_log()
	_build_toasts()
	_build_tutorial()
	_build_dialogue()
	_build_story()
	_build_result()
	_menu = GameMenu.new()
	_menu.name = "Menu"
	add_child(_menu)
	for bar: Control in _bars:
		bar.visible = false
	_connect_bus()

func _connect_bus() -> void:
	EventBus.game_loaded.connect(_on_game_loaded)
	EventBus.game_saved.connect(func() -> void: _announce("System", "Spielstand gespeichert."))
	EventBus.stock_changed.connect(_on_stock_changed)
	EventBus.housing_changed.connect(func(residents: int, capacity: int, idle: int) -> void:
		_housing_label.text = "%d / %d" % [residents, capacity]
		_housing_label.add_theme_color_override(&"font_color", UiKit.CREAM if residents < capacity else UiKit.GOLD)
		_idle_label.text = "%d frei" % idle
		_idle_label.add_theme_color_override(&"font_color", UiKit.GOLD if idle > 0 else Color("#d8c4a0")))
	EventBus.satisfaction_changed.connect(func(value: int) -> void:
		_mood_label.text = "%d %%" % value
		_mood_label.add_theme_color_override(&"font_color", Color("#ff9a80") if value < 35 else UiKit.CREAM))
	EventBus.season_changed.connect(func(_id: StringName, display: String) -> void: _date_label.text = display)
	EventBus.weather_changed.connect(func(_id: StringName, display: String) -> void: _weather_label.text = display)
	EventBus.daytime_changed.connect(
		func(_tod: float, _phase: StringName, display: String) -> void: _day_label.text = display)
	EventBus.game_speed_changed.connect(_on_speed_changed)
	EventBus.pause_changed.connect(func(paused: bool) -> void: _pause_button.set_pressed_no_signal(paused))
	EventBus.scenario_state_changed.connect(_on_scenario_state)
	EventBus.quest_state_changed.connect(_on_quests)
	EventBus.combat_state_changed.connect(_on_combat_state)
	EventBus.combat_event.connect(func(m: String) -> void: _announce("Kampf", m))
	EventBus.scenario_event.connect(func(m: String) -> void: _announce("Ereignis", m))
	EventBus.build_failed.connect(func(m: String) -> void: _announce("Hinweis", m))
	EventBus.research_failed.connect(func(m: String) -> void: _announce("Hinweis", m))
	EventBus.story_shown.connect(_show_story)
	EventBus.dialogue_started.connect(_show_dialogue)
	EventBus.dialogue_node_changed.connect(_show_dialogue)
	EventBus.dialogue_ended.connect(func() -> void: _dialogue_panel.visible = false)
	EventBus.build_mode_changed.connect(func(active: bool) -> void: _build_hint.visible = active)
	EventBus.tutorial_step_changed.connect(_on_tutorial_step)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and event.keycode == KEY_SPACE and not _menu.visible:
		_toggle_pause()
		get_viewport().set_input_as_handled()

# --- Kopfleiste ---------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override(&"panel", UiKit.box("bar", 8))
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(bar)
	_bars.append(bar)
	# Bei vielen Waren wird die Leiste zweizeilig: Tafeln darunter ruecken mit.
	bar.resized.connect(func() -> void:
		for panel: Control in [_goal_card, _toasts, _log_panel]:
			panel.offset_top = bar.size.y + 14
			panel.offset_bottom = panel.offset_top)  # Hoehe bestimmt der Inhalt
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	bar.add_child(row)
	_resources_box = HFlowContainer.new()
	_resources_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resources_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_resources_box.add_theme_constant_override(&"h_separation", 14)
	row.add_child(_resources_box)
	_housing_label = _chip(row, &"ui_home", "Bewohner / Wohnplätze. «Frei» ist, wer noch keine Arbeit hat.\nIn der Kampagne ziehen neue Leute nach und nach zu, wenn ein Bett frei ist:\nje zufriedener das Volk, desto schneller.")
	_idle_label = UiKit.label("", 19, UiKit.CREAM)
	_housing_label.get_parent().add_child(_idle_label)
	_mood_label = _chip(row, &"ui_mood", "Zufriedenheit. Sie steigt mit vollen Rationen und Genusswaren,\nsinkt bei Hunger, Steuern und Feinden vor dem Tor.\nIn späteren Zeitaltern erwarten die Leute mehr als Brot.")
	var times := VBoxContainer.new()
	times.alignment = BoxContainer.ALIGNMENT_CENTER
	times.custom_minimum_size.x = 190
	times.add_theme_constant_override(&"separation", -3)
	_date_label = UiKit.label("", 21, UiKit.CREAM, true)
	times.add_child(_date_label)
	var line := HBoxContainer.new()
	_day_label = UiKit.label("", 18, Color("#d8c4a0"))
	_weather_label = UiKit.label("", 18, Color("#d8c4a0"))
	line.add_theme_constant_override(&"separation", 10)
	line.add_child(_day_label)
	line.add_child(_weather_label)
	times.add_child(line)
	row.add_child(times)
	_speed_box = HBoxContainer.new()
	_speed_box.name = "SpeedBox"
	_speed_box.add_theme_constant_override(&"separation", 2)
	row.add_child(_speed_box)
	_pause_button = _speed_button("II", _toggle_pause, "Zeit anhalten (Leertaste)")
	_pause_button.name = "PauseButton"
	for speed: float in _SPEEDS:
		var b := _speed_button("%d×" % int(speed), func() -> void: _set_speed(speed), "Tempo %d-fach" % int(speed))
		b.name = "Speed_%d" % int(speed)
		_speed_buttons.append(b)
	row.add_child(_icon_button("LogButton", &"ui_log", func() -> void: _log_panel.visible = not _log_panel.visible, "Chronik"))
	row.add_child(_icon_button("MenuButton", &"ui_menu", func() -> void: _menu.open(), "Menü, Speichern und Laden"))

## Symbol mit Zahl in der Kopfleiste.
func _chip(parent: Container, id: StringName, tooltip: String) -> Label:
	var box := HBoxContainer.new()
	box.tooltip_text = tooltip
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_theme_constant_override(&"separation", 4)
	box.add_child(UiKit.icon(id, Vector2(38, 38)))
	var value := UiKit.label("0", 24, UiKit.CREAM, true)
	box.add_child(value)
	parent.add_child(box)
	return value

func _speed_button(text: String, action: Callable, tooltip: String) -> Button:
	var b := UiKit.button(text, action, tooltip)
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(52, 46)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speed_box.add_child(b)
	return b

func _icon_button(node_name: String, id: StringName, action: Callable, tooltip: String) -> Button:
	var b := UiKit.button("", action, tooltip)
	b.name = node_name
	b.icon = AssetRegistry.get_texture(id)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var frames := {"normal": "card", "hover": "card_hover", "pressed": "card_hover"}
	for state: String in frames:
		b.add_theme_stylebox_override(state, UiKit.box(frames[state], 6))
	b.custom_minimum_size = Vector2(64, 50)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

func _set_speed(speed: float) -> void:
	EventBus.game_speed_change_requested.emit(speed)
	EventBus.tutorial_action.emit(&"speed")

func _toggle_pause() -> void:
	EventBus.pause_toggle_requested.emit()
	EventBus.tutorial_action.emit(&"speed")

func _on_speed_changed(speed: float) -> void:
	for i in _SPEEDS.size():
		_speed_buttons[i].set_pressed_no_signal(is_equal_approx(_SPEEDS[i], speed))

func _on_stock_changed(id: StringName, amount: int) -> void:
	if not _resource_labels.has(id):
		_resource_labels[id] = _chip(_resources_box, StringName("resource_%s" % id), _resource_tooltip(String(id)))
	_resource_labels[id].text = str(amount)
	_drawer.set_stock(id, amount)

## Woher eine Ware kommt und wofuer sie dient.
func _resource_tooltip(id: String) -> String:
	var makers: Array = []
	var users: Array = []
	for building: String in Database.buildings:
		var def: Dictionary = Database.buildings[building]
		if def.get("produces", "") == id:
			makers.append(def["display_name"])
		if def.get("consumes", {}).has(id):
			users.append(def["display_name"])
	var lines: Array = [UiKit.resource_name(id)]
	if not makers.is_empty():
		lines.append("Kommt von: %s" % ", ".join(makers))
	if not users.is_empty():
		lines.append("Verbraucht von: %s" % ", ".join(users))
	if int(Database.resources[id].get("luxury_mood", 0)) > 0:
		lines.append("Genussware: hebt die Zufriedenheit")
	if id == "bread":
		lines.append("Nahrung: alle Bewohner essen davon")
	return "\n".join(lines)

# --- Auftraege und Meldungen --------------------------------------------------

func _build_goal_card() -> void:
	_goal_card = PanelContainer.new()
	var card := _goal_card
	card.position = Vector2(12, 80)
	card.custom_minimum_size.x = 400
	add_child(card)
	_bars.append(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	card.add_child(column)
	_goal_title = UiKit.title("", 28)
	_goal_title.add_theme_constant_override(&"line_spacing", -12)
	_goal_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_goal_title)
	_goal_stage = UiKit.label("", 19, UiKit.INK_SOFT, true)
	column.add_child(_goal_stage)
	_goal_text = UiKit.text("", 22)
	column.add_child(_goal_text)
	_goal_bar = ProgressBar.new()
	_goal_bar.show_percentage = false
	_goal_bar.custom_minimum_size.y = 26
	column.add_child(_goal_bar)
	_goal_count = UiKit.label("", 19, UiKit.CREAM, true)
	_goal_count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_goal_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_goal_bar.add_child(_goal_count)
	_quest_box = VBoxContainer.new()
	column.add_child(_quest_box)

func _on_scenario_state(info: Dictionary) -> void:
	_goal_title.text = info.get("display_name", "")
	var goal: String = info.get("goal", "")
	_goal_text.text = goal
	_goal_text.visible = goal != ""
	_chapter = info.get("chapter", "")
	_drawer.research_factor = info.get("research_factor", 1)
	var stage: Array = []
	if info.get("epoch", "") != "":
		stage.append(info["epoch"])
	if info.get("stages", 1) > 1:
		stage.append("Ziel %d von %d" % [info["stage"], info["stages"]])
	_goal_stage.text = "  ·  ".join(stage)
	_goal_stage.visible = not stage.is_empty()
	var progress: Dictionary = info.get("progress", {})
	_goal_bar.visible = not progress.is_empty() or info.get("completed", false)
	if info.get("completed", false):
		_goal_bar.max_value = 1
		_goal_bar.value = 1
		_goal_count.text = "Erreicht"
	elif not progress.is_empty():
		_goal_bar.max_value = progress["target"]
		_goal_bar.value = progress["current"]
		_goal_count.text = "%d / %d" % [mini(progress["current"], progress["target"]), progress["target"]]

func _on_quests(quests: Array) -> void:
	UiKit.clear(_quest_box)
	if not quests.is_empty():
		_quest_box.add_child(UiKit.label("Nebenaufträge", 20, UiKit.INK_SOFT, true))
	for quest: Dictionary in quests:
		var done: bool = quest.get("done", false)
		var line := UiKit.text("%s %s" % ["✓" if done else "•", quest.get("description", "")], 20, UiKit.GREEN if done else UiKit.INK)
		_quest_box.add_child(line)

func _build_toasts() -> void:
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toasts.offset_top = 84
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toasts)
	_bars.append(_toasts)
	_build_hint = _dark_note("Linksklick baut, Rechtsklick beendet.")
	_build_hint.visible = false
	_toasts.add_child(_build_hint)

func _dark_note(message: String) -> PanelContainer:
	var note := PanelContainer.new()
	note.add_theme_stylebox_override(&"panel", UiKit.box("dark", 12))
	note.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(UiKit.label(message, 22, UiKit.CREAM))
	return note

## Meldung kurz einblenden und dauerhaft in die Chronik schreiben.
func _announce(category: String, message: String) -> void:
	if message.is_empty():
		return
	var entry := UiKit.text(message, 20, _LOG_COLORS[category])
	_log_list.add_child(entry)
	if _log_list.get_child_count() > _LOG_MAX:
		var oldest := _log_list.get_child(0)
		_log_list.remove_child(oldest)
		oldest.queue_free()
	_scroll_log.call_deferred()
	var note := _dark_note(message)
	_toasts.add_child(note)
	if _toasts.get_child_count() > 4:  # Bedienhilfe + 3 Meldungen
		var first := _toasts.get_child(1)
		_toasts.remove_child(first)
		first.queue_free()
	var tween := note.create_tween()
	tween.tween_interval(_TOAST_SECONDS)
	tween.tween_property(note, "modulate:a", 0.0, 0.6)
	tween.tween_callback(note.queue_free)

func _build_log() -> void:
	_log_panel = PanelContainer.new()
	_log_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_log_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_log_panel.offset_top = 80
	_log_panel.offset_right = -12
	_log_panel.custom_minimum_size = Vector2(430, 460)
	_log_panel.visible = false
	add_child(_log_panel)
	var column := VBoxContainer.new()
	_log_panel.add_child(column)
	column.add_child(UiKit.title("Chronik", 32))
	_log_scroll = ScrollContainer.new()
	_log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_log_scroll)
	_log_list = VBoxContainer.new()
	_log_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_scroll.add_child(_log_list)

func _scroll_log() -> void:
	_log_scroll.scroll_vertical = int(_log_scroll.get_v_scroll_bar().max_value)

# --- Dialog, Geschichte, Abschluss --------------------------------------------

func _portrait(size: int) -> TextureRect:
	var rect := UiKit.icon(&"npc_baumeister", Vector2(size, size))
	rect.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return rect

func _build_dialogue() -> void:
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.name = "Dialogue"
	_dialogue_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_dialogue_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dialogue_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dialogue_panel.offset_bottom = -100
	_dialogue_panel.custom_minimum_size.x = 1040
	_dialogue_panel.visible = false
	add_child(_dialogue_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	_dialogue_panel.add_child(row)
	_dialogue_portrait = _portrait(192)
	row.add_child(_dialogue_portrait)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 8)
	row.add_child(column)
	_dialogue_speaker = UiKit.title("", 32)
	column.add_child(_dialogue_speaker)
	_dialogue_text = UiKit.text("", 24)
	column.add_child(_dialogue_text)
	_dialogue_choices = VBoxContainer.new()
	column.add_child(_dialogue_choices)

func _show_dialogue(npc: Dictionary, node: Dictionary) -> void:
	_drawer.close()
	_dialogue_panel.visible = true
	_dialogue_speaker.text = npc.get("display_name", "???")
	_dialogue_portrait.texture = AssetRegistry.get_texture(
		StringName(npc.get("icon", "npc_%s" % npc.get("id", ""))))
	_dialogue_text.text = node.get("text", "")
	UiKit.clear(_dialogue_choices)
	var choices: Array = node.get("choices", [])
	if choices.is_empty():
		_add_choice("Weiter", -1)
	for i in choices.size():
		_add_choice(choices[i].get("text", ""), i, _drawer.can_afford(choices[i].get("requires", {})))

func _add_choice(text: String, index: int, enabled := true) -> void:
	var b := UiKit.button(text, func() -> void: EventBus.dialogue_advance_requested.emit(index))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.disabled = not enabled
	_dialogue_choices.add_child(b)

## Abgedunkelter Vollbild-Rahmen mit Pergament in der Mitte.
func _modal(width: int) -> Array:
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.04, 0.02, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.visible = false
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiKit.box("panel", 44))
	panel.custom_minimum_size.x = width
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 18)
	panel.add_child(column)
	return [shade, column]

func _build_story() -> void:
	var modal := _modal(960)
	_story = modal[0]
	_story_title = UiKit.title("", 50)
	_story_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal[1].add_child(_story_title)
	_story_text = UiKit.text("", 26)
	modal[1].add_child(_story_text)
	var b := UiKit.button("Weiter", _on_story_closed)
	b.name = "StoryButton"
	b.custom_minimum_size = Vector2(240, 58)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	modal[1].add_child(b)

func _show_story(title: String, text: String, open_menu_after: bool) -> void:
	_story_opens_menu = open_menu_after
	_story_title.text = title
	_story_text.text = text
	_story.visible = true
	EventBus.scenario_menu_visible.emit(true)

func _on_story_closed() -> void:
	_story.visible = false
	if _story_opens_menu:
		_menu.open_campaign()
	else:
		EventBus.scenario_menu_visible.emit(false)

func _build_result() -> void:
	var modal := _modal(760)
	_result = modal[0]
	_result_title = UiKit.title("", 60)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal[1].add_child(_result_title)
	_result_text = UiKit.text("", 25)
	modal[1].add_child(_result_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 16)
	_retry_button = UiKit.button("Kapitel neu beginnen", func() -> void: EventBus.campaign_chapter_selected.emit(_chapter))
	row.add_child(_retry_button)
	row.add_child(UiKit.button("Umschauen", func() -> void: _result.visible = false))
	row.add_child(UiKit.button("Zum Menü", func() -> void:
		_result.visible = false
		_menu.open()))
	modal[1].add_child(row)

func _on_combat_state(snapshot: Dictionary) -> void:
	var over: bool = snapshot["status"] != &"active"
	# In der Kampagne geht es nach einem Sieg einfach weiter.
	if over and not _combat_over and (_chapter == "" or snapshot["status"] == &"defeat"):
		_result.visible = true
		_retry_button.visible = _chapter != ""
		if snapshot["status"] == &"victory":
			_result_title.text = "Sieg!"
			_result_text.text = "Der feindliche Bergfried ist gefallen. Die Chronisten schreiben bereits, und Ritter Kunz behauptet, er sei dabei gewesen."
		else:
			_result_title.text = "Niederlage"
			_result_text.text = "Euer Bergfried ist gefallen. Der Schwarze Ratgeber lächelt. Versucht es erneut, der Sumpf vergisst schnell."
	_combat_over = over

# --- Einfuehrung ---------------------------------------------------------------

func _build_tutorial() -> void:
	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.name = "Tutorial"
	_tutorial_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_tutorial_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tutorial_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_tutorial_panel.offset_right = -12
	_tutorial_panel.offset_top = -120
	_tutorial_panel.offset_bottom = -120
	_tutorial_panel.custom_minimum_size.x = 440
	_tutorial_panel.visible = false
	add_child(_tutorial_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	_tutorial_panel.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 14)
	head.add_child(_portrait(96))
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_child(UiKit.title("Baumeister Balduin", 28))
	_tutorial_count = UiKit.label("", 19, UiKit.INK_SOFT)
	names.add_child(_tutorial_count)
	head.add_child(names)
	column.add_child(head)
	_tutorial_text = UiKit.text("", 22)
	column.add_child(_tutorial_text)
	_tutorial_task = UiKit.text("", 23, UiKit.RED)
	column.add_child(_tutorial_task)
	_tutorial_done = UiKit.button("", _on_tutorial_button)
	_tutorial_done.name = "TutorialButton"
	column.add_child(_tutorial_done)
	_highlight = Panel.new()
	_highlight.add_theme_stylebox_override(&"panel", UiKit.box("focus"))
	_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight.visible = false
	add_child(_highlight)

func _on_tutorial_step(step: Dictionary) -> void:
	_tutorial_step = step
	if step.is_empty():
		return
	_tutorial_text.text = step.get("text", "")
	_tutorial_task.text = step.get("task", "")
	_tutorial_task.visible = _tutorial_task.text != ""
	_tutorial_count.text = "Schritt %d von %d" % [step["number"], step["count"]]
	_tutorial_done.text = "Verstanden" if step.get("action", "") == "done" else "Einführung überspringen"

func _on_tutorial_button() -> void:
	if _tutorial_step.get("action", "") == "done":
		EventBus.tutorial_action.emit(&"done")
	else:
		EventBus.tutorial_skip_requested.emit()

## Einfuehrung ausblenden, solange etwas anderes gelesen wird; Rahmen pulst um
## das Bedienelement, das gerade gemeint ist.
func _process(_delta: float) -> void:
	var active := not _tutorial_step.is_empty() and not _menu.visible and not _story.visible and not _dialogue_panel.visible
	_tutorial_panel.visible = active
	var target: Control = null
	if active and _tutorial_step.has("highlight"):
		target = find_child(_tutorial_step["highlight"], true, false) as Control
		if target == null or not target.is_visible_in_tree():
			# Seite noch zu: auf den Reiter zeigen, der sie oeffnet.
			var id: String = _tutorial_step["highlight"]
			target = find_child("TabBuild" if id.begins_with("Card_") else "TabWorkers", true, false) as Control
	_highlight.visible = target != null
	if target != null:
		var grow := 5.0 + 3.0 * sin(Time.get_ticks_msec() / 180.0)
		_highlight.global_position = target.global_position - Vector2(grow, grow)
		_highlight.size = target.size + Vector2(grow, grow) * 2.0

# --- Spielstart -----------------------------------------------------------------

## Neues Spiel oder Spielstand: alte Zeilen raeumen, der Controller sendet gleich
## danach den vollstaendigen Zustand.
func _on_game_loaded() -> void:
	_menu.mark_started()
	for bar: Control in _bars:
		bar.visible = true
	_resource_labels.clear()
	UiKit.clear(_resources_box)
	UiKit.clear(_log_list)
	_drawer.reset()
	_result.visible = false
	_story.visible = false
	_combat_over = false
