class_name GridWorld
extends Node2D
## Shared point-and-click exploration on a 16px grid (base + organ zones).
## One screen, like the roam.png mockup: the painted chrome (dark background, HUD boxes,
## bone border) comes from the "roaming" group of assets/map.tscn.
##
## A level is either:
##  - painted: _map_group() returns a group of assets/map.tscn whose world layers are used
##    as-is; holes block, floor (incl. raised rock) is walkable; the "pc" layer marks the start.
##  - code: _get_layout() returns ASCII rows (20x11) drawn inside DesignedMap.PLAY_RECT.
##    Legend: '#' hole  '.' floor  'P' player start. Holes are autotiled like the painted maps.
## Entities come from _markers() ({cell: char} -> _entity_for_char()). An entity may cover
## several cells ("size": Vector2i, anchored at its top-left cell); art is always drawn at 1x.
## Grid coordinates are always map.tscn cells (0..29, 0..16).

const STEP_TIME := 0.12
const SCREEN := Rect2i(0, 0, 30, 17)

var scene_path := ""
var tiles: TileMapLayer          # world layer used for local_to_map / map_to_local
var astar := AStarGrid2D.new()
var player: Sprite2D
var player_cell := Vector2i.ZERO
var entities := {}               # Vector2i -> Dictionary {type, id, node, ...}
var hud: Hud
var cursor: Sprite2D

var _path: Array[Vector2i] = []
var _moving := false
var _pending_interact: Dictionary = {}
var _busy := false               # true during dialogue / transitions
var _anim_t := 0.0


# ---- Subclass hooks ------------------------------------------------------
func _map_group() -> String:
	return ""

func _get_layout() -> PackedStringArray:
	return PackedStringArray()

## Painted levels: {Vector2i cell: "marker char"}.
func _markers() -> Dictionary:
	return {}

func _entity_for_char(_c: String, _cell: Vector2i) -> Dictionary:
	return {}

func _on_interact(_entity: Dictionary, _cell: Vector2i) -> void:
	pass

func _on_world_ready() -> void:
	pass


# ---- Setup ---------------------------------------------------------------
func _ready() -> void:
	astar.region = SCREEN
	astar.cell_size = Vector2(Art.TILE, Art.TILE)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	astar.fill_solid_region(SCREEN, true)

	DesignedMap.take_layers("roaming", ["background"], self)
	var start := Vector2i(DesignedMap.PLAY_RECT.position) + Vector2i(1, 1)
	var group := _map_group()
	if group != "":
		start = _build_painted(group)
	else:
		start = _build_from_layout()
	DesignedMap.take_layers("roaming", ["bg_edit", "border"], self)

	if GameState.return_scene == scene_path and GameState.return_position != Vector2i(-1, -1):
		start = GameState.return_position
		GameState.return_position = Vector2i(-1, -1)

	cursor = Sprite2D.new()
	cursor.texture = Art.ui(Art.CURSOR_A)
	cursor.visible = false
	cursor.z_index = 5
	add_child(cursor)

	player = Sprite2D.new()
	player.texture = Art.tex(Art.SHEET_PC, Art.PLEP_IDLE[0])
	player.z_index = 10
	add_child(player)
	player_cell = start
	player.position = tiles.map_to_local(start)

	hud = Hud.new()
	add_child(hud)
	_on_world_ready()


func _build_painted(group: String) -> Vector2i:
	var names := DesignedMap.map_layer_names(group)
	var clip := DesignedMap.make_clip(self)
	var layers_by_name := DesignedMap.take_layers(group, names, clip)
	DesignedMap.clip_layers(layers_by_name.values(), clip)
	var layers: Array = []
	for n in names:
		if layers_by_name.has(n):
			layers.append(layers_by_name[n])
	tiles = layers[0]
	var floor_map := DesignedMap.floor_cells(layers)
	for c in floor_map:
		if floor_map[c] and DesignedMap.PLAY_RECT.has_point(c):
			astar.set_point_solid(c, false)
	var pc_holder := Node.new()
	var pc := DesignedMap.take_layers(group, ["pc"], pc_holder)
	var start := DesignedMap.first_cell(pc.get("pc"), Vector2i(15, 8))
	pc_holder.free()
	_spawn_markers()
	return start


func _spawn_markers() -> void:
	var marks := _markers()
	for cell in marks:
		var e := _entity_for_char(marks[cell], cell)
		if not e.is_empty():
			_spawn_entity(e, cell)


func _build_from_layout() -> Vector2i:
	var clip := DesignedMap.make_clip(self)
	clip.modulate = _tint()
	var layout := _get_layout()
	tiles = DesignedMap.build_layout(layout, clip)
	var origin := Vector2i(DesignedMap.PLAY_RECT.position)
	var start := origin + Vector2i(1, 1)
	for y in layout.size():
		for x in layout[y].length():
			var cell := origin + Vector2i(x, y)
			if layout[y][x] == "#":
				continue
			astar.set_point_solid(cell, false)
			if layout[y][x] == "P":
				start = cell
	_spawn_markers()
	return start


