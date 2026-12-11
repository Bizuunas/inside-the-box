class_name Hud
extends CanvasLayer
## Exploration HUD (roam.png). The bone frames and dark boxes come from the painted
## chrome in assets/map.tscn; this only adds the live parts on top at the same spots:
## emotion portrait, HP tube, menu button and a small text readout.

var _portrait: TextureRect
var _gauge: TextureProgressBar
var _info: Label
var _status: Label


func _ready() -> void:
	layer = 10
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

	_info = Art.label("", 8)
	_info.position = Vector2(6, 200)
	add_child(_info)

	_status = Art.label("", 8, Color("c9b8a8"))
	_status.position = Vector2(64, 14)
	add_child(_status)

	var menu := TextureButton.new()
	menu.texture_normal = Art.tex(Art.SHEET_UI2, Art.UI_MENU)
	menu.position = Art.HUD_MENU
	menu.tooltip_text = "Meniu"
	menu.pressed.connect(_on_menu)
	add_child(menu)

	GameState.stats_changed.connect(refresh)
	refresh()


func set_status(text: String) -> void:
	_status.text = text


func refresh() -> void:
	_gauge.max_value = GameState.max_hp
	_gauge.value = GameState.hp
	_portrait.texture = Art.emotion_for(GameState.hp, GameState.max_hp, not GameState.debuffs.is_empty())
	_info.text = "HP %d/%d\nValiuta %d\nEvol. %d/%d\n%s" % [
		GameState.hp, GameState.max_hp, GameState.currency,
		GameState.evolution_progress, GameState.EVOLVE_COST,
		GameState.EMBRYO_STAGES[GameState.embryo_stage]]


func _on_menu() -> void:
	add_child(PauseMenu.new())
