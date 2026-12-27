class_name LandDefs
extends RefCounted

## Defines lands reached as the river lengthens.
## Prototype activates only Land 0 ("Highland Valley"); future lands are wired here.

const LANDS := [
	{
		"id": "mountain",
		"name": "Highland Valley",
		"unlocked_in_prototype": true,
		"min_length_level": 1,
		"max_length_level": 15,
		"palette": {
			"ground": Color(0.906, 0.878, 0.796, 1.0),      # warm parchment meadow
			"hill_far": Color(0.761, 0.816, 0.722, 1.0),    # misty sage
			"hill_mid": Color(0.678, 0.753, 0.624, 1.0),    # mossy ridge
			"bank_outer": Color(0.729, 0.635, 0.502, 1.0),  # sandy ochre
			"bank_wet": Color(0.557, 0.482, 0.376, 1.0),    # damp earth
			"water_shallow": Color(0.494, 0.749, 0.737, 1.0), # soft turquoise
			"water_deep": Color(0.263, 0.533, 0.616, 1.0),  # calm river teal
			"water_foam": Color(0.933, 0.969, 0.957, 0.78),
			"rock": Color(0.569, 0.565, 0.525, 1.0),
			"fertile": Color(0.451, 0.631, 0.373, 0.45),
			"old_bed": Color(0.631, 0.745, 0.733, 0.30),
		},
		"village_names": [
			"Stonebrook",
			"Mossgate",
			"Alder Mill",
			"Thistle Bend",
			"Brambleford",
			"Cairn Reach",
			"Siltwatch",
		],
	},
	{
		"id": "forest",
		"name": "Cedar Woods",
		"unlocked_in_prototype": false,
		"min_length_level": 16,
		"max_length_level": 30,
	},
	{
		"id": "plains",
		"name": "Golden Plains",
		"unlocked_in_prototype": false,
		"min_length_level": 31,
		"max_length_level": 45,
	},
	{
		"id": "delta",
		"name": "Whispering Delta",
		"unlocked_in_prototype": false,
		"min_length_level": 46,
		"max_length_level": 60,
	},
]


static func get_active_land() -> Dictionary:
	return LANDS[0]


static func get_land_by_id(land_id: String) -> Dictionary:
	for land in LANDS:
		if land["id"] == land_id:
			return land
	return LANDS[0]
