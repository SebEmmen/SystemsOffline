class_name LiquidData
extends RefCounted

enum Type {
	NONE,
	AMMONIUM_NITRATE,
	SODIUM_BICARBONATE,
	GLUCOPYRANOSIDE,
	POLYSORBATE,
	LITHIUM_STEARATE,
	MOLYBDENUM_DISULFIDE,
	TRIMETHYLXANTHINE,
	CHLOROGENIC_ACID,
	DIHYDROGEN_MONOXIDE,
	ENGINE_FUEL,
	MYSTERY_LIQUID,
	COFFEE
}


const NAMES = {
	Type.NONE: "Empty",
	Type.AMMONIUM_NITRATE: "Ammonium Nitrate",
	Type.SODIUM_BICARBONATE: "Sodium Bicarbonate",
	Type.GLUCOPYRANOSIDE: "Glucopyranoside",
	Type.POLYSORBATE: "Polysorbate",
	Type.LITHIUM_STEARATE: "Lithium Stearate",
	Type.MOLYBDENUM_DISULFIDE: "Molybdenum Disulfide",
	Type.TRIMETHYLXANTHINE: "Trimethylxanthine",
	Type.CHLOROGENIC_ACID: "Chlorogenic Acid",
	Type.DIHYDROGEN_MONOXIDE: "Dihydrogen Monoxide",
	Type.ENGINE_FUEL: "Engine Fuel",
	Type.MYSTERY_LIQUID: "Mystery Liquid",
	Type.COFFEE: "Coffee"
}


const COLORS = {
	Type.NONE: Color.TRANSPARENT,
	Type.AMMONIUM_NITRATE: Color("#e06666"),
	Type.SODIUM_BICARBONATE: Color("#30b5b5"),
	Type.GLUCOPYRANOSIDE: Color("#674ea7"),
	Type.POLYSORBATE: Color("#6d9eeb"),
	Type.LITHIUM_STEARATE: Color("#f1c232"),
	Type.MOLYBDENUM_DISULFIDE: Color("#6aa84f"),
	Type.TRIMETHYLXANTHINE: Color("#f48dc2"),
	Type.CHLOROGENIC_ACID: Color("#ae763c"),
	Type.DIHYDROGEN_MONOXIDE: Color("#c4f7ff"),
	Type.ENGINE_FUEL: Color("#00ff00"),
	Type.MYSTERY_LIQUID: Color("#ee41ff"),
	Type.COFFEE: Color("#783f04")
}


static func get_liquid_name(type: int) -> String:
	return NAMES.get(type, "Unknown")


static func get_liquid_color(type: int) -> Color:
	return COLORS.get(type, Color.WHITE)


static func get_result(
	ingredients: Array[int],
	coffee_enabled: bool = true
) -> int:

	if ingredients.size() != 3:
		return Type.MYSTERY_LIQUID

	var recipe := ingredients.duplicate()
	recipe.sort()

	var fuel_recipe: Array[int] = [
		Type.AMMONIUM_NITRATE,
		Type.SODIUM_BICARBONATE,
		Type.GLUCOPYRANOSIDE
	]

	var coffee_recipe: Array[int] = [
		Type.TRIMETHYLXANTHINE,
		Type.CHLOROGENIC_ACID,
		Type.DIHYDROGEN_MONOXIDE
	]

	fuel_recipe.sort()
	coffee_recipe.sort()

	if recipe == fuel_recipe:
		return Type.ENGINE_FUEL

	if coffee_enabled and recipe == coffee_recipe:
		return Type.COFFEE

	return Type.MYSTERY_LIQUID
