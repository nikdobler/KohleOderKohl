class_name GroundView
extends Polygon2D
## GroundView — zeichnet den gesamten Boden mit einem Shader (shaders/ground.gdshader).
##
## Statt einer Kachel je Zelle haelt der Boden eine umlaufende Zellkarte
## (MAP x MAP, Zelle modulo MAP): Der Chunk-Renderer traegt nur ein, welcher
## Untergrund wo liegt. Das Polygon deckt immer genau die Kamerasicht ab.

const MAP: int = 256
## Reihenfolge = Schicht im Texture2DArray (siehe tools/art/ground.py).
const LAYERS: Array[StringName] = [
	&"grassland", &"valley", &"forest", &"hills", &"heath", &"swamp", &"beach",
	&"sand", &"desert", &"highlands", &"snow", &"dirt", &"farmland", &"water",
]
const PATH_FLAG: int = 16  # Bit 0-3: verbundene Nachbarn, Bit 4: hier ist ein Weg

var _cells := Image.create(MAP, MAP, false, Image.FORMAT_RG8)
var _texture: ImageTexture
var _dirty := false

func _init(cell_origin: Vector2) -> void:
	_texture = ImageTexture.create_from_image(_cells)
	var shader_material := ShaderMaterial.new()
	shader_material.shader = load("res://shaders/ground.gdshader")
	shader_material.set_shader_parameter("grounds", _load_grounds())
	shader_material.set_shader_parameter("cells", _texture)
	shader_material.set_shader_parameter("warp", _make_warp())
	shader_material.set_shader_parameter("cell_origin", cell_origin)
	shader_material.set_shader_parameter("tile_size", Vector2(AssetRegistry.TILE_SIZE))
	shader_material.set_shader_parameter("water_layer", LAYERS.find(&"water"))
	shader_material.set_shader_parameter("dirt_layer", LAYERS.find(&"dirt"))
	material = shader_material

func _process(_delta: float) -> void:
	if _dirty:
		_dirty = false
		_texture.update(_cells)
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var half := get_viewport_rect().size / camera.zoom / 2.0 + Vector2(8, 8)
	var c := to_local(camera.get_screen_center_position())
	polygon = PackedVector2Array([c - half, c + Vector2(half.x, -half.y), c + half, c + Vector2(-half.x, half.y)])

## Untergrund einer Zelle setzen; der Weg bleibt erhalten.
func set_ground(cell: Vector2i, ground: StringName) -> void:
	var at := _wrap(cell)
	var pixel := _cells.get_pixelv(at)
	pixel.r8 = maxi(LAYERS.find(ground), 0)
	_cells.set_pixelv(at, pixel)
	_dirty = true

## Weg einer Zelle setzen: [param mask] = verbundene Nachbarn (Bit 0-3), -1 = kein Weg.
func set_path(cell: Vector2i, mask: int) -> void:
	var at := _wrap(cell)
	var pixel := _cells.get_pixelv(at)
	pixel.g8 = 0 if mask < 0 else mask | PATH_FLAG
	_cells.set_pixelv(at, pixel)
	_dirty = true

func ground_at(cell: Vector2i) -> StringName:
	return LAYERS[_cells.get_pixelv(_wrap(cell)).r8]

func _wrap(cell: Vector2i) -> Vector2i:
	return Vector2i(posmod(cell.x, MAP), posmod(cell.y, MAP))

func _load_grounds() -> Texture2DArray:
	var images: Array[Image] = []
	for layer in LAYERS:
		var image := AssetRegistry.get_texture(StringName("ground_%s" % layer)).get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(256, 256, Image.INTERPOLATE_NEAREST)
		image.generate_mipmaps()
		images.append(image)
	var array := Texture2DArray.new()
	array.create_from_images(images)
	return array

## Zwei kachelbare Rauschkanaele fuer Grenzverzerrung und Wasserglitzer.
func _make_warp() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	var a := noise.get_seamless_image(128, 128)
	noise.seed = 7
	var b := noise.get_seamless_image(128, 128)
	var image := Image.create(128, 128, false, Image.FORMAT_RG8)
	for y in 128:
		for x in 128:
			image.set_pixel(x, y, Color(a.get_pixel(x, y).r, b.get_pixel(x, y).r, 0))
	return ImageTexture.create_from_image(image)
