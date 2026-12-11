extends Node
## Global run state (autoload "GameState").
## Visible: HP, move count, buffs/debuffs, currency, evolution progress.
## Hidden: embryo_health. It is only revealed on the birth certificate.

signal stats_changed

const BASE_MAX_HP := 20
const EMBRYO_STAGES := ["Ląstelė", "Besidalijanti ląstelė", "Embrionas", "Vaisius", "Kūdikis"]
const EVOLVE_COST := 3
const DEATH_EMBRYO_DAMAGE := 15

# --- Player stats ---
var max_hp := BASE_MAX_HP
var hp := BASE_MAX_HP
var move_count := 3
var melee_damage := 4
var ranged_damage := 2
var ranged_range := 4
var special_damage := 3
var defense := 0

var currency := 0
var evolution_progress := 0
var inventory: Array[String] = []
var buffs: Array[String] = []
var debuffs: Array[String] = []
var deaths := 0

# --- Embryo ---
var embryo_stage := 0
var embryo_health := 100          # hidden resource
var evolution_choices: Array[String] = []

# --- Story flags ---
var flags := {}

# --- Encounter hand-off between scenes ---
var pending_enemies: Array[String] = []   # e.g. ["virus", "virus"] or ["heart"]
var pending_is_boss := false
var pending_arena := "fight"              # "fight", "heart_boss", "liver", "brain"
var return_scene := "res://scenes/base.tscn"
var return_position := Vector2i(-1, -1)
var defeated_overworld_ids: Array[String] = []
var current_encounter_id := ""
var last_rewards := {}


func reset_run() -> void:
	max_hp = BASE_MAX_HP
	hp = max_hp
	move_count = 3
	melee_damage = 4
	ranged_damage = 2
	ranged_range = 4
	special_damage = 3
	defense = 0
	currency = 0
	evolution_progress = 0
	inventory.clear()
	buffs.clear()
	debuffs.clear()
	deaths = 0
	embryo_stage = 0
	embryo_health = 100
	evolution_choices.clear()
	flags.clear()
	defeated_overworld_ids.clear()
	stats_changed.emit()


func damage_player(amount: int) -> int:
	var dealt: int = maxi(1, amount - defense)
	hp = maxi(0, hp - dealt)
	stats_changed.emit()
	return dealt


func heal(amount: int) -> void:
	hp = mini(max_hp, hp + amount)
	stats_changed.emit()


## Roguelite death: respawn at base, keep items, gain a debuff, hurt the embryo (hidden).
func on_player_death() -> String:
	deaths += 1
	embryo_health = maxi(0, embryo_health - DEATH_EMBRYO_DAMAGE)
	var options := ["Silpnumas (-1 artima žala)", "Trapumas (-1 gynyba)", "Sunkumas (-1 judėjimas)"]
	var pick: String = options[randi() % options.size()]
	match pick:
		"Silpnumas (-1 artima žala)":
			melee_damage = maxi(1, melee_damage - 1)
		"Trapumas (-1 gynyba)":
			defense -= 1
		"Sunkumas (-1 judėjimas)":
			move_count = maxi(1, move_count - 1)
	debuffs.append(pick)
	hp = max_hp
	stats_changed.emit()
	return pick


func add_rewards(coins: int, progress: int) -> void:
	currency += coins
	evolution_progress += progress
	last_rewards = {"coins": coins, "progress": progress}
	stats_changed.emit()


func can_evolve() -> bool:
	if embryo_stage >= EMBRYO_STAGES.size() - 1:
		return false
	# The last evolution is gated behind story progress: it opens when Brain is defeated.
	if embryo_stage == EMBRYO_STAGES.size() - 2 and not flags.get("final_gate_open", false):
		return false
	return evolution_progress >= EVOLVE_COST


## Applies the visible player effect and the hidden embryo effect of a choice.
func apply_evolution(choice: Dictionary) -> void:
	evolution_progress -= EVOLVE_COST
	embryo_stage += 1
	embryo_health = clampi(embryo_health + int(choice.get("embryo", 0)), 0, 100)
	for stat in choice.get("stats", {}):
		set(stat, get(stat) + choice["stats"][stat])
	hp = mini(hp, max_hp)
	buffs.append(choice["name"])
	evolution_choices.append(choice["name"])
	stats_changed.emit()


func is_good_ending() -> bool:
	return embryo_health >= 60


func start_encounter(enemies: Array[String], is_boss: bool, from_scene: String, from_cell: Vector2i, encounter_id: String, arena := "") -> void:
	pending_enemies = enemies
	pending_is_boss = is_boss
	pending_arena = arena if arena != "" else ("heart_boss" if is_boss else "fight")
	return_scene = from_scene
	return_position = from_cell
	current_encounter_id = encounter_id
	get_tree().change_scene_to_file.call_deferred("res://scenes/combat.tscn")


func goto(scene_path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(scene_path)


# --- Lung town shop (design doc 2.2: buying fails without enough currency) ---
const SHOP_ITEMS := [
	{"id": "plasma", "name": "Kraujo plazma", "desc": "+8 HP dabar", "price": 4, "icon": "orb"},
	{"id": "thorn", "name": "Dyglys", "desc": "+1 artima žala", "price": 10, "icon": "sword"},
	{"id": "spit", "name": "Rūgšties maišelis", "desc": "+1 nuotolinė žala", "price": 8, "icon": "bow"},
	{"id": "fins", "name": "Pelekai", "desc": "+1 judėjimas (1 kartą)", "price": 14, "icon": "boot", "once": true},
]


func can_buy(item: Dictionary) -> bool:
	if currency < int(item["price"]):
		return false
	if item.get("once", false) and inventory.has(item["id"]):
		return false
	if item["id"] == "plasma" and hp >= max_hp:
		return false
	return true


func buy(item: Dictionary) -> bool:
	if not can_buy(item):
		return false
	currency -= int(item["price"])
	match item["id"]:
		"plasma":
			hp = mini(max_hp, hp + 8)
		"thorn":
			melee_damage += 1
		"spit":
			ranged_damage += 1
		"fins":
			move_count += 1
	if item["id"] != "plasma":
		inventory.append(item["id"])   # kept after death (design doc)
	stats_changed.emit()
	return true


# --- Debug shortcuts (editor/debug builds only) for testing later content ---
# Ctrl+1: Heart beaten  Ctrl+2: + Lung town done  Ctrl+3: + Liver done. Each sends you to the
# base with 30 currency and 3 evolution points. (F9-F11 are taken by Godot's debug runner.)
func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if not (event as InputEventKey).ctrl_pressed:
		return
	var steps := {KEY_1: ["intro_done", "heart_defeated"],
		KEY_2: ["intro_done", "heart_defeated", "lung_gate", "lung_escaped", "lung_quest", "lung_done"],
		KEY_3: ["intro_done", "heart_defeated", "lung_gate", "lung_escaped", "lung_quest", "lung_done", "liver_done"]}
	var key: int = (event as InputEventKey).keycode
	if not steps.has(key):
		return
	for f in steps[key]:
		flags[f] = true
	if flags.get("lung_done", false):
		for id in ["lung_v1", "lung_v2"]:
			if not defeated_overworld_ids.has(id):
				defeated_overworld_ids.append(id)
	currency = maxi(currency, 30)
	evolution_progress = maxi(evolution_progress, EVOLVE_COST)
	hp = max_hp
	return_position = Vector2i(-1, -1)
	stats_changed.emit()
	goto("res://scenes/base.tscn")
