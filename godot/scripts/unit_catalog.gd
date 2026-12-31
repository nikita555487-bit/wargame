extends RefCounted

const GRID_SIZE = 7
const SQUAD_BUDGET = 1000
const MAX_SAVED_SQUADS = 20
const FACTION_IDS = ["steel", "ashen"]
const FACTIONS = {
    "steel": {"name": "Стальной союз", "reinforcement": "light_infantry"},
    "ashen": {"name": "Пепельный легион", "reinforcement": "ash_raiders"}
}
const UNIT_TYPES = {
    "light_infantry": {
        "name": "Лёгкая пехота",
        "short": "ЛП",
        "cost": 100,
        "hp": 40,
        "speed": 2,
        "defense": 0,
        "vision": 3,
        "mass": 1,
        "fighters": 4,
        "weapons": [
            {"id": "rifle", "name": "Автомат", "damage": 5, "range": 1}
        ]
    },
    "heavy_infantry": {
        "name": "Тяжёлая пехота",
        "short": "ТП",
        "cost": 150,
        "hp": 60,
        "speed": 1,
        "defense": 1,
        "vision": 2,
        "mass": 2,
        "fighters": 5,
        "weapons": [
            {"id": "rifle", "name": "Винтовка", "damage": 5, "range": 1}
        ]
    },
    "light_vehicle": {
        "name": "Лёгкая техника",
        "short": "ЛТ",
        "cost": 200,
        "hp": 50,
        "speed": 3,
        "defense": 1,
        "vision": 3,
        "mass": 5,
        "fighters": 1,
        "vehicle": true,
        "weapons": [
            {"id": "autocannon", "name": "Автопушка", "damage": 10, "range": 1}
        ]
    },
    "medium_vehicle": {
        "name": "Средняя техника",
        "short": "СТ",
        "cost": 300,
        "hp": 70,
        "speed": 2,
        "defense": 2,
        "vision": 2,
        "mass": 10,
        "fighters": 1,
        "vehicle": true,
        "weapons": [
            {"id": "cannon", "name": "Пушка", "damage": 15, "range": 1}
        ]
    },
    "heavy_vehicle": {
        "name": "Тяжёлая техника",
        "short": "TT",
        "cost": 450,
        "hp": 100,
        "speed": 1,
        "defense": 3,
        "vision": 2,
        "mass": 20,
        "fighters": 1,
        "vehicle": true,
        "wreck": true,
        "weapons": [
            {"id": "heavy_cannon", "name": "Тяжёлая пушка", "damage": 20, "range": 1}
        ]
    },
    "artillery": {
        "name": "Артиллерия",
        "short": "АР",
        "cost": 350,
        "hp": 40,
        "speed": 1,
        "defense": 0,
        "vision": 2,
        "mass": 8,
        "fighters": 1,
        "weapons": [
            {"id": "howitzer", "name": "Гаубица", "damage": 15, "range": 3}
        ]
    }
}
const ASHEN_UNIT_TYPES = {
    "ash_raiders": {
        "name": "Пепельные рейдеры",
        "short": "РЕЙ",
        "cost": 100,
        "hp": 40,
        "speed": 3,
        "defense": 0,
        "vision": 4,
        "mass": 1,
        "fighters": 4,
        "weapons": [
            {"id": "ash_carbine", "name": "Карабин рейдера", "damage": 5, "range": 1}
        ]
    },
    "ash_zealots": {
        "name": "Пепельные зелоты",
        "short": "ЗЕЛ",
        "cost": 150,
        "hp": 50,
        "speed": 1,
        "defense": 1,
        "vision": 2,
        "mass": 2,
        "fighters": 5,
        "weapons": [
            {"id": "ash_blades", "name": "Пепельные клинки", "damage": 10, "range": 1}
        ]
    },
    "ash_skiff": {
        "name": "Пепельный скифф",
        "short": "СКИ",
        "cost": 200,
        "hp": 45,
        "speed": 4,
        "defense": 0,
        "vision": 4,
        "mass": 4,
        "fighters": 1,
        "vehicle": true,
        "weapons": [
            {"id": "ash_autocannon", "name": "Скиффовая автопушка", "damage": 10, "range": 1}
        ]
    },
    "ash_rage_tank": {
        "name": "Танк ярости",
        "short": "ЯР",
        "cost": 300,
        "hp": 80,
        "speed": 2,
        "defense": 1,
        "vision": 2,
        "mass": 12,
        "fighters": 1,
        "vehicle": true,
        "weapons": [
            {"id": "ash_cannon", "name": "Пушка ярости", "damage": 20, "range": 1}
        ]
    },
    "ash_colossus": {
        "name": "Пепельный колосс",
        "short": "КОЛ",
        "cost": 450,
        "hp": 120,
        "speed": 1,
        "defense": 2,
        "vision": 2,
        "mass": 25,
        "fighters": 1,
        "vehicle": true,
        "wreck": true,
        "weapons": [
            {"id": "ash_heavy_cannon", "name": "Колоссальная пушка", "damage": 25, "range": 1}
        ]
    },
    "ash_mortar": {
        "name": "Пепельный миномёт",
        "short": "МИН",
        "cost": 350,
        "hp": 35,
        "speed": 1,
        "defense": 0,
        "vision": 3,
        "mass": 7,
        "fighters": 1,
        "weapons": [
            {"id": "ash_mortar", "name": "Дальнобойный миномёт", "damage": 20, "range": 4}
        ]
    }
}
const FACTION_UNIT_TYPES = {
    "steel": UNIT_TYPES,
    "ashen": ASHEN_UNIT_TYPES
}
const DEFAULT_SQUADS = {
    "steel": ["medium_vehicle", "heavy_vehicle", "light_infantry", "heavy_infantry"],
    "ashen": ["ash_rage_tank", "ash_colossus", "ash_raiders", "ash_zealots"]
}

static func has_faction(faction_id: String) -> bool:
    return FACTION_UNIT_TYPES.has(faction_id)

static func faction_name(faction_id: String) -> String:
    if not FACTIONS.has(faction_id):
        return faction_id
    return str(FACTIONS[faction_id]["name"])

static func other_faction(faction_id: String) -> String:
    return "ashen" if faction_id == "steel" else "steel"

static func reinforcement_unit(faction_id: String) -> String:
    if not FACTIONS.has(faction_id):
        return ""
    return str(FACTIONS[faction_id]["reinforcement"])

static func unit_ids(faction_id: String = "steel") -> Array:
    if not FACTION_UNIT_TYPES.has(faction_id):
        return []
    return FACTION_UNIT_TYPES[faction_id].keys()

static func template(unit_type: String, faction_id: String = "steel") -> Dictionary:
    if not FACTION_UNIT_TYPES.has(faction_id):
        return {}
    var units: Dictionary = FACTION_UNIT_TYPES[faction_id]
    if not units.has(unit_type):
        return {}
    return units[unit_type].duplicate(true)

static func squad_cost(units: Array, faction_id: String = "steel") -> int:
    var total = 0
    for unit_type in units:
        var unit_template: Dictionary = template(str(unit_type), faction_id)
        if unit_template.is_empty():
            return -1
        total += int(unit_template["cost"])
    return total

static func valid_squad(units: Array, faction_id: String = "steel") -> bool:
    if units.is_empty():
        return false
    var cost: int = squad_cost(units, faction_id)
    return cost >= 0 and cost <= SQUAD_BUDGET

static func default_squad(faction_id: String = "steel") -> Array:
    if not DEFAULT_SQUADS.has(faction_id):
        return []
    return DEFAULT_SQUADS[faction_id].duplicate()
