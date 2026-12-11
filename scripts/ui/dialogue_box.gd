class_name DialogueBox
extends CanvasLayer
## Dialogue screen built from the "dialogue" group of assets/map.tscn (dialogue.png mockup):
## painted frames, a big portrait in the top box, one line of Grynyl text in the bottom box.
## Usage:  await DialogueBox.play(self, [{"who": "?", "text": "...", "portrait": AtlasTexture}, ...])
## "?" is Brain's unknown voice: no portrait until the reveal.
## Long lines are split into one-line pages (the font is only crisp at Art.FONT_SIZE).

signal finished

const TEXT_RECT := Rect2(32, 205, 416, 32)        # RichTextLabel rect from map.tscn
const PORTRAIT_BOX := Rect2(28, 24, 424, 168)     # inside the top frame
const PORTRAIT_FULL_POS := Vector2(144, 16)       # where map.tscn paints the 192x192 portrait

var _pages: Array = []          # [{who, text, portrait}]
var _index := 0
var _portrait: Sprite2D
var _name_label: Label
var _text_label: Label
var _typing := false
var _tween: Tween


static func play(parent: Node, lines: Array) -> void:
	var box := DialogueBox.new()
	parent.add_child(box)
	box.start(lines)
	await box.finished


func _ready() -> void:
	layer = 20
	# Same stacking as map.tscn: background, portrait, text-box fill (bg_edit), border.
	DesignedMap.take_layers("dialogue", ["background"], self)
	_portrait = Sprite2D.new()
	_portrait.centered = false
	add_child(_portrait)
	DesignedMap.take_layers("dialogue", ["bg_edit", "border"], self)

	_name_label = Art.label("", 9, Color("d94a4a"))
	_name_label.position = Vector2(30, 24)
	add_child(_name_label)

	_text_label = Art.big_label("")
	_text_label.position = TEXT_RECT.position
	_text_label.size = TEXT_RECT.size
	_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text_label.clip_text = true
	add_child(_text_label)

	var catcher := Control.new()
	catcher.size = Vector2(480, 272)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(_on_input)
	add_child(catcher)


func start(lines: Array) -> void:
	_pages.clear()
	for line in lines:
		for chunk in _split_balanced(Art.clean(String(line.get("text", ""))), TEXT_RECT.size.x):
			_pages.append({"who": line.get("who", ""), "text": chunk, "portrait": line.get("portrait", null),
				"tint": line.get("tint", Color.WHITE)})
	_index = 0
	_show_page()


func _width(t: String) -> float:
	return Art.font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, Art.FONT_SIZE).x


## Greedy word wrap with a width limit.
func _wrap(words: PackedStringArray, limit: float) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for word in words:
		var trial := word if cur == "" else cur + " " + word
		if _width(trial) <= limit or cur == "":
			cur = trial
		else:
			out.append(cur)
			cur = word
	if cur != "":
		out.append(cur)
	return out


## One line per page. Keeps the page count of a plain wrap but evens out the line
## lengths, so a sentence never ends with a lone word on its own page.
func _split_balanced(text: String, width: float) -> PackedStringArray:
	var words := text.split(" ", false)
	if words.is_empty():
		return PackedStringArray([""])
	var plain := _wrap(words, width)
	var n := plain.size()
	if n <= 1:
		return plain
	var limit := ceilf(_width(text) / n)
	while limit < width:
		var trial := _wrap(words, limit)
		if trial.size() <= n:
			return trial
		limit += 8.0
	return plain


func _show_page() -> void:
	var page: Dictionary = _pages[_index]
	var who: String = page["who"]
	_name_label.text = "" if who == "?" else who
	_set_portrait(null if who == "?" else page["portrait"])
	_portrait.material = null if page["tint"] == Color.WHITE else Art.recolor(page["tint"])
	_text_label.text = page["text"]
	_text_label.visible_ratio = 0.0
	_typing = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_text_label, "visible_ratio", 1.0, 0.03 * _text_label.text.length())
	_tween.finished.connect(func() -> void: _typing = false)


## Integer-scaled portrait centred in the top box (192x192 art uses the painted position).
func _set_portrait(tex: Texture2D) -> void:
	_portrait.texture = tex
	if tex == null:
		return
	var sz := tex.get_size()
	if sz.x >= 192.0:
		_portrait.scale = Vector2.ONE
		_portrait.position = PORTRAIT_FULL_POS
		return
	var k := maxi(1, int(floor(minf(PORTRAIT_BOX.size.x / sz.x, PORTRAIT_BOX.size.y / sz.y))))
	_portrait.scale = Vector2(k, k)
	_portrait.position = (PORTRAIT_BOX.get_center() - sz * k / 2.0).floor()


func _on_input(event: InputEvent) -> void:
	# Advance on release: freeing this box during the press left Godot routing the rest of
	# the click to a deleted control, and the next click in the world was lost.
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _typing:
			_tween.kill()
			_text_label.visible_ratio = 1.0
			_typing = false
			return
		_index += 1
		if _index >= _pages.size():
			finished.emit()
			queue_free()
		else:
			_show_page()
