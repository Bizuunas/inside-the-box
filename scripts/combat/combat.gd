extends Node2D
## Turn-based grid combat. Arenas (GameState.pending_arena):
##   "fight"      — painted (map.tscn): enemy spawns = its "npc" layer, Plep = its "pc" layer
##   "heart_boss" — painted: its "npc" layer IS the Heart (a rooted 4x9 footprint in the pit)
##   "liver"      — code room (ARENAS): disco inside the Liver, Alcohol boss (4x4)
##   "brain"      — code room (ARENAS): the head cavity, Brain boss (4x4)
## All bosses follow the Heart's pattern: rooted multi-cell body, telegraphed big attack every
## 3rd turn (lands next turn), melee when Plep is adjacent, a ranged shot otherwise.
## Rules from the design doc:
##  - one action per turn: MOVE (<= move_count cells) OR MELEE / RANGED / SPECIAL attack
##  - holes and raised rocks block movement; player turn, then all enemies act
##  - win: all enemies dead -> rewards.  lose: HP 0 -> respawn at base, debuff, hidden embryo damage

enum Mode { MOVE, MELEE, RANGED, SPECIAL }

const SCREEN := Rect2i(0, 0, 30, 17)
const SPECIAL_COOLDOWN := 3

const ENEMY_DEFS := {
	"virus": {"hp": 6, "dmg": 2, "move": 2},
	"heart": {"hp": 30, "dmg": 4, "move": 0, "boss": true, "name": "HEART",
		"spit_range": 6, "spit_dmg": 2, "shot_color": "8a1c24"},
	# Tuned after play testing: shots only reach 5 cells, so keeping distance is a real choice.
	"alcohol": {"hp": 30, "dmg": 4, "move": 0, "boss": true, "name": "ALCOHOL",
		"region": Art.ALCOHOL, "rect": Rect2i(13, 4, 4, 4),
		"spit_range": 5, "spit_dmg": 2, "shot_color": "c8963c"},
	"brain": {"hp": 40, "dmg": 5, "move": 0, "boss": true, "name": "SMEGENYS",
		"region": Art.BRAIN, "rect": Rect2i(13, 5, 4, 4),
		"spit_range": 5, "spit_dmg": 2, "shot_color": "e070a0"},
}

## Code arenas: 20x11 rooms ('#' = hole) drawn inside DesignedMap.PLAY_RECT (top-left = cell 5,3).
const ARENAS := {
	"liver": {"tint": Color(0.95, 0.85, 1.0), "pc": Vector2i(14, 12), "layout": [
		"###..............###",
		"#..................#",
		"...##..........##...",
		"...##..........##...",
		"....................",
		"....................",
		"..##............##..",
		"..##............##..",
		"....................",
		"#..................#",
		"###..............###",
	]},
	"brain": {"tint": Color(1.0, 0.8, 0.9), "pc": Vector2i(14, 12), "layout": [
		"###..............###",
		"#..................#",
		"........####........",
		"..##....####....##..",
		"..##....####....##..",
		"........####........",
		"....................",
		"....##........##....",
		"....................",
		"#..................#",
		"###..............###",
	]},
}

var tiles: TileMapLayer
var astar := AStarGrid2D.new()
var obstacles := {}            # Vector2i -> true (inside the play area)
var units: Array[Dictionary] = []
var player: Dictionary
var mode := Mode.MOVE
var special_cd := 0
var turn := 1
var _input_locked := false
var _hover_cell := Vector2i(-1, -1)
var _overlay: Node2D
var _action_buttons := {}
var _log: Label
var _stats_label: Label
var _portrait: TextureRect
var _gauge: TextureProgressBar
var _boss_bar_fill: ColorRect
var _vignette: ColorRect
var _anim_t := 0.0
var _hurt_t := 0.0
var _boss_pulse_cells: Array[Vector2i] = []
var _boss_charging := false
var _clip: Control
var _disco := false
var _dizzy_turns := 0          # Alcohol's spill: -1 move while > 0
var _good_half_spoke := false  # Brain: the good half starts resisting below 60% HP