## Colour tint of the world tiles (lungs, liver, brain read differently with the same tiles).
func _tint() -> Color:
	return Color.WHITE


## Moves Plep instantly (cutscenes: knocked out into a cell, squeezing through a crack...).
func teleport(cell: Vector2i) -> void:
	stop_moving()
	player_cell = cell
	player.position = tiles.map_to_local(cell)


func _spawn_entity(e: Dictionary, cell: Vector2i) -> void:
	if e.has("id") and GameState.defeated_overworld_ids.has(e["id"]):
		return
	var size: Vector2i = e.get("size", Vector2i.ONE)
	var cells: Array[Vector2i] = []
	for dy in size.y:
		for dx in size.x:
			cells.append(cell + Vector2i(dx, dy))
	var s := Sprite2D.new()
	s.texture = e.get("texture")
	# Centre of the footprint, snapped to whole pixels.
	s.position = (tiles.map_to_local(cell) + Vector2(size - Vector2i.ONE) * Art.TILE / 2.0).floor()
	if e.has("offset"):
		s.offset = e["offset"]
	if e.has("tint"):
		s.material = Art.recolor(e["tint"])
	if e.has("flip"):
		s.flip_h = e["flip"]
	s.z_index = 8
	add_child(s)
	e["node"] = s
	e["cells"] = cells
	e["anchor_pos"] = s.position
	for c in cells:
		entities[c] = e
		if e.get("solid", true):
			astar.set_point_solid(c, true)


func remove_entity(cell: Vector2i) -> void:
	if not entities.has(cell):
		return
	var e: Dictionary = entities[cell]
	(e["node"] as Node).queue_free()
	for c in e["cells"]:
		entities.erase(c)
		astar.set_point_solid(c, false)


# ---- Input & movement ----------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := tiles.local_to_map(tiles.to_local(get_global_mouse_position()))
		if not astar.is_in_boundsv(cell):
			return
		_click_cell(cell)


func _click_cell(cell: Vector2i) -> void:
	_pending_interact = {}
	if entities.has(cell):
		var e: Dictionary = entities[cell]
		for fc in e["cells"]:
			if _is_adjacent(player_cell, fc):
				_on_interact(e, cell)
				return
		var best: Array[Vector2i] = []
		for fc in e["cells"]:
			for n in _neighbors(fc):
				if astar.is_in_boundsv(n) and not astar.is_point_solid(n):
					var p := astar.get_id_path(player_cell, n)
					if not p.is_empty() and (best.is_empty() or p.size() < best.size()):
						best = p
		if best.is_empty():
			return
		_pending_interact = {"cell": cell}
		_start_path(best, cell)
	elif not astar.is_point_solid(cell):
		_start_path(astar.get_id_path(player_cell, cell), cell)


func _start_path(p: Array[Vector2i], target: Vector2i) -> void:
	if p.is_empty():
		return
	cursor.position = tiles.map_to_local(target)
	cursor.visible = true
	_path = p
	_path.pop_front()  # current cell
	if not _moving:
		_step()


func _step() -> void:
	if _path.is_empty():
		_moving = false
		cursor.visible = false
		if not _pending_interact.is_empty():
			var c: Vector2i = _pending_interact["cell"]
			_pending_interact = {}
			if entities.has(c):
				_on_interact(entities[c], c)
		return
	_moving = true
	var next: Vector2i = _path.pop_front()
	if next.x != player_cell.x:
		player.flip_h = next.x < player_cell.x
	player_cell = next
	var tw := create_tween()
	tw.tween_property(player, "position", tiles.map_to_local(next), STEP_TIME)
	tw.finished.connect(_step)


func stop_moving() -> void:
	_path.clear()
	_pending_interact = {}


func _process(delta: float) -> void:
	_anim_t += delta * (8.0 if _moving else 4.0)
	player.texture = Art.tex(Art.SHEET_PC, Art.PLEP_IDLE[int(_anim_t) % Art.PLEP_IDLE.size()])
	for cell in entities:
		var e: Dictionary = entities[cell]
		if e.get("bob", false) and cell == e["cells"][0]:
			var n: Sprite2D = e["node"]
			n.position.y = e["anchor_pos"].y + roundf(sin(_anim_t * 1.5 + cell.x) * 1.0)


func _neighbors(c: Vector2i) -> Array[Vector2i]:
	return [c + Vector2i.UP, c + Vector2i.DOWN, c + Vector2i.LEFT, c + Vector2i.RIGHT]


func _is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1


func say(lines: Array) -> void:
	_busy = true
	stop_moving()
	await DialogueBox.play(self, lines)
	_busy = false
