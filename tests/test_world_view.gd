extends RefCounted
## Tests fuer die Welt-Darstellung: Tiefensortierung auch weit weg vom Ursprung
## und Kleindeko, deren Textur kleiner als eine Bodenkachel ist.

const _FAR := Vector2(150000, 150000)  # weit jenseits der z_index-Grenze (4096)

func run() -> Array:
	var failures: Array = []
	var tree := Engine.get_main_loop() as SceneTree
	var view: Node2D = load("res://scripts/game/world_view.gd").new()
	var camera := Camera2D.new()
	tree.root.add_child(view)
	tree.root.add_child(camera)
	camera.make_current()
	var map := WorldMap.new()
	map.generate(1234, 64, 64, Database.biomes)
	view._on_world_changed(map)
	camera.position = _FAR
	camera.force_update_scroll()
	view._update_streaming()
	_test_depth_far_away(view, failures)
	_test_decor_tiles_exist(view, failures)
	view.free()
	camera.free()
	return failures

## Stehende Sprites sortieren ueber ihre Fusslinie (y-sort), nicht ueber z_index:
## z_index ist auf +-4096 begrenzt, die Welt ist es nicht.
func _test_depth_far_away(view: Node2D, failures: Array) -> void:
	var checked := 0
	for container in view._features_root.get_children():
		if not container.y_sort_enabled:
			failures.append("depth: Chunk-Container ohne y_sort_enabled")
			return
		for sprite in container.get_children():
			checked += 1
			if sprite.z_index != 0:
				failures.append("depth: Sprite nutzt z_index %d statt y-sort" % sprite.z_index)
				return
	if checked == 0:
		failures.append("depth: keine Sprites im Ferngebiet gefunden")

## Jede platzierte Deko-Kachel muss in ihrer Quelle wirklich existieren.
func _test_decor_tiles_exist(view: Node2D, failures: Array) -> void:
	var cells: Array = view._decor.get_used_cells()
	if cells.is_empty():
		failures.append("decor: keine Deko gezeichnet")
	for cell in cells:
		var source: TileSetAtlasSource = view._decor.tile_set.get_source(view._decor.get_cell_source_id(cell))
		if not source.has_tile(Vector2i.ZERO):
			failures.append("decor: Kachel ohne Bild auf %s" % cell)
			return
