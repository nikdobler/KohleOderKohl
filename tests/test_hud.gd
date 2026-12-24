extends RefCounted
## Spielt Kapitel 1 ueber die echte Oberflaeche: nur sichtbare Knoepfe und nur
## das, was die Einfuehrung verlangt. Am Ende muss das Kapitel geschafft sein.

const _SAVE := "user://test_campaign.json"
const _MAX_TICKS := 400

var _failures: Array = []
var _hud: Control
var _controller: Node

func run() -> Array:
	var root := (Engine.get_main_loop() as SceneTree).root
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_controller = main.get_node("GameController")
	_controller.campaign_save_path = _SAVE  # nie den echten Fortschritt anfassen
	root.add_child(main)
	_hud = main.get_node("CanvasLayer/HUD")
	_play_chapter_one()
	main.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_SAVE))
	return _failures

func _press(name: String) -> void:
	var button := _hud.find_child(name, true, false) as Button
	if button == null or not button.is_visible_in_tree() or button.disabled:
		_failures.append("Knopf '%s' fehlt, ist unsichtbar oder gesperrt" % name)
		return
	button.pressed.emit()

func _expect_step(number: int) -> void:
	var step: Dictionary = _controller._tutorial.current()
	if step.get("number", 0) != number:
		_failures.append("Einfuehrung steht bei Schritt %s statt %d" % [step.get("number", "Ende"), number])

func _play_chapter_one() -> void:
	EventBus.campaign_state_changed.emit(_controller._campaign.overview())
	_press("CampaignButton")
	_press("Chapter_kap_01")
	_press("StoryButton")
	if _controller._timer.paused:
		_failures.append("Zeit steht nach dem Schliessen der Geschichte noch still")
	_expect_step(1)
	EventBus.tutorial_action.emit(&"camera")
	_press("TabBuild")
	_expect_step(3)
	_press("Card_house")
	EventBus.build_requested.emit(&"house", _free_cell(&"house"))
	_expect_step(4)
	_press("TabWorkers")
	_press("Plus_bakery")
	_expect_step(6)
	_press("Speed_4")
	_press("TabResearch")
	_expect_step(8)
	_hud._process(0.0)
	_press("TutorialButton")
	if not _controller._tutorial.current().is_empty():
		_failures.append("Einfuehrung endet nicht")
	var ticks := 0
	while not _controller._scenario.completed and ticks < _MAX_TICKS:
		_controller._on_tick()
		ticks += 1
		while _controller._dialogue.is_active():
			var choices: VBoxContainer = _hud._dialogue_choices
			if choices.get_child_count() == 0:
				_failures.append("Dialog ohne Antwortknopf")
				return
			(choices.get_child(0) as Button).pressed.emit()
	if not _controller._scenario.completed:
		_failures.append("Kapitel 1 nach %d Zuegen nicht geschafft (Brot: %d)" % [ticks, _controller._economy.get_stock(&"bread")])
	elif not _hud._story.visible:
		_failures.append("Kapitelabschluss zeigt keine Geschichte")
	print("  Kapitel 1 ueber die Oberflaeche geschafft nach %d Zuegen" % ticks)

func _free_cell(def_id: StringName) -> Vector2i:
	var keep: Vector2i = _controller._economy.buildings[0].cell
	for r in range(1, 20):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if _controller._can_build(def_id, keep + Vector2i(x, y))["ok"]:
					return keep + Vector2i(x, y)
	_failures.append("kein Bauplatz fuer %s" % def_id)
	return keep
