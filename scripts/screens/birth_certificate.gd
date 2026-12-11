extends Control
## Ending: the birth certificate. Only here are hidden consequences revealed.


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("1a0a06")
	bg.size = Vector2(480, 272)
	add_child(bg)
	var paper := ColorRect.new()
	paper.color = Color("e8dcd0")
	paper.position = Vector2(90, 16)
	paper.size = Vector2(300, 240)
	add_child(paper)
	add_child(Art.frame(Vector2(320, 256), Vector2(80, 8)))

	var good := GameState.is_good_ending()
	var ink := Color("2a1410")
	var title := Art.big_label("GIMIMO LIUDIJIMAS", Color("8a1c24"))
	title.position = Vector2(90, 20)
	title.size = Vector2(300, 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	var choices := ", ".join(PackedStringArray(GameState.evolution_choices)) if not GameState.evolution_choices.is_empty() else "-"
	var body := Art.label(
		"Globėjas: Plep\n" +
		"Mirčių skaičius: %d\n" % GameState.deaths +
		"Evoliucijos: %s\n" % choices +
		"Silpninimai: %d\n\n" % GameState.debuffs.size() +
		"Vaiko sveikata: %d / 100\n\n" % GameState.embryo_health +
		("Vaikas gimė sveikas. Tavo pasiaukojimas buvo prasmingas." if good
			else "Vaikas gimė silpnas. Tavo stiprybė kainavo per daug."),
		9, ink)
	body.position = Vector2(108, 56)
	body.size = Vector2(264, 160)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(body)

	var again := Button.new()
	again.text = "Iš naujo"
	again.position = Vector2(200, 224)
	again.size = Vector2(80, 20)
	again.pressed.connect(func() -> void:
		GameState.reset_run()
		GameState.goto("res://scenes/main.tscn"))
	add_child(again)
