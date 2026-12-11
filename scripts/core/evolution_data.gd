class_name EvolutionData
extends RefCounted
## Evolution options per embryo stage. Three are offered each time.
## "stats" is shown to the player. "embryo" is HIDDEN (design doc, rule d.1):
## strong-for-Plep choices hurt the embryo, gentle ones help it.

const OPTIONS := [
	[ # 0 -> 1
		{"name": "Kietas apvalkalas", "desc": "+2 gynyba", "stats": {"defense": 2}, "embryo": -10},
		{"name": "Šilta terpė", "desc": "+3 maks. HP", "stats": {"max_hp": 3}, "embryo": 10},
		{"name": "Aštrūs dygliai", "desc": "+2 artima žala", "stats": {"melee_damage": 2}, "embryo": -15},
	],
	[ # 1 -> 2
		{"name": "Greitos gleivės", "desc": "+1 judėjimas", "stats": {"move_count": 1}, "embryo": -10},
		{"name": "Ramus pulsas", "desc": "+2 maks. HP", "stats": {"max_hp": 2}, "embryo": 10},
		{"name": "Rūgštūs spjūviai", "desc": "+2 nuotolinė žala", "stats": {"ranged_damage": 2}, "embryo": -15},
	],
	[ # 2 -> 3
		{"name": "Sukimosi audra", "desc": "+3 spec. žala", "stats": {"special_damage": 3}, "embryo": -20},
		{"name": "Placentos ryšys", "desc": "+1 gynyba", "stats": {"defense": 1}, "embryo": 15},
		{"name": "Ilgas liežuvis", "desc": "+2 nuotolis", "stats": {"ranged_range": 2}, "embryo": -10},
	],
	[ # 3 -> 4 (final, after the last boss)
		{"name": "Gyvybės kibirkštis", "desc": "+5 maks. HP", "stats": {"max_hp": 5}, "embryo": 20},
		{"name": "Galios antplūdis", "desc": "+3 artima žala", "stats": {"melee_damage": 3}, "embryo": -25},
		{"name": "Tylus augimas", "desc": "+1 gynyba", "stats": {"defense": 1}, "embryo": 10},
	],
]


static func for_stage(stage: int) -> Array:
	var opts: Array = OPTIONS[clampi(stage, 0, OPTIONS.size() - 1)].duplicate()
	opts.shuffle()
	return opts
