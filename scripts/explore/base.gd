extends GridWorld
## The lobby: the cavity where the embryo grows. Hub to every organ zone.

const BRAIN_VOICE := "?"


func _get_layout() -> PackedStringArray:
	scene_path = "res://scenes/base.tscn"
	return PackedStringArray([
		"###....######....###",
		"#..................#",
		"...................#",
		"#..................#",
		"#..................#",
		"#..................#",
		"#..................#",
		"...........##.......",
		"#........P####.....#",
		"##.......######...##",
		"####....########..##",
	])


## Map cells (map.tscn coordinates; the room starts at (5,3)).
func _markers() -> Dictionary:
	return {
		Vector2i(5, 5): "X",     # to the circulation zone
		Vector2i(24, 10): "L",   # Lung town (locked)
		Vector2i(5, 10): "K",    # Liver (locked)
		Vector2i(22, 13): "B",   # Brain (locked)
		Vector2i(13, 5): "E",    # embryo, 3x3
		Vector2i(19, 5): "h",    # Heart companion, 4x5 (after her defeat)
	}


func _entity_for_char(c: String, _cell: Vector2i) -> Dictionary:
	match c:
		"E":
			return {"type": "embryo", "texture": Art.tex(Art.SHEET_ORB, Art.ORB_BIG),
				"size": Vector2i(3, 3), "bob": true}
		"X":
			return {"type": "exit", "to": "res://scenes/zone_circulation.tscn", "name": "Kraujotaka",
				"texture": Art.ui(Art.CURSOR_C)}
		"L":
			return _passage("Lung town", "heart_defeated")
		"K":
			return _passage("Kepenys", "lung_done")
		"B":
			return _passage("Smegenys", "liver_done")
		"h":
			if GameState.flags.get("heart_defeated", false):
				return {"type": "heart_npc", "texture": Art.chars(Art.HEART), "size": Vector2i(4, 5), "bob": true}
	return {}


## Passages to the organs open in story order; an open one shows the exit icon.
func _passage(title: String, needs_flag: String) -> Dictionary:
	var is_open: bool = GameState.flags.get(needs_flag, false)
	return {"type": "passage", "name": title, "open": is_open,
		"texture": Art.ui(Art.CURSOR_C if is_open else Art.CURSOR_B)}


func _on_world_ready() -> void:
	hud.set_status("Bazė: spausk embrioną evoliucijai")
	if not GameState.flags.get("intro_done", false):
		GameState.flags["intro_done"] = true
		await say([
			{"who": BRAIN_VOICE, "text": "Pagaliau pabudai, mažyli."},
			{"who": BRAIN_VOICE, "text": "Tavo paskirtis — saugoti motiną ir padėti vaisiui augti."},
			{"who": BRAIN_VOICE, "text": "Kraujotakoje knibžda virusų. Eik ten. Mes tave vesime."},
			{"who": "Plep", "text": "...plep?", "portrait": Art.tex(Art.SHEET_EMOTION, Art.EMO_NEUTRAL)},
		])
	elif GameState.last_rewards.get("died", false):
		GameState.last_rewards.erase("died")
		await say([
			{"who": BRAIN_VOICE, "text": "Tu vėl čia. Kažkas nutrūko... bet tęsk."},
		])
	else:
		await _story_hint()


## One-time guidance from the two voices after each milestone.
func _story_hint() -> void:
	var f: Dictionary = GameState.flags
	if f.get("brain_defeated", false) and not f.get("hint_final", false):
		f["hint_final"] = true
		await say([{"who": "Smegenys", "text": "Laikas paskutinei evoliucijai. Paspausk embrioną.",
			"portrait": Art.chars(Art.BRAIN)}])
	elif f.get("liver_done", false) and not f.get("hint_brain", false):
		f["hint_brain"] = true
		await say([
			{"who": BRAIN_VOICE, "text": "Puiku, mažyli. Dabar ateik pas mus. Į galvą."},
			{"who": BRAIN_VOICE, "text": "...Ne! Neik... Ji tave apgaudinėja..."},
		])
	elif f.get("lung_done", false) and not f.get("hint_liver", false):
		f["hint_liver"] = true
		await say([{"who": BRAIN_VOICE, "text": "Kepenys šaukiasi pagalbos. Praėjimas kairėje apačioje."}])
	elif f.get("heart_defeated", false) and not f.get("hint_lung", false):
		f["hint_lung"] = true
		await say([{"who": BRAIN_VOICE, "text": "Plaučiuose yra miestas - Lung town. Praėjimas dešinėje."}])


