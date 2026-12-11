class_name Art
extends RefCounted
## Central map of sprite-sheet regions (pixel rects measured from assets/spritesheet/*).
## Change a rect here and every scene picks it up.

const SHEET_CHARS := "res://assets/spritesheet/NPC-PC.png"
const SHEET_UI := "res://assets/spritesheet/UI.png"
const SHEET_TILES := "res://assets/spritesheet/tiles.png"

const TILE := 16

# --- Characters (NPC-PC.png) ---
const PLEP_FRAMES := [Rect2(0, 0, 16, 16), Rect2(16, 0, 16, 16), Rect2(32, 0, 16, 16)]
const PLEP_SPIN := Rect2(52, 0, 40, 16)
const VIRUS := Rect2(96, 0, 16, 17)
const HEART := Rect2(0, 16, 64, 80)
const ALCOHOL := Rect2(68, 33, 56, 64)
const BRAIN := Rect2(130, 32, 62, 65)

# --- UI (UI.png) ---
const FRAME := Rect2(0, 0, 48, 48)          # bone frame, 9-slice with 16px margins
const ICON_SWORD := Rect2(0, 48, 16, 16)
const ICON_BOW := Rect2(16, 48, 16, 16)
const ICON_BOOT := Rect2(32, 48, 16, 16)
const ICON_SWORD_HI := Rect2(48, 48, 16, 16)
const ICON_BOW_HI := Rect2(64, 48, 16, 16)
const ICON_BOOT_HI := Rect2(80, 48, 16, 16)
const CURSOR_A := Rect2(96, 48, 16, 16)
const CURSOR_B := Rect2(112, 48, 16, 16)
const CURSOR_C := Rect2(128, 48, 16, 16)
const ICON_MENU := Rect2(0, 64, 16, 16)
const PORTRAIT_NEUTRAL := Rect2(10, 94, 44, 36)
const PORTRAIT_ANGRY := Rect2(74, 94, 44, 36)
const PORTRAIT_HURT := Rect2(10, 158, 44, 36)
const PORTRAIT_TIRED := Rect2(74, 160, 44, 34)
const ORB := Rect2(138, 91, 44, 43)
const GAUGE := Rect2(199, 87, 34, 98)
const CIGARETTE := Rect2(250, 0, 172, 193)

# --- Resprite export sheets (assets/images/*, from the itb drop) ---
const SHEET_PC := "res://assets/images/tileset_1_pc.png"
const SHEET_UI2 := "res://assets/images/tileset_4_ui.png"
const SHEET_EMOTION := "res://assets/images/tileset_5_emotion_status.png"
const SHEET_PORTRAITS := "res://assets/images/tileset_3_portraits.png"
const SHEET_ORB := "res://assets/images/tileset_8_special_abillities Tileset.png"
const FONT_PATH := "res://assets/fonts/grynyl-merged.ttf"
const FONT_SIZE := 37   # 3 font units = 1 px, so 37 is exactly 1:1 on the 480x272 screen

const PLEP_IDLE := [Rect2(0, 0, 16, 16), Rect2(16, 0, 16, 16), Rect2(32, 0, 16, 16), Rect2(48, 0, 16, 16)]
const PLEP_HURT := [Rect2(0, 16, 16, 16), Rect2(16, 16, 16, 16), Rect2(32, 16, 16, 16), Rect2(48, 16, 16, 16)]
const PLEP_SPIN_FLAT := Rect2(0, 48, 48, 16)
const EMO_NEUTRAL := Rect2(0, 0, 64, 64)
const EMO_TIRED := Rect2(64, 0, 64, 64)
const EMO_HURT := Rect2(128, 0, 64, 64)
const EMO_DEAD := Rect2(192, 0, 64, 64)
const UI_SWORD := Rect2(0, 0, 16, 16)
const UI_BOW := Rect2(16, 0, 16, 16)
const UI_BOOT := Rect2(32, 0, 16, 16)
const UI_SWORD_HI := Rect2(48, 0, 16, 16)
const UI_BOW_HI := Rect2(64, 0, 16, 16)
const UI_BOOT_HI := Rect2(80, 0, 16, 16)
const UI_MENU := Rect2(0, 16, 16, 16)
const UI_GAUGE := Rect2(0, 80, 48, 112)
const ORB_BIG := Rect2(0, 0, 64, 64)
const CIGARETTE_BIG := Rect2(0, 0, 192, 192)

# HUD anchor points (pixels), measured from the icons layers in assets/map.tscn
const HUD_PORTRAIT := Vector2(16, 32)
const HUD_GAUGE := Vector2(32, 80)
const HUD_MENU := Vector2(448, 16)
const HUD_BOOT := Vector2(416, 96)
const HUD_BOW := Vector2(416, 128)
const HUD_SWORD := Vector2(416, 160)
const HUD_ORB := Vector2(400, 176)

# --- Tiles (tiles.png), atlas coords in 16px cells ---
const T_FLOOR := Vector2i(5, 1)
const T_FLOOR_ALT := Vector2i(6, 1)
const T_FLOOR_EDGE := Vector2i(5, 3)     # floor with dark lip at the bottom
const T_PIT := Vector2i(6, 6)
const T_PIT_ALT := Vector2i(5, 6)

static var _cache := {}


static func tex(sheet: String, region: Rect2) -> AtlasTexture:
	var key := sheet + str(region)
	if _cache.has(key):
		return _cache[key]
	var t := AtlasTexture.new()
	t.atlas = load(sheet)
	t.region = region
	_cache[key] = t
	return t


static func chars(region: Rect2) -> AtlasTexture:
	return tex(SHEET_CHARS, region)