func _ready() -> void:
	randomize()
	astar.region = SCREEN
	astar.cell_size = Vector2(Art.TILE, Art.TILE)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	astar.fill_solid_region(SCREEN, true)

	var arena := GameState.pending_arena
	var painted := arena == "fight" or arena == "heart_boss"
	var group := arena if painted else "fight"     # code arenas reuse the fight screen's HUD chrome
	DesignedMap.take_layers(group, ["background"], self)
	_clip = DesignedMap.make_clip(self)
	var layers: Array = []
	var boss_layer: TileMapLayer = null
	var pc_cell := Vector2i(14, 12)
	var npc_cells: Array[Vector2i] = []
	if painted:
		var names := DesignedMap.map_layer_names(group)
		var by_name := DesignedMap.take_layers(group, names, _clip)
		DesignedMap.clip_layers(by_name.values(), _clip)
		for n in names:
			if by_name.has(n):
				layers.append(by_name[n])
		tiles = layers[0]
		if arena == "heart_boss":
			boss_layer = DesignedMap.take_layers(group, ["npc"], _clip).get("npc")
			DesignedMap.clip_layers([boss_layer], _clip)
		# Spawn markers painted in the mockup (pc + npc layers), read then discarded.
		var holder := Node.new()
		var marks := DesignedMap.take_layers(group, ["pc", "npc"], holder)
		pc_cell = DesignedMap.first_cell(marks.get("pc"), Vector2i(8, 8))
		if arena == "fight" and marks.has("npc"):
			npc_cells = (marks["npc"] as TileMapLayer).get_used_cells()
		holder.free()
	else:
		var def: Dictionary = ARENAS[arena]
		_clip.modulate = def["tint"]
		_disco = arena == "liver"
		tiles = DesignedMap.build_layout(PackedStringArray(def["layout"]), _clip)
		pc_cell = def["pc"]
	DesignedMap.take_layers(group, ["bg_edit", "border"], self)

	if painted:
		_build_walkability(layers, boss_layer)
	else:
		_build_walkability_layout(PackedStringArray(ARENAS[arena]["layout"]))


	_overlay = Node2D.new()
	_overlay.z_index = 3
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)

	_spawn_units(pc_cell, npc_cells, boss_layer)
	_build_ui()
	_log_msg("Tavo ėjimas. Pasirink veiksmą dešinėje.")
	_refresh()


# ---------------------------------------------------------------- arena
func _build_walkability(layers: Array, boss_layer: TileMapLayer) -> void:
	var floor_map := DesignedMap.floor_cells(layers)
	var raised := DesignedMap.raised_cells(layers)
	var play := DesignedMap.PLAY_RECT
	for y in range(play.position.y, play.end.y):
		for x in range(play.position.x, play.end.x):
			var c := Vector2i(x, y)
			if floor_map.get(c, false) and not raised.has(c):
				astar.set_point_solid(c, false)
			else:
				obstacles[c] = true
	if boss_layer != null:
		for c in boss_layer.get_used_cells():
			obstacles[c] = true
			astar.set_point_solid(c, true)


func _build_walkability_layout(layout: PackedStringArray) -> void:
	var origin := Vector2i(DesignedMap.PLAY_RECT.position)
	for y in layout.size():
		for x in layout[y].length():
			var c := origin + Vector2i(x, y)
			if layout[y][x] == "#":
				obstacles[c] = true
			else:
				astar.set_point_solid(c, false)


func _move_range() -> int:
	return maxi(1, GameState.move_count - (1 if _dizzy_turns > 0 else 0))


func _walkable(c: Vector2i) -> bool:
	return DesignedMap.PLAY_RECT.has_point(c) and not obstacles.has(c)


func _free_cell_near(target: Vector2i) -> Vector2i:
	for r in range(0, 10):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := target + Vector2i(dx, dy)
				if _walkable(c) and _unit_at(c).is_empty():
					return c
	return target


func _spawn_units(pc_cell: Vector2i, npc_cells: Array[Vector2i], boss_layer: TileMapLayer) -> void:
	var pnode := Sprite2D.new()
	pnode.texture = Art.tex(Art.SHEET_PC, Art.PLEP_IDLE[0])
	player = _make_unit("plep", _free_cell_near(pc_cell), GameState.hp, GameState.max_hp,
		GameState.melee_damage, GameState.move_count, pnode, true)

	var enemies := GameState.pending_enemies
	if enemies.is_empty():
		enemies = ["virus"]
	var spawn_i := 0
	for key in enemies:
		var d: Dictionary = ENEMY_DEFS[key]
		if d.get("boss", false):
			_spawn_boss(key, d, boss_layer)
			continue
		var s := Sprite2D.new()
		s.texture = Art.chars(Art.VIRUS)
		var target := npc_cells[spawn_i % npc_cells.size()] if not npc_cells.is_empty() else Vector2i(22, 6)
		spawn_i += 1
		_make_unit(key, _free_cell_near(target), d["hp"], d["hp"], d["dmg"], d["move"], s, false)


