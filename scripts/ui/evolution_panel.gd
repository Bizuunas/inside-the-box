class_name EvolutionPanel
extends CanvasLayer
## Embryo evolution window: pick 1 of 3 upgrades, confirm with "Evolve".
## Only the Plep-side effect is shown; the embryo-side effect stays hidden.

signal closed(evolved: bool)

var _options: Array = []
var _selected := -1
var _buttons: Array[Button] = []
var _evolve: Button


func _ready() -> void:
	layer = 15
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.03, 0.02, 0.85)
	dim.size = Vector2(480, 272)
	add_child(dim)
	add_child(Art.frame(Vector2(416, 224), Vector2(32, 24), true))

	var big := Art.big_label("EVOLIUCIJA")
	big.position = Vector2(40, 36)
	big.size = Vector2(400, 30)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(big)

	var title := Art.label("Evoliucija: %s → %s" % [
		GameState.EMBRYO_STAGES[GameState.embryo_stage],
		GameState.EMBRYO_STAGES[mini(GameState.embryo_stage + 1, GameState.EMBRYO_STAGES.size() - 1)]], 10)
	title.position = Vector2(60, 84)
	title.size = Vector2(360, 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	_options = EvolutionData.for_stage(GameState.embryo_stage)
	for i in _options.size():
		var o: Dictionary = _options[i]
		var b := Button.new()
		b.text = "%s\n%s" % [o["name"], o["desc"]]
		b.toggle_mode = true
		b.position = Vector2(60 + i * 124, 112)
		b.size = Vector2(112, 56)
		b.add_theme_font_size_override("font_size", 9)
		b.pressed.connect(_select.bind(i))
		add_child(b)
		_buttons.append(b)

	_evolve = Button.new()
	_evolve.text = "Evolve"
	_evolve.disabled = true
	_evolve.position = Vector2(196, 182)
	_evolve.size = Vector2(88, 22)
	_evolve.pressed.connect(_on_evolve)
	add_child(_evolve)

	var back := Button.new()
	back.text = "Atgal"
	back.position = Vector2(60, 214)
	back.size = Vector2(60, 20)
	back.pressed.connect(func() -> void:
		closed.emit(false)
		queue_free())
	add_child(back)


func _select(i: int) -> void:
	_selected = i
	for j in _buttons.size():
		_buttons[j].button_pressed = j == i
	_evolve.disabled = false


func _on_evolve() -> void:
	if _selected < 0:
		return
	GameState.apply_evolution(_options[_selected])
	# Screen flash on evolution (design doc 2.2, meta-feedback).
	var flash := ColorRect.new()
	flash.color = Color(1, 0.95, 0.85, 0.9)
	flash.size = Vector2(480, 272)
	add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash, "modulate:a", 0.0, 0.6)
	await tw.finished
	closed.emit(true)
	queue_free()
