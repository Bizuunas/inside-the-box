class_name PauseMenu
extends CanvasLayer
## Replaces the old menu button behaviour (it used to wipe the run without asking).

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.03, 0.02, 0.85)
	dim.size = Vector2(480, 272)
	add_child(dim)
	add_child(Art.frame(Vector2(208, 160), Vector2(136, 52), true))
	var t := Art.big_label("PAUZĖ")
	t.position = Vector2(140, 66)
	t.size = Vector2(200, 30)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(t)
	_button("Tęsti", 110, _close)
	_button("Nauja kelionė", 136, func() -> void:
		_close()
		GameState.reset_run()
		GameState.goto("res://scenes/main.tscn"))
	if not OS.has_feature("web"):   # a browser tab can't be quit from inside
		_button("Išeiti", 162, func() -> void: get_tree().quit())


func _button(text: String, y: float, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.position = Vector2(180, y)
	b.size = Vector2(120, 22)
	b.pressed.connect(cb)
	add_child(b)


func _close() -> void:
	get_tree().paused = false
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
