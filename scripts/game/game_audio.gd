class_name GameAudio
extends Node
## GameAudio — Musik, Umgebung und Geraeusche. Hoert nur auf den EventBus.
## Welche Datei wann laeuft, steht in data/audio.json, die Dateien in assets/audio/.

const SETTINGS_PATH := "user://settings.cfg"
const BUSES := {&"Musik": "Musik", &"Effekte": "Geräusche und Umgebung"}
const FADE := 2.0
const BATTLE_RADIUS := 14  # Zellen um den Bergfried
const BATTLE_HOLD := 8.0  # so lange nach dem letzten Feind spielt die Schlacht weiter
const MIN_GAP_MS := 180  # dasselbe Geraeusch nicht oefter (Tempo 8x)

var _playing := false  # laeuft ein Spiel oder nur das Titelbild?
var _epoch := ""
var _night := false
var _weather: StringName = &"clear"
var _season: StringName = &"spring"
var _battle_until := 0
var _health := {}  # Einheit -> Leben beim letzten Kampfschritt
var _last_played := {}
var _tracks := {}  # Kanal -> {id, player}
var _voices: Array[AudioStreamPlayer] = []

func _ready() -> void:
	load_volumes()
	for i in 8:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Effekte"
		add_child(voice)
		_voices.append(voice)
	var start := func(_id: String) -> void: _playing = true
	EventBus.scenario_selected.connect(start)
	EventBus.campaign_chapter_selected.connect(start)
	EventBus.load_requested.connect(func() -> void: _playing = true)
	EventBus.scenario_state_changed.connect(func(info: Dictionary) -> void: _epoch = info.get("epoch", ""))
	EventBus.daytime_changed.connect(func(_tod: float, phase: StringName, _display: String) -> void: _night = phase == &"night")
	EventBus.weather_changed.connect(func(weather: StringName, _display: String) -> void: _weather = weather)
	EventBus.season_changed.connect(func(season: StringName, _display: String) -> void: _season = season)
	EventBus.combat_state_changed.connect(_on_combat_state)
	EventBus.tower_shots.connect(func(_shots: Array) -> void: play(&"sfx_arrow"))
	EventBus.build_failed.connect(func(_reason: String) -> void: play(&"sfx_error"))
	EventBus.dialogue_started.connect(func(_npc: Dictionary, _node: Dictionary) -> void: play(&"sfx_page"))
	EventBus.sound_requested.connect(play)
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is BaseButton:
			node.pressed.connect(play.bind(&"sfx_click")))
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.autostart = true
	timer.timeout.connect(_update_tracks)
	add_child(timer)

func _exit_tree() -> void:
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null

func play(id: StringName) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(id, -MIN_GAP_MS)) < MIN_GAP_MS:
		return
	_last_played[id] = now
	for voice in _voices:
		if not voice.playing:
			voice.stream = stream(id)
			voice.volume_db = _db(String(id), "sfx")
			voice.play()
			return

static func stream(id: StringName) -> AudioStream:
	return load("res://assets/audio/%s.ogg" % id)

func _db(id: String, fallback: String) -> float:
	var volumes: Dictionary = Database.audio["volume_db"]
	return volumes.get(id, volumes[fallback])

func music_id() -> StringName:
	var music: Dictionary = Database.audio["music"]
	if not _playing:
		return StringName(music["title"])
	if Time.get_ticks_msec() < _battle_until:
		return StringName(music["battle"])
	return StringName(music.get(_epoch, music["default"]))

func ambience_id() -> StringName:
	if not _playing:
		return &""
	var ambience: Dictionary = Database.audio["ambience"]
	if _weather == &"rain":
		return StringName(ambience["rain"])
	if _season == &"winter":
		return StringName(ambience["winter"])
	return StringName(ambience["night" if _night else "day"])

func _update_tracks() -> void:
	_switch("music", music_id(), &"Musik")
	_switch("ambience", ambience_id(), &"Effekte")

## Ueberblenden: Das alte Stueck laeuft leise aus, das neue blendet ein.
func _switch(channel: String, id: StringName, bus: StringName) -> void:
	var current: Dictionary = _tracks.get(channel, {"id": &"", "player": null})
	if current["id"] == id:
		return
	if current["player"] != null:
		var old: AudioStreamPlayer = current["player"]
		var fade_out := create_tween()
		fade_out.tween_property(old, "volume_db", -60.0, FADE)
		fade_out.tween_callback(old.queue_free)
	var player: AudioStreamPlayer = null
	if id != &"":
		player = AudioStreamPlayer.new()
		var track: AudioStreamOggVorbis = stream(id)
		track.loop = true
		player.stream = track
		player.bus = bus
		player.volume_db = -40.0
		add_child(player)
		player.play()
		create_tween().tween_property(player, "volume_db", _db(String(id), channel), FADE)
	_tracks[channel] = {"id": id, "player": player}

## Feinde beim Dorf bringen die Schlachtmusik, verlorenes Leben klingt nach Waffen.
func _on_combat_state(snapshot: Dictionary) -> void:
	var keep: Vector2i = snapshot["keeps"][CombatSystem.FACTION_PLAYER]["cell"]
	var health := {}
	var sounds: Array[StringName] = []
	var hit := false
	for unit: Dictionary in snapshot["units"]:
		health[unit["id"]] = unit["hp"]
		hit = hit or unit["hp"] < _health.get(unit["id"], 0)
		sounds.append(&"sfx_cannon" if unit["type_id"] == &"cannoneer" else
			&"sfx_arrow" if unit["attack_range"] > 1 else &"sfx_swords")
		var distance: Vector2i = (unit["cell"] - keep).abs()
		if unit["faction"] == CombatSystem.FACTION_ENEMY and maxi(distance.x, distance.y) <= BATTLE_RADIUS:
			_battle_until = Time.get_ticks_msec() + int(BATTLE_HOLD * 1000)
	if hit:
		play(sounds.pick_random())
	_health = health

# --- Lautstaerke --------------------------------------------------------------

static func volume(bus: StringName) -> float:
	return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(bus))

static func set_volume(bus: StringName, value: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_linear(index, value)
	AudioServer.set_bus_mute(index, value <= 0.0)

static func save_volumes(path: String = SETTINGS_PATH) -> void:
	var config := ConfigFile.new()
	for bus: StringName in BUSES:
		config.set_value("volume", bus, volume(bus))
	config.save(path)

static func load_volumes(path: String = SETTINGS_PATH) -> void:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	for bus: StringName in BUSES:
		set_volume(bus, config.get_value("volume", bus, 1.0))