## Bosses are rooted, multi-cell units. Heart's body is its painted tile layer; Alcohol and
## Brain are sprites drawn at 1x, centred on their footprint rect (which blocks movement).
func _spawn_boss(key: String, d: Dictionary, boss_layer: TileMapLayer) -> void:
	var cells: Array[Vector2i] = []
	var node: Node2D = boss_layer
	if d.has("rect"):
		var r: Rect2i = d["rect"]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				cells.append(Vector2i(x, y))
				obstacles[Vector2i(x, y)] = true
				astar.set_point_solid(Vector2i(x, y), true)
		var spr := Sprite2D.new()
		spr.texture = Art.chars(d["region"])
		node = spr
	elif boss_layer != null:
		cells = boss_layer.get_used_cells()
	else:
		return
	var u := _make_unit(key, cells[0], d["hp"], d["hp"], d["dmg"], 0, node, false)
	u["boss"] = true
	u["cells"] = cells
	u["name"] = d["name"]
	u["spit_range"] = d["spit_range"]
	u["spit_dmg"] = d["spit_dmg"]
	u["shot_color"] = d["shot_color"]
	if node is Sprite2D:
		node.position = _unit_pos(u).floor()
		u["base_pos"] = node.position


func _make_unit(kind: String, cell: Vector2i, hp: int, max_hp: int, dmg: int, move: int, node: Node2D, is_player: bool) -> Dictionary:
	var u := {"kind": kind, "cell": cell, "cells": [cell], "hp": hp, "max_hp": max_hp, "dmg": dmg,
		"move": move, "node": node, "is_player": is_player, "alive": true, "boss": false}
	if node is Sprite2D:
		node.position = _cell_pos(cell)
		node.z_index = 5
		add_child(node)
	units.append(u)
	return u


func _cell_pos(cell: Vector2i) -> Vector2:
	return tiles.map_to_local(cell)


## Pixel position used for effects (centre of the footprint for the boss).
func _unit_pos(u: Dictionary) -> Vector2:
	if u["boss"]:
		var sum := Vector2.ZERO
		for c in u["cells"]:
			sum += _cell_pos(c)
		return sum / float(u["cells"].size())
	return (u["node"] as Node2D).position


func _unit_at(cell: Vector2i) -> Dictionary:
	for u in units:
		if u["alive"] and (u["cells"] as Array).has(cell):
			return u
	return {}


func _enemies() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u in units:
		if u["alive"] and not u["is_player"]:
			out.append(u)
	return out


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Distance from a cell to the nearest cell of a unit (handles the boss footprint).
func _dist(from: Vector2i, u: Dictionary) -> int:
	var best := 999
	for c in u["cells"]:
		best = mini(best, _manhattan(from, c))
	return best


# ---------------------------------------------------------------- UI (fight.png layout)
func _build_ui() -> void:
	_portrait = TextureRect.new()
	_portrait.position = Art.HUD_PORTRAIT
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait)

	_gauge = TextureProgressBar.new()
	_gauge.texture_progress = Art.tex(Art.SHEET_UI2, Art.UI_GAUGE)
	_gauge.texture_under = Art.tex(Art.SHEET_UI2, Art.UI_GAUGE)
	_gauge.tint_under = Color(0.25, 0.1, 0.08)
	_gauge.fill_mode = TextureProgressBar.FILL_BOTTOM_TO_TOP
	_gauge.position = Art.HUD_GAUGE
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_gauge)

	_stats_label = Art.label("", 8)
	_stats_label.position = Vector2(6, 196)
	add_child(_stats_label)

	var defs := [
		[Mode.MOVE, Art.UI_BOOT, Art.UI_BOOT_HI, Art.HUD_BOOT, "Judėti"],
		[Mode.RANGED, Art.UI_BOW, Art.UI_BOW_HI, Art.HUD_BOW, "Nuotolinė ataka"],
		[Mode.MELEE, Art.UI_SWORD, Art.UI_SWORD_HI, Art.HUD_SWORD, "Artima ataka"],
	]
	for d in defs:
		var b := TextureButton.new()
		b.texture_normal = Art.tex(Art.SHEET_UI2, d[1])
		b.texture_pressed = Art.tex(Art.SHEET_UI2, d[2])
		b.texture_hover = Art.tex(Art.SHEET_UI2, d[2])
		b.toggle_mode = true
		b.tooltip_text = d[4]
		b.position = d[3]
		b.pressed.connect(_set_mode.bind(d[0]))
		add_child(b)
		_action_buttons[d[0]] = b

	var orb := TextureButton.new()
	orb.texture_normal = Art.tex(Art.SHEET_ORB, Art.ORB_BIG)
	orb.position = Art.HUD_ORB
	orb.tooltip_text = "Spin ataka (visi gretimi)"
	orb.pressed.connect(_do_special)
	add_child(orb)
	_action_buttons[Mode.SPECIAL] = orb

	_log = Art.label("", 9)
	_log.position = Vector2(64, 256)
	_log.size = Vector2(352, 14)
	add_child(_log)

	if GameState.pending_is_boss:
		var boss_name := "BOSAS"
		for u in _enemies():
			if u["boss"]:
				boss_name = u["name"]
		var name_l := Art.label(boss_name, 9, Color("d94a4a"))
		name_l.position = Vector2(132 - 6 - name_l.get_minimum_size().x, 18)
		add_child(name_l)
		var back := ColorRect.new()
		back.color = Color("3a1210")
		back.position = Vector2(132, 21)
		back.size = Vector2(220, 5)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(back)
		_boss_bar_fill = ColorRect.new()
		_boss_bar_fill.color = Color("d94a4a")
		_boss_bar_fill.position = back.position
		_boss_bar_fill.size = back.size
		_boss_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_boss_bar_fill)

	_vignette = ColorRect.new()
	_vignette.color = Color(0.8, 0.05, 0.05, 0.0)
	_vignette.size = Vector2(480, 272)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.z_index = 50
	add_child(_vignette)