func _on_interact(e: Dictionary, _cell: Vector2i) -> void:
	match e["type"]:
		"embryo":
			_open_evolution()
		"exit":
			GameState.goto(e["to"])
		"passage":
			if not e["open"]:
				say([{"who": BRAIN_VOICE, "text": "%s dar užrakinta. Pirma baik ankstesnį organą." % e["name"]}])
				return
			match e["name"]:
				"Lung town":
					GameState.goto("res://scenes/zone_lung_town.tscn")
				"Kepenys":
					await _enter_liver()
				"Smegenys":
					await _enter_brain()
		"heart_npc":
			say([
				{"who": "Heart", "text": "Kiekviena tavo mirtis palieka randą... ir ne tik tau.", "portrait": Art.chars(Art.HEART)},
				{"who": "Heart", "text": "Tie balsai galvoje — ar tikrai žinai, kam jie priklauso?", "portrait": Art.chars(Art.HEART)},
			])


func _open_evolution() -> void:
	if GameState.embryo_stage >= GameState.EMBRYO_STAGES.size() - 1:
		GameState.goto("res://scenes/birth_certificate.tscn")
		return
	if not GameState.can_evolve():
		var msg := "Embrionui reikia %d evoliucijos taškų (turi %d)." % [GameState.EVOLVE_COST, GameState.evolution_progress]
		if GameState.embryo_stage == GameState.EMBRYO_STAGES.size() - 2 and not GameState.flags.get("final_gate_open", false):
			msg = "Paskutinė evoliucija galima tik įveikus bosą."
		say([{"who": BRAIN_VOICE, "text": msg}])
		return
	_busy = true
	var panel := EvolutionPanel.new()
	add_child(panel)
	var evolved: bool = await panel.closed
	_busy = false
	if evolved:
		if GameState.embryo_stage >= GameState.EMBRYO_STAGES.size() - 1:
			await say([{"who": BRAIN_VOICE, "text": "Laikas. Vaikas gimsta."}])
			GameState.goto("res://scenes/birth_certificate.tscn")


## Design doc: Liver asks for help and opens her mouth; inside it is dark, then a disco
## starts and Alcohol is there. (The doc's beer pong is replaced by a Heart-style boss fight.)
func _enter_liver() -> void:
	if GameState.flags.get("liver_done", false):
		await say([{"who": "Kepenys", "text": "Ačiū tau, mažasis. Mano viduje vėl ramu."}])
		return
	await say([
		{"who": "Kepenys", "text": "Mažyli... mano viduje vyksta kažkas negero."},
		{"who": "Kepenys", "text": "Eik ir pats išsiaiškink. Atveriu burną."},
		{"who": "Plep", "text": "...tamsu...", "portrait": Art.tex(Art.SHEET_EMOTION, Art.EMO_TIRED)},
		{"who": "Alcohol", "text": "Ei! Vakarėlis tik prasideda! Pašokim!", "portrait": Art.chars(Art.ALCOHOL)},
	])
	var boss: Array[String] = ["alcohol"]
	GameState.start_encounter(boss, true, scene_path, player_cell, "", "liver")


## Design doc: a tentacle grabs Plep; the two voices were Brain's two halves all along.
func _enter_brain() -> void:
	if GameState.flags.get("brain_defeated", false):
		await say([{"who": "Smegenys", "text": "Blogoji pusė nutilo. Ačiū, Plep.", "portrait": Art.chars(Art.BRAIN)}])
		return
	await say([
		{"who": "?", "text": "Čiuptuvas! Jis sugriebė tave!"},
		{"who": "Smegenys", "text": "Tai mes. Visą laiką kalbėjome tau į galvą.", "portrait": Art.chars(Art.BRAIN)},
		{"who": "Smegenys", "text": "Širdis ir Alkoholis turėjo tave sustabdyti. Nepavyko.", "portrait": Art.chars(Art.BRAIN)},
		{"who": "Smegenys", "text": "Tada padarysiu tai pati.", "portrait": Art.chars(Art.BRAIN)},
	])
	var boss: Array[String] = ["brain"]
	GameState.start_encounter(boss, true, scene_path, player_cell, "", "brain")