static func ui(region: Rect2) -> AtlasTexture:
	return tex(SHEET_UI, region)


const SHEET_BORDER := "res://assets/images/tileset_0_border.png"
# Pieces of tileset_0_border, as the painted border layers in map.tscn use them.
const B_TL := Vector2i(2, 0)
const B_TR := Vector2i(3, 0)
const B_BL := Vector2i(1, 2)
const B_BR := Vector2i(3, 2)
const B_H := Vector2i(2, 3)
const B_V := Vector2i(0, 1)
static var _border_set: TileSet


## Bone frame made of the same border tiles as the painted screens.
## size/pos are in pixels and are rounded to whole 16px cells; the bone line runs through
## the middle of the outer cells, like in map.tscn. With fill = true the inside is dark.
static func frame(size: Vector2, pos := Vector2.ZERO, fill := false) -> Node2D:
	if _border_set == null:
		_border_set = TileSet.new()
		_border_set.tile_size = Vector2i(TILE, TILE)
		var src := TileSetAtlasSource.new()
		src.texture = load(SHEET_BORDER)
		src.texture_region_size = Vector2i(TILE, TILE)
		_border_set.add_source(src, 0)
		for c in [B_TL, B_TR, B_BL, B_BR, B_H, B_V]:
			src.create_tile(c)
	var root := Node2D.new()
	root.position = pos.round()
	var w := maxi(2, roundi(size.x / TILE))
	var h := maxi(2, roundi(size.y / TILE))
	if fill:
		var bg := ColorRect.new()
		bg.color = Color("1a0a06")
		bg.position = Vector2(8, 8)
		bg.size = Vector2((w - 1) * TILE, (h - 1) * TILE)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bg)
	var layer := TileMapLayer.new()
	layer.tile_set = _border_set
	for x in range(1, w - 1):
		layer.set_cell(Vector2i(x, 0), 0, B_H)
		layer.set_cell(Vector2i(x, h - 1), 0, B_H)
	for y in range(1, h - 1):
		layer.set_cell(Vector2i(0, y), 0, B_V)
		layer.set_cell(Vector2i(w - 1, y), 0, B_V)
	layer.set_cell(Vector2i(0, 0), 0, B_TL)
	layer.set_cell(Vector2i(w - 1, 0), 0, B_TR)
	layer.set_cell(Vector2i(0, h - 1), 0, B_BL)
	layer.set_cell(Vector2i(w - 1, h - 1), 0, B_BR)
	root.add_child(layer)
	return root


## Grynyl has only ASCII + Lithuanian letters; anything else falls back to a system font
## (taller line, clipped text). Swap common typography for ASCII before showing big text.
static func clean(text: String) -> String:
	return text.replace("—", "-").replace("–", "-").replace("„", "\"").replace("“", "\"") \
		.replace("”", "\"").replace("…", "...").replace("→", "->")


static func make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	var src := TileSetAtlasSource.new()
	src.texture = load(SHEET_TILES)
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)
	for y in 8:            # whole 12x8 world sheet, so autotiled holes can use any piece
		for x in 12:
			src.create_tile(Vector2i(x, y))
	return ts


## 4-neighbour autotile for holes, using the hole block of tiles.png / tileset_7_world
## (cols 0-3, rows 4-7): a 3x3 box, a vertical strip, a horizontal strip and a single.
## The red rim is drawn on the sides whose neighbour is NOT a hole.
static func hole_tile(holes: Dictionary, c: Vector2i) -> Vector2i:
	var n := holes.has(c + Vector2i.UP)
	var s := holes.has(c + Vector2i.DOWN)
	var w := holes.has(c + Vector2i.LEFT)
	var e := holes.has(c + Vector2i.RIGHT)
	var horiz := (1 if w else 0) + (2 if e else 0)   # 0 none, 1 W, 2 E, 3 both
	if not n and not s:
		return [Vector2i(0, 7), Vector2i(3, 7), Vector2i(1, 7), Vector2i(2, 7)][horiz]
	if horiz == 0:
		if n and s:
			return Vector2i(0, 5)
		return Vector2i(0, 4) if s else Vector2i(0, 6)
	var col: int = [0, 3, 1, 2][horiz]          # W only -> right column, E only -> left column
	var row := 5 if (n and s) else (4 if s else 6)
	return Vector2i(col, row)


static var _recolor_cache := {}


## Hue swap that keeps pixel shading (see assets/shaders/recolor.gdshader).
static func recolor(color: Color) -> ShaderMaterial:
	var key := color.to_html()
	if not _recolor_cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/recolor.gdshader")
		m.set_shader_parameter("tint", color)
		_recolor_cache[key] = m
	return _recolor_cache[key]


static var _font: FontFile


## Grynyl pixel font (Lithuanian letters + real digits), crisp only at FONT_SIZE.
static func font() -> FontFile:
	if _font == null:
		_font = load(FONT_PATH)
		_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		_font.hinting = TextServer.HINTING_NONE
		_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return _font


static func big_label(text: String, color := Color("cbc6c1")) -> Label:
	var l := Label.new()
	l.text = clean(text)
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", FONT_SIZE)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Emotion portrait for Plep's current state (tileset_5_emotion_status).
static func emotion_for(hp: int, max_hp: int, has_debuffs: bool) -> AtlasTexture:
	if hp <= 0:
		return tex(SHEET_EMOTION, EMO_DEAD)
	if float(hp) / float(max_hp) <= 0.3:
		return tex(SHEET_EMOTION, EMO_HURT)
	if has_debuffs:
		return tex(SHEET_EMOTION, EMO_TIRED)
	return tex(SHEET_EMOTION, EMO_NEUTRAL)


static func label(text: String, size := 10, color := Color("e8dcd0")) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