func _set_mode(m: Mode) -> void:
	mode = m
	_refresh()


func _refresh() -> void:
	for m in _action_buttons:
		if m != Mode.SPECIAL:
			(_action_buttons[m] as TextureButton).set_pressed_no_signal(m == mode)
	var orb: TextureButton = _action_buttons[Mode.SPECIAL]
	orb.modulate = Color(1, 1, 1) if special_cd == 0 else Color(0.35, 0.35, 0.35)
	_gauge.max_value = player["max_hp"]
	_gauge.value = player["hp"]
	_portrait.texture = Art.emotion_for(player["hp"], player["max_hp"], not GameState.debuffs.is_empty())
	_portrait.tooltip_text = "Buff: %s\nDebuff: %s" % [
		", ".join(PackedStringArray(GameState.buffs)) if not GameState.buffs.is_empty() else "-",
		", ".join(PackedStringArray(GameState.debuffs)) if not GameState.debuffs.is_empty() else "-"]
	_stats_label.text = "HP %d/%d\nJudėj. %d\nŽala %d\nSpin: %s" % [
		player["hp"], player["max_hp"], _move_range(), GameState.melee_damage,
		"paruošta" if special_cd == 0 else "%d ėj." % special_cd]
	var ratio := float(player["hp"]) / float(player["max_hp"])
	_vignette.color.a = 0.0 if ratio > 0.3 else 0.12
	_overlay.queue_redraw()


func _log_msg(t: String) -> void:
	_log.text = t


# ---------------------------------------------------------------- targeting
func _reachable() -> Dictionary:
	var dist := {player["cell"]: 0}
	var frontier: Array[Vector2i] = [player["cell"]]
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_front()
		if dist[c] >= _move_range():
			continue
		for n in [c + Vector2i.UP, c + Vector2i.DOWN, c + Vector2i.LEFT, c + Vector2i.RIGHT]:
			if _walkable(n) and not dist.has(n) and _unit_at(n).is_empty():
				dist[n] = dist[c] + 1
				frontier.append(n)
	dist.erase(player["cell"])
	return dist


func _targets_for(m: Mode) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for e in _enemies():
		var d := _dist(player["cell"], e)
		var ok := (m == Mode.MELEE and d == 1) or (m == Mode.RANGED and d >= 2 and d <= GameState.ranged_range)
		if ok:
			for c in e["cells"]:
				out.append(c)
	return out


func _move_path(to: Vector2i) -> Array[Vector2i]:
	var blocked: Array[Vector2i] = []
	for u in units:
		if u["alive"] and not u["is_player"]:
			for c in u["cells"]:
				if not astar.is_point_solid(c):
					astar.set_point_solid(c, true)
					blocked.append(c)
	var p := astar.get_id_path(player["cell"], to)
	for c in blocked:
		astar.set_point_solid(c, false)
	return p


