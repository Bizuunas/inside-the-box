extends GridWorld
## Zone 2: Lung town (design doc, Naratyvas + 2.1):
##  1. at the town gate Cigarette threatens Plep and knocks him out,
##  2. he wakes in the town jail and escapes through a crack in the wall,
##  3. the mayor asks him to protect the town (clear two virus groups),
##  4. afterwards the sellers open their stalls (shop), and the Liver passage opens.
## Art: existing tiles tinted pink for the lungs; residents (mayor, sellers) are pink-tinted
## slimes from tileset_1_pc; stalls show their item icons; Cigarette appears in dialogue only.

const JAIL_SPAWN := Vector2i(6, 4)
const JAIL_EXIT := Vector2i(10, 4)
const RESIDENT_TINT := Color(1.0, 0.55, 0.68)   # recolour (shader), not a multiply
const CIG := "Cigarette"


func _get_layout() -> PackedStringArray:
	scene_path = "res://scenes/zone_lung_town.tscn"
	return PackedStringArray([
		"#####...............",
		"#...#..##....##.....",
		"#...#..##....##.....",
		"#####...............",
		"......##......##....",
		".P....##......##....",
		"....................",
		"..##......##......##",
		"..##......##......##",
		"....................",
		"##................##",
	])


func _tint() -> Color:
	return Color(1.0, 0.8, 0.9)   # pinker tissue for the lungs


func _markers() -> Dictionary:
	return {
		Vector2i(5, 8): "X",     # back to the base
		Vector2i(8, 4): "C",     # crack in the jail wall
		Vector2i(16, 7): "M",    # mayor
		Vector2i(22, 6): "1",    # virus group (mayor's quest)
		Vector2i(12, 11): "2",   # virus group (mayor's quest)
		Vector2i(13, 12): "s0", Vector2i(15, 12): "s1", Vector2i(17, 12): "s2", Vector2i(19, 12): "s3",
		Vector2i(13, 13): "k", Vector2i(15, 13): "k", Vector2i(17, 13): "k", Vector2i(19, 13): "k",
	}


func _entity_for_char(c: String, _cell: Vector2i) -> Dictionary:
	match c:
		"X":
			return {"type": "exit", "texture": Art.ui(Art.CURSOR_C)}
		"C":
			if GameState.flags.get("lung_escaped", false):
				return {}
			return {"type": "crack", "texture": Art.ui(Art.CURSOR_A)}
		"M":
			return {"type": "mayor", "texture": Art.tex(Art.SHEET_PC, Art.PLEP_IDLE[1]),
				"tint": RESIDENT_TINT, "bob": true}
		"1", "2":
			return {"type": "enemy", "id": "lung_v" + c, "count": 2 if c == "1" else 3,
				"texture": Art.chars(Art.VIRUS), "bob": true}
		"k":
			return {"type": "seller", "texture": Art.tex(Art.SHEET_PC, Art.PLEP_IDLE[2]),
				"tint": RESIDENT_TINT}
	if c.begins_with("s"):
		var item: Dictionary = GameState.SHOP_ITEMS[int(c.substr(1))]
		return {"type": "stall", "texture": ShopPanel.icon_for(item["icon"])}
	return {}


func _on_world_ready() -> void:
	hud.set_status("Lung town")
	var f: Dictionary = GameState.flags
	if not f.get("lung_gate", false):
		f["lung_gate"] = true
		await _gate_scene()
	elif not f.get("lung_escaped", false):
		teleport(JAIL_SPAWN)        # came back before escaping: still locked up
		hud.set_status("Lung town: kalėjimas. Ieškok plyšio sienoje.")


