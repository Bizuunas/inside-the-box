extends GridWorld
## Zone 1: circulatory system (tutorial). Uses the painted "roaming" screen from assets/map.tscn.
## Encounter markers are placed on floor cells reachable from the painted start (18,12).


func _map_group() -> String:
	scene_path = "res://scenes/zone_circulation.tscn"
	return "roaming"


func _markers() -> Dictionary:
	return {
		Vector2i(10, 13): "X",   # back to the base (bottom-left channel)
		Vector2i(14, 3): "H",    # Heart hangs from the top of the main vessel, 4x5 cells
		Vector2i(12, 8): "1",
		Vector2i(17, 10): "2",
		Vector2i(23, 12): "3",
	}


func _entity_for_char(c: String, _cell: Vector2i) -> Dictionary:
	match c:
		"X":
			return {"type": "exit", "texture": Art.ui(Art.CURSOR_C)}
		"H":
			return {"type": "boss", "id": "heart", "texture": Art.chars(Art.HEART),
				"size": Vector2i(4, 5), "offset": Vector2(0, -8)}   # top tucks under the border
		"1", "2", "3":
			return {"type": "enemy", "id": "circ_v" + c, "count": int(c),
				"texture": Art.chars(Art.VIRUS), "bob": true}
	return {}


func _on_world_ready() -> void:
	hud.set_status("Kraujotaka: spausk vietą judėti, priešą pulti")
	if not GameState.flags.get("circ_intro", false):
		GameState.flags["circ_intro"] = true
		await say([
			{"who": "?", "text": "Čia — kraujotaka. Matai tuos žalius padarus? Virusai."},
			{"who": "?", "text": "Paspausk ant jų. Kova vyksta ėjimais: vienas veiksmas per ėjimą."},
		])


func _on_interact(e: Dictionary, _cell: Vector2i) -> void:
	match e["type"]:
		"exit":
			GameState.goto("res://scenes/base.tscn")
		"enemy":
			var list: Array[String] = []
			for i in int(e["count"]):
				list.append("virus")
			GameState.start_encounter(list, false, scene_path, player_cell, e["id"])
		"boss":
			await say([
				{"who": "Heart", "text": "Kas tu toks, kad drįsti eiti mano kraujagyslėmis?", "portrait": Art.chars(Art.HEART)},
				{"who": "Heart", "text": "Šis kūnas plaka mano ritmu. Įrodyk, kad esi vertas.", "portrait": Art.chars(Art.HEART)},
			])
			var boss_list: Array[String] = ["heart"]
			GameState.start_encounter(boss_list, true, scene_path, player_cell, e["id"])
