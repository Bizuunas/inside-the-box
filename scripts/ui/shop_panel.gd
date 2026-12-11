class_name ShopPanel
extends CanvasLayer
## Lung town shop (design doc 2.2): item list with icons, prices and buy buttons; shows the
## currency; buying fails when there is not enough. Items come from GameState.SHOP_ITEMS.

signal closed

const HEAL_ICON := Rect2(139, 15, 13, 7)    # the red bandage from Plep's "hurt" portrait

var _rows: Array = []        # [{item, button}]
var _money: Label
var _msg: Label


static func icon_for(kind: String) -> Texture2D:
	match kind:
		"sword":
			return Art.tex(Art.SHEET_UI2, Art.UI_SWORD)
		"bow":
			return Art.tex(Art.SHEET_UI2, Art.UI_BOW)
		"boot":
			return Art.tex(Art.SHEET_UI2, Art.UI_BOOT)
	return Art.tex(Art.SHEET_EMOTION, HEAL_ICON)


func _ready() -> void:
	layer = 15
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.03, 0.02, 0.85)
	dim.size = Vector2(480, 272)
	add_child(dim)
	add_child(Art.frame(Vector2(352, 224), Vector2(64, 24), true))

	var title := Art.big_label("PARDUOTUVĖ")
	title.position = Vector2(64, 34)
	title.size = Vector2(352, 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	_money = Art.label("", 10, Color("e8c060"))
	_money.position = Vector2(88, 70)
	add_child(_money)

	var y := 88.0
	for item in GameState.SHOP_ITEMS:
		var icon := TextureRect.new()
		icon.texture = icon_for(item["icon"])
		icon.position = Vector2(88, y + 2).floor()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
		var name_l := Art.label("%s  (%s)" % [item["name"], item["desc"]], 9)
		name_l.position = Vector2(110, y + 3)
		add_child(name_l)
		var b := Button.new()
		b.text = "%d" % int(item["price"])
		b.tooltip_text = "Pirkti"
		b.position = Vector2(332, y)
		b.size = Vector2(56, 20)
		b.pressed.connect(_buy.bind(item))
		add_child(b)
		_rows.append({"item": item, "button": b})
		y += 26.0

	_msg = Art.label("", 9, Color("d94a4a"))
	_msg.position = Vector2(88, 194)
	add_child(_msg)

	var back := Button.new()
	back.text = "Atgal"
	back.position = Vector2(88, 214)
	back.size = Vector2(64, 20)
	back.pressed.connect(func() -> void:
		closed.emit()
		queue_free())
	add_child(back)
	_refresh()


func _refresh() -> void:
	_money.text = "Valiuta: %d" % GameState.currency
	for r in _rows:
		var item: Dictionary = r["item"]
		var b: Button = r["button"]
		var owned: bool = item.get("once", false) and GameState.inventory.has(item["id"])
		b.text = "Turi" if owned else "%d" % int(item["price"])
		b.disabled = owned


func _buy(item: Dictionary) -> void:
	if GameState.buy(item):
		_msg.add_theme_color_override("font_color", Color("7fd08a"))
		_msg.text = "Nupirkta: %s" % item["name"]
	else:
		_msg.add_theme_color_override("font_color", Color("d94a4a"))
		if GameState.currency < int(item["price"]):
			_msg.text = "Neužtenka valiutos."
		elif item["id"] == "plasma":
			_msg.text = "HP jau pilnas."
		else:
			_msg.text = "Jau turi."
	_refresh()