## Cigarette blocks the gate; Plep refuses or is too slow, gets beaten and wakes in jail.
func _gate_scene() -> void:
	var cig := Art.tex(Art.SHEET_PORTRAITS, Art.CIGARETTE_BIG)
	await say([
		{"who": CIG, "text": "Ei, gleive. Čia Lung town. Tokiems kaip tu čia ne vieta.", "portrait": cig},
		{"who": "Plep", "text": "...plep?", "portrait": Art.tex(Art.SHEET_EMOTION, Art.EMO_NEUTRAL)},
		{"who": CIG, "text": "Pasišalink. Kitaip būsi prigesintas.", "portrait": cig},
	])
	_busy = true
	var black := ColorRect.new()
	black.color = Color(0.05, 0.02, 0.01, 0.0)
	black.size = Vector2(480, 272)
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(black)
	var tw := create_tween()
	tw.tween_property(black, "color:a", 1.0, 0.25)
	await tw.finished
	teleport(JAIL_SPAWN)
	await get_tree().create_timer(0.6).timeout
	tw = create_tween()
	tw.tween_property(black, "color:a", 0.0, 0.8)
	await tw.finished
	black.queue_free()
	_busy = false
	await say([
		{"who": "Plep", "text": "...kur aš? Visas skauda...", "portrait": Art.tex(Art.SHEET_EMOTION, Art.EMO_HURT)},
		{"who": "?", "text": "Miesto kalėjime. Apžiūrėk sienas - gal yra plyšys."},
	])
	hud.set_status("Lung town: kalėjimas. Ieškok plyšio sienoje.")


func _on_interact(e: Dictionary, cell: Vector2i) -> void:
	var f: Dictionary = GameState.flags
	match e["type"]:
		"exit":
			GameState.goto("res://scenes/base.tscn")
		"crack":
			await say([{"who": "Plep", "text": "Plyšys! Gleivėtas kūnas pro jį pralįs...",
				"portrait": Art.tex(Art.SHEET_EMOTION, Art.EMO_NEUTRAL)}])
			f["lung_escaped"] = true
			remove_entity(cell)
			teleport(JAIL_EXIT)
			hud.set_status("Lung town")
		"mayor":
			await _talk_mayor()
		"enemy":
			if not f.get("lung_quest", false):
				await say([{"who": "?", "text": "Virusai... Pirmiau pasikalbėk su miesto meru."}])
				return
			var list: Array[String] = []
			for i in int(e["count"]):
				list.append("virus")
			GameState.start_encounter(list, false, scene_path, player_cell, e["id"])
		"seller":
			await say([{"who": "Pardavėjas", "text": "Prekės ant prekystalio priešais mane.",
				"portrait": _resident_portrait(), "tint": RESIDENT_TINT}])
		"stall":
			if not f.get("lung_done", false):
				await say([{"who": "Pardavėjas", "text": "Uždaryta, kol miestas nesaugus. Eik pas merą.",
					"portrait": _resident_portrait(), "tint": RESIDENT_TINT}])
				return
			_busy = true
			var shop := ShopPanel.new()
			add_child(shop)
			await shop.closed
			_busy = false


func _talk_mayor() -> void:
	var f: Dictionary = GameState.flags
	var mayor := _resident_portrait()
	var left := 0
	for id in ["lung_v1", "lung_v2"]:
		if not GameState.defeated_overworld_ids.has(id):
			left += 1
	if f.get("lung_done", false):
		await say([{"who": "Meras", "text": "Lung town tau dėkingas. Pardavėjai tavęs laukia.", "portrait": mayor, "tint": RESIDENT_TINT}])
	elif not f.get("lung_quest", false):
		f["lung_quest"] = true
		await say([
			{"who": "Meras", "text": "Pabėgai iš kalėjimo? Cigarette per daug sau leidžia...", "portrait": mayor, "tint": RESIDENT_TINT},
			{"who": "Meras", "text": "Mūsų miestą puola virusai. Apsaugok jį - išvaikyk abi grupes.", "portrait": mayor, "tint": RESIDENT_TINT},
			{"who": "Meras", "text": "Atsilyginsiu, o pardavėjai atvers prekystalius.", "portrait": mayor, "tint": RESIDENT_TINT},
		])
	elif left > 0:
		await say([{"who": "Meras", "text": "Dar liko virusų grupių: %d." % left, "portrait": mayor, "tint": RESIDENT_TINT}])
	else:
		f["lung_done"] = true
		GameState.add_rewards(10, 1)
		await say([
			{"who": "Meras", "text": "Miestas saugus! Štai tau 10 valiutos.", "portrait": mayor, "tint": RESIDENT_TINT},
			{"who": "Meras", "text": "Pardavėjai atvėrė prekystalius. Kelias į kepenis atviras.", "portrait": mayor, "tint": RESIDENT_TINT},
		])


## Residents have no portraits of their own: a pink-tinted Plep emotion portrait stands in.
func _resident_portrait() -> Texture2D:
	return Art.tex(Art.SHEET_EMOTION, Art.EMO_NEUTRAL)
