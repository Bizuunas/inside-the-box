extends Control
## Title screen.


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("1a0a06")
	bg.size = Vector2(480, 272)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	add_child(Art.frame(Vector2(320, 208), Vector2(80, 32)))

	var plep := TextureRect.new()
	plep.texture = Art.tex(Art.SHEET_EMOTION, Art.EMO_NEUTRAL)
	plep.position = Vector2(208, 40)
	plep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plep)

	var title := Art.big_label("INSIDE THE BOX", Color("d94a4a"))
	title.position = Vector2(80, 98)
	title.size = Vector2(320, 32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	var sub := Art.label("Apsaugok motiną. Padėk vaikui gimti.", 9, Color("c9b8a8"))
	sub.position = Vector2(80, 130)
	sub.size = Vector2(320, 14)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)

	var start := Button.new()
	start.text = "Nauja kelionė"
	start.position = Vector2(180, 160)
	start.size = Vector2(120, 22)
	start.pressed.connect(func() -> void:
		GameState.reset_run()
		GameState.goto("res://scenes/base.tscn"))
	add_child(start)

	var quit := Button.new()
	quit.text = "Išeiti"
	quit.position = Vector2(180, 190)
	quit.size = Vector2(120, 22)
	quit.pressed.connect(func() -> void: get_tree().quit())
	quit.visible = not OS.has_feature("web")   # a browser tab can't be quit from inside
	add_child(quit)