func _draw_overlay() -> void:
	var half := Vector2(8, 8)
	for u in units:
		if u["alive"] and not u["boss"]:
			var p := (u["node"] as Node2D).position.round() + Vector2(-7, 8)
			_overlay.draw_rect(Rect2(p, Vector2(14, 2)), Color("1a0a06"))
			var w := roundf(14.0 * float(u["hp"]) / float(u["max_hp"]))
			_overlay.draw_rect(Rect2(p, Vector2(w, 2)), Color("3fb04a") if u["is_player"] else Color("d94a4a"))
	for c in _boss_pulse_cells:
		_overlay.draw_rect(Rect2(_cell_pos(c) - half, Vector2(16, 16)), Color(1, 0.3, 0.1, 0.35))
	if _input_locked:
		return
	match mode:
		Mode.MOVE:
			var r := _reachable()
			for c in r:
				_overlay.draw_rect(Rect2(_cell_pos(c) - half + Vector2(1, 1), Vector2(14, 14)), Color(1, 1, 1, 0.12))
			if r.has(_hover_cell):
				var p := _move_path(_hover_cell)
				for i in range(1, p.size()):
					var a := _cell_pos(p[i - 1])
					var b := _cell_pos(p[i])
					for s in 4:
						_overlay.draw_rect(Rect2(a.lerp(b, float(s) / 4.0) - Vector2(1, 1), Vector2(2, 2)), Color("e8dcd0"))
				_overlay.draw_texture(Art.ui(Art.CURSOR_A), _cell_pos(_hover_cell) - half)
		Mode.MELEE, Mode.RANGED:
			for c in _targets_for(mode):
				_overlay.draw_rect(Rect2(_cell_pos(c) - half, Vector2(16, 16)), Color(1, 0.1, 0.1, 0.35))


# ---------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hc := tiles.local_to_map(tiles.to_local(get_global_mouse_position()))
		if hc != _hover_cell:
			_hover_cell = hc
			_overlay.queue_redraw()
	if _input_locked:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := tiles.local_to_map(tiles.to_local(get_global_mouse_position()))
		if not DesignedMap.PLAY_RECT.has_point(cell):
			return
		var target := _unit_at(cell)
		match mode:
			Mode.MOVE:
				if _reachable().has(cell):
					_do_move(cell)
				elif not target.is_empty() and not target["is_player"]:
					# Clicking an enemy in move mode picks the fitting attack.
					var d := _dist(player["cell"], target)
					if d == 1:
						_do_attack(target, GameState.melee_damage, "artima")
					elif d <= GameState.ranged_range:
						_do_attack(target, GameState.ranged_damage, "nuotolinė")
			Mode.MELEE:
				if _targets_for(Mode.MELEE).has(cell):
					_do_attack(target, GameState.melee_damage, "artima")
			Mode.RANGED:
				if _targets_for(Mode.RANGED).has(cell):
					_do_attack(target, GameState.ranged_damage, "nuotolinė")


# ---------------------------------------------------------------- player actions
func _do_move(cell: Vector2i) -> void:
	_input_locked = true
	var p := _move_path(cell)
	p.pop_front()
	var node: Sprite2D = player["node"]
	for c in p:
		if c.x != player["cell"].x:
			node.flip_h = c.x < player["cell"].x
		player["cell"] = c
		player["cells"] = [c]
		var tw := create_tween()
		tw.tween_property(node, "position", _cell_pos(c), 0.1)
		await tw.finished
	_end_player_turn()


func _do_attack(target: Dictionary, dmg: int, kind: String) -> void:
	_input_locked = true
	var node: Sprite2D = player["node"]
	var start := node.position
	var aim := _nearest_cell_pos(player["cell"], target)
	var tw := create_tween()
	if kind == "artima":
		tw.tween_property(node, "position", start.lerp(aim, 0.5), 0.08)
		tw.tween_property(node, "position", start, 0.08)
	else:
		var shot := _projectile(Color("5ac8d8"), start)
		tw.tween_property(shot, "position", aim - Vector2(2, 2), 0.15)
		tw.tween_callback(shot.queue_free)
	await tw.finished
	_hit(target, dmg)
	_log_msg("Plep: %s ataka, %d žalos." % [kind, dmg])
	_end_player_turn()


