class_name DesignedMap
extends RefCounted
## Reads the hand-painted screens in assets/map.tscn (Resprite export).
## Groups: "roaming", "fight", "heart_boss", "dialogue". Every group is one 30x17-cell screen.
## The bone border is painted ON the outer ring of world cells (x 4/25, y 2/14), so the
## playfield units may stand on is PLAY_RECT = x 5..24, y 3..13. The rest is HUD chrome.
## World tiles (tileset_7_world) with atlas row < 4 are floor ("rock" terrain), rows 4-7 are holes.

const MAP_SCENE := "res://assets/map.tscn"
const PLAY_RECT := Rect2i(5, 3, 20, 11)
const FRAME_RECT := Rect2i(4, 2, 22, 13)   # play area + the ring the border is painted on
const WORLD_SOURCE := 7


## Moves the named TileMapLayers of one group out of map.tscn into `parent`, in the given order.
## Returns {name: TileMapLayer}. Missing names are skipped.
static func take_layers(group: String, names: Array, parent: Node) -> Dictionary:
	var root: Node = (load(MAP_SCENE) as PackedScene).instantiate()
	var out := {}
	var g := root.get_node_or_null(group)
	if g != null:
		for n in names:
			var layer := g.get_node_or_null(NodePath(String(n))) as TileMapLayer
			if layer == null:
				continue
			g.remove_child(layer)
			layer.owner = null
			layer.visible = true
			layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			layer.name = "%s_%s" % [group, n]
			parent.add_child(layer)
			out[n] = layer
	root.free()
	return out


## Names of the world layers of a group ("map", "map1", "map2", ...), bottom to top.
static func map_layer_names(group: String) -> Array:
	var root: Node = (load(MAP_SCENE) as PackedScene).instantiate()
	var names := []
	var g := root.get_node_or_null(group)
	if g != null:
		for c in g.get_children():
			if c is TileMapLayer and String(c.name).begins_with("map"):
				names.append(String(c.name))
	root.free()
	return names


## cell -> true (floor) / false (hole), using the top-most world layer at each cell.
static func floor_cells(map_layers: Array) -> Dictionary:
	var top := {}
	for layer in map_layers:
		var tl := layer as TileMapLayer
		for c in tl.get_used_cells():
			if tl.get_cell_source_id(c) == WORLD_SOURCE:
				top[c] = tl.get_cell_atlas_coords(c).y < 4
	return top


## Cells covered by raised rock layers (everything above the first world layer).
static func raised_cells(map_layers: Array) -> Dictionary:
	var out := {}
	for i in range(1, map_layers.size()):
		for c in (map_layers[i] as TileMapLayer).get_used_cells():
			out[c] = true
	return out


## Pixel rect of the bone line around the playfield (middle of the FRAME_RECT ring cells).
const CLIP_RECT := Rect2(72, 40, 336, 192)


## Control that clips world tiles to the inside of the bone frame, so floor painted on the
## ring never shows outside the border (the Resprite export drops the raster layer that hid it).
## Children keep screen coordinates: give them position = -clip.position (see clip_layer()).
static func make_clip(parent: Node) -> Control:
	var clip := Control.new()
	clip.name = "WorldClip"
	clip.position = CLIP_RECT.position
	clip.size = CLIP_RECT.size
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(clip)
	return clip


static func clip_layers(layers: Array, clip: Control) -> void:
	for l in layers:
		(l as Node2D).position = -clip.position


## Draws a code room: ASCII rows ('#' = hole, anything else = floor), max 20x11, top-left at
## PLAY_RECT.position. Holes are autotiled like the painted maps and the ring under the border
## continues whatever lies next to it inside (the clip hides the outer half). Returns the layer.
static func build_layout(layout: PackedStringArray, clip: Control) -> TileMapLayer:
	var tiles := TileMapLayer.new()
	tiles.tile_set = Art.make_tileset()
	clip.add_child(tiles)
	clip_layers([tiles], clip)
	var origin := Vector2i(PLAY_RECT.position)
	var holes := {}
	for y in layout.size():
		for x in layout[y].length():
			if layout[y][x] == "#":
				holes[origin + Vector2i(x, y)] = true
	var ring_floor := {}
	for y in range(FRAME_RECT.position.y, FRAME_RECT.end.y):
		for x in range(FRAME_RECT.position.x, FRAME_RECT.end.x):
			var rc := Vector2i(x, y)
			if PLAY_RECT.has_point(rc):
				continue
			var inner := Vector2i(clampi(x, PLAY_RECT.position.x, PLAY_RECT.end.x - 1),
				clampi(y, PLAY_RECT.position.y, PLAY_RECT.end.y - 1))
			if holes.has(inner):
				holes[rc] = true
			else:
				ring_floor[rc] = true
	for y in range(FRAME_RECT.position.y, FRAME_RECT.end.y):
		for x in range(FRAME_RECT.position.x, FRAME_RECT.end.x):
			var cell := Vector2i(x, y)
			var plain := Art.T_FLOOR if (x * 7 + y * 3) % 5 else Art.T_FLOOR_ALT
			if not PLAY_RECT.has_point(cell):
				if ring_floor.has(cell):
					tiles.set_cell(cell, 0, plain)
			elif holes.has(cell):
				tiles.set_cell(cell, 0, Art.hole_tile(holes, cell))
			else:
				tiles.set_cell(cell, 0, plain)
	return tiles


static func first_cell(layer: TileMapLayer, fallback: Vector2i) -> Vector2i:
	if layer == null:
		return fallback
	var cells := layer.get_used_cells()
	return cells[0] if not cells.is_empty() else fallback