func _projectile(color: Color, from: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.size = Vector2(4, 4)
	r.position = from - Vector2(2, 2)
	r.z_index = 6
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _nearest_cell_pos(from: Vector2i, u: Dictionary) -> Vector2:
	var best: Vector2i = u["cells"][0]
	for c in u["cells"]:
		if _manhattan(from, c) < _manhattan(from, best):
			best = c
	return _cell_pos(best)


func _do_special() -> void:
	if _input_locked or special_cd > 0:
		return
	_input_locked = true
	var node: Sprite2D = player["node"]
	node.texture = Art.tex(Art.SHEET_PC, Art.PLEP_SPIN_FLAT)
	var tw := create_tween()
	tw.tween_property(node, "rotation", TAU, 0.35)
	await tw.finished
	node.rotation = 0
	var hits := 0
	for e in _enemies():
		if _dist(player["cell"], e) == 1:
			_hit(e, GameState.special_damage)
			hits += 1
	special_cd = SPECIAL_COOLDOWN
	_log_msg("Spin ataka! Pataikyta: %d." % hits)
	_end_player_turn()


func _hit(u: Dictionary, dmg: int) -> void:
	u["hp"] = maxi(0, u["hp"] - dmg)
	if u["boss"] and _boss_bar_fill:
		_boss_bar_fill.size.x = roundf(220.0 * float(u["hp"]) / float(u["max_hp"]))
	_float_text(_unit_pos(u), "-%d" % dmg, Color("ff5a4a"))
	var n: Node2D = u["node"]
	n.modulate = Color(3, 3, 3)
	var tw := create_tween()
	tw.tween_property(n, "modulate", Color.WHITE, 0.2)
	if u["hp"] <= 0:
		u["alive"] = false
		if u["boss"]:
			for m in units:   # the tentacles let go of their viruses when the boss falls
				if m["alive"] and m.get("minion", false):
					_hit(m, 999)
		var t2 := create_tween()
		t2.tween_property(n, "modulate:a", 0.0, 0.4)
		if not u["boss"]:
			t2.tween_callback(n.queue_free)


func _float_text(pos: Vector2, text: String, color: Color) -> void:
	var l := Art.label(text, 10, color)
	l.position = pos + Vector2(-6, -20)
	l.z_index = 40
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y - 12, 0.6)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


func _end_player_turn() -> void:
	if _dizzy_turns > 0:
		_dizzy_turns -= 1
	_refresh()
	if _enemies().is_empty():
		await get_tree().create_timer(0.4).timeout
		_win()
		return
	await _enemy_phase()
	if not player["alive"]:
		await get_tree().create_timer(0.4).timeout
		_lose()
		return
	turn += 1
	if special_cd > 0:
		special_cd -= 1
	_input_locked = false
	mode = Mode.MOVE
	_refresh()


# ---------------------------------------------------------------- enemy AI
func _enemy_phase() -> void:
	await get_tree().create_timer(0.2).timeout
	for e in _enemies():
		if not player["alive"]:
			return
		if e["boss"]:
			await _boss_act(e)
		else:
			await _basic_act(e)


## Enemy state machine (doc fig. 15): wait -> move or attack. One action per turn.
func _basic_act(e: Dictionary) -> void:
	if _dist(player["cell"], e) == 1:
		await _enemy_attack(e, e["dmg"])
		return
	await _enemy_move_toward(e, player["cell"], e["move"])


## Boss turn, shared by all bosses (the Heart's pattern):
##  1. a big attack telegraphed last turn lands now (orange cells),
##  2. every 3rd turn a new big attack is telegraphed,
##  3. otherwise melee if Plep is adjacent, a ranged shot if he is in range.
## Heart: blood pulse within 2 cells of her body.
## Alcohol: spill on a 3x3 patch around Plep; a hit also makes him dizzy (-1 move, 2 turns).
##   The arena is a disco: lights cycle (see _process).
## Brain: thought wave on a ring 2-3 cells away (stand next to it or far away). A tentacle
##   brings a virus every few turns. Below 60% HP the good half resists and blocks every
##   other turn (design doc: the good half tries to stop the fight).
func _boss_act(e: Dictionary) -> void:
	var kind: String = e["kind"]
	if _boss_charging:
		_boss_charging = false
		var cells := _boss_pulse_cells.duplicate()
		_boss_pulse_cells.clear()
		_shake(4.0)
		_log_msg({"heart": "Heart: KRAUJO PULSAS!", "alcohol": "Alcohol: IŠSILIEJIMAS!",
			"brain": "Smegenys: MINČIŲ BANGA!"}.get(kind, "!"))
		if cells.has(player["cell"]):
			_player_damaged(int(e["dmg"]) + 2)
			if kind == "alcohol" and player["alive"]:
				_dizzy_turns = 2
				_float_text((player["node"] as Node2D).position + Vector2(0, -10), "apsvaigai", Color("c8963c"))
		_overlay.queue_redraw()
		await get_tree().create_timer(0.35).timeout
		return
	if kind == "brain":
		if float(e["hp"]) <= float(e["max_hp"]) * 0.6:
			if not _good_half_spoke:
				_good_half_spoke = true
				_log_msg("Gerasis balsas: Plep, aš ją sulaikysiu! Nesustok!")
				await get_tree().create_timer(0.9).timeout
			if turn % 2 == 0:
				_log_msg("Geroji pusė sulaiko blogąją - ji nepuola.")
				await get_tree().create_timer(0.4).timeout
				return
		if turn % 4 == 2 and _minion_count() < 2:
			await _summon_minion(e)
			return
	if turn % 3 == 0:
		_boss_charging = true
		_boss_pulse_cells = _telegraph_cells(e)
		_log_msg({"heart": "Heart kaupia jėgą... pasitrauk!",
			"alcohol": "Alcohol svyruoja... butelis tuoj išsilies!",
			"brain": "Smegenys telkia mintis... stok šalia arba toli!"}.get(kind, "..."))
		_overlay.queue_redraw()
		await get_tree().create_timer(0.35).timeout
		return
	var d := _dist(player["cell"], e)
	if d == 1:
		await _enemy_attack(e, e["dmg"])
	elif d <= int(e["spit_range"]):
		var shot := _projectile(Color(String(e["shot_color"])), _nearest_cell_pos(player["cell"], e))
		var tw := create_tween()
		tw.tween_property(shot, "position", (player["node"] as Node2D).position - Vector2(2, 2), 0.2)
		tw.tween_callback(shot.queue_free)
		await tw.finished
		_log_msg({"heart": "Heart spjauna kraują.", "alcohol": "Alcohol šauna kamštį.",
			"brain": "Smegenys smogia mintimi."}.get(kind, ""))
		_player_damaged(int(e["spit_dmg"]))
	else:
		_log_msg({"heart": "Heart plaka...", "alcohol": "Alcohol šoka...",
			"brain": "Smegenys stebi tave..."}.get(kind, "..."))
		await get_tree().create_timer(0.2).timeout


func _telegraph_cells(e: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen := {}
	match String(e["kind"]):
		"alcohol":
			var pc: Vector2i = player["cell"]
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var c := pc + Vector2i(dx, dy)
					if _walkable(c):
						out.append(c)
		"brain":
			for fc in e["cells"]:
				for dy in range(-3, 4):
					for dx in range(-3, 4):
						var c: Vector2i = fc + Vector2i(dx, dy)
						if seen.has(c) or not _walkable(c):
							continue
						var dd := _dist(c, e)
						if dd >= 2 and dd <= 3:
							seen[c] = true
							out.append(c)
		_:
			for fc in e["cells"]:
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						var c: Vector2i = fc + Vector2i(dx, dy)
						if absi(dx) + absi(dy) <= 2 and _walkable(c) and not seen.has(c):
							seen[c] = true
							out.append(c)
	return out


func _minion_count() -> int:
	var n := 0
	for u in units:
		if u["alive"] and u.get("minion", false):
			n += 1
	return n


func _summon_minion(e: Dictionary) -> void:
	var r_cells: Array = e["cells"]
	var below: Vector2i = r_cells[r_cells.size() - 1] + Vector2i(0, 1)
	var s := Sprite2D.new()
	s.texture = Art.chars(Art.VIRUS)
	var u := _make_unit("virus", _free_cell_near(below), 6, 6, 2, 2, s, false)
	u["minion"] = true
	s.modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(s, "modulate:a", 1.0, 0.3)
	_log_msg("Čiuptuvas atneša virusą!")
	await tw.finished


func _enemy_attack(e: Dictionary, dmg: int) -> void:
	if not e["boss"]:
		var n: Sprite2D = e["node"]
		var start := n.position
		var tw := create_tween()
		tw.tween_property(n, "position", start.lerp((player["node"] as Node2D).position, 0.4), 0.08)
		tw.tween_property(n, "position", start, 0.08)
		await tw.finished
	else:
		_shake(2.0)
		await get_tree().create_timer(0.1).timeout
	_player_damaged(dmg)


func _player_damaged(dmg: int) -> void:
	var dealt := GameState.damage_player(dmg)
	player["hp"] = GameState.hp
	_hurt_t = 0.4   # play the hurt animation from tileset_1_pc row 2
	_shake(2.0)
	_float_text((player["node"] as Node2D).position, "-%d" % dealt, Color("ffd0a0"))
	if GameState.hp <= 0:
		player["alive"] = false
	_refresh()


func _enemy_move_toward(e: Dictionary, goal: Vector2i, steps: int) -> void:
	var blocked: Array[Vector2i] = []
	for u in units:
		if u["alive"] and not is_same(u, e):
			for c in u["cells"]:
				if not astar.is_point_solid(c):
					astar.set_point_solid(c, true)
					blocked.append(c)
	var best: Array[Vector2i] = []
	for n in [goal + Vector2i.UP, goal + Vector2i.DOWN, goal + Vector2i.LEFT, goal + Vector2i.RIGHT]:
		if _walkable(n) and not astar.is_point_solid(n):
			var p := astar.get_id_path(e["cell"], n)
			if not p.is_empty() and (best.is_empty() or p.size() < best.size()):
				best = p
	for c in blocked:
		astar.set_point_solid(c, false)
	if best.size() < 2:
		return
	var node: Sprite2D = e["node"]
	for i in range(1, mini(best.size(), steps + 1)):
		e["cell"] = best[i]
		e["cells"] = [best[i]]
		var tw := create_tween()
		tw.tween_property(node, "position", _cell_pos(best[i]), 0.1)
		await tw.finished


func _shake(amount: float) -> void:
	var tw := create_tween()
	for i in 6:
		tw.tween_property(self, "position", Vector2(randf_range(-amount, amount), randf_range(-amount, amount)), 0.03)
	tw.tween_property(self, "position", Vector2.ZERO, 0.03)


# ---------------------------------------------------------------- end of fight
func _win() -> void:
	_input_locked = true
	var coins := 0
	var progress := 0
	var extra := ""
	if GameState.pending_is_boss:
		progress = 3
		match GameState.pending_enemies[0]:
			"heart":
				coins = 10
				GameState.flags["heart_defeated"] = true
				extra = "\n\nHeart: \"Tu stipresnis, nei atrodai... Lydėsiu tave.\""
			"alcohol":
				coins = 15
				GameState.flags["liver_done"] = true
				extra = "\n\nAlcohol subyra į šukes. Muzika nutyla."
			"brain":
				coins = 0
				GameState.flags["brain_defeated"] = true
				GameState.flags["final_gate_open"] = true   # the last evolution opens (design doc)
				extra = "\n\nGerasis balsas: \"Ačiū... Grįžk prie embriono.\""
	else:
		for _k in GameState.pending_enemies:
			coins += 2 + randi() % 3
			progress += 1
	if GameState.current_encounter_id != "":
		GameState.defeated_overworld_ids.append(GameState.current_encounter_id)
	GameState.add_rewards(coins, progress)
	_show_results("PERGALĖ", "Valiuta +%d\nEvoliucijos progresas +%d%s" % [coins, progress, extra], GameState.return_scene)


func _lose() -> void:
	_input_locked = true
	_portrait.texture = Art.tex(Art.SHEET_EMOTION, Art.EMO_DEAD)
	var debuff := GameState.on_player_death()
	GameState.last_rewards = {"died": true}
	GameState.return_position = Vector2i(-1, -1)
	# The exact embryo damage is deliberately NOT shown (design doc 2.2).
	_show_results("ŽUVAI", "Prisikelsi bazėje prie embriono.\nGautas silpninimas: %s\nDaiktai išsaugoti." % debuff, "res://scenes/base.tscn")


func _show_results(title: String, body: String, next_scene: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.03, 0.02, 0.85)
	dim.size = Vector2(480, 272)
	layer.add_child(dim)
	layer.add_child(Art.frame(Vector2(304, 176), Vector2(88, 44), true))
	var t := Art.big_label(title, Color("d94a4a"))
	t.position = Vector2(92, 60)
	t.size = Vector2(296, 30)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(t)
	var b := Art.label(body, 10)
	b.position = Vector2(112, 100)
	b.size = Vector2(256, 80)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.add_child(b)
	var btn := Button.new()
	btn.text = "Tęsti"
	btn.position = Vector2(200, 186)
	btn.size = Vector2(80, 20)
	btn.pressed.connect(func() -> void: GameState.goto(next_scene))
	layer.add_child(btn)


func _process(delta: float) -> void:
	_anim_t += delta * 5.0
	if player.get("alive", false) and not _input_locked or _hurt_t > 0.0:
		var node: Sprite2D = player["node"]
		if _hurt_t > 0.0:
			_hurt_t -= delta
			var f := clampi(int((0.4 - _hurt_t) / 0.1), 0, 3)
			node.texture = Art.tex(Art.SHEET_PC, Art.PLEP_HURT[f])
		else:
			node.texture = Art.tex(Art.SHEET_PC, Art.PLEP_IDLE[int(_anim_t) % 4])
	if _disco:
		_clip.modulate = Color.from_hsv(fmod(_anim_t * 0.03, 1.0), 0.3, 1.0)
	for u in units:
		if u["boss"] and u["alive"] and u.has("base_pos"):
			(u["node"] as Node2D).position.y = u["base_pos"].y + roundf(sin(_anim_t * 0.8))
	_overlay.queue_redraw()
	if _vignette.color.a > 0.0:
		_vignette.color.a = 0.08 + 0.06 * absf(sin(_anim_t * 0.6))
